import SwiftUI
import LifeCore

/// Web reference: `web/src/views/WeekView.vue` (mobile day-pager variant).
/// Header with week navigation, weekly goals, block form and a single-day
/// calendar grid with absolute positioned events.
struct WeekView: View {
    @Environment(AppModel.self) private var model

    @State private var weekOffset = 0
    @State private var mobileDay = Dates.weekdayMondayOffset(Dates.dateKey(Date()))

    // Block form (web: showForm, editingBlockId, form*)
    @State private var showForm = false
    @State private var editingBlockId: String?
    @State private var formDate = Date()
    @State private var formStart = "08:00"
    @State private var formEnd = "09:00"
    @State private var formCategory: ScheduleCategory = .study
    @State private var formTitle = ""
    @State private var formTentative = false
    @State private var formRepeat: ScheduleRepeat = .none
    @State private var formGoalId: String?

    private static let hourHeight: CGFloat = 46
    private static let gutterWidth: CGFloat = 48
    private static let quarterHourTimes = (0..<96).map { index in
        String(format: "%02d:%02d", index / 4, (index % 4) * 15)
    }
    private static let tourSteps = [
        GuidedTourStep(id: "week-navigation", title: "Woche blättern", section: "Woche",
                       text: "Mit den Pfeilen wechselst du die Woche. Heute bringt dich zurück zur aktuellen Woche, + legt einen Termin an."),
        GuidedTourStep(id: "weekly-goals", title: "Wochenziele", section: "Wochenziele",
                       text: "Hier siehst du den Fortschritt aus deinen Ereignissen. Ziele kannst du bearbeiten, neue hinzufügen oder löschen."),
        GuidedTourStep(id: "calendar", title: "Dein Kalender", section: "Kalender",
                       text: "Hier stehen deine Termine der Woche. Erholung und Zeit zu zweit kannst du abhaken."),
    ]

    // MARK: - Derived week data

    private var today: String { Dates.dateKey(Date()) }
    private var monday: String { Dates.weekStart(Dates.addDays(today, weekOffset * 7)) }
    private var sunday: String { Dates.addDays(monday, 6) }

    private struct DayInfo {
        let date: String
        let weekday: String
        let dayNumber: Int
        let isToday: Bool
    }

    private var days: [DayInfo] {
        let labels = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
        return (0..<7).map { index in
            let date = Dates.addDays(monday, index)
            let number = Dates.parseDateKey(date).map { Calendar.current.component(.day, from: $0) } ?? 0
            return DayInfo(date: date, weekday: labels[index], dayNumber: number, isToday: date == today)
        }
    }

