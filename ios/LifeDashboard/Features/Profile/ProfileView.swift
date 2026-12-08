import SwiftUI
import UniformTypeIdentifiers
import LifeCore

/// Web reference: `web/src/views/ProfileView.vue`. Level, "Kleiner machen"
/// prompt editor, habit management, focus routine reminders and JSON backup/import.
struct ProfileView: View {
    @Environment(AppModel.self) private var model

    // Kleiner machen prompt editor
    @State private var splitDraft = SettingsStore.splitPrompts
    @State private var splitNewSuggestion = ""
    @State private var splitSaved = false
    // Habit form
    @State private var habitName = ""
    @State private var habitType: HabitType = .weekdays
    @State private var habitWeekdays: Set<Int> = [1, 3, 5]
    @State private var habitTarget = 4
    // Reminders form
    @State private var newReminder = ""
    @State private var habitReminderEnabled = false
    @State private var habitReminderTime = Date()
    // Backup
    @State private var showImporter = false

    /// Display order Monday first; stored value is 0 = Sunday .. 6 = Saturday.
    private static let weekdayChoices: [(label: String, value: Int)] = [
        ("Mo", 1), ("Di", 2), ("Mi", 3), ("Do", 4), ("Fr", 5), ("Sa", 6), ("So", 0),
    ]
    private static let allWeekdays: Set<Int> = [1, 2, 3, 4, 5, 6, 0]
    private static let maxReminders = 5
    private static let tourSteps = [
        GuidedTourStep(id: "compass", title: "Finde deinen Faden wieder", section: "Kompass",
                       text: "Der Kompass sammelt dein Warum, Zwischenziele und Spaßaufgaben."),
        GuidedTourStep(id: "level", title: "Level und Münzen", section: "Level",
                       text: "Fokusrunden, Quests und abgehakte Habits bringen XP. Je 10 XP erhältst du eine Münze."),
        GuidedTourStep(id: "kleiner-machen", title: "Kleiner machen", section: "Kleiner machen",
                       text: "Die Fragen und Vorschläge im „Kleiner machen“-Dialog passen wir hier an deine Aufgaben an."),
        GuidedTourStep(id: "habits", title: "Routinen", section: "Habits",
                       text: "Lege Habits mit festen Wochentagen oder einem Wochenziel wie 4 von 7 an."),
        GuidedTourStep(id: "habit-reminder", title: "Morgendliche Erinnerung", section: "Habits",
                       text: "Aktiviere eine tägliche Mitteilung für Tage mit offenen Habits. Die fünf kurzen Texte wechseln zufällig."),
        GuidedTourStep(id: "backup", title: "Backup", section: "Backup",
                       text: "Exportiere deine Daten als JSON-Datei und importiere ein Backup bei Bedarf wieder."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ScreenTitle(text: "Profil")
                Spacer()
                GuidedTourButton(steps: Self.tourSteps)
            }
            compassSection
            levelSection
            splitPromptsSection
            habitsSection
            habitNotificationSection
            remindersSection
            backupSection
        }

