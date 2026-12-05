import SwiftUI
import LifeCore

/// Web reference: `web/src/components/QuestEditModal.vue`. Own backdrop
/// (fullscreen overlay, tap outside closes), panel in bg-raised, radius 3,
/// 1.5pt ink border. On iOS the category is changed here via the pencil.
struct QuestEditModal: View {
    let quest: Quest
    var onSave: (_ title: String, _ size: QuestSize, _ dueDate: String?, _ categoryId: String?) -> Void
    var onClose: () -> Void

    @Environment(AppModel.self) private var model

    @State private var title = ""
    @State private var size: QuestSize = .medium
    @State private var dueDate: Date?
    @State private var categoryId: String?

    private let sizeLabels: [QuestSize: String] = [.small: "klein", .medium: "mittel", .large: "groß"]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture { onClose() }
                ScrollView {
                    panel
                        .padding(.horizontal, Theme.Spacing.s5)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: proxy.size.height, alignment: .center)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .onAppear(perform: fill)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s4) {
            Text("Quest bearbeiten")
                .font(Theme.display(Theme.FontSize.lg, weight: .semibold))
                .foregroundStyle(Theme.ColorToken.ink)

            VStack(alignment: .leading, spacing: Theme.Spacing.s1) {
                Text("Titel")
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
                TextField("", text: $title)
                    .ldField()
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.s1) {
                Text("Größe")
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
                HStack(spacing: Theme.Spacing.s2) {
                    sizeChip(QuestSize.small)
                    sizeChip(QuestSize.medium)
                    sizeChip(QuestSize.large)
                }
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.s1) {
                Text("Fällig am")
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
                DatePicker(
                    "",
                    selection: dueDateBinding,
                    displayedComponents: [.date]
                )
                .labelsHidden()
                .datePickerStyle(.compact)
                .ldFieldContainer()
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.s1) {
                Text("Kategorie")
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
                Picker("", selection: $categoryId) {
                    Text("Ohne Kategorie").tag(String?.none)
                    ForEach(model.categories, id: \.id) { category in
                        Text(category.name).tag(String?.some(category.id))
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .ldFieldContainer()
            }

            HStack(spacing: Theme.Spacing.s2) {
                Button {
                    save()
                } label: {
                    Text("Speichern")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .primary))

                Button {
                    onClose()
                } label: {
                    Text("Abbrechen")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LDButtonStyle(variant: .ghost))
            }
        }
        .padding(Theme.Spacing.s5)
        .background(Theme.ColorToken.bgRaised)
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(Theme.ColorToken.ink, lineWidth: 1.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
    }

    private var dueDateBinding: Binding<Date> {
        Binding(
            get: { dueDate ?? Date() },
            set: { dueDate = $0 }
        )
    }

    private func sizeChip(_ questSize: QuestSize) -> some View {
        let isActive = size == questSize
        return Button {
            size = questSize
        } label: {
            Text(sizeLabels[questSize] ?? questSize.rawValue)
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

    private func fill() {
        title = quest.title
        size = quest.size
        dueDate = quest.dueDate.flatMap { Dates.parseDateKey($0) }
        categoryId = quest.categoryId
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        onSave(trimmed, size, dueDate.map { Dates.dateKey($0) }, categoryId)
    }
}
