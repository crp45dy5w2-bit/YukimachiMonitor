import Foundation
import IOKit

/// ある瞬間のパソコンの様子
struct Reading {
    struct Disk: Identifiable {
        let id: String       // マウント先
        let name: String
        let kind: String     // SSD / HDD / ディスク
        let isInternal: Bool
        let used: Double     // 0...1
        let freeBytes: Double
        var temperature: Double?
    }

    var cpu = 0.0            // 0...1
    var gpu: Double?         // 読めないMacでは nil
    var memoryUsed = 0.0     // バイト
    var memoryTotal = Double(ProcessInfo.processInfo.physicalMemory)
    var disks: [Disk] = []
    /// CPU と GPU の温度を別々に読めるMacではこちら
    var cpuTemperature: Double?
    var gpuTemperature: Double?
    /// 分かれていないMacでは、チップ全体の温度
    var chipTemperature: Double?

    var memory: Double { memoryTotal > 0 ? memoryUsed / memoryTotal : 0 }
    /// メニューバーなどに、ひとつだけ出すときの温度
    var mainTemperature: Double? { cpuTemperature ?? chipTemperature }
}

/// macOS から数字を読む。重くならないよう、変わりにくいものは間をあけて読む。
/// 決まったひとつのキューからだけ呼ぶこと。
final class Sampler {
    private var lastTicks: [UInt32] = []
    private var count = 0
    private var reading = Reading()
    private lazy var thermometer = Thermometer()

    func sample() -> Reading {
        reading.cpu = readCPU() ?? reading.cpu
        reading.gpu = readGPU()
        reading.memoryUsed = readMemory() ?? reading.memoryUsed
        if count % 3 == 0 {
            let t = thermometer.read()
            reading.cpuTemperature = t.cpu
            reading.gpuTemperature = t.gpu
            reading.chipTemperature = t.chip
            storageTemperature = t.storage
        }
        if count % 15 == 0 { reading.disks = readDisks() }
        for i in reading.disks.indices where reading.disks[i].id == "/" {
            reading.disks[i].temperature = storageTemperature
        }
        count += 1
        return reading
    }

    private var storageTemperature: Double?

    // MARK: - CPU：前に読んだときから、どれだけ働いていたか

    private func readCPU() -> Double? {
        var cpus: natural_t = 0
        var info: processor_info_array_t?
        var size: mach_msg_type_number_t = 0
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cpus, &info, &size) == KERN_SUCCESS, let info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), vm_size_t(Int(size) * MemoryLayout<integer_t>.stride))
        }
        let ticks = (0..<Int(size)).map { UInt32(bitPattern: info[$0]) }
        defer { lastTicks = ticks }
        guard lastTicks.count == ticks.count else { return nil }

        var busy = 0.0, total = 0.0
        for i in ticks.indices {
            let d = Double(ticks[i] &- lastTicks[i])   // 一周しても正しく引ける
            total += d
            if i % Int(CPU_STATE_MAX) != Int(CPU_STATE_IDLE) { busy += d }
        }
        return total > 0 ? busy / total : nil
    }

    // MARK: - GPU

    private func readGPU() -> Double? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var best: Double?
        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            defer { IOObjectRelease(service) }
            guard let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any],
                let v = (stats["Device Utilization %"] ?? stats["GPU Activity(%)"]) as? NSNumber else { continue }
            best = max(best ?? 0, min(1, v.doubleValue / 100))
        }
        return best
    }

    // MARK: - メモリ（アクティビティモニタの「使用済みメモリ」と同じ数え方）

    private func readMemory() -> Double? {
        var vm = vm_statistics64()
        var size = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let ok = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &size)
            }
        }
        guard ok == KERN_SUCCESS else { return nil }
        let pages = Double(vm.internal_page_count) - Double(vm.purgeable_count)
            + Double(vm.wire_count) + Double(vm.compressor_page_count)
        return max(0, pages * Double(sysconf(_SC_PAGESIZE)))
    }

    // MARK: - ディスク

    private func readDisks() -> [Reading.Disk] {
        let keys: Set<URLResourceKey> = [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey,
                                         .volumeAvailableCapacityForImportantUsageKey, .volumeIsLocalKey, .volumeIsReadOnlyKey, .volumeIsInternalKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: Array(keys), options: [.skipHiddenVolumes]) ?? []
        return urls.compactMap { url in
            guard let v = try? url.resourceValues(forKeys: keys), v.volumeIsLocal == true,
                  let total = v.volumeTotalCapacity, total > 0 else { return nil }
            // アプリの配布イメージなど、書き込めないものは出さない
            if url.path != "/" && v.volumeIsReadOnly == true { return nil }
            // Finder と同じ「空き」。外付けでは 0 になることがあるので、そのときは実際の空きを使う
            let important = Double(v.volumeAvailableCapacityForImportantUsage ?? 0)
            let free = important > 0 ? important : Double(v.volumeAvailableCapacity ?? 0)
            return Reading.Disk(id: url.path, name: v.volumeName ?? url.lastPathComponent, kind: Self.kind(of: url),
                                isInternal: v.volumeIsInternal ?? (url.path == "/"),
                                used: min(1, max(0, 1 - free / Double(total))), freeBytes: free)
        }
    }

    /// SSD か HDD かを、つながっている装置の情報から調べる
    private static func kind(of url: URL) -> String {
        var fs = statfs()
        guard statfs(url.path, &fs) == 0 else { return "ディスク" }
        let device = withUnsafeBytes(of: &fs.f_mntfromname) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
        let bsd = device.replacingOccurrences(of: "/dev/", with: "")
        guard let match = IOBSDNameMatching(kIOMainPortDefault, 0, bsd) else { return "ディスク" }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, match)
        guard service != 0 else { return "ディスク" }
        defer { IOObjectRelease(service) }
        let info = IORegistryEntrySearchCFProperty(service, kIOServicePlane, "Device Characteristics" as CFString, kCFAllocatorDefault,
                                                   IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)) as? [String: Any]
        switch info?["Medium Type"] as? String {
        case "Solid State": return "SSD"
        case "Rotational": return "HDD"
        default: return "ディスク"
        }
    }
}

