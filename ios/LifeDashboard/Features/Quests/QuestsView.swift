import SwiftUI
import LifeCore

/// Web reference: `web/src/views/QuestsView.vue`. Categories, new-quest form
/// and category lanes. On iOS there is no drag & drop: the category is only
/// changed via the pencil (edit modal), so the drag hint is kept verbatim.
struct QuestsView: View {
    @Environment(AppModel.self) private var model

    // Categories section
    @State private var categoryName = ""
    @State private var categoryError = ""

    // New quest form
    @State private var newTitle = ""
    @State private var newCategoryId: String?

    // Quest list
    @State private var expanded: Set<String> = []
    // Collapsed category lanes, keyed by category id ("" for the default lane).
    @State private var collapsedLanes: Set<String> = []
    @State private var editingQuest: Quest?
    @State private var splittingQuest: Quest?
    @State private var dropTarget: String?
    @State private var categoryDropTarget: String?


    private static let tourSteps = [
        GuidedTourStep(id: "categories", title: "Kategorien", section: "Kategorien",
                       text: "Kategorien sortieren deine To-dos, zum Beispiel Uni oder Job. Klappe den Bereich auf, um eigene anzulegen, zu löschen oder per Ziehen zu sortieren."),
        GuidedTourStep(id: "new-quest", title: "Neues To-do", section: "Neues To-do",
                       text: "Formuliere die Aufgabe konkret. Größe, Datum und Kategorie kannst du festlegen."),
        GuidedTourStep(id: "quest-list", title: "Deine To-dos", section: "To-dos",
                       text: "Hier findest du deine Aufgaben nach Kategorie sortiert. Tippe auf eine Kategorie, um sie auf- und zuzuklappen. Ziehe ein To-do in eine andere Kategorie oder tippe es an, um es abzuschließen, zu bearbeiten oder mit Kleiner machen einen ersten und auf Wunsch weitere kleine Schritte festzuhalten."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    ScreenTitle(text: "To-dos")
                    Spacer()
                    GuidedTourButton(steps: Self.tourSteps)
                }
                categoriesSection
                newQuestSection
                questsSection
            }
        }
        .fullScreenCover(item: $editingQuest) { quest in
            QuestEditModal(
                quest: quest,
                onSave: { title, size, dueDate, categoryId in
                    model.updateQuest(quest, title: title, size: size, dueDate: dueDate, categoryId: categoryId)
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
        // Web runs the cleanup whenever the quests store loads.
        .task {
            model.deleteExpiredCompletedQuests()
        }
    }

    // MARK: - Categories (web: section "Kategorien")

    private var categoriesSection: some View {
        LDSection(
            title: model.categories.isEmpty
                ? "Kategorien"
                : "Kategorien · \(model.categories.count)",
            isCollapsible: true
        ) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                HStack(spacing: Theme.Spacing.s2) {
                    TextField(
                        "Neue Kategorie, z. B. Uni",
                        text: $categoryName
                    )
                    .ldField()
                    .onSubmit(addCategory)

                    Button(action: addCategory) {
                        Text("Hinzufügen")
                    }
                    .buttonStyle(LDButtonStyle(isDisabled: categoryName.trimmingCharacters(in: .whitespaces).isEmpty))
                }
                if !categoryError.isEmpty {
                    Text(categoryError)
                        .font(Theme.body(Theme.FontSize.sm))
                        .foregroundStyle(Theme.ColorToken.red)
                }
                if !model.categories.isEmpty {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Theme.Spacing.s2)], spacing: Theme.Spacing.s2) {
                        ForEach(model.categories, id: \.id) { category in
                            categoryChip(category)
                        }
                    }
                }
            }
        }
    }

    /// Web `dropCategoryOn`: categories drag with a `category:` prefix so a
    /// quest dropped on a chip is ignored here.
    private func categoryChip(_ category: QuestCategory) -> some View {
        HStack(spacing: Theme.Spacing.s1) {
            Text(category.name)
                .font(Theme.body())
                .foregroundStyle(Theme.ColorToken.ink)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button {
                model.deleteCategory(category)
            } label: {
                Text("×")
                    .font(Theme.body(Theme.FontSize.lg))
                    .frame(width: Theme.touchTarget, height: Theme.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(LDButtonStyle(variant: .ghost))
            .accessibilityLabel("Kategorie löschen: \(category.name)")
        }
        .padding(.leading, Theme.Spacing.s3)
        .frame(minHeight: Theme.touchTarget)
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(
                    categoryDropTarget == category.id ? Theme.ColorToken.red : Theme.ColorToken.line,
                    lineWidth: categoryDropTarget == category.id ? 2 : 1
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        .draggable(Self.categoryPayload(category.id))
        .dropDestination(for: String.self) { payloads, _ in
            guard let draggedId = Self.categoryId(fromPayload: payloads.first) else { return false }
            guard draggedId != category.id,
                  let toIndex = model.categories.firstIndex(where: { $0.id == category.id }) else { return false }
            model.moveCategory(draggedId, to: toIndex)
            return true
        } isTargeted: { isTargeted in
            categoryDropTarget = isTargeted ? category.id : nil
        }
    }

    private static let categoryPayloadPrefix = "category:"

    private static func categoryPayload(_ id: String) -> String {
        categoryPayloadPrefix + id
    }

    private static func categoryId(fromPayload payload: String?) -> String? {
        guard let payload, payload.hasPrefix(categoryPayloadPrefix) else { return nil }
        let id = String(payload.dropFirst(categoryPayloadPrefix.count))
        return id.isEmpty ? nil : id
    }

    private func addCategory() {
        categoryError = ""
        let added = model.addCategory(categoryName)
        if !added {
            categoryError = "Bitte einen eindeutigen Namen mit höchstens 80 Zeichen eingeben."
            return
        }
        categoryName = ""
    }

    // MARK: - New quest (web: section "Neue Quest")

    private var newQuestSection: some View {
        LDSection(title: "Neues To-do") {
            VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                TextField("Übungsblatt 3, Aufgabe 1", text: $newTitle)
                    .ldField()
                    .onSubmit(addQuest)

                Picker("", selection: $newCategoryId) {
                    Text("To-dos").tag(String?.none)
                    ForEach(model.categories, id: \.id) { category in
                        Text(category.name).tag(String?.some(category.id))
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .ldFieldContainer()

                Button(action: addQuest) {
                    Text("Anlegen")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .primary))
            }
        }
    }

    private func addQuest() {
        let trimmed = newTitle.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        model.addQuest(
            title: trimmed,
            size: .medium,
            dueDate: nil,
            categoryId: newCategoryId
        )
        newTitle = ""
        newCategoryId = nil
    }

    // MARK: - Quest lanes (web: section "Quests nach Kategorie")

    private var questsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            DottedRule()
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s1) {
                Text("To-dos ·")
                    .font(Theme.display(16, weight: .semibold))
                    .tracking(-0.25)
                    .foregroundStyle(Theme.ColorToken.ink)
                NumText(text: "\(model.openQuests.count)", size: 16, weight: .semibold)
                Text("offen ·")
                    .font(Theme.display(16, weight: .semibold))
                    .tracking(-0.25)
                    .foregroundStyle(Theme.ColorToken.ink)
                NumText(text: "\(model.completedQuests.count)", size: 16, weight: .semibold)
                Text("erledigt")
                    .font(Theme.display(16, weight: .semibold))
                    .tracking(-0.25)
                    .foregroundStyle(Theme.ColorToken.ink)
            }
            .padding(.bottom, Theme.Spacing.s3)
            .padding(.top, Theme.Spacing.s5)

            Text("To-dos zwischen Kategorien ziehen oder ihre Kategorie über den Stift ändern.")
                .font(Theme.body(Theme.FontSize.sm))
                .muted()

            if model.quests.isEmpty && model.categories.isEmpty {
                Text("Alle To-dos erledigt. Neue anlegen oder einen gemütlichen Abend machen.")
                    .font(Theme.body())
                    .muted()
                    .padding(.top, Theme.Spacing.s5)
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                    lane(id: nil, name: "To-dos",
                         quests: orderedQuests(model.quests.filter { quest in
                             guard let categoryId = quest.categoryId else { return true }
                             return !model.categories.contains { $0.id == categoryId }
                         }))
                    ForEach(model.categories, id: \.id) { category in
                        lane(id: category.id, name: category.name,
                             quests: orderedQuests(model.quests.filter { $0.categoryId == category.id }))
                    }
                }
                .padding(.top, Theme.Spacing.s3)
            }
        }
        .padding(.bottom, Theme.Spacing.s5)
    }

    private func orderedQuests(_ quests: [Quest]) -> [Quest] {
        quests.enumerated().sorted { left, right in
            let leftIsDone = left.element.completedAt != nil
            let rightIsDone = right.element.completedAt != nil
            return leftIsDone == rightIsDone ? left.offset < right.offset : !leftIsDone
        }.map(\.element)
    }

    private func lane(id: String?, name: String, quests: [Quest]) -> some View {
        let laneKey = id ?? ""
        let isExpanded = !collapsedLanes.contains(laneKey)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                // Same as LDSection: an animated layout change keeps the scroll
                // position stable; an abrupt one makes the ScrollView jump.
                withAnimation(.easeOut(duration: 0.2)) {
                    if isExpanded {
                        collapsedLanes.insert(laneKey)
                    } else {
                        collapsedLanes.remove(laneKey)
                    }
                }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Text(name)
                        .font(Theme.display(14, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.ink)
                    Spacer()
                    NumText(text: "\(quests.count)", size: Theme.FontSize.sm, color: Theme.ColorToken.ink3)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ColorToken.ink2)
                        .rotationEffect(.degrees(isExpanded ? 0 : -90))
                }
                .frame(minHeight: Theme.touchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(name) \(isExpanded ? "zuklappen" : "aufklappen")")
            .padding(.bottom, Theme.Spacing.s2)
            DottedRule()

            if isExpanded {
                if quests.isEmpty {
                    Text("To-do hierher ziehen")
                        .font(Theme.body(Theme.FontSize.sm))
                        .faint()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.Spacing.s3)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(quests, id: \.id) { quest in
                            questRow(quest)
                        }
                    }
                }
            }
        }
        .padding(Theme.Spacing.s3)
        // Stable across the expand/collapse tap: a frame that changes while the
        // button is pressed makes the ScrollView shift the page.
        .frame(minHeight: quests.isEmpty ? 96 : nil, alignment: .top)
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(Theme.ColorToken.line, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        .accessibilityLabel("Kategorie \(name). To-do hier ablegen.")
        .dropDestination(for: String.self) { payloads, _ in
            // Category chips also drag plain ids; ignore them here (web does too).
            guard let questId = payloads.first, Self.categoryId(fromPayload: questId) == nil else { return false }
            model.moveQuest(questId, to: id)
            return true
        } isTargeted: { isTargeted in
            dropTarget = isTargeted ? (id ?? "") : nil
        }
        .overlay {
            if dropTarget == (id ?? "") {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(Theme.ColorToken.red, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
    }

    private func questRow(_ quest: Quest) -> some View {
        let isDone = quest.completedAt != nil
        let isExpanded = expanded.contains(quest.id)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Spacing.s1) {
                Button {
                    if isExpanded {
                        expanded.remove(quest.id)
                    } else {
                        expanded.insert(quest.id)
                    }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s3) {
                        Text(titleHeadline(quest))
                            .font(Theme.body())
                            .foregroundStyle(isDone ? Theme.ColorToken.ink3 : Theme.ColorToken.ink)
                            // Keep the title row height fixed while expanding. Letting
                            // SwiftUI change a title from one to multiple lines moves
                            // the ScrollView's anchor and shifts the whole page.
                            .lineLimit(isExpanded ? 2 : 1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: Theme.touchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    editingQuest = quest
                } label: {
                    PencilIcon()
                        .foregroundStyle(Theme.ColorToken.ink2)
                        .frame(width: Theme.touchTarget, height: Theme.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Quest bearbeiten: \(quest.title)")
            }

            if isExpanded {
                questBody(quest)
            }

            DottedRule()
        }
        .transaction { $0.animation = nil }
        .draggable(quest.id)
    }

    /// Web `dueLabel` + done suffix, verbatim texts.
    private func titleHeadline(_ quest: Quest) -> String {
        var parts: [String] = [quest.title]
        if let dueDate = quest.dueDate {
            parts.append("· \(dueDate == Dates.dateKey(Date()) ? "heute" : dueDate)")
        }
        if quest.completedAt != nil {
            parts.append("· erledigt")
        }
        return parts.joined(separator: " ")
    }

    private func questBody(_ quest: Quest) -> some View {
        let isDone = quest.completedAt != nil
        return VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
            if isDone {
                HStack(spacing: Theme.Spacing.s2) {
                    reopenButton(quest)
                    deleteButton(quest)
                }
            } else {
                // Web `.quest__actions` uses flex-wrap: the three fixed-size
                // buttons together are wider than the lane on a phone, so
                // "Löschen" wraps to its own row. Without the wrap the row
                // widens the whole page column beyond the screen and the
                // ScrollView shifts the entire page sideways.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Theme.Spacing.s2) {
                        completeButton(quest)
                        smallerButton(quest)
                        deleteButton(quest)
                    }
                    VStack(alignment: .leading, spacing: Theme.Spacing.s2) {
                        HStack(spacing: Theme.Spacing.s2) {
                            completeButton(quest)
                            smallerButton(quest)
                        }
                        deleteButton(quest)
                    }
                }
            }
        }
        .padding(.bottom, Theme.Spacing.s3)
    }

    private func reopenButton(_ quest: Quest) -> some View {
        Button { model.reopenQuest(quest) } label: {
            Text("Wieder öffnen")
        }
        .buttonStyle(LDButtonStyle())
    }

    private func completeButton(_ quest: Quest) -> some View {
        Button { model.completeQuest(quest) } label: {
            Text("Abschließen")
        }
        .buttonStyle(LDButtonStyle(variant: .action))
    }

    private func smallerButton(_ quest: Quest) -> some View {
        Button { splittingQuest = quest } label: {
            Text("Kleiner machen")
        }
        .buttonStyle(LDButtonStyle())
        .accessibilityLabel("Kleiner machen: \(quest.title)")
    }

    private func deleteButton(_ quest: Quest) -> some View {
        Button { model.deleteQuest(quest) } label: {
            Text("Löschen")
        }
        .buttonStyle(LDButtonStyle(variant: .ghost))
    }
}

// MARK: - Field styling (web: `input, select, textarea` in main.css)

/// Web input look: bg-raised, 1pt line border, radius 3, 16pt, min height 44.
struct LDFieldModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(Theme.body(Theme.FontSize.input))
            .foregroundStyle(Theme.ColorToken.ink)
            .padding(.horizontal, Theme.Spacing.s3)
            .frame(minHeight: Theme.touchTarget)
            .background(Theme.ColorToken.bgRaised)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(Theme.ColorToken.line, lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}

extension View {
    func ldField() -> some View {
        modifier(LDFieldModifier())
    }

    /// Same container look for pickers/date pickers with native controls.
    func ldFieldContainer() -> some View {
        self
            .frame(maxWidth: .infinity, minHeight: Theme.touchTarget, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.s3)
            .background(Theme.ColorToken.bgRaised)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(Theme.ColorToken.line, lineWidth: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}
