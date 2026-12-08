import SwiftUI

// Reusable components matching the web app's global styles
// (`web/src/assets/main.css`): buttons, inputs, sections, chips.

// MARK: - Buttons

enum ButtonVariant {
    case `default`
    case primary
    case action
    case ghost
}

/// The web `.button` styles: min height 44, radius 3, 1.5pt border.
struct LDButtonStyle: ButtonStyle {
    var variant: ButtonVariant = .default
    var minHeight: CGFloat = Theme.touchTarget
    var isDisabled = false

    private var foreground: Color {
        switch variant {
        case .default: return Theme.ColorToken.ink
        case .primary: return Theme.ColorToken.bg
        case .action: return .white
        case .ghost: return Theme.ColorToken.ink2
        }
    }

    private var background: Color {
        switch variant {
        case .default: return .clear
        case .primary: return Theme.ColorToken.ink
        case .action: return Theme.ColorToken.red
        case .ghost: return .clear
        }
    }

    private var border: Color? {
        switch variant {
        case .default: return Theme.ColorToken.ink
        case .primary, .action: return nil
        case .ghost: return nil
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.body(weight: (variant == .primary || variant == .action) ? .semibold : .regular))
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(foreground)
            .frame(minHeight: minHeight)
            .padding(.horizontal, Theme.Spacing.s4)
            .background(background)
            .overlay {
                if let border {
                    RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(border, lineWidth: 1.5)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
            .opacity(isDisabled ? 0.35 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Sections

/// Web `.section`: separated by a 1pt dotted rule on top, no boxes.
/// With `titleAction` the title itself is tappable (used on Heute to open Quests).
/// With `isCollapsible` the title toggles the content (used on Profil),
/// collapsed by default.
struct LDSection<Content: View>: View {
    let title: String
    var titleAction: (() -> Void)? = nil
    var isFirst = false
    var isCollapsible = false
    private let content: () -> Content

    @State private var isExpanded = false

    init(
        title: String,
        isFirst: Bool = false,
        isCollapsible: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.titleAction = nil
        self.isFirst = isFirst
        self.isCollapsible = isCollapsible
        self.content = content
    }

    init(title: String, titleAction: @escaping () -> Void, isFirst: Bool = false,
         @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.titleAction = titleAction
        self.isFirst = isFirst
        self.isCollapsible = false
        self.content = content
    }

    @ViewBuilder
    private var titleView: some View {
        if let titleAction {
            Button {
                titleAction()
            } label: {
                Text(title)
                    .font(Theme.display(16, weight: .semibold))
                    .tracking(-0.25)
                    .foregroundStyle(Theme.ColorToken.ink)
                    .frame(minHeight: Theme.touchTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title) öffnen")
        } else {
            Text(title)
                .font(Theme.display(16, weight: .semibold))
                .tracking(-0.25)
                .foregroundStyle(Theme.ColorToken.ink)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isFirst {
                DottedRule()
            }
            if isCollapsible {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack {
                        Text(title)
                            .font(Theme.display(16, weight: .semibold))
                            .tracking(-0.25)
                            .foregroundStyle(Theme.ColorToken.ink)
                        Spacer()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ColorToken.ink2)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .frame(minHeight: Theme.touchTarget, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(title) \(isExpanded ? "einklappen" : "ausklappen")")
                if isExpanded {
                    content()
                        .padding(.top, Theme.Spacing.s3)
                }
            } else {
                titleView
                    .padding(.bottom, Theme.Spacing.s3)
                content()
            }
        }
        .padding(.vertical, Theme.Spacing.s5)
    }
}

/// 1pt dotted line in `--line` (web: `border-top: 1px dotted var(--line)`).
struct DottedRule: View {
    var body: some View {
        DottedRuleShape()
            .stroke(style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [0.1, 2.6]))
            .foregroundStyle(Theme.ColorToken.line)
            .frame(height: 1)
    }
}

struct DottedRuleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

// MARK: - Text helpers

/// Web `.muted` / `.faint`.
extension View {
    func muted() -> some View {
        foregroundStyle(Theme.ColorToken.ink2)
    }

    func faint() -> some View {
        foregroundStyle(Theme.ColorToken.ink3)
    }
}

/// h1: display font, 30pt, bold, tight tracking.
struct ScreenTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Theme.display(Theme.FontSize.xl, weight: .bold))
            .tracking(-0.45)
            .foregroundStyle(Theme.ColorToken.ink)
    }
}

/// Web `.num`: numerals in the display face, tabular.
struct NumText: View {
    let text: String
    var size: CGFloat = Theme.FontSize.base
    var weight: Font.Weight = .regular
    var color: Color = Theme.ColorToken.ink

    var body: some View {
        Text(text)
            .font(Theme.display(size, weight: weight))
            .monospacedDigit()
            .foregroundStyle(color)
    }
}

// MARK: - Category chip

/// Web `.chip`: small label with a colored dot in front.
struct CategoryChip: View {
    let label: String
    var dotColor: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
            Text(label)
                .font(Theme.body(12))
                .foregroundStyle(Theme.ColorToken.ink2)
                .lineLimit(1)
        }
    }
}

// MARK: - Empty state text

struct MutedNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Theme.body())
            .muted()
    }
}

struct GuidedTourStep: Identifiable {
    let id: String
    let title: String
    let section: String
    let text: String
}

struct GuidedTourButton: View {
    let steps: [GuidedTourStep]
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented = true
        } label: {
            Text("?")
                .font(Theme.display(18, weight: .semibold))
                .foregroundStyle(Theme.ColorToken.ink2)
                .frame(width: Theme.touchTarget, height: Theme.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rundgang starten")
        .sheet(isPresented: $isPresented) {
            GuidedTourSheet(steps: steps)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

private struct GuidedTourSheet: View {
    let steps: [GuidedTourStep]
    @Environment(\.dismiss) private var dismiss
    @State private var currentStep = 0

    private var step: GuidedTourStep? {
        guard !steps.isEmpty else { return nil }
        return steps[min(currentStep, steps.count - 1)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s4) {
            HStack {
                Text("Rundgang")
                    .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                    .foregroundStyle(Theme.ColorToken.ink)
                Spacer()
                if !steps.isEmpty {
                    Text("\(currentStep + 1) von \(steps.count)")
                        .font(Theme.body(Theme.FontSize.sm))
                        .foregroundStyle(Theme.ColorToken.ink3)
                }
            }

            if let step {
                VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                    Text(step.section.uppercased())
                        .font(Theme.body(Theme.FontSize.sm, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.redInk)
                    Text(step.title)
                        .font(Theme.display(Theme.FontSize.xl, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.ink)
                    Text(step.text)
                        .font(Theme.body())
                        .foregroundStyle(Theme.ColorToken.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.s4)
                .background(Theme.ColorToken.bg)
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(Theme.ColorToken.line, lineWidth: 1)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: Theme.Spacing.s2) {
                Button("Überspringen") { dismiss() }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                Spacer()
                Button(currentStep == steps.count - 1 ? "Fertig" : "Weiter") {
                    if currentStep < steps.count - 1 {
                        currentStep += 1
                    } else {
                        dismiss()
                    }
                }
                .buttonStyle(LDButtonStyle(variant: .primary))
                .disabled(steps.isEmpty)
            }
        }
        .padding(Theme.Spacing.s5)
        .background(Theme.ColorToken.bgRaised)
    }
}
