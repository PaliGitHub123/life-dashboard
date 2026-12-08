import SwiftUI
import LifeCore

/// Web reference: `web/src/views/CompassView.vue`.
/// Mein Warum (three fields, saved per field), "Das habe ich schon geschafft"
/// (computed from the event log), Wegmarken, Kleiner Neustart (random fun
/// task + 15-minute focus round) and the counseling note.
struct CompassView: View {
    @Environment(AppModel.self) private var model

    // Mein Warum drafts; each field is saved on its own for the later
    // field-level sync (web: whyStudy, wantToReach, whatExcited).
    @State private var whyStudy = ""
    @State private var wantToReach = ""
    @State private var whatExcited = ""

    // Editable questions (web: editingQuestion, questionDraft). An empty
    // saved question means the default wording applies.
    @State private var editingQuestion: CompassField?
    @State private var questionDraft = ""

    private static let defaultQuestions: [CompassField: String] = [
        .whyStudy: "Warum mache ich xyz?",
        .wantToReach: "Was will ich damit erreichen?",
        .whatExcited: "Was hat mich früher daran begeistert?",
    ]

    /// The saved custom question, or the default when none is saved.
    private func questionLabel(_ field: CompassField) -> String {
        let saved: String?
        switch field {
        case .whyStudy: saved = model.compassEntry?.whyStudyQuestion
        case .wantToReach: saved = model.compassEntry?.wantToReachQuestion
        case .whatExcited: saved = model.compassEntry?.whatExcitedQuestion
        default: saved = nil
        }
        let trimmed = saved?.trimmingCharacters(in: .whitespaces) ?? ""
        return trimmed.isEmpty ? (Self.defaultQuestions[field] ?? "") : trimmed
    }

    private static let whyFields: [CompassField] = [.whyStudy, .wantToReach, .whatExcited]

    // Wegmarken form (web: milestoneTitle, milestoneDate, milestoneKind)
    @State private var milestoneTitle = ""
    @State private var milestoneDate = Date()
    @State private var milestoneKind: MilestoneKind = .semester

    // Kleiner Neustart (web: restartMessage)
    @State private var restartMessage = ""
    // Spaßaufgaben form (web: funTaskTitle, funTaskError)
    @State private var funTaskTitle = ""
    @State private var funTaskError = ""

