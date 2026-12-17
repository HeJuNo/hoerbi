import SwiftUI
import UIKit
import WidgetKit
import AuthenticationServices

extension Color {
    static let horbiPurple = Color(red: 80 / 255, green: 53 / 255, blue: 149 / 255)
}

@main
struct HoerbiApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if model.isSignedIn {
                    DashboardView()
                } else {
                    LoginView()
                }
            }
            .environmentObject(model)
            .task { await model.onLaunch() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active && model.isSignedIn {
                    Task { await model.refresh() }
                }
            }
        }
    }
}

final class AuthPresenter: NSObject, ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var isSignedIn = false
    @Published var snapshot: UsageSnapshot?
    @Published var isLoading = false
    @Published var isSigningIn = false
    @Published var errorMessage: String?

    private var authSession: ASWebAuthenticationSession?
    private let presenter = AuthPresenter()

    func onLaunch() async {
        isSignedIn = SharedStore.loadTokens() != nil
        snapshot = SharedStore.loadSnapshot()
        if isSignedIn {
            await refresh()
        }
    }

    func signIn() {
        guard !isSigningIn else { return }
        errorMessage = nil
        isSigningIn = true
        let pkce = HoerbiAPI.makePKCE()
        let url = HoerbiAPI.authorizeURL(challenge: pkce.challenge)

        let session = ASWebAuthenticationSession(url: url, callbackURLScheme: HoerbiAPI.callbackScheme) { [weak self] callbackURL, error in
            Task { @MainActor in
                guard let self else { return }
                self.isSigningIn = false
                if let error {
                    let ns = error as NSError
                    let canceled = ns.domain == ASWebAuthenticationSessionError.errorDomain
                        && ns.code == ASWebAuthenticationSessionError.Code.canceledLogin.rawValue
                    if !canceled { self.errorMessage = error.localizedDescription }
                    return
                }
                guard let callbackURL,
                      let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
                        .queryItems?.first(where: { $0.name == "code" })?.value else {
                    self.errorMessage = "Anmeldung fehlgeschlagen."
                    return
                }
                await self.finishSignIn(code: code, verifier: pkce.verifier)
            }
        }
        session.presentationContextProvider = presenter
        session.prefersEphemeralWebBrowserSession = false
        authSession = session
        session.start()
    }

    private func finishSignIn(code: String, verifier: String) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let tokens = try await HoerbiAPI.exchangeCode(code, verifier: verifier)
            SharedStore.saveTokens(tokens)
            isSignedIn = true
            try await loadAndStore(tokens: tokens)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refresh() async {
        guard !isLoading, let tokens = SharedStore.loadTokens() else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            try await loadAndStore(tokens: tokens)
        } catch APIError.sessionExpired {
            signOut()
            errorMessage = APIError.sessionExpired.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadAndStore(tokens: OAuthTokens) async throws {
        let (fresh, updatedTokens) = try await HoerbiAPI.fetchSnapshot(tokens: tokens)
        SharedStore.saveTokens(updatedTokens)
        SharedStore.saveSnapshot(fresh)
        snapshot = fresh
        WidgetCenter.shared.reloadAllTimelines()
    }

    func signOut() {
        SharedStore.clear()
        snapshot = nil
        isSignedIn = false
        WidgetCenter.shared.reloadAllTimelines()
    }
}
