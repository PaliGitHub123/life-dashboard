import SwiftUI

/// Web checkbox: 1.5pt `ink` border, radius 7, checked = red fill with a
/// white checkmark (unused = `bg-raised` surface).
struct Checkbox: View {
    let checked: Bool
    var size: CGFloat = 18

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.Radius.checkbox)
                .fill(checked ? Theme.ColorToken.red : Theme.ColorToken.bgRaised)
            if checked {
                CheckmarkShape()
                    .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .padding(size * 0.22)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.checkbox)
                .strokeBorder(Theme.ColorToken.ink, lineWidth: 1.5)
        }
        .frame(width: size, height: size)
    }
}

private struct CheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY + rect.height * 0.05))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.35, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}
