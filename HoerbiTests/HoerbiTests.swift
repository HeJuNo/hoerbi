import XCTest
import SwiftUI
import UIKit
import WidgetKit
@testable import Hoerbi

final class HoerbiTests: XCTestCase {
    func testPKCEChallengeMatchesRFC7636Vector() {
        XCTAssertEqual(
            HoerbiAPI.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
            "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"
        )
    }

    func testAuthorizeURLUsesPKCEAndCallback() {
        let url = HoerbiAPI.authorizeURL(challenge: "abc")
        let items = Dictionary(uniqueKeysWithValues: URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(url.path, "/auth-server-v2/csc/oauth2/authorize")
        XCTAssertEqual(items["client_id"], "hoerbi-app")
        XCTAssertEqual(items["redirect_uri"], "at.hoerbi://auth/callback")
        XCTAssertEqual(items["response_type"], "code")
        XCTAssertEqual(items["code_challenge"], "abc")
        XCTAssertEqual(items["code_challenge_method"], "S256")
    }

    func testQuotaSnapshotMapping() throws {
        let json = """
        {"ocsBalanceInfoList":[
          {"resourceId":1,"name":"Im Tarif inkludiert: Minuten/SMS von Österreich in die EU","type":"11","endTime":"2027-01-08T19:31:42Z","amount":{"mainUnit":{"unit":"min/SMS","amount":150}},"availableAmount":{"mainUnit":{"unit":"min/SMS","amount":150}},"usedAmount":{"mainUnit":{"unit":"min/SMS","amount":0}},"isUnlimited":false},
          {"resourceId":2,"name":"Im Tarif inkludiert: Daten in Österreich","type":"12","endTime":"2027-01-08T19:31:42Z","amount":{"mainUnit":{"unit":"GB","amount":200}},"availableAmount":{"mainUnit":{"unit":"GB","amount":198.7174}},"usedAmount":{"mainUnit":{"unit":"GB","amount":1.2826}},"isUnlimited":false},
          {"resourceId":3,"name":"Im Tarif inkludiert: Daten in der EU","type":"13","endTime":"2027-01-08T19:31:42Z","amount":{"mainUnit":{"unit":"GB","amount":25}},"availableAmount":{"mainUnit":{"unit":"GB","amount":25}},"usedAmount":{"mainUnit":{"unit":"GB","amount":0}},"isUnlimited":false},
          {"resourceId":4,"name":"Im Tarif inkludiert: Minuten/SMS in Österreich & der EU","type":"10","endTime":"2027-01-08T19:31:42Z","amount":{"mainUnit":{"unit":"min/SMS","amount":16666666.65}},"availableAmount":{"mainUnit":{"unit":"min/SMS","amount":16666662.65}},"usedAmount":{"mainUnit":{"unit":"min/SMS","amount":4}},"isUnlimited":true}
        ]}
        """
        let response = try JSONDecoder().decode(QuotaResponse.self, from: Data(json.utf8))
        let quotas = SnapshotMapper.quotas(from: response.ocsBalanceInfoList ?? [])
        XCTAssertEqual(quotas.map(\.type), ["12", "13", "11", "10"])
        XCTAssertEqual(quotas[0].availableText, "198,7 GB")
        XCTAssertEqual(quotas[0].totalText, "200 GB")
        XCTAssertEqual(quotas[2].availableText, "150 min/SMS")
        XCTAssertTrue(quotas[3].isUnlimited)
        XCTAssertEqual(quotas[3].availableText, "unbegrenzt")
        XCTAssertEqual(quotas[0].shortName, "Daten in Österreich")
        XCTAssertEqual(quotas[3].remainingFraction, 1.0, accuracy: 0.0001)
        XCTAssertEqual(quotas[2].compactName, "Minuten/SMS EU")
        XCTAssertEqual(quotas[3].accessibilityValueText.hasPrefix("Unbegrenzt"), true)
    }

    func testContractSelectionAndPrice() throws {
        let json = """
        [{"id":1,"contractId":"A","msisdn":"4369912345678","contractName":"Alt","status":{"id":2,"description":"inaktiv"},"charges":[]},
         {"id":2,"contractId":"B","msisdn":"4369912345678","contractName":"Hörbi 200 5G-Power","product":{"id":5,"description":"Hörbi 200 5G-Power"},"status":{"id":1,"description":"aktiv"},"charges":[{"amount":7.49,"currency":{"id":1,"description":"EUR"},"chargeType":{"id":147,"description":"Renewal Charge"}}]}]
        """
        let contracts = try JSONDecoder().decode([Contract].self, from: Data(json.utf8))
        let active = SnapshotMapper.activeContract(from: contracts)
        XCTAssertEqual(active?.contractId, "B")
        XCTAssertEqual(SnapshotMapper.price(for: active), "7,49 €")
        XCTAssertEqual(Fmt.msisdn(active?.msisdn), "+43 699 12345678")
    }

    func testQuotaSymbolsExist() {
        for type in ["12", "13", "11", "10", "unknown"] {
            let quota = QuotaDisplay(id: type, type: type, name: "x", unit: "GB", total: 1, available: 1, used: 0, isUnlimited: false, endDate: nil)
            XCTAssertNotNil(UIImage(systemName: quota.symbolName), "missing SF Symbol \(quota.symbolName)")
        }
    }

    func testSpendingLimitParsing() {
        XCTAssertNil(HoerbiAPI.parseSpendingLimit(Data("[]".utf8)))
        XCTAssertEqual(HoerbiAPI.parseSpendingLimit(Data(#"[{"limit":50,"currency":"EUR"}]"#.utf8)), "50,00 €")
    }
}

final class HoerbiRenderTests: XCTestCase {
    @MainActor
    private func snapshot<V: View>(_ view: V, size: CGSize, name: String, dark: Bool = false, largeText: Bool = false) throws {
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.windowScene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        let host = UIHostingController(rootView: view)
        if largeText {
            host.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraLarge
        }
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = window.bounds
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let png = try XCTUnwrap(image.pngData())
        try png.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("render_\(name).png"))
        window.isHidden = true
    }

    @MainActor
    func testRenderScreens() throws {
        let phone = CGSize(width: 393, height: 852)
        let login = NavigationStack { LoginView().environmentObject(AppModel()) }
        try snapshot(login, size: phone, name: "login")

        let model = AppModel()
        model.snapshot = .placeholder
        model.isSignedIn = true
        let dashboard = NavigationStack { DashboardView().environmentObject(model) }
        try snapshot(dashboard, size: phone, name: "dashboard")
        try snapshot(dashboard, size: CGSize(width: 393, height: 1300), name: "dashboard_tall")
        try snapshot(dashboard, size: CGSize(width: 393, height: 1300), name: "dashboard_dark", dark: true)
        try snapshot(dashboard, size: CGSize(width: 393, height: 1300), name: "dashboard_large_text", largeText: true)
        try snapshot(login, size: phone, name: "login_dark", dark: true)

        // Widget views render with ImageRenderer; 16 pt padding mimics the system content margins.
        let entry = HoerbiEntry(date: Date(), snapshot: .placeholder, failed: false)
        let failedEntry = HoerbiEntry(date: Date(), snapshot: .placeholder, failed: true)
        let signedOut = HoerbiEntry(date: Date(), snapshot: nil, failed: false)
        let widgets: [(String, CGSize, HoerbiEntry, WidgetFamily, ColorScheme)] = [
            ("widget_small", CGSize(width: 158, height: 158), entry, .systemSmall, .light),
            ("widget_medium", CGSize(width: 338, height: 158), entry, .systemMedium, .light),
            ("widget_small_dark", CGSize(width: 158, height: 158), entry, .systemSmall, .dark),
            ("widget_medium_dark", CGSize(width: 338, height: 158), entry, .systemMedium, .dark),
            ("widget_offline", CGSize(width: 158, height: 158), failedEntry, .systemSmall, .light),
            ("widget_signed_out", CGSize(width: 158, height: 158), signedOut, .systemSmall, .light),
            ("widget_signed_out_medium", CGSize(width: 338, height: 158), signedOut, .systemMedium, .light),
        ]
        for (name, size, widgetEntry, family, scheme) in widgets {
            let view = HoerbiWidgetEntryView(entry: widgetEntry, familyOverride: family)
                .padding(16)
                .frame(width: size.width, height: size.height)
                .background(Color(uiColor: .secondarySystemBackground))
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.proposedSize = ProposedViewSize(width: size.width, height: size.height)
            renderer.scale = 3
            let image = try XCTUnwrap(renderer.uiImage)
            let png = try XCTUnwrap(image.pngData())
            try png.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("render_\(name).png"))
        }
    }
}