    /// de-DE short format, like `d.toLocaleDateString('de-DE', { day: 'numeric', month: 'short' })`.
    private var weekLabel: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM"
        let first = formatter.string(from: Dates.parseDateKey(monday) ?? Date())
        let last = formatter.string(from: Dates.parseDateKey(sunday) ?? Date())
        return "\(first) – \(last)"
    }

    // MARK: - Weekly goals (web: goals computed + goal editing)

    private struct GoalRowInfo {
        let id: String
        let title: String
        let done: Int
        let target: Int
        let checkable: Bool
    }

    private var goalRows: [GoalRowInfo] {
        model.weeklyGoalProgress(today: today).map { progress in
            GoalRowInfo(
                id: progress.goal.id,
                title: progress.goal.title,
                done: progress.done,
                target: progress.goal.target,
                checkable: progress.goal.checkable == true
            )
        }
    }

    // Edit form (web: editingGoalId, editTitle, editTarget, editCheckable)
    @State private var editingGoalId: String?
    @State private var editTitle = ""
    @State private var editTarget = 6
    @State private var editCheckable = false
    // New goal form (web: showGoalForm, newTitle, newTarget, newCheckable)
    @State private var showGoalForm = false
    @State private var newTitle = ""
    @State private var newTarget = 6
    @State private var newCheckable = false

    // MARK: - Time grid (web: startHour/endHour/toMin/topFor/heightFor)

    private var weekBlocks: [ScheduleBlock] {
        model.blocks.filter { $0.date >= monday && $0.date <= sunday }
    }

    private var startHour: Int {
        let starts = weekBlocks.map { Int($0.start.prefix(2)) ?? 0 }
        let earliest = starts.isEmpty ? 8 : min(starts.min() ?? 8, 8)
        return max(0, earliest - 1)
    }

    private var endHour: Int {
        let ends = weekBlocks.map { Int($0.end.prefix(2)) ?? 0 }
        let latest = ends.isEmpty ? 19 : max(ends.max() ?? 19, 19)
        return min(24, latest + 1)
    }

    private var gridHeight: CGFloat {
        CGFloat(endHour - startHour) * Self.hourHeight
    }

    private var hours: [Int] { Array(startHour..<endHour) }

    private func toMin(_ time: String) -> Int {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return 0 }
        return parts[0] * 60 + parts[1]
    }

    private func topFor(_ time: String) -> CGFloat {
        CGFloat(toMin(time) - startHour * 60) / 60 * Self.hourHeight
    }

    private func heightFor(_ block: ScheduleBlock) -> CGFloat {
        let duration = max(30, toMin(block.end) - toMin(block.start))
        return CGFloat(duration) / 60 * Self.hourHeight - 2
    }

    // MARK: - Greedy column layout (web: layoutDay)

    fileprivate struct Positioned {
        let block: ScheduleBlock
        let col: Int
        let cols: Int
    }

    private static func layoutDay(_ blocks: [ScheduleBlock]) -> [Positioned] {
        let sorted = blocks.sorted { $0.start == $1.start ? $0.end < $1.end : $0.start < $1.start }
        var result: [Positioned] = []
        var cluster: [(block: ScheduleBlock, col: Int)] = []
        var columns: [String] = []

        func flush() {
            let cols = columns.count
            for item in cluster {
                result.append(Positioned(block: item.block, col: item.col, cols: cols))
            }
            cluster = []
            columns = []
        }

        for block in sorted {
            if !cluster.isEmpty && block.start >= (columns.max() ?? "") {
                flush()
            }
            if let col = columns.firstIndex(where: { $0 <= block.start }) {
                columns[col] = block.end
                cluster.append((block, col))
            } else {
                columns.append(block.end)
                cluster.append((block, columns.count - 1))
            }
        }
        flush()
        return result
    }

    private func positionedFor(_ date: String) -> [Positioned] {
        Self.layoutDay(model.blocksForDate(date))
    }

    private func nowTop(for date: Date) -> CGFloat? {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        if minutes < startHour * 60 || minutes > endHour * 60 { return nil }
        return (CGFloat(minutes) / 60 - CGFloat(startHour)) * Self.hourHeight
    }

    // MARK: - Category mapping

    fileprivate static func categoryColor(_ category: ScheduleCategory) -> Color {
        switch category {
        case .uni: return Theme.ColorToken.ink
        case .study: return Theme.ColorToken.ink2
        case .job: return Theme.ColorToken.ink3
        case .recovery: return Theme.ColorToken.yellow
        case .couple: return Theme.ColorToken.red
        }
    }

    fileprivate static func categoryLabel(_ category: ScheduleCategory) -> String {
        switch category {
        case .uni: return "Uni"
        case .job: return "Job"
        case .study: return "Lernen"
        case .recovery: return "Erholung"
        case .couple: return "Zeit zu zweit"
        }
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            goalsStrip
            if showForm {
                blockForm
            }
            dayPager
            legend
        }
        .task(id: monday) {
            model.materializeRepeats(monday, Dates.addDays(monday, 6))
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s2) {
                ScreenTitle(text: "Woche")
                Text(weekLabel)
                    .font(Theme.body())
                    .foregroundStyle(Theme.ColorToken.ink2)
                Spacer()
                GuidedTourButton(steps: Self.tourSteps)
            }

            HStack(spacing: Theme.Spacing.s2) {
                Button("‹") { shiftWeek(-1) }
                    .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                    .frame(minWidth: Theme.touchTarget)
                Button("Heute") { weekOffset = 0 }
                    .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40, isDisabled: weekOffset == 0))
                    .disabled(weekOffset == 0)
                Button("›") { shiftWeek(1) }
                    .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                    .frame(minWidth: Theme.touchTarget)
                Button {
                    showForm ? cancelBlockForm() : (showForm = true)
                } label: {
                    Text(showForm ? "×" : "+")
                }
                .buttonStyle(LDButtonStyle(minHeight: 40))
            }
        }
        .padding(.bottom, Theme.Spacing.s4)
    }

    private func shiftWeek(_ delta: Int) {
        weekOffset += delta
        mobileDay = 0
    }

    /// At the week edges the day pager wraps into the adjacent week
    /// (Sunday → Monday of the next week, Monday → Sunday of the previous one).
    private func nextDay() {
        if mobileDay >= 6 {
            weekOffset += 1
            mobileDay = 0
        } else {
            mobileDay += 1
        }
    }

    private func prevDay() {
        if mobileDay <= 0 {
            weekOffset -= 1
            mobileDay = 6
        } else {
            mobileDay -= 1
        }
    }

    // MARK: Goals strip

    /// Web: `.goal` rows — label, 6px bar (yellow fill, bg-raised surface,
    /// 1px line border), n/zahl, pencil to edit. Editing happens inline in
    /// the same row (title, counter, target, Speichern/Löschen).
    private var goalsStrip: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
            if goalRows.isEmpty {
                MutedNote(text: "Keine Wochenziele angelegt.")
            }
            ForEach(goalRows, id: \.id) { goal in
                if editingGoalId == goal.id {
                    goalEditForm
                } else {
                    goalRow(goal)
                }
            }
            if showGoalForm {
                goalNewForm
            } else {
                Button {
                    showGoalForm = true
                } label: {
                    Text("+ Ziel")
                }
                .buttonStyle(LDButtonStyle(variant: .ghost))
            }
        }
        .padding(.vertical, Theme.Spacing.s3)
        .overlay(alignment: .top) { DottedRule() }
        .overlay(alignment: .bottom) { DottedRule() }
        .padding(.bottom, Theme.Spacing.s4)
    }

    private func goalRow(_ goal: GoalRowInfo) -> some View {
        HStack(spacing: Theme.Spacing.s2) {
            Text(goal.title)
                .font(Theme.body(Theme.FontSize.sm))
                .foregroundStyle(Theme.ColorToken.ink2)
                .lineLimit(1)
                .frame(width: 92, alignment: .leading)
            if goal.checkable {
                // Ticked by hand, one button per unit (web: goal__ticks).
                HStack(spacing: Theme.Spacing.s1) {
                    ForEach(1...max(goal.target, 1), id: \.self) { index in
                        Button {
                            model.setWeeklyGoalChecks(
                                goalId: goal.id,
                                weekStart: monday,
                                count: goal.done == index ? index - 1 : index
                            )
                        } label: {
                            Image(systemName: index <= goal.done ? "checkmark.square.fill" : "square")
                                .font(.system(size: 15))
                                .foregroundStyle(index <= goal.done ? Theme.ColorToken.yellow : Theme.ColorToken.ink3)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(index)/\(goal.target) abhaken: \(goal.title)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Theme.ColorToken.bgRaised)
                        Rectangle()
                            .fill(Theme.ColorToken.yellow)
                            .frame(width: proxy.size.width * goalFraction(done: goal.done, target: goal.target))
                    }
                }
                .frame(height: 6)
                .overlay(Capsule().strokeBorder(Theme.ColorToken.line, lineWidth: 1))
                .clipShape(Capsule())
            }
            NumText(text: "\(goal.done)/\(goal.target)", size: Theme.FontSize.sm, color: Theme.ColorToken.ink2)
            Button {
                startGoalEdit(goal)
            } label: {
                PencilIcon(size: 16)
                    .foregroundStyle(Theme.ColorToken.ink2)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(minHeight: Theme.touchTarget)
    }

    private var goalEditForm: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
            FieldBox {
                TextField("Ziel-Name", text: $editTitle)
            }
            FieldBox {
                TextField("6", value: $editTarget, format: .number)
                    .font(Theme.display(Theme.FontSize.input))
                    .multilineTextAlignment(.trailing)
            }
            .frame(maxWidth: 90)
            Toggle("Abhakbar", isOn: $editCheckable)
                .font(Theme.body(Theme.FontSize.sm))
            HStack(spacing: Theme.Spacing.s2) {
                Button {
                    saveGoalEdit()
                } label: {
                    Text("Speichern")
                }
                .buttonStyle(LDButtonStyle(variant: .primary))
                Button {
                    removeGoal()
                } label: {
                    Text("Löschen")
                }
                .buttonStyle(LDButtonStyle(variant: .ghost))
                Button {
                    editingGoalId = nil
                } label: {
                    Text("×")
                }
                .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                .frame(minWidth: Theme.touchTarget)
            }
        }
    }

    private var goalNewForm: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
            FieldBox {
                TextField("Neues Ziel", text: $newTitle)
            }
            FieldBox {
                TextField("6", value: $newTarget, format: .number)
                    .font(Theme.display(Theme.FontSize.input))
                    .multilineTextAlignment(.trailing)
            }
            .frame(maxWidth: 90)
            Toggle("Abhakbar", isOn: $newCheckable)
                .font(Theme.body(Theme.FontSize.sm))
            HStack(spacing: Theme.Spacing.s2) {
                Button {
                    addGoal()
                } label: {
                    Text("Anlegen")
                }
                .buttonStyle(LDButtonStyle(variant: .primary))
                Button {
                    showGoalForm = false
                } label: {
                    Text("×")
                }
                .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                .frame(minWidth: Theme.touchTarget)
            }
        }
    }

    private func goalFraction(done: Int, target: Int) -> Double {
        guard target > 0 else { return 0 }
        return min(1, Double(done) / Double(target))
    }

    // web: startGoalEdit / saveGoalEdit / removeGoal / addGoal

    private func startGoalEdit(_ goal: GoalRowInfo) {
        guard let stored = model.weeklyGoals.first(where: { $0.id == goal.id }) else { return }
        editingGoalId = goal.id
        editTitle = stored.title
        editTarget = stored.target
        editCheckable = stored.checkable == true
    }

    private func saveGoalEdit() {
        guard let id = editingGoalId,
              let goal = model.weeklyGoals.first(where: { $0.id == id }) else { return }
        model.updateWeeklyGoal(goal, title: editTitle, counter: goal.counter, target: editTarget, checkable: editCheckable)
        editingGoalId = nil
    }

    private func removeGoal() {
        guard let id = editingGoalId,
              let goal = model.weeklyGoals.first(where: { $0.id == id }) else { return }
        model.deleteWeeklyGoal(goal)
        editingGoalId = nil
    }

    private func addGoal() {
        // New goals count linked calendar blocks; checkable ones are ticked
        // by hand (web: addGoal in WeekView.vue).
        model.addWeeklyGoal(title: newTitle, counter: .linkedBlocks, target: newTarget, checkable: newCheckable)
        newTitle = ""
        showGoalForm = false
    }

    // MARK: Block form

    /// Goals a calendar block can be linked to: manual counting only
    /// (web: linkableGoals in WeekView.vue).
    private var linkableGoals: [WeeklyGoal] {
        model.weeklyGoals.filter { $0.counter != .focusRounds && $0.checkable != true }
    }

    private var blockForm: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
            FieldBox {
                DatePicker("", selection: $formDate, displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .font(Theme.body(Theme.FontSize.sm))
            }
            HStack(spacing: Theme.Spacing.s2) {
                timePicker(label: "Von", selection: $formStart)
                timePicker(label: "Bis", selection: $formEnd)
            }
            HStack(spacing: Theme.Spacing.s2) {
                FieldBox {
                    Picker("", selection: $formCategory) {
                        ForEach(AppModel.scheduleCategories, id: \.id) { category in
                            Text(category.label).tag(category.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                }
                FieldBox {
                    TextField("Titel (optional)", text: $formTitle)
                }
            }
            FieldBox {
                Picker("", selection: $formRepeat) {
                    Text("Nicht wiederholen").tag(ScheduleRepeat.none)
                    Text("Wöchentlich").tag(ScheduleRepeat.weekly)
                    Text("Alle 2 Wochen").tag(ScheduleRepeat.biweekly)
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
            FieldBox {
                Picker("", selection: $formGoalId) {
                    Text("Kein Wochenziel").tag(String?.none)
                    ForEach(linkableGoals, id: \.id) { goal in
                        Text(goal.title).tag(String?.some(goal.id))
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
            if editingBlockId == nil {
                Button {
                    formTentative.toggle()
                } label: {
                    HStack(spacing: Theme.Spacing.s2) {
                        Checkbox(checked: formTentative, size: 18)
                        Text("Nur Vorschlag (noch nicht bestätigt)")
                            .font(Theme.body(Theme.FontSize.sm))
                            .foregroundStyle(Theme.ColorToken.ink2)
                    }
                }
                .buttonStyle(.plain)
                .frame(minHeight: Theme.touchTarget)
            }
            HStack(spacing: Theme.Spacing.s2) {
                Button(editingBlockId == nil ? "Hinzufügen" : "Speichern") { saveBlock() }
                    .buttonStyle(LDButtonStyle(variant: .primary))
                Button("Abbrechen") { cancelBlockForm() }
                    .buttonStyle(LDButtonStyle(variant: .ghost))
            }
        }
        .padding(Theme.Spacing.s3)
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .stroke(Theme.ColorToken.line, style: StrokeStyle(lineWidth: 1, dash: [0.1, 2.6]))
        }
        .padding(.bottom, Theme.Spacing.s4)
    }

    private func timePicker(label: String, selection: Binding<String>) -> some View {
        let options = Self.quarterHourTimes.contains(selection.wrappedValue)
            ? Self.quarterHourTimes
            : (Self.quarterHourTimes + [selection.wrappedValue]).sorted()
        return FieldBox {
            Menu {
                ForEach(options, id: \.self) { time in
                    Button(time) { selection.wrappedValue = time }
                }
            } label: {
                HStack(spacing: Theme.Spacing.s2) {
                    Text("\(label)  \(selection.wrappedValue)")
                        .font(Theme.body(Theme.FontSize.sm))
                        .foregroundStyle(Theme.ColorToken.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.ink3)
                }
                .frame(maxWidth: .infinity, minHeight: Theme.touchTarget)
            }
            .accessibilityLabel(label)
        }
    }

    // web: resetBlockForm / cancelBlockForm
    private func resetBlockForm() {
        editingBlockId = nil
        formDate = Date()
        formStart = "08:00"
        formEnd = "09:00"
        formCategory = .study
        formTitle = ""
        formTentative = false
        formRepeat = .none
        formGoalId = nil
    }

    private func cancelBlockForm() {
        showForm = false
        resetBlockForm()
    }

    private func editBlock(_ block: ScheduleBlock) {
        guard !block.tentative else { return }
        editingBlockId = block.id
        formDate = Dates.parseDateKey(block.date) ?? Date()
        formStart = block.start
        formEnd = block.end
        formCategory = block.category
        formTitle = block.title ?? ""
        formTentative = false
        formRepeat = block.repeat
        formGoalId = block.goalId
        showForm = true
    }

    /// Simple HH:MM format check with zero-padding (web uses `<input type="time">`).
    private static func normalizedTime(_ raw: String) -> String? {
        let parts = raw.trimmingCharacters(in: .whitespaces).split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (0...23).contains(parts[0]), (0...59).contains(parts[1]) else { return nil }
        return String(format: "%02d:%02d", parts[0], parts[1])
    }

    // web: saveBlock
    private func saveBlock() {
        guard let start = Self.normalizedTime(formStart),
              let end = Self.normalizedTime(formEnd) else { return }
        let trimmedTitle = formTitle.trimmingCharacters(in: .whitespaces)
        let title = trimmedTitle.isEmpty ? nil : trimmedTitle
        let date = Dates.dateKey(formDate)
        if let id = editingBlockId {
            guard let block = model.blocks.first(where: { $0.id == id }), !block.tentative else { return }
            model.updateBlock(
                block, date: date, start: start, end: end, category: formCategory,
                title: title, repeatRule: formRepeat, color: block.color, goalId: formGoalId
            )
        } else {
            model.addBlock(
                date: date, start: start, end: end, category: formCategory,
                title: title, tentative: formTentative, repeatRule: formRepeat, color: nil,
                goalId: formGoalId
            )
        }
        cancelBlockForm()
    }

    // MARK: Day pager + grid

    private var dayPager: some View {
        let day = days[min(mobileDay, days.count - 1)]
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button("‹") { prevDay() }
                    .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                    .frame(minWidth: Theme.touchTarget)
                Spacer()
                HStack(spacing: Theme.Spacing.s2) {
                    Text(day.weekday)
                        .font(Theme.display(Theme.FontSize.base, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.ink)
                    NumText(text: "\(day.dayNumber).", size: Theme.FontSize.base, weight: .semibold)
                    if day.isToday {
                        Text("heute")
                            .font(Theme.body(11))
                            .foregroundStyle(Theme.ColorToken.red)
                    }
                }
                Spacer()
                Button("›") { nextDay() }
                    .buttonStyle(LDButtonStyle(variant: .ghost, minHeight: 40))
                    .frame(minWidth: Theme.touchTarget)
            }
            .padding(.vertical, Theme.Spacing.s2)

            TimelineView(.periodic(from: .now, by: 30)) { context in
                dayGrid(day: day, now: context.date)
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(Theme.ColorToken.line).frame(height: 1) }
    }

    private func dayGrid(day: DayInfo, now: Date) -> some View {
        GeometryReader { proxy in
            let columnWidth = proxy.size.width - Self.gutterWidth
            HStack(alignment: .top, spacing: 0) {
                hourGutter
                ZStack(alignment: .topLeading) {
                    hourLines
                    ForEach(positionedFor(day.date), id: \.block.id) { position in
                        EventView(position: position) { block in
                            editBlock(block)
                        }
                        .frame(width: columnWidth - 4, height: heightFor(position.block))
                        .offset(x: 2, y: topFor(position.block.start))
                    }
                    if day.isToday, let nowTop = nowTop(for: now) {
                        NowLine()
                            .offset(y: nowTop)
                    }
                }
                .frame(width: columnWidth, height: gridHeight, alignment: .topLeading)
            }
        }
        .frame(height: gridHeight)
    }

    private var hourGutter: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(hours, id: \.self) { hour in
                NumText(text: String(format: "%02d", hour), size: 12, color: Theme.ColorToken.ink3)
                    .offset(y: CGFloat(hour - startHour) * Self.hourHeight - 6)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, Theme.Spacing.s2)
            }
        }
        .frame(width: Self.gutterWidth, height: gridHeight, alignment: .topLeading)
    }

    private var hourLines: some View {
        ForEach(Array(hours.dropFirst()), id: \.self) { hour in
            Rectangle()
                .fill(Theme.ColorToken.line)
                .frame(height: 1)
                .offset(y: CGFloat(hour - startHour) * Self.hourHeight - 1)
        }
    }

    // MARK: Legend

    private var legend: some View {
        HStack(spacing: Theme.Spacing.s4) {
            CategoryChip(label: "Uni", dotColor: Theme.ColorToken.ink)
            CategoryChip(label: "Job", dotColor: Theme.ColorToken.ink3)
            CategoryChip(label: "Lernen", dotColor: Theme.ColorToken.ink2)
            CategoryChip(label: "Erholung", dotColor: Theme.ColorToken.yellow)
            CategoryChip(label: "Zeit zu zweit", dotColor: Theme.ColorToken.red)
        }
        .padding(.top, Theme.Spacing.s3)
    }
}

// MARK: - Now line

/// Web `.cal__now`: 1.5pt red line with a 6pt red dot at the left edge.
private struct NowLine: View {
    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle()
                .fill(Theme.ColorToken.red)
                .frame(height: 1.5)
            Circle()
                .fill(Theme.ColorToken.red)
                .frame(width: 6, height: 6)
                .offset(x: -3)
        }
        .frame(maxWidth: .infinity)
        .zIndex(3)
    }
}