// MARK: - 温度

// Apple シリコンの温度センサーを読む関数。公開の説明書がないので、名前を指定して呼び出す。
@_silgen_name("IOHIDEventSystemClientCreate")
private func HIDClientCreate(_ allocator: CFAllocator?) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDEventSystemClientSetMatching")
private func HIDClientSetMatching(_ client: CFTypeRef, _ matching: CFDictionary) -> Int32
@_silgen_name("IOHIDEventSystemClientCopyServices")
private func HIDClientCopyServices(_ client: CFTypeRef) -> Unmanaged<CFArray>?
@_silgen_name("IOHIDServiceClientCopyProperty")
private func HIDServiceCopyProperty(_ service: CFTypeRef, _ key: CFString) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDServiceClientCopyEvent")
private func HIDServiceCopyEvent(_ service: CFTypeRef, _ type: Int64, _ options: Int32, _ timestamp: Int64) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDEventGetFloatValue")
private func HIDEventGetFloatValue(_ event: CFTypeRef, _ field: Int32) -> Double

final class Thermometer {
    private enum Place { case cpu, gpu, chip, storage }
    private let client: CFTypeRef?
    private var sensors: [(place: Place, service: CFTypeRef)] = []

    init() {
        client = HIDClientCreate(kCFAllocatorDefault)?.takeRetainedValue()
        guard let client else { return }
        _ = HIDClientSetMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let services = HIDClientCopyServices(client)?.takeRetainedValue() as? [CFTypeRef] ?? []
        for s in services {
            guard let name = HIDServiceCopyProperty(s, "Product" as CFString)?.takeRetainedValue() as? String else { continue }
            if name.contains("ACC MTR") { sensors.append((.cpu, s)) }
            else if name.hasPrefix("GPU MTR") { sensors.append((.gpu, s)) }
            else if name.contains("tdie") { sensors.append((.chip, s)) }
            else if name.hasPrefix("NAND") { sensors.append((.storage, s)) }
        }
    }

    /// それぞれの場所で、いちばん熱いところの温度
    func read() -> (cpu: Double?, gpu: Double?, chip: Double?, storage: Double?) {
        var hottest: [Place: Double] = [:]
        for (place, service) in sensors {
            guard let event = HIDServiceCopyEvent(service, 15, 0, 0)?.takeRetainedValue() else { continue }
            let t = HIDEventGetFloatValue(event, 15 << 16)
            guard t > 1, t < 130 else { continue }   // 壊れた値は使わない
            hottest[place] = max(hottest[place] ?? 0, t)
        }
        return (hottest[.cpu], hottest[.gpu], hottest[.chip] ?? hottest[.cpu], hottest[.storage])
    }
}
