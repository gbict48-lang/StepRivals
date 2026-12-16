import SwiftUI
import UIKit

// MARK: - Localisation

func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }

func LF(_ key: String, _ args: CVarArg...) -> String {
    String(format: NSLocalizedString(key, comment: ""), locale: Locale.current, arguments: args)
}

// MARK: - Config

enum AppConfig {
    static let appName = "StepRivals"
    static let weeklyID = "steprivals.premium.weekly"
    static let yearlyID = "steprivals.premium.yearly"
    static let lifetimeID = "steprivals.premium.lifetime"
    static let allProductIDs: Set<String> = [weeklyID, yearlyID, lifetimeID]

    static let site = URL(string: "https://gbict48-lang.github.io/StepRivals/")!
    static let termsURL = URL(string: "https://gbict48-lang.github.io/StepRivals/terms.html")!
    static let privacyURL = URL(string: "https://gbict48-lang.github.io/StepRivals/privacy.html")!
    static let supportURL = URL(string: "https://gbict48-lang.github.io/StepRivals/support.html")!

    /// Game Center IDs (create these in App Store Connect → Game Center).
    static let leaderboardDaily = "steprivals.daily"
    static let leaderboardWeekly = "steprivals.weekly"
    static let leaderboardAllTime = "steprivals.alltime"
    /// Fair play: today's steps as % of your own 30-day average.
    static let leaderboardEffort = "steprivals.effort"

    static let freeJourneys: Set<String> = ["amsterdam", "marathon"]
    static let freeHistoryDays = 7
    static let streakFreezesPerMonth = 2
    static let defaultGoal = 8_000
}

// MARK: - Layout & components

enum Metrics {
    static let padding: CGFloat = 20
    static let radius: CGFloat = 24
}

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Volt.surface, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous).stroke(Volt.border.opacity(0.6), lineWidth: 1))
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String?
    var action: (() -> Void)?

    var body: some View {
        HStack {
            Text(text.uppercased())
                .font(VoltFont.bold(12))
                .kerning(1.2)
                .foregroundStyle(Volt.muted)
            Spacer()
            if let trailing, let action {
                Button(trailing, action: action)
                    .font(VoltFont.bold(13))
                    .foregroundStyle(Volt.volt)
            }
        }
    }
}

enum VoltButtonKind { case primary, secondary, ghost }

struct VoltButtonStyle: ButtonStyle {
    var kind: VoltButtonKind = .primary
    var color: Color = Volt.volt
    var height: CGFloat = 56
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(VoltFont.display(17))
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: height)
        Group {
            switch kind {
            case .primary:
                label.foregroundStyle(Volt.ink)
                    .background(color, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: color.opacity(isEnabled ? 0.35 : 0), radius: 16, y: 6)
            case .secondary:
                label.foregroundStyle(Volt.text)
                    .background(Volt.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Volt.border, lineWidth: 1))
            case .ghost:
                label.foregroundStyle(Volt.muted)
            }
        }
        .opacity(isEnabled ? 1 : 0.45)
        .scaleEffect(configuration.isPressed ? 0.97 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct Pill: View {
    let text: String
    var icon: String?
    var color: Color = Volt.raised
    var textColor: Color = Volt.text

    var body: some View {
        HStack(spacing: 5) {
            if let icon { Image(systemName: icon).font(.system(size: 11, weight: .bold)) }
            Text(text).font(VoltFont.bold(12)).lineLimit(1)
        }
        .foregroundStyle(textColor)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(color, in: Capsule())
    }
}

struct IconCircle: View {
    let systemName: String
    var tint: Color = Volt.text
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(Volt.raised, in: Circle())
            .overlay(Circle().stroke(Volt.border, lineWidth: 1))
    }
}

/// Progress ring with a glowing tip.
struct StepRing: View {
    var progress: Double
    var lineWidth: CGFloat = 22
    var track: Color = Volt.raised

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(progress, 1)))
                .stroke(Volt.ringGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: Volt.volt.opacity(0.35), radius: 10)
            if progress > 1 {
                // Second lap: goal exceeded.
                Circle()
                    .trim(from: 0, to: min(progress - 1, 1))
                    .stroke(Volt.gold, style: StrokeStyle(lineWidth: lineWidth * 0.45, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
    }
}

struct ProgressBar: View {
    var value: Double
    var color: Color = Volt.volt
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Volt.raised)
                Capsule().fill(color)
                    .frame(width: max(height, geo.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: height)
    }
}

/// Background that never affects layout width.
struct VoltBackdrop: View {
    var a: Color = Volt.blue
    var b: Color = Volt.volt

    var body: some View {
        ZStack {
            Volt.bg
            GeometryReader { geo in
                Circle().fill(a.opacity(0.16)).frame(width: geo.size.width * 1.1)
                    .blur(radius: 80).offset(x: -geo.size.width * 0.45, y: -geo.size.height * 0.25)
                Circle().fill(b.opacity(0.10)).frame(width: geo.size.width)
                    .blur(radius: 90).offset(x: geo.size.width * 0.45, y: geo.size.height * 0.05)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

extension View {
    func voltBackground(_ a: Color = Volt.blue, _ b: Color = Volt.volt) -> some View {
        background(VoltBackdrop(a: a, b: b))
    }

    /// Gentle floating loop that never drags the layout along.
    func bobbing(lift: CGFloat = 6, duration: Double = 1.8) -> some View {
        phaseAnimator([false, true]) { content, up in
            content.offset(y: up ? -lift : 0)
        } animation: { _ in .easeInOut(duration: duration) }
    }

    func pulsing(from a: CGFloat = 0.96, to b: CGFloat = 1.05, duration: Double = 1.2) -> some View {
        phaseAnimator([false, true]) { content, up in
            content.scaleEffect(up ? b : a)
        } animation: { _ in .easeInOut(duration: duration) }
    }
}

// MARK: - Confetti

struct ConfettiView: View {
    @State private var go = false
    private let pieces = (0..<60).map { _ in
        (x: CGFloat.random(in: 0...1), delay: Double.random(in: 0...0.4), color: [Volt.volt, Volt.blue, Volt.coral, Volt.gold, Volt.violet].randomElement()!,
         size: CGFloat.random(in: 6...11), spin: Double.random(in: 180...720))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(pieces.indices, id: \.self) { i in
                    let p = pieces[i]
                    RoundedRectangle(cornerRadius: 2)
                        .fill(p.color)
                        .frame(width: p.size, height: p.size * 1.6)
                        .rotationEffect(.degrees(go ? p.spin : 0))
                        .position(x: p.x * geo.size.width, y: go ? geo.size.height + 40 : -30)
                        .animation(.easeIn(duration: 2.2).delay(p.delay), value: go)
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear { go = true }
    }
}

// MARK: - Haptics & persistence

@MainActor
enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func heavy() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

enum Persist {
    static func save<T: Encodable>(_ value: T, key: String) {
        if let d = try? JSONEncoder().encode(value) { UserDefaults.standard.set(d, forKey: key) }
    }

    static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let d = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: d)
    }
}

extension Calendar {
    func startOfWeek(for date: Date) -> Date {
        dateInterval(of: .weekOfYear, for: date)?.start ?? startOfDay(for: date)
    }
}

extension Date {
    var dayKey: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
