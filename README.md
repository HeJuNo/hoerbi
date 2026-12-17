# Hörbi

Inoffizieller iOS-Client + Home-Screen-Widget für die Hörbi-App (Drei Österreich Prepaid) mit Verbrauchsübersicht:

* Tarif, Rufnummer, Status, Preis
* Kontingente (Daten, Minuten/SMS) aus `/ocs/contract/{contractId}/quotasSummary`
* Guthaben aus `/ocs/contract/{contractId}/monetaryBalances`
* Kostenlimit aus `/customers/v2/service/{contractId}/spendingLimitData` (falls vorhanden)
* Widget (klein/mittel) mit Verbrauch und Guthaben

## Anmeldung

OAuth 2.0 Authorization Code + PKCE gegen `https://auth.hoerbi.at/auth-server-v2` (Client `hoerbi-app`, Redirect `at.hoerbi://auth/callback`), wie in der offiziellen App (`useAuthV2`). Die Anmeldeseite öffnet sich über `ASWebAuthenticationSession`, danach werden Access-/Refresh-Token gespeichert und automatisch erneuert.

## Aufbau

* `Shared/` – Modelle, API-Client (PKCE, Token-Refresh, Endpunkte), App-Group-Speicher
* `Hoerbi/` – App (SwiftUI: Login, Dashboard)
* `HoerbiWidget/` – WidgetKit-Extension
* `HoerbiTests/` – Unit-Tests (PKCE-Vektor, Mapping, Formatierung)
* `fastlane/`, `.github/workflows/` – Build + TestFlight über GitHub Actions (siehe [fastlane/testflight.md](fastlane/testflight.md))

## Tests

```bash
xcodegen generate
xcodebuild -project Hoerbi.xcodeproj -scheme Hoerbi \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' \
  DEVELOPMENT_TEAM=LOCALTEAM CODE_SIGN_IDENTITY="-" test
```