// MARK: - Event

/// Web `.event`: absolutely positioned block with a 3pt category bar on the
/// left, dotted border + transparent background when tentative.
private struct EventView: View {
    @Environment(AppModel.self) private var model

    let position: WeekView.Positioned
    let onEdit: (ScheduleBlock) -> Void

    private var block: ScheduleBlock { position.block }

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            VStack(alignment: .leading, spacing: 1) {
                Text(block.title ?? Self.categoryLabel(block.category))
                    .font(Theme.body(11.5, weight: .semibold))
                    .foregroundStyle(block.done ? Theme.ColorToken.ink3 : Theme.ColorToken.ink)
                    .strikethrough(block.done)
                    .lineLimit(1)
                NumText(text: "\(block.start)–\(block.end)", size: 10.5, color: Theme.ColorToken.ink3)
            }
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                if block.category == .recovery || block.category == .couple || block.goalId != nil {
                    Button {
                        model.toggleDone(block)
                    } label: {
                        Checkbox(checked: block.done, size: 16)
                    }
                    .buttonStyle(.plain)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
                }
                if block.tentative {
                    actionButton {
                        Text("✓")
                            .font(Theme.body(12, weight: .semibold))
                    } action: {
                        model.updateBlock(block.id, tentative: false)
                    }
                } else {
                    actionButton {
                        PencilIcon()
                    } action: {
                        onEdit(block)
                    }
                }
                actionButton {
                    Text("×")
                        .font(Theme.body(14))
                } action: {
                    model.deleteBlock(block.id)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(EdgeInsets(top: 3, leading: 6, bottom: 3, trailing: 2))
        .background(background)
        .overlay {
            if block.tentative {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(Theme.ColorToken.line, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            } else {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(Theme.ColorToken.line, lineWidth: 1)
            }
        }
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Self.categoryColor(block.category, override: block.color))
                .frame(width: 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        .zIndex(2)
    }

    @ViewBuilder
    private var background: some View {
        if block.tentative {
            Color.clear
        } else if let color = Self.customColor(block.color) {
            ZStack {
                Theme.ColorToken.bgRaised
                color.opacity(0.1)
            }
        } else {
            Theme.ColorToken.bgRaised
        }
    }

    private func actionButton<Label: View>(
        @ViewBuilder label: () -> Label,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            label()
                .foregroundStyle(Theme.ColorToken.ink3)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private static func categoryLabel(_ category: ScheduleCategory) -> String {
        WeekView.categoryLabel(category)
    }

    private static func categoryColor(_ category: ScheduleCategory, override: String?) -> Color {
        if let color = customColor(override) { return color }
        return WeekView.categoryColor(category)
    }

    /// Parses a custom color hex string like `#rrggbb`.
    private static func customColor(_ hex: String?) -> Color? {
        guard let hex, hex.hasPrefix("#"), hex.count == 7,
              let value = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        return Color(hex: value)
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
