import WidgetKit
import SwiftUI

struct HoerbiEntry: TimelineEntry {
    let date: Date
    let snapshot: UsageSnapshot?
    let failed: Bool
}

struct HoerbiProvider: TimelineProvider {
    func placeholder(in context: Context) -> HoerbiEntry {
        HoerbiEntry(date: Date(), snapshot: .placeholder, failed: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (HoerbiEntry) -> Void) {
        if context.isPreview {
            completion(HoerbiEntry(date: Date(), snapshot: .placeholder, failed: false))
        } else {
            completion(HoerbiEntry(date: Date(), snapshot: SharedStore.loadSnapshot(), failed: false))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HoerbiEntry>) -> Void) {
        Task {
            var snapshot = SharedStore.loadSnapshot()
            var failed = false
            if let tokens = SharedStore.loadTokens() {
                do {
                    let (fresh, updatedTokens) = try await HoerbiAPI.fetchSnapshot(tokens: tokens)
                    SharedStore.saveTokens(updatedTokens)
                    SharedStore.saveSnapshot(fresh)
                    snapshot = fresh
                } catch {
                    failed = true
                }
            }
            let entry = HoerbiEntry(date: Date(), snapshot: snapshot, failed: failed)
            let next = Date().addingTimeInterval(30 * 60)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

struct HoerbiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HoerbiWidget", provider: HoerbiProvider()) { entry in
            HoerbiWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Hörbi Verbrauch")
        .description("Daten, Minuten/SMS und Guthaben deines Hörbi-Tarifs.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct HoerbiWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HoerbiEntry

    private let purple = Color(red: 80 / 255, green: 53 / 255, blue: 149 / 255)

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                switch family {
                case .systemSmall: smallView(snapshot)
                default: mediumView(snapshot)
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.title2)
                        .foregroundStyle(purple)
                    Text("Hörbi öffnen und anmelden")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .containerBackground(Color(.systemBackground), for: .widget)
        .widgetURL(URL(string: "at.hoerbi://dashboard"))
    }

    private func header(_ snapshot: UsageSnapshot) -> some View {
        HStack(spacing: 4) {
            Text("Hörbi")
                .font(.headline.bold())
                .foregroundStyle(purple)
            Spacer()
            if entry.failed {
                Image(systemName: "wifi.slash")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let updated = Fmt.dateTime(snapshot.updatedAt) {
                Text(updated.suffix(5))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func primaryQuota(_ snapshot: UsageSnapshot) -> QuotaDisplay? {
        snapshot.quotas.first { $0.type == "12" }
            ?? snapshot.quotas.first { !$0.isUnlimited && $0.unit.uppercased().contains("GB") }
            ?? snapshot.quotas.first
    }

    private func smallView(_ snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            header(snapshot)
            if let quota = primaryQuota(snapshot) {
                Text(quota.shortName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(quota.availableText)
                    .font(.title2.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !quota.isUnlimited {
                    ProgressView(value: quota.remainingFraction)
                        .tint(purple)
                    Text("von \(quota.totalText)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if let eu = snapshot.quotas.first(where: { $0.type == "13" }) {
                Text("EU-Daten: \(eu.availableText)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if let balance = snapshot.balance {
                Text("Guthaben: \(balance)")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    private func mediumView(_ snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                header(snapshot)
            }
            ForEach(snapshot.quotas.prefix(3)) { quota in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(quota.shortName)
                            .font(.caption)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(quota.isUnlimited ? "unbegrenzt" : "\(quota.availableText) übrig")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    if !quota.isUnlimited {
                        ProgressView(value: quota.remainingFraction)
                            .tint(purple)
                    }
                }
            }
            Spacer(minLength: 0)
            HStack {
                if let balance = snapshot.balance {
                    Text("Guthaben: \(balance)")
                        .font(.caption.weight(.semibold))
                }
                Spacer()
                if !snapshot.msisdn.isEmpty {
                    Text(snapshot.msisdn)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
