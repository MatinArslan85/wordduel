import WidgetKit
import SwiftUI
import ActivityKit

private extension Color {
    static let energy = Color(red: 0.96, green: 0.62, blue: 0.04)
    static let brand = Color(red: 0.31, green: 0.27, blue: 0.90)
}

// MARK: - Home / Lock Screen widget

struct EnergyEntry: TimelineEntry {
    let date: Date
    let snap: SharedSnapshot
}

struct EnergyProvider: TimelineProvider {
    func placeholder(in context: Context) -> EnergyEntry { EnergyEntry(date: .now, snap: SharedSnapshot()) }
    func getSnapshot(in context: Context, completion: @escaping (EnergyEntry) -> Void) { completion(EnergyEntry(date: .now, snap: SharedSnapshot.load())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<EnergyEntry>) -> Void) {
        let snap = SharedSnapshot.load()
        // One entry now, plus one at every moment an energy point arrives.
        var entries = [EnergyEntry(date: .now, snap: snap)]
        var cursor = Date()
        for _ in 0..<SharedSnapshot.maxEnergy {
            guard let next = snap.state(at: cursor).next else { break }
            entries.append(EnergyEntry(date: next, snap: snap))
            cursor = next.addingTimeInterval(1)
        }
        completion(Timeline(entries: entries, policy: .after(Date().addingTimeInterval(6 * 3600))))
    }
}

struct EnergyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: EnergyEntry

    var body: some View {
        let st = entry.snap.state(at: entry.date)
        let max = SharedSnapshot.maxEnergy
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(st.count), in: 0...Double(max)) {
                Image(systemName: "bolt.fill")
            } currentValueLabel: {
                Text(entry.snap.premium ? "∞" : "\(st.count)")
            }.gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label(entry.snap.premium ? "∞" : "\(st.count)/\(max)", systemImage: "bolt.fill").font(.headline)
                if let next = st.next { Text(next, style: .timer).font(.caption.monospacedDigit()) }
                Label("\(entry.snap.streak)", systemImage: "flame.fill").font(.caption)
            }
        case .systemMedium:
            HStack(spacing: 18) {
                energyBlock(st, max)
                VStack(alignment: .leading, spacing: 10) {
                    Label("\(entry.snap.streak)", systemImage: "flame.fill").font(.title2.weight(.bold)).foregroundStyle(.orange)
                    Label(entry.snap.dailyDone ? "✓" : "📅", systemImage: "calendar").font(.title3.weight(.semibold))
                    Label("\(entry.snap.coins)", systemImage: "circle.hexagongrid.fill").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
        default:
            energyBlock(st, max)
        }
    }

    private func energyBlock(_ st: (count: Int, next: Date?), _ max: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "bolt.fill").foregroundStyle(Color.energy)
                Text(entry.snap.premium ? "∞" : "\(st.count)/\(max)").font(.title.weight(.heavy).monospacedDigit())
            }
            HStack(spacing: 3) {
                ForEach(0..<max, id: \.self) { i in
                    Capsule().fill(i < st.count || entry.snap.premium ? Color.energy : Color.gray.opacity(0.3)).frame(height: 6)
                }
            }
            if let next = st.next {
                Text(next, style: .timer).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            } else {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
        }
    }
}

struct WordDuelEnergyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WordDuelEnergy", provider: EnergyProvider()) { entry in
            EnergyWidgetView(entry: entry).containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("WordDuel")
        .description("Energy, streak and daily word.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

// MARK: - Live Activity: countdown to the next energy point

struct EnergyLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: EnergyActivityAttributes.self) { context in
            HStack(spacing: 14) {
                Image(systemName: "bolt.fill").font(.title).foregroundStyle(Color.energy)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(context.state.energy)/\(SharedSnapshot.maxEnergy)").font(.title2.weight(.heavy).monospacedDigit())
                    Text(context.state.nextPoint, style: .timer).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "bolt.badge.clock.fill").foregroundStyle(Color.brand)
            }
            .padding()
            .activityBackgroundTint(Color(.systemBackground))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "bolt.fill").foregroundStyle(Color.energy).font(.title2) }
                DynamicIslandExpandedRegion(.center) { Text("\(context.state.energy)/\(SharedSnapshot.maxEnergy)").font(.title2.weight(.heavy).monospacedDigit()) }
                DynamicIslandExpandedRegion(.trailing) { Text(context.state.nextPoint, style: .timer).monospacedDigit().frame(width: 60) }
            } compactLeading: {
                Image(systemName: "bolt.fill").foregroundStyle(Color.energy)
            } compactTrailing: {
                Text(context.state.nextPoint, style: .timer).monospacedDigit().frame(width: 44)
            } minimal: {
                Image(systemName: "bolt.fill").foregroundStyle(Color.energy)
            }
        }
    }
}

@main
struct WordDuelWidgets: WidgetBundle {
    var body: some Widget {
        WordDuelEnergyWidget()
        EnergyLiveActivity()
    }
}
