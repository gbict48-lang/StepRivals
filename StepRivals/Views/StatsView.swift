import SwiftUI
import Charts

struct StatsView: View {
    @Environment(GameState.self) private var game
    @Environment(StepStore.self) private var steps
    @Environment(Store.self) private var store
    @State private var range: Range = .week
    @State private var shareImage: Image?

    enum Range: String, CaseIterable, Identifiable {
        case week, month, year
        var id: String { rawValue }
        var days: Int { self == .week ? 7 : (self == .month ? 30 : 365) }
        var title: String { L("stats.range.\(rawValue)") }
    }

    struct Bar: Identifiable {
        let id: Date
        let label: Date
        let value: Int
    }

    private var locked: Bool { range != .week && !store.isPremium }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(L("stats.title")).font(VoltFont.display(28)).foregroundStyle(Volt.text)
                    Spacer()
                    if let shareImage {
                        ShareLink(item: shareImage, preview: SharePreview(L("stats.shareTitle"), image: shareImage)) {
                            IconCircle(systemName: "square.and.arrow.up")
                        }
                    }
                }
                .padding(.top, 8)

                Picker("", selection: $range) {
                    ForEach(Range.allCases) { r in Text(r.title).tag(r) }
                }
                .pickerStyle(.segmented)

                ZStack {
                    VStack(alignment: .leading, spacing: 16) {
                        chartCard
                        tiles
                        insights
                    }
                    .blur(radius: locked ? 10 : 0)
                    .allowsHitTesting(!locked)
                    if locked { lockOverlay }
                }

                records
            }
            .padding(.horizontal, Metrics.padding)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .voltBackground(Volt.violet, Volt.blue)
        .onAppear(perform: renderShare)
        .onChange(of: steps.todaySteps) { _, _ in renderShare() }
    }

    // MARK: Data

    private var days: [DayStat] { Array(steps.history.suffix(range.days)) }

    private var bars: [Bar] {
        if range == .year {
            let cal = Calendar.current
            let grouped = Dictionary(grouping: days) { cal.date(from: cal.dateComponents([.year, .month], from: $0.date)) ?? $0.date }
            return grouped.keys.sorted().map { month in
                let list = grouped[month] ?? []
                return Bar(id: month, label: month, value: list.reduce(0) { $0 + $1.steps } / max(1, list.count))
            }
        }
        return days.map { Bar(id: $0.date, label: $0.date, value: $0.steps) }
    }

    private var total: Int { days.reduce(0) { $0 + $1.steps } }
    private var average: Int { days.isEmpty ? 0 : total / days.count }
    private var best: DayStat? { days.max { $0.steps < $1.steps } }
    private var goalDays: Int { days.filter { $0.steps >= game.goal }.count }

    // MARK: Chart

    private var chartCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text(range == .year ? L("stats.avgPerDay") : L("stats.stepsPerDay"))
                    .font(VoltFont.bold(12)).foregroundStyle(Volt.muted)
                Text(StepFormat.steps(average)).font(VoltFont.display(32)).foregroundStyle(Volt.text)
                + Text("  " + L("stats.avg")).font(VoltFont.medium(13)).foregroundStyle(Volt.muted)
                Chart {
                    ForEach(bars) { b in
                        BarMark(x: .value("d", b.label, unit: range == .year ? .month : .day), y: .value("s", b.value))
                            .foregroundStyle(b.value >= game.goal ? Volt.volt : Volt.blue.opacity(0.7))
                            .clipShape(RoundedRectangle(cornerRadius: range == .month ? 2 : 5))
                    }
                    RuleMark(y: .value("goal", game.goal))
                        .foregroundStyle(Volt.gold.opacity(0.8))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text(L("stats.goal")).font(VoltFont.bold(10)).foregroundStyle(Volt.gold)
                        }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: range == .week ? 7 : 6)) { _ in
                        AxisValueLabel(format: range == .year ? .dateTime.month(.narrow) : (range == .week ? .dateTime.weekday(.narrow) : .dateTime.day()))
                            .foregroundStyle(Volt.muted)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .trailing) { _ in
                        AxisGridLine().foregroundStyle(Volt.border.opacity(0.5))
                        AxisValueLabel().foregroundStyle(Volt.muted)
                    }
                }
                .frame(height: 200)
            }
        }
    }

    private var tiles: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            tile(L("stats.total"), StepFormat.steps(total), "sum", Volt.blue)
            tile(L("stats.distance"), StepFormat.distance(km: days.reduce(0) { $0 + $1.distanceKm }), "point.topleft.down.to.point.bottomright.curvepath.fill", Volt.volt)
            tile(L("stats.bestDay"), best.map { StepFormat.steps($0.steps) } ?? "–", "star.fill", Volt.gold)
            tile(L("stats.goalDays"), "\(goalDays)/\(days.count)", "target", Volt.coral)
        }
    }

    private func tile(_ title: String, _ value: String, _ icon: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(color)
            Text(value).font(VoltFont.display(20)).foregroundStyle(Volt.text).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(VoltFont.medium(12)).foregroundStyle(Volt.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Volt.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: Insights

    private var insights: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: L("stats.insights"))
                if let wd = bestWeekday {
                    insight("calendar", LF("stats.insight.weekday", wd))
                }
                if let change = changeVsPrevious {
                    insight(change >= 0 ? "arrow.up.right" : "arrow.down.right",
                            change >= 0 ? LF("stats.insight.up", change) : LF("stats.insight.down", -change))
                }
                insight("figure.walk", LF("stats.insight.distance", StepFormat.distance(km: days.reduce(0) { $0 + $1.distanceKm })))
            }
        }
    }

    private func insight(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(Volt.volt).frame(width: 22)
            Text(text).font(VoltFont.medium(14)).foregroundStyle(Volt.text).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var bestWeekday: String? {
        let cal = Calendar.current
        let recent = steps.history.suffix(90).filter { $0.steps > 0 }
        guard recent.count >= 14 else { return nil }
        let byDay = Dictionary(grouping: recent) { cal.component(.weekday, from: $0.date) }
        guard let best = byDay.max(by: { a, b in
            a.value.reduce(0) { $0 + $1.steps } / a.value.count < b.value.reduce(0) { $0 + $1.steps } / b.value.count
        }) else { return nil }
        return cal.weekdaySymbols[best.key - 1]
    }

    /// % change vs the same-length period before.
    private var changeVsPrevious: Int? {
        let n = range.days
        let all = steps.history
        guard all.count >= n * 2 else { return nil }
        let prev = all.dropLast(n).suffix(n).reduce(0) { $0 + $1.steps }
        guard prev > 0 else { return nil }
        return Int(((Double(total) - Double(prev)) / Double(prev) * 100).rounded())
    }

    // MARK: Records (always free)

    private var records: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: L("stats.records"))
                let bestEver = steps.history.max { $0.steps < $1.steps }
                record("trophy.fill", L("stats.record.bestDay"),
                       bestEver.map { "\(StepFormat.steps($0.steps)) · \($0.date.formatted(.dateTime.day().month()))" } ?? "–")
                record("flame.fill", L("stats.record.streak"), LF("stats.days", max(game.bestStreak, game.streak)))
                record("calendar", L("stats.record.bestWeek"), StepFormat.steps(bestWeek))
                record("figure.walk", L("stats.record.total"), StepFormat.steps(steps.totalSteps))
            }
        }
    }

    private var bestWeek: Int {
        let cal = Calendar.current
        let weeks = Dictionary(grouping: steps.history) { cal.startOfWeek(for: $0.date) }
        return weeks.values.map { $0.reduce(0) { $0 + $1.steps } }.max() ?? 0
    }

    private func record(_ icon: String, _ title: String, _ value: String) -> some View {
        HStack {
            Image(systemName: icon).font(.system(size: 14, weight: .bold)).foregroundStyle(Volt.gold).frame(width: 24)
            Text(title).font(VoltFont.medium(14)).foregroundStyle(Volt.muted)
            Spacer()
            Text(value).font(VoltFont.bold(15)).foregroundStyle(Volt.text)
        }
    }

    // MARK: Lock

    private var lockOverlay: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill").font(.system(size: 26, weight: .bold)).foregroundStyle(Volt.gold)
            Text(L("stats.locked.title")).font(VoltFont.display(18)).foregroundStyle(Volt.text).multilineTextAlignment(.center)
            Text(L("stats.locked.body")).font(VoltFont.medium(14)).foregroundStyle(Volt.muted).multilineTextAlignment(.center)
            Button(L("stats.locked.button")) { game.paywallSource = .history }
                .buttonStyle(VoltButtonStyle(color: Volt.gold))
                .frame(maxWidth: 260)
        }
        .padding(24)
        .background(Volt.raised.opacity(0.92), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 20)
    }

    // MARK: Share card

    @MainActor
    private func renderShare() {
        let last7 = Array(steps.history.suffix(7))
        let card = WeekShareCard(days: last7, goal: game.goal, streak: game.streak)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let ui = renderer.uiImage { shareImage = Image(uiImage: ui) }
    }
}

