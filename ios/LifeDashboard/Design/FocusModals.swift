import SwiftUI

/// Web references: `web/src/components/FocusStartModal.vue` and
/// `web/src/components/FocusBreakModal.vue`.
///
/// Shown by RootView as overlay: the start modal while `model.startPromptOpen`,
/// the break modal while `model.roundComplete || model.breakEnded`.

// MARK: - FocusStartModal

/// "Kurz bereit machen" — reminders checklist, start only when all checked.
/// Checkbox states are local to the modal (web: `checkedReminders` ref).
struct FocusStartModal: View {
    @Environment(AppModel.self) private var model
    @State private var checkedReminders: [Bool] = []

    private var allRemindersChecked: Bool {
        !model.reminders.isEmpty
            && model.reminders.enumerated().allSatisfy { index, _ in
                checkedReminders.indices.contains(index) && checkedReminders[index]
            }
    }

    var body: some View {
        ModalBackdrop {
            VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                Text("Kurz bereit machen")
                    .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                    .foregroundStyle(Theme.ColorToken.ink)
                    .padding(.bottom, Theme.Spacing.s2)

                Text("Ein kleiner Moment zum Ankommen – hake ab, was dir hilft.")
                    .font(Theme.body())
                    .muted()
                    .padding(.bottom, Theme.Spacing.s4)

                if !model.reminders.isEmpty {
                    VStack(spacing: Theme.Spacing.s2) {
                        ForEach(Array(model.reminders.enumerated()), id: \.offset) { index, reminder in
                            reminderRow(index: index, reminder: reminder)
                        }
                    }
                    .padding(.bottom, Theme.Spacing.s4)
                }

                VStack(spacing: Theme.Spacing.s2) {
                    Button {
                        model.start()
                    } label: {
                        Text("Fokus starten")
                    }
                    .buttonStyle(LDButtonStyle(variant: .action, isDisabled: !allRemindersChecked))
                    .disabled(!allRemindersChecked)

                    Button {
                        model.dismissStartPrompt()
                    } label: {
                        Text("Später")
                    }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                }
            }
        }
    }

    private func reminderRow(index: Int, reminder: String) -> some View {
        Button {
            if checkedReminders.indices.contains(index) {
                checkedReminders[index].toggle()
            } else {
                while checkedReminders.count <= index { checkedReminders.append(false) }
                checkedReminders[index] = true
            }
        } label: {
            HStack(spacing: Theme.Spacing.s3) {
                Checkbox(checked: checkedReminders.indices.contains(index) && checkedReminders[index],
                         size: 20)
                Text(reminder)
                    .font(Theme.body())
                    .foregroundStyle(Theme.ColorToken.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
        .frame(minHeight: Theme.touchTarget)
    }
}

// MARK: - FocusBreakModal

/// Two states: `model.roundComplete` ("Zeit für eine Pause") and
/// `model.breakEnded` ("Pause vorbei") — mirroring the web `v-if` split.
struct FocusBreakModal: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ModalBackdrop {
            if model.roundComplete {
                VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                    Text("Zeit für eine Pause")
                        .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.ink)
                        .padding(.bottom, Theme.Spacing.s2)

                    Text("Die \(model.roundMinutes) Minuten sind um. Mach jetzt eine kurze Pause — danach bist du für die nächste Runde fit.")
                        .font(Theme.body())
                        .muted()
                        .padding(.bottom, Theme.Spacing.s4)

                    VStack(spacing: Theme.Spacing.s2) {
                        Button {
                            model.startBreak()
                        } label: {
                            Text("Pause starten (\(model.breakMinutes) Min)")
                        }
                        .buttonStyle(LDButtonStyle(variant: .action))

                        Button {
                            model.dismissRoundComplete()
                        } label: {
                            Text("Später")
                        }
                        .buttonStyle(LDButtonStyle(variant: .ghost))
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                    Text("Pause vorbei")
                        .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.ink)
                        .padding(.bottom, Theme.Spacing.s2)

                    Text("Bereit für die nächste Runde?")
                        .font(Theme.body())
                        .muted()
                        .padding(.bottom, Theme.Spacing.s4)

                    VStack(spacing: Theme.Spacing.s2) {
                        Button {
                            model.requestStart()
                        } label: {
                            Text("Fokus starten")
                        }
                        .buttonStyle(LDButtonStyle(variant: .action))

                        Button {
                            model.dismissBreakEnded()
                        } label: {
                            Text("Später")
                        }
                        .buttonStyle(LDButtonStyle(variant: .ghost))
                    }
                }
            }
        }
    }
}

// MARK: - Shared modal chrome (web `.modal-backdrop` / `.modal`)

private struct ModalBackdrop<Panel: View>: View {
    @ViewBuilder let panel: () -> Panel

    var body: some View {
        ZStack {
            Theme.ColorToken.ink.opacity(0.35)
            panel()
                .padding(Theme.Spacing.s5)
                .frame(maxWidth: 380)
                .background(Theme.ColorToken.bgRaised)
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(Theme.ColorToken.ink, lineWidth: 1.5)
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
                .padding(Theme.Spacing.s4)
        }
        .ignoresSafeArea()
    }
}
