import SwiftUI

/// Web reference: `web/src/components/CheckIcon.vue`.
/// Simple checkmark (24×24 viewBox), stroke drawn, color via `foregroundStyle`.
struct CheckIcon: View {
    var size: CGFloat = 18

    var body: some View {
        CheckIconShape()
            .stroke(style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

/// SVG path from CheckIcon.vue: `m5 12.5 4.5 4.5L19 7.5`
struct CheckIconShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (x - 12) * scale, y: rect.midY + (y - 12) * scale)
        }
        var path = Path()
        path.move(to: point(5, 12.5))
        path.addLine(to: point(9.5, 17))
        path.addLine(to: point(19, 7.5))
        return path
    }
}
