import Foundation
import SwiftUI

/// 2秒ごとに数字を読んで、画面に渡す。
@MainActor
final class Monitor: ObservableObject {
    static let shared = Monitor()

    @Published private(set) var reading = Reading()
    private let sampler = Sampler()
    private let queue = DispatchQueue(label: "jp.yukimachi.monitor.sampler", qos: .utility)
    private var timer: DispatchSourceTimer?

    private init() {
        _ = queue.sync { sampler.sample() }   // CPU は「前との差」なので、最初の一回は基準になる
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 0.5, repeating: 2, leeway: .milliseconds(200))
        let sampler = sampler
        t.setEventHandler {
            let r = sampler.sample()
            DispatchQueue.main.async { Monitor.shared.reading = r }
        }
        t.resume()
        timer = t
    }
}

enum Format {
    static func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))" }
    static func degrees(_ v: Double) -> String { "\(Int(v.rounded()))℃" }
    /// ディスクは Finder と同じ 1000 きざみ
    static func disk(_ bytes: Double) -> String {
        bytes >= 1e12 ? String(format: "%.1fTB", bytes / 1e12) : String(format: "%.0fGB", bytes / 1e9)
    }
    static func memory(_ bytes: Double) -> String { String(format: "%.1f", bytes / 1_073_741_824) }
}
