import SwiftUI
import LifeCore

/// Web reference: `web/src/views/CompassLostView.vue`.
/// "Ich habe den Faden verloren": strictly read-only. It shows the saved
/// "Warum", what has been achieved so far, the next milestone and the
/// "Kleiner Neustart" button. No inputs here.
struct CompassLostView: View {
    @Environment(AppModel.self) private var model

    @State private var restartHint = ""

    private var stats: CompassStatsRule.Stats { model.compassStats() }

    /// The saved custom question, or the default when none is saved
    /// (web: whyQuestion in the compass store).
    private static func question(_ saved: String?, default fallback: String) -> String {
        let trimmed = saved?.trimmingCharacters(in: .whitespaces) ?? ""
        return trimmed.isEmpty ? fallback : trimmed
    }

    private var fields: [(label: String, text: String)] {
        let entry = model.compassEntry
        return [
            (Self.question(entry?.whyStudyQuestion, default: "Warum mache ich xyz?"),
             entry?.whyStudy ?? ""),
            (Self.question(entry?.wantToReachQuestion, default: "Was will ich damit erreichen?"),
             entry?.wantToReach ?? ""),
            (Self.question(entry?.whatExcitedQuestion, default: "Was hat mich früher daran begeistert?"),
             entry?.whatExcited ?? ""),
        ]
    }

    private var hasAnyWhy: Bool {
        fields.contains { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            backHeader

            LDSection(title: "Mein Warum", isFirst: true) {
                if hasAnyWhy {
                    ForEach(fields, id: \.label) { field in
                        if !field.text.trimmingCharacters(in: .whitespaces).isEmpty {
                            VStack(alignment: .leading, spacing: Theme.Spacing.s1) {
                                Text(field.label)
                                    .font(Theme.body(Theme.FontSize.sm))
                                    .faint()
                                Text(field.text)
                            }
                            .padding(.bottom, Theme.Spacing.s3)
                        }
                    }
                } else {
                    Text("Du hast dein Warum noch nicht aufgeschrieben. Das ist genau der Moment dafür, sobald du wieder Schwung fühlst.")
                        .font(Theme.body())
                        .muted()
                        .padding(.bottom, Theme.Spacing.s3)
                }
                Button {
                    NotificationCenter.default.post(name: .init("openCompass"), object: nil)
                } label: {
                    Text("Im Kompass ansehen und ändern")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle())
            }

            LDSection(title: "Das habe ich schon geschafft") {
                if stats.focusMinutes > 0 || stats.questsCompleted > 0 || stats.longestStreak > 0 {
                    VStack(alignment: .leading, spacing: 0) {
                        statRow("\(Self.formatFocusTime(stats.focusMinutes)) Fokuszeit")
                        DottedRule()
                        statRow("\(stats.questsCompleted) erledigte Quests")
                        DottedRule()
                        statRow("Längste Serie: \(stats.longestStreak) Tage")
                    }
                } else {
                    MutedNote(text: "Es geht los, sobald du die erste Runde machst.")
                }
            }

            LDSection(title: "Nächste Wegmarke") {
                if let milestone = model.nextMilestone {
                    VStack(alignment: .leading, spacing: Theme.Spacing.s1) {
                        Text(milestone.title)
                            .font(Theme.body(weight: .semibold))
                        Text("\(Self.formatDate(milestone.date)) · \(Self.daysUntil(milestone.date)) \(Self.daysUntil(milestone.date) == 1 ? "Tag" : "Tage") bis dahin")
                            .font(Theme.body())
                            .muted()
                    }
                } else {
                    MutedNote(text: "Noch keine Wegmarke angelegt.")
                }
            }

            LDSection(title: "Kleiner Neustart") {
                VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                    Button {
                        restart()
                    } label: {
                        Text("Kleiner Neustart")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(LDButtonStyle(variant: .primary, minHeight: 48))
                    if !restartHint.isEmpty {
                        HStack(spacing: Theme.Spacing.s1) {
                            Text(restartHint)
                            Button {
                                NotificationCenter.default.post(name: .init("openCompass"), object: nil)
                            } label: {
                                Text("Zum Kompass")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Theme.ColorToken.ink)
                        }
                        .font(Theme.body(Theme.FontSize.sm))
                        .muted()
                    } else {
                        Text("15 Minuten mit einer Spaßaufgabe, ohne Pflicht.")
                            .font(Theme.body(Theme.FontSize.sm))
                            .faint()
                    }
                }
            }

            Text("Hält die fehlende Motivation über Wochen an, oder fühlt sich vieles leer an, kann die psychologische Studienberatung deiner Hochschule helfen. Sie ist meist kostenlos.")
                .font(Theme.body(Theme.FontSize.sm))
                .faint()
                .padding(.top, Theme.Spacing.s4)
        }
    }

    private var backHeader: some View {
        HStack(spacing: Theme.Spacing.s2) {
            Button {
                NotificationCenter.default.post(name: .init("closeCompass"), object: nil)
            } label: {
                Text("‹")
            }
            .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
            .frame(minWidth: Theme.touchTarget)
            ScreenTitle(text: "Ich habe den Faden verloren")
            Spacer()
            GuidedTourButton(steps: Self.tourSteps)
        }
    }

    private static let tourSteps = [
        GuidedTourStep(id: "why", title: "Mein Warum", section: "Mein Warum",
                       text: "Hier findest du deine Antworten wieder. Ändern kannst du sie im Kompass."),
        GuidedTourStep(id: "stats", title: "Das hast du schon geschafft", section: "Deine Erfolge",
                       text: "Fokuszeit, erledigte Quests und längste Serie stammen aus deinem Event-Log."),
        GuidedTourStep(id: "milestone", title: "Nächstes Zwischenziel", section: "Nächste Wegmarke",
                       text: "Hier siehst du dein nächstes Zwischenziel und die verbleibenden Tage."),
        GuidedTourStep(id: "restart", title: "Kleiner Neustart", section: "Kleiner Neustart",
                       text: "Starte auf Wunsch 15 Minuten Fokus mit einer Spaßaufgabe. Es gibt normale XP."),
    ]

    private func statRow(_ text: String) -> some View {
        Text(text)
            .font(Theme.body())
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
    }

    /// Web: `formatFocusTime` — session minutes are fractional; whole minutes.
    private static func formatFocusTime(_ minutes: Double) -> String {
        let total = Int(minutes.rounded())
        if total < 60 { return "\(total) Minuten" }
        let hours = total / 60
        let rest = total % 60
        return rest == 0 ? "\(hours) Stunden" : String(format: "%d:%02d Stunden", hours, rest)
    }

    private static func formatDate(_ date: String) -> String {
        guard let parsed = Dates.parseDateKey(date) else { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM yyyy"
        return formatter.string(from: parsed)
    }

    private static func daysUntil(_ date: String) -> Int {
        guard let target = Dates.parseDateKey(date) else { return 0 }
        let today = Dates.parseDateKey(Dates.dateKey(Date())) ?? Date()
        return max(0, Int(round(target.timeIntervalSince(today) / 86_400)))
    }

    /// Web: on success the web navigates to Heute — here the started focus
    /// round is visible in the focus bar at the top, so staying is enough.
    private func restart() {
        restartHint = ""
        if model.startRestart() == nil {
            restartHint = "Noch keine Spaßaufgaben. Lege eine im Kompass an."
        }
    }
}
