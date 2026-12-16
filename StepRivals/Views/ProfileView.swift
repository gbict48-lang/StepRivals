import SwiftUI
import StoreKit

struct ProfileView: View {
    @Environment(GameState.self) private var game
    @Environment(StepStore.self) private var steps
    @Environment(GameCenter.self) private var gc
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var showGoal = false
    @State private var selectedBadge: BadgeDef?
    @State private var notificationsOn = Notifier.enabled
    @State private var showManage = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                levelCard
                if !store.isPremium { premiumBanner }
                badges
                settings
            }
            .padding(.horizontal, Metrics.padding)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .voltBackground(Volt.volt, Volt.violet)
        .sheet(isPresented: $showGoal) { GoalPicker().presentationDetents([.medium]) }
        .sheet(item: $selectedBadge) { b in badgeSheet(b).presentationDetents([.height(320)]) }
        .manageSubscriptionsSheet(isPresented: $showManage)
    }

    // MARK: Level

    private var levelCard: some View {
        let lv = game.level
        return Card(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Avatar(name: gc.playerName ?? "?", size: 64, ring: Volt.volt)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(gc.playerName ?? L("profile.you")).font(VoltFont.display(22)).foregroundStyle(Volt.text).lineLimit(1)
                        Text(LF("profile.levelTitle", lv.level, Rank.title(level: lv.level)))
                            .font(VoltFont.bold(14)).foregroundStyle(Volt.volt)
                    }
                    Spacer()
                    if store.isPremium { Pill(text: "PRO", icon: "crown.fill", color: Volt.gold, textColor: Volt.ink) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    ProgressBar(value: Double(lv.into) / Double(lv.needed), color: Volt.volt, height: 10)
                    Text(LF("profile.xpToNext", lv.needed - lv.into, lv.level + 1))
                        .font(VoltFont.medium(12)).foregroundStyle(Volt.muted)
                }
                HStack(spacing: 10) {
                    mini("flame.fill", "\(game.streak)", L("profile.streak"), Volt.orange)
                    mini("snowflake", "\(game.freezesBanked)", L("profile.freezes"), Volt.blue)
                    mini("medal.fill", "\(game.earnedBadges.count)/\(BadgeDef.all.count)", L("profile.badges"), Volt.gold)
                }
            }
        }
        .padding(.top, 8)
    }

    private func mini(_ icon: String, _ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(color)
            Text(value).font(VoltFont.display(17)).foregroundStyle(Volt.text)
            Text(label).font(VoltFont.medium(11)).foregroundStyle(Volt.muted).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Volt.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var premiumBanner: some View {
        Button {
            game.paywallSource = .settings
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "crown.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(Volt.ink)
                    .frame(width: 44, height: 44).background(Volt.ink.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.isEligibleForTrial ? L("premium.banner.trial") : L("premium.banner.title"))
                        .font(VoltFont.display(16)).foregroundStyle(Volt.ink)
                    Text(L("premium.banner.subtitle")).font(VoltFont.medium(12)).foregroundStyle(Volt.ink.opacity(0.75))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Volt.ink)
            }
            .padding(14)
            .background(Volt.gold, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Badges

    private var badges: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: L("profile.badgesTitle"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 12) {
                ForEach(BadgeDef.all) { b in
                    let earned = game.earnedBadges[b.id] != nil
                    Button { selectedBadge = b } label: {
                        VStack(spacing: 6) {
                            Image(systemName: b.icon)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(earned ? Volt.ink : Volt.muted.opacity(0.5))
                                .frame(width: 58, height: 58)
                                .background(earned ? b.color : Volt.raised, in: Circle())
                                .overlay(Circle().stroke(earned ? b.color.opacity(0.5) : Volt.border, lineWidth: 3).padding(-4))
                            Text(b.title)
                                .font(VoltFont.bold(10))
                                .foregroundStyle(earned ? Volt.text : Volt.muted)
                                .lineLimit(2).multilineTextAlignment(.center)
                                .frame(height: 26, alignment: .top)
                        }
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
    }

    private func badgeSheet(_ b: BadgeDef) -> some View {
        let date = game.earnedBadges[b.id]
        return VStack(spacing: 14) {
            Image(systemName: b.icon)
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(date != nil ? Volt.ink : Volt.muted)
                .frame(width: 96, height: 96)
                .background(date != nil ? b.color : Volt.raised, in: Circle())
            Text(b.title).font(VoltFont.display(22)).foregroundStyle(Volt.text)
            Text(b.detail).font(VoltFont.medium(15)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
            if let date {
                Pill(text: LF("profile.earnedOn", date.formatted(date: .abbreviated, time: .omitted)), icon: "checkmark", color: Volt.volt, textColor: Volt.ink)
            } else {
                Pill(text: L("profile.locked"), icon: "lock.fill")
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Volt.surface)
    }

    // MARK: Settings

    private var settings: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: L("settings.title"))
            VStack(spacing: 0) {
                row("target", L("settings.goal"), value: StepFormat.steps(game.goal)) { showGoal = true }
                divider
                HStack(spacing: 12) {
                    Image(systemName: "bell.fill").foregroundStyle(Volt.volt).frame(width: 24)
                    Toggle(L("settings.notifications"), isOn: Binding(get: { notificationsOn }, set: { on in
                        notificationsOn = on
                        Notifier.enabled = on
                        if on {
                            Task {
                                if await Notifier.requestPermission() {
                                    game.evaluate()
                                } else {
                                    notificationsOn = false
                                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                                }
                            }
                        } else {
                            Notifier.cancelAll()
                        }
                    }))
                    .font(VoltFont.medium(15)).foregroundStyle(Volt.text)
                }
                .padding(14)
                divider
                row("heart.fill", L("settings.health"), value: nil) {
                    Task { await steps.requestAuthorization() }
                }
                divider
                row("gamecontroller.fill", L("settings.gameCenter"), value: gc.isAuthenticated ? (gc.playerName ?? "") : L("settings.signIn")) {
                    gc.isAuthenticated ? gc.openDashboard() : gc.authenticate()
                }
            }
            .background(Volt.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            VStack(spacing: 0) {
                if store.isPremium {
                    row("crown.fill", L("settings.manage"), value: nil) { showManage = true }
                    divider
                }
                row("arrow.clockwise", L("settings.restore"), value: nil) { Task { await store.restore() } }
                divider
                row("questionmark.circle.fill", L("settings.support"), value: nil) { openURL(AppConfig.supportURL) }
                divider
                row("hand.raised.fill", L("settings.privacy"), value: nil) { openURL(AppConfig.privacyURL) }
                divider
                row("doc.text.fill", L("settings.terms"), value: nil) { openURL(AppConfig.termsURL) }
            }
            .background(Volt.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            Text("StepRivals \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .font(VoltFont.medium(12)).foregroundStyle(Volt.muted)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
        }
    }

    private var divider: some View { Rectangle().fill(Volt.border.opacity(0.5)).frame(height: 1).padding(.leading, 50) }

    private func row(_ icon: String, _ title: String, value: String?, action: @escaping () -> Void) -> some View {
        Button(action: { Haptics.tap(); action() }) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(Volt.volt).frame(width: 24)
                Text(title).font(VoltFont.medium(15)).foregroundStyle(Volt.text)
                Spacer()
                if let value { Text(value).font(VoltFont.medium(14)).foregroundStyle(Volt.muted).lineLimit(1) }
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Volt.muted)
            }
            .padding(14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Daily goal: presets plus fine-tuning, with a nudge toward an achievable number.
struct GoalPicker: View {
    @Environment(GameState.self) private var game
    @Environment(StepStore.self) private var steps
    @Environment(\.dismiss) private var dismiss
    @State private var value = AppConfig.defaultGoal

    var body: some View {
        VStack(spacing: 18) {
            Text(L("goal.title")).font(VoltFont.display(22)).foregroundStyle(Volt.text)
            Text(StepFormat.steps(value)).font(VoltFont.display(52)).foregroundStyle(Volt.volt)
                .contentTransition(.numericText(value: Double(value)))
            HStack(spacing: 16) {
                stepButton("minus") { value = max(1_000, value - 500) }
                Slider(value: Binding(get: { Double(value) }, set: { value = Int($0 / 500) * 500 }), in: 2_000...30_000)
                    .tint(Volt.volt)
                stepButton("plus") { value = min(50_000, value + 500) }
            }
            if steps.average30 > 0 {
                Text(LF("goal.hint", StepFormat.steps(steps.average30)))
                    .font(VoltFont.medium(13)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
            }
            Button(L("goal.save")) {
                game.goal = value
                Haptics.success()
                dismiss()
            }
            .buttonStyle(VoltButtonStyle())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Volt.surface)
        .onAppear { value = game.goal }
    }

    private func stepButton(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); withAnimation(.snappy) { action() } } label: { IconCircle(systemName: icon, size: 44) }
    }
}
