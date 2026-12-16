import SwiftUI
import StoreKit

/// Conversion levers (all transparent, App Review 3.1.2 compliant):
///  • Endowment: shows the player's own streak / level ("protect what you built").
///  • Loss aversion: real counts of journeys and history still locked.
///  • Anchoring: yearly as a tiny weekly price + "save X%".
///  • Default effect: best available plan pre-selected.
///  • Risk removal: 3-day trial with a clear timeline and "no payment today".
///  • Autonomy: on first launch a clear "continue free" path.
struct PaywallView: View {
    let source: PaywallSource
    @Environment(Store.self) private var store
    @Environment(GameState.self) private var game
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var selectedID: String?
    @State private var showClose = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { dismiss() } label: { IconCircle(systemName: "xmark", tint: Volt.muted, size: 36) }
                    .opacity(showClose ? 1 : 0.25)
                    .accessibilityLabel(L("paywall.notNow"))
            }
            .padding(.horizontal, Metrics.padding)
            .padding(.top, 6)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 18) {
                        hero
                        progressCard
                        features
                        plans.id("plans")
                        if selectedProduct.flatMap({ store.trialDays(of: $0) }) != nil { timeline }
                    }
                    .padding(.horizontal, Metrics.padding)
                    .padding(.bottom, 12)
                }
                .scrollIndicators(.hidden)
#if DEBUG
                .task {
                    guard ScreenshotMode.plan != nil else { return }
                    try? await Task.sleep(for: .seconds(5))
                    proxy.scrollTo("plans", anchor: .center)
                }
