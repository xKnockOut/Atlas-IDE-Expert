# Architektur von Atlas IDE Expert

Gebaut wird mit dem Kommandozeilen-Compiler oder ohne ihn über `Tools/Build-Ide.ps1` (eigene Bau-IDE im
Registry-Profil `AtlasBuild` mit fester Plugin-Kopie über `-Setup`) bzw. das MCP-Werkzeug `build_project` einer
laufenden RAD Studio mit Atlas; welches Projekt für welche Plattform übersetzt und getestet wird, steht in der Projektgruppe
`Atlas.groupproj` und in `Tools/Build-Test.ps1` (Projektgruppe für Win64, mit `-Win32` zusätzlich die Plugin-BPL für die klassische IDE).
Schichten, Threading-Modell, Symbolindex und Cache-Format stehen in den gleichnamigen Abschnitten unten.

Der Schnitt folgt Rollen (Framework-Package, Host, Hosted-Feature; innerhalb eines Features Contract, Internals, Providers, Adapters, Composition, Hosting). Alle Regeln, die daraus für dieses Projekt gelten, stehen in diesem Dokument; `Tools/Check-PackageDependencies.ps1` prüft sie. Welche Bibliotheken an eine bestimmte Art von Host gebunden sind, steht in [bibliotheken.md](bibliotheken.md).

## Ausgabeartefakte

