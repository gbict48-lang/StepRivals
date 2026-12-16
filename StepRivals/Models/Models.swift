import SwiftUI

/// One day of activity.
struct DayStat: Codable, Identifiable, Hashable {
    var date: Date
    var steps: Int
    var distanceKm: Double
    var id: Date { date }
}

// MARK: - Levels (XP)

/// Rank titles every 5 levels. XP comes from steps (1 XP / 100 steps) plus quests, chests and badges.
enum Rank {
    static let keys = ["rank.rookie", "rank.walker", "rank.strider", "rank.trailblazer",
                       "rank.pathfinder", "rank.marathoner", "rank.legend"]

    static func title(level: Int) -> String { L(keys[min(keys.count - 1, (level - 1) / 5)]) }

    /// XP needed to go from `level` to `level + 1`.
    static func xpNeeded(level: Int) -> Int { 300 + 120 * (level - 1) }

    /// (level, xp into this level, xp needed for next).
    static func progress(totalXP: Int) -> (level: Int, into: Int, needed: Int) {
        var level = 1
        var rest = totalXP
        while rest >= xpNeeded(level: level) {
            rest -= xpNeeded(level: level)
            level += 1
        }
        return (level, rest, xpNeeded(level: level))
    }
}

// MARK: - Badges (mirrored as Game Center achievements: steprivals.ach.<id>)

struct BadgeDef: Identifiable, Hashable {
    let id: String
    let icon: String
    let color: Color
    var title: String { L("badge.\(id).title") }
    var detail: String { L("badge.\(id).detail") }
    var gameCenterID: String { "steprivals.ach.\(id)" }

    static let all: [BadgeDef] = [
        BadgeDef(id: "first_goal", icon: "flag.checkered", color: Volt.volt),
        BadgeDef(id: "steps_10k", icon: "10.circle.fill", color: Volt.blue),
        BadgeDef(id: "steps_20k", icon: "flame.fill", color: Volt.orange),
        BadgeDef(id: "steps_30k", icon: "bolt.fill", color: Volt.coral),
        BadgeDef(id: "streak_3", icon: "3.circle.fill", color: Volt.volt),
        BadgeDef(id: "streak_7", icon: "calendar", color: Volt.blue),
        BadgeDef(id: "streak_30", icon: "calendar.badge.checkmark", color: Volt.violet),
        BadgeDef(id: "streak_100", icon: "crown.fill", color: Volt.gold),
        BadgeDef(id: "total_100k", icon: "figure.walk", color: Volt.blue),
        BadgeDef(id: "total_1m", icon: "star.fill", color: Volt.gold),
        BadgeDef(id: "early_bird", icon: "sunrise.fill", color: Volt.orange),
        BadgeDef(id: "night_owl", icon: "moon.stars.fill", color: Volt.violet),
        BadgeDef(id: "weekend_warrior", icon: "figure.run", color: Volt.coral),
        BadgeDef(id: "journey_done", icon: "map.fill", color: Volt.volt),
        BadgeDef(id: "rival_win", icon: "trophy.fill", color: Volt.gold),
        BadgeDef(id: "chest_gold", icon: "shippingbox.fill", color: Volt.gold),
    ]
}

// MARK: - Daily quests

struct Quest: Identifiable, Hashable {
    enum Kind: String, CaseIterable { case morning, hour, goal, beatYesterday, evening, distance }
    let kind: Kind
    let target: Int
    let xp: Int
    var id: String { kind.rawValue }

    var title: String {
        switch kind {
        case .morning: return LF("quest.morning", target)
        case .hour: return LF("quest.hour", target)
        case .goal: return L("quest.goal")
        case .beatYesterday: return L("quest.beatYesterday")
        case .evening: return LF("quest.evening", target)
        case .distance: return LF("quest.distance", target)
        }
    }

    var icon: String {
        switch kind {
        case .morning: return "sunrise.fill"
        case .hour: return "timer"
        case .goal: return "target"
        case .beatYesterday: return "arrow.up.right"
        case .evening: return "moon.fill"
        case .distance: return "point.topleft.down.to.point.bottomright.curvepath.fill"
        }
    }

    /// Three quests per day, picked deterministically from the date so they stay put all day.
    static func forDay(_ date: Date, goal: Int) -> [Quest] {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        var kinds = Kind.allCases.filter { $0 != .goal }
        var picked: [Kind] = [.goal]
        var seed = day
        while picked.count < 3 && !kinds.isEmpty {
            let i = abs(seed * 7919 + 13) % kinds.count
            picked.append(kinds.remove(at: i))
            seed += 31
        }
        return picked.map { kind in
            switch kind {
            case .morning: return Quest(kind: kind, target: max(1_000, roundTo(Double(goal) * 0.3, 500)), xp: 80)
            case .hour: return Quest(kind: kind, target: 1_000, xp: 60)
            case .goal: return Quest(kind: kind, target: goal, xp: 100)
            case .beatYesterday: return Quest(kind: kind, target: 0, xp: 70)
            case .evening: return Quest(kind: kind, target: 1_500, xp: 60)
            case .distance: return Quest(kind: kind, target: max(2, Int((Double(goal) * 0.00075 * 0.7).rounded())), xp: 70)
            }
        }
    }

