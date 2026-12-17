import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let error = model.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }
                if let snapshot = model.snapshot {
                    header(snapshot)
                    quotas(snapshot)
                    if let balance = snapshot.balance {
                        amountCard(title: "Guthaben", value: balance, systemImage: "eurosign.circle")
                    }
                    if let limit = snapshot.spendingLimit {
                        amountCard(title: "Kostenlimit", value: limit, systemImage: "gauge.with.dots.needle.33percent")
                    }
                    footer(snapshot)
                } else if model.isLoading {
                    ProgressView("Lade Verbrauchsdaten …")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                } else {
                    Text("Noch keine Daten geladen.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .refreshable { await model.refresh() }
        .navigationTitle("Übersicht")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Abmelden") { model.signOut() }
            }
        }
    }

    private func header(_ snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(snapshot.contractName)
                .font(.title3.bold())
            if !snapshot.msisdn.isEmpty {
                Text(snapshot.msisdn)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                if let status = snapshot.status {
                    Text(status)
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.horbiPurple.opacity(0.15), in: Capsule())
                        .foregroundStyle(Color.horbiPurple)
                }
                if let price = snapshot.price {
                    Text("\(price) / 30 Tage")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func quotas(_ snapshot: UsageSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if snapshot.quotas.isEmpty {
                Text("Keine Verbrauchsdaten verfügbar.")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(snapshot.quotas.enumerated()), id: \.element.id) { index, quota in
                if index > 0 { Divider() }
                QuotaRowView(quota: quota)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func amountCard(title: String, value: String, systemImage: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
            Spacer()
            Text(value)
                .font(.title3.bold())
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func footer(_ snapshot: UsageSnapshot) -> some View {
        HStack {
            if let updated = Fmt.dateTime(snapshot.updatedAt) {
                Text("Aktualisiert: \(updated)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task { await model.refresh() }
            } label: {
                if model.isLoading {
                    ProgressView()
                } else {
                    Label("Aktualisieren", systemImage: "arrow.clockwise")
                        .font(.caption)
                }
            }
            .disabled(model.isLoading)
        }
        .padding(.horizontal, 4)
    }
}

struct QuotaRowView: View {
    let quota: QuotaDisplay

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(quota.name)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline) {
                Text(quota.isUnlimited ? "unbegrenzt" : "\(quota.availableText) übrig")
                    .font(.headline)
                Spacer()
                if !quota.isUnlimited {
                    Text("von \(quota.totalText)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if !quota.isUnlimited {
                ProgressView(value: quota.remainingFraction)
                    .tint(Color.horbiPurple)
            }
            if let end = Fmt.dateTime(quota.endDate) {
                Label("Gültig bis \(end)", systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
