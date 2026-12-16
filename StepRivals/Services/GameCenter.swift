import GameKit
import SwiftUI
import Observation

/// Friends, leaderboards and achievements through Game Center (no own server, no account).
@MainActor
@Observable
final class GameCenter {
    static let shared = GameCenter()

    enum Scope: String, CaseIterable, Identifiable {
        case today, effort, week, allTime
        var id: String { rawValue }
        var leaderboardID: String {
            switch self {
            case .today: return AppConfig.leaderboardDaily
            case .effort: return AppConfig.leaderboardEffort
            case .week: return AppConfig.leaderboardWeekly
            case .allTime: return AppConfig.leaderboardAllTime
            }
        }
        var title: String { L("rivals.scope.\(rawValue)") }
    }

    struct Entry: Identifiable, Equatable {
        let id: String
        let name: String
        var steps: Int
        let rank: Int
        let isMe: Bool
        var photo: UIImage?
        static func == (a: Entry, b: Entry) -> Bool { a.id == b.id && a.steps == b.steps && a.rank == b.rank }
    }

    private(set) var isAuthenticated = false
    private(set) var isLoading = false
    private(set) var playerName: String?
    private(set) var entries: [Scope: [Entry]] = [:]
    /// "Top x %" of all players for a scope.
    private(set) var globalPercentile: [Scope: Int] = [:]
    private(set) var lastError: String?
    private(set) var isDemo = false

    @ObservationIgnored private var lastSubmitted: [String: Int] = [:]
    @ObservationIgnored private var photoCache: [String: UIImage] = [:]

    // MARK: Auth

