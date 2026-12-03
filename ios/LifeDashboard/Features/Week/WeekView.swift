import SwiftUI

/// Web reference: `web/src/views/WeekView.vue`. Goals, block form and the
/// day-pager calendar follow in step 5 of IOS_PLAN.md.
struct WeekView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenTitle(text: "Woche")

            LDSection(title: "Wochenziele", isFirst: true) {
                MutedNote(text: "Wochenziele und Termine folgen mit der Datenhaltung.")
            }
        }
    }
}
