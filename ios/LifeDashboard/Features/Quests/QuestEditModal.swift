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
    @State private var categoryId: String?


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
            Text("To-do bearbeiten")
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
                Text("Kategorie")
                    .font(Theme.body(Theme.FontSize.sm))
                    .muted()
                Picker("", selection: $categoryId) {
                    Text("To-dos").tag(String?.none)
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

    private func fill() {
        title = quest.title
        categoryId = quest.categoryId
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        onSave(trimmed, quest.size, quest.dueDate, categoryId)
    }
}
