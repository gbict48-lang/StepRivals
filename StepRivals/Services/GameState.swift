import SwiftUI
import Observation
import WidgetKit

enum PaywallSource: String, Identifiable {
    case onboarding, journey, history, freeze, chest, settings, home
    var id: String { rawValue }
}

/// Medal of the day: how far past the goal you went.
enum DayTier: Int, Comparable {
    case none = 0, bronze, silver, gold
    static func < (a: DayTier, b: DayTier) -> Bool { a.rawValue < b.rawValue }
    static func of(steps: Int, goal: Int) -> DayTier {
        guard goal > 0 else { return .none }
        let r = Double(steps) / Double(goal)
        if r >= 1.5 { return .gold }
        if r >= 1.25 { return .silver }
        if r >= 1 { return .bronze }
        return .none
    }
    var color: Color {
        switch self {
        case .none: return Volt.raised
        case .bronze: return Color(hex: 0xD08A4E)
        case .silver: return Color(hex: 0xC9D3E6)
        case .gold: return Volt.gold
        }
    }
    var title: String { L("tier.\(self)") }
}

/// Weekly division derived from the worldwide weekly Game Center rank.
enum League: Int, CaseIterable {
    case bronze, silver, gold, platinum, diamond
    static func from(percentile p: Int?) -> League? {
        guard let p else { return nil }
        switch p {
        case ...3: return .diamond
        case ...10: return .platinum
        case ...25: return .gold
        case ...50: return .silver
        default: return .bronze
        }
    }
    var title: String { L("league.\(self)") }
    var color: Color { [Color(hex: 0xD08A4E), Color(hex: 0xC9D3E6), Volt.gold, Color(hex: 0x7FE7E0), Volt.blue][rawValue] }
    var icon: String { ["shield", "shield.lefthalf.filled", "shield.fill", "star.circle.fill", "diamond.fill"][rawValue] }
    /// Percentile needed to reach this league.
    var threshold: Int { [100, 50, 25, 10, 3][rawValue] }
}

/// The game layer on top of the raw step data: goal, streaks, XP, quests,
/// mystery chest, badges, journeys and the triggers for notifications.
@MainActor
@Observable
final class GameState {
    static let shared = GameState()

    // Settings
    var goal: Int { didSet { UserDefaults.standard.set(goal, forKey: "goal"); evaluate() } }
    var hasOnboarded: Bool { didSet { UserDefaults.standard.set(hasOnboarded, forKey: "onboarded") } }
    var notificationsAsked: Bool { didSet { UserDefaults.standard.set(notificationsAsked, forKey: "notifAsked") } }
    var paywallSource: PaywallSource?

    // Progress (persisted)
    private(set) var bonusXP: Int { didSet { UserDefaults.standard.set(bonusXP, forKey: "bonusXP") } }
    private(set) var stepLedger: [String: Int] { didSet { Persist.save(stepLedger, key: "stepLedger") } }
    private(set) var earnedBadges: [String: Date] { didSet { Persist.save(earnedBadges, key: "badges") } }
    private(set) var questsDone: [String: [String]] { didSet { Persist.save(questsDone, key: "questsDone") } }
    private(set) var chests: [String: Int] { didSet { Persist.save(chests, key: "chests") } }
    private(set) var journey: ActiveJourney? { didSet { Persist.save(journey, key: "journey") } }
    private(set) var completedJourneys: [String] { didSet { Persist.save(completedJourneys, key: "journeysDone") } }
    private(set) var frozenDays: [String] { didSet { Persist.save(frozenDays, key: "frozenDays") } }
    private(set) var freezesBanked: Int { didSet { UserDefaults.standard.set(freezesBanked, forKey: "freezes") } }
    private(set) var bestStreak: Int { didSet { UserDefaults.standard.set(bestStreak, forKey: "bestStreak") } }
    private var reachedMilestone: String { didSet { UserDefaults.standard.set(reachedMilestone, forKey: "milestone") } }
    private let installDay: Date

