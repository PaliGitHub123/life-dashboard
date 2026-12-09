import SwiftUI
import LifeCore

/// Web reference: `web/src/components/FocusBar.vue`.
///
/// Placed by RootView at the top while `model.session != nil` or
/// `model.breakEndsAt != nil`. Re-renders every second because the elapsed
/// values read `model.elapsedSeconds` / `model.breakRemainingSeconds`, which
/// depend on `model.tickCounter` (ticked by the AppModel timer).
///
/// Web detail: the mode/flag meta column is hidden below 768 px width
/// (`@media (max-width: 767px)`) — the phone layout corresponds to that,
/// so it is omitted here.
struct FocusBar: View {
    @Environment(AppModel.self) private var model
    @State private var noteText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
            if model.session != nil {
                sessionBar
            } else {
                breakBar
            }

            if model.session != nil && !model.openNotes.isEmpty {
                notesRow
            }
        }
        .padding(.horizontal, Theme.Spacing.s4)
        .padding(.vertical, Theme.Spacing.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ColorToken.ink)
        .foregroundStyle(Theme.ColorToken.bg)
    }

    // MARK: - Session

    private var sessionBar: some View {
        HStack(spacing: Theme.Spacing.s4) {
            Text(model.formatElapsed(model.displaySeconds))
                .font(Theme.display(Theme.focusBarTimeSize, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Theme.ColorToken.red)
                .lineLimit(1)
                .fixedSize()

            noteField

            Button {
                model.finish()
            } label: {
                Text("Beenden")
            }
            .buttonStyle(BarOutlineButtonStyle())
        }
    }

    private var noteField: some View {
        ZStack(alignment: .leading) {
            if noteText.isEmpty {
                Text("Ablenkung? Kurz notieren …")
                    .font(Theme.body(Theme.FontSize.input))
                    .foregroundStyle(Theme.ColorToken.bg.opacity(0.45))
            }
            TextField("", text: $noteText, axis: .horizontal)
                .textFieldStyle(.plain)
                .font(Theme.body(Theme.FontSize.input))
                .foregroundStyle(Theme.ColorToken.bg)
                .autocorrectionDisabled()
                .onSubmit(addNote)
        }
        .padding(.horizontal, Theme.Spacing.s3)
        .frame(minHeight: 40)
        .background(Theme.ColorToken.bg.opacity(0.08))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(Theme.ColorToken.bg.opacity(0.25), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
    }

    private func addNote() {
        let text = noteText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        model.addNote(text)
        noteText = ""
    }

    // MARK: - Open notes (web `.focus-bar__notes`)

    private var notesRow: some View {
        // Reading `model.openNotes` (-> `model.notes`) keeps the row in sync;
        // `tickCounter` keeps the whole bar updating every second.
        _ = model.tickCounter
        return FlowingNotes(notes: model.openNotes) { note in
            model.resolveNote(note)
        }
    }

    // MARK: - Break

    private var breakBar: some View {
        HStack(spacing: Theme.Spacing.s4) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Pause")
                    .font(Theme.body(12))
                    .foregroundStyle(Theme.ColorToken.bg.opacity(0.7))
                Text("\(model.breakMinutes) Minuten für dich")
                    .font(Theme.body(12))
                    .foregroundStyle(Theme.ColorToken.bg.opacity(0.9))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Text(model.formatElapsed(model.breakRemainingSeconds))
                .font(Theme.display(Theme.focusBarTimeSize, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Theme.ColorToken.yellow)
                .lineLimit(1)
                .fixedSize()

            Button {
                model.skipBreak()
            } label: {
                Text("Pause überspringen")
            }
            .buttonStyle(BarOutlineButtonStyle())
        }
    }
}

// MARK: - Note chips

/// Dotted chips for the open distraction notes; tap resolves the note.
private struct FlowingNotes: View {
    let notes: [DistractionNote]
    let resolve: (DistractionNote) -> Void

    var body: some View {
        // The web wraps the chips (`flex-wrap`); with the few notes that are
        // realistic during one session a horizontal scroll is equivalent and
        // keeps the bar compact.
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.s2) {
                ForEach(notes, id: \.id) { note in
                    Button {
                        resolve(note)
                    } label: {
                        Text(note.text)
                            .font(Theme.body(12))
                            .foregroundStyle(Theme.ColorToken.bg.opacity(0.85))
                            .lineLimit(1)
                            .padding(.vertical, 4)
                            .padding(.horizontal, 10)
                            .overlay {
                                RoundedRectangle(cornerRadius: Theme.Radius.control)
                                    .strokeBorder(
                                        Theme.ColorToken.bg.opacity(0.4),
                                        style: StrokeStyle(lineWidth: 1, dash: [1, 2.2])
                                    )
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: Theme.touchTarget)
                }
            }
        }
    }
}

// MARK: - Bar button (web `.focus-bar__stop`)

/// Outline button in `--bg` on the ink background, min height 40.
private struct BarOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.body())
            .foregroundStyle(Theme.ColorToken.bg)
            .frame(minHeight: 40)
            .padding(.horizontal, Theme.Spacing.s4)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(Theme.ColorToken.bg, lineWidth: 1.5)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
