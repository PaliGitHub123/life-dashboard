import SwiftUI

/// Web reference: `web/src/views/QuestsView.vue`. Categories, form and lanes
/// follow in step 5 of IOS_PLAN.md; the empty state is verbatim from the web.
struct QuestsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenTitle(text: "Quests")

            LDSection(title: "Quests", isFirst: true) {
                MutedNote(text: "Alle Quests erledigt. Neue anlegen oder einen gemütlichen Abend machen.")
            }
        }
    }
}
