import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case today
    case quests
    case week
    case profile

    var id: String { rawValue }

    var label: String {
        switch self {
        case .today: return "Heute"
        case .quests: return "Quests"
        case .week: return "Woche"
        case .profile: return "Profil"
        }
    }
}

@main
struct LifeDashboardApp: App {
    @State private var tab: AppTab = .today

    var body: some Scene {
        WindowGroup {
            RootView(selectedTab: $tab)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @Binding var selectedTab: AppTab

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                content
                    .padding(
                        EdgeInsets(
                            top: Theme.Spacing.s5,
                            leading: Theme.Spacing.s4,
                            bottom: Theme.Spacing.s5,
                            trailing: Theme.Spacing.s4
                        )
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            BottomNav(selection: $selectedTab)
        }
        .background(Theme.ColorToken.bg)
    }

    @ViewBuilder
    private var content: some View {
        switch selectedTab {
        case .today: TodayView()
        case .quests: QuestsView()
        case .week: WeekView()
        case .profile: ProfileView()
        }
    }
}