    // Transient UI events
    var toast: Toast?
    var celebrate = false

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        let icon: String
        let title: String
        let detail: String
        let color: Color
    }

    @ObservationIgnored var isPremium: () -> Bool = { false }
    @ObservationIgnored var isForeground = true
    @ObservationIgnored private var lastWidgetSteps = -1
    @ObservationIgnored private var lastWidgetReload = Date.distantPast
    @ObservationIgnored private var evaluating = false

    var steps: StepStore { StepStore.shared }

    init() {
        let d = UserDefaults.standard
        goal = d.object(forKey: "goal") as? Int ?? AppConfig.defaultGoal
        hasOnboarded = d.bool(forKey: "onboarded")
        notificationsAsked = d.bool(forKey: "notifAsked")
        bonusXP = d.integer(forKey: "bonusXP")
        stepLedger = Persist.load([String: Int].self, key: "stepLedger") ?? [:]
        earnedBadges = Persist.load([String: Date].self, key: "badges") ?? [:]
        questsDone = Persist.load([String: [String]].self, key: "questsDone") ?? [:]
        chests = Persist.load([String: Int].self, key: "chests") ?? [:]
        journey = Persist.load(ActiveJourney.self, key: "journey")
        completedJourneys = Persist.load([String].self, key: "journeysDone") ?? []
        frozenDays = Persist.load([String].self, key: "frozenDays") ?? []
        freezesBanked = d.object(forKey: "freezes") as? Int ?? 1
        bestStreak = d.integer(forKey: "bestStreak")
        reachedMilestone = d.string(forKey: "milestone") ?? ""
        if let installed = d.object(forKey: "installDay") as? Date {
            installDay = installed
        } else {
            // Count the last 7 days too, so new players start with some XP (and a reason to stay).
            let start = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: .now)) ?? .now
            d.set(start, forKey: "installDay")
            installDay = start
        }
    }

    // MARK: Derived numbers

    var today: Int { steps.todaySteps }
    var progress: Double { goal > 0 ? Double(today) / Double(goal) : 0 }
    var toGo: Int { max(0, goal - today) }
    var goalReached: Bool { today >= goal }
    var tierToday: DayTier { DayTier.of(steps: today, goal: goal) }

    var totalXP: Int { stepLedger.values.reduce(0, +) / 100 + bonusXP }
    var level: (level: Int, into: Int, needed: Int) { Rank.progress(totalXP: totalXP) }

    /// Expected steps by now if you walk evenly between 07:00 and 21:00.
    var paceTarget: Int {
        let cal = Calendar.current
        let now = Date()
        let minutes = Double(cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now))
        let f = min(1, max(0, (minutes - 7 * 60) / (14 * 60)))
        return Int(Double(goal) * f)
    }

    /// Current streak of days at or above goal (today counts once reached; frozen days bridge gaps).
    var streak: Int {
        let cal = Calendar.current
        var count = 0
        var day = cal.startOfDay(for: .now)
        if !goalReached { day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        let byDay = Dictionary(steps.history.map { ($0.date, $0.steps) }, uniquingKeysWith: max)
        let frozen = Set(frozenDays)
        while true {
            let s = byDay[day] ?? (day == cal.startOfDay(for: .now) ? today : -1)
            if s >= goal || frozen.contains(day.dayKey) {
                count += 1
            } else {
                break
            }
            guard let prev = cal.date(byAdding: .day, value: -1, to: day), byDay[prev] != nil || frozen.contains(prev.dayKey) else { break }
            day = prev
        }
        return count
    }

    var streakAtRisk: Bool { !goalReached && streak > 0 }

    var questsToday: [Quest] { Quest.forDay(.now, goal: goal) }
    func isQuestDone(_ q: Quest) -> Bool { questsDone[Date().dayKey]?.contains(q.id) ?? false }

    func questProgress(_ q: Quest) -> Double {
        let h = steps.hourly
        switch q.kind {
        case .morning: return Double(h.prefix(12).reduce(0, +)) / Double(max(1, q.target))
        case .hour: return Double(h.max() ?? 0) / Double(max(1, q.target))
        case .goal: return progress
        case .beatYesterday:
            let y = steps.yesterdaySteps
            return y > 0 ? Double(today) / Double(y + 1) : 0
        case .evening: return Double(h.suffix(6).reduce(0, +)) / Double(max(1, q.target))
        case .distance: return steps.todayKm / Double(max(1, q.target))
        }
    }

    var chestAvailable: Bool { goalReached && chests[Date().dayKey] == nil }
    var chestReward: Int? { chests[Date().dayKey] }

    // MARK: Journey

    var activeJourney: Journey? { journey.flatMap { Journey.byID($0.id) } }
    var journeyKm: Double { journey.map { steps.km(since: $0.startDate) } ?? 0 }

    func canStart(_ j: Journey) -> Bool { AppConfig.freeJourneys.contains(j.id) || isPremium() }

    func startJourney(_ j: Journey) {
        guard canStart(j) else { paywallSource = .journey; return }
        journey = ActiveJourney(id: j.id, startDate: Calendar.current.startOfDay(for: .now))
        reachedMilestone = j.milestones.first?.key ?? ""
        Haptics.success()
    }

    // MARK: Actions

    /// Opens today's mystery chest: a variable reward (premium doubles it).
    @discardableResult
    func openChest() -> Int {
        guard chestAvailable else { return chestReward ?? 0 }
        let roll = Int.random(in: 1...100)
        var reward: Int
        if roll <= 5 {
            reward = 500
            unlock("chest_gold")
        } else if roll <= 25 {
            reward = Int.random(in: 120...200)
        } else {
            reward = Int.random(in: 30...110)
        }
        if isPremium() { reward *= 2 }
        chests[Date().dayKey] = reward
        bonusXP += reward
        Haptics.success()
        return reward
    }

    // MARK: Evaluate (runs after every step update)

    func evaluate() {
        guard !evaluating, steps.isLoaded else { return }
        evaluating = true
        defer { evaluating = false }
        let todayKey = Date().dayKey
        let wasReached = (UserDefaults.standard.string(forKey: "goalDay") == todayKey)

        // XP ledger: every day since install.
        var ledger = stepLedger
        for d in steps.history where d.date >= installDay {
            ledger[d.date.dayKey] = d.steps
        }
        if ledger != stepLedger { stepLedger = ledger }

        applyFreezeIfNeeded()

        // Goal reached for the first time today.
        if goalReached && !wasReached {
            UserDefaults.standard.set(todayKey, forKey: "goalDay")
            if isForeground { celebrate = true }
            Notifier.goalReached(steps: today, streak: streak, foreground: isForeground)
            if streak > 0 && streak % 7 == 0 { earnFreeze() }
        }
        if !goalReached { Notifier.almostThere(toGo: toGo, progress: progress, foreground: isForeground) }

        // Quests.
        var done = questsDone[todayKey] ?? []
        for q in questsToday where !done.contains(q.id) && questProgress(q) >= 1 {
            done.append(q.id)
            bonusXP += q.xp
            show(Toast(icon: q.icon, title: L("toast.quest"), detail: "\(q.title) · +\(q.xp) XP", color: Volt.blue))
        }
        if done != (questsDone[todayKey] ?? []) {
            var all = questsDone.filter { $0.key >= (Calendar.current.date(byAdding: .day, value: -7, to: .now) ?? .now).dayKey }
            all[todayKey] = done
            questsDone = all
        }

        bestStreak = max(bestStreak, streak)
        checkBadges()
        checkJourney()
        updateWidget()
        Notifier.scheduleDaily(goalReached: goalReached, toGo: toGo, streak: streak)
    }

    private func earnFreeze() {
        guard freezesBanked < 3 else { return }
        freezesBanked += 1
        show(Toast(icon: "snowflake", title: L("toast.freezeEarned"), detail: L("toast.freezeEarnedDetail"), color: Volt.blue))
    }

    /// Yesterday missed but a streak was running: use a banked freeze automatically.
    private func applyFreezeIfNeeded() {
        let cal = Calendar.current
        guard let yesterday = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: .now)),
              let dayBefore = cal.date(byAdding: .day, value: -1, to: yesterday) else { return }
        let key = yesterday.dayKey
        guard !frozenDays.contains(key), steps.steps(on: yesterday) < goal, steps.steps(on: dayBefore) >= goal else { return }
        let monthKey = String(key.prefix(7))
        let premiumUsed = frozenDays.filter { $0.hasPrefix(monthKey) }.count
        if freezesBanked > 0 {
            freezesBanked -= 1
        } else if isPremium() && premiumUsed < AppConfig.streakFreezesPerMonth {
            // Premium: extra freezes every month.
        } else {
            return
        }
        frozenDays = Array((frozenDays + [key]).suffix(60))
        show(Toast(icon: "snowflake", title: L("toast.freezeUsed"), detail: L("toast.freezeUsedDetail"), color: Volt.blue))
    }

    private func checkBadges() {
        let maxDay = steps.history.map(\.steps).max() ?? 0
        let h = steps.hourly
        if maxDay >= goal { unlock("first_goal") }
        if maxDay >= 10_000 { unlock("steps_10k") }
        if maxDay >= 20_000 { unlock("steps_20k") }
        if maxDay >= 30_000 { unlock("steps_30k") }
        let best = max(bestStreak, streak)
        if best >= 3 { unlock("streak_3") }
        if best >= 7 { unlock("streak_7") }
        if best >= 30 { unlock("streak_30") }
        if best >= 100 { unlock("streak_100") }
        let total = steps.totalSteps
        if total >= 100_000 { unlock("total_100k") }
        if total >= 1_000_000 { unlock("total_1m") }
        if h.prefix(9).reduce(0, +) >= 5_000 { unlock("early_bird") }
        if h.suffix(3).reduce(0, +) >= 2_000 { unlock("night_owl") }
        let cal = Calendar.current
        let weekend = steps.history.suffix(8).filter { cal.isDateInWeekend($0.date) }
        if weekend.count >= 2 && weekend.suffix(2).allSatisfy({ $0.steps >= goal }) { unlock("weekend_warrior") }
        if !completedJourneys.isEmpty { unlock("journey_done") }
        // #1 among at least two friends late in the day.
        let board = GameCenter.shared.ranking(.today, mySteps: today)
        if board.count >= 3, board.first?.isMe == true, today >= goal,
           cal.component(.hour, from: .now) >= 20 { unlock("rival_win") }
    }

    func unlock(_ id: String) {
        guard earnedBadges[id] == nil, let def = BadgeDef.all.first(where: { $0.id == id }) else { return }
        earnedBadges[id] = .now
        bonusXP += 100
        GameCenter.shared.report(badge: def)
        show(Toast(icon: def.icon, title: L("toast.badge"), detail: def.title, color: def.color))
    }

    private func checkJourney() {
        guard let j = activeJourney else { return }
        let km = journeyKm
        if let last = j.reached(at: km).last, last.key != reachedMilestone {
            reachedMilestone = last.key
            let finished = km >= j.totalKm
            if finished && !completedJourneys.contains(j.id) {
                completedJourneys.append(j.id)
                bonusXP += 300
                unlock("journey_done")
            }
            Notifier.milestone(name: last.name, journey: j.title, finished: finished, foreground: isForeground)
            show(Toast(icon: "mappin.and.ellipse", title: finished ? L("toast.journeyDone") : L("toast.milestone"),
                       detail: "\(j.emoji) \(last.name)", color: j.color))
        }
    }

    private func show(_ t: Toast) {
        guard isForeground else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { toast = t }
        let id = t.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { [weak self] in
            guard let self, self.toast?.id == id else { return }
            withAnimation { self.toast = nil }
        }
    }

    // MARK: Widget

    func updateWidget(force: Bool = false) {
        let duel = GameCenter.shared.duel(mySteps: today)
        let snap = StepSnapshot(date: .now, steps: today, goal: goal, distanceKm: steps.todayKm, streak: streak,
                                hourly: steps.hourly, rivalName: duel?.rival.name, rivalGap: duel.map { $0.ahead ? -$0.gap : $0.gap })
        snap.save()
        // Reload budget is limited: only when it matters.
        let changedEnough = abs(today - lastWidgetSteps) >= 250 || (goalReached && lastWidgetSteps < goal)
        if force || (changedEnough && Date().timeIntervalSince(lastWidgetReload) > 600) {
            lastWidgetSteps = today
            lastWidgetReload = .now
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

#if DEBUG
    func loadDemo() {
        hasOnboarded = true
        notificationsAsked = true
        goal = 10_000
        bonusXP = 4_350
        journey = ActiveJourney(id: "amsterdam", startDate: Calendar.current.date(byAdding: .day, value: -1, to: .now)!)
        earnedBadges = ["first_goal": .now, "steps_10k": .now, "streak_3": .now, "streak_7": .now, "early_bird": .now, "total_100k": .now]
        bestStreak = 12
    }
#endif
}