    func authenticate() {
        guard !isDemo else { return }
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            Task { @MainActor in
                guard let self else { return }
                if let viewController { Self.present(viewController) }
                self.isAuthenticated = GKLocalPlayer.local.isAuthenticated
                self.lastError = error?.localizedDescription
                if self.isAuthenticated {
                    self.playerName = GKLocalPlayer.local.displayName
                    GKAccessPoint.shared.isActive = false
                    await self.refresh()
                }
            }
        }
    }

    // MARK: Scores

    /// Sends today's, this week's and the all-time count. Only when they went up.
    func submit(today: Int, week: Int, total: Int, effort: Int) async {
        guard isAuthenticated, !isDemo else { return }
        let day = Date().dayKey
        let weekKey = Calendar.current.startOfWeek(for: .now).dayKey
        let pairs: [(String, String, Int)] = [
            (AppConfig.leaderboardDaily, "d" + day, today),
            (AppConfig.leaderboardEffort, "e" + day, effort),
            (AppConfig.leaderboardWeekly, "w" + weekKey, week),
            (AppConfig.leaderboardAllTime, "all", total),
        ]
        for (board, key, value) in pairs where value > (lastSubmitted[key] ?? 0) {
            do {
                try await GKLeaderboard.submitScore(value, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board])
                lastSubmitted[key] = value
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func refresh() async {
        guard isAuthenticated, !isDemo else { return }
        isLoading = true
        defer { isLoading = false }
        for scope in Scope.allCases {
            do {
                let boards = try await GKLeaderboard.loadLeaderboards(IDs: [scope.leaderboardID])
                guard let board = boards.first else { continue }
                let (local, friends, _) = try await board.loadEntries(for: .friendsOnly, timeScope: .allTime, range: NSRange(location: 1, length: 50))
                var list = friends.map { e in
                    Entry(id: e.player.gamePlayerID, name: e.player.displayName, steps: e.score, rank: e.rank,
                          isMe: e.player.gamePlayerID == GKLocalPlayer.local.gamePlayerID,
                          photo: photoCache[e.player.gamePlayerID])
                }
                if let local, !list.contains(where: { $0.isMe }) {
                    list.append(Entry(id: local.player.gamePlayerID, name: local.player.displayName, steps: local.score,
                                      rank: list.count + 1, isMe: true, photo: photoCache[local.player.gamePlayerID]))
                }
                entries[scope] = list.sorted { $0.rank < $1.rank }
                let (globalLocal, _, total) = try await board.loadEntries(for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 1))
                if let globalLocal, total > 0 {
                    globalPercentile[scope] = max(1, Int((Double(globalLocal.rank) / Double(total) * 100).rounded(.up)))
                }
                for e in friends where photoCache[e.player.gamePlayerID] == nil {
                    if let img = try? await e.player.loadPhoto(for: .small) {
                        photoCache[e.player.gamePlayerID] = img
                    }
                }
                entries[scope] = entries[scope]?.map { var x = $0; x.photo = photoCache[x.id]; return x }
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    /// Ranking for a scope where "me" uses the live step count (my submitted score can lag behind).
    func ranking(_ scope: Scope, mySteps: Int) -> [Entry] {
        guard var list = entries[scope], !list.isEmpty else { return [] }
        if let i = list.firstIndex(where: { $0.isMe }) { list[i].steps = max(list[i].steps, mySteps) }
        let sorted = list.sorted { $0.steps > $1.steps }
        return sorted.enumerated().map { i, e in
            Entry(id: e.id, name: e.name, steps: e.steps, rank: i + 1, isMe: e.isMe, photo: e.photo)
        }
    }

    /// The friend just above me (to overtake) or just below (my lead), for today.
    func duel(mySteps: Int) -> (rival: Entry, gap: Int, ahead: Bool)? {
        let list = ranking(.today, mySteps: mySteps)
        guard list.count > 1, let me = list.firstIndex(where: { $0.isMe }) else { return nil }
        if me == 0 {
            let next = list[1]
            return (next, list[0].steps - next.steps, true)
        }
        let above = list[me - 1]
        return (above, above.steps - list[me].steps + 1, false)
    }

    // MARK: Achievements & UI

    func report(badge: BadgeDef) {
        guard isAuthenticated, !isDemo else { return }
        let a = GKAchievement(identifier: badge.gameCenterID)
        a.percentComplete = 100
        a.showsCompletionBanner = true
        GKAchievement.report([a]) { _ in }
    }

    func addFriends() {
        guard isAuthenticated, let vc = Self.topViewController() else { return }
        try? GKLocalPlayer.local.presentFriendRequestCreator(from: vc)
    }

    func openDashboard(leaderboards: Bool = false) {
        guard isAuthenticated else { authenticate(); return }
        GKAccessPoint.shared.trigger(state: leaderboards ? .leaderboards : .dashboard) {}
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.flatMap(\.windows).first { $0.isKeyWindow }?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    private static func present(_ vc: UIViewController) {
        topViewController()?.present(vc, animated: true)
    }

#if DEBUG
    func loadDemo(mySteps: Int) {
        isDemo = true
        isAuthenticated = true
        playerName = "Sam"
        let names = [("Lisa", 9_840), ("Noah", 7_215), ("Emma", 6_402), ("Daan", 4_980), ("Mila", 3_120)]
        var today = names.map { Entry(id: $0.0, name: $0.0, steps: $0.1, rank: 0, isMe: false) }
        today.append(Entry(id: "me", name: "Sam", steps: mySteps, rank: 0, isMe: true))
        entries[.today] = today
        entries[.week] = today.map { var e = $0; e.steps = $0.steps * 6 + ($0.isMe ? 4_000 : 0); return e }
        entries[.allTime] = today.map { var e = $0; e.steps = $0.steps * 90; return e }
        let effort = [("Lisa", 104), ("Noah", 131), ("Emma", 88), ("Daan", 97), ("Mila", 72)]
        entries[.effort] = effort.map { Entry(id: $0.0, name: $0.0, steps: $0.1, rank: 0, isMe: false) }
            + [Entry(id: "me", name: "Sam", steps: 118, rank: 0, isMe: true)]
        globalPercentile = [.today: 14, .effort: 11, .week: 9, .allTime: 22]
    }
#endif
}
