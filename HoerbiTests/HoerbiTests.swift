import XCTest
import SwiftUI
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

    func testSpendingLimitParsing() {
        XCTAssertNil(HoerbiAPI.parseSpendingLimit(Data("[]".utf8)))
        XCTAssertEqual(HoerbiAPI.parseSpendingLimit(Data(#"[{"limit":50,"currency":"EUR"}]"#.utf8)), "50,00 €")
    }
}

final class HoerbiRenderTests: XCTestCase {
    @MainActor
    func testRenderScreens() throws {
        let size = CGSize(width: 393, height: 852)
        let login = LoginView().environmentObject(AppModel())
            .frame(width: size.width, height: size.height).background(Color(.systemBackground))
        let model = AppModel()
        model.snapshot = .placeholder
        model.isSignedIn = true
        let dashboard = DashboardContent().environmentObject(model)
            .frame(width: size.width, height: size.height).background(Color(.systemGroupedBackground))
        let entry = HoerbiEntry(date: Date(), snapshot: .placeholder, failed: false)
        let small = HoerbiWidgetEntryView(entry: entry, familyOverride: .systemSmall)
            .frame(width: 170, height: 170).background(Color(.systemBackground))
        let medium = HoerbiWidgetEntryView(entry: entry, familyOverride: .systemMedium)
            .frame(width: 360, height: 170).background(Color(.systemBackground))
        let failedEntry = HoerbiEntry(date: Date(), snapshot: .placeholder, failed: true)
        let smallOffline = HoerbiWidgetEntryView(entry: failedEntry, familyOverride: .systemSmall)
            .frame(width: 170, height: 170).background(Color(.systemBackground))
        for (name, view) in [("login", AnyView(login)), ("dashboard", AnyView(dashboard)),
                             ("widget_small", AnyView(small)), ("widget_medium", AnyView(medium)),
                             ("widget_offline", AnyView(smallOffline))] {
            let renderer = ImageRenderer(content: view)
            renderer.proposedSize = ProposedViewSize(width: size.width, height: size.height)
            renderer.scale = 2
            let image = try XCTUnwrap(renderer.uiImage)
            let png = try XCTUnwrap(image.pngData())
            if let dir = ProcessInfo.processInfo.environment["HOERBI_RENDER_DIR"] {
                try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("render_\(name).png"))
            }
        }
    }
}
