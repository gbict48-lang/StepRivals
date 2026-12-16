import UserNotifications
import Foundation

/// Local notifications only. Built on a few proven levers:
/// - loss aversion: "your streak ends at midnight", only when the goal isn't reached yet;
/// - goal gradient: "only 1,240 to go", when you're close in the evening;
/// - celebration: goal reached / milestone reached, sent the moment it happens;
/// - fresh start: morning quests and a Sunday recap;
/// - social: "your rivals are pulling ahead" after a few days away.
enum Notifier {
    private static var center: UNUserNotificationCenter { .current() }
    private static var d: UserDefaults { .standard }

    static var enabled: Bool {
        get { d.object(forKey: "notifEnabled") as? Bool ?? true }
        set { d.set(newValue, forKey: "notifEnabled") }
    }

    static func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func isAuthorized() async -> Bool {
        let s = await center.notificationSettings()
        return s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
    }

    // MARK: Daily plan (re-planned when something relevant changes)

    static func scheduleDaily(goalReached: Bool, toGo: Int, streak: Int) {
        let today = Date().dayKey
        let signature = "\(today)-\(goalReached)-\(toGo / 500)-\(streak)-\(enabled)"
        guard d.string(forKey: "notifPlan") != signature else { return }
        d.set(signature, forKey: "notifPlan")

        let ids = (0..<7).flatMap { ["evening.\($0)", "morning.\($0)"] } + ["comeback", "weekly"]
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard enabled else { return }

        let cal = Calendar.current
        for offset in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: .now)) else { continue }
            // Morning: fresh quests.
            if let at = cal.date(bySettingHour: 8, minute: 30, second: 0, of: day), at > .now {
                let v = (offset % 3) + 1
                add("morning.\(offset)", L("notif.morning.\(v).title"), L("notif.morning.\(v).body"), at: at)
            }
            // Evening: only when today's goal is still open (future days: always, cancelled later if reached).
            if offset == 0 && goalReached { continue }
            if let at = cal.date(bySettingHour: 20, minute: 0, second: 0, of: day), at > .now {
                if offset == 0 && streak > 0 {
                    add("evening.0", LF("notif.streak.title", streak), LF("notif.streak.body", toGo.formatted()), at: at)
                } else if offset == 0 {
                    add("evening.0", L("notif.evening.title"), LF("notif.evening.body", toGo.formatted()), at: at)
                } else {
                    let v = (offset % 3) + 1
                    add("evening.\(offset)", L("notif.eveningGeneric.\(v).title"), L("notif.eveningGeneric.\(v).body"), at: at)
                }
            }
        }
        // Sunday recap.
        var sunday = DateComponents()
        sunday.weekday = 1
        sunday.hour = 19
        add("weekly", L("notif.weekly.title"), L("notif.weekly.body"),
            trigger: UNCalendarNotificationTrigger(dateMatching: sunday, repeats: true))
        // Away for 3 days.
        if let at = cal.date(byAdding: .day, value: 3, to: .now).flatMap({ cal.date(bySettingHour: 18, minute: 30, second: 0, of: $0) }) {
            add("comeback", L("notif.comeback.title"), L("notif.comeback.body"), at: at)
        }
    }

    // MARK: Event notifications (from background delivery)

    static func goalReached(steps: Int, streak: Int, foreground: Bool) {
        center.removePendingNotificationRequests(withIdentifiers: ["evening.0"])
        guard enabled, !foreground else { return }
        let body = streak > 1 ? LF("notif.goal.bodyStreak", streak) : L("notif.goal.body")
        add("goal.\(Date().dayKey)", LF("notif.goal.title", steps.formatted()), body,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false))
    }

    static func almostThere(toGo: Int, progress: Double, foreground: Bool) {
        let key = "almost.\(Date().dayKey)"
        guard enabled, !foreground, progress >= 0.8, toGo > 0,
              Calendar.current.component(.hour, from: .now) >= 17, !d.bool(forKey: key) else { return }
        d.set(true, forKey: key)
        add(key, L("notif.almost.title"), LF("notif.almost.body", toGo.formatted()),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false))
    }

    static func milestone(name: String, journey: String, finished: Bool, foreground: Bool) {
        guard enabled, !foreground else { return }
        add("milestone.\(name)", finished ? LF("notif.journeyDone.title", journey) : LF("notif.milestone.title", name),
            finished ? L("notif.journeyDone.body") : LF("notif.milestone.body", journey),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false))
    }

    static func cancelAll() {
        center.removeAllPendingNotificationRequests()
        d.removeObject(forKey: "notifPlan")
    }

    // MARK: Helpers

    private static func add(_ id: String, _ title: String, _ body: String, at date: Date) {
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        add(id, title, body, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
    }

    private static func add(_ id: String, _ title: String, _ body: String, trigger: UNNotificationTrigger) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
