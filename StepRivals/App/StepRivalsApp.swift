import SwiftUI

@main
struct StepRivalsApp: App {
    @State private var game = GameState.shared
    @State private var steps = StepStore.shared
    @State private var gameCenter = GameCenter.shared
    @State private var store: Store
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let store = Store()
        _store = State(initialValue: store)
        let game = GameState.shared
        game.isPremium = { store.isPremium }

        var lastSubmit = Date.distantPast
        StepStore.shared.onUpdate = {
            GameState.shared.evaluate()
            // Leaderboards: at most every 2 minutes.
            guard Date().timeIntervalSince(lastSubmit) > 120 else { return }
            lastSubmit = .now
            let s = StepStore.shared
            Task { await GameCenter.shared.submit(today: s.todaySteps, week: s.weekSteps, total: s.totalSteps, effort: s.effortPercent) }
        }

#if DEBUG
        if let shot = ScreenshotMode.shot {
            ScreenshotMode.prepare(shot: shot)
            return
        }
#endif
        // Registered at every launch (also background launches) so Health can wake us when steps change.
        if game.hasOnboarded {
            Task { await StepStore.shared.start() }
            GameCenter.shared.authenticate()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(game)
                .environment(steps)
                .environment(gameCenter)
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Volt.volt)
        }
        .onChange(of: scenePhase) { _, phase in
            game.isForeground = phase == .active
            if phase == .active, game.hasOnboarded {
                Task {
                    await steps.refresh()
                    await gameCenter.refresh()
                }
            }
            if phase == .background { game.updateWidget(force: true) }
        }
    }
}

struct RootView: View {
    @Environment(GameState.self) private var game
    @Environment(Store.self) private var store

    var body: some View {
        @Bindable var game = game
        ZStack(alignment: .top) {
            if game.hasOnboarded {
                MainTabView().transition(.opacity)
            } else {
                OnboardingView().transition(.opacity)
            }
            if let toast = game.toast {
                ToastView(toast: toast)
                    .padding(.horizontal, Metrics.padding)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2)
            }
            if game.celebrate {
                ConfettiView()
                    .ignoresSafeArea()
                    .zIndex(3)
                    .onAppear {
                        Haptics.success()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { game.celebrate = false }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.35), value: game.hasOnboarded)
        .fullScreenCover(item: $game.paywallSource) { source in
            PaywallView(source: source)
        }
        .onChange(of: store.isPremium) { _, _ in game.evaluate() }
    }
}

struct ToastView: View {
    let toast: GameState.Toast

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: toast.icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Volt.ink)
                .frame(width: 40, height: 40)
                .background(toast.color, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(toast.title).font(VoltFont.display(15)).foregroundStyle(Volt.text)
                Text(toast.detail).font(VoltFont.medium(13)).foregroundStyle(Volt.muted).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Volt.raised, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(toast.color.opacity(0.6), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
    }
}

enum MainTab: Hashable { case today, rivals, journeys, stats, profile }

struct MainTabView: View {
    @State private var tab: MainTab = {
#if DEBUG
        return ScreenshotMode.initialTab
#else
        return .today
#endif
    }()

    var body: some View {
        TabView(selection: $tab) {
            TodayView(tab: $tab)
                .tabItem { Label(L("tab.today"), systemImage: "figure.walk") }
                .tag(MainTab.today)
            RivalsView()
                .tabItem { Label(L("tab.rivals"), systemImage: "trophy.fill") }
                .tag(MainTab.rivals)
            JourneysView()
                .tabItem { Label(L("tab.journeys"), systemImage: "map.fill") }
                .tag(MainTab.journeys)
            StatsView()
                .tabItem { Label(L("tab.stats"), systemImage: "chart.bar.fill") }
                .tag(MainTab.stats)
            ProfileView()
                .tabItem { Label(L("tab.profile"), systemImage: "person.crop.circle.fill") }
                .tag(MainTab.profile)
        }
        .onAppear {
            let a = UITabBarAppearance()
            a.configureWithOpaqueBackground()
            a.backgroundColor = UIColor(Volt.surface)
            a.shadowColor = UIColor(Volt.border)
            UITabBar.appearance().standardAppearance = a
            UITabBar.appearance().scrollEdgeAppearance = a
        }
    }
}
