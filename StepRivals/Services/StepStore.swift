import Foundation
import HealthKit
import CoreMotion
import Observation

/// Reads steps from Apple Health (history, Apple Watch included) and the phone's
/// motion chip (live counting while the app is open). Today's count is the higher of the two.
@MainActor
@Observable
final class StepStore {
    static let shared = StepStore()

    private(set) var todaySteps = 0
    private(set) var todayKm: Double = 0
    private(set) var todayKcal: Double = 0
    private(set) var todayFloors = 0
    private(set) var hourly: [Int] = Array(repeating: 0, count: 24)
    /// Oldest → newest, the last element is today.
    private(set) var history: [DayStat] = []
    private(set) var isLoaded = false
    private(set) var isDemo = false

    /// Called after every refresh (foreground and background) so the game layer can react.
    @ObservationIgnored var onUpdate: (() -> Void)?

    @ObservationIgnored private let health = HKHealthStore()
    @ObservationIgnored private let pedometer = CMPedometer()
    @ObservationIgnored private var liveSteps = 0
    @ObservationIgnored private var liveKm: Double = 0
    @ObservationIgnored private var liveDay = ""
    @ObservationIgnored private var hkToday = 0
    @ObservationIgnored private var hkTodayKm: Double = 0
    @ObservationIgnored private var observerStarted = false

    static let strideKm = 0.00075

    var healthAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    var healthAsked: Bool { UserDefaults.standard.bool(forKey: "healthAsked") }

    private var readTypes: Set<HKObjectType> {
        let ids: [HKQuantityTypeIdentifier] = [.stepCount, .distanceWalkingRunning, .activeEnergyBurned, .flightsClimbed]
        return Set(ids.compactMap { HKQuantityType.quantityType(forIdentifier: $0) })
    }

    // MARK: Permission

    func requestAuthorization() async {
        UserDefaults.standard.set(true, forKey: "healthAsked")
        if healthAvailable {
            try? await health.requestAuthorization(toShare: [], read: readTypes)
        }
        await start()
    }

    /// Starts everything that's allowed: refresh, background delivery and live counting.
    func start() async {
        guard !isDemo else { return }
        startObserver()
        startLive()
        await refresh()
    }

    // MARK: Refresh

    func refresh() async {
        guard !isDemo else { return }
        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        if liveDay != today.dayKey { startLive() }

        if healthAvailable {
            hkToday = Int(await sum(.stepCount, unit: .count(), from: today, to: now))
            hkTodayKm = await sum(.distanceWalkingRunning, unit: .meterUnit(with: .kilo), from: today, to: now)
            todayKcal = await sum(.activeEnergyBurned, unit: .kilocalorie(), from: today, to: now)
            todayFloors = Int(await sum(.flightsClimbed, unit: .count(), from: today, to: now))

            let hours = await buckets(.stepCount, unit: .count(), from: today, to: now, interval: DateComponents(hour: 1))
            var h = Array(repeating: 0, count: 24)
            for (date, v) in hours {
                let hour = cal.component(.hour, from: date)
                if hour < 24 { h[hour] = Int(v) }
            }
            hourly = h

            let start = cal.date(byAdding: .day, value: -364, to: today) ?? today
            let steps = await buckets(.stepCount, unit: .count(), from: start, to: now, interval: DateComponents(day: 1))
            let km = await buckets(.distanceWalkingRunning, unit: .meterUnit(with: .kilo), from: start, to: now, interval: DateComponents(day: 1))
            var kmByDay: [Date: Double] = [:]
            for (d, v) in km { kmByDay[cal.startOfDay(for: d)] = v }
            var days: [DayStat] = steps.map { d, v in
                let day = cal.startOfDay(for: d)
                let s = Int(v)
                let k = kmByDay[day] ?? 0
                return DayStat(date: day, steps: s, distanceKm: k > 0 ? k : Double(s) * Self.strideKm)
            }
            if days.allSatisfy({ $0.steps == 0 }) {
                days = await pedometerHistory(days: 7)
            }
            history = days
        } else {
            history = await pedometerHistory(days: 7)
        }
        mergeToday()
        isLoaded = true
        onUpdate?()
    }

    /// Today's figure = max(Health, live motion chip); also patches the last history entry.
    private func mergeToday() {
        todaySteps = max(hkToday, liveSteps)
        let km = max(hkTodayKm, liveKm)
        todayKm = km > 0 ? km : Double(todaySteps) * Self.strideKm
        if hourly.reduce(0, +) == 0 && todaySteps > 0 {
            hourly[Calendar.current.component(.hour, from: .now)] = todaySteps
        }
        let today = Calendar.current.startOfDay(for: .now)
        let entry = DayStat(date: today, steps: todaySteps, distanceKm: todayKm)
        if let i = history.lastIndex(where: { $0.date == today }) {
            history[i] = entry
        } else {
            history.append(entry)
        }
    }

    // MARK: Live counting (phone motion chip)

    private func startLive() {
        guard CMPedometer.isStepCountingAvailable() else { return }
        pedometer.stopUpdates()
        let start = Calendar.current.startOfDay(for: .now)
        liveDay = start.dayKey
        liveSteps = 0
        liveKm = 0
        pedometer.startUpdates(from: start) { [weak self] data, _ in
            guard let data else { return }
            let steps = data.numberOfSteps.intValue
            let km = (data.distance?.doubleValue ?? 0) / 1000
            Task { @MainActor in
                guard let self else { return }
                self.liveSteps = steps
                self.liveKm = km
                let before = self.todaySteps
                self.mergeToday()
                if self.todaySteps != before { self.onUpdate?() }
            }
        }
    }

