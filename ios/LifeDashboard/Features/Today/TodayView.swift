import SwiftUI

/// Web reference: `web/src/views/TodayView.vue`. Data layer follows in step 4;
/// empty states and texts are already verbatim from the web.
struct TodayView: View {
    @State private var selectedMode = "15/5"
    private let modes = ["15/5", "25/5"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenTitle(text: Self.todayLong)

            LDSection(title: "Termine", isFirst: true) {
                MutedNote(text: "Keine Termine heute — der Tag gehört dir.")
            }

            LDSection(title: "Quests") {
                MutedNote(text: "Keine offenen Quests.")
            }

            LDSection(title: "Habits") {
                MutedNote(text: "Noch keine Habits angelegt.")
            }

            LDSection(title: "Fokus") {
                FocusCard(selectedMode: $selectedMode, modes: modes)
            }
        }
    }

    /// Web: `new Date().toLocaleDateString('de-DE', { weekday: 'long', day: 'numeric', month: 'long' })`
    private static var todayLong: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM"
        return formatter.string(from: Date())
    }
}

/// Web reference: `web/src/components/FocusCard.vue`.
/// Mode chips (web `.mode-chip`), one red action button, the web hint below.
struct FocusCard: View {
    @Binding var selectedMode: String
    let modes: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
            HStack(spacing: Theme.Spacing.s2) {
                ForEach(modes, id: \.self) { mode in
                    Button {
                        selectedMode = mode
                    } label: {
                        Text(mode)
                            .font(Theme.display(Theme.FontSize.base))
                            .monospacedDigit()
                            .foregroundStyle(selectedMode == mode ? Theme.ColorToken.red : Theme.ColorToken.ink)
                    }
                    .buttonStyle(
                        LDButtonStyle(
                            minHeight: 40,
                            isDisabled: false
                        )
                    )
                    .overlay {
                        if selectedMode == mode {
                            RoundedRectangle(cornerRadius: Theme.Radius.control)
                                .strokeBorder(Theme.ColorToken.red, lineWidth: 1.5)
                        }
                    }
                }
            }

            Button {
                // Timer follows in step 5 of IOS_PLAN.md.
            } label: {
                Text("Fokus starten")
            }
            .buttonStyle(LDButtonStyle(variant: .action))

            Text("Schon 5 Minuten zählen. Abschweifen gibt keinen Punktabzug.")
                .font(Theme.body(Theme.FontSize.sm))
                .faint()
        }
    }
}