/// The image people share: their week, their streak, our name.
struct WeekShareCard: View {
    let days: [DayStat]
    let goal: Int
    let streak: Int

    var body: some View {
        let total = days.reduce(0) { $0 + $1.steps }
        let maxV = max(goal, days.map(\.steps).max() ?? 1)
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "figure.walk").font(.system(size: 22, weight: .bold)).foregroundStyle(Volt.volt)
                Text("STEPRIVALS").font(VoltFont.bold(14)).kerning(2).foregroundStyle(Volt.muted)
                Spacer()
                if streak > 0 { Pill(text: "\(streak)", icon: "flame.fill", color: Volt.orange, textColor: Volt.ink) }
            }
            Text(L("share.myWeek")).font(VoltFont.medium(16)).foregroundStyle(Volt.muted)
            Text(StepFormat.steps(total)).font(VoltFont.display(46)).foregroundStyle(Volt.text)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(days) { d in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(d.steps >= goal ? Volt.volt : Volt.blue)
                            .frame(width: 28, height: max(6, CGFloat(d.steps) / CGFloat(maxV) * 140))
                        Text(d.date.formatted(.dateTime.weekday(.narrow))).font(VoltFont.bold(12)).foregroundStyle(Volt.muted)
                    }
                }
            }
            Text(L("share.cta")).font(VoltFont.bold(14)).foregroundStyle(Volt.volt)
        }
        .padding(28)
        .frame(width: 360)
        .background(Volt.bg)
    }
}
