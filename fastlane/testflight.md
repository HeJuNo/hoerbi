# TestFlight mit GitHub Actions + Fastlane

Diese Anleitung orientiert sich an der „Browser Build“-Methode von LoopFollow: Der Build und der Upload zu TestFlight laufen auf GitHub Actions, du brauchst keinen Mac dafür.

## Voraussetzungen

* GitHub-Konto
* Kostenpflichtiges Apple Developer Programm (Team-ID = `TEAMID`)
* Xcode ist auf dem Runner (`xcode-27`) vorinstalliert

## 1. Sechs GitHub-Secrets anlegen

Repository → **Settings → Secrets and variables → Actions → New repository secret**:

| Secret | Inhalt |
|---|---|
| `TEAMID` | Team-ID aus dem Apple Developer Account (oben rechts) |
| `FASTLANE_KEY_ID` | Key-ID des App Store Connect API Keys |
| `FASTLANE_ISSUER_ID` | Issuer-ID des App Store Connect API Keys |
| `FASTLANE_KEY` | Kompletter Inhalt der `.p8`-Datei (inkl. `BEGIN/END PRIVATE KEY`) |
| `GH_PAT` | GitHub Personal Access Token mit den Scopes `repo` und `workflow` |
| `MATCH_PASSWORD` | Frei gewähltes Passwort, mit dem `fastlane match` Zertifikate und Profile in `Match-Secrets` verschlüsselt |

API Key anlegen: [App Store Connect → Integrations](https://appstoreconnect.apple.com/access/integrations/api) → **App Store Connect API → +** → Rolle **Admin** → Name z. B. „FastLane API Key“.

`GH_PAT` anlegen: [GitHub → Settings → Developer settings → Personal access tokens](https://github.com/settings/tokens/new) → Scope `workflow` (enthält `repo`), Ablauf „No expiration“.

## 2. Match-Secrets-Repository anlegen

Ein leeres **privates** GitHub-Repository `<dein-GitHub-Name>/Match-Secrets` anlegen. `fastlane match` legt dort Zertifikate und Provisioning Profiles ab (verschlüsselt mit `MATCH_PASSWORD`).

## 3. Workflows ausführen

Reihenfolge im Tab **Actions**:

1. **1. Add Identifiers** – legt die App-IDs `com.<TEAMID>.Hoerbi` und `com.<TEAMID>.Hoerbi.widget` mit der Capability „App Groups“ an.
2. **App Group anlegen und zuordnen (einmalig, manuell)** – Apple bietet dafür keine API:
   a. [Identifiers](https://developer.apple.com/account/resources/identifiers/list) öffnen, rechts oben den Filter von **App IDs** auf **App Groups** stellen und auf **+** klicken. Beschreibung z. B. `Hoerbi` und Identifier `group.com.<TEAMID>.Hoerbi` eingeben → **Continue → Register**.
   b. Filter wieder auf **App IDs** stellen → `com.<TEAMID>.Hoerbi` öffnen → **App Groups → Configure** → die angelegte Gruppe anhaken → **Save**. Dasselbe für `com.<TEAMID>.Hoerbi.widget` mit derselben App Group wiederholen. Ohne diesen Schritt schlägt der Build mit `Provisioning profile ... doesn't support the group.com.<TEAMID>.Hoerbi App Group` fehl.
3. **App in App Store Connect anlegen** (einmalig, manuell): [My Apps](https://appstoreconnect.apple.com/apps) → **+ → New App** → Plattform iOS, Name z. B. „Hörbi Status“, Sprache Deutsch, Bundle ID `com.<TEAMID>.Hoerbi`, SKU beliebig.
4. **2. Create Certificates** – erzeugt Verteilzertifikat und Provisioning Profiles über `fastlane match`. Nach dem Zuordnen der App Group (Schritt 2) die Option **nuke** aktivieren, damit die Profile mit der App Group neu erstellt werden.
5. **3. Build Hoerbi** – baut die App, lädt das IPA hoch und lädt es zu TestFlight hoch. Startet wöchentlich automatisch (Builds in TestFlight verfallen nach 90 Tagen) oder jederzeit über **Run workflow**.

## 4. TestFlight installieren

App Store Connect → deine App → **TestFlight** → interne Testgruppe → deine Apple-ID als Tester hinzufügen. Danach die TestFlight-App auf dem iPhone öffnen und „Hörbi“ installieren.

## Anpassungen

In `HoerbiDisplayNameConfig.xcconfig`:

* `display_name` – Name auf dem Home-Bildschirm (Standard: `Hörbi`)
* `app_suffix` – Suffix für Bundle-ID und App Group, um eine zweite Instanz parallel zu bauen (Standard: leer)

Die App Group heißt `group.com.<TEAMID>.Hoerbi<app_suffix>` (wird in `Config.xcconfig` aus `DEVELOPMENT_TEAM` und `app_suffix` gebildet).

## Lokal bauen (Simulator)

```bash
xcodegen generate
xcodebuild -project Hoerbi.xcodeproj -scheme Hoerbi \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' \
  DEVELOPMENT_TEAM=LOCALTEAM CODE_SIGN_IDENTITY="-" build
```

Für ein echtes Gerät oder einen lokalen Archive-Build die Team-ID in `HoerbiConfigOverride.xcconfig` (nicht eingecheckt) setzen:

```
HOERBI_DEVELOPMENT_TEAM = <DEIN_TEAMID>
```
