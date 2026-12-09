import SwiftUI
import LifeCore

/// Web reference: `web/src/components/QuestSplitModal.vue`. Collects a first
/// step and optional follow-ups inline, then prepends them to the quest.
/// Same modal look as `QuestEditModal` (own backdrop, panel in bg-raised,
/// 1.5pt ink border).
struct QuestSplitModal: View {
    let quest: Quest
    var onClose: () -> Void

    @Environment(AppModel.self) private var model

    @State private var steps: [String] = []
    @State private var stepText = ""
    @State private var refinements = 0
    @State private var editingFirst = false

    private var prompts: SplitPrompts { model.splitPrompts }

    private var questionText: String {
        if editingFirst { return prompts.question2.smallerPrompt }
        return steps.isEmpty ? prompts.question1.text : prompts.question3.text
    }

    private var canAddStep: Bool {
        steps.count < 1 + prompts.question3.maxFollowUps
    }

    private var canRefineFirst: Bool {
        !steps.isEmpty && canRefineFurther(refinementCount: refinements, maxSmaller: prompts.question2.maxSmaller)
    }

    private var submittedSteps: [String] {
        if editingFirst { return steps }
        let followUps = steps.dropFirst().map { $0 } + (steps.isEmpty || stepText.trimmingCharacters(in: .whitespaces).isEmpty ? [] : [stepText])
        return splitSteps(firstStep: steps.first ?? stepText, followUps: followUps, maxFollowUps: prompts.question3.maxFollowUps)
    }

    private var canSubmitStep: Bool {
        !stepText.trimmingCharacters(in: .whitespaces).isEmpty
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

            if !editingFirst, !steps.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        Text(step)
                            .font(Theme.body(Theme.FontSize.base, weight: index == 0 ? .semibold : .regular))
                            .foregroundStyle(Theme.ColorToken.ink)
                    }
                }

                if canRefineFirst {
                    Button("Ersten Schritt noch kleiner machen") {
                        stepText = steps[0]
                        editingFirst = true
                        refinements += 1
                    }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                }
            }

            if editingFirst || canAddStep {
                inputSection
            }

            if steps.count == 1 + prompts.question3.maxFollowUps, !editingFirst {
                Text("Du kannst bis zu \(1 + prompts.question3.maxFollowUps) Schritte festhalten.")
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
            }

            if !steps.isEmpty, !editingFirst {
                HStack(spacing: Theme.Spacing.s2) {
                    Button {
                        saveAndStart()
                    } label: {
                        Text(prompts.result.start)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(LDButtonStyle(variant: .action))

                    Button {
                        saveAndClose()
                    } label: {
                        Text(prompts.result.done)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                }
            } else if steps.isEmpty, !editingFirst {
                Button("Abbrechen", action: onClose)
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                    .frame(maxWidth: .infinity)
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

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s4) {
            Text(questionText)
                .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                .foregroundStyle(Theme.ColorToken.ink)

            TextField("", text: $stepText)
                .ldField()
                .font(Theme.body(Theme.FontSize.input))
                .onSubmit(addStep)

            if steps.isEmpty, !editingFirst {
                FlowLayout(gap: Theme.Spacing.s2) {
                    ForEach(prompts.question1.suggestions, id: \.self) { suggestion in
                        Button {
                            stepText = suggestion
                        } label: {
                            Text(suggestion)
                        }
                        .buttonStyle(LDButtonStyle(variant: .ghost))
                    }
                }
            }

            HStack(spacing: Theme.Spacing.s2) {
                Button {
                    addStep()
                } label: {
                    Text(editingFirst ? "Ersten Schritt übernehmen" : steps.isEmpty ? "Ersten Schritt hinzufügen" : "Schritt hinzufügen")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .primary, isDisabled: !canSubmitStep || (!editingFirst && !canAddStep)))
                .disabled(!canSubmitStep || (!editingFirst && !canAddStep))

                if editingFirst {
                    Button("Abbrechen", action: cancelRefinement)
                        .buttonStyle(LDButtonStyle(variant: .ghost))
                }
            }
        }
    }

    private func addStep() {
        let text = stepText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        if editingFirst {
            steps[0] = text
            editingFirst = false
        } else if canAddStep {
            steps.append(text)
        }
        stepText = ""
    }

    private func cancelRefinement() {
        stepText = ""
        editingFirst = false
    }

    private func saveAndClose() {
        guard let first = submittedSteps.first else { return }
        model.splitQuest(quest, firstStep: first, followUps: Array(submittedSteps.dropFirst()))
        onClose()
    }

    private func saveAndStart() {
        guard let first = submittedSteps.first else { return }
        model.splitQuest(quest, firstStep: first, followUps: Array(submittedSteps.dropFirst()))
        model.start()
        onClose()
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
