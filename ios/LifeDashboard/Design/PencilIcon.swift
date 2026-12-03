import SwiftUI

/// Web reference: `web/src/components/PencilIcon.vue`.
/// Simple pencil outline (24×24 viewBox), stroke drawn, color via `foregroundStyle`.
struct PencilIcon: View {
    var size: CGFloat = 14

    var body: some View {
        PencilIconShape()
            .stroke(style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

/// SVG path from PencilIcon.vue:
/// `m15 5 4 4M4 20l4.3-.9L19.6 7.8a2.1 2.1 0 0 0-3-3L5.3 16.1 4 20Z`
/// The rounded cap arc is approximated with a quad curve (apex 19.6, 4.8).
struct PencilIconShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (x - 12) * scale, y: rect.midY + (y - 12) * scale)
        }
        var path = Path()
        // Eraser line
        path.move(to: point(15, 5))
        path.addLine(to: point(19, 9))
        // Pencil body and rounded tip cap
        path.move(to: point(4, 20))
        path.addLine(to: point(8.3, 19.1))
        path.addLine(to: point(19.6, 7.8))
        path.addQuadCurve(to: point(16.6, 4.8), control: point(19.6, 4.8))
        path.addLine(to: point(5.3, 16.1))
        path.addLine(to: point(4, 20))
        path.closeSubpath()
        return path
    }
}
