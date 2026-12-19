import SwiftUI

/// 名前の横に出す、部品の小さなアイコン
enum Part {
    case cpu, gpu, memory, internalDisk, externalDisk
}

struct PartIcon: View {
    let part: Part
    let size: CGFloat

    var body: some View {
        switch part {
        case .cpu: symbol("cpu")
        case .gpu: GraphicsCard().stroke(style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round, lineJoin: .round))
                .frame(width: size * 1.35, height: size * 0.95)
        case .memory: symbol("memorychip")
        case .internalDisk: symbol("internaldrive")
        case .externalDisk: symbol("externaldrive")
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: size, weight: .medium))
    }
}

/// グラフィックボード：ファンが2つ、左に取りつけ金具、下に差しこむところ
private struct GraphicsCard: Shape {
    func path(in rect: CGRect) -> Path {
        func x(_ v: CGFloat) -> CGFloat { rect.minX + rect.width * v }
        func y(_ v: CGFloat) -> CGFloat { rect.minY + rect.height * v }
        var p = Path()
        p.addRoundedRect(in: CGRect(x: x(0.10), y: y(0.10), width: rect.width * 0.87, height: rect.height * 0.64),
                         cornerSize: CGSize(width: rect.height * 0.12, height: rect.height * 0.12))
        p.move(to: CGPoint(x: x(0.02), y: y(0.02)))
        p.addLine(to: CGPoint(x: x(0.02), y: y(0.96)))
        p.move(to: CGPoint(x: x(0.26), y: y(0.92)))
        p.addLine(to: CGPoint(x: x(0.62), y: y(0.92)))
        let r = rect.height * 0.17
        for cx in [0.35, 0.72] as [CGFloat] {
            p.addEllipse(in: CGRect(x: x(cx) - r, y: y(0.42) - r, width: r * 2, height: r * 2))
        }
        return p
    }
}
