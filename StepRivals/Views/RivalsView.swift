import SwiftUI

struct RivalsView: View {
    @Environment(GameState.self) private var game
    @Environment(StepStore.self) private var steps
    @Environment(GameCenter.self) private var gc
    @State private var scope: GameCenter.Scope = .today

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                if gc.isAuthenticated {
                    scopePicker
                    leagueCard
                    let list = gc.ranking(scope, mySteps: myValue)
                    if list.count > 1 {
                        podium(list)
                        rankingList(list)
                    } else {
                        emptyFriends
                    }
                    inviteCard
                } else {
                    signInCard
                }
            }
            .padding(.horizontal, Metrics.padding)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .voltBackground(Volt.gold, Volt.blue)
        .refreshable { await gc.refresh() }
        .task { await gc.refresh() }
    }

    private var myValue: Int {
        switch scope {
        case .today: return steps.todaySteps
        case .effort: return steps.effortPercent
        case .week: return steps.weekSteps
        case .allTime: return steps.totalSteps
        }
    }

    private func valueText(_ v: Int) -> String {
        scope == .effort ? "\(v)%" : StepFormat.steps(v)
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(L("rivals.title")).font(VoltFont.display(28)).foregroundStyle(Volt.text)
                Text(L("rivals.subtitle")).font(VoltFont.medium(14)).foregroundStyle(Volt.muted)
            }
            Spacer()
            if gc.isAuthenticated {
                Button { gc.openDashboard(leaderboards: true) } label: { IconCircle(systemName: "gamecontroller.fill") }
                    .accessibilityLabel(L("rivals.gameCenter"))
            }
        }
        .padding(.top, 8)
    }

    private var scopePicker: some View {
        HStack(spacing: 6) {
            ForEach(GameCenter.Scope.allCases) { s in
                Button {
                    Haptics.tap()
                    withAnimation(.snappy) { scope = s }
                } label: {
                    Text(s.title)
                        .font(VoltFont.bold(13))
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(scope == s ? Volt.ink : Volt.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(scope == s ? Volt.volt : Volt.surface, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Volt.surface, in: Capsule())
    }

    // MARK: League

    @ViewBuilder
    private var leagueCard: some View {
        let pct = gc.globalPercentile[.week]
        if let league = League.from(percentile: pct) {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: league.icon)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(league.color)
                        .frame(width: 56, height: 56)
                        .background(league.color.opacity(0.15), in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(LF("league.title", league.title)).font(VoltFont.display(18)).foregroundStyle(Volt.text)
                        Text(LF("league.top", pct ?? 0)).font(VoltFont.medium(13)).foregroundStyle(Volt.muted)
                        if let next = League(rawValue: league.rawValue + 1) {
                            Text(LF("league.next", next.title, next.threshold))
                                .font(VoltFont.bold(12)).foregroundStyle(next.color)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        if scope == .effort {
            Text(L("rivals.effortExplain"))
                .font(VoltFont.medium(13))
                .foregroundStyle(Volt.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Podium

    private func podium(_ list: [GameCenter.Entry]) -> some View {
        let top = Array(list.prefix(3))
        let order = top.count == 3 ? [top[1], top[0], top[2]] : top
        return HStack(alignment: .bottom, spacing: 10) {
            ForEach(order) { e in
                let height: CGFloat = e.rank == 1 ? 120 : (e.rank == 2 ? 92 : 72)
                let color: Color = e.rank == 1 ? Volt.gold : (e.rank == 2 ? Color(hex: 0xC9D3E6) : Color(hex: 0xD08A4E))
                VStack(spacing: 8) {
                    if e.rank == 1 { Text("👑").font(.system(size: 24)).bobbing(lift: 4) }
                    Avatar(name: e.name, photo: e.photo, size: e.rank == 1 ? 60 : 50, ring: e.isMe ? Volt.volt : color)
                    Text(e.isMe ? L("rivals.you") : e.name)
                        .font(VoltFont.bold(13)).foregroundStyle(Volt.text).lineLimit(1)
                    ZStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(color.opacity(0.9))
                            .frame(height: height)
                        VStack(spacing: 2) {
                            Text("\(e.rank)").font(VoltFont.display(26)).foregroundStyle(Volt.ink)
                            Text(valueText(e.steps)).font(VoltFont.bold(12)).foregroundStyle(Volt.ink.opacity(0.8))
                                .lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .padding(.top, 10)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 8)
    }

    private func rankingList(_ list: [GameCenter.Entry]) -> some View {
        VStack(spacing: 8) {
            ForEach(list) { e in
                HStack(spacing: 12) {
                    Text("\(e.rank)")
                        .font(VoltFont.display(16))
                        .foregroundStyle(e.rank <= 3 ? Volt.gold : Volt.muted)
                        .frame(width: 26)
                    Avatar(name: e.name, photo: e.photo, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.isMe ? L("rivals.you") : e.name).font(VoltFont.bold(15)).foregroundStyle(Volt.text).lineLimit(1)
                        if e.isMe, let above = list.first(where: { $0.rank == e.rank - 1 }) {
                            Text(LF("rivals.gapAbove", valueText(above.steps - e.steps + 1), above.name))
                                .font(VoltFont.medium(12)).foregroundStyle(Volt.orange).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 4)
                    Text(valueText(e.steps))
                        .font(VoltFont.display(16))
                        .foregroundStyle(e.isMe ? Volt.volt : Volt.text)
                        .monospacedDigit()
                }
                .padding(12)
                .background(e.isMe ? Volt.volt.opacity(0.1) : Volt.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(e.isMe ? Volt.volt.opacity(0.6) : Volt.border.opacity(0.5), lineWidth: 1))
            }
        }
    }

    // MARK: Empty & invite

    private var emptyFriends: some View {
        Card {
            VStack(spacing: 12) {
                Text("🏁").font(.system(size: 44))
                Text(L("rivals.empty.title")).font(VoltFont.display(18)).foregroundStyle(Volt.text)
                Text(L("rivals.empty.body")).font(VoltFont.medium(14)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var inviteCard: some View {
        VStack(spacing: 10) {
            Button {
                Haptics.tap()
                gc.addFriends()
            } label: {
                Label(L("rivals.addFriends"), systemImage: "person.badge.plus")
            }
            .buttonStyle(VoltButtonStyle())

            ShareLink(item: AppConfig.site, message: Text(LF("rivals.shareText", StepFormat.steps(steps.todaySteps)))) {
                Label(L("rivals.invite"), systemImage: "square.and.arrow.up")
            }
            .buttonStyle(VoltButtonStyle(kind: .secondary))
        }
    }

    private var signInCard: some View {
        Card(padding: 22) {
            VStack(spacing: 16) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(Volt.gold)
                    .frame(width: 92, height: 92)
                    .background(Volt.gold.opacity(0.15), in: Circle())
                    .bobbing()
                Text(L("rivals.signin.title")).font(VoltFont.display(22)).foregroundStyle(Volt.text).multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 10) {
                    bullet("person.2.fill", L("rivals.signin.b1"))
                    bullet("chart.bar.xaxis", L("rivals.signin.b2"))
                    bullet("shield.fill", L("rivals.signin.b3"))
                }
                Button {
                    gc.authenticate()
                } label: {
                    Label(L("rivals.signin.button"), systemImage: "gamecontroller.fill")
                }
                .buttonStyle(VoltButtonStyle())
                Text(L("rivals.signin.hint"))
                    .font(VoltFont.medium(12)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func bullet(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(Volt.volt).frame(width: 24)
            Text(text).font(VoltFont.medium(14)).foregroundStyle(Volt.text).fixedSize(horizontal: false, vertical: true)
        }
    }
}
