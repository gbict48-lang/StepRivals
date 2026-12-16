import SwiftUI

struct JourneysView: View {
    @Environment(GameState.self) private var game
    @Environment(Store.self) private var store
    @State private var confirm: Journey?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("journeys.title")).font(VoltFont.display(28)).foregroundStyle(Volt.text)
                    Text(L("journeys.subtitle")).font(VoltFont.medium(14)).foregroundStyle(Volt.muted)
                }
                .padding(.top, 8)

                if let j = game.activeJourney {
                    activeCard(j)
                }

                SectionTitle(text: L("journeys.all"))
                ForEach(Journey.all) { j in
                    journeyRow(j)
                }
            }
            .padding(.horizontal, Metrics.padding)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .voltBackground(Volt.orange, Volt.volt)
        .confirmationDialog(L("journeys.switch.title"), isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }),
                            titleVisibility: .visible) {
            if let j = confirm {
                Button(LF("journeys.switch.start", j.title)) { game.startJourney(j) }
            }
            Button(L("common.cancel"), role: .cancel) {}
        } message: {
            Text(L("journeys.switch.body"))
        }
    }

    private func activeCard(_ j: Journey) -> some View {
        let km = game.journeyKm
        let fraction = min(1, km / j.totalKm)
        return Card(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(j.emoji).font(.system(size: 34))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(j.title).font(VoltFont.display(20)).foregroundStyle(Volt.text)
                        Text(LF("journeys.progress", StepFormat.distance(km: km), StepFormat.distance(km: j.totalKm)))
                            .font(VoltFont.medium(13)).foregroundStyle(Volt.muted)
                    }
                    Spacer()
                    Text("\(Int(fraction * 100))%").font(VoltFont.display(24)).foregroundStyle(j.color)
                }

                JourneyPathView(journey: j, km: km)
                    .frame(height: 170)

                if let next = j.next(after: km) {
                    HStack(spacing: 10) {
                        Image(systemName: "mappin.and.ellipse").foregroundStyle(j.color)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(LF("journeys.next", next.name)).font(VoltFont.bold(14)).foregroundStyle(Volt.text)
                            Text(LF("journeys.nextDetail", StepFormat.distance(km: next.km - km),
                                    StepFormat.steps(Int((next.km - km) / StepStore.strideKm))))
                                .font(VoltFont.medium(12)).foregroundStyle(Volt.muted)
                        }
                    }
                } else {
                    Label(L("journey.completed"), systemImage: "checkmark.seal.fill")
                        .font(VoltFont.bold(14)).foregroundStyle(Volt.volt)
                }
            }
        }
    }

    private func journeyRow(_ j: Journey) -> some View {
        let active = game.activeJourney?.id == j.id
        let done = game.completedJourneys.contains(j.id)
        let locked = !game.canStart(j)
        return Button {
            Haptics.tap()
            if locked { game.paywallSource = .journey; return }
            if active { return }
            if game.activeJourney == nil { game.startJourney(j) } else { confirm = j }
        } label: {
            HStack(spacing: 14) {
                Text(j.emoji)
                    .font(.system(size: 28))
                    .frame(width: 54, height: 54)
                    .background(j.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(j.title).font(VoltFont.display(16)).foregroundStyle(Volt.text)
                    Text(j.subtitle).font(VoltFont.medium(12)).foregroundStyle(Volt.muted).lineLimit(2)
                    Text(LF("journeys.length", StepFormat.distance(km: j.totalKm), j.milestones.count))
                        .font(VoltFont.bold(11)).foregroundStyle(j.color)
                }
                Spacer(minLength: 4)
                if active {
                    Pill(text: L("journeys.active"), color: Volt.volt, textColor: Volt.ink)
                } else if done {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 22)).foregroundStyle(Volt.volt)
                } else if locked {
                    Image(systemName: "lock.fill").font(.system(size: 16, weight: .bold)).foregroundStyle(Volt.gold)
                } else {
                    Text(L("journeys.start")).font(VoltFont.bold(13)).foregroundStyle(Volt.volt)
                }
            }
            .padding(12)
            .background(Volt.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(active ? Volt.volt.opacity(0.7) : Volt.border.opacity(0.6), lineWidth: active ? 1.5 : 1))
        }
        .buttonStyle(PressableStyle())
    }
}

/// A winding trail with milestone pins and the walker at the current position.
struct JourneyPathView: View {
    let journey: Journey
    let km: Double

    private func point(_ t: Double, in size: CGSize) -> CGPoint {
        let x = 16 + t * (size.width - 32)
        let y = size.height / 2 + sin(t * .pi * 3) * (size.height * 0.30)
        return CGPoint(x: x, y: y)
    }

    private func path(in size: CGSize, to end: Double) -> Path {
        var p = Path()
        let steps = 120
        for i in 0...steps {
            let t = Double(i) / Double(steps) * end
            let pt = point(t, in: size)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let f = min(1, max(0, km / journey.totalKm))
            ZStack {
                path(in: size, to: 1)
                    .stroke(Volt.raised, style: StrokeStyle(lineWidth: 10, lineCap: .round, dash: [1, 14]))
                path(in: size, to: 1)
                    .stroke(Volt.border, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                path(in: size, to: max(0.001, f))
                    .stroke(journey.color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .shadow(color: journey.color.opacity(0.6), radius: 6)

                ForEach(journey.milestones, id: \.key) { m in
                    let t = m.km / journey.totalKm
                    let reached = km >= m.km
                    Circle()
                        .fill(reached ? journey.color : Volt.surface)
                        .overlay(Circle().stroke(reached ? Volt.ink : Volt.muted, lineWidth: 2))
                        .frame(width: 12, height: 12)
                        .position(point(t, in: size))
                }

                Text("🚶")
                    .font(.system(size: 30))
                    .bobbing(lift: 3, duration: 0.6)
                    .position(point(f, in: size))
                    .offset(y: -20)
            }
        }
    }
}
