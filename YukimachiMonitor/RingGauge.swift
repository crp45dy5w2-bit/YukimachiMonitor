import SwiftUI

/// 使用率の円グラフ。85% をこえると、窓の灯りのような暖かい色になる。
struct RingGauge: View {
    let title: String
    let icon: Part
    /// 0...1。読めないときは nil
    let value: Double?
    let diameter: CGFloat
    var caption: String? = nil
    var detail: String? = nil
    @Environment(\.night) private var night

    private var p: Palette { Palette(night: night) }
    private var lineWidth: CGFloat { diameter * 0.085 }
    private var v: Double { min(1, max(0, value ?? 0)) }

    var body: some View {
        VStack(spacing: diameter * 0.075) {
            ZStack {
                RingArc(value: v, hidden: value == nil, lineWidth: lineWidth, night: night)
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(value.map(Format.percent) ?? "—")
                        .font(.system(size: diameter * 0.30, weight: .bold))
                        .monospacedDigit()
                    if value != nil {
                        Text("%").font(.system(size: diameter * 0.13, weight: .semibold)).opacity(0.6)
                    }
                }
                .foregroundStyle(p.iconStrong.opacity(0.85))
            }
            .frame(width: diameter, height: diameter)

            VStack(spacing: 2) {
                let size = max(11, diameter * 0.115)
                HStack(spacing: size * 0.4) {
                    PartIcon(part: icon, size: size)
                    Text(title).font(.system(size: size, weight: .semibold)).lineLimit(1)
                }
                .foregroundStyle(p.iconStrong.opacity(0.75))
                if let caption {
                    Text(caption).font(.system(size: 11)).foregroundStyle(p.icon).lineLimit(1).truncationMode(.middle)
                }
                if let detail {
                    Text(detail).font(.system(size: 11)).monospacedDigit().foregroundStyle(p.icon).lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, value.map { Format.percent($0) + "パーセント" } ?? "読めません", caption, detail]
            .compactMap { $0 }.joined(separator: "、"))
    }
}

/// 輪の部分。なめらかな動きは Core Animation（GPU）にまかせて、モニター自身を軽くする。
private struct RingArc: NSViewRepresentable {
    let value: Double
    let hidden: Bool
    let lineWidth: CGFloat
    let night: Bool

    func makeNSView(context: Context) -> RingArcView { RingArcView() }

    func updateNSView(_ view: RingArcView, context: Context) {
        view.set(value: value, hidden: hidden, lineWidth: lineWidth, night: night)
    }
}

private final class RingArcView: NSView {
    private let track = CAShapeLayer()
    private let glow = CALayer()             // 夜だけ、うっすら光る
    private let gradient = CAGradientLayer()
    private let arc = CAShapeLayer()
    private var lineWidth: CGFloat = 8

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = false
        arc.fillColor = nil
        arc.strokeColor = CGColor(gray: 0, alpha: 1)
        arc.lineCap = .round
        arc.strokeEnd = 0
        track.fillColor = nil
        gradient.startPoint = CGPoint(x: 0.5, y: 1)
        gradient.endPoint = CGPoint(x: 0.5, y: 0)
        gradient.mask = arc
        glow.shadowOffset = .zero
        glow.addSublayer(gradient)
        layer?.addSublayer(track)
        layer?.addSublayer(glow)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) は使わない") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func set(value: Double, hidden: Bool, lineWidth: CGFloat, night: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if self.lineWidth != lineWidth {
            self.lineWidth = lineWidth
            needsLayout = true
        }
        let colors = Self.colors(hot: value >= 0.85, night: night)
        gradient.colors = colors
        track.strokeColor = night ? CGColor(gray: 1, alpha: 0.09) : CGColor(red: 0.40, green: 0.50, blue: 0.66, alpha: 0.14)
        glow.shadowColor = colors[0]
        glow.shadowRadius = lineWidth * 0.6
        glow.shadowOpacity = night ? 0.45 : 0
        glow.isHidden = hidden
        CATransaction.commit()

        let target = max(0.002, value)
        guard abs(arc.strokeEnd - target) > 0.001 else { return }
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.9)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
        arc.strokeEnd = target
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // 真上から時計まわり
        let path = CGMutablePath()
        path.addArc(center: CGPoint(x: bounds.midX, y: bounds.midY),
                    radius: (min(bounds.width, bounds.height) - lineWidth) / 2,
                    startAngle: .pi / 2, endAngle: -.pi * 1.5, clockwise: true)
        for l in [track, arc] {
            l.frame = bounds
            l.path = path
            l.lineWidth = lineWidth
        }
        glow.frame = bounds
        gradient.frame = bounds
        let scale = window?.backingScaleFactor ?? 2
        for l in [track, arc, gradient, glow] { l.contentsScale = scale }
        CATransaction.commit()
    }

    private static func colors(hot: Bool, night: Bool) -> [CGColor] {
        func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: 1) }
        if hot { return night ? [c(1.0, 0.86, 0.60), c(0.98, 0.66, 0.36)] : [c(0.96, 0.74, 0.46), c(0.88, 0.53, 0.28)] }
        return night ? [c(0.86, 0.91, 1.0), c(0.55, 0.67, 0.88)] : [c(0.64, 0.73, 0.86), c(0.38, 0.48, 0.65)]
    }
}
