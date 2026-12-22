# Installation

English version: [en/Installation.md](en/Installation.md).

Atlas ist eine einzelne Datei, `AtlasServer.exe` (Windows, Win64). Sie spricht LSP über stdio, mit `--mcp` MCP für KI-Agenten und mit `--check` prüft sie ohne Editor. Eine installierte RAD-Studio-Version braucht der Server nur für Compiler-Meldungen (`compiler.onSave`); die passende Version liest er aus der `.dproj`.

## Sprache

Atlas folgt der Sprache der IDE (#1458): Mit englischer Delphi-IDE sind Befunde, Glühbirne, Hover, Vorschauen und die Beschreibungen der Einstellungen englisch, mit deutscher IDE bleibt alles deutsch. Die Einstellung `language` (`""` = wie die IDE, `"de"`, `"en"`) legt die Sprache fest. Ohne IDE nimmt `AtlasServer --check` die Option `--locale de|en`; ohne `--locale` gilt `language` aus `%APPDATA%\Atlas\settings.json`, sonst Englisch.

## Server besorgen

- **Release:** `AtlasServer.exe` aus dem neuesten [GitHub-Release](https://github.com/xKnockOut/Atlas-IDE-Expert/releases) laden und in einen Ordner im `PATH` legen.
- **Selbst bauen:** `Atlas.groupproj` in RAD Studio öffnen und Win64 bauen; die EXE liegt unter `Output\Win64\<Config>\Bin\`.

## RAD Studio (Release-Paket)

Das Plugin `Atlas.IDE.Base` bindet den Server in die IDE ein: [RAD-Studio.md](RAD-Studio.md).

Für das IDE-Plugin (#495) enthält jedes Release `atlas-ide-expert-<Version>.zip`:

```
AtlasServer.exe         Server (Win64)
AtlasUpdate.exe         Installation und Updates (#1519): „AtlasUpdate install“ bindet das Paket in eine IDE ein
AtlasServer.map         Map-Datei: Stacktraces im Server-Log mit Unit, Routine und Zeile
Win32\Atlas.IDE.Base370.bpl   Kern des Plugins für die klassische IDE
Win64\Atlas.IDE.Base370.bpl   Kern des Plugins für die 64-Bit-IDE
Win32\Atlas.IDE.<Modul>370.bpl, Win64\…   ab 2.0 je Modul eine BPL (#1456): Editor, Debugger, Designer, Rules, Tests,
                        Bookmarks, Analysis, Search, Build, BuildPipeline, Tracker, Welcome,
                        VersionControl, Assistants, Help
Win32\Atlas.IDE.*370.map, Win64\…   Map-Dateien jeder Plugin-BPL für Stacktraces im atlas.log
LICENSE, THIRD-PARTY-NOTICES.md
EULA.txt                Lizenzvereinbarung
whatsnew.json           Neuerungen je Version für die Karte „Neu in Atlas“ (#756)
Beispiele\              Beispieldateien zu „Ausprobieren“ auf dieser Karte und auf „Atlas entdecken“
tips.json               Tipps für die Karte „Atlas entdecken“ und die Tastenkürzel-Tipps (#757)
Tipps\                  Bilder (PNG) zu diesen Tipps
Doku\                   Doku als HTML für „Atlas-Doku“ auf der Willkommensseite (#766)
Vorlagen\               Vorlagen für atlas.json („Projekt für Atlas einrichten“ auf der Willkommensseite, #759)
Profile\                Einstellungsprofile „Atlas-Standard“, „Minimal“ und „Alles an“ (#723)
```

Bis 1.1.0 lag dem Paket der Installer `AtlasSetup.exe` bei. Seit 1.2.0 gibt es ihn nicht mehr. Ab 2.0 erledigt `AtlasUpdate.exe install` die Schritte unten im Konsolendialog (#1519): IDE und Profil wählen (auch eigene Profile aus `bds -r` und die 64-Bit-IDE), Zielordner (Vorschlag `%LOCALAPPDATA%\Programs\Atlas`, ohne Adminrechte), Module; ohne passende BPLs im Paket (Delphi 12) baut es das Plugin aus dem Quelltext des Releases (braucht MSBuild der Delphi-Installation), aber nur nach einem ausdrücklichen „j“: Die gebauten Packages sind nicht an den Herausgeber gebunden (`--allow-source yes` fragt nicht). Von Hand geht es weiter so:

1. Delphi schließen und das ZIP in einen festen Ordner entpacken, z. B. `%LOCALAPPDATA%\Programs\Atlas` (dort lag auch die Installation des früheren Installers). Die Ordnerstruktur beibehalten: Das Plugin sucht den Server und die Daten (`whatsnew.json`, `tips.json`, `Vorlagen` …) neben der BPL und eine Ebene darüber.
2. Delphi starten, *Komponente › Packages installieren › Hinzufügen* und `Win32\Atlas.IDE.Base370.bpl` wählen (Delphi 12: `…290.bpl`, sofern im Paket; 64-Bit-IDE ab Delphi 12.3: `Win64\…`). Ab 2.0 danach jedes Modul-Package aus demselben Ordner hinzufügen (`Atlas.IDE.Debugger370.bpl` …): erst den Kern (er enthält auch die Verträge zwischen den Modulen), dann die Module; beim Deinstallieren umgekehrt. Ein Modul lädt den Kern mit, findet ihn aber nur, wenn er schon geladen ist oder auf dem PATH liegt (Entscheidung 1: Ablage im Bpl-Ordner von RAD Studio).
3. Delphi einmal neu starten: Atlas schaltet Help Insight und die Strukturhervorhebung der IDE ab, die IDE liest diese Schalter nur beim Start.

**Deinstallieren:** *Komponente › Packages installieren*, „Atlas IDE Expert“ wählen und „Entfernen“, danach den Ordner löschen. Einstellungen (`HKCU\Software\Atlas`, `%APPDATA%\Atlas`), Index und Protokolle (`%LOCALAPPDATA%\Atlas`) und eigene Snippets (`%APPDATA%\Atlas\Snippets`) bleiben und lassen sich von Hand löschen. Eine Installation mit dem früheren Installer entfernt weiterhin der Eintrag „Atlas IDE Expert“ unter *Einstellungen › Apps › Installierte Apps*.

**Aktualisieren:** Delphi schließen, das ZIP der neuen Version über den alten Ordner entpacken (die Ordner `Beispiele`, `Tipps`, `Doku`, `Vorlagen` und `Profile` vorher löschen) und Delphi starten. Ändert sich die Package-Version im Namen der BPL nicht, bleibt die Registrierung gültig. Einstellungen, Favoriten, `.atlas`-Dateien der Projekte und Snippets bleiben unberührt. Ändert sich das Format des Index, verwirft der Server den alten Cache und baut ihn neu auf (#492).

**Einstellungen übertragen (#723):** *Tools › Optionen › Atlas* und die Befehlspalette (*Atlas.SettingsExport*, *Atlas.SettingsImport*, *Atlas.SettingsProfile*, *Atlas.SettingsReset*) exportieren, importieren und setzen die persönlichen Einstellungen des Plugins je Bereich zurück, siehe [Einstellungen.md](Einstellungen.md#bereiche-für-export-import-und-zurücksetzen). Die Kommandozeile `AtlasSetup /exportSettings …` gibt es mit dem Installer nicht mehr.

**Updates:** Nach Zustimmung beim ersten Start prüft das Plugin höchstens alle zwölf Stunden, ob eine neue Version vorliegt, und meldet sie in der Meldungsansicht ([RAD-Studio.md](RAD-Studio.md)). Ab 2.0 installiert es sie auf Wunsch selbst (#1519): „Jetzt aktualisieren“ lädt und prüft das Update im Hintergrund, beim Schließen der IDE spielt ein Konsolenfenster es ein, beim nächsten Start meldet Atlas das Ergebnis. Das klappt nur, wenn der Atlas-Ordner beschreibbar ist (nicht unter `C:\Program Files`); sonst bleibt alles unverändert. Über GetIt installiert kommen Updates über GetIt.

**Echtheit der Updates:** Jedes Release legt neben die Versionsdatei `atlas-version.json` eine Signatur `atlas-version.json.sig`, erzeugt mit einem eigenen Schlüssel des Herausgebers (ECDSA P-256, kein gekauftes Zertifikat nötig). AtlasUpdate prüft sie gegen die eingebauten öffentlichen Schlüssel, bevor es irgendetwas lädt, auch vor dem Bau aus dem Quelltext. Eine falsche oder veränderte Signatur bricht das Update ab („Versionsdatei nicht vom Herausgeber signiert oder verändert“). Fehlt die Signatur (Releases vor 2.3), spielt Atlas das Update vorerst noch ein und weist darauf hin; eine spätere Version verlangt sie. Ob die EXE und BPLs zusätzlich ein Code-Signing-Zertifikat tragen, steht in den Release-Notizen.

### Ohne Plugin: Code Insight-Manager (Kurzanleitung)

Wer nur den Server ohne Plugin nutzen will, trägt ihn im eingebauten LSP-Client der IDE ein (#175, ausführlich in [RAD-Studio.md](RAD-Studio.md#eingebauter-lsp-client)):

1. *Tools › Optionen › Editor › Sprache › Code Insight › Code Insight-Manager › Neu*: Name `Atlas`, ausführbare Datei `AtlasServer.exe`, Timeout `15000`, InitializationOptions `{}`, Sprache beliebig.
2. IDE schließen und unter `HKCU\Software\Embarcadero\BDS\<Version>\LSP\UserDefined\Atlas` den Wert `LanguageId` auf `Delphi` setzen.
3. IDE starten und im Code Insight-Manager für Delphi „Atlas“ wählen.

Dann laufen Syntaxfehler, Hover (als Klartext), Gliederung und Vervollständigung über Atlas. Häufige Serverstarts im Log sind normal: Die IDE startet ihren Server je IDE und bei jedem Projektwechsel neu und beendet ihn hart; der nächste Start meldet das im Log.

## Claude Code

Als MCP-Server (Index-Werkzeuge für den Agenten):

```
claude mcp add atlas -- AtlasServer.exe --mcp --root C:\Projekte\App
```

Mit Diagnosen und Navigation als Plugin: [Editors/ClaudeCode/README.md](../Editors/ClaudeCode/README.md). Werkzeuge: [MCP.md](MCP.md).

## Ohne Editor (CI)

```
AtlasServer.exe --check App.dproj --format sarif --output befunde.sarif
```

In GitHub Actions lädt die Action `setup-atlas` die passende `AtlasServer.exe` aus dem Release, prüft ihre Prüfsumme (`AtlasServer.exe.sha256`, ab 2.3.0) und legt sie in den `PATH` (nur Windows-Runner, #1431):

```yaml
- id: atlas
  uses: xKnockOut/Atlas-IDE-Expert/.github/actions/setup-atlas@v2.6.0
  with:
    version: latest      # oder ein Tag ab v2.6.0 (--format github); cache: true (Vorgabe) behält EXE und Index-Caches
- run: AtlasServer.exe --check App.dproj --format github --index-cache "${{ steps.atlas.outputs.index-cache }}"
```

Die Action `atlas-review` (#107) legt im Pull Request neue Befunde als Review-Kommentare an die geänderten Zeilen: Sie prüft mit `--changed origin/<Zielbranch> --changed-lines`, nimmt aus dem SARIF nur Treffer, die nicht in der Baseline stehen, und kommentiert nur Zeilen, die im Diff stehen. Schon gesetzte Kommentare kommen bei weiteren Pushes nicht doppelt; `max-comments` (Vorgabe 50) begrenzt die Zahl, die Zusammenfassung im Job zählt alle neuen Befunde. `fail-on` (`error`, `warning`, `never`) entscheidet über das Ergebnis des Schritts. Die Kommentare kommen über die REST-API (Pull-Request-Reviews) und nicht über Code Scanning: `upload-sarif` braucht bei privaten Repos GitHub Advanced Security. Ohne Schreibrecht (Pull Request aus einem Fork) gibt es nur eine Warnung und die Zusammenfassung. Beim Checkout gehört `ref` auf den Head des Pull Requests: Die Vorgabe ist der Merge-Commit, und dessen Zeilennummern passen nicht zum Diff, sobald der Zielbranch in derselben Datei weiter ist; die Action warnt dann. Vollständiges Beispiel: [github-action-review.yml](Beispiele/github-action-review.yml).

```yaml
permissions:
  contents: read
  pull-requests: write
steps:
  - uses: actions/checkout@v4
    with:
      ref: ${{ github.event.pull_request.head.sha }}  # Zeilennummern des Diffs, nicht des Merge-Commits
      fetch-depth: 0     # Merge-Base für --changed
  - uses: xKnockOut/Atlas-IDE-Expert/.github/actions/setup-atlas@v2.6.0
  - uses: xKnockOut/Atlas-IDE-Expert/.github/actions/atlas-review@v2.6.0
    with:
      target: App.dproj  # baseline, fail-on, max-comments, index-cache, args optional
```

Weitere Optionen stehen in der [README](../README_DE.md).

## Weiter

- [Konfiguration.md](Konfiguration.md): alle Schlüssel von `atlas.json`
- [Regeln.md](Regeln.md): alle Prüfregeln mit Beispielen und Unterdrückung per `// lsp-ignore: <regel>`
