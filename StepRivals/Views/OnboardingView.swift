import SwiftUI

struct OnboardingView: View {
    @Environment(GameState.self) private var game
    @Environment(StepStore.self) private var steps
    @Environment(GameCenter.self) private var gc
    @Environment(Store.self) private var store
    @State private var page = 0
    @State private var goal = AppConfig.defaultGoal
    @State private var healthDone = false

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcome.tag(0)
                goalPage.tag(1)
                healthPage.tag(2)
                rivalsPage.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .animation(.easeInOut, value: page)

            Button(action: next) {
                Text(buttonTitle)
            }
            .buttonStyle(VoltButtonStyle(height: 60))
            .padding(.horizontal, Metrics.padding)
            .padding(.bottom, 12)

            if page >= 2 {
                Button(L("onboarding.skip")) { advance() }
                    .font(VoltFont.bold(14))
                    .foregroundStyle(Volt.muted)
                    .padding(.bottom, 8)
            }
        }
        .voltBackground(page % 2 == 0 ? Volt.blue : Volt.volt, page == 3 ? Volt.gold : Volt.violet)
    }

    private var buttonTitle: String {
        switch page {
        case 0: return L("onboarding.start")
        case 1: return LF("onboarding.goalButton", StepFormat.steps(goal))
        case 2: return L("onboarding.connectHealth")
        default: return L("onboarding.signInGC")
        }
    }

    private func next() {
        Haptics.tap()
        switch page {
        case 1:
            game.goal = goal
            advance()
        case 2:
            Task {
                await steps.requestAuthorization()
                healthDone = true
                advance()
            }
        case 3:
            gc.authenticate()
            finish()
        default:
            advance()
        }
    }

    private func advance() {
        if page < 3 { withAnimation { page += 1 } } else { finish() }
    }

    private func finish() {
        if !healthDone { Task { await steps.start() } }
        game.hasOnboarded = true
        if !store.isPremium {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { game.paywallSource = .onboarding }
        }
    }

    // MARK: Pages

    private var welcome: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                StepRing(progress: 0.78, lineWidth: 26)
                    .frame(width: 220, height: 220)
                VStack(spacing: 2) {
                    Text("🏃").font(.system(size: 54)).bobbing(lift: 6, duration: 0.7)
                    Text("7,842").font(VoltFont.display(30)).foregroundStyle(Volt.text)
                }
            }
            Text(L("onboarding.welcome.title"))
                .font(VoltFont.display(32)).foregroundStyle(Volt.text)
                .multilineTextAlignment(.center)
            Text(L("onboarding.welcome.body"))
                .font(VoltFont.medium(16)).foregroundStyle(Volt.muted)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(.horizontal, 28)
        .task {
            // Ask right away; the in-app reminders are a big part of the game.
            if !game.notificationsAsked {
                game.notificationsAsked = true
                _ = await Notifier.requestPermission()
            }
        }
    }

    private var goalPage: some View {
        VStack(spacing: 20) {
            Spacer()
            Text(L("onboarding.goal.title")).font(VoltFont.display(28)).foregroundStyle(Volt.text).multilineTextAlignment(.center)
            Text(L("onboarding.goal.body")).font(VoltFont.medium(15)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
            VStack(spacing: 10) {
                ForEach([(5_000, "onboarding.goal.easy", "🌱"), (8_000, "onboarding.goal.balanced", "⚡️"),
                         (10_000, "onboarding.goal.classic", "🔥"), (12_500, "onboarding.goal.beast", "🦾")], id: \.0) { option in
                    Button {
                        Haptics.tap()
                        withAnimation(.snappy) { goal = option.0 }
                    } label: {
                        HStack(spacing: 12) {
                            Text(option.2).font(.system(size: 26))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(StepFormat.steps(option.0)).font(VoltFont.display(18)).foregroundStyle(Volt.text)
                                Text(L(option.1)).font(VoltFont.medium(13)).foregroundStyle(Volt.muted)
                            }
                            Spacer()
                            Image(systemName: goal == option.0 ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(goal == option.0 ? Volt.volt : Volt.border)
                        }
                        .padding(14)
                        .background(Volt.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(goal == option.0 ? Volt.volt : Volt.border.opacity(0.6), lineWidth: goal == option.0 ? 2 : 1))
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            Spacer()
        }
        .padding(.horizontal, Metrics.padding)
    }

    private var healthPage: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "heart.fill")
                .font(.system(size: 54, weight: .bold))
                .foregroundStyle(Volt.coral)
                .frame(width: 120, height: 120)
                .background(Volt.coral.opacity(0.15), in: Circle())
                .pulsing()
            Text(L("onboarding.health.title")).font(VoltFont.display(28)).foregroundStyle(Volt.text).multilineTextAlignment(.center)
            Text(L("onboarding.health.body")).font(VoltFont.medium(15)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
            Label(L("onboarding.health.privacy"), systemImage: "lock.fill")
                .font(VoltFont.bold(13)).foregroundStyle(Volt.volt)
            Spacer()
        }
        .padding(.horizontal, 28)
    }

    private var rivalsPage: some View {
        VStack(spacing: 22) {
            Spacer()
            HStack(spacing: -14) {
                Avatar(name: "Lisa", size: 64, ring: Volt.bg)
                Avatar(name: "You", size: 84, ring: Volt.volt).zIndex(1)
                Avatar(name: "Noah", size: 64, ring: Volt.bg)
            }
            Text(L("onboarding.rivals.title")).font(VoltFont.display(28)).foregroundStyle(Volt.text).multilineTextAlignment(.center)
            Text(L("onboarding.rivals.body")).font(VoltFont.medium(15)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
            Spacer()
        }
        .padding(.horizontal, 28)
    }
}
