import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var model: AppModel
    @State private var showSignOutConfirmation = false

    var body: some View {
        Group {
            if let snapshot = model.snapshot {
                List {
                    if let error = model.errorMessage {
                        Section {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
                    tariffSection(snapshot)
                    quotasSection(snapshot)
                    if snapshot.balance != nil || snapshot.spendingLimit != nil {
                        balanceSection(snapshot)
                    }
                    Section {
                    } footer: {
                        if let updated = Fmt.dateTime(snapshot.updatedAt) {
                            Text("Zuletzt aktualisiert: \(updated)")
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .refreshable { await model.refresh() }
            } else if model.isLoading {
                ProgressView("Verbrauchsdaten werden geladen …")
            } else {
                ContentUnavailableView {
                    Label("Keine Daten", systemImage: "wifi.exclamationmark")
                } description: {
                    if let error = model.errorMessage {
                        Text(error)
                    }
                } actions: {
                    Button("Erneut versuchen") {
                        Task { await model.refresh() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle("Übersicht")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        Task { await model.refresh() }
                    } label: {
                        Label("Aktualisieren", systemImage: "arrow.clockwise")
                    }
                    .disabled(model.isLoading)
                    Button(role: .destructive) {
                        showSignOutConfirmation = true
                    } label: {
                        Label("Abmelden", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Mehr Optionen")
            }
        }
        .confirmationDialog("Abmelden?", isPresented: $showSignOutConfirmation, titleVisibility: .visible) {
            Button("Abmelden", role: .destructive) { model.signOut() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Zugangsdaten und gespeicherter Verbrauch werden von diesem iPhone entfernt.")
        }
    }

    private func tariffSection(_ snapshot: UsageSnapshot) -> some View {
        Section("Tarif") {
            VStack(alignment: .leading, spacing: 4) {
                Text(snapshot.contractName)
                    .font(.headline)
                if !snapshot.msisdn.isEmpty {
                    Text(snapshot.msisdn)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .padding(.vertical, 2)

            if let status = snapshot.status {
                LabeledContent("Status") {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .accessibilityHidden(true)
                        Text(status)
                    }
                }
            }
            if let price = snapshot.price {
                LabeledContent("Preis / 30 Tage") {
                    Text(price)
                        .monospacedDigit()
                }
            }
        }
    }

    private func quotasSection(_ snapshot: UsageSnapshot) -> some View {
        Section("Verbrauch") {
            if snapshot.quotas.isEmpty {
                Text("Keine Verbrauchsdaten verfügbar.")
                    .foregroundStyle(.secondary)
            }
            ForEach(snapshot.quotas) { quota in
                QuotaRowView(quota: quota)
            }
        }
    }

    private func balanceSection(_ snapshot: UsageSnapshot) -> some View {
        Section("Guthaben") {
            if let balance = snapshot.balance {
                LabeledContent("Guthaben") {
                    Text(balance)
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                }
            }
            if let limit = snapshot.spendingLimit {
                LabeledContent("Kostenlimit") {
                    Text(limit)
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                }
            }
        }
    }
}

struct QuotaRowView: View {
    let quota: QuotaDisplay

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: quota.symbolName)
                    .foregroundStyle(Color.horbiPurple)
                    .frame(width: 22)
                    .accessibilityHidden(true)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(quota.shortName)
                            .font(.body)
                        Spacer(minLength: 8)
                        valueBlock
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(quota.shortName)
                            .font(.body)
                        valueBlock
                    }
                }
            }
            if !quota.isUnlimited && quota.total > 0 {
                Gauge(value: quota.available, in: 0...quota.total) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(Color.horbiPurple)
                .padding(.leading, 32)
            }
            if let validity = quota.validityText {
                Label(validity, systemImage: "clock")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 32)
            }
        }
        .padding(.vertical, 4)
        .alignmentGuide(.listRowSeparatorLeading) { _ in 32 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(quota.shortName)
        .accessibilityValue(quota.accessibilityValueText)
    }

    private var valueBlock: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(quota.isUnlimited ? "Unbegrenzt" : "\(quota.availableText) übrig")
                .font(.body.weight(.semibold))
                .monospacedDigit()
            if !quota.isUnlimited {
                Text("von \(quota.totalText)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}
