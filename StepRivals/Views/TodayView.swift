import SwiftUI
import Charts

struct TodayView: View {
    @Binding var tab: MainTab
    @Environment(GameState.self) private var game
    @Environment(StepStore.self) private var steps
    @Environment(GameCenter.self) private var gc
    @Environment(Store.self) private var store
    @State private var chestShown: Int?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                ringCard
                rivalStrip
                questsCard
                hourlyCard
                journeyCard
                weekStrip
            }
            .padding(.horizontal, Metrics.padding)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .voltBackground()
        .refreshable { await steps.refresh() }
    }

    // MARK: Header

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: .now)
        let key = h < 12 ? "today.morning" : (h < 18 ? "today.afternoon" : "today.evening")
        if let name = gc.playerName { return LF(key + ".name", name) }
        return L(key)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide)).uppercased())
                    .font(VoltFont.bold(12)).kerning(1).foregroundStyle(Volt.muted)
                Text(greeting)
                    .font(VoltFont.display(26))
                    .foregroundStyle(Volt.text)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer()
            HStack(spacing: 6) {
                Pill(text: "\(game.streak)", icon: "flame.fill",
                     color: game.streak > 0 ? Volt.orange.opacity(0.18) : Volt.raised,
                     textColor: game.streak > 0 ? Volt.orange : Volt.muted)
                Pill(text: LF("level.short", game.level.level), color: Volt.volt.opacity(0.15), textColor: Volt.volt)
            }
        }
        .padding(.top, 8)
    }

    // MARK: Ring

    private var ringCard: some View {
        Card(padding: 20) {
            VStack(spacing: 18) {
                ZStack {
                    StepRing(progress: game.progress, lineWidth: 22)
                    milestoneTicks
                    VStack(spacing: 4) {
                        Image(systemName: "figure.walk")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Volt.volt)
                        Text(StepFormat.steps(game.today))
                            .font(VoltFont.display(48))
                            .foregroundStyle(Volt.text)
                            .contentTransition(.numericText(value: Double(game.today)))
                            .animation(.snappy, value: game.today)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text(LF("today.ofGoal", StepFormat.steps(game.goal)))
                            .font(VoltFont.medium(14))
                            .foregroundStyle(Volt.muted)
                        if game.tierToday != .none {
                            Pill(text: game.tierToday.title, icon: "medal.fill", color: game.tierToday.color, textColor: Volt.ink)
                                .padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, 36)
                }
                .frame(width: 250, height: 250)
                .frame(maxWidth: .infinity)

                statusLine

                HStack(spacing: 10) {
                    statTile(icon: "point.topleft.down.to.point.bottomright.curvepath.fill", value: StepFormat.distance(km: steps.todayKm), label: L("today.distance"), color: Volt.blue)
                    statTile(icon: "flame.fill", value: "\(Int(steps.todayKcal))", label: L("today.kcal"), color: Volt.coral)
                    statTile(icon: "stairs", value: "\(steps.todayFloors)", label: L("today.floors"), color: Volt.violet)
                }

                if game.chestAvailable || chestShown != nil || game.chestReward != nil {
                    chestButton
                }
            }
        }
    }

    /// Small dots at 25/50/75 % so every quarter feels like a win.
    private var milestoneTicks: some View {
        GeometryReader { geo in
            let r = geo.size.width / 2
            ForEach([0.25, 0.5, 0.75], id: \.self) { f in
                let angle = Angle.degrees(f * 360 - 90)
                Circle()
                    .fill(game.progress >= f ? Volt.ink : Volt.muted.opacity(0.6))
                    .frame(width: 6, height: 6)
                    .position(x: r + cos(angle.radians) * r, y: r + sin(angle.radians) * r)
            }
        }
    }

    private var statusLine: some View {
        let text: String
        let color: Color
        if game.goalReached {
            text = game.tierToday == .gold ? L("today.status.gold") : L("today.status.done")
            color = Volt.volt
        } else {
            let diff = game.today - game.paceTarget
            if diff >= 0 {
                text = LF("today.status.ahead", StepFormat.steps(diff))
                color = Volt.volt
            } else {
                let minutes = max(1, (game.toGo + 99) / 100)
                text = LF("today.status.behind", StepFormat.steps(game.toGo), minutes)
                color = Volt.orange
            }
        }
        return Text(text)
            .font(VoltFont.bold(15))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func statTile(icon: String, value: String, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(color)
            Text(value).font(VoltFont.display(17)).foregroundStyle(Volt.text).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(VoltFont.medium(11)).foregroundStyle(Volt.muted).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Volt.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var chestButton: some View {
        Button {
            guard game.chestAvailable else { return }
            let reward = game.openChest()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { chestShown = reward }
        } label: {
            HStack(spacing: 12) {
                Text(game.chestAvailable ? "🎁" : "✨").font(.system(size: 30))
                    .pulsing(from: 0.92, to: 1.08, duration: 0.8)
                VStack(alignment: .leading, spacing: 2) {
                    if let reward = chestShown ?? game.chestReward {
                        Text(LF("chest.won", reward)).font(VoltFont.display(16)).foregroundStyle(Volt.ink)
                        Text(L("chest.comeBack")).font(VoltFont.medium(12)).foregroundStyle(Volt.ink.opacity(0.7))
                    } else {
                        Text(L("chest.title")).font(VoltFont.display(16)).foregroundStyle(Volt.ink)
                        Text(store.isPremium ? L("chest.subtitlePremium") : L("chest.subtitle"))
                            .font(VoltFont.medium(12)).foregroundStyle(Volt.ink.opacity(0.7))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(Volt.gold, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .disabled(!game.chestAvailable)
    }

    // MARK: Rival

    @ViewBuilder
    private var rivalStrip: some View {
        Button {
            Haptics.tap()
            tab = .rivals
        } label: {
            HStack(spacing: 12) {
                if let duel = gc.duel(mySteps: game.today) {
                    Avatar(name: duel.rival.name, photo: duel.rival.photo, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(duel.ahead ? LF("rival.leading", duel.rival.name) : LF("rival.behind", duel.rival.name))
                            .font(VoltFont.bold(15)).foregroundStyle(Volt.text)
                        Text(duel.ahead ? LF("rival.leadBy", StepFormat.steps(duel.gap)) : LF("rival.toOvertake", StepFormat.steps(duel.gap)))
                            .font(VoltFont.medium(13)).foregroundStyle(duel.ahead ? Volt.volt : Volt.orange)
                    }
                } else {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Volt.ink)
                        .frame(width: 44, height: 44)
                        .background(Volt.blue, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("rival.cta.title")).font(VoltFont.bold(15)).foregroundStyle(Volt.text)
                        Text(L("rival.cta.subtitle")).font(VoltFont.medium(13)).foregroundStyle(Volt.muted)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Volt.muted)
            }
            .padding(14)
            .background(Volt.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Volt.border.opacity(0.6), lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Quests

    private var questsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(text: L("quests.title"))
                ForEach(game.questsToday) { q in
                    let done = game.isQuestDone(q)
                    HStack(spacing: 12) {
                        Image(systemName: done ? "checkmark" : q.icon)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(done ? Volt.ink : Volt.blue)
                            .frame(width: 34, height: 34)
                            .background(done ? Volt.volt : Volt.blue.opacity(0.15), in: Circle())
                        VStack(alignment: .leading, spacing: 6) {
                            Text(q.title)
                                .font(VoltFont.bold(14))
                                .foregroundStyle(done ? Volt.muted : Volt.text)
                                .strikethrough(done, color: Volt.muted)
                                .fixedSize(horizontal: false, vertical: true)
                            ProgressBar(value: done ? 1 : game.questProgress(q), color: done ? Volt.volt : Volt.blue, height: 6)
                        }
                        Text("+\(q.xp) XP")
                            .font(VoltFont.bold(12))
                            .foregroundStyle(done ? Volt.muted : Volt.volt)
                    }
                }
            }
        }
    }

    // MARK: Hourly chart

    private var hourlyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: L("today.byHour"))
                Chart {
                    ForEach(Array(steps.hourly.enumerated()), id: \.offset) { item in
                        BarMark(x: .value("h", item.offset), y: .value("steps", item.element), width: .ratio(0.7))
                            .foregroundStyle(item.offset == Calendar.current.component(.hour, from: .now) ? Volt.volt : Volt.blue.opacity(0.75))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: [0, 6, 12, 18, 23]) { v in
                        AxisValueLabel { Text("\(v.as(Int.self) ?? 0)").font(VoltFont.medium(11)).foregroundStyle(Volt.muted) }
                    }
                }
                .chartYAxis(.hidden)
                .frame(height: 120)
            }
        }
    }

    // MARK: Journey

    private var journeyCard: some View {
        Button {
            Haptics.tap()
            tab = .journeys
        } label: {
            Card {
                if let j = game.activeJourney {
                    let km = game.journeyKm
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(j.emoji).font(.system(size: 26))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(j.title).font(VoltFont.display(16)).foregroundStyle(Volt.text)
                                if let next = j.next(after: km) {
                                    Text(LF("journey.toNext", StepFormat.distance(km: next.km - km), next.name))
                                        .font(VoltFont.medium(13)).foregroundStyle(Volt.muted).lineLimit(1)
                                } else {
                                    Text(L("journey.completed")).font(VoltFont.medium(13)).foregroundStyle(Volt.volt)
                                }
                            }
                            Spacer()
                            Text("\(Int(min(1, km / j.totalKm) * 100))%").font(VoltFont.display(18)).foregroundStyle(j.color)
                        }
                        ProgressBar(value: km / j.totalKm, color: j.color)
                    }
                } else {
                    HStack(spacing: 12) {
                        Text("🗺️").font(.system(size: 28))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L("journey.start.title")).font(VoltFont.display(16)).foregroundStyle(Volt.text)
                            Text(L("journey.start.subtitle")).font(VoltFont.medium(13)).foregroundStyle(Volt.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Volt.muted)
                    }
                }
            }
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Week

    private var weekStrip: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let days = (0..<7).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: today) }
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: L("today.last7"))
                HStack(spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        let s = day == today ? game.today : steps.steps(on: day)
                        let tier = DayTier.of(steps: s, goal: game.goal)
                        let frozen = game.frozenDays.contains(day.dayKey)
                        VStack(spacing: 6) {
                            ZStack {
                                StepRing(progress: Double(s) / Double(max(1, game.goal)), lineWidth: 5)
                                if frozen {
                                    Image(systemName: "snowflake").font(.system(size: 11, weight: .bold)).foregroundStyle(Volt.blue)
                                } else if tier != .none {
                                    Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(tier.color)
                                }
                            }
                            .frame(width: 34, height: 34)
                            Text(day.formatted(.dateTime.weekday(.narrow)))
                                .font(VoltFont.bold(12))
                                .foregroundStyle(day == today ? Volt.volt : Volt.muted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

/// Round player photo, or initials when Game Center has no photo.
struct Avatar: View {
    let name: String
    var photo: UIImage?
    var size: CGFloat = 40
    var ring: Color?

    var body: some View {
        Group {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                Text(String(name.prefix(1)).uppercased())
                    .font(VoltFont.display(size * 0.42))
                    .foregroundStyle(Volt.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(color(for: name))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(ring ?? .clear, lineWidth: 3))
    }

    private func color(for name: String) -> Color {
        let palette = [Volt.volt, Volt.blue, Volt.coral, Volt.violet, Volt.orange, Volt.gold]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[sum % palette.count]
    }
}
