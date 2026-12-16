import WidgetKit
import SwiftUI

private func W(_ key: String) -> String { NSLocalizedString(key, comment: "") }

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snap: StepSnapshot
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snap: .placeholder) }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now, snap: context.isPreview ? .placeholder : (StepSnapshot.load() ?? .placeholder)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let snap = StepSnapshot.load() ?? StepSnapshot(date: .distantPast, steps: 0, goal: 8_000, distanceKm: 0,
                                                       streak: 0, hourly: [], rivalName: nil, rivalGap: nil)
        let now = Date()
        // One entry now and one just after midnight, so yesterday's count never sticks.
        let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now))!
        let entries = [SnapshotEntry(date: now, snap: snap), SnapshotEntry(date: midnight.addingTimeInterval(5), snap: snap)]
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
    }
}

// MARK: Views

struct MiniRing: View {
    var progress: Double
    var lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(Volt.raised, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, progress))
                .stroke(Volt.ringGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

struct SmallView: View {
    let snap: StepSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("⚡️").font(.system(size: 14))
                Spacer()
                if snap.streak > 0 {
                    Text("🔥 \(snap.streak)").font(VoltFont.bold(12)).foregroundStyle(Volt.orange)
                }
            }
            ZStack {
                MiniRing(progress: snap.progress, lineWidth: 9)
                VStack(spacing: 0) {
                    Text(StepFormat.steps(snap.todaySteps))
                        .font(VoltFont.display(19)).foregroundStyle(Volt.text)
                        .minimumScaleFactor(0.6).lineLimit(1)
                    Text(W("widget.steps")).font(VoltFont.medium(10)).foregroundStyle(Volt.muted)
                }
                .padding(.horizontal, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(snap.toGo == 0 ? W("widget.done") : String(format: W("widget.toGo"), StepFormat.steps(snap.toGo)))
                .font(VoltFont.bold(11))
                .foregroundStyle(snap.toGo == 0 ? Volt.volt : Volt.muted)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
        }
    }
}

struct MediumView: View {
    let snap: StepSnapshot

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                MiniRing(progress: snap.progress, lineWidth: 11)
                VStack(spacing: 0) {
                    Text("\(Int(snap.progress * 100))%").font(VoltFont.display(20)).foregroundStyle(Volt.text)
                    Text(W("widget.ofGoal")).font(VoltFont.medium(10)).foregroundStyle(Volt.muted)
                }
            }
            .frame(width: 110, height: 110)

            VStack(alignment: .leading, spacing: 6) {
                Text(StepFormat.steps(snap.todaySteps))
                    .font(VoltFont.display(28)).foregroundStyle(Volt.text)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(StepFormat.distance(km: Calendar.current.isDateInToday(snap.date) ? snap.distanceKm : 0))
                    .font(VoltFont.medium(13)).foregroundStyle(Volt.muted)
                if let name = snap.rivalName, let gap = snap.rivalGap, Calendar.current.isDateInToday(snap.date) {
                    Text(gap > 0 ? String(format: W("widget.behind"), StepFormat.steps(gap), name)
                                 : String(format: W("widget.ahead"), StepFormat.steps(-gap), name))
                        .font(VoltFont.bold(12))
                        .foregroundStyle(gap > 0 ? Volt.coral : Volt.volt)
                        .lineLimit(2)
                } else {
                    Text(snap.toGo == 0 ? W("widget.done") : String(format: W("widget.toGo"), StepFormat.steps(snap.toGo)))
                        .font(VoltFont.bold(12))
                        .foregroundStyle(snap.toGo == 0 ? Volt.volt : Volt.muted)
                }
                if snap.streak > 0 {
                    Text(String(format: W("widget.streak"), snap.streak))
                        .font(VoltFont.bold(12)).foregroundStyle(Volt.orange)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct StepRivalsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.snap.progress) {
                Image(systemName: "figure.walk")
            } currentValueLabel: {
                Text(compact(entry.snap.todaySteps))
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("\(StepFormat.steps(entry.snap.todaySteps)) " + W("widget.steps")).font(.headline)
                ProgressView(value: entry.snap.progress)
                Text(entry.snap.toGo == 0 ? W("widget.done") : String(format: W("widget.toGo"), StepFormat.steps(entry.snap.toGo)))
                    .font(.caption)
            }
        case .accessoryInline:
            Text("👟 \(StepFormat.steps(entry.snap.todaySteps))")
        case .systemMedium:
            MediumView(snap: entry.snap)
        default:
            SmallView(snap: entry.snap)
        }
    }

    private func compact(_ n: Int) -> String {
        n >= 1_000 ? String(format: "%.1fk", Double(n) / 1_000) : "\(n)"
    }
}

struct StepRivalsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StepRivalsWidget", provider: SnapshotProvider()) { entry in
            StepRivalsWidgetView(entry: entry)
                .containerBackground(for: .widget) { Volt.bg }
        }
        .configurationDisplayName("StepRivals")
        .description(W("widget.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct StepRivalsWidgetBundle: WidgetBundle {
    var body: some Widget { StepRivalsWidget() }
}
