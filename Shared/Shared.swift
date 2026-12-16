import Foundation
import SwiftUI

/// Data shared between the app and the widget through the App Group.
enum AppGroup {
    static let id = "group.com.gbict48.steprivals"
    static var defaults: UserDefaults { UserDefaults(suiteName: id) ?? .standard }
}

/// What the widget shows. The app writes it whenever steps change.
struct StepSnapshot: Codable, Equatable {
    var date: Date
    var steps: Int
    var goal: Int
    var distanceKm: Double
    var streak: Int
    var hourly: [Int]
    var rivalName: String?
    var rivalGap: Int?

    static let key = "snapshot.v1"

    static func load() -> StepSnapshot? {
        guard let data = AppGroup.defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(StepSnapshot.self, from: data)
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { AppGroup.defaults.set(data, forKey: Self.key) }
    }

    /// Steps of today (0 when the snapshot is from an earlier day).
    var todaySteps: Int { Calendar.current.isDateInToday(date) ? steps : 0 }
    var progress: Double { goal > 0 ? min(1, Double(todaySteps) / Double(goal)) : 0 }
    var toGo: Int { max(0, goal - todaySteps) }

    static let placeholder = StepSnapshot(date: .now, steps: 6_482, goal: 8_000, distanceKm: 4.9, streak: 6,
                                          hourly: [], rivalName: nil, rivalGap: nil)
}

/// Brand colours ("Volt"), shared by app and widget.
enum Volt {
    static let bg = Color(hex: 0x0A0E1A)
    static let surface = Color(hex: 0x131A2C)
    static let raised = Color(hex: 0x1B2440)
    static let border = Color(hex: 0x26314F)
    static let text = Color.white
    static let muted = Color(hex: 0x93A0C4)
    static let volt = Color(hex: 0xC8FF2E)
    static let blue = Color(hex: 0x38B6FF)
    static let coral = Color(hex: 0xFF5C6C)
    static let violet = Color(hex: 0x9D7BFF)
    static let orange = Color(hex: 0xFF9F1C)
    static let gold = Color(hex: 0xFFD23F)
    static let ink = Color(hex: 0x0A0E1A)

    static var ringGradient: AngularGradient {
        AngularGradient(colors: [blue, volt, volt], center: .center, startAngle: .degrees(-90), endAngle: .degrees(270))
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum VoltFont {
    static func display(_ size: CGFloat) -> Font { .custom("SpaceGrotesk-Bold", fixedSize: size) }
    static func displayMedium(_ size: CGFloat) -> Font { .custom("SpaceGrotesk-Medium", fixedSize: size) }
    static func body(_ size: CGFloat) -> Font { .custom("DMSans-14pt", fixedSize: size) }
    static func medium(_ size: CGFloat) -> Font { .custom("DMSans-14ptMedium", fixedSize: size) }
    static func bold(_ size: CGFloat) -> Font { .custom("DMSans-14ptBold", fixedSize: size) }
}

enum StepFormat {
    static func steps(_ n: Int) -> String { n.formatted(.number) }

    /// Distance in the user's units (km or mi).
    static func distance(km: Double) -> String {
        let m = Measurement(value: km, unit: UnitLength.kilometers)
        let usesMiles = Locale.current.measurementSystem == .us
        let v = usesMiles ? m.converted(to: .miles) : m
        return v.formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                        numberFormatStyle: .number.precision(.fractionLength(km < 10 ? 1 : 0))))
    }
}