#endif
            }

            cta
                .padding(.horizontal, Metrics.padding)
                .padding(.top, 8)
        }
        .voltBackground(Volt.violet, Volt.volt)
        .onAppear {
            pickDefault()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                withAnimation(.easeIn(duration: 0.3)) { showClose = true }
            }
            if store.products.isEmpty { Task { await store.load() } }
        }
        .onChange(of: store.products.count) { _, _ in pickDefault() }
        .onChange(of: store.isPremium) { _, premium in
            if premium { Haptics.success(); dismiss() }
        }
        .alert(L("paywall.error"), isPresented: Binding(get: { store.errorMessage != nil },
                                                        set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    private var selectedProduct: Product? { store.products.first { $0.id == selectedID } }

    private func pickDefault() {
#if DEBUG
        if let plan = ScreenshotMode.plan, let p = store.products.first(where: { $0.id.hasSuffix(plan) }) {
            selectedID = p.id
            return
        }
#endif
        if selectedProduct != nil { return }
        selectedID = (store.yearly ?? store.weekly ?? store.lifetime)?.id
    }

    // MARK: Sections

    private var hero: some View {
        VStack(spacing: 8) {
            Text("⚡️")
                .font(.system(size: 56))
                .pulsing(from: 0.96, to: 1.06, duration: 1.3)
            Text(headline)
                .font(VoltFont.display(27))
                .foregroundStyle(Volt.text)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
            Text(L("paywall.subtitle"))
                .font(VoltFont.body(15))
                .foregroundStyle(Volt.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var headline: String {
        switch source {
        case .onboarding: return L("paywall.headline.onboarding")
        case .journey: return L("paywall.headline.journey")
        case .history: return L("paywall.headline.history")
        case .freeze: return L("paywall.headline.freeze")
        case .chest: return L("paywall.headline.chest")
        default: return L("paywall.headline")
        }
    }

    /// The player's own progress + real counts of what's locked.
    private var progressCard: some View {
        let lockedJourneys = Journey.all.filter { !AppConfig.freeJourneys.contains($0.id) }.count
        return HStack(spacing: 8) {
            if game.streak > 0 {
                stat("🔥", "\(game.streak)", L("paywall.stat.streak"), color: Volt.orange)
            } else {
                stat("🏅", "\(game.level.level)", L("paywall.stat.level"), color: Volt.volt)
            }
            stat("🗺️", "+\(lockedJourneys)", L("paywall.stat.journeys"), color: Volt.blue)
            stat("🧊", "+\(AppConfig.streakFreezesPerMonth)", L("paywall.stat.freezes"), color: Volt.violet)
        }
    }

    private func stat(_ icon: String, _ value: String, _ label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(icon).font(.system(size: 22))
            Text(value).font(VoltFont.display(20)).foregroundStyle(color)
            Text(label)
                .font(VoltFont.bold(11)).foregroundStyle(Volt.muted)
                .multilineTextAlignment(.center)
                .lineLimit(2).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Volt.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Volt.border.opacity(0.6), lineWidth: 1))
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 12) {
            feature("🗺️", LF("paywall.f.journeys", Journey.all.count))
            feature("📈", L("paywall.f.history"))
            feature("🧊", LF("paywall.f.freezes", AppConfig.streakFreezesPerMonth))
            feature("🎁", L("paywall.f.chest"))
            feature("💜", L("paywall.f.support"))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Volt.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func feature(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Text(icon).font(.system(size: 20)).frame(width: 28)
            Text(text).font(VoltFont.bold(15)).foregroundStyle(Volt.text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Volt.volt)
        }
    }

    @ViewBuilder
    private var plans: some View {
#if DEBUG
        if store.products.isEmpty, ScreenshotMode.shot != nil {
            DemoPlans(selected: ScreenshotMode.plan ?? "yearly")
        } else {
            realPlans
        }
#else
        realPlans
#endif
    }

    @ViewBuilder
    private var realPlans: some View {
        if store.products.isEmpty {
            VStack(spacing: 10) {
                if store.isLoading {
                    ProgressView().tint(Volt.text)
                } else {
                    Text(L("paywall.unavailable")).font(VoltFont.medium(14)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
                    Button(L("paywall.retry")) { Task { await store.load() } }
                        .buttonStyle(VoltButtonStyle(kind: .secondary, height: 44))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 100)
        } else {
            VStack(spacing: 12) {
                if let y = store.yearly {
                    planRow(y, title: L("paywall.plan.yearly"),
                            detail: store.weeklyEquivalent(of: y).map { LF("paywall.perWeekOnly", $0) },
                            badge: store.yearlySavingsPercent.map { LF("paywall.save", $0) } ?? L("paywall.bestValue"))
                }
                if let w = store.weekly {
                    planRow(w, title: L("paywall.plan.weekly"), detail: nil, badge: nil)
                }
                if let l = store.lifetime {
                    planRow(l, title: L("paywall.plan.lifetime"), detail: L("paywall.lifetimeDetail"), badge: nil)
                }
            }
            .padding(.top, 6)
        }
    }

    private func planRow(_ product: Product, title: String, detail: String?, badge: String?) -> some View {
        let selected = selectedID == product.id
        let trial = store.trialDays(of: product)
        return Button {
            Haptics.tap()
            withAnimation(.spring(response: 0.3)) { selectedID = product.id }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(selected ? Volt.volt : Volt.border)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(VoltFont.display(15)).foregroundStyle(Volt.text)
                    if let t = trial {
                        Pill(text: LF("paywall.trialBadge", t), color: Volt.volt.opacity(0.18), textColor: Volt.volt)
                    }
                    if let d = detail {
                        Text(d).font(VoltFont.medium(13)).foregroundStyle(Volt.muted)
                    }
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(product.displayPrice).font(VoltFont.display(16)).foregroundStyle(Volt.text)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text(store.periodText(of: product)).font(VoltFont.medium(12)).foregroundStyle(Volt.muted)
                }
            }
            .padding(16)
            .background(Volt.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(selected ? Volt.volt : Volt.border, lineWidth: selected ? 2.5 : 1.5))
            .shadow(color: Volt.volt.opacity(selected ? 0.25 : 0), radius: 14)
            .overlay(alignment: .topTrailing) {
                if let b = badge { Pill(text: b, color: Volt.gold, textColor: Volt.ink).offset(x: -14, y: -12) }
            }
        }
        .buttonStyle(PressableStyle())
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 14) {
            timelineRow("lock.open.fill", L("paywall.tl.today"), L("paywall.tl.todayDetail"), color: Volt.volt)
            timelineRow("bell.fill", L("paywall.tl.day2"), L("paywall.tl.day2Detail"), color: Volt.blue)
            timelineRow("star.fill", L("paywall.tl.end"), L("paywall.tl.endDetail"), color: Volt.violet)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Volt.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func timelineRow(_ icon: String, _ title: String, _ detail: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Volt.ink)
                .frame(width: 30, height: 30)
                .background(color, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(VoltFont.bold(15)).foregroundStyle(Volt.text)
                Text(detail).font(VoltFont.body(13)).foregroundStyle(Volt.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var cta: some View {
        VStack(spacing: 8) {
            Button {
                guard let product = selectedProduct else {
                    Task { await store.load() }
                    return
                }
                Haptics.heavy()
                Task { await store.purchase(product) }
            } label: {
                HStack(spacing: 10) {
                    if store.purchaseInFlight { ProgressView().tint(Volt.ink) }
                    Text(ctaTitle)
                }
            }
            .buttonStyle(VoltButtonStyle(height: 62))
            .disabled(store.purchaseInFlight)
            .id(ctaTitle)

            if selectedProduct.flatMap({ store.trialDays(of: $0) }) != nil {
                Text(L("paywall.noPaymentNow"))
                    .font(VoltFont.bold(13))
                    .foregroundStyle(Volt.volt)
                    .multilineTextAlignment(.center)
            }

            Text(ctaSubtitle)
                .font(VoltFont.medium(12))
                .foregroundStyle(Volt.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if source == .onboarding {
                Button { dismiss() } label: {
                    VStack(spacing: 2) {
                        Text(L("paywall.free.button"))
                        Text(L("paywall.free.detail"))
                            .font(VoltFont.medium(11))
                            .foregroundStyle(Volt.muted)
                    }
                }
                .buttonStyle(VoltButtonStyle(kind: .secondary, height: 54))
            }

            HStack(spacing: 16) {
                Button(L("paywall.notNow")) { dismiss() }
                Button(L("paywall.restore")) { Task { await store.restore() } }
                Button(L("paywall.terms.link")) { openURL(AppConfig.termsURL) }
                Button(L("paywall.privacy")) { openURL(AppConfig.privacyURL) }
            }
            .font(VoltFont.bold(12))
            .foregroundStyle(Volt.muted)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.bottom, 4)
        }
    }

    private var ctaTitle: String {
#if DEBUG
        if store.products.isEmpty, ScreenshotMode.shot != nil {
            return ScreenshotMode.plan == "lifetime" ? L("paywall.cta.lifetime") : LF("paywall.cta.trial", 3)
        }
#endif
        guard let p = selectedProduct else { return store.isLoading ? L("paywall.loading") : L("paywall.retry") }
        if let days = store.trialDays(of: p) { return LF("paywall.cta.trial", days) }
        return p.subscription == nil ? L("paywall.cta.lifetime") : L("paywall.continue")
    }

    private var ctaSubtitle: String {
#if DEBUG
        if store.products.isEmpty, ScreenshotMode.shot != nil {
            switch ScreenshotMode.plan {
            case "lifetime": return L("paywall.oneTime")
            case "weekly": return LF("paywall.terms.trial", 3, "€2.99 " + L("paywall.perWeek"))
            default: return LF("paywall.terms.trial", 3, "€24.99 " + L("paywall.perYear"))
            }
        }
#endif
        guard let p = selectedProduct else { return "" }
        if p.subscription == nil { return L("paywall.oneTime") }
        let price = "\(p.displayPrice) \(store.periodText(of: p))"
        if let days = store.trialDays(of: p) { return LF("paywall.terms.trial", days, price) }
        return LF("paywall.terms", price)
    }
}

#if DEBUG
/// Screenshot mode only: the simulator can't load App Store products, so show the real
/// App Store Connect prices statically.
private struct DemoPlans: View {
    let selected: String

    var body: some View {
        VStack(spacing: 12) {
            row("yearly", L("paywall.plan.yearly"), "€24.99", L("paywall.perYear"),
                detail: LF("paywall.perWeekOnly", "€0.48"), badge: LF("paywall.save", 84), trial: true)
            row("weekly", L("paywall.plan.weekly"), "€2.99", L("paywall.perWeek"), detail: nil, badge: nil, trial: true)
            row("lifetime", L("paywall.plan.lifetime"), "€39.99", L("paywall.once"),
                detail: L("paywall.lifetimeDetail"), badge: nil, trial: false)
        }
        .padding(.top, 6)
    }

    private func row(_ id: String, _ title: String, _ price: String, _ period: String,
                     detail: String?, badge: String?, trial: Bool) -> some View {
        let on = selected == id
        return HStack(spacing: 12) {
            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(on ? Volt.volt : Volt.border)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(VoltFont.display(15)).foregroundStyle(Volt.text)
                if trial { Pill(text: LF("paywall.trialBadge", 3), color: Volt.volt.opacity(0.18), textColor: Volt.volt) }
                if let detail { Text(detail).font(VoltFont.medium(13)).foregroundStyle(Volt.muted) }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Text(price).font(VoltFont.display(16)).foregroundStyle(Volt.text)
                Text(period).font(VoltFont.medium(12)).foregroundStyle(Volt.muted)
            }
        }
        .padding(16)
        .background(Volt.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .stroke(on ? Volt.volt : Volt.border, lineWidth: on ? 2.5 : 1.5))
        .overlay(alignment: .topTrailing) {
            if let badge { Pill(text: badge, color: Volt.gold, textColor: Volt.ink).offset(x: -14, y: -12) }
        }
    }
}
#endif
