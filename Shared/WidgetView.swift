import WidgetKit
import SwiftUI

struct HoerbiEntry: TimelineEntry {
    let date: Date
    let snapshot: UsageSnapshot?
    let failed: Bool
}

struct HoerbiWidgetEntryView: View {
    @Environment(\.widgetFamily) private var environmentFamily
    let entry: HoerbiEntry
    var familyOverride: WidgetFamily? = nil

    private var family: WidgetFamily { familyOverride ?? environmentFamily }

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                switch family {
                case .systemSmall: smallView(snapshot)
                default: mediumView(snapshot)
                }
            } else {
                signedOutView
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
        .widgetURL(URL(string: "at.hoerbi://dashboard"))
    }

    // MARK: Subviews

    private var brand: some View {
        Text("Hörbi")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.horbiPurple)
            .widgetAccentable()
    }

    private var signedOutView: some View {
        VStack(alignment: .leading, spacing: 6) {
            brand
            Spacer(minLength: 0)
            if family == .systemSmall {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.title2)
                    .foregroundStyle(Color.horbiPurple)
                    .widgetAccentable()
                Text("In der Hörbi-App anmelden")
                    .font(.caption.weight(.semibold))
                Text("Verbrauch und Guthaben anzeigen")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.title2)
                        .foregroundStyle(Color.horbiPurple)
                        .widgetAccentable()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("In der Hörbi-App anmelden")
                            .font(.subheadline.weight(.semibold))
                        Text("Verbrauch und Guthaben anzeigen")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func primaryQuota(_ snapshot: UsageSnapshot) -> QuotaDisplay? {
        snapshot.quotas.first { $0.type == "12" }
            ?? snapshot.quotas.first { !$0.isUnlimited && $0.unit.uppercased().contains("GB") }
            ?? snapshot.quotas.first
    }

    private func smallView(_ snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                brand
                Spacer(minLength: 0)
                if entry.failed {
                    Image(systemName: "wifi.slash")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Nicht aktualisiert")
                }
            }
            if let quota = primaryQuota(snapshot) {
                Text(quota.shortName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(quota.isUnlimited ? "Unbegrenzt" : quota.availableText)
                    .font(.title2.bold())
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .widgetAccentable()
                if !quota.isUnlimited {
                    Text("von \(quota.totalText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                    if quota.total > 0 {
                        ProgressBar(fraction: quota.remainingFraction, height: 5)
                            .accessibilityHidden(true)
                    }
                }
            }
            Spacer(minLength: 0)
            if let eu = snapshot.quotas.first(where: { $0.type == "13" }) ?? snapshot.quotas.first(where: { $0.id != primaryQuota(snapshot)?.id }) {
                miniRow(icon: eu.symbolName, title: "EU-Daten", value: eu.availableText, accentValue: false)
            }
            if let balance = snapshot.balance {
                miniRow(icon: "eurosign.circle", title: "Guthaben", value: balance, accentValue: true)
            }
        }
    }

    private func miniRow(icon: String, title: String, value: String, accentValue: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundStyle(Color.horbiPurple)
                .frame(width: 14)
                .widgetAccentable()
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text(value)
                .fontWeight(accentValue ? .semibold : .regular)
                .monospacedDigit()
                .foregroundStyle(accentValue ? .primary : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .widgetAccentable(accentValue)
        }
        .font(.caption)
    }

    private func mediumView(_ snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                brand
                Spacer(minLength: 8)
                if entry.failed {
                    Image(systemName: "wifi.slash")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Nicht aktualisiert")
                } else if let updated = Fmt.dateTime(snapshot.updatedAt) {
                    Text(updated.suffix(5))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            ForEach(snapshot.quotas.prefix(3)) { quota in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Image(systemName: quota.symbolName)
                            .font(.caption)
                            .foregroundStyle(Color.horbiPurple)
                            .frame(width: 16)
                            .widgetAccentable()
                            .accessibilityHidden(true)
                        Text(quota.compactName)
                            .font(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 4)
                        Text(quota.isUnlimited ? "Unbegrenzt" : "\(quota.availableText) übrig")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .widgetAccentable()
                    }
                    if !quota.isUnlimited && quota.total > 0 {
                        ProgressBar(fraction: quota.remainingFraction, height: 4)
                            .padding(.leading, 21)
                            .accessibilityHidden(true)
                    }
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                if let balance = snapshot.balance {
                    HStack(spacing: 4) {
                        Image(systemName: "eurosign.circle")
                            .foregroundStyle(Color.horbiPurple)
                            .widgetAccentable()
                            .accessibilityHidden(true)
                        Text("Guthaben")
                            .foregroundStyle(.secondary)
                        Text(balance)
                            .fontWeight(.semibold)
                            .monospacedDigit()
                            .widgetAccentable()
                    }
                }
                Spacer(minLength: 4)
                if !snapshot.msisdn.isEmpty {
                    Text(snapshot.msisdn)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .font(.caption)
        }
    }
}
