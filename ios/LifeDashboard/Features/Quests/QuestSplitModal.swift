import SwiftUI
import LifeCore

/// Web reference: `web/src/components/QuestSplitModal.vue`. Guides through
/// the three questions of "Kleiner machen" and prepends the steps to the
/// quest. Same modal look as `QuestEditModal` (own backdrop, panel in
/// bg-raised, 1.5pt ink border).
struct QuestSplitModal: View {
    let quest: Quest
    var onClose: () -> Void

    @Environment(AppModel.self) private var model

    private enum Phase {
        case input
        case duration
        case after
        case result
    }

    @State private var phase: Phase = .input
    @State private var stepText = ""
    @State private var refinements = 0
    @State private var followUps: [String] = []
    @State private var followUpText = ""

    private let prompts: SplitPrompts?

    init(quest: Quest, onClose: @escaping () -> Void) {
        self.quest = quest
        self.onClose = onClose
        self.prompts = Bundle.main.url(forResource: "split-prompts", withExtension: "json")
            .flatMap { try? SplitPrompts.load(from: $0) }
    }

    private var questionText: String {
        if phase == .input && refinements > 0 { return prompts?.question2.smallerPrompt ?? "Was kommt davor?" }
        return prompts?.question1.text ?? "Was wäre der allererste Handgriff?"
    }

    private var canAddFollowUp: Bool {
        followUps.count < (prompts?.question3.maxFollowUps ?? 2)
    }

    private var finalSteps: [String] {
        splitSteps(firstStep: stepText, followUps: followUps)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture { onClose() }
                ScrollView {
                    panel
                        .padding(.horizontal, Theme.Spacing.s5)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: proxy.size.height, alignment: .center)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s4) {
            HStack(alignment: .firstTextBaseline) {
                Text(quest.title)
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    onClose()
                } label: {
                    Text("×")
                        .font(Theme.body(Theme.FontSize.lg))
                        .foregroundStyle(Theme.ColorToken.ink2)
                        .frame(width: Theme.touchTarget, height: Theme.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Abbrechen, es wird nichts gespeichert")
            }

            switch phase {
            case .input:
                inputPhase
            case .duration:
                durationPhase
            case .after:
                afterPhase
            case .result:
                resultPhase
            }
        }
        .padding(Theme.Spacing.s5)
        .background(Theme.ColorToken.bgRaised)
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(Theme.ColorToken.ink, lineWidth: 1.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
    }

    // MARK: Question 1 ("Was wäre der allererste Handgriff?") and refinements

    private var inputPhase: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s4) {
            Text(questionText)
                .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                .foregroundStyle(Theme.ColorToken.ink)

            TextField("", text: $stepText)
                .ldField()
                .font(Theme.body(Theme.FontSize.input))
                .onSubmit(submitFirstStep)

            FlowLayout(gap: Theme.Spacing.s2) {
                ForEach(prompts?.question1.suggestions ?? [], id: \.self) { suggestion in
                    Button {
                        stepText = suggestion
                    } label: {
                        Text(suggestion)
                    }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                }
            }

            Button {
                submitFirstStep()
            } label: {
                Text("Weiter")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(LDButtonStyle(variant: .primary, isDisabled: stepText.trimmingCharacters(in: .whitespaces).isEmpty))
            .disabled(stepText.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func submitFirstStep() {
        guard !stepText.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        phase = .duration
    }

    // MARK: Question 2 ("Dauert das weniger als 2 Minuten?")

    private var durationPhase: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s4) {
            Text(prompts?.question2.text ?? "Dauert das weniger als 2 Minuten?")
                .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                .foregroundStyle(Theme.ColorToken.ink)

            Text(stepText)
                .font(Theme.body())
                .muted()

            HStack(spacing: Theme.Spacing.s2) {
                Button {
                    phase = .after
                } label: {
                    Text(prompts?.question2.yes ?? "Ja, passt")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .primary))

                if canRefineFurther(refinementCount: refinements, maxSmaller: prompts?.question2.maxSmaller ?? 2) {
                    Button {
                        refinements += 1
                        phase = .input
                    } label: {
                        Text(prompts?.question2.smaller ?? "Noch kleiner")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                }
            }
        }
    }

    // MARK: Question 3 ("Was käme danach?")

    private var afterPhase: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s4) {
            Text(prompts?.question3.text ?? "Was käme danach?")
                .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                .foregroundStyle(Theme.ColorToken.ink)

            TextField("", text: $followUpText)
                .ldField()
                .font(Theme.body(Theme.FontSize.input))
                .disabled(!canAddFollowUp)
                .onSubmit(addFollowUp)

            if !followUps.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.s1) {
                    ForEach(followUps, id: \.self) { followUp in
                        Text(followUp)
                            .font(Theme.body())
                            .muted()
                    }
                }
            }

            HStack(spacing: Theme.Spacing.s2) {
                Button {
                    if canAddFollowUp {
                        addFollowUp()
                    } else {
                        model.splitQuest(quest, firstStep: stepText, followUps: followUps)
                        phase = .result
                    }
                } label: {
                    Text(canAddFollowUp ? "Weiter" : prompts?.result.done ?? "Fertig")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(
                    LDButtonStyle(
                        variant: .primary,
                        isDisabled: canAddFollowUp && followUpText.trimmingCharacters(in: .whitespaces).isEmpty
                    )
                )
                .disabled(canAddFollowUp && followUpText.trimmingCharacters(in: .whitespaces).isEmpty)

                Button {
                    model.splitQuest(quest, firstStep: stepText, followUps: followUps)
                    phase = .result
                } label: {
                    Text(prompts?.question3.skip ?? "Überspringen")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .ghost))
            }
        }
    }

    private func addFollowUp() {
        let trimmed = followUpText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, canAddFollowUp else { return }
        followUps.append(trimmed)
        followUpText = ""
    }

    // MARK: Result: first step highlighted, "5 Minuten starten"

    private var resultPhase: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s4) {
            Text(prompts?.result.title ?? "Dein erster Schritt")
                .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                .foregroundStyle(Theme.ColorToken.ink)

            VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                ForEach(Array(finalSteps.enumerated()), id: \.element) { index, step in
                    Text(step)
                        .font(Theme.body(Theme.FontSize.base, weight: index == 0 ? .semibold : .regular))
                        .foregroundStyle(Theme.ColorToken.ink)
                }
            }

            HStack(spacing: Theme.Spacing.s2) {
                Button {
                    model.start()
                    onClose()
                } label: {
                    Text(prompts?.result.start ?? "5 Minuten starten")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .action))

                Button {
                    onClose()
                } label: {
                    Text(prompts?.result.done ?? "Fertig")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .ghost))
            }
        }
    }
}

/// Simple wrap layout for the suggestion chips.
private struct FlowLayout: Layout {
    var gap: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + gap
                rowHeight = 0
            }
            x += size.width + gap
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + gap
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + gap
            rowHeight = max(rowHeight, size.height)
        }
    }
}