    private func pedometerHistory(days: Int) async -> [DayStat] {
        guard CMPedometer.isStepCountingAvailable() else { return [] }
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        var out: [DayStat] = []
        for offset in stride(from: days - 1, through: 0, by: -1) {
            guard let start = cal.date(byAdding: .day, value: -offset, to: today),
                  let end = cal.date(byAdding: .day, value: 1, to: start) else { continue }
            let (steps, km) = await withCheckedContinuation { (cont: CheckedContinuation<(Int, Double), Never>) in
                pedometer.queryPedometerData(from: start, to: min(end, .now)) { data, _ in
                    cont.resume(returning: (data?.numberOfSteps.intValue ?? 0, (data?.distance?.doubleValue ?? 0) / 1000))
                }
            }
            out.append(DayStat(date: start, steps: steps, distanceKm: km > 0 ? km : Double(steps) * Self.strideKm))
        }
        return out
    }

    // MARK: Background delivery

    private func startObserver() {
        guard healthAvailable, !observerStarted,
              let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return }
        observerStarted = true
        let query = HKObserverQuery(sampleType: type, predicate: nil) { [weak self] _, completion, _ in
            Task { @MainActor in
                await self?.refresh()
                completion()
            }
        }
        health.execute(query)
        // Steps can be delivered at most hourly in the background.
        health.enableBackgroundDelivery(for: type, frequency: .hourly) { _, _ in }
    }

    // MARK: HealthKit helpers

    private func sum(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from: Date, to: Date) async -> Double {
        guard let type = HKQuantityType.quantityType(forIdentifier: id) else { return 0 }
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: .strictStartDate)
        return await withCheckedContinuation { (cont: CheckedContinuation<Double, Never>) in
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            health.execute(q)
        }
    }

    private func buckets(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from: Date, to: Date,
                         interval: DateComponents) async -> [(Date, Double)] {
        guard let type = HKQuantityType.quantityType(forIdentifier: id) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: .strictStartDate)
        return await withCheckedContinuation { (cont: CheckedContinuation<[(Date, Double)], Never>) in
            let q = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: predicate,
                                                options: .cumulativeSum, anchorDate: from, intervalComponents: interval)
            q.initialResultsHandler = { _, results, _ in
                var out: [(Date, Double)] = []
                results?.enumerateStatistics(from: from, to: to) { stats, _ in
                    out.append((stats.startDate, stats.sumQuantity()?.doubleValue(for: unit) ?? 0))
                }
                cont.resume(returning: out)
            }
            health.execute(q)
        }
    }

    // MARK: Derived

    func steps(on date: Date) -> Int {
        let d = Calendar.current.startOfDay(for: date)
        return history.first { $0.date == d }?.steps ?? 0
    }

    var yesterdaySteps: Int {
        steps(on: Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now)
    }

    var weekSteps: Int {
        let start = Calendar.current.startOfWeek(for: .now)
        return history.filter { $0.date >= start }.reduce(0) { $0 + $1.steps }
    }

    var totalSteps: Int { history.reduce(0) { $0 + $1.steps } }

    /// Average steps per day over the 30 days before today.
    var average30: Int {
        let past = history.dropLast().suffix(30).filter { $0.steps > 0 }
        guard !past.isEmpty else { return 0 }
        return past.reduce(0) { $0 + $1.steps } / past.count
    }

    /// Today as a percentage of your own average (100 = a normal day for you).
    var effortPercent: Int {
        let avg = average30
        return avg > 0 ? Int((Double(todaySteps) / Double(avg) * 100).rounded()) : 0
    }

    func km(since date: Date) -> Double {
        let d = Calendar.current.startOfDay(for: date)
        return history.filter { $0.date >= d }.reduce(0) { $0 + $1.distanceKm }
    }

#if DEBUG
    /// Screenshot mode: a believable, fixed set of numbers.
    func loadDemo(goal: Int) {
        isDemo = true
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        var rng = SeededRandom(seed: 42)
        history = (0..<120).reversed().map { offset in
            let d = cal.date(byAdding: .day, value: -offset, to: today)!
            let weekend = cal.isDateInWeekend(d)
            let s = Int(Double(rng.next(5_500...13_500)) * (weekend ? 1.15 : 1))
            return DayStat(date: d, steps: s, distanceKm: Double(s) * 0.00076)
        }
        todaySteps = Int(Double(goal) * 0.87)
        todayKm = Double(todaySteps) * 0.00076
        todayKcal = 312
        todayFloors = 9
        hourly = [0, 0, 0, 0, 0, 0, 120, 640, 1_180, 420, 380, 510, 1_340, 600, 290, 410, 520, 880, 0, 0, 0, 0, 0, 0]
        let scale = Double(todaySteps) / Double(hourly.reduce(0, +))
        hourly = hourly.map { Int(Double($0) * scale) }
        history[history.count - 1] = DayStat(date: today, steps: todaySteps, distanceKm: todayKm)
        isLoaded = true
    }
#endif
}

#if DEBUG
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next(_ range: ClosedRange<Int>) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let span = UInt64(range.upperBound - range.lowerBound + 1)
        return range.lowerBound + Int((state >> 33) % span)
    }
}
#endif