| Projekt | Art | Darf verwenden | Darf nicht verwenden |
|---|---|---|---|
| `Atlas.Text` | Framework-Package, zusätzlich als Quelltext im Plugin | nur RTL (`System.*`) | Windows, VCL, FMX, alle anderen Atlas-Artefakte |
| `Atlas.WinBase` | Framework-Package, zusätzlich als Quelltext im Plugin; Gegenstück zu `Atlas.Text` für Code mit Windows-API, den Server und Plugin gleich brauchen (Prozessstart mit Handle-Liste, Job für ganze Prozessbäume, Lesen mit geteiltem Löschen) | RTL, `Winapi.*`, `System.Win.*`, `Atlas.Text` | VCL, FMX, `Atlas.Common`, `Atlas.Windows`, alles aus dem Plugin |
| `Atlas.Common` | Framework-Package mit Framework-Features; der Fachcode des Servers liegt in den Hosted-Features der Anwendung (`Application/Source/Features`) | plattformunabhängige RTL (`System.*`), `Atlas.Text` | Windows (`Winapi.*`, `System.Win.*`), VCL, FMX, `Atlas.Windows` |
| `Atlas.Windows` | Framework-Package | RTL, `Winapi.*`, `System.Win.*`, `Atlas.Common`, `Atlas.WinBase` | VCL, FMX |
| `Atlas.Linux` | Framework-Package nur als Quelltext für den Linux-Bau des Servers mit Free Pascal (#1109); kein `.dpk` | RTL, FPC-Units für Linux (`BaseUnix`, `Process`, `Pipes`), `Atlas.Common` | Windows, VCL, FMX, `Atlas.Windows` |
| `Atlas.Plugin` | Framework-Package des Plugins ohne host-spezifisches Framework, nur als Quelltext in `Atlas.IDE.Base` (`contains … in '..\Atlas.Plugin\…'`); kein `.dpk`. Heute: Farben und Palette (`Style`), Sicherung, Hauptthread-Warteschlange, Arbeiter, Fristen, Zeitlimits, Hintergrundaufträge, Diagnosepaket und Fehlerbericht (`Diagnostics`), Statusregister und Statuszeilen (`Status`), Benachrichtigungszentrale und Meldungsziel (`Notifications`), Rückrufe, die gesetzt sein können (`Calls`), Sprache und gemeinsame Oberflächentexte (`Localization`), Version (`Product`), Textstellen und Wortgrenzen im Editor (`Editor`), Dateien mit Kodierung, Datendateien und Ordnerbeobachtung (`Files`), atlas.json gezielt ändern, Einstellungsschema, Schichten, Katalog und Teamdatei (`Settings`), LSP-Client, Rahmen, Textänderungen und Arbeitsbereichsänderungen (`Lsp`) sowie Projektmodell, Zuordnung je Projekt und Pfadprüfung (`Projects`) | RTL, `Winapi.*`, `Atlas.Text`, `Atlas.WinBase` | VCL, FMX, Open Tools API, `Atlas.Common`, `Atlas.Windows`, `Atlas.IDE.*`, `Atlas.Vcl.*`, `Atlas.ToolsApi.*` |
| `Atlas.Vcl` | Framework-Package des Plugins, das VCL kapselt, nur als Quelltext in `Atlas.IDE.Base` (`contains … in '..\Atlas.Vcl\…'`); kein `.dpk`. Steuerelemente (`Controls`: Liste, Listenansicht, umbrechende Beschriftung, Menüeinträge, Fensterprozedur-Haken, Vorfahr der Editorleisten `TAtlasEditorBar`), `TAtlasDialog` und Frames (`Forms`), Thema und Skalierung (`Theme`), Atlas-Symbol (`Images`), Popup-Fenster und Tooltips (`Popup`), Bausteine der Optionsseiten (`Options`) | RTL, `Winapi.*`, VCL, `Atlas.Text`, `Atlas.WinBase`, `Atlas.Plugin` | FMX, Open Tools API, `Atlas.Common`, `Atlas.Windows`, `Atlas.IDE.*`, `Atlas.ToolsApi.*` |
| `Atlas.ToolsApi` | Framework-Package des Plugins, das die Open Tools API kapselt, nur als Quelltext in `Atlas.IDE.Base` (`contains … in '..\\Atlas.ToolsApi\\…'`); kein `.dpk`. Editorpuffer, Caret, Codeansicht, Neuzeichnen (`TAtlasIdeEditorRefresh`), Reiter und Editorfenster samt Schließlogik (`Editor`), Leisten im Editorfenster (`EditorBars`: `TAtlasEditorBarHost`, Platz und Reihenfolge), Andockfenster (`Windows`: `TAtlasIdeDockWindow`), Stil und Atlas-Symbol der IDE (`Theme`), Dateien der IDE und offene Dateien (`Files`), Spalten im Gutter (`Gutter`), Tastatur-Haken (`Keys`), Aktionen der IDE (`Commands`), Debugger- und Designer-Dienst (`Debugger`, `Designer`) | RTL, `Winapi.*`, VCL, Open Tools API (`designide`), `Atlas.Text`, `Atlas.WinBase`, `Atlas.Plugin`, `Atlas.Vcl` | FMX, `Atlas.Common`, `Atlas.Windows`, `Atlas.IDE.*` |
| `Atlas.VersionControl` | Framework-Package der Versionsverwaltung (#571), nur als Quelltext in `Atlas.IDE.Base` (`contains … in '..\Atlas.VersionControl\…'`) und in `AtlasServer`; kein `.dpk`. Schnittstelle `IAtlasVersionControl`, Git und SVN mit ihren Parsern, Erkennung der Arbeitskopie, leere Umsetzung, Prozessläufer, Werkzeugsuche, Serverzugang, Branches und Externals, Arbeitskopien, Wechsel und Pull (`Repository`); Dateien, die das Plugin im Git-Verzeichnis für Hook und KI-Assistenten ablegt und der Server liest: Commit-Präfix mit Hook-Skript und begonnenes Issue (`GitDir`, #3092) | RTL, `Winapi.*`, `Atlas.Text`, `Atlas.WinBase` | VCL, FMX, Open Tools API, `Atlas.Common`, `Atlas.Windows`, `Atlas.Plugin.*`, `Atlas.Vcl.*`, `Atlas.ToolsApi.*`, `Atlas.IDE.*` |
| `AtlasServer` | Anwendung (Host) | beide Packages, RTL, Windows, unter Linux `Atlas.Linux` statt `Atlas.Windows` (nur in `Framework.Server`); die Versionsverwaltung des Plugins (`Atlas.VersionControl.*`, #571) als Quelltext, darunter die Formate der Dateien im Git-Verzeichnis (`Atlas.VersionControl.GitDir.*`, #3092); keine Units der Modul-Packages | VCL (Konsolenanwendung) |
| `AtlasUpdate` | Anwendung (Host) für Installation und Updates (#1519); Einstieg und Zusammensetzung in `Application/Source/Shell/Shell.Update*.pas`, Erstinstallation, Vorbereiten und Einspielen im Hosted-Feature `Update` (`Application/Source/Features/Update`), IDE-Liste, Signatur und Verträge der Adapter in `Atlas.Common.Updates.*`, Adapter in `Atlas.Windows.Updates.Adapters.*` | `Atlas.Text`, `Atlas.Common`, `Atlas.Windows`, RTL, Windows | VCL (Konsolenanwendung) |
| `AtlasMonitor` | Anwendung (Host) mit Fenster (#1901): alle laufenden Server aus ihren Statusdateien, Symbol im Infobereich; Reiter „Prüfen“ (#1900) startet je Ziel einen unsichtbaren Kindprozess von AtlasServer in einem Job mit „beim Schließen beenden“ und liest SARIF bzw. Text/HTML zurück; Einstieg in `Application/Source/Shell/Shell.Monitor.pas`, Fenster und ihre Logik im Hosted-Feature `Monitor` (`Application/Source/Features/Monitor`), Serverliste in `Atlas.Common.Monitor.Servers`, Prozesse und System in `Atlas.Windows.Monitor.*` | `Atlas.Text`, `Atlas.Common`, `Atlas.Windows`, RTL, Windows, VCL (nur in der Rolle `Hosting` des Hosted-Features `Monitor`, `Monitor.Hosting.*`) | FMX |
| `Atlas.IDE.Base` | Design-Time-Package für RAD Studio (Win32 und Win64) | RTL, `Winapi.*`, `System.Win.*`, VCL, `vclwinx` (Bildsammlung für das Atlas-Symbol, #751), `designide` (Open Tools API), `Atlas.Text.*`, `Atlas.WinBase.*`, `Atlas.Plugin.*`, `Atlas.Vcl.*`, `Atlas.ToolsApi.*` und `Atlas.VersionControl.*` als Quelltext (`contains … in '..\Atlas.Text\…'`, `'..\Atlas.WinBase\…'`, `'..\Atlas.Plugin\…'`, `'..\Atlas.Vcl\…'`, `'..\Atlas.ToolsApi\…'` bzw. `'..\Atlas.VersionControl\…'`) | `Atlas.Common`, `Atlas.Windows` (eigenständig, damit die IDE nur ein BPL laden muss) |
| `Atlas.Tests` | Testprojekt (DUnitX), läuft ohne Laufzeit-Packages | alles, was getestet wird, außer Units mit Open Tools API | `designide`, jede Unit mit `ToolsAPI`/`DesignIntf`/`DockForm` (`Check-TestCoverage`) |
| `Atlas.Plugin.Tests` | Zweites Testprojekt (DUnitX, #3536) für Units, die `ToolsAPI` einbinden (`Atlas.ToolsApi.*`, Teile von `Atlas.IDE.Tracker` und `Atlas.IDE.Debugger`); Laufzeit-Packages `rtl;vcl;designide`, läuft außerhalb der IDE (`BorlandIDEServices` = nil) mit Fälschungen der Verträge | wie `Atlas.Tests`, dazu `designide` als Laufzeit-Package | – |

Abhängigkeitsrichtung:

```text
AtlasServer ──► Atlas.Windows ──► Atlas.Common ──► Atlas.Text ──► RTL
     │               │                 ▲               ▲
     │               └──► Atlas.WinBase ───────────────┘
     └─────────────────────────────────┘
Atlas.IDE.Base ··► Atlas.ToolsApi ──► Atlas.Vcl ──► Atlas.Plugin ──► Atlas.Text, Atlas.WinBase (Quelltext, kein requires)
Atlas.IDE.Base, AtlasServer ··► Atlas.VersionControl ──► Atlas.Text, Atlas.WinBase (Quelltext)
```

Die Regeln für die Packages prüft `Tools/Check-PackageDependencies.ps1` (uses-, requires- und contains-Klauseln). Das Skript läuft lokal und in der GitHub Action „Package-Abhängigkeiten“. Zu Atlas.Text, Atlas.WinBase, Atlas.Plugin, Atlas.Vcl, Atlas.ToolsApi und Atlas.VersionControl prüft es zusätzlich:

- Das Plugin enthält genau die Units aus `Atlas.Text.dpk` und `Atlas.WinBase.dpk` (sonst W1033) und jede Unit unter `Packages/Atlas.Plugin/Source`, `Packages/Atlas.Vcl/Source`, `Packages/Atlas.ToolsApi/Source` und `Packages/Atlas.VersionControl/Source` (ohne eigenes dpk); außer eigenen Units nur solche aus `..\Atlas.Text\Source`, `..\Atlas.WinBase\Source`, `..\Atlas.Plugin\Source`, `..\Atlas.Vcl\Source`, `..\Atlas.ToolsApi\Source` und `..\Atlas.VersionControl\Source`.
- `Atlas.Tests.dpr`, `Atlas.Plugin.Tests.dpr` und `AtlasServer.dpr` binden alle drei nicht als Quelltext ein; sie linken die DCUs aus `Dcu/Atlas.Text` bzw. `Dcu/Atlas.WinBase`.
- **Zwei Testprojekte (#3536):** `Tests/Atlas.Tests.dpr` übersetzt ohne Laufzeit-Packages, `ToolsAPI` gibt es nur in `designide.dcp`; keine Unit mit `ToolsAPI` darf in seinen Abschluss. Ihre Tests liegen unter `Tests/Plugin` und laufen in `Tests/Atlas.Plugin.Tests.dpr` (Laufzeit-Packages `rtl;vcl;designide`; beim Start müssen die BPLs der IDE auf dem Pfad liegen: `%BDS%\bin64`). Wo Logik sich einfach von `ToolsAPI` trennen lässt, steht sie in einer Unit ohne Open Tools API (`Atlas.Plugin.Editor.BufferText`, Host des Trackers mit Rückruf für den Debugger) und wird in `Atlas.Tests` getestet; die dünne Hülle um die IDE-Dienste prüft `Atlas.Plugin.Tests` ohne IDE (Antworten ohne Dienst, Dateien, Fenster), echte IDE-Dienste bleiben dem Handtest. `Tools/Check-TestCoverage.ps1` prüft beides.
- **Prozessstart:** Kindprozesse startet nur `TAtlasProcessLauncher` (`Atlas.WinBase.Process`). Er vererbt über `PROC_THREAD_ATTRIBUTE_HANDLE_LIST` genau die Standard-Handles des Kindes; Pipes und Dateien legen die Aufrufer nicht vererbbar an. `forbidden-symbol` in `atlas.json` sperrt `CreateProcess` außerhalb dieser Unit.
- **Kopien-Sperre:** Außerhalb von `Packages/Atlas.Text` entsteht keine neue Routine wie `LineBreakOf`, `SplitLines`, `IndentOf`, `IsWordChar`, `IsIdentChar`, `IsUtf8`, `PercentDecode` oder `DecodeEntities`. Ausnahmen (Fassaden mit eigenem Typ, öffentliche Weiterleitungen, SQL-Bezeichner, Block Rules) stehen mit Grund in `$AllowedLocal`; die Liste soll nur schrumpfen.
- **Kopien-Sperre JSON:** JSON-Lesehelfer (`TextOf`, `StringOf`, `NumberOf`, `IntOf`, `FlagOf`, `ObjectOf`, `ArrayOf` usw. mit einem `TJSONObject` und einem Namen) gibt es nur als `TJsonRead` in `Atlas.Text.Json`: nachsichtig, `nil`, fehlender Wert, `null` und falscher Typ geben die Vorgabe, Ganzzahlen auch aus `12.0` und `"12"`. Ausnahmen mit eigenem Verhalten stehen mit Grund in `$AllowedJsonLocal`.

### Fachcode des Servers als Hosted-Features

Nach der Rollenregel enthält ein Framework-Package nur technische Abstraktionen. Der Fachcode des Servers liegt deshalb
als Hosted-Features in der Anwendung: LSP-Methoden in `Lsp`, Prüfregeln in `Rules`, Refactoring- und Schnellbefehle in
`Editing`, MCP-Werkzeuge in `Mcp` (`Application/Source/Features/<Feature>`, Units `Lsp.*`, `Rules.*`, `Editing.*` und
`Mcp.*`, die Werkzeuge des MCP-Modus als `Mcp.Internals.Tools.*`). In `Atlas.Common` bleiben nur Framework-Features, darunter
`Semantics` (Namensauflösung, Datenfluss).

Featurerichtung: `Lsp`, `Rules`, `Editing` und `Mcp` verwenden einander nie, Framework-Features verwenden nie ein
Hosted-Feature, Hosted-Features dürfen `Semantics` und die anderen Framework-Features verwenden. Das prüft die
Rollenregel (`architecture-role-import` mit `hostedFeatures`, `Tools/Check-PackageDependencies.ps1`); eigene
`directions` braucht `architecture-feature-cycle` dafür nicht mehr. Was zwei Hosted-Features teilen, liegt in einem
Framework-Feature (`Pascal`, `Documents`, `Semantics` …) oder als Interface im Contract des anbietenden Features, das
der Host verbindet.

Die Kanten von heute stehen als schrumpfende Liste unter `knownEdges` der Regel `architecture-feature-cycle` in
`atlas.json` (Stand des Umbaus: 0 Kanten, kein Zyklus; die Liste ist leer). Eine neue Kante ist ein Befund, eine abgebaute wird gestrichen.

| Von | Nach | Erlaubt | Stand |
|---|---|---|---|
| `Lsp` | `Rules`, `Editing` | nein | ohne Kante: Die Protokollseiten der Refactorings liegen in Editing (Befehle in `Editing.Adapters.RefactoringCommands`), die Komposition meldet ihre Befehle und Vervollständigungsquellen an; Gemeinsames liegt tiefer (`Semantics.EnumTypes`, `Pascal.TreeCache.TParsedFile`) |
| `Mcp` | `Lsp`, `Editing` | nein | ohne Kante |
| `Rules` | `Editing` | nein | ohne Kante: Korrekturen erreichen Editing nur über den Host-Adapter (`Adapters.Checks.Refactorings`) |
| `Editing`, `Rules` | ein Hosted-Feature weiter oben | nein | schon heute ohne Kante: gemeinsame Wertetypen liegen tiefer (`TTextEdit` in `Documents.Contract`, `TDeclaredTypes` in `Pascal.DeclaredTypes`), Links ins Wiki im Index (`Index.DocWiki`), die Unit-Suche bei den Projekten (`Atlas.Common.Projects.Providers.UnitLookup`) |
| `Lsp`, `Rules`, `Editing`, `Mcp` | `Semantics` | ja | Namensauflösung und Datenfluss sind Framework |
| `Semantics` | `Lsp`, `Rules`, `Editing`, `Mcp` | nein | ohne Kante |

### Keine Zyklen zwischen Features

Features desselben Ausgabeartefakts (`Atlas.Plugin.Lsp`, `Atlas.Plugin.Hover` …) bilden keinen Zyklus. Gezählt wird
jeder uses-Eintrag, interface und implementation, auch auf Contract-Units: Ein Contract, der einen anderen Contract
verwendet, bindet sein Feature ebenso an. Tests, Werkzeuge und Vorlagen zählen nicht.

- `Tools/Check-FeatureCycles.ps1` prüft das ganze Repository, die Regel `architecture-feature-cycle` meldet im Editor
  den uses-Eintrag, der einen Zyklus schließt oder gegen eine Richtung läuft. Beide lesen die Optionen der Regel aus
  `atlas.json` und prüfen die Fallliste `Tests/Data/Architecture/feature-cycles.json`.
- Richtungen stehen unter `directions`: `Präfix: A < B < C` (B und C dürfen A verwenden, nicht umgekehrt) und
  `Präfix: A | B` (keine Kante zwischen A und B).
- Bestehende Zyklen stehen unter `known`, Kanten gegen eine Richtung unter `knownEdges`. Beide Listen schrumpfen
  nur: Ein Eintrag, der nicht mehr genau stimmt, ist ein Fehler und wird gekürzt.
- Zyklus auflösen: die gemeinsamen Typen in das untere Feature verschieben (oft ein Contract), eine Unit in das
  Feature verschieben, zu dem sie gehört, oder die Abhängigkeit über einen Haken umdrehen, den die Komposition setzt.

## Verzeichnisstruktur

```text
Atlas.groupproj          Projektgruppe (Build-Reihenfolge: Text, WinBase, Common, Windows, Anwendung, IDE-Plugin, Tests)
Packages/
  Atlas.Text/
    Atlas.Text.dpk/.dproj
    Source/<Feature>/              Zeilen, Zeichen, Kodierung, URIs, Diff, Fuzzy (auch Editierabstand und Tippfehlersuche), JSONC, Entities, Version, Defines
  Atlas.WinBase/
    Atlas.WinBase.dpk/.dproj
    Source/<Feature>/              Windows-Code für Server und Plugin: Prozessstart mit Handle-Liste
  Atlas.Common/
    Atlas.Common.dpk/.dproj
    Source/<Feature>/              ein Ordner je Framework-Feature, darin optional Rollenordner
  Atlas.Windows/
    Atlas.Windows.dpk/.dproj
    Source/<Feature>/
  Atlas.Linux/
    Source/<Feature>/              Gegenstücke der Windows-Adapter für den Linux-Bau (FPC)
  Atlas.Plugin/
    Source/<Feature>/              Framework-Features des Plugins ohne VCL und Open Tools API (Quelltext in Atlas.IDE.Base)
  Atlas.Vcl/
    Source/<Feature>/              Steuerelemente, Dialoge, Thema, Popups des Plugins (VCL, Quelltext in Atlas.IDE.Base)
  Atlas.ToolsApi/
    Source/<Feature>/              Editor, Leisten, Andockfenster, Dateien der IDE (Open Tools API, Quelltext in Atlas.IDE.Base)
  Atlas.VersionControl/
    Source/<Feature>/              Versionsverwaltung (Git, SVN), Quelltext in Atlas.IDE.Base und AtlasServer
  Atlas.IDE.Base/
    Atlas.IDE.Base.dpk/.dproj
    Source/Foundation/             Host-Rolle Foundation: Verträge zwischen Modulen und zu den Features
    Source/Core/<Bereich>/         Host-Rolle Core: Modul-Registry, Feature-Tabelle, Zugang der Module zum Host
    Source/Adapters/  Source/Shell/   Host-Rollen Adapters und Shell (Komposition, Sitzung)
    Source/Features/<Feature>/     Hosted-Features von Base, darin Rollenordner (z. B. Source/Features/Settings/Hosting)
  Atlas.IDE.<Modul>/
    Atlas.IDE.<Modul>.dpk/.dproj
    Source/Shell/  Source/Adapters/   Host-Rollen: Komposition, Einstellungsabschnitt, Modulklasse
    Source/Features/<Feature>/     Hosted-Features des Moduls, darin Rollenordner
                                   (z. B. Atlas.IDE.Search: Source/Features/Query, Source/Features/UnitSearch)
Application/
  AtlasServer.dpr/.dproj
  Source/
    Core/                          Host-Core: Abläufe ohne Adapter (Kommandozeile, Start, Arbeitsbereich, Linter, MCP-Werkzeuge)
    Adapters/                      Host-Adapters: implementieren Contracts von Framework- und Hosted-Features
    Framework/                     Framework-Features der Anwendung: Plattformdienste des Servers (Framework.Server)
    Features/<Feature>/            Hosted-Features der Anwendung (Replay, Monitor, Update, Rules, Mcp, Editing, Lsp)
    Shell/                         Einstiegspunkte und Komposition (Shell.Composition.*), erzeugt alle Adapter
Setup/                             Daten des Release-Pakets: Tipps, Vorlagen, Profile, Beispiele, tips.json (der Installer AtlasSetup ist seit 1.2.0 entfernt)
Tests/
  Atlas.Tests.dpr/.dproj
  Atlas.Plugin.Tests.dpr/.dproj    zweites Testprojekt für Units mit ToolsAPI (#3536)
  Text/  Common/  Windows/  WinBase/  Application/  (Tests je Ausgabeartefakt)
  <Package>/<Ordner>/              Tests der übrigen Packages im Ordner der geprüften Unit unter Source
                                   (Atlas.IDE.Tracker/Features/Issues/Hosting, Atlas.Plugin/Settings)
  Plugin/                          Tests für Atlas.Plugin.Tests (Units mit ToolsAPI)
  Data/Protocol/                   aufgezeichnete Nachrichtenfolgen für Protokolltests (JSON)
Editors/ClaudeCode/                Plugin für Claude Code (LSP und MCP)
schemas/                           JSON-Schema von atlas.json, Quelle für Doku und Einstellungsdialog
Tools/                             Hilfsskripte; Tools/Linux: Linux-Bau des Servers mit FPC
Output/<Plattform>/<Konfiguration>/ Build-Ausgabe (nicht versioniert): Dcu, Dcp, Bpl, Bin
```

Die Anwendung und das Testprojekt binden die Packages statisch ein: Sie finden die DCUs der Packages in `Output/<Plattform>/<Konfiguration>/Dcu/<Package>`. Deshalb müssen die Packages vor der Anwendung gebaut werden; die Projektgruppe regelt das.

## Benennung

```text
Ausgabeartefakt.Feature.Rolle.Sache
```

- Präfixe der Ausgabeartefakte (Whitelist): `Atlas.Text`, `Atlas.WinBase`, `Atlas.Common`, `Atlas.Windows`, `Atlas.Linux`, `Atlas.Plugin`, `Atlas.Vcl`, `Atlas.ToolsApi`, `Atlas.VersionControl`, `Atlas.IDE.Base` und die Modul-Packages `Atlas.IDE.<Modul>` (Fachcode-Packages); das längste passende Präfix gilt
- `Atlas.Text`-Units heißen `Atlas.Text.<Feature>` (Feature-Wurzel ohne Rolle, z. B. `Atlas.Text.Lines`) oder `Atlas.Text.<Feature>.<Sache>`; sie enthalten reine Funktionen und Records ohne Zustand, ohne `inline` und ohne Standardparameter. `Atlas.Text.<Feature>.Contract` hält Werttypen und Methodenreferenzen, die auch Contracts anderer Packages einbinden; Provider und Adapter gibt es nicht. Ausnahmen sind, was Server und Plugin gleich brauchen: Dateizugriff (`Atlas.Text.Files` und die Dateien, die eine Seite schreibt und die andere liest, etwa `Atlas.Text.Stability.Book` oder `Atlas.Text.McpStatistics`), Ordner und Umgebungsvariablen (`Atlas.Text.AppData`, `TPortablePaths.FromEnvironment`) und die prozessweite Senke für gescheiterte Meldungen (`Atlas.Text.Reporting`)
- Units der Anwendung tragen kein Präfix, z. B. `Shell.Application`
- Units im Wurzelverzeichnis eines Features tragen keinen Rollenbezeichner, z. B. `Atlas.Common.Product.Version`
- Plugin (#406, #3093): Die Units aller Fachcode-Packages, auch von `Atlas.IDE.Base`, heißen nach ihrer Host-Rolle (`<Package>.<Host-Rolle>.*`) oder ihrem Feature (`<Package>.<Feature>.<Rolle>.*`). Jede Unit unter `Packages/<Package>/Source` heißt `<Package>.*`, sonst meldet `Tools/Check-PackageDependencies.ps1` sie; der Ordner ist ihr Package (siehe [Fachcode-Packages des Plugins](#fachcode-packages-des-plugins)).
- Rollenbezeichner sind reserviert: `Contract`, `Providers`, `Adapters`, `Internals`, `Hosting`, `Composition` (Features) sowie `Foundation`, `Core`, `Shell`, `Adapters` (Host)
- `Framework` ist keine Rolle, sondern der Sammelordner der Framework-Features eines Hosts: Units heißen in der Anwendung Framework.<Feature>.<Rolle>.<Sache> (`Framework.Server`), in einem Fachcode-Package <Package>.Framework.<Feature>.<Rolle>.<Sache>. Features eines Framework-Packages tragen das Wort nicht. `Platform` ist der frühere Name und wird genauso eingeordnet; neue Units bekommen ihn nicht mehr

## Importregeln

Framework-Features importieren weder Host noch Hosted-Features, gleich ob sie in einem Framework-Package oder im Ordner `Framework` eines Hosts liegen. Eine Rolle Hosting haben sie nicht. „Fremd“ ist ein anderes Framework-Feature:

| Importierende Rolle | Darf importieren |
|---|---|
| Contract | eigenes Contract, fremdes Contract |
| Internals | eigenes Contract und Internals, fremdes Contract und Root |
| Providers, Adapters, Root | eigenes Contract, Internals und Root, fremdes Contract und Root |
| Composition | eigenes Contract, Providers, Adapters, Root und Composition, fremdes Contract und Root |

Für die Anwendung gelten die Host-Matrix und die Hosted-Feature-Matrix. Hosted-Features importieren sich nie gegenseitig; feature-übergreifende Abläufe orchestriert der Host.

Hosted-Feature-Matrix (zusätzlich darf jede Rolle `Foundation.*` importieren; „fremd“ ist hier ein Framework-Feature):

| Importierende Rolle | Darf importieren |
|---|---|
| Contract | eigenes Contract, fremdes Contract |
| Internals | eigenes Contract und Internals, fremdes Contract und Root |
| Providers, Adapters, Root | eigenes Contract, Internals und Root, fremdes Contract und Root |
| Composition | eigenes Contract, Providers, Adapters, Hosting, Root und Composition, fremdes Contract und Root |
| Hosting | eigenes Contract und Hosting, fremdes Contract und Root |

Host-Matrix (Host-Units ohne Präfix, je Host-Rolle):

| Importierende Host-Rolle | Im Host | Von Framework-Features | Von Hosted-Features |
|---|---|---|---|
| `Foundation.*` | Foundation | Contract | – |
| `Core.*` | Foundation, Core | Contract, Root | – |
| `Shell.*` | alle Host-Rollen | alles außer Internals, auch Sub-Contracts und die übrigen Teile einer Verschachtelung | Contract, Providers, Adapters, Hosting, Composition samt Verschachtelung; weder Root noch Internals |
| `Adapters.*` | Foundation, Core, Adapters | Contract, Root, Sub-Contracts (nur zum Implementieren) | Contract, Root, Sub-Contracts (nur zum Implementieren) |

Der Root eines Hosted-Features enthält nur zweierlei: öffentliche Newables, die ein Host-Adapter für ein anderes Feature erzeugt, und injizierbare Typen mit einem Interface neben sich, die die Composition des Features registriert. Jede andere Klasse des Features liegt in `Internals`; nach außen geht sie nur als Interface aus dem Contract. Was die Shell von einem Feature braucht, bekommt sie über dessen Contract, `Hosting`, `Providers`, `Adapters` oder `Composition`.

Hosted-Features der Anwendung heißen `Feature.Rolle.Sache` ohne Präfix und liegen unter `Application/Source/Features/<Feature>/`; ihr erstes Namenssegment steht in der Liste `hostedFeatures` (`atlas.json`, Regel `architecture-role-import`) und in `$HostedFeatures` von `Tools/Check-PackageDependencies.ps1`. Nach außen importiert ein Hosted-Feature nur `Foundation.*` sowie Contract und Root von Framework-Features (der Contract nur Contracts), nie Core, Adapters oder Shell des Hosts und nie ein anderes Hosted-Feature.

### Fachcode-Packages des Plugins

`Atlas.IDE.Base` und die Modul-Packages (`Atlas.IDE.<Modul>`) sind Fachcode-Packages: Jedes ist ein eigener Host mit Hosted-Features. Ihre Units heißen `<Package>.<Host-Rolle>.*` (`Foundation`, `Core`, `Shell`, `Adapters`), `<Package>.Framework.<Feature>.<Rolle>.*` oder `<Package>.<Feature>.<Rolle>.*`.

- **Host-Rollen** folgen der Host-Matrix oben, bezogen auf das eigene Package: `Atlas.IDE.Base.Core.*` darf `Atlas.IDE.Base.Foundation.*` einbinden, aber nicht `Atlas.IDE.Base.Shell.*`.
- **Hosted-Features** folgen der Hosted-Feature-Matrix: Innerhalb des Features gilt die Feature-Matrix; nach außen nur `Foundation` des eigenen Packages sowie Contract und Root von Framework-Features. Hosted-Features eines Packages importieren sich nie gegenseitig, auch nicht den Contract. `Hosting` importiert nur `Foundation`, eigenes Contract und Hosting sowie Contract und Root von Framework-Features.
- **Modul → Base:** Für ein Modul zählt `Atlas.IDE.Base` zum Host. Die Host-Rollen des Moduls sehen die Host-Rollen von Base nach der Host-Matrix (Shell alle, Core nur `Foundation` und `Core` usw.), die Hosted-Features des Moduls nur `Atlas.IDE.Base.Foundation.*`. Hosted-Features von Base sieht ein Modul nie, auch nicht aus Shell oder Adapters und in keiner Rolle; Verträge zwischen Modulen gehören deshalb nach `Atlas.IDE.Base.Foundation`.
- **Fremde Packages:** Ein Fachcode-Package importiert nie ein anderes Modul-Package, und Base importiert kein Modul.
- **Host-spezifische Bibliotheken:** VCL, Open Tools API und die Designer-Units (`frameworks`, Einstufung in [bibliotheken.md](bibliotheken.md)) binden nur `Hosting`, die Host-Rollen und die Framework-Packages `Atlas.Vcl` und `Atlas.ToolsApi` ein. Eine Kapsel dafür liegt immer in einem eigenen Framework-Package, nie im Ordner `Framework` eines Hosts; sonst ist es ein Verstoß, gleich in welcher Rolle.

Seit #3093 sind alle Fachcode-Packages nach Rollen benannt; die Übergangsoptionen `layerPrefixes` und `layerPackages` und die Zuordnungstabelle `Tools/UnitAssignment.tsv` sind entfallen. Jedes Package in `domainPackages` hat einen Ordner unter `Packages/`.

#### Verschachtelung

Ein Provider oder Adapter kann eigene Bedürfnisse haben (eigener Contract, Internals, Providers). Sie liegen bei ihm, nicht beim Feature: Ein zweiter Rollenbezeichner im Namen eröffnet eine Verschachtelung, das Fragment davor ist ihr Träger. Unter `Atlas.Common.Server.Providers.Authentication.` sind `Cache` der Träger (Root der Struktur mit den Eigenschaften von Providers), `Cache.Store` ein weiteres Root-Fragment, `Cache.Contract` der Sub-Contract und `Cache.Internals.*` die Internals der Struktur.

- **Innen** (beide Namen gleichen sich bis einschließlich des Trägers): Es gilt die Matrix relativ zum Träger, der die Stelle von Root einnimmt. `Cache` darf `Cache.Internals.*` und `Cache.Store` importieren, aber nicht `Cache.Adapters.*`.
- **Außen:** Die Struktur erbt die Importrechte des Trägers, der Sub-Contract nur die Contract-Rechte. Den Sub-Contract importieren Geschwister derselben äußeren Rolle (`ClientUser` unter `Providers`), die Composition des Features, die Shell und Host-Adapters; Feature-Root, Internals, Contract und fremde Features nicht. Die übrigen Teile der Struktur sehen nur Composition und Shell, ihre Internals niemand.
- Ein wiederholter Rollenbezeichner zählt als Sache (`Providers.P.Providers.X` ist `Providers.P.X`). Zwei Root-Fragmente einer Struktur (`Cache.Store`, `Cache.Index`) verraten ihren Träger nicht im Namen und gelten untereinander als Geschwister der äußeren Rolle.
- Zwei Rollenbezeichner hintereinander sind ebenfalls eine Verschachtelung: `Feature.Composition.Adapters` wäre der Adapters-Teil der Struktur `Feature.Composition`, den deren Root nicht importieren darf. Teile einer Composition heißen deshalb nach ihrer Sache ohne Rollenbezeichner (`Composition.HostAdapters`, `Composition.IdeAdapters`).

### Automatische Prüfung

Die Matrix wird zweimal umgesetzt und gegen dieselbe Fallliste `Tests/Data/Architecture/role-imports.json` getestet (je Matrixzelle ein Fall):

- `Tools/Check-PackageDependencies.ps1` (CI, ohne Delphi) prüft alle Units unter `Packages/` und `Application/`; `-SelfTest` prüft nur die Fallliste.
- Die Prüfregeln `architecture-role-import` und `architecture-contract-content` (`Rules.Internals.Builtin.Architecture`, Rollenmatrix `TArchitectureMatrix` in `Rules.Internals.Builtin.Architecture.Matrix`) zeigen Verstöße im Editor und in der Selbstprüfung des Servers. Sie sind experimentell und ohne `prefixes` stumm.
- Für die Fachcode-Packages tragen beide Regeln dieselben Optionen (das Skript prüft die Gleichheit): `domainPackages` (Base und alle Modul-Packages, gleich den Ordnern unter `Packages/Atlas.IDE.*`), `basePackage` (`Atlas.IDE.Base`) und `frameworks` (Namen oder Namensanfänge vor einem Punkt, z. B. `Vcl`, `ToolsAPI`, `DesignIntf`). Die Fallliste deckt jede Zelle von Host- und Hosted-Feature-Matrix in einem Fachcode-Package sowie Modul → Base ab.

Eingeordnet wird nach `Ausgabeartefakt.Feature.Rolle.Sache`: längstes passendes Präfix, dann Feature, dann der erste Rollenbezeichner an beliebiger Stelle danach oder Root (`Atlas.Common.Semantics.ExpressionTypes.Contract` ist ein Contract von `Atlas.Common.Semantics`); jeder weitere Rollenbezeichner eröffnet eine [Verschachtelung](#verschachtelung). Units ohne Präfix mit einer Host-Rolle als erstem Segment gehören zum Host; alles andere (RTL, VCL, `Setup.*`, Tests) wird nicht geprüft. Contract-Units, auch Sub-Contracts, dürfen im interface keine Klassen deklarieren und kein Framework (VCL, FMX, Windows-API, Open Tools API) einbinden, außer genehmigten Ausnahmen. Gemeinsame Typen mehrerer Units eines Features, die kein Vertrag nach außen sind, heißen `…<Sache>.Types` (Root), nicht `…<Sache>.Contract`.

### Rollen Adapters und Providers (#1443)

Die Rollen folgen dem Konzept ohne Abweichung; maßgeblich ist, wessen Interface eine Klasse implementiert, nicht ob sie Platte, Prozess oder Netz berührt:

- **Providers** implementieren Interfaces aus dem **eigenen** Contract (`Atlas.IDE.Editor.Completion.Providers.Snippets` erfüllt `IAtlasCompletionProvider` aus `Atlas.Plugin.Completion.Contract`).
- **Adapters** implementieren Interfaces aus dem Contract eines **fremden** Features. Fremd ist auch dasselbe Feature in einem anderen Ausgabeartefakt oder einer anderen Schicht: `Atlas.Windows.Process.Adapters.Runner` implementiert `IProcessRunner` aus `Atlas.Common.Compiler.Contract`.
- Die Verträge zwischen Modulen (`Atlas.IDE.Base.Foundation.*` in Base) sind für jedes Modul ein fremder Contract: Ein Modul erfüllt sie in `Atlas.IDE.<Modul>.Adapters.<Sache>`.
- Eine Unit ohne Rolle (Root), `Internals` und `Contract` implementiert kein Interface eines fremden Features; diese Klasse gehört in eine eigene Unit unter `Adapters`. Das gilt auch für `Composition`: Die Modulklasse eines Moduls steht in `Atlas.IDE.<Modul>.Adapters.Module`. Ausgenommen ist `Hosting` (Notifier und Wizards der Open Tools API). Die Shell der Anwendung setzt nur zusammen: Was sie einem Feature reicht, implementiert ein Host-Adapter (`Adapters.*`).
- Ein Interface, das ein anderes Feature implementiert, steht im Contract seines Features (Rolle `Contract` oder `Atlas.IDE.Base.Foundation.*`), auch wenn nur die Shell es implementiert.
- Eine Unit unter `Adapters` bzw. `Providers` implementiert mindestens ein solches Interface, auch geerbt über einen Vorfahren des eigenen Features. Was den Rand nach außen ohne Vertrag kapselt, ist Root oder `Internals`.
- Adapters und Providers erzeugt nur die eigene Composition oder der Host (Rollenmatrix); wer sie braucht, bekommt sie über ihr Interface.

`Tools/Check-PackageDependencies.ps1` prüft diese Regeln für alle Units unter `Packages/` und `Application/`; `Tools/Test-PackageDependencies.ps1` deckt jede Regel mit einem absichtlichen Verstoß ab. Noch nicht umgebaute Altfälle stehen in `Tools/AdapterRoles.known.txt` (je Zeile Regel, Unit, Klasse, Interface). Ein neuer Verstoß ist ein Fehler, ebenso eine Zeile, die nicht mehr vorkommt; die Liste wird nur kürzer (`-UpdateAdapterRoles` schreibt sie nach einem Umbau neu).

### Hosting schrumpfen lassen (#4382)

Hosting ist die größte Rolle des Plugins, und Logik im Fenster lässt sich nur mit Fenster prüfen. Zwei Listen halten den Bestand fest und dürfen nur kürzer werden; `Tools/Check-HostingBaseline.ps1` prüft sie in der CI:

- `Tools/HostingUntested.known.txt`: Hosting-Units, die keine Testunit einbindet. Eine neue Hosting-Unit braucht einen Test.
- `Tools/HostingComplexity.known.txt`: Hosting-Routinen mit zyklomatischer Komplexität über 10. Eine neue Routine bleibt darunter, eine bekannte wächst nicht.

Wer ein Fenster anfasst, zieht dessen Entscheidungen (was ist wählbar, was steht wo, was passiert beim Klick) in eine Unit ohne VCL, testet sie unter Free Pascal und streicht die Zeilen. Die Listen schreibt `pwsh Tools/Check-HostingBaseline.ps1 -Update` neu, mit `-Metrics` auch die der Routinen; der Bericht dafür kommt aus `AtlasServer --check . --no-index --profile metriken --metrics --format json --output <Datei>`.

### Wann ein Interface (#4369)

Ein Interface kostet eine Contract-Unit, eine Übergabe in der Composition und beim Lesen einen Sprung. Es lohnt sich, wenn mindestens eine dieser Fragen mit Ja beantwortet ist:

- Überschreitet es eine Grenze? Zwischen Packages, zwischen Features oder zu dem, was Adapters und Providers kapseln (Platte, Prozess, Netz, Open Tools API).
- Hat es mehr als eine Umsetzung, oder setzen Tests eine Fälschung ein?
- Regelt es die Lebensdauer (`IAlive`, Tokens, Scopes)?

Sonst reicht ein Root-Typ des Features, den das Fenster direkt verwendet. Genügt dem Aufrufer eine einzelne Methode, reicht eine Methodenreferenz. Ein Interface, das nur in seinem Feature lebt, steht in derselben Unit neben der Klasse, nicht in einem Contract.

Bestehende Interfaces, die danach überflüssig wären, werden nicht gesammelt umgebaut: Wer ein Feature ohnehin ändert, prüft dessen Interfaces mit.

### Units ohne Verwender (#4366)

Jede Unit unter `Packages/` und `Application/` wird von mindestens einer anderen Produktiv-Unit eingebunden; Tests und die uses-Liste einer Programmdatei zählen nicht. Testhilfen liegen unter `Tests/Support`. `Tools/Check-PackageDependencies.ps1` prüft das. Kompositionswurzeln, Startunits und der Linux-Bau sind im Skript als Wurzeln genannt; bekannte Fälle stehen mit Grund in `Tools/UnusedUnits.known.txt`, die nur kürzer wird.

### Selbstprüfung je Plugin-Package (#2011)

Jedes Plugin-Package (`Packages/Atlas.IDE.*`) hat eine eigene `atlas.json` und `atlas-baseline.json`. Atlas nimmt bei `AtlasServer --check Packages/<Package>/<Package>.dproj` und im Editor die nächstgelegene `atlas.json` über dem Projekt und die Baseline daneben; ohne eigene Datei gälte für ein Modul die Wurzel-Konfiguration mit abgeschalteten Metriken.

- Quelle der Konfiguration ist `Packages/atlas.plugin.json` (Profil `strict`, Ausnahmen des Plugins). `Tools/Update-PackageConfigs.ps1` schreibt daraus die gleiche `atlas.json` in jedes Plugin-Package und übernimmt die Architektur- und Verbotsregeln sowie die Schutzroutinen und Einstiegspunkte der IDE-Regeln (`ota-entry-without-guard`, `register-does-work`) aus der `atlas.json` im Stamm, damit ein Lauf über das ganze Repository (`AtlasServer --check .`) dieselben Einstellungen sieht; `-Check` läuft in CI. Die `atlas.json` der Packages nicht von Hand ändern.
- Ein neues Modul-Package bekommt seine `atlas.json` durch `pwsh Tools/Update-PackageConfigs.ps1`.
- `Tools/Linux/Check-PluginPackages.sh` prüft jedes Package mit seiner Konfiguration und Baseline; jeder Treffer außerhalb der Baseline, auch ein Hinweis, lässt den Lauf (und den Job in `linux-server.yml`) scheitern. Neue Treffer werden behoben, nicht in die Baseline aufgenommen.
- `Tools/Check-Baselines.ps1` (CI) meldet Baseline-Einträge auf fehlende Dateien und jede Regel, deren Einträge gegenüber dem Zielbranch zunehmen, dazu in `atlas-duplicates.json` jede neue oder gewachsene Gruppe (Ausnahme nur mit `Neue Kopien: …` im Pull Request, siehe `docs/Zusammenfuehren.md`); neue Einträge zu `metric-class-size` nur mit einer Zeile `Größere Klasse: <Name> – <Grund>` je Klasse. Nur wenn sich die `atlas.json` eines Packages ändert, wird seine Baseline neu erzeugt (`AtlasServer --check Packages/<Package>/<Package>.dproj --update-baseline`).
- Beim Verschieben einer Unit in ein anderes Package wandern ihre Einträge nicht mit: Baseline beider Packages neu erzeugen und prüfen, dass keine Regel wächst.
- Außerhalb der Plugin-Packages (Atlas.Common, Atlas.Windows, Application, Tests) gilt die `atlas.json` im Wurzelordner. Von den Metrikregeln sind dort nur `metric-method-length`, `metric-routine-span` (Länge einschließlich lokaler Routinen, Grenzwert 120) und `metric-cyclomatic-complexity` an, mit `atlas-baseline.json` im Wurzelordner als Bestand. Der Schritt „Metrikregeln außerhalb der Plugin-Packages“ in `linux-server.yml` (`AtlasServer --check . --no-index --profile metriken --rules metric-method-length,metric-routine-span,metric-cyclomatic-complexity --format json`, ausgewertet wie in `Check-PluginPackages.sh`) bricht bei jeder neuen Routine über den Grenzwerten ab, auch als Hinweis, ebenso bei Syntaxfehlern und bei `dunitx-areequal-length` (das Profil `metriken` aus derselben `atlas.json` lässt die teuren semantischen Regeln weg, `--rules` allein filtert nur die Ausgabe); `Tools/Check-Baselines.ps1` zählt die Baseline mit. Wer eine Routine aus der Baseline zerlegt, schreibt sie mit `AtlasServer --check . --no-index --profile metriken --rules metric-method-length,metric-routine-span,metric-cyclomatic-complexity --update-baseline` neu.
- Weil `duplicate-routine-body` auch in den Packages läuft, steht eine Kopie, die in `atlas-duplicates.json` aufgenommen wird, auch in der Baseline ihres Packages; nach dem Zusammenlegen fallen die Einträge beim nächsten Neuschreiben heraus.

### Keine Unit-Zyklen (#1450)

Auch über implementation-uses bilden die Units unter `Packages/` und `Application/` keinen Zyklus: `AtlasServer --check . --units 'Packages/**,Application/**' --rules uses-cycle` meldet nichts. Eine Unit eines Zyklus ließe sich weder allein testen noch austauschen. Die Muster dafür:

- Gemeinsame Typen eines Features stehen in seiner Contract-Unit. `Editing.Contract` trägt von den Schnellbefehlen, was der Host sieht (`ISlashHost`, `TSlashSettings` …); Kontext und Anmeldung der Befehle (`TSlashContext`, `TSlashCommand`, `TSlashRegister`) bleiben in `Editing.Internals.SlashContext`, der Kontext der uses-Aktionen (`TUsesContext`) steht in `Atlas.Common.Semantics.Contract`. Die Befehls-Units (`*Commands`) binden nur diese Units ein und melden ihre Befehle über `TSlashRegister`; nur das Register `Editing.Internals.SlashCommands` bindet alle Befehls-Units ein. Nach außen geht es nur über `Editing.Providers.SlashCommands`.
- Was zwei Units gemeinsam brauchen, kommt in eine tiefere Unit: `TLspSymbolKind` in `Lsp.Contract`, die Formularprüfung in `Editing.Internals.FormMentions`, JSON-Strings schreiben und JSON nachsichtig lesen in `Atlas.Text.Json`, Dateiadressen des Plugins in `Atlas.Plugin.Lsp.Uris`, die Steuerelemente `Atlas.Vcl.Options.ChoiceBox` und `Atlas.IDE.Tracker.Issues.Hosting.DocBox`.
- Eine Funktion gehört zu ihren Daten: Die Nutzung je Befehl fragt `TAtlasCommandsServices.UsageOf` (Zählung der Sitzung), nicht die Tastenkürzel-Tipps; der Rückruf „Testen“ des Abfragedialogs (`TAtlasQueryTestEvent`) steht beim Dialog, nicht auf der Seite, die ihn öffnet.

### Genehmigte Ausnahmen

Die Liste steht einmal in `atlas.json` (`allow` der beiden Regeln) und gilt für Skript und Linter. JSON kennt keine Kommentare, darum die Begründungen hier. Platzhalter nennen immer die Rolle des Ziels (`Atlas.Plugin.*.Providers.*`), und keine Ausnahme gibt Internals frei, auch nicht die einer Struktur: Beide Prüfungen melden einen solchen Import trotz passendem Eintrag.

Ausnahmen von der Rollenmatrix gibt es keine, auch keine framework-bezogenen Importe eines Contract (siehe [Automatische Prüfung](#automatische-prüfung)). Vom Inhalt eines Contract weicht eine Stelle ab:

| Ausnahme | Grund |
|---|---|
| `Atlas.Common.Dfm.Contract.TDfm*` (Contract-Inhalt) | `TDfmObject` und `TDfmDocument` sind reine Datenklassen eines Baums (Besitz der Kinder, kein Verhalten); Verschieben änderte rund 20 Units ohne Abhängigkeitsgewinn. |

**Komposition als Host-Rolle:** Die Kompositionswurzel von Base heißt `Atlas.IDE.Base.Shell.*` (Host-Rolle Shell), die jedes Moduls `Atlas.IDE.<Modul>.Shell.*`. Als Shell erzeugen sie die Providers und Adapters fremder Features ohne genehmigte Ausnahme, nie Internals.

## Kommentare

Unit-Köpfe und Kommentare beschreiben den heutigen Entwurf und seinen Grund, nicht seine Geschichte. Ein Grund lässt sich fast immer ohne „früher“ sagen: „sonst …“, „damit …“, „statt …“. Wann und warum etwas umgebaut wurde, steht im Issue und in der Git-Historie; die Issue-Nummer im Kommentar genügt als Verweis. Umzüge zwischen Units oder Packages („seit #… im Modul“, „bis #… in …“) gehören nicht in den Kommentar.

Im Kopf einer Unit sagt `<summary>` in einem Satz, was sie ist, und trägt die Issue-Nummern; `<remarks>` nennt nur, was dort nicht steht (Ablauf, Grund, Format), und entfällt sonst. `Tools/Check-DocComments.ps1` meldet ein `<remarks>`, das mit der Zusammenfassung beginnt.

Jedes Mitglied im interface-Teil, gleich welcher Sichtbarkeit, und jede Unit selbst hat einen `///`-Block mit `<summary>` oder `<inheritdoc/>` (#4023). Der Block steht unmittelbar über der Deklaration: Eine Zeile mit `//` dazwischen trennt ihn ab, `// lsp-ignore` gehört deshalb ans Zeilenende der Deklaration. `Tools/Linux/Check-DocCoverage.sh` prüft das in der CI für `Packages`, `Application` und `Setup` und nennt jede Lücke; `Tests/**` zählt nicht.

Verweise zeigen nur auf Quellen, die im Repository liegen oder öffentlich sind (Issues, Dateien, Dokumentation). Steht eine Entscheidung woanders, gehört ihr Grund in einem Halbsatz an die Stelle. Das gilt auch für Mockups, Entwurfsrunden und Varianten aus Gesprächen und für datierte Quellen wie „Diagnoselog vom …“ oder „Rückmeldung vom …“: An ihre Stelle tritt die Messung oder der Grund selbst („gemessen 3 GB bei acht Projekten“, „sonst …“).

### Testnähte (#4368)

Eine Methode oder Eigenschaft, die nur wegen der Tests öffentlich ist oder nur von ihnen benutzt wird, trägt `[TestSeam]` (`Atlas.Text.TestSeam`) und in der Doku „(für Tests)“. `Tools/Check-DocComments.ps1` meldet die Doku ohne Attribut. Für `unused-public-member` gilt ein Mitglied mit Attribut als verwendet; mit `testsCountAsUse = false` meldet die Regel so nur Mitglieder, die ungekennzeichnet allein in Tests vorkommen. Nutzt auch Produktivcode das Mitglied, ist es keine Testnaht („auch für Tests“). Besser als eine Naht ist ein Test über die gewöhnliche Schnittstelle.

## Tests

- Unit-Tests mit DUnitX je Unit in `Tests/<Ausgabeartefakt>/<Feature>/`. Die Unit-Listen der Testprojekte schreibt `Tools/Update-TestProjects.ps1` aus dem Verzeichnisbaum, auf `Prepare/**` die CI (#4385).
- Testunits ohne Windows- und VCL-Bezug laufen zusätzlich unter FPC (`Tools/Linux/Test-Fpc.sh`, Liste `Tools/Linux/FpcTests.txt`) in jedem Pull Request; neue gehören in die Liste, sobald sie dort grün sind; die übrigen stehen mit Grund in `Tools/Linux/FpcTestsOffen.txt`. Die nächtliche Messung (`coverage.yml`) hält je Bereich eine Untergrenze der Zeilenabdeckung (`Tools/Linux/CoverageBaseline.json`). Ob die Tests eine Stelle wirklich prüfen, zeigt ein Mutationslauf von Hand: `Tools/Linux/Mutate-Fpc.py <Unit.pas> [<Testunits>]` baut je Mutant (aus `AtlasServer --mutate`) die genannten FPC-Testunits neu (ohne Liste die, die die Unit direkt einbinden) und listet die Mutanten, die kein Test bemerkt (#3990). Welche Testunits Units oder einen Abdeckungsbereich einbinden, nennt `Tools/Linux/Tests-For.py <Unit|Bereich|Pfad> … [--direct] [--out <Liste>]` im Format von `FpcTests.txt`, Einträge aus `FpcTestsOffen.txt` gesondert (#4053); ohne Bereich dasselbe im Server mit `get_affected_tests` und `units` bzw. `--affected-tests --units`.
- Protokolltests: `Tests/Data/Protocol/*.json` enthalten Schritte `send` und `expect`; die Testunit `Tests/Application/Features/Lsp/Lsp.ProtocolReplay.pas` spielt sie gegen den Server ohne Threads ab und vergleicht die Antworten feldweise. Neue Aufzeichnung = neue JSON-Datei, kein Code nötig.
- Fuzzing: zufällig beschädigter Code (fester Startwert) darf den Parser weder abstürzen noch hängen lassen.
- Korpustest: parst RTL und VCL aus `$(BDS)\source` oder dem Ordner in `ATLAS_CORPUS`; ohne beides wird er übersprungen.
- Leistungsmessung mit festen Zielwerten (Syntaxfehler < 200 ms, Gliederung und Faltbereiche < 100 ms).
- Der Parser begrenzt die Verschachtelung auf 256 Ebenen und gibt Bäume iterativ frei, damit kaputter Code keinen Stapelüberlauf auslöst.
- Leckmessung je Test: Produktivcode wird nicht für die Messung geformt. Gemeinsame Sperren, die bis zum Programmende leben, entstehen über `TAtlasSharedLock.New` (`Atlas.Text.Locked`, Monitor-Datensatz gleich beim Anlegen); langlebige Tabellen bekommen beim Anlegen eine Anfangsgröße für den üblichen Betrieb, statt bei null Einträgen geleert zu werden. Einmal-Belegungen, die nur die Messung stören (Singletons der RTL, gemeinsame Kataloge), stehen benannt in `Tests/Support/Atlas.Tests.FirstUse.pas`; `Tools/Check-TestWarmUps.ps1` lehnt `[SetupFixture]`-Aufwärmer und von Hand vorgewärmte Sperren (`TMonitor.Enter` direkt gefolgt von `TMonitor.Exit`) ab.

## DI-Strategie

Komposition von Hand (keine Container-Bibliothek). Composition-Units tragen deshalb kein Strategie-Suffix. Wird später eine zweite Strategie (z. B. Spring4D) eingeführt, erhalten die Units ein Suffix nach der Strategie.

## Umgesetzte Features

Die Tabellen der umgesetzten Features (Feature, Units, Inhalt) stehen je Bereich in eigenen Dateien. Neue Features tragen ihre Zeile in die Datei ihres Bereichs ein.

Die Spalte „Feature“ nennt Feature oder Package mit vollem Namen, die Spalte „Units“ darf ihn weglassen (`Hosting.Texts` neben `Atlas.IDE.Rules.Baseline`); Units aus einem anderen Feature stehen dort mit vollem Namen. `Tools/Check-DocUnitNames.ps1` (CI) meldet jeden Namen in Codeschrift, zu dem es keine Unit gibt: Wer eine Unit umbenennt, verschiebt oder entfernt, zieht die Doku im selben Pull Request nach.

- [Server: Plattform, Protokolle und Host](architektur/Server-Plattform.md): Plattform-Features von `Atlas.Common` (Protokoll, Dokumente, Parser, Projekte, Index, Konfiguration), die Windows- und Linux-Adapter und der Host `Shell`.
- [Server: Fachlogik](architektur/Server-Fachlogik.md): Fachlogik des Servers: Namensauflösung, Metriken, Prüfregeln, Architektur, Hotspots, Profile, Abfragen.
- [Plugin: Editor, Vervollständigung und Fenster](architektur/Plugin-Editor.md): LSP-Client, Vervollständigung, Hilfen im Editor, Gliederung, Analyse-Fenster und Ergebnisfenster des Plugins.
- [Debuggen und Profiling](architektur/Debuggen.md): Server- und Plugin-Teile der Debug-Funktionen.
- [Plugin: Befehle, Suche, Bauen, Diagnose](architektur/Plugin-Werkzeuge.md): Befehle, Suche, Erzeugen, Formulare, Tooltip, Bauen und Tests, Diagnose, Grundbausteine des Editors und Einstellungen je Projekt.
- [Umbauen und Schreiben](architektur/Umbauen.md): Umformungen, Schnellkorrekturen und Hilfen beim Schreiben, Server-Teil und Plugin-Teil.
- [Plugin: Dienste, Module und Oberfläche](architektur/Plugin-Dienste.md): Benachrichtigungen, Einstellungen, Updates, Willkommensseite, Versionsverwaltung, Build-Server, Issue-Tracker, Diagnose, Einrichtung und die Grundbausteine der Atlas-Fenster.

## Ablauf einer Anfrage

Im Server:

```text
stdin ─► Lese-Thread ─► Posteingang ─► TJsonRpcConnection.Run ─► TJsonRpcDispatcher ─► Handler
           │ $/cancelRequest sofort                                  │ Guard: TLspLifecycle
           ▼                                                         ├─ normal: im Run-Thread
     TJsonRpcPendingRequests ◄── Abbruchsignal ────────────────────── └─ nebenläufig: Thread-Pool
stdout ◄─ TJsonRpcStreamTransport (threadsicher) ◄──────── Antwort ◄───────┘
```

Threads und Reihenfolge:

- Benachrichtigungen und normale Anfragen (`RegisterRequest`) laufen nacheinander im Thread von `Run`. So kommen z. B. `didChange`-Nachrichten in der gesendeten Reihenfolge an, und solche Handler brauchen keine Sperren.
- Nebenläufige Anfragen (`RegisterConcurrentRequest`) laufen im Thread-Pool und erhalten ein `IJsonRpcCancellationToken`. Sie dürfen nur threadsicheren Zustand lesen, etwa eine Momentaufnahme des Dokuments, und sollen das Token regelmäßig prüfen. Ein Abbruch wird zur Fehlerantwort `RequestCancelled` (-32800).
- `$/cancelRequest` führt der Lese-Thread sofort aus, also auch, während `Run` beschäftigt ist. Eine normale Anfrage, die vor ihrer Verarbeitung abgebrochen wurde, wird ebenfalls mit `RequestCancelled` beantwortet.
- Jede Anfrage hat ein Zeitlimit (`RequestTimeoutMs` in `Shell.Composition`, 10 s). Läuft es ab, bricht `TJsonRpcWatchdog` die Anfrage über ihr Abbruchsignal ab und protokolliert eine Warnung. Der Parser fragt das Signal über `IPascalCancellation` ab.
- Jede Anfrage sieht der optionale `IJsonRpcRequestObserver` des Dispatchers vor und nach dem Handler im selben Thread, mit Ergebnis, Wartezeit und Laufzeit; darüber schreibt `Adapters.Diagnostics.Requests` das anonymisierte Diagnoselog (#647), dessen Datei und Lauf `Shell.Diagnostics` führt. Features melden Grundcodes leerer Ergebnisse über `TRequestDiagnostics`.
- Unerwartete Ausnahmen eines Handlers (nicht `EJsonRpcError`) meldet der Dispatcher über `OnRequestFailed`; die Komposition protokolliert Methode, gekürzte Parameter und Stacktrace. Bei einem Absturz nennt das Log die zuletzt verarbeitete Nachricht.
- Endet die Verbindung (`exit`, Eingabe geschlossen), bricht `Run` offene Anfragen ab und wartet höchstens `WorkTimeout` auf laufende.

Features, die Dateien auswerten, lesen Momentaufnahmen aus `IDocumentStore` (`TServerComposition.Documents`) und abonnieren dessen Ereignisse, um nur die geänderte Datei neu zu verarbeiten. Eine Momentaufnahme ändert sich nie und darf auch in nebenläufigen Anfragen gelesen werden. Befehle über `workspace/executeCommand` laufen der Reihe nach in der Nachrichtenschleife, solange sie mit `TLspCommands.Register` angemeldet sind; ein langer Befehl hält dann alle folgenden Anfragen auf. Lesende, threadsichere Befehle meldet die Komposition deshalb mit `RegisterConcurrent` an; sonst wartet die Vervollständigung auf einen Befehl, der nur liest; in Reihe bleiben Befehle, die Dateien schreiben, Einstellungen neu laden oder einen Bau anstoßen.

Methoden und Befehle meldet jedes Feature selbst an, über Interfaces aus dem Contract von `Atlas.Common.JsonRpc`:

- Eine Protokollseite setzt `IJsonRpcFeature` um und meldet in `Attach` ihre Methoden am `IJsonRpcRegistrar` an (dahinter steht der Dispatcher). Braucht sie die Namensräume, setzt sie `INamespaceFeature` aus `Atlas.Common.Semantics.Contract` um.
- Eine Unit mit Befehlen setzt `IServerCommandFeature` (`JsonRpc.Contract.Commands`) um und meldet sie in `RegisterCommands` am `IServerCommandRegistrar` an (dahinter steht `TLspCommands`).
- Beides sind fremde Contracts; die Klassen liegen deshalb in der Rolle Adapters (`Lsp.Adapters.FoldingRanges`, `Lsp.Adapters.ValueSearch`). Braucht die Shell danach mehr als das Anmelden, erbt ein Interface im Contract des Features von `IJsonRpcFeature` bzw. `IServerCommandFeature`, und die Klasse liegt in Providers (`ILspBuildFingerprint`, `Lsp.Providers.BuildFingerprint`).
- Die Shell hält Features nur als Interface; die konkrete Klasse nennt sie allein beim Erzeugen. Dispatcher und Befehlstabelle zählen keine Referenzen, die Shell gibt sie selbst frei; ein Feature behält den Registrar nicht.

Eine neue Methode trägt ihre Capability in `TShellCapabilities.Build` ein.

## Schichten

Der Server hängt in dieser Richtung ab (nur nach unten); `Lsp` ist ein Hosted-Feature der Anwendung, darunter liegen
die Features von `Atlas.Common`:

```text
Lsp            LSP-Methoden, Capabilities, Positionen (Hosted, Application/Source/Features/Lsp)
Architecture   Uses-Graph, Architekturübersicht (nutzt Index und die uses-Leser aus Pascal)
Semantics      Namensauflösung, Kontrollfluss
Index          Symbolindex, Cache, Aufbau
Pascal         Lexer, Präprozessor, Parser, Syntaxbaum
Projects, Configuration, Documents, JsonRpc, Logging
RTL
```

`Lsp` verbindet Protokoll und Fachlogik; die Fachlogik darunter kennt kein JSON-RPC. `Shell` in der Anwendung setzt alles zusammen und ist die einzige Stelle, die Windows-Adapter und Common-Features verbindet.

Das IDE-Plugin ordnet seinen Code nach Packages und Rollen, ebenfalls nur nach unten abhängig:

```text
Atlas.IDE.<Modul>       Fachcode-Package je Modul: Shell, Adapters, Hosted-Features
Atlas.IDE.Base          Fachcode-Package mit Verträgen, Modul-Registry, Einstellungen und Komposition
Atlas.ToolsApi          Open Tools API (Editorpuffer, Andockfenster, Editorleisten)
Atlas.Vcl               Steuerelemente, Dialoge, Thema
Atlas.Plugin            Datenmodell, LSP-Client, Einstellungen (ohne VCL und Open Tools API)
Atlas.VersionControl    Git und SVN
Atlas.WinBase, Atlas.Text, RTL
```

Das Plugin nutzt `Atlas.Common` nicht; es spricht mit dem Server nur über LSP.

### Aufbau von Base

- **Host-Rolle Foundation `Atlas.IDE.Base.Foundation.*`** (`Source/Foundation/`): Verträge, die Features und Module sehen, nur Interfaces, Records, Enums und Exceptions. Sie ist der einzige Teil von Base, den ein Hosted-Feature einbindet. Was nur die Open Tools API kapselt (Editorpuffer, Editorstil, Tastenhaken, Atlas-Symbol, Andockfenster, Editorleisten, Dateien der IDE), liegt im Framework-Package `Atlas.ToolsApi`.
- **Keine Zyklen zwischen Features:** Die Features eines Packages hängen nur in einer Richtung voneinander ab, gezählt über alle uses, auch auf Contracts ([Keine Zyklen zwischen Features](#keine-zyklen-zwischen-features)). Wo ein Feature ein anderes aufrufen muss, setzt die Kompositionswurzel einen Haken (z. B. `TAtlasEditorTestUnitLens.OnSwitchTestUnit`, `TAtlasOptionsHooks`) oder reicht eine Schnittstelle (`IAtlasCommandRegistry`) durch.
- **Host-Rolle Core von Base `Atlas.IDE.Base.Core.*`** (`Source/Core/Modules/`): Registry der Module, Handschlag, Beiträge, Teile der Feature-Tabelle, bekannte Packages, Beobachter der Registry und späte Antworten (`…Core.Modules.*`), Modul-Host, Feature-Tabelle, abgesicherter Start und die Build-Pipeline über die Beiträge der Module (`…Core.ModuleHost`, `…ModuleHosting`, `…FeatureTable`, `…SafeMode`, `…BuildPipeline`). Features von Base sehen davon nichts (Host-Matrix unter [Importregeln](#importregeln)): Braucht ein Feature die Registry, reicht die Shell sie ihm (z. B. Registry und `TAtlasRegistrySubscribe` über `TAtlasSettingsHost` aus `Atlas.IDE.Base.Shell.Composition.SettingsServices`).
- **Gemeinsame Kapseln der IDE** (`Atlas.ToolsApi.Projects.TeamFile`, `Atlas.ToolsApi.Projects.StartOptions` und andere): Kapseln der Open Tools API ohne Core-Typen, die Modul-Shells und die Shell von Base brauchen; sie importieren weder Host-Rollen noch Hosted-Features (Meldungen über `TAtlasIdeMessages`), Dienste aus Core reicht die Shell als Methodenreferenz herein.
- **Kompositionswurzel `Atlas.IDE.Base.Shell.Composition`:** Die Wurzel selbst hält nur `Register` und `Unregister` und legt die Reihenfolge fest; die Teile liegen in `Atlas.IDE.Base.Shell.Composition.<Teil>` (HostAdapters, IdeAdapters, Session, Status, Build, Tools, Background, Drawing, Palette …, Features, Settings, Services, Leftovers), die einander ohne Zyklus verwenden. Als Host-Rolle Shell erzeugt sie Providers, Adapters und Compositions der Features. Die Teile des Plugins stehen in `.Features` in Startreihenfolge in einer `TAtlasFeatureTable` (`Atlas.IDE.Base.Core.FeatureTable`): je Teil die Stufe des abgesicherten Starts bzw. die Einstellung, unter der es läuft, Start und Stop. `RegisterFeatures` startet beim Laden und nach jeder Einstellungsänderung, was gewünscht ist und noch fehlt; `Unregister` baut rückwärts ab.
- **Workspace-Edits:** `Atlas.Plugin.Editor.WorkspacePlan` (ohne Open Tools API, getestet) plant aus einem LSP-Workspace-Edit die Schritte je Datei (Puffer, Formular, Platte, Anlegen, Umbenennen, Löschen); `Atlas.ToolsApi.CodeEdits.WorkspaceEdit` führt den Plan in der IDE aus und protokolliert ihn als einen Satz im Änderungsprotokoll.
- `Tools/Check-PackageDependencies.ps1` prüft Rollen und Package-Grenzen, `Tools/Check-FeatureCycles.ps1` die Feature-Zyklen.

### Module und Verträge des Plugins (ab 2.0)

Ab #1455 besteht das Plugin aus `Atlas.IDE.Base` (mit den Verträgen zwischen Modulen) und Modul-Packages (Debugger, Tracker, Welcome …). Diese Modulregeln 1 bis 9 gelten für jeden Code, der dafür entsteht. Begründung: Delphi lädt Known Packages in nicht garantierter Reihenfolge, ruft beim Entladen `Finalize` eines Packages auch dann, wenn ein anderes es noch importiert, und prüft die Binärschnittstelle zwischen Packages zur Laufzeit nicht.

1. **Registrieren ohne Reihenfolge.** Registry und Verträge von Base bestehen ab der Unit-Initialisierung (verzögert erzeugte Singletons), nicht erst nach dem `Register` von Base. Das `Register` eines Moduls meldet nur einen Deskriptor an (ID, Name, Mindeststufe für den abgesicherten Start #722, `Start`, `Stop`, `IsActive`) und startet nichts; gestartet und gestoppt wird nur über die Feature-Tabelle von Base.
2. **Spät ankommende und verschwindende Module.** Base startet ein Modul auch, wenn es sich nach dem Start von Base anmeldet, und stoppt es beim Abmelden. Wer Beiträge anderer Module zeigt (Willkommensseite, Hover, Statusfeld, Palette), hört auf die Änderungsmeldung der Registry, statt einmal beim Start zu fragen.
3. **Abmelden ist synchron und vollständig.** Danach erreicht kein Aufruf mehr das Modul: keine Serverantwort, kein `TAtlasMainThread`-Eintrag (die Registry verwirft sie über `TAtlasMainThread.CloseModule`; Einträge mit Code in Base, die Modulobjekte einfangen, muss das Modul selbst vor dem Abmelden stillen), kein Timer, kein Ereignis (Vorbild `IAtlasCompletionProvider`).
4. **Jede Anmeldung hat einen Besitzer.** Feature-Slot, Prüfung der eigenen Einstellungen, Seite, Befehl, Menüeintrag, Statusfeldzeile, Editorleiste, Dock-Fenster, Tipp, Kachel, Hover-Beitrag: alles läuft über den `IAtlasModuleScope` des Moduls und trägt dessen ID; beim Abmelden löst Base alles in umgekehrter Reihenfolge.
5. **Base stoppt zuerst die Module.** Die Finalisierung von Base ruft `StopAll` vor dem Abbau eigener Registries und setzt danach „Base abgebaut“; Module melden sich in ihrer Finalisierung nur ab, solange Base noch läuft.
6. **Vertragsinhalte.** Über Package-Grenzen gehen Interfaces mit GUID, Records, `TArray<T>` und Methodenreferenzen; keine Typprüfung gegen generische Klassen (`is TList<…>`), keine `ClassName`-Vergleiche. Alle Verträge liegen in Base: Modul, Registry und Scope in `Atlas.IDE.Base.Foundation.Modules`, die Anmeldung selbst (`IAtlasRegistration`, `TAtlasRegistration`) im Framework-Package `Atlas.Plugin.Registration`, Einstellungen bei ihrem Feature, Verträge zwischen Modulen in der Host-Rolle Foundation von Base (`Atlas.IDE.Base.Foundation.<Fähigkeit>` unter `Source/Foundation`, nur Interfaces, Records, Enums und Exceptions, kein Code). Ein eigenes Package für Verträge gibt es nicht. Verträge heißen nach der Fähigkeit (`IAtlasIssueSource`), nicht nach Anbieter oder Verbraucher.
7. **Versions-Handschlag.** Base führt eine Vertragsversion als Konstante und als exportierte Funktion `AtlasCoreContractVersion`; ein Modul prüft sie zuerst in `Register` über `GetProcAddress` und meldet sich bei Abweichung nicht an, sondern zeigt einen Hinweis. Base und Module kommen immer aus demselben Bau; die Version nennt deshalb das Release, zu dem Base gehört (Major · 10000 + Minor · 100 + Patch, 2.4.0 = 20400), und Hauptzweig und Wartungszweige tragen nie dieselbe Nummer. Ändert sich nach einem Release ein Vertrag, setzt der erste Pull Request sie auf das kommende Release, weitere lassen sie stehen; `Tools/Set-Version.ps1` setzt sie beim Release; `Tools/Check-ContractVersion.ps1` prüft das.
8. **Modul-Identität.** „Gehört das zu Atlas?“ beantwortet die Modul-Registry von Base (HMODULEs der angemeldeten Module), nie `HInstance` oder `GetModuleName(HInstance)` eines einzelnen Moduls. Ressourcen von Base über `FindClassHInstance` einer Base-Klasse, den Installationsordner über eine Funktion von Base. Ein Hook, der nur das eigene Modul betrifft (`SetWindowsHookEx` mit `HInstance`), bleibt.
9. **Modulliste aus Anmeldungen.** Base enthält keine eingebauten Modulnamen. Ein Modul ist, was sich anmeldet, Atlas-Modul oder fremdes Modul. Base merkt sich jedes Modul, das sich einmal angemeldet hat (ID, Name, Version), und zeigt fehlende als „nicht installiert“; ihre Einstellungswerte bleiben erhalten.

Dazu gelten: Kein Modul requiret ein anderes, Base verweist auf kein Modul (einzige Ausnahme: `Atlas.IDE.Base.Settings.Hosting.RuleChecksNotice` nennt den Schalter `ruleChecks.enabled`, weil der Hinweis „Prüfregeln sind aus“ gerade dann erscheint, wenn das Modul nicht läuft und ihn selbst nicht geben kann), Module requiren nur Base; Einstellungen bleiben zentral in Base (eine Ablage, ein Schema, ein Dialog), Felder und Grenzen dessen, was nur ein Modul liest, stehen im Modul; Texte liegen je Modul in dessen Package. `Tools/Check-PackageDependencies.ps1` prüft die Package-Grenzen sowie Regel 6 und 8, soweit statisch erkennbar (mit #1455).

#### Muster eines Moduls (#1455)

Jedes Modul hat genau eine Kompositions-Unit `Atlas.IDE.<Modul>.Shell.Composition` und eine Modulklasse in `Atlas.IDE.<Modul>.Adapters.Module` (Vorlagen: `Atlas.IDE.Help`, `Atlas.IDE.Rules`):

- Die Modulklasse `TAtlas<Modul>Module` implementiert `IAtlasModule` und die Beitragsverträge, die das Modul anbietet (Verträge aus `Atlas.IDE.Base.Foundation.*`, auch `…Modules`, sind fremde Contracts, sie erfüllt nur ein Adapter). `Info` liefert über `TAtlasModuleHost.Info` (`Atlas.IDE.Base.Core.ModuleHost`) die Id (`cModuleId = 'atlas.<name>'`), den Modulschalter (#1454), die Mindeststufe des abgesicherten Starts, die Version und das `HInstance` des Moduls. Was sie aus Teilen der Composition braucht (laufende Teile, Scope, Befehle eines Teils), bekommt sie im Konstruktor als Methodenreferenzen bzw. Record `TAtlas<Modul>ModuleHooks`, denn ein Adapter bindet keine Composition ein. Unabhängige Aufgaben bekommen eigene Adapter (`Atlas.IDE.Tests.Adapters.Runs`, `.Adapters.Values`).
- Module (#3093; Vorlage `Atlas.IDE.Help`) heißen nach Host-Rolle bzw. Feature: Komposition `Atlas.IDE.<Modul>.Shell.Composition` (Ordner `Source/Shell`), Modulklasse `Atlas.IDE.<Modul>.Adapters.Module` (`Source/Adapters`), Features `Atlas.IDE.<Modul>.<Feature>.<Rolle>.<Sache>` (`Source/<Feature>`). Features sehen von Base nur die Foundation; die Plugin-Einstellungen lesen sie über `TAtlasSettings` (`Atlas.Plugin.Settings.Access`, Framework-Package), dessen Quelle Base ab der Unit-Initialisierung setzt. Andere Dienste von Base (Meldungsansicht, Befund an der Einfügemarke) reicht die Shell als Methodenreferenzen bzw. Record (`TAtlasHelpPageServices`) hinein und löst sie beim Abmelden. Brauchen Ansichten (Hosting) Entscheidungen oder Formate der eigenen Logik, fragen sie Schnittstellen im Contract; die Umsetzung liegt in `Providers`, und wer die Ansicht erzeugt (die Shell), übergibt sie ihr, im Regelfall im Konstruktor (`Atlas.IDE.Welcome.Page.Contract.Rules`, `…Page.Providers.Rules`, `…Shell.PageAccess`). Ansichtsmodelle ohne Framework, die nur das Fenster brauchen, heißen Hosting (`…Page.Hosting.Flow`).
- Die Composition erzeugt nur: Ihr interface-Abschnitt ist leer; die freien Routinen `RegisterModule` und `UnregisterModule` laufen in Initialisierung und Finalisierung, gerufen über `TAtlasModuleHost.Load(<Id>, RegisterModule, UnregisterModule)` bzw. `.Unload(<Id>, HInstance, UnregisterModule)`. So kann der Selbsttest „Entladen“ (#3926) dasselbe in der laufenden IDE wiederholen (`IAtlasModuleCycle`): Beide Routinen müssen beliebig oft nacheinander laufen dürfen, das Abmelden setzt darum jeden Zustand der Unit zurück.
- `RegisterModule` prüft zuerst mit `TAtlasModuleHost.Admit(TAtlas<Modul>Module.cModuleId, cAtlasCoreContractVersion, GScope, mRegistry)` den Handschlag (Regel 7; die erwartete Version kommt aus dem Modul), meldet dann an und stellt alles über `GScope.Provide` bereit. `UnregisterModule` ruft nur `TAtlasModuleHost.Unregister(GScope, TAtlas<Modul>Module.cModuleId, HInstance, ReleaseModule)`: Scope vergessen, solange Base läuft (Regel 5) bei der Registry abmelden, dann die Schritte des Moduls in `ReleaseModule` (oder `nil`). Die Reihenfolge des Abbaus steht damit nur in Base.
- Teile der Feature-Tabelle: `TAtlasFeaturePart.AtLevel` bzw. `.When` (`Atlas.IDE.Base.Core.Modules.FeatureParts`) mit Start und Stop. Was ein Teil bei Base setzt (Haken, Statusfeld), nimmt sein Stop zurück.
- Beiträge, die Base einsammelt (`TAtlasModuleContributions`, nur von laufenden Modulen):

| Vertrag | Fähigkeit |
|---|---|
| `IAtlasCommandSource` | Befehle der Palette |
| `IAtlasMenuSource` | Atlas-Menü, Untermenü „Atlas“ im Editor, Ansicht › Atlas |
| `IAtlasKeySource` | Tasten |
| `IAtlasAppliesSettings`, `IAtlasFollowsTheme` | Einstellungen übernommen, Thema gewechselt |
| `IAtlasHoverValueSource` | Werte im Tooltip |
| `IAtlasTakenActions` | übernommene IDE-Aktionen |
| `IAtlasGutterLayer`, `IAtlasOverviewBookmarks` | Rinne und Übersichtsleiste |
| `IAtlasBuildVerdictListener`, `IAtlasTestRunner` | bewertete Builds, Tests ausführen |
| `IAtlasBulkFixer` | Sammelkorrektur in „Atlas-Prüfung“ |
| `IAtlasSettingsSection` | Abschnitt im Optionsdialog (`Atlas.IDE.Base.Foundation.SettingsSections`) |

- Einstellungen im Optionsdialog: `IAtlasSettingsSection` (`Atlas.IDE.Base.Foundation.SettingsSections`) über `GScope.Provide`. `AreaId` ist der Bereich (`x-area`); ohne Reiter dieses Bereichs legt die Seite einen an. In `Build` nimmt der Abschnitt die Bausteine von `IAtlasSettingsSectionHost` (`Atlas.Plugin.Settings.Contract.SectionHost`, im Framework, weil ihn auch die Grundklasse der Abschnitte braucht): Überschrift, Hinweis, Schalter, Zahl, Text und Auswahl an einem Schlüssel (`x-key`, Base lädt und speichert sie) und eigene Zeilen (`AddRow` mit den Schlüsseln, die der Abschnitt darin selbst über `IAtlasSettingsValues` in `Load`/`Save` liest und schreibt). Die Seite bindet Punkt, Zurücksetzen, Unterpunkt und Sperre an ihre eigenen Zeilen, nie an Elemente des Moduls; diese gibt das Modul in `Close` frei. Geht das Modul, schließt die Seite den Abschnitt; die Werte bleiben in der Ablage. Über die Package-Grenze gehen dabei VCL-Steuerelemente (gemeinsame VCL), im Vertrag als `TComponent` genannt, damit die Foundation kein Framework einbindet; der Abschnitt wandelt sie mit `as` um. Klassen aus Atlas-Packages gehen nie hinüber.
- Einstellungen, die nur ein Modul liest, haben ihr Feld in einer Unit des Moduls (`Atlas.IDE.<Modul>.….Settings`, Vorlage `Atlas.IDE.Welcome.Shell.Settings`): ein Record nur mit Feldern (`TAtlas…Values`) und eine Ableitung von `TAtlasModuleSettings<T>` (`Atlas.Plugin.Settings.ModuleSettings`) mit `Exchange` (`AIo.Flag('Name', …)`) und bei Bedarf `Normalize`; `Defaults` (aus dem Schema), `Current`, `Stored`, `From`, `StoreIn` und `Update` bringt die Basisklasse mit. Die Unit liegt in der Rolle, die liest: `<Feature>.Settings`, `<Feature>.Hosting.Settings` (nur Hosting des Features, ggf. auch die Shell) oder in der Host-Rolle Shell (`Atlas.IDE.<Modul>.Shell.Settings`); ein Feature mit Lesern in Hosting und Root hat zwei Units. Lesen Host-Adapters mit, steht der Record in der Host-Rolle Foundation und die Shell reicht ihnen den Zugriff im Konstruktor hinein (`Atlas.IDE.Welcome.Foundation.Settings`). `TAtlasPluginSettings` trägt die Werte nur nach Namen mit (`TAtlasModuleValues`; Namen, Arten und Vorgaben aus dem Katalog), damit Ablage, Export, Zurücksetzen, Schnellschalter und Optionsseite auch ohne das Modul vollständig sind. Das Modul meldet seine Grenzen mit `GScope.Own(TAtlas…Settings.AddRule)` an. Was Base oder ein zweites Modul liest, bleibt in `Atlas.Plugin.Settings.Values.<Bereich>`. Eine neue Einstellung des Moduls ändert so nur Schema, Modul-Unit und Abschnitt; `Tools/Update-ConfigDoc.ps1` prüft, dass jeder Name in genau einem `Exchange` steht.
- Base baut nur die eigenen Einstellungen. Alles, was einem Modul gehört (Modulschalter und die Einstellungen darunter), baut das Modul als Abschnitt im Hosting des Features, dem sie gehören (`Atlas.IDE.<Modul>.<Feature>.Hosting.SettingsSection`, Vorlage `Atlas.IDE.Help`), abgeleitet von `TAtlasOptionsSection` (`Atlas.Vcl.Options.Section`, kennt Base nicht): `BuildRows` mit `ModuleSwitch`, `Switch`, `Number`, `Line`, `Key`, `Choice` und den eigenen Zeilen `Own…`; die Composition meldet ihn mit `TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlas…Section)` an (`Atlas.IDE.Base.Core.SettingsSection`; je Optionsseite ein neuer Abschnitt), mit `ProvideFrom`, wenn er Dienste im Konstruktor braucht. Der Adapter setzt `IAtlasSettingsSection` um und nennt das Modul des Scopes als Besitzer. Mehrere Features teilen sich eine Seite, indem jedes seinen Abschnitt mit derselben `AreaId` hat; die Reihenfolge der Anmeldung bestimmt die der Zeilen. `AreaId` ist die Seite (`x-page`, z. B. „Compiler“) oder der Bereich (`x-area`); die Seite hat Vorrang. Wege zu Einstellungen eines anderen Moduls zeigt ein Abschnitt erst in `WindowReady` und nur, wenn `IAtlasSettingsSectionHost.Shows` die Zeile findet.
- Knoten je Package (#1903): Unter Tools › Optionen › Atlas stehen die Übersicht „Atlas“ (Stand der Packages, Suche), „Module“ mit „Base“ und je angemeldetem Modul ein Knoten (`Atlas.IDE.Base.Settings.Hosting.ModuleNodes`, alphabetisch, An- und Abmelden zur Laufzeit), dann Snippets, Tastenkonflikte, Server. Jeder Knoten zeigt dieselbe Optionsseite, gefiltert auf seinen Besitzer (`TAtlasSettingsNodeScope`): Zeilen aus Abschnitten gehören dem Knoten ihres Abschnitts, übrige Einstellungen dem Modul ihres Modulschalters (`x-module` über die Hauptschalter), alles andere Base. Gespeichert werden nur die Änderungen eines Knotens (`TAtlasSettingsMerge`), damit zwei Knoten sich nicht überschreiben. Ändern beide dieselbe Liste aus Objekten mit `id` (eigene Kacheln, #3807), führt `TAtlasSettingsBatch` sie je Eintrag zusammen (`TJsonMerge`); bei anderen Werten gilt der spätere Knoten.
- Regel X, Einstellungen über Modulgrenzen: Der Eigentümer einer Einstellung baut, lädt und speichert sie. Braucht sie ein anderes Modul, um zu wirken (Branches zu Issues brauchen die Versionsverwaltung), bleibt sie beim Eigentümer und erscheint nur, wenn der Vertrag des anderen Moduls in der Registry bereitsteht (Unterpunkt „Versionsverwaltung“ des Trackers). Gehört sie sichtbar zu einem anderen Modul (Kacheln auf der Willkommensseite), liefert der Eigentümer sie über dessen Vertrag (`TAtlasWelcomeTileInfo.SwitchKey`, `SettingsKey`), und das andere Modul zeigt sie, ohne den Schlüssel zu kennen. Für Abschnitte, die ganz im Knoten eines anderen Moduls stehen sollen, gibt es `IAtlasSettingsContribution` (Gastgeber = Besitzer des Vertrags `HostContract`); fehlt der Gastgeber, baut die Seite den Abschnitt nicht. Die Werte bleiben in jedem Fall gespeichert.
- Größere Abschnitte teilt das Modul wie der Tracker (`Atlas.IDE.Tracker.Issues.Hosting.SettingsSection`): Regeln und Zeilen der Tabellen ohne VCL in `Internals` (`Atlas.IDE.Tracker.Issues.Internals.SettingsTables`, mit FPC testbar; Lesen und Schreiben über Methodenreferenzen), je Tabelle bzw. Gruppe ein Teil mit einem View-Record seiner Steuerelemente (`Atlas.IDE.Tracker.Issues.Hosting.Settings*`), Bausteine der Zeilen in `SettingsRows`, Haken zur IDE in einer Hakenklasse, die die Shell setzt; Tabellen und Regeln bekommt der Abschnitt im Konstruktor. Der Abschnitt selbst fügt nur zusammen. So bleiben Klassen, Methoden und Units unter den Grenzen der Metriken.
- Dienste von Base über `TAtlasIdeHost` (`Atlas.IDE.Base.Core.Host`): laufende bzw. gestartete Sitzung, Meldungsansicht, Warnung, Log, Statusfeld, Compile-Ereignisse. Serverbefehle laufen über `RunCommandAsync` (der eine Hintergrundbefehl), `RunServerCommandAsync` (nebenläufig) und `RunRequestAsync`. Die Antwort kommt im Hauptthread und nur bei offenem Scope (`TAtlasModuleAnswer`). Den Abbruch einer Anfrage fragt der Faden von Base ebenfalls dort ab: Nach dem Abmelden ist sie abgebrochen, und er hält keinen Rückruf des Moduls mehr. Code eines Moduls läuft nach dem Abmelden in keinem Faden mehr.
- Die Willkommensseite ist das Modul `atlas.welcome` (`Atlas.IDE.Welcome.Shell.Composition`); andere Module erreicht sie nur über Verträge (`Atlas.IDE.Welcome.Shell.Neighbors`), ihre Menüeinträge kommen über `IAtlasMenuSource`, Kacheln anderer Module über `Atlas.IDE.Base.Foundation.WelcomeTiles`.
- Verträge zwischen Modulen liegen in der Foundation von Base (`Atlas.IDE.Base.Foundation.*`, `Source/Foundation`): `ModuleContributions` (Befehle, Menüeinträge, Tasten und Hörer laufender Module für Features von Base, die die Registry nicht sehen), `HostServices` (Dienste des Hosts für Features: Meldungen, Log, Serversitzung und -befehle, aktive Projektdatei; die Shell holt sie aus der Registry und reicht sie hinein), `Results` (auch Listen mit Kennungen über `IAtlasResultsItems`), `BuildTools`, `BuildPipeline`, `Tests`, `DebugReport`, `Rules`, `Help` (F1-Hilfe: Base meldet über `IAtlasHelpProvider` Regel, Einstellung oder Fenster unter dem Fokus, das Modul `Atlas.IDE.Help` zeigt die Seite; ohne Modul bleibt F1 bei der IDE), `WelcomeTiles` (Kacheln anderer Module auf der Willkommensseite: das Modul stellt `IAtlasWelcomeTile` bereit, die Seite gibt dessen Ansicht das Fenster-Handle der Inhaltsfläche eines Bereichsrahmens (`Place` mit Lage und Skalierung), das Modul legt sein Steuerelement selbst hinein und gibt es mit der letzten Referenz frei; die Seite lässt die Ansicht los, sobald das Modul die Kachel zurückzieht; die Seite stellt `IAtlasWelcomeBoard` und `IAtlasWelcomeProjects` bereit), `SelfTest` (Prüfpunkte für den Selbsttest, #3638: ein Modul stellt `IAtlasSelfTestSource` mit lesenden Prüfpunkten bereit, etwa `completion.items` oder `problems.forFile`; das Modul `Atlas.IDE.SelfTest` liest sie über die Registry und wartet auf Bedingungen statt auf Pausen; ohne dieses Modul kostet die Anmeldung nur einen Eintrag), `ModuleCycle` (Module in der laufenden IDE ab- und wieder anmelden, späte Aufrufe zählen und mit vorher vergleichen, #3926: Base stellt `IAtlasModuleCycle` bereit), `FaultInjection` (Störfälle für den Selbsttest, #4013: das Modul `Atlas.IDE.SelfTest` stellt `IAtlasFaultInjection` nur während eines Szenarios bereit, Base fragt es und stellt danach die Sicherungen zurück; Base stellt `IAtlasServerFault` bereit), `KnownErrors` (bekannte Fehler beim Exception-Halt, #2460: der Tracker stellt `IAtlasKnownErrors` bereit, sucht im Hintergrund und führt die Knöpfe aus, der Debugger stellt `IAtlasKnownErrorsView` bereit und zeigt die Treffer in der Exception-Leiste; ohne eines der Module bleibt die Leiste unverändert), `IssueDrafts` (Fehler-Issue aus einer Exception, einem Absturz- oder Leckbericht, #2643: der Tracker stellt `IAtlasIssueDrafts` bereit und öffnet „Issue anlegen“ vorbelegt, der Debugger liefert nur Exception, Stapel und Stand des Programms und zeigt seine Zeile „Issue anlegen …“ nur, solange ein Anbieter angemeldet ist). Base ruft einen Befehl eines Moduls nur über dessen Id auf (`RunModuleCommand`).
- Texte: eigene Tabelle `Atlas.IDE.<Modul>.Shell.Texts` bzw. `Atlas.IDE.<Modul>.<Feature>.Hosting.Texts` mit `TAtlas<Modul>TextId` und `TAtlas<Modul>Strings.Text/Fmt` für Texte, die nur das Modul braucht; brauchen auch Core oder Adapters diese Texte, liegt die Tabelle in Core (`Atlas.IDE.Welcome.Core.Texts`); die Sprache liest jeder Aufruf aus `TAtlasStrings.Language` (Base). Gemeinsam genutzte Texte bleiben in `Atlas.Plugin.Localization.Strings`. Texte nur einer Unit stehen dort neben dem Code: `cTexts: array[TXyzText] of TAtlasUiText` mit `De` und `En`, gelesen mit `cTexts[Id].Text` bzw. `.Fmt([…])`, angemeldet mit `TAtlasTextLanguage.AddTable`, im Server `array[…] of TAtlasText` mit `TAtlasTextTables.Add`; `pwsh Tools/Check-TextTables.ps1` meldet eine Tabelle ohne Anmeldung und abweichende Platzhalter (#4340).
- Tests: jede Testklasse einer Unit des Moduls trägt `[Category('<Package>')]`, z. B. `[Category('Atlas.IDE.Debugger')]`; `Check-TestCoverage` prüft das. Die Tests eines Moduls laufen allein mit `--include:Atlas.IDE.Debugger`.

## Threading-Modell

### Server

Der Ablauf einer Anfrage mit Lese-Thread, `Run`-Thread und Thread-Pool steht oben unter „Ablauf einer Anfrage“. Dazu kommen:

- **Indexaufbau:** je Arbeitsbereich ein Hintergrund-Thread (`TIndexService`). Mehrere Aufbauten (Projekte einer Projektgruppe) laufen über einen gemeinsamen `TIndexScheduler` nacheinander und stufenweise: erst die Projektdateien aller Projekte, dann die Units der Suchpfade, zuletzt die Bibliothek; das aktive Projekt zuerst (#648). Ein neuer Aufbau bricht den laufenden ab und wartet auf ihn.
- **Nachladen einzelner Units:** `EnsureUnit` parst im Thread der Anfrage, ohne globale Sperre und ohne auf den Scheduler zu warten (#617). Eine Sperre schützt nur den Zugriff auf den Builder und zählt seine Nutzer; ein neuer Aufbau gibt den alten Builder erst frei, wenn ihn niemand mehr nutzt.
- **Lesen des Index:** `TSymbolIndex` schützt seine Wörterbücher mit einer `TCriticalSection`, hält sie aber nur für Nachschlagen und für das Kopieren eines Schnappschusses; Durchläufe über alle Symbole laufen auf dem Schnappschuss ohne Sperre (#647). `AddUnit` ersetzt eine Unit vollständig, Leser sehen nie einen halben Stand. `Units` ist ein bis zur nächsten Änderung geteilter, nur lesbarer Schnappschuss; `UnavailableUnits` liefert die Units ohne Datei. Unit-Namen werden außerhalb der Hauptsperre unter einer eigenen Pool-Sperre interniert. Der Namensindex der Import-Vorschläge (`TImportNames`) ist ein unveränderlicher Schnappschuss mit Generation.
- **Dokumente:** Momentaufnahmen aus `IDocumentStore` ändern sich nie und dürfen in jedem Thread gelesen werden.
- **Mehrere Serverinstanzen:** Eine Sperrdatei je Cache (`<cache>.lock`) lässt nur die erste Instanz schreiben; die anderen warten begrenzt und laden deren Stand (#62). Den gemeinsamen Bibliotheks-Cache sperrt ein Aufbau nur zum Schreiben (`IIndexFileSystem.TryLockWrite`, dieselbe Sperrdatei), liest unter der Sperre den aktuellen Stand und ergänzt ihn; so überschreibt kein Projekt die Ergänzungen eines anderen. Nicht geschriebene Caches meldet `TIndexService.OnCacheNotWritten`.

### IDE-Plugin

- **Hauptthread der IDE:** Open Tools API, VCL, Editor-Zeichnungen und alle Einstiegspunkte. Jeder Einstiegspunkt läuft über `TAtlasGuard` (#493), damit keine Ausnahme in die IDE gelangt.
- **Lese-Thread des LSP-Clients:** liest die Ausgabe des Servers und ordnet Antworten zu. Anfragen des Servers (`workspace/applyEdit`, Refresh) und Teilergebnisse kommen dort an; was die IDE anfasst, geht über `TAtlasMainThread.Queue` in den Hauptthread.
- **Datenquellen im Hintergrund:** Vervollständigung, Parameter-Hint und Probleme holen ihre Daten in eigenen Threads (`Atlas.IDE.Editor.Completion.Internals.Async`); ein Ergebnis gilt nur, wenn die Anfrage noch aktuell ist. Was der Hauptthread synchron braucht, läuft über `TAtlasTimeLimit` in einem Arbeiter-Thread mit hartem Zeitlimit (Standard 200 ms). Was im Zeitlimit-Arbeiter läuft (`Prepare`, Sitzungsfunktion der Quellen), fasst weder VCL noch Open Tools API an und startet keinen Server: Die Quellen bekommen nur eine laufende Sitzung (`RunningSession`); `EnsureSession` und `StopSession` kehren außerhalb des Hauptthreads sofort zurück. Gestartet wird an den Einstiegspunkten im Hauptthread.
- **Einreihen in den Hauptthread:** Im Plugin nur über `TAtlasMainThread` (geprüft durch `Tools/Check-MainThreadQueue.ps1` und die Regel `queue-nil-in-package`, #943), nie `TThread.Queue(nil, …)` oder `TThread.ForceQueue(nil, …)`. Threads mit eigener Lebensdauer, die ihre Einträge beim Beenden selbst entfernen (`Problems.Adapters.Server`, `Build.Target`, `Vcs.Worker`, `Updates.Check`, Watchdog), bleiben bei `Queue` am eigenen Thread mit `RemoveQueuedEvents`.
- **Wächter:** Der Einfrier-Wächter (#501) misst den Hauptthread aus einem eigenen Thread, erst wenn die Nachrichtenschleife nach dem Laden frei ist (die Startzeit samt Anteilen meldet die Composition); die Update-Prüfung (#495) fragt in einem Hintergrund-Thread und liefert per `Queue` am eigenen Thread.
- **Versionsverwaltung (#571):** git und svn laufen nur über `TAtlasBackgroundJobs` (bzw. `TAtlasIdeVcs.Run`) in eigenen Threads; das Ergebnis kommt per `Queue` am eigenen Thread in den Hauptthread. Der Prozessläufer lehnt den Hauptthread ab, beendet den Prozess nach dem Zeitlimit und sobald der Thread beendet wird oder `TAtlasShutdown` signalisiert.
- **Beenden:** `TAtlasShutdown` ist das gemeinsame Abbruchsignal. Jedes Warten in einem Hintergrund-Thread hört darauf, sodass beim Entladen des Packages alle Threads innerhalb einer Sekunde enden. Direkt nach dem Signal hält `TAtlasMainThread.Stop` die Einreihungen in den Hauptthread an.

## Symbolindex

Datenstrukturen (`Atlas.Common.Index.Contract`):

- `TUnitIndex` je Datei: Unit-Name, Dateiname, Zeitstempel, Inhalts-Hash, uses-Listen aus interface und implementation, Symbole, Include-Dateien mit Zeitstempeln (#264, #617), Merker für Bibliothek, kompakte Form und initialization/finalization (#284), Deklarationen aus inaktiven Zweigen getrennt in `Unavailable` (#476) und die Verwendungen der Bezeichner (`Usages`, nach Name sortiert, nur Projekt-Units mit `index.usages`, #492).
- `TIndexSymbol`: Name, Container (umgebender Typ, `''` auf Unit-Ebene), Art (`TIndexSymbolKind`), Bereich der ganzen Deklaration und des Namens, `InInterface`, Sichtbarkeit, Vorfahren (Klassen und Interfaces) bzw. Zieltyp (Helfer), deklarierter Typ mit Typargumenten, Typparameter, Parameterzahl und -typen, Default-Property, virtuell, Include-Datei, Bedingung des `{$IFDEF}`-Zweigs, Signatur als eine Zeile, Direktiven und XMLDoc-Kurztext (#492).
- `TIndexUsage`: Name und alle Stellen in der Unit.
- Rümpfe und lokale Deklarationen stehen nicht im Index. Wer sie braucht (Namensauflösung lokaler Variablen, Kontrollfluss), parst die Datei bei Bedarf.

Speicher (`TSymbolIndex`): ein Wörterbuch Dateischlüssel → `TUnitIndex` und eines Unit-Name → Dateischlüssel, beide unter einer `TCriticalSection`; eine Generation zählt jede Änderung. Die Suche nach Namen und Nachfahren läuft linear über einen Schnappschuss aller Units. Gleiche Zeichenketten legt `TStringPool` nur einmal ab. Übersteigt der geschätzte Bedarf die Speichergrenze (`memoryBudgetMb`, Standard 768 MB, #185), lagert der Index zuerst die Verwendungen aus (sie bleiben im Cache, `TIndexService.UsagesOf` lädt sie nach), dann hält er Bibliotheks-Units und zuletzt Projekt-Units kompakt (nur interface-Symbole).

Namensindex (`TImportNames`, #617): flache Liste der importierbaren Symbole (interface, oberste Ebene) mit einer Zeichenmaske je Name, Projekt-Units vor der Bibliothek. Die Vervollständigung prüft damit Units, die noch nicht in den uses stehen, ohne bei jeder Anfrage alle Symbole unscharf zu vergleichen.

Aufbau (`TIndexBuilder`, `TIndexService`): Der Hintergrund-Thread liest den Cache (zunächst nur die Köpfe), indiziert die Projektdateien und danach referenzierte Units über den `TUnitFileResolver`, rekursiv nur, was in einer uses-Liste vorkommt. Ein Cache-Eintrag gilt weiter, wenn Zeitstempel oder Hash passen; die Symbole einer Unit dekodiert der Builder erst bei der Übernahme. `ApplyChanges` übernimmt Änderungen von außen, `EnsureUnit` indiziert eine Unit nachträglich im aufrufenden Thread.

## Cache-Format

Ablage (`Atlas.Common.Index.CacheDirectory`, #184, #492):

```text
%LOCALAPPDATA%\Atlas\Index\<IDE-Version>\<Projekt-Hash>\index-<Format>.atlasidx
%LOCALAPPDATA%\Atlas\Index\<IDE-Version>\Bibliothek\<Hash>\index-<Format>.atlasidx   (RTL, VCL, FMX je Plattform)
```

`TIndexCache` schreibt ein Binärformat mit String-Tabelle (Formatversion: `TIndexCache.FormatVersion`; das Plugin liest das Format für die Suche der Willkommensseite selbst, `TAtlasWelcomeIndexFiles.cFormatVersion`, #760):

```text
Kopf:       'ATLASIDX' Version Prüfsumme (4 Byte, FNV-1a über alles dahinter)
Texte:      Anzahl, je Text Bytelänge + UTF-8 (Nummer 0 = '')
Units:      Anzahl, je Unit Kopf (Name, Datei, Zeitstempel, Hash, Merker, uses, Includes mit Zeitstempeln,
            Präfixzählung, Hinweise im Unit-Kopf samt Grund ab Format 21, Symbolzahlen), Symbolblock
            mit Länge, Verwendungsblock mit Länge
Symbol:     Verweise in die Texttabelle, Positionen, Merker, Vorfahren, Typen, Parameter, Bedingung,
            Signatur, Direktiven, Kurztext, Verweise des inline-Rumpfs (ab Format 20, #1017)
Verwendung: Name, Anzahl, je Stelle Zeilenabstand zur vorigen und Spalte
```

- Zahlen sind Varints (vorzeichenbehaftete per ZigZag); Texte stehen nur einmal in der Tabelle und teilen sich nach dem Laden eine Instanz.
- `ReadEntries` liest nur die Köpfe. Die Symbole einer Unit dekodiert `Expand` erst, wenn der Builder die Unit übernimmt; Verwendungen bleiben bei knappem Speicher in der Datei.
- Beim Start gilt ein Eintrag, solange Zeitstempel oder Hash zur Datei passen (bei Units mit Includes auch deren Zeitstempel); sonst wird die Datei neu eingelesen.
- Eine falsche Prüfsumme, eine abgeschnittene Datei, eine andere Version oder ein früheres Format (JSON, Zeilenformat, `index-*.json`) verwirft den Cache mit dem Grund im Protokoll (`OnCacheRejected`); der Aufbau liest still neu. Ändert sich `TIndexSymbol`, steigt `FormatVersion`. Die Konstante des Plugins muss mitziehen; `TAtlasWelcomeIndexFilesTests.FormatVersionMatchesServer` prüft das.
- Geschrieben wird nur, wenn etwas neu eingelesen wurde oder Units weggefallen sind. Der Ordner wird auf eine Höchstgröße begrenzt (`index.cacheMaxMb`), am längsten nicht benutzte Caches zuerst (`TIndexCacheHousekeeping`); „Index löschen“ (`atlas.server.clearIndex`) und `--clear-cache` leeren ihn samt Namensindex der Bibliothek (`*.atlasnames`), den das Aufräumen sonst in Ruhe lässt.
- Aufräumen beim Laden eines Projekts (#905): Neben jedem Projekt-Cache stehen `projekt.txt` (Projektdatei, sonst Arbeitsordner) und `benutzt.stamp` (letzte Benutzung, auch beim Bibliotheks-Cache). Caches, deren Herkunft nicht mehr existiert, gehen (`index.removeOrphans`; Caches ohne `projekt.txt` prüfen ihre Projekt-Units und tragen die Herkunft nach; fehlt das Laufwerk, bleibt der Cache), ebenso `index-*.json` im alten Format und `build-*.json` gelöschter Projekte. Caches, die länger als `index.cacheMaxAgeDays` Tage nicht benutzt wurden, gehen auch. Eigene und gesperrte Caches bleiben immer.

## Geplante Zuordnung der Bausteine

Vorschlag, wird mit den jeweiligen Issues verfeinert:

| Baustein | Ort | Begründung |
|---|---|---|
| Dokumentverwaltung, Lexer, Parser, Präprozessor, Symbolindex, Namensauflösung, Prüfregeln, DFM-Parser | `Atlas.Common` | reine Textverarbeitung |
| Delphi-Installationen und Bibliothekspfade aus der Registry (#14, #47) | `Atlas.Windows` | Registry |
| Compiler- und MSBuild-Aufruf (#40) | `Atlas.Windows` | Prozesse, `rsvars.bat` |
| Debug-Adapter, Windows-Debug-API (#75) | `Atlas.Windows` | Windows-API |
| LSP-Methoden (Navigation, Hover, Code-Aktionen …) | `AtlasServer`, Hosted-Features | Fachcode des Servers |
| Einstiegspunkt, Komposition | `AtlasServer`, Shell | Host |
