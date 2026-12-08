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
    @State private var newSize: QuestSize = .medium
    @State private var newDueDate: Date?
    @State private var newCategoryId: String?

    // Quest list
    @State private var expanded: Set<String> = []
    @State private var editingQuest: Quest?
    @State private var splittingQuest: Quest?
    @State private var dropTarget: String?
    @State private var categoryDropTarget: String?

    private let sizeLabels: [QuestSize: String] = [.small: "klein", .medium: "mittel", .large: "groß"]

    private static let tourSteps = [
        GuidedTourStep(id: "categories", title: "Kategorien", section: "Kategorien",
                       text: "Kategorien sortieren deine Quests, zum Beispiel Uni oder Job. Hier kannst du eigene anlegen und löschen."),
        GuidedTourStep(id: "new-quest", title: "Neue Quest", section: "Neue Quest",
                       text: "Formuliere die Aufgabe konkret. Größe, Datum und Kategorie kannst du festlegen. Die Größe bestimmt die XP."),
        GuidedTourStep(id: "quest-list", title: "Deine Quests", section: "Quests",
                       text: "Hier findest du deine Aufgaben. Ziehe eine Quest in eine andere Kategorie oder tippe sie an, um sie abzuschließen, zu bearbeiten oder mit Kleiner machen in einen winzigen ersten Schritt zu teilen."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    ScreenTitle(text: "Quests")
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
        LDSection(title: "Kategorien") {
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
        LDSection(title: "Neue Quest") {
            VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                TextField("Übungsblatt 3, Aufgabe 1", text: $newTitle)
                    .ldField()
                    .onSubmit(addQuest)

                HStack(spacing: Theme.Spacing.s2) {
                    sizeChip(QuestSize.small)
                    sizeChip(QuestSize.medium)
                    sizeChip(QuestSize.large)
                }

                HStack(spacing: Theme.Spacing.s2) {
                    DatePicker(
                        "",
                        selection: newDueDateBinding,
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .ldFieldContainer()

                    Picker("", selection: $newCategoryId) {
                        Text("Ohne Kategorie").tag(String?.none)
                        ForEach(model.categories, id: \.id) { category in
                            Text(category.name).tag(String?.some(category.id))
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .ldFieldContainer()
                }

                Button(action: addQuest) {
                    Text("Anlegen")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .primary))
            }
        }
    }

    private var newDueDateBinding: Binding<Date> {
        Binding(
            get: { newDueDate ?? Date() },
            set: { newDueDate = $0 }
        )
    }

    private func sizeChip(_ questSize: QuestSize) -> some View {
        let isActive = newSize == questSize
        return Button {
            newSize = questSize
        } label: {
            HStack(spacing: Theme.Spacing.s1) {
                Text(sizeLabels[questSize] ?? questSize.rawValue)
                NumText(
                    text: "+\(xpForSize(questSize))",
                    size: Theme.FontSize.sm,
                    color: isActive ? Theme.ColorToken.red : Theme.ColorToken.ink
                )
            }
            .font(Theme.body(Theme.FontSize.base, weight: isActive ? .semibold : .regular))
            .foregroundStyle(isActive ? Theme.ColorToken.red : Theme.ColorToken.ink)
            .frame(maxWidth: .infinity)
            .frame(minHeight: Theme.touchTarget)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control)
                    .strokeBorder(isActive ? Theme.ColorToken.red : Theme.ColorToken.ink, lineWidth: 1.5)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        }
    }

    private func addQuest() {
        let trimmed = newTitle.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        model.addQuest(
            title: trimmed,
            size: newSize,
            dueDate: newDueDate.map { Dates.dateKey($0) },
            categoryId: newCategoryId
        )
        newTitle = ""
        newDueDate = nil
        newCategoryId = nil
    }

    private func xpForSize(_ size: QuestSize) -> Int {
        switch size {
        case .small: return model.config.xp.questSmall
        case .medium: return model.config.xp.questMedium
        case .large: return model.config.xp.questLarge
        }
    }

    // MARK: - Quest lanes (web: section "Quests nach Kategorie")

    private var questsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            DottedRule()
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s1) {
                Text("Quests ·")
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

            Text("Quests zwischen Kategorien ziehen oder ihre Kategorie über den Stift ändern.")
                .font(Theme.body(Theme.FontSize.sm))
                .muted()

            if model.quests.isEmpty && model.categories.isEmpty {
                Text("Alle Quests erledigt. Neue anlegen oder einen gemütlichen Abend machen.")
                    .font(Theme.body())
                    .muted()
                    .padding(.top, Theme.Spacing.s5)
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.s3) {
                    lane(id: nil, name: "Ohne Kategorie",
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
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(name)
                    .font(Theme.display(14, weight: .semibold))
                    .foregroundStyle(Theme.ColorToken.ink)
                Spacer()
                NumText(text: "\(quests.count)", size: Theme.FontSize.sm, color: Theme.ColorToken.ink3)
            }
            .padding(.bottom, Theme.Spacing.s2)
            DottedRule()

            if quests.isEmpty {
                Text("Quest hierher ziehen")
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
        .padding(Theme.Spacing.s3)
        .frame(minHeight: 96, alignment: .top)
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(Theme.ColorToken.line, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        .accessibilityLabel("Kategorie \(name). Quest hier ablegen.")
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
                            // Collapsed the title truncates; expanded it shows in full.
                            .lineLimit(isExpanded ? nil : 1)
                            .truncationMode(.tail)
                            // New identity per state: the title switches instantly,
                            // no crossfade of the line break.
                            .id(isExpanded)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        NumText(
                            text: "+\(xpForSize(quest.size))",
                            color: isDone ? Theme.ColorToken.ink3 : Theme.ColorToken.ink2
                        )
                    }
                    .frame(minHeight: Theme.touchTarget)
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
            HStack(spacing: Theme.Spacing.s2) {
                if isDone {
                    Button { model.reopenQuest(quest) } label: {
                        Text("Wieder öffnen")
                    }
                    .buttonStyle(LDButtonStyle())
                } else {
                    Button { model.completeQuest(quest) } label: {
                        Text("Abschließen")
                    }
                    .buttonStyle(LDButtonStyle(variant: .action))
                    Button { splittingQuest = quest } label: {
                        Text("Kleiner machen")
                    }
                    .buttonStyle(LDButtonStyle())
                    .accessibilityLabel("Kleiner machen: \(quest.title)")
                }
                Button { model.deleteQuest(quest) } label: {
                    Text("Löschen")
                }
                .buttonStyle(LDButtonStyle(variant: .ghost))
            }
        }
        .padding(.bottom, Theme.Spacing.s3)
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
