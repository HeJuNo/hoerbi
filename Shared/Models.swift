import Foundation

// MARK: - Formatting

enum Fmt {
    static let locale = Locale(identifier: "de_AT")

    static func number(_ value: Double, decimals: Int) -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = decimals
        return f.string(from: NSNumber(value: value)) ?? String(value)
    }

    // The Hörbi app shows whole numbers for discrete units (min, SMS, MB) and one decimal for everything else.
    static func decimals(for unit: String) -> Int {
        let u = unit.lowercased()
        let discrete = ["sms", "mms", "min", "minute", "mb"]
        return discrete.contains { u.contains($0) } ? 0 : 1
    }

    static func amount(_ value: Double, unit: String) -> String {
        let text = number(value, decimals: decimals(for: unit))
        return unit.isEmpty ? text : text + " " + unit
    }

    // Matches the Hörbi app, which shows "7,49 €" regardless of the symbol-first locale default.
    static func money(_ value: Double, currencyCode: String = "EUR") -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return (f.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)) + " €"
    }

    static func date(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let plain = ISO8601DateFormatter()
        if let d = plain.date(from: raw) { return d }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: raw)
    }

    static func dateTime(_ date: Date?) -> String? {
        guard let date else { return nil }
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = "dd.MM.yyyy HH:mm"
        return f.string(from: date)
    }

    static func day(_ date: Date?) -> String? {
        guard let date else { return nil }
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = "dd.MM.yyyy"
        return f.string(from: date)
    }

    static func msisdn(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        if raw.hasPrefix("43"), raw.count >= 8 {
            let rest = raw.dropFirst(2)
            return "+43 " + rest.prefix(3) + " " + rest.dropFirst(3)
        }
        return raw.hasPrefix("+") ? raw : "+" + raw
    }
}

// MARK: - Auth

struct OAuthTokens: Codable {
    var accessToken: String
    var refreshToken: String?
    var expiresAt: Date

    var isExpired: Bool { Date() >= expiresAt.addingTimeInterval(-60) }
}

// MARK: - API response models

struct AmountUnit: Decodable {
    let unit: String?
    let amount: Double?
}

struct AmountContainer: Decodable {
    let mainUnit: AmountUnit?
}

struct Named: Decodable, Hashable {
    let id: Int?
    let description: String?
}

struct Contract: Decodable, Identifiable {
    let id: Int
    let contractId: String
    let msisdn: String?
    let contractName: String?
    let product: Named?
    let status: Named?
    let renewalDate: String?
    let charges: [Charge]?

    struct Charge: Decodable {
        let amount: Double?
        let currency: Named?
        let chargeType: Named?
    }
}

struct QuotaItem: Decodable, Identifiable {
    let resourceId: Int?
    let name: String?
    let type: String?
    let productName: String?
    let startTime: String?
    let endTime: String?
    let amount: AmountContainer?
    let availableAmount: AmountContainer?
    let usedAmount: AmountContainer?
    let isUnlimited: Bool?
    let statusId: Int?
    let statusName: String?

    var id: String { "\(resourceId ?? 0)-\(type ?? "")" }
}

struct QuotaResponse: Decodable {
    let ocsBalanceInfoList: [QuotaItem]?
}

struct MoneyBalance: Decodable {
    let name: String?
    let productName: String?
    let availableAmount: AmountContainer?
}

// MARK: - Display snapshot (shared with the widget)

struct QuotaDisplay: Codable, Identifiable, Hashable {
    let id: String
    let type: String
    let name: String
    let unit: String
    let total: Double
    let available: Double
    let used: Double
    let isUnlimited: Bool
    let endDate: Date?

    var shortName: String {
        for prefix in ["Im Tarif inkludiert: ", "Im Tarif inkludiert:", "Inkludiert: "] where name.hasPrefix(prefix) {
            return String(name.dropFirst(prefix.count))
        }
        return name
    }

    var totalText: String { isUnlimited ? "unbegrenzt" : Fmt.amount(total, unit: unit) }
    var availableText: String { isUnlimited ? "unbegrenzt" : Fmt.amount(available, unit: unit) }
    var usedText: String { Fmt.amount(used, unit: unit) }

