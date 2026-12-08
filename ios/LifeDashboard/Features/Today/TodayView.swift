import SwiftUI
import LifeCore

/// Web reference: `web/src/views/TodayView.vue` (incl. `FocusCard.vue`).
///
/// Navigation: tapping the "Quests" section title posts the `NotificationCenter`
/// notification with name `"openQuests"`; RootView listens for it and switches
/// to the Quests tab. The "Habit anlegen" button posts `"openProfile"`
/// accordingly (RootView can wire this up later, same pattern).
struct TodayView: View {
    @Environment(AppModel.self) private var model

    private static let maxVisibleHabits = 3

    // Web: welcome back state
    @State private var dismissedWelcome = false
    @State private var welcomeRestarted = false
    @State private var welcomeNoFunTasks = false
    // Web: habitsExpanded (rest of the habit list behind a toggle)
    @State private var habitsExpanded = false
    // Web: editingQuest (Quest bearbeiten über den Stift)
    @State private var editingQuest: Quest?
    // Web: splittingQuest (Kleiner machen an der nächsten Quest)
    @State private var splittingQuest: Quest?

    private static let tourSteps = [
        GuidedTourStep(id: "appointments", title: "Termine", section: "Termine",
                       text: "Hier stehen deine Termine für heute. Erholung und Zeit zu zweit kannst du abhaken, wenn sie stattgefunden haben."),
        GuidedTourStep(id: "forecast", title: "Wochenziele heute", section: "Wochenziel-Prognose",
                       text: "Die Rechnung zeigt, was heute noch nötig ist, um deine Wochenziele bis Sonntag zu erreichen."),
        GuidedTourStep(id: "quests", title: "Deine nächsten Aufgaben", section: "Quests",
                       text: "Hier siehst du deine offenen Quests. Über den Titel kommst du zu allen Aufgaben. Mit Kleiner machen teilst du eine zu große Aufgabe in einen winzigen ersten Schritt."),
        GuidedTourStep(id: "focus", title: "Fokus starten", section: "Fokus",
                       text: "Starte eine 15- oder 25-Minuten-Runde. Schon 5 Minuten zählen. Ablenkungen kannst du notieren, Punktabzüge gibt es nicht."),
        GuidedTourStep(id: "habits", title: "Routinen", section: "Habits",
                       text: "Hak deine Routinen ab. Freie Tage brechen keine Serie, und pro Woche gibt es einen Joker."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ScreenTitle(text: Self.todayLong)
                Spacer()
                GuidedTourButton(steps: Self.tourSteps)
            }

            if welcomeVisible {
                welcomeSection
            }

            LDSection(title: "Termine", isFirst: welcomeVisible ? false : true) {
                termineContent
            }

            LDSection(title: "Wochenziele heute") {
                forecastContent
            }

            LDSection(title: "Quests", titleAction: postOpenQuests) {
                questsContent
            }

            LDSection(title: "Habits") {
                habitsContent
            }

            LDSection(title: "Fokus") {
                FocusCard()
            }
        }
        .fullScreenCover(item: $editingQuest) { quest in
            QuestEditModal(
                quest: quest,
                onSave: { title, size, dueDate, categoryId in
                    model.updateQuest(quest, title: title, size: size,
                                      dueDate: dueDate, categoryId: categoryId)
                    editingQuest = nil
                },
                onClose: { editingQuest = nil }
            )
            .presentationBackground(.clear)
        }
        .fullScreenCover(item: $splittingQuest) { quest in
            QuestSplitModal(quest: quest, onClose: { splittingQuest = nil })
                .presentationBackground(.clear)
        }
    }

    // MARK: - Willkommen zurück (web: welcomeVisible)

    private var welcomeVisible: Bool {
        model.welcomeBack.showWelcome && !dismissedWelcome && !welcomeRestarted
    }

    private var welcomeSection: some View {
        LDSection(title: "Willkommen zurück", isFirst: true) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                Text("Willkommen zurück. Du kannst direkt wieder einsteigen — klein ist genug.")
                    .font(Theme.body())

                HStack(spacing: Theme.Spacing.s2) {
                    Button {
                        if model.startRestart() == nil {
                            welcomeNoFunTasks = true
                        } else {
                            welcomeRestarted = true
                        }
                    } label: {
                        Text("Kleiner Neustart")
                    }
                    .buttonStyle(LDButtonStyle(variant: .primary))

                    if !dueQuests.isEmpty {
                        Button {
                            model.postponeAllQuests()
                        } label: {
                            Text("Alle auf später verschieben")
                        }
                        .buttonStyle(LDButtonStyle())
                    }

                    Button {
                        dismissedWelcome = true
                    } label: {
                        Text("×")
                            .font(Theme.body(18))
                    }
                    .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: Theme.touchTarget))
                    .frame(minWidth: Theme.touchTarget)
                }

                if welcomeNoFunTasks {
                    Text("Du hast noch keine Spaßaufgaben. Leg eine im Kompass an.")
                        .font(Theme.body())
                        .muted()
                }
            }
        }
    }

    /// Open quests due today or earlier (web: `dueQuests`).
    private var dueQuests: [Quest] {
        CompassWelcomeRule.questsDueUntil(quests: model.quests, today: Dates.dateKey(Date()))
    }

    // MARK: - Wochenziel-Prognose (web: forecast)

    @ViewBuilder
    private var forecastContent: some View {
        if model.weeklyGoals.isEmpty {
            MutedNote(text: "Keine Wochenziele angelegt. In der Woche kannst du welche festlegen.")
        } else {
            let forecast = model.goalForecast
            if !forecast.items.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(forecast.items.enumerated()), id: \.element.title) { index, item in
                        if index > 0 { DottedRule() }
                        Text(AppModel.forecastLine(item))
                            .font(Theme.body())
                            .frame(maxWidth: .infinity, minHeight: Theme.touchTarget, alignment: .leading)
                            .padding(.vertical, Theme.Spacing.s2)
                    }
                }
            } else {
                MutedNote(text: "Alle Wochenziele für diese Woche sind geschafft.")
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

    // MARK: - Termine

    @ViewBuilder
    private var termineContent: some View {
        let blocks = model.blocksForDate(Dates.dateKey(Date()))
        if blocks.isEmpty {
            MutedNote(text: "Keine Termine heute — der Tag gehört dir.")
        } else {
            VStack(spacing: 0) {
                ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                    if index > 0 { DottedRule() }
                    blockRow(block)
                }
            }
        }
    }

    private func blockRow(_ block: ScheduleBlock) -> some View {
        HStack(spacing: Theme.Spacing.s3) {
            if block.category == .recovery || block.category == .couple {
                Button {
                    model.toggleDone(block)
                } label: {
                    Checkbox(checked: block.done, size: 20)
                        .frame(width: Theme.touchTarget, height: Theme.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            NumText(
                text: block.start, size: 14, weight: .semibold,
                color: block.done ? Theme.ColorToken.ink3 : Theme.ColorToken.ink
            )
            .frame(width: 48, alignment: .leading)
            .strikethrough(block.done)

            CategoryChip(label: Self.categoryLabel(for: block), dotColor: dotColor(for: block))

            if let title = block.title {
                Text(title)
                    .font(Theme.body())
                    .foregroundStyle(block.done ? Theme.ColorToken.ink3 : Theme.ColorToken.ink)
                    .strikethrough(block.done)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Spacer(minLength: 0)
            }

            if block.tentative {
                Text("Vorschlag")
                    .font(Theme.body(11))
                    .foregroundStyle(Theme.ColorToken.ink2)
                    .padding(.horizontal, Theme.Spacing.s2)
                    .padding(.vertical, 2)
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Radius.control)
                            .strokeBorder(Theme.ColorToken.ink3, style: StrokeStyle(lineWidth: 1, dash: [1, 2.2]))
                    }
            }
        }
        .padding(.vertical, Theme.Spacing.s2)
        .frame(minHeight: Theme.touchTarget, alignment: .center)
    }

    private static func categoryLabel(for block: ScheduleBlock) -> String {
        AppModel.scheduleCategories.first(where: { $0.id == block.category })?.label
            ?? block.category.rawValue
    }

    /// Web: uni=ink, study=ink-2, job=ink-3, recovery=yellow, couple=red;
    /// `block.color` (hex `#rrggbb`) overrides.
    private func dotColor(for block: ScheduleBlock) -> Color {
        if let color = block.color, let value = Self.parseHex(color) {
            return Color(hex: value)
        }
        switch block.category {
        case .uni: return Theme.ColorToken.ink
        case .study: return Theme.ColorToken.ink2
        case .job: return Theme.ColorToken.ink3
        case .recovery: return Theme.ColorToken.yellow
        case .couple: return Theme.ColorToken.red
        }
    }

    private static func parseHex(_ string: String) -> UInt32? {
        var hex = string
        if hex.hasPrefix("#") { hex.removeFirst() }
        return UInt32(hex, radix: 16)
    }

    // MARK: - Quests

    private static let maxVisibleQuests = 3

    @ViewBuilder
    private var questsContent: some View {
        let visible = Array(model.openQuests.prefix(Self.maxVisibleQuests))
        if !visible.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, quest in
                    if index > 0 { DottedRule() }
                    questRow(quest, isFirst: index == 0)
                }
            }
        } else {
            MutedNote(text: "Keine offenen Quests.")
            Button {
                postOpenQuests()
            } label: {
                Text("Quest anlegen")
            }
            .buttonStyle(LDButtonStyle())
            .padding(.top, Theme.Spacing.s3)
        }
    }

    private func questRow(_ quest: Quest, isFirst: Bool = false) -> some View {
        HStack(spacing: Theme.Spacing.s3) {
            Text(quest.title)
                .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                .foregroundStyle(Theme.ColorToken.ink)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            NumText(
                text: "+\(xp(for: quest.size))",
                weight: .semibold,
                color: Theme.ColorToken.red
            )

            if isFirst {
                Button {
                    splittingQuest = quest
                } label: {
                    Text("Kleiner machen")
                }
                .buttonStyle(LDButtonStyle())
                .accessibilityLabel("Kleiner machen: \(quest.title)")
            }

            Button {
                editingQuest = quest
            } label: {
                PencilIcon(size: 18)
                    .foregroundStyle(Theme.ColorToken.ink2)
                    .frame(width: Theme.touchTarget, height: Theme.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, Theme.Spacing.s2)
        .frame(minHeight: Theme.touchTarget, alignment: .center)
    }

    private func xp(for size: QuestSize) -> Int {
        switch size {
        case .small: return model.config.xp.questSmall
        case .medium: return model.config.xp.questMedium
        case .large: return model.config.xp.questLarge
        }
    }

    private func postOpenQuests() {
        NotificationCenter.default.post(name: .init("openQuests"), object: nil)
    }

    // MARK: - Habits

    /// Unchecked habits first (creation order), checked ones slide to the
    /// bottom. Collapsed only the first 3 are visible; the toggle reveals
    /// the rest (web: `orderedHabits`/`visibleHabits`).
    private var orderedHabits: [Habit] {
        let today = model.habitsToday
        return today.filter { !model.checkedToday($0.id) } + today.filter { model.checkedToday($0.id) }
    }

    private var visibleHabits: [Habit] {
        habitsExpanded ? orderedHabits : Array(orderedHabits.prefix(Self.maxVisibleHabits))
    }

    private var hiddenHabitCount: Int {
        max(0, orderedHabits.count - Self.maxVisibleHabits)
    }

    @ViewBuilder
    private var habitsContent: some View {
        let visible = visibleHabits
        if !visible.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, habit in
                    if index > 0 { DottedRule() }
                    habitRow(habit)
                }
            }
            if hiddenHabitCount > 0 {
                Button {
                    habitsExpanded.toggle()
                } label: {
                    Text(habitsExpanded ? "↑" : "↓ (+\(hiddenHabitCount))")
                }
                .buttonStyle(LDButtonStyle(variant: .ghost))
                .accessibilityLabel(habitsExpanded ? "Weniger Habits anzeigen" : "Weitere Habits anzeigen")
                .padding(.top, Theme.Spacing.s2)
            }
        } else if model.habits.isEmpty {
            MutedNote(text: "Noch keine Habits angelegt.")
            Button {
                NotificationCenter.default.post(name: .init("openProfile"), object: nil)
            } label: {
                Text("Habit anlegen")
            }
            .buttonStyle(LDButtonStyle())
            .padding(.top, Theme.Spacing.s3)
        } else {
            MutedNote(text: "Heute sind keine Habits fällig.")
        }
    }

    private func habitRow(_ habit: Habit) -> some View {
        let checked = model.checkedToday(habit.id)
        return HStack(spacing: Theme.Spacing.s3) {
            VStack(alignment: .leading, spacing: 0) {
                Text(habit.name)
                    .font(Theme.body())
                    .foregroundStyle(Theme.ColorToken.ink)
                    .lineLimit(1)
                streakText(habit)
            }

            Spacer(minLength: 0)

            HStack(spacing: Theme.Spacing.s2) {
                if !checked && model.jokersUsedThisWeek(habit.id) == 0 {
                    Button {
                        model.useJoker(habit)
                    } label: {
                        Text("Joker")
                    }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                }

                Button {
                    model.checkHabit(habit)
                } label: {
                    CheckIcon()
                }
                .buttonStyle(HabitCheckButtonStyle(isDone: checked))
                .accessibilityLabel("Habit abhaken: \(habit.name)")
                .accessibilityValue(checked ? "erledigt" : "offen")
            }
        }
        .padding(.vertical, Theme.Spacing.s2)
        .frame(minHeight: Theme.touchTarget, alignment: .center)
    }

    @ViewBuilder
    private func streakText(_ habit: Habit) -> some View {
        let streak = model.streakFor(habit)
        Text(streak > 0 ? "\(streak) Tage" : "noch kein Streak")
            .font(Theme.display(Theme.FontSize.sm))
            .faint()
    }

    // MARK: - FocusCard (web: FocusCard.vue)

    private struct FocusCard: View {
        @Environment(AppModel.self) private var model

        private var sortedModes: [(id: String, mode: AppConfig.FocusMode)] {
            model.config.focus.modes
                .map { (id: $0.key, mode: $0.value) }
                .sorted { $0.id < $1.id }
        }

        var body: some View {
            VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                HStack(spacing: Theme.Spacing.s2) {
                    ForEach(sortedModes, id: \.id) { entry in
                        modeChip(id: entry.id, mode: entry.mode)
                    }
                }

                Button {
                    model.requestStart()
                } label: {
                    Text("Fokus starten")
                        .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .action, minHeight: 52))

                Text("Schon 5 Minuten zählen. Abschweifen gibt keinen Punktabzug.")
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, Theme.Spacing.s2)
            }
        }

        private func modeChip(id: String, mode: AppConfig.FocusMode) -> some View {
            let isActive = model.mode == id
            return Button {
                model.mode = id
            } label: {
                Text("\(mode.focus)/\(mode.`break`)")
                    .font(Theme.display(Theme.FontSize.base, weight: isActive ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? Theme.ColorToken.red : Theme.ColorToken.ink)
                    .overlay {
                        if isActive {
                            RoundedRectangle(cornerRadius: Theme.Radius.control)
                                .strokeBorder(Theme.ColorToken.red, lineWidth: 1.5)
                        }
                    }
            }
            .buttonStyle(LDButtonStyle(minHeight: Theme.touchTarget))
        }
    }
}

// MARK: - Habit check button (web `.habit__check`)

/// Web `.habit__check`: 44×44 square, 1pt line border, checkmark icon;
/// done state gets the yellow fill.
private struct HabitCheckButtonStyle: ButtonStyle {
    let isDone: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ColorToken.ink)
            .frame(width: Theme.touchTarget, height: Theme.touchTarget)
            .background(isDone ? Theme.ColorToken.yellow : .clear)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(isDone ? Theme.ColorToken.yellow : Theme.ColorToken.line, lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