    private static let kindLabels: [(id: MilestoneKind, label: String)] = [
        (.semester, "Semester"), (.exam, "Prüfung"), (.job, "Job"), (.goal, "Ziel"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            backHeader

            LDSection(title: "Mein Warum", isFirst: true) {
                ForEach(Self.whyFields, id: \.rawValue) { field in
                    if editingQuestion == field {
                        questionEditForm(field)
                    } else {
                        whyField(field: field,
                                 onCommit: { model.saveCompassField(field, text: $0) })
                    }
                }
                Text("Änderungen werden sofort gespeichert. Über den Stift passt du die Fragen an.")
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
            }

            LDSection(title: "Das habe ich schon geschafft") {
                statsContent
            }

            LDSection(title: "Wegmarken") {
                milestonesContent
            }

            LDSection(title: "Kleiner Neustart") {
                restartContent
            }

            LDSection(title: "Beratungshinweis") {
                Text("Hält die fehlende Motivation über Wochen an, oder fühlt sich vieles leer an, kann die psychologische Studienberatung deiner Hochschule helfen. Sie ist meist kostenlos.")
                    .font(Theme.body(Theme.FontSize.sm))
                    .faint()
            }
        }
        .onAppear(perform: fillFromEntry)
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
            ScreenTitle(text: "Kompass")
            Spacer()
            GuidedTourButton(steps: Self.tourSteps)
        }
    }

    private static let tourSteps = [
        GuidedTourStep(id: "why", title: "Mein Warum", section: "Mein Warum",
                       text: "Beantworte die drei Fragen, solange du motiviert bist. Über den Stift neben jeder Frage passt du die Frage an. Alles jederzeit änderbar."),
        GuidedTourStep(id: "stats", title: "Das hast du schon geschafft", section: "Deine Erfolge",
                       text: "Fokuszeit, erledigte To-dos und längste Serie werden aus deinen Ereignissen berechnet."),
        GuidedTourStep(id: "milestones", title: "Zwischenziele", section: "Wegmarken",
                       text: "Halte Etappen wie Semester, Prüfungen oder ein Wunschziel fest. Einträge kannst du später bearbeiten."),
        GuidedTourStep(id: "restart", title: "Kleiner Neustart", section: "Kleiner Neustart",
                       text: "Lege Spaßaufgaben an und starte eine zufällige Aufgabe für 15 Minuten Fokus."),
    ]

    // MARK: - Mein Warum

    private func whyField(field: CompassField, onCommit: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
            HStack(spacing: Theme.Spacing.s1) {
                Text(questionLabel(field))
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    questionDraft = savedQuestion(for: field)
                    editingQuestion = field
                } label: {
                    PencilIcon()
                        .foregroundStyle(Theme.ColorToken.ink2)
                        .frame(width: Theme.touchTarget, height: Theme.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Frage bearbeiten: \(questionLabel(field))")
            }
            TextField("", text: answerBinding(field), axis: .vertical)
                .lineLimit(3...6)
                .onSubmit { onCommit(answerText(field)) }
                .ldField()
        }
        .padding(.bottom, Theme.Spacing.s3)
    }

    /// The edit form for one question: text field, save and cancel.
    private func questionEditForm(_ field: CompassField) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
            TextField("Frage anpassen", text: $questionDraft, axis: .vertical)
                .lineLimit(1...3)
                .onSubmit { saveQuestion(field) }
                .ldField()
            HStack(spacing: Theme.Spacing.s2) {
                Button {
                    saveQuestion(field)
                } label: {
                    Text("Speichern").frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .primary))
                Button {
                    editingQuestion = nil
                } label: {
                    Text("×")
                }
                .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                .frame(minWidth: Theme.touchTarget)
                .accessibilityLabel("Frage bearbeiten abbrechen")
            }
        }
        .padding(.bottom, Theme.Spacing.s3)
    }

    private func saveQuestion(_ field: CompassField) {
        model.saveCompassField(questionField(for: field),
                               text: questionDraft.trimmingCharacters(in: .whitespaces))
        editingQuestion = nil
    }

    /// The question field belonging to a why field.
    private func questionField(for field: CompassField) -> CompassField {
        switch field {
        case .whyStudy: return .whyStudyQuestion
        case .wantToReach: return .wantToReachQuestion
        case .whatExcited: return .whatExcitedQuestion
        default: return field
        }
    }

    private func savedQuestion(for field: CompassField) -> String {
        switch field {
        case .whyStudy: return model.compassEntry?.whyStudyQuestion ?? ""
        case .wantToReach: return model.compassEntry?.wantToReachQuestion ?? ""
        case .whatExcited: return model.compassEntry?.whatExcitedQuestion ?? ""
        default: return ""
        }
    }

    /// Binding between the draft state and one why field.
    private func answerBinding(_ field: CompassField) -> Binding<String> {
        switch field {
        case .whyStudy: return $whyStudy
        case .wantToReach: return $wantToReach
        case .whatExcited: return $whatExcited
        default: return .constant("")
        }
    }

    private func answerText(_ field: CompassField) -> String {
        switch field {
        case .whyStudy: return whyStudy
        case .wantToReach: return wantToReach
        case .whatExcited: return whatExcited
        default: return ""
        }
    }

    private func fillFromEntry() {
        let entry = model.compassEntry
        if whyStudy.isEmpty { whyStudy = entry?.whyStudy ?? "" }
        if wantToReach.isEmpty { wantToReach = entry?.wantToReach ?? "" }
        if whatExcited.isEmpty { whatExcited = entry?.whatExcited ?? "" }
    }

    // MARK: - Das habe ich schon geschafft

    @ViewBuilder
    private var statsContent: some View {
        let stats = model.compassStats()
        let empty = stats.focusMinutes == 0 && stats.questsCompleted == 0 && stats.longestStreak == 0
        if empty {
            MutedNote(text: "Es geht los, sobald du die erste Runde machst.")
        } else {
            VStack(spacing: Theme.Spacing.s4) {
                stat(label: "Fokusstunden", value: Self.focusHours(stats.focusMinutes))
                stat(label: "Erledigte To-dos", value: "\(stats.questsCompleted)")
                stat(label: "Längste Serie", value: "\(stats.longestStreak) Tage")
                stat(label: "Seit dem ersten Eintrag", value: "\(stats.daysSinceFirstEntry) Tage")
            }
        }
    }

    private func stat(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(Theme.body(Theme.FontSize.sm))
                .faint()
            NumText(text: value, size: Theme.FontSize.lg, weight: .semibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Web: `(Math.round(minutes / 6) / 10).toLocaleString('de-DE')`.
    private static func focusHours(_ minutes: Double) -> String {
        let rounded = (round(minutes / 6) / 10)
        return String(format: "%.1f", rounded).replacingOccurrences(of: ".", with: ",")
    }

    // MARK: - Wegmarken

    @ViewBuilder
    private var milestonesContent: some View {
        if model.milestones.isEmpty {
            MutedNote(text: "Noch keine Wegmarken.")
        } else {
            VStack(spacing: 0) {
                ForEach(Array(model.milestones.enumerated()), id: \.element.id) { index, milestone in
                    if index > 0 { DottedRule() }
                    milestoneRow(milestone)
                }
            }
            .padding(.bottom, Theme.Spacing.s3)
        }
        VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
            FieldBox {
                TextField("z. B. drittes Semester", text: $milestoneTitle)
            }
            FieldBox {
                DatePicker("", selection: $milestoneDate, displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.compact)
            }
            FieldBox {
                Picker("", selection: $milestoneKind) {
                    ForEach(Self.kindLabels, id: \.id) { kind in
                        Text(kind.label).tag(kind.id)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
            Button {
                if model.addMilestone(title: milestoneTitle,
                                      date: Dates.dateKey(milestoneDate),
                                      kind: milestoneKind) {
                    milestoneTitle = ""
                    milestoneKind = .semester
                }
            } label: {
                Text("Hinzufügen")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(LDButtonStyle(isDisabled: milestoneTitle.trimmingCharacters(in: .whitespaces).isEmpty))
            .disabled(milestoneTitle.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    private func milestoneRow(_ milestone: Milestone) -> some View {
        let isNext = model.nextMilestone?.id == milestone.id
        let isDone = milestone.doneAt != nil
        return HStack(spacing: Theme.Spacing.s2) {
            if isNext {
                Circle()
                    .fill(Theme.ColorToken.red)
                    .frame(width: 5, height: 5)
            }
            Button {
                model.setMilestoneDone(milestone, done: !isDone)
            } label: {
                Checkbox(checked: isDone, size: 20)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text(milestone.title)
                .font(Theme.body(weight: isNext ? .semibold : .regular))
                .foregroundStyle(isDone ? Theme.ColorToken.ink3 : Theme.ColorToken.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            CategoryChip(label: Self.label(for: milestone.kind), dotColor: Theme.ColorToken.ink3)

            VStack(alignment: .trailing, spacing: 0) {
                NumText(text: Self.formatDate(milestone.date), size: Theme.FontSize.sm,
                        color: Theme.ColorToken.ink2)
                if !isDone {
                    Text(Self.daysLabel(milestone.date))
                        .font(Theme.body(Theme.FontSize.sm))
                        .muted()
                }
            }

            Button {
                model.deleteMilestone(milestone)
            } label: {
                Text("×")
            }
            .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
            .frame(minWidth: Theme.touchTarget)
        }
        .padding(.vertical, Theme.Spacing.s2)
        .frame(minHeight: Theme.touchTarget)
    }

    private static func label(for kind: MilestoneKind) -> String {
        kindLabels.first { $0.id == kind }?.label ?? kind.rawValue
    }

    /// Web: `new Date(date).toLocaleDateString('de-DE', { day: 'numeric', month: 'short', year: 'numeric' })`.
    private static func formatDate(_ date: String) -> String {
        guard let parsed = Dates.parseDateKey(date) else { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM yyyy"
        return formatter.string(from: parsed)
    }

    /// Web: `daysLabel(date)` — morgen/heute/in N Tagen/gestern/vor N Tagen.
    private static func daysLabel(_ date: String) -> String {
        guard let target = Dates.parseDateKey(date) else { return "" }
        let today = Dates.parseDateKey(Dates.dateKey(Date())) ?? Date()
        let days = Int(round(target.timeIntervalSince(today) / 86_400))
        if days == 1 { return "morgen" }
        if days == 0 { return "heute" }
        if days > 1 { return "in \(days) Tagen" }
        if days == -1 { return "gestern" }
        return "vor \(-days) Tagen"
    }

    // MARK: - Kleiner Neustart

    private var restartContent: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
            Text("Eine zufällige Spaßaufgabe und 15 Minuten Fokus — ohne Pflicht, mit den normalen XP.")
                .font(Theme.body(Theme.FontSize.sm))
                .faint()

            Button {
                let task = model.startRestart()
                restartMessage = task == nil
                    ? "Noch keine Spaßaufgabe vorhanden. Leg zuerst eine an."
                    : "Los geht's: \(task!.title) — 15 Minuten, ohne Pflicht."
            } label: {
                Text("Kleiner Neustart")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(LDButtonStyle(variant: .primary))

            if !restartMessage.isEmpty {
                Text(restartMessage)
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
            }

            if model.funTasks.isEmpty {
                MutedNote(text: "Noch keine Spaßaufgaben.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(model.funTasks.enumerated()), id: \.element.id) { index, task in
                        if index > 0 { DottedRule() }
                        funTaskRow(task)
                    }
                }
                .padding(.bottom, Theme.Spacing.s3)
            }

            HStack(spacing: Theme.Spacing.s2) {
                FieldBox {
                    TextField("z. B. Mit einer kleinen Idee spielen", text: $funTaskTitle)
                }
                Button {
                    addFunTask()
                } label: {
                    Text("Hinzufügen")
                }
                .buttonStyle(LDButtonStyle(isDisabled: funTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty))
                .disabled(funTaskTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if !funTaskError.isEmpty {
                Text(funTaskError)
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
            }
        }
    }

    private func funTaskRow(_ task: FunTask) -> some View {
        HStack(spacing: Theme.Spacing.s2) {
            Text(task.title)
                .font(Theme.body())
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                model.deleteFunTask(task)
            } label: {
                Text("×")
            }
            .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
            .frame(minWidth: Theme.touchTarget)
        }
        .frame(minHeight: Theme.touchTarget)
        .padding(.vertical, Theme.Spacing.s2)
    }

    private func addFunTask() {
        if model.addFunTask(title: funTaskTitle) {
            funTaskTitle = ""
            funTaskError = ""
        } else {
            funTaskError = "Titel: 1 bis 80 Zeichen."
        }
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
