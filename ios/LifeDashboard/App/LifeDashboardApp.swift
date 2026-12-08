import SwiftUI
import LifeCore

enum AppTab: String, CaseIterable, Identifiable {
    case today
    case quests
    case week
    case profile

    var id: String { rawValue }

    var label: String {
        switch self {
        case .today: return "Heute"
        case .quests: return "To-dos"
        case .week: return "Woche"
        case .profile: return "Profil"
        }
    }
}

@main
struct LifeDashboardApp: App {
    @State private var tab: AppTab = .today
    @State private var model: AppModel

    init() {
        let config: AppConfig
        if let url = Bundle.main.url(forResource: "defaults", withExtension: "json"),
           let loaded = try? AppConfig.load(from: url) {
            config = loaded
        } else {
            config = AppConfig(
                xp: .init(miniStart: 5, focusRound15: 10, focusRound25: 20,
                          questSmall: 10, questMedium: 20, questLarge: 40, habitChecked: 5),
                xpPerCoin: 10, levelBase: 100,
                weeklyGoals: .init(focusRounds: 6, recoveryBlocks: 3, coupleBlocks: 2),
                focus: .init(defaultMode: "15/5",
                             modes: ["15/5": .init(focus: 15, break: 5), "25/5": .init(focus: 25, break: 5)],
                             miniStartMinutes: 5)
            )
        }
        let database = try! LifeDatabase(path: LifeDatabase.defaultPath())
        _model = State(initialValue: AppModel(database: database, config: config))
        // Debug/testing affordance: launch with START_TAB=quests|week|profile.
        if let raw = ProcessInfo.processInfo.environment["START_TAB"],
           let initial = AppTab(rawValue: raw) {
            _tab = State(initialValue: initial)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(selectedTab: $tab)
                .environment(model)
                .preferredColorScheme(.light)
                .task { model.load() }
        }
    }
}

struct RootView: View {
    @Binding var selectedTab: AppTab
    @Environment(AppModel.self) private var model
    // The compass views live outside the tab bar; the profile links to them
    // (web: /compass and /compass/lost routes).
    @State private var showCompass = false
    @State private var showCompassLost = false

    var body: some View {
        VStack(spacing: 0) {
            if model.session != nil || model.breakEndsAt != nil {
                FocusBar()
            }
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
        .overlay {
            if model.startPromptOpen {
                FocusStartModal()
            } else if model.roundComplete || model.breakEnded {
                FocusBreakModal()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .init("openQuests"))) { _ in
            selectedTab = .quests
        }
        .onReceive(NotificationCenter.default.publisher(for: .init("openProfile"))) { _ in
            selectedTab = .profile
        }
        .onReceive(NotificationCenter.default.publisher(for: .init("openCompass"))) { _ in
            showCompass = true
            showCompassLost = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .init("openCompassLost"))) { _ in
            showCompassLost = true
            showCompass = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .init("closeCompass"))) { _ in
            showCompass = false
            showCompassLost = false
        }
    }

    @ViewBuilder
    private var content: some View {
        if showCompassLost {
            CompassLostView()
        } else if showCompass {
            CompassView()
        } else {
            switch selectedTab {
            case .today: TodayView()
            case .quests: QuestsView()
            case .week: WeekView()
            case .profile: ProfileView()
            }
        }
    }
}
