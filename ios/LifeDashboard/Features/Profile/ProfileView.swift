import SwiftUI

/// Web reference: `web/src/views/ProfileView.vue`. Values are static until the
/// data layer (step 4) computes them from the event log.
struct ProfileView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenTitle(text: "Profil")

            LDSection(title: "Level", isFirst: true) {
                HStack(spacing: Theme.Spacing.s3) {
                    Text("Level 0")
                        .font(Theme.body(Theme.FontSize.sm, weight: .semibold))
                    NumText(text: "0 XP", color: Theme.ColorToken.ink2)
                    NumText(text: "0 Münzen", color: Theme.ColorToken.ink2)
                }
                LevelBar(progress: 0)
            }

            LDSection(title: "Belohnungen") {
                MutedNote(text: "Noch keine Belohnungen.")
            }
        }
    }
}

/// Web `.level-bar`: thin bar, ink fill.
struct LevelBar: View {
    var progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Theme.ColorToken.line)
                Rectangle()
                    .fill(Theme.ColorToken.ink)
                    .frame(width: proxy.size.width * progress)
            }
        }
        .frame(height: 6)
        .clipShape(Capsule())
    }
}
