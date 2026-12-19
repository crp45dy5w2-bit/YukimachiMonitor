import SwiftUI

@main
struct YukimachiMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var monitor = Monitor.shared
    @AppStorage(MenuBar.key) private var showMenuBar = true

    var body: some Scene {
        Window("Yukimachi Monitor", id: "main") {
            MonitorScreen(monitor: monitor)
                .frame(minWidth: 340, minHeight: 500)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 360, height: 580)

        MenuBarExtra(isInserted: $showMenuBar) {
            MenuBarMenu(monitor: monitor)
        } label: {
            MenuBarLabel(reading: monitor.reading)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// メニューバーに出しているあいだは、窓を閉じても続ける
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { !MenuBar.isShown }
}

// MARK: - メニューバー

enum MenuBar {
    static let key = "showMenuBar"
    static var isShown: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
}

struct MenuBarLabel: View {
    let reading: Reading

    var body: some View {
        Image(systemName: "snowflake")
        Text(["\(Format.percent(reading.cpu))%", reading.mainTemperature.map(Format.degrees)]
            .compactMap { $0 }.joined(separator: " "))
            .monospacedDigit()
    }
}

struct MenuBarMenu: View {
    @ObservedObject var monitor: Monitor
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let r = monitor.reading
        Text("CPU　\(Format.percent(r.cpu))%")
        if let gpu = r.gpu { Text("GPU　\(Format.percent(gpu))%") }
        Text("メモリ　\(Format.percent(r.memory))%（\(Format.memory(r.memoryUsed)) / \(Format.memory(r.memoryTotal)) GB）")
        ForEach(r.disks) { d in
            Text("\(d.name)　\(Format.percent(d.used))%（残り \(Format.disk(d.freeBytes))）")
        }
        Divider()
        Button("窓をひらく") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        Button("終了") { NSApp.terminate(nil) }
    }
}

// MARK: - 窓

struct MonitorScreen: View {
    @ObservedObject var monitor: Monitor
    @AppStorage("night") private var night = false
    @AppStorage(MenuBar.key) private var showMenuBar = true

    /// 町にうっすら積もっている雪
    private let groundSnow = 0.4

    var body: some View {
        ZStack {
            sky
            CityscapeView(night: night, level: groundSnow)
            SnowView(load: monitor.reading.cpu, night: night)

            gauges
                .padding(.top, 44)
                .frame(maxHeight: .infinity, alignment: .top)

            VStack {
                Spacer()
                HStack(spacing: 8) {
                    Spacer()
                    RoundButton(symbol: "menubar.rectangle",
                                help: showMenuBar ? "メニューバーから消す" : "メニューバーにも出す",
                                weak: !showMenuBar) { showMenuBar.toggle() }
                    RoundButton(symbol: night ? "moon.stars" : "sun.max",
                                help: night ? "昼にする" : "夜にする") { night.toggle() }
                }
                .padding(16)
            }
        }
        .ignoresSafeArea()
        .environment(\.night, night)
        .preferredColorScheme(night ? .dark : .light)
        .background(WindowSetup())
    }

    private var sky: some View {
        ZStack {
            if night {
                LinearGradient(colors: [Palette.nightSkyTop, Palette.nightSkyBottom], startPoint: .top, endPoint: .bottom)
            } else {
                LinearGradient(colors: [.white, Color(red: 0.89, green: 0.92, blue: 0.97)], startPoint: .top, endPoint: .bottom)
            }
        }
    }

    private var gauges: some View {
        let r = monitor.reading
        return VStack(spacing: 22) {
            VStack(spacing: 10) {
                HStack(alignment: .top, spacing: 28) {
                    RingGauge(title: "CPU", icon: .cpu, value: r.cpu, diameter: 128, detail: r.gpuTemperature == nil ? nil : r.cpuTemperature.map(Format.degrees))
                    RingGauge(title: "GPU", icon: .gpu, value: r.gpu, diameter: 128, detail: r.gpuTemperature.map(Format.degrees))
                }
                // CPU と GPU がひとつのチップに入っていて、温度が分かれていないMac
                if r.gpuTemperature == nil, let t = r.mainTemperature { ChipTemperature(value: t) }
            }
            // メモリとディスク。3つずつ並べる
            let columns = min(3, 1 + r.disks.count)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(98), spacing: 6, alignment: .top), count: columns), spacing: 16) {
                RingGauge(title: "メモリ", icon: .memory, value: r.memory, diameter: 76,
                          caption: "\(Format.memory(r.memoryUsed)) / \(Int(r.memoryTotal / 1_073_741_824)) GB")
                ForEach(r.disks.prefix(5)) { d in
                    RingGauge(title: d.kind, icon: d.isInternal ? .internalDisk : .externalDisk, value: d.used, diameter: 76, caption: d.name,
                              detail: d.temperature.map(Format.degrees) ?? "残り \(Format.disk(d.freeBytes))")
                        .help("\(d.name)：残り \(Format.disk(d.freeBytes))")
                }
            }
            .fixedSize(horizontal: true, vertical: true)
        }
    }
}

struct ChipTemperature: View {
    let value: Double
    @Environment(\.night) private var night

    var body: some View {
        let p = Palette(night: night)
        HStack(spacing: 6) {
            Image(systemName: "thermometer.medium").font(.system(size: 12))
            Text("チップ").font(.system(size: 12))
            Text(Format.degrees(value)).font(.system(size: 15, weight: .bold)).monospacedDigit()
        }
        .foregroundStyle(p.iconStrong.opacity(0.75))
        .padding(.horizontal, 14)
        .frame(height: 30)
        .background(p.panel, in: Capsule())
        .overlay(Capsule().stroke(p.panelStroke))
        .help("CPU と GPU が入っているチップの、いちばん熱いところの温度")
    }
}

struct RoundButton: View {
    let symbol: String
    let help: String
    var weak = false
    let action: () -> Void
    @Environment(\.night) private var night

    var body: some View {
        let p = Palette(night: night)
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(p.icon.opacity(weak ? 0.45 : 1))
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(help)
        .accessibilityLabel(help)
        .padding(4)
        .background(p.panel, in: Circle())
        .overlay(Circle().stroke(p.panelStroke))
    }
}

/// 窓の見た目を整える
struct WindowSetup: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowHook() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class WindowHook: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.backgroundColor = .white
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.collectionBehavior.insert(.fullScreenPrimary)
        }
    }
}