    private static func roundTo(_ v: Double, _ step: Double) -> Int { Int((v / step).rounded() * step) }
}

// MARK: - Journeys (virtual routes)

struct Milestone: Hashable {
    let km: Double
    let key: String
    var name: String { L("journey.m.\(key)") }
}

struct Journey: Identifiable, Hashable {
    let id: String
    let emoji: String
    let color: Color
    let milestones: [Milestone]
    var totalKm: Double { milestones.last?.km ?? 0 }
    var title: String { L("journey.\(id).title") }
    var subtitle: String { L("journey.\(id).subtitle") }

    func next(after km: Double) -> Milestone? { milestones.first { $0.km > km } }
    func reached(at km: Double) -> [Milestone] { milestones.filter { $0.km <= km } }

    static let all: [Journey] = [
        Journey(id: "amsterdam", emoji: "🚲", color: Volt.orange, milestones: [
            .init(km: 0, key: "ams_centraal"), .init(km: 2, key: "ams_dam"), .init(km: 4, key: "ams_annefrank"),
            .init(km: 6, key: "ams_jordaan"), .init(km: 9, key: "ams_leidseplein"), .init(km: 11, key: "ams_rijksmuseum"),
            .init(km: 13, key: "ams_magerebrug"), .init(km: 15, key: "ams_finish"),
        ]),
        Journey(id: "marathon", emoji: "🏅", color: Volt.blue, milestones: [
            .init(km: 0, key: "nyc_start"), .init(km: 2, key: "nyc_verrazzano"), .init(km: 5, key: "nyc_brooklyn"),
            .init(km: 24, key: "nyc_queens"), .init(km: 25, key: "nyc_queensboro"), .init(km: 32, key: "nyc_bronx"),
            .init(km: 40, key: "nyc_centralpark"), .init(km: 42.2, key: "nyc_finish"),
        ]),
        Journey(id: "everest", emoji: "🏔️", color: Volt.violet, milestones: [
            .init(km: 0, key: "ebc_lukla"), .init(km: 19, key: "ebc_namche"), .init(km: 29, key: "ebc_tengboche"),
            .init(km: 41, key: "ebc_dingboche"), .init(km: 52, key: "ebc_lobuche"), .init(km: 65, key: "ebc_basecamp"),
            .init(km: 130, key: "ebc_back"),
        ]),
        Journey(id: "london_paris", emoji: "🥐", color: Volt.coral, milestones: [
            .init(km: 0, key: "lp_london"), .init(km: 95, key: "lp_canterbury"), .init(km: 125, key: "lp_dover"),
            .init(km: 160, key: "lp_calais"), .init(km: 280, key: "lp_amiens"), .init(km: 460, key: "lp_paris"),
        ]),
        Journey(id: "tokaido", emoji: "⛩️", color: Volt.coral, milestones: [
            .init(km: 0, key: "tk_nihonbashi"), .init(km: 30, key: "tk_yokohama"), .init(km: 90, key: "tk_hakone"),
            .init(km: 180, key: "tk_shizuoka"), .init(km: 260, key: "tk_hamamatsu"), .init(km: 360, key: "tk_nagoya"),
            .init(km: 492, key: "tk_kyoto"),
        ]),
        Journey(id: "camino", emoji: "🐚", color: Volt.gold, milestones: [
            .init(km: 0, key: "cm_sjpp"), .init(km: 68, key: "cm_pamplona"), .init(km: 160, key: "cm_logrono"),
            .init(km: 280, key: "cm_burgos"), .init(km: 460, key: "cm_leon"), .init(km: 570, key: "cm_ponferrada"),
            .init(km: 665, key: "cm_sarria"), .init(km: 780, key: "cm_santiago"),
        ]),
        Journey(id: "route66", emoji: "🛣️", color: Volt.orange, milestones: [
            .init(km: 0, key: "r66_chicago"), .init(km: 480, key: "r66_stlouis"), .init(km: 1_100, key: "r66_tulsa"),
            .init(km: 1_700, key: "r66_amarillo"), .init(km: 2_100, key: "r66_albuquerque"), .init(km: 2_700, key: "r66_flagstaff"),
            .init(km: 3_700, key: "r66_la"), .init(km: 3_940, key: "r66_santamonica"),
        ]),
        Journey(id: "pct", emoji: "🌲", color: Volt.volt, milestones: [
            .init(km: 0, key: "pct_campo"), .init(km: 290, key: "pct_sanjacinto"), .init(km: 1_130, key: "pct_sierra"),
            .init(km: 1_520, key: "pct_yosemite"), .init(km: 1_750, key: "pct_tahoe"), .init(km: 2_950, key: "pct_craterlake"),
            .init(km: 3_420, key: "pct_hood"), .init(km: 4_265, key: "pct_canada"),
        ]),
    ]

    static func byID(_ id: String) -> Journey? { all.first { $0.id == id } }
}

/// The journey the player is walking right now.
struct ActiveJourney: Codable, Equatable {
    var id: String
    var startDate: Date
}