        .onAppear {
            splitDraft = model.splitPrompts
            compassHintVisible = !UserDefaults.standard.bool(forKey: "compassHintSeen")
            habitReminderEnabled = SettingsStore.habitReminderEnabled
            var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
            components.hour = SettingsStore.habitReminderHour
            components.minute = SettingsStore.habitReminderMinute
            habitReminderTime = Calendar.current.date(from: components) ?? Date()
        }
    }

    // MARK: - Compass (web: section "Kompass")

    @State private var compassHintVisible = false

    private var compassSection: some View {
        LDSection(title: "Kompass", isFirst: true) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                if compassHintVisible {
                    VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                        Text("Schreib dein Warum auf, solange du motiviert bist.")
                            .font(Theme.body())
                        Button {
                            dismissCompassHint()
                        } label: {
                            Text("Verstanden")
                        }
                        .buttonStyle(LDButtonStyle(variant: .ghost))
                    }
                }
                Button {
                    NotificationCenter.default.post(name: .init("openCompassLost"), object: nil)
                } label: {
                    Text("Ich habe den Faden verloren")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle())
                Button {
                    NotificationCenter.default.post(name: .init("openCompass"), object: nil)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Kompass")
                                .font(Theme.body())
                                .foregroundStyle(Theme.ColorToken.ink)
                            Text("Mein Warum, Wegmarken, kleiner Neustart")
                                .font(Theme.body(Theme.FontSize.sm))
                                .faint()
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, minHeight: Theme.touchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Web: one-time hint on first profile visit ("compassHintSeen" setting).
    private func dismissCompassHint() {
        compassHintVisible = false
        UserDefaults.standard.set(true, forKey: "compassHintSeen")
    }

    // MARK: - Level

    private var levelSection: some View {
        LDSection(title: "Level", isFirst: compassHintVisible ? false : true) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                HStack(spacing: Theme.Spacing.s3) {
                    Text("Level \(model.level.level)")
                        .font(Theme.display(Theme.FontSize.sm, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.bg)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 2)
                        .background(Theme.ColorToken.ink)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
                    NumText(
                        text: "\(model.xp) XP",
                        weight: .semibold,
                        color: Theme.ColorToken.ink2
                    )
                    Spacer()
                    NumText(
                        text: "\(model.coins) Münzen",
                        weight: .semibold,
                        color: Theme.ColorToken.red
                    )
                }
                LevelBar(
                    progress: model.level.xpForNextLevel == 0
                        ? 0
                        : Double(model.level.xpIntoLevel) / Double(model.level.xpForNextLevel)
                )
                Text("\(model.level.xpIntoLevel)/\(model.level.xpForNextLevel) XP bis Level \(model.level.level + 1)")
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
                Text(weekGoalsLine)
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
            }
        }
    }

    private var weekGoalsLine: String {
        let titles = model.weeklyGoals.map { $0.title }
        guard !titles.isEmpty else { return "Wochenziele: keine" }
        return "Wochenziele: \(titles.joined(separator: " · "))"
    }

    // MARK: - Kleiner machen (web: section "Kleiner machen anpassen")

    private var splitPromptsSection: some View {
        LDSection(title: "Kleiner machen") {
            VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                MutedNote(text: "Die Fragen und Vorschläge im „Kleiner machen“-Dialog kannst du hier anpassen.")
                splitField(label: "Frage 1", binding: $splitDraft.question1.text)
                Text("Vorschläge zur ersten Frage")
                    .font(Theme.body(Theme.FontSize.sm))
                    .foregroundStyle(Theme.ColorToken.ink2)
                ForEach(splitDraft.question1.suggestions.indices, id: \.self) { index in
                    HStack(spacing: Theme.Spacing.s2) {
                        FieldBox {
                            TextField("Vorschlag \(index + 1)", text: $splitDraft.question1.suggestions[index])
                        }
                        Button("×") { splitDraft.question1.suggestions.remove(at: index) }
                            .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                            .frame(minWidth: Theme.touchTarget)
                    }
                }
                HStack(spacing: Theme.Spacing.s2) {
                    FieldBox {
                        TextField("Neuer Vorschlag", text: $splitNewSuggestion)
                            .onSubmit(addSplitSuggestion)
                    }
                    Button("Hinzufügen") { addSplitSuggestion() }
                        .buttonStyle(LDButtonStyle())
                }
                splitField(label: "Frage 2 (Dauer)", binding: $splitDraft.question2.text)
                splitField(label: "Antwort „Ja“", binding: $splitDraft.question2.yes)
                splitField(label: "Button „Noch kleiner“", binding: $splitDraft.question2.smaller)
                splitField(label: "Nachfrage „Noch kleiner“", binding: $splitDraft.question2.smallerPrompt)
                splitField(label: "Frage 3 (danach)", binding: $splitDraft.question3.text)
                splitField(label: "Button „Überspringen“", binding: $splitDraft.question3.skip)
                HStack(spacing: Theme.Spacing.s2) {
                    Button("Speichern") { saveSplitPrompts() }
                        .buttonStyle(LDButtonStyle())
                    Button("Zurücksetzen") {
                        model.resetSplitPrompts()
                        splitDraft = model.splitPrompts
                    }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
                    if splitSaved {
                        Text("Gespeichert.")
                            .font(Theme.body(Theme.FontSize.sm))
                            .faint()
                    }
                }
            }
        }
    }

    private func splitField(label: String, binding: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s1) {
            Text(label)
                .font(Theme.body(Theme.FontSize.sm))
                .foregroundStyle(Theme.ColorToken.ink2)
            FieldBox {
                TextField(label, text: binding)
            }
        }
    }

    private func addSplitSuggestion() {
        let trimmed = splitNewSuggestion.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        splitDraft.question1.suggestions.append(trimmed)
        splitNewSuggestion = ""
    }

    private func saveSplitPrompts() {
        model.saveSplitPrompts(splitDraft)
        splitDraft = model.splitPrompts
        splitSaved = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            splitSaved = false
        }
    }

    // MARK: - Habits

    private var habitsSection: some View {
        LDSection(title: "Habits") {
            VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                ForEach(model.habits) { habit in
                    habitRow(habit)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                    FieldBox {
                        TextField("Neues Habit, z. B. Bewegung", text: $habitName)
                    }
                    HStack(spacing: Theme.Spacing.s4) {
                        radioOption("Feste Tage", selected: habitType == .weekdays) {
                            habitType = .weekdays
                        }
                        radioOption("Wochenziel", selected: habitType == .weeklyTarget) {
                            habitType = .weeklyTarget
                        }
                    }
                    if habitType == .weekdays {
                        weekdayChips
                    } else {
                        HStack(spacing: Theme.Spacing.s2) {
                            Text("Ziel pro Woche:")
                                .font(Theme.body())
                                .muted()
                            FieldBox {
                                TextField("4", value: $habitTarget, format: .number)
                                .font(Theme.display(Theme.FontSize.input))
                                .multilineTextAlignment(.trailing)
                            }
                            .frame(maxWidth: 80)
                        }
                    }
                    Button("Habit anlegen") { addHabit() }
                        .buttonStyle(LDButtonStyle(variant: .primary))
                }
            }
        }
    }

    private func habitRow(_ habit: Habit) -> some View {
        HStack(spacing: Theme.Spacing.s2) {
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(Theme.body())
                    .foregroundStyle(Theme.ColorToken.ink)
                    .lineLimit(1)
                Text(habitDetail(habit))
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
            }
            Spacer()
            Button("×") { model.deleteHabit(habit) }
                .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                .frame(minWidth: Theme.touchTarget)
        }
        .frame(minHeight: Theme.touchTarget)
        .padding(.vertical, Theme.Spacing.s2)
    }

    private func habitDetail(_ habit: Habit) -> String {
        let days: String
        if habit.type == .weekdays {
            days = habit.weekdays
                .filter { (0...6).contains($0) }
                .map { AppModel.weekdayLabels[$0] }
                .joined(separator: " ")
        } else {
            days = "\(habit.targetPerWeek) von 7"
        }
        return "\(days) · \(model.streakFor(habit)) Tage"
    }

    private var weekdayChips: some View {
        let allSelected = habitWeekdays.count == 7
        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8),
            spacing: 6
        ) {
            weekdayChip(allSelected ? "Keine" : "Alle", active: allSelected) {
                habitWeekdays = allSelected ? [] : Self.allWeekdays
            }
            ForEach(Self.weekdayChoices, id: \.value) { choice in
                weekdayChip(choice.label, active: habitWeekdays.contains(choice.value)) {
                    toggleWeekday(choice.value)
                }
            }
        }
    }

    private func toggleWeekday(_ day: Int) {
        if habitWeekdays.contains(day) {
            habitWeekdays.remove(day)
        } else {
            habitWeekdays.insert(day)
        }
    }

    /// Web `.weekday-chip`: standard button outline, active = red border + red text.
    private func weekdayChip(_ label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Theme.body(13, weight: active ? .semibold : .regular))
                .foregroundStyle(active ? Theme.ColorToken.red : Theme.ColorToken.ink)
                .frame(maxWidth: .infinity, minHeight: 40)
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(
                            active ? Theme.ColorToken.red : Theme.ColorToken.ink,
                            lineWidth: 1.5
                        )
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        }
        .buttonStyle(.plain)
    }

    /// Custom radio: 22pt circle, checked = red inner dot.
    private func radioOption(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.s2) {
                ZStack {
                    Circle().strokeBorder(Theme.ColorToken.ink, lineWidth: 1.5)
                    if selected {
                        Circle()
                            .fill(Theme.ColorToken.red)
                            .frame(width: 8, height: 8)
                    }
                }
                .frame(width: 22, height: 22)
                Text(label)
                    .font(Theme.body())
                    .foregroundStyle(Theme.ColorToken.ink2)
            }
        }
        .buttonStyle(.plain)
        .frame(minHeight: Theme.touchTarget)
    }

    private func addHabit() {
        let trimmed = habitName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let target = min(7, max(1, habitTarget))
        model.addHabit(
            name: trimmed,
            type: habitType,
            weekdays: habitType == .weekdays ? Array(habitWeekdays) : [],
            targetPerWeek: habitType == .weeklyTarget ? target : 0
        )
        habitName = ""
    }

    private var habitNotificationSection: some View {
        LDSection(title: "Habit-Erinnerung") {
            VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                Toggle("Morgens an Habits erinnern", isOn: $habitReminderEnabled)
                    .font(Theme.body())
                    .tint(Theme.ColorToken.red)
                    .onChange(of: habitReminderEnabled) { _, enabled in
                        guard enabled != SettingsStore.habitReminderEnabled else { return }
                        updateHabitReminder()
                    }

                if habitReminderEnabled {
                    DatePicker("Uhrzeit", selection: $habitReminderTime, displayedComponents: .hourAndMinute)
                        .font(Theme.body())
                        .environment(\.locale, Locale(identifier: "de_DE"))
                        .onChange(of: habitReminderTime) { _, _ in updateHabitReminder() }
                    Text("Du erhältst an Tagen mit offenen Habits eine Mitteilung. Die fünf Texte wechseln zufällig.")
                        .font(Theme.body(Theme.FontSize.sm))
                        .faint()
                } else {
                    Text("Lege eine Uhrzeit fest und lass dich morgens an offene Habits erinnern.")
                        .font(Theme.body(Theme.FontSize.sm))
                        .faint()
                }

                if !model.habitNotificationStatus.isEmpty {
                    Text(model.habitNotificationStatus)
                        .font(Theme.body(Theme.FontSize.sm))
                        .muted()
                }
            }
        }
    }

    private func updateHabitReminder() {
        let time = Calendar.current.dateComponents([.hour, .minute], from: habitReminderTime)
        Task {
            let configured = await model.configureHabitReminder(
                enabled: habitReminderEnabled,
                hour: time.hour ?? 8,
                minute: time.minute ?? 0
            )
            if habitReminderEnabled && !configured {
                habitReminderEnabled = false
            }
        }
    }

    // MARK: - Focus routine

    private var remindersSection: some View {
        LDSection(title: "Fokus-Routine") {
            VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                Text("Diese Checkboxen erscheinen vor jeder Fokusrunde.")
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
                ForEach(Array(model.reminders.enumerated()), id: \.offset) { index, reminder in
                    HStack(spacing: Theme.Spacing.s2) {
                        Checkbox(checked: true, size: 16)
                        Text(reminder)
                            .font(Theme.body())
                            .lineLimit(1)
                        Spacer()
                        Button("×") { deleteReminder(index) }
                            .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                            .frame(minWidth: Theme.touchTarget)
                    }
                    .frame(minHeight: Theme.touchTarget)
                }
                if model.reminders.count < Self.maxReminders {
                    HStack(spacing: Theme.Spacing.s2) {
                        FieldBox {
                            TextField("Neue Erinnerung", text: $newReminder)
                        }
                        Button("Hinzufügen") { addReminder() }
                            .buttonStyle(LDButtonStyle(isDisabled: newReminder.trimmingCharacters(in: .whitespaces).isEmpty))
                            .disabled(newReminder.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                Text("\(model.reminders.count)/\(Self.maxReminders) Erinnerungen")
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
            }
        }
    }

    private func addReminder() {
        let trimmed = newReminder.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, model.reminders.count < Self.maxReminders else { return }
        model.saveReminders(model.reminders + [trimmed])
        newReminder = ""
    }

    private func deleteReminder(_ index: Int) {
        var next = model.reminders
        guard next.indices.contains(index) else { return }
        next.remove(at: index)
        model.saveReminders(next)
    }

    // MARK: - Backup

    /// Writes the current export into a temporary file for the share sheet.
    private var exportURL: URL? {
        guard let json = model.exportJson() else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("life-dashboard-export.json")
        try? json.data(using: .utf8)?.write(to: url, options: .atomic)
        return url
    }

    private var backupSection: some View {
        LDSection(title: "Backup") {
            VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                Text("Export sichert alle Daten inklusive Ereignis-Log (Schema-Version 3). Import ersetzt die aktuellen Daten.")
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
                HStack(spacing: Theme.Spacing.s2) {
                    if let url = exportURL {
                        ShareLink(item: url, preview: SharePreview("life-dashboard-export.json")) {
                            Text("Export")
                        }
                        .buttonStyle(LDButtonStyle())
                    } else {
                        Button("Export") {}
                            .buttonStyle(LDButtonStyle(isDisabled: true))
                            .disabled(true)
                    }
                    Button("Import") { showImporter = true }
                        .buttonStyle(LDButtonStyle())
                }
                if !model.backupMessage.isEmpty {
                    Text(model.backupMessage)
                        .font(Theme.body(Theme.FontSize.sm))
                        .muted()
                }
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json]
        ) { result in
            importBackup(result)
        }
    }

    private func importBackup(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) else {
            model.backupMessage = "Import fehlgeschlagen: ungültige Datei."
            return
        }
        _ = model.importJson(text)
    }
}

// MARK: - Level bar

/// Web `.level-bar`: 8pt capsule, `bg-raised` surface, 1pt `line` border,
/// yellow fill (energy color).
struct LevelBar: View {
    var progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Theme.ColorToken.bgRaised)
                Rectangle()
                    .fill(Theme.ColorToken.yellow)
                    .frame(width: proxy.size.width * min(max(progress, 0), 1))
            }
        }
        .frame(height: 8)
        .overlay(Capsule().strokeBorder(Theme.ColorToken.line, lineWidth: 1))
        .clipShape(Capsule())
        .animation(.easeOut(duration: 0.3), value: progress)
    }
}

// MARK: - Shared small helpers (private to this file)

/// Input-like box: `bg-raised` surface, 1pt `line` border, 44pt height.
private struct FieldBox<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 0) {
            content
        }
        .padding(.horizontal, Theme.Spacing.s2)
        .frame(minHeight: Theme.touchTarget)
        .frame(maxWidth: .infinity)
        .background(Theme.ColorToken.bgRaised)
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(Theme.ColorToken.line, lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}
