#if DEBUG
import SwiftUI

/// App Store screenshot mode (Debug builds only). CI launches the app with
/// `-uiShot N` and captures the simulator screen.
///  1 Today · 2 Rivals · 3 Journeys · 4 Stats · 5 Profile · 6 Paywall
enum ScreenshotMode {
    static var shot: Int? { intArg("-uiShot") }

    /// Plan to pre-select on the paywall shot: weekly, yearly or lifetime.
    static var plan: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiPlan"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    private static func intArg(_ name: String) -> Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return Int(args[i + 1])
    }

    static var initialTab: MainTab {
        switch shot {
        case 2: return .rivals
        case 3: return .journeys
        case 4: return .stats
        case 5: return .profile
        default: return .today
        }
    }

    @MainActor static func prepare(shot: Int) {
        let game = GameState.shared
        Notifier.enabled = false
        game.loadDemo()
        StepStore.shared.loadDemo(goal: game.goal)
        GameCenter.shared.loadDemo(mySteps: StepStore.shared.todaySteps)
        game.evaluate()
        game.toast = nil
        game.celebrate = false
        if shot == 6 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { game.paywallSource = .home }
        }
    }
}
#endif