    var remainingFraction: Double {
        guard total > 0 else { return 0 }
        return min(max(available / total, 0), 1)
    }

    // Shorter labels that still fit a widget row.
    var compactName: String {
        switch type {
        case "12": return "Daten in Österreich"
        case "13": return "Daten in der EU"
        case "11": return "Minuten/SMS EU"
        case "10": return "Minuten/SMS AT & EU"
        default: return shortName
        }
    }

    var validityText: String? {
        Fmt.dateTime(endDate).map { "Gültig bis \($0)" }
    }

    var symbolName: String {
        switch type {
        case "12": return "antenna.radiowaves.left.and.right"
        case "13": return "globe.europe.africa"
        case "11": return "phone.arrow.up.right"
        case "10": return "phone"
        default: return "gauge.with.dots.needle.33percent"
        }
    }

    var accessibilityValueText: String {
        let base = isUnlimited ? "Unbegrenzt" : "\(availableText) von \(totalText) übrig"
        if let validityText { return "\(base), \(validityText)" }
        return base
    }
}

struct UsageSnapshot: Codable {
    let contractName: String
    let msisdn: String
    let status: String?
    let price: String?
    let quotas: [QuotaDisplay]
    let balance: String?
    let spendingLimit: String?
    let updatedAt: Date

    static let placeholder = UsageSnapshot(
        contractName: "Hörbi 200 5G-Power",
        msisdn: "+43 699 12345678",
        status: "aktiv",
        price: "7,49 €",
        quotas: [
            QuotaDisplay(id: "12", type: "12", name: "Im Tarif inkludiert: Daten in Österreich", unit: "GB",
                         total: 200, available: 198.7, used: 1.3, isUnlimited: false,
                         endDate: Date().addingTimeInterval(20 * 86400)),
            QuotaDisplay(id: "13", type: "13", name: "Im Tarif inkludiert: Daten in der EU", unit: "GB",
                         total: 25, available: 25, used: 0, isUnlimited: false,
                         endDate: Date().addingTimeInterval(20 * 86400)),
            QuotaDisplay(id: "11", type: "11", name: "Im Tarif inkludiert: Minuten/SMS von Österreich in die EU", unit: "min/SMS",
                         total: 150, available: 150, used: 0, isUnlimited: false,
                         endDate: Date().addingTimeInterval(20 * 86400))
        ],
        balance: "0,00 €",
        spendingLimit: nil,
        updatedAt: Date()
    )
}

// MARK: - Mapping

enum SnapshotMapper {
    private static let typeOrder = ["12": 0, "13": 1, "11": 2, "10": 3]

    static func quotas(from items: [QuotaItem]) -> [QuotaDisplay] {
        items.map { item in
            let unit = item.amount?.mainUnit?.unit ?? item.availableAmount?.mainUnit?.unit ?? ""
            return QuotaDisplay(
                id: item.id,
                type: item.type ?? "",
                name: (item.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                unit: unit,
                total: item.amount?.mainUnit?.amount ?? 0,
                available: item.availableAmount?.mainUnit?.amount ?? 0,
                used: item.usedAmount?.mainUnit?.amount ?? 0,
                isUnlimited: item.isUnlimited ?? false,
                endDate: Fmt.date(item.endTime)
            )
        }
        .sorted { (typeOrder[$0.type] ?? 9, $0.name) < (typeOrder[$1.type] ?? 9, $1.name) }
    }

    static func price(for contract: Contract?) -> String? {
        guard let charges = contract?.charges, !charges.isEmpty else { return nil }
        let renewal = charges.first { $0.chargeType?.description == "Renewal Charge" } ?? charges[0]
        guard let amount = renewal.amount else { return nil }
        return Fmt.money(amount, currencyCode: renewal.currency?.description ?? "EUR")
    }

    static func balance(from money: MoneyBalance?) -> String? {
        guard let amount = money?.availableAmount?.mainUnit?.amount else { return nil }
        return Fmt.money(amount)
    }

    static func activeContract(from contracts: [Contract]) -> Contract? {
        contracts.first { $0.status?.id == 1 } ?? contracts.first
    }
}
