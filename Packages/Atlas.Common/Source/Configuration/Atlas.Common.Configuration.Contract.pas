/// <summary>Contract des Platform-Features Configuration: die Einstellungen aus atlas.json und der globalen
/// settings.json als Werte.</summary>
/// <remarks>
/// Contract des Platform-Features Configuration: die Einstellungen aus
/// atlas.json im Projektordner.
///
/// Beispiel:
///   {
///     "delphiVersion": "37.0",
///     "language": "de",
///     "project": "App.dproj", "config": "Debug", "platform": "Win64",
///     "rules": { "unused-variable": "warning", "with-statement": { "severity": "off" } },
///     "exclude": ["ThirdParty/**", "Generated/*.pas"],
///     "format": { "indent": 2 }
///   }</remarks>
unit Atlas.Common.Configuration.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract;

const
  /// <summary>Eingebaute Regelprofile (#146).</summary>
  cBuiltinProfileNames: array[0..4] of string = ('standard', 'fast', 'strict', 'security', 'style');
  /// <summary>Obergrenze von checkThreads und --threads (#2952).</summary>
  cMaxCheckThreads = 64;

type
  /// <summary>Umbenannte Regelkennungen (#910): Konfiguration und Unterdrückungen mit der
  /// früheren Kennung wirken weiter auf die Regel unter ihrer neuen.</summary>
  TRuleIdAliases = record
  public const
    cFormerIds: array[0..1] of string = ('recursive-property-accessor', 'owned-field-not-freed');
    cCurrentIds: array[0..1] of string = ('setter-recursion', 'field-not-freed');
  public
    /// <summary>Heutige Kennung zu AId; AId selbst, wenn sie nicht umbenannt wurde.</summary>
    class function Current(const AId: string): string; static;
  end;

  TRuleSetting = record
    Id: string;
    Severity: TRuleSeverity;
    /// <summary>Weitere Optionen der Regel als JSON-Objekt (Text), sonst ''.</summary>
    Options: string;
    /// <summary>Optionen der Regel AId aus ARules (Groß-/Kleinschreibung egal), sonst ''.</summary>
    class function OptionsOf(const ARules: TArray<TRuleSetting>; const AId: string): string; static;
  end;

  /// <summary>Regelprofil (#146): eingebaut (standard, fast, strict, security, style) oder
  /// eigenes aus "profiles", das ein eingebautes erweitern kann.</summary>
  TRuleProfile = record
    Name: string;
    /// <summary>Eingebautes oder eigenes Profil als Grundlage, '' = standard.</summary>
    Extends: string;
    /// <summary>Nur Regeln dieser Kategorien (bug, vulnerability, code-smell, security-hotspot); leer = alle.</summary>
    Categories: TArray<string>;
    Rules: TArray<TRuleSetting>;
  end;

  /// <summary>Pfadregel (#146): Schweregrade für Dateien, die eines der Muster treffen.
  /// Die Regel-ID "*" steht für alle Regeln.</summary>
  TPathOverride = record
    Files: TArray<string>;
    Rules: TArray<TRuleSetting>;
  end;

  {$SCOPEDENUMS ON}
  TKeywordCase = (Preserve, Lower, Upper);
  /// <summary>Schlüssel im Block "format", die ausdrücklich gesetzt sind.</summary>
  TFormatKey = (IndentSize, UseTabs, KeywordCase, TrimTrailingWhitespace, InsertFinalNewline,
    SpaceAroundAssignment, SpaceAfterComma, EndOfLine, MaxLineLength);
  /// <summary>Stellung von begin bzw. else (#43): wie vorhanden, in eigener Zeile oder in der Zeile davor.</summary>
  TBlockPlacement = (Preserve, NewLine, SameLine);
  {$SCOPEDENUMS OFF}
  TFormatKeys = set of TFormatKey;

  /// <summary>Formatierung (#43). Given sagt, welche Werte aus atlas.json stammen; nur die haben Vorrang vor
  /// .editorconfig. Defaults nennt die Werte, die nur global gesetzt sind (settings.json bzw. Editor-Ebene):
  /// Sie gelten vor den Editor-Optionen, .editorconfig geht ihnen vor.</summary>
  TFormatStyle = record
    IndentSize: Integer;
    UseTabs: Boolean;
    KeywordCase: TKeywordCase;
    TrimTrailingWhitespace: Boolean;
    InsertFinalNewline: Boolean;
    /// <summary>Genau ein Leerzeichen vor und nach :=.</summary>
    SpaceAroundAssignment: Boolean;
    /// <summary>Genau ein Leerzeichen nach Kommas.</summary>
    SpaceAfterComma: Boolean;
    /// <summary>'' = beibehalten, sonst #10 oder #13#10.</summary>
    EndOfLine: string;
    /// <summary>charset aus .editorconfig in Kleinschrift (utf-8-bom, utf-8, latin1 …); '' = nicht angegeben. Nur
    /// die Dateiformat-Prüfung wertet es aus (#4055).</summary>
    Charset: string;
    /// <summary>Einrückung aus der Blockstruktur statt aus der vorhandenen Zeile (#43).</summary>
    Reindent: Boolean;
    /// <summary>begin nach then, else und do (#43).</summary>
    BeginPlacement: TBlockPlacement;
    /// <summary>else nach end (#43).</summary>
    ElsePlacement: TBlockPlacement;
    /// <summary>Längere Zeilen umbrechen (#43); 0 = nie.</summary>
    MaxLineLength: Integer;
    /// <summary>:= untereinander stehender Zuweisungen ausrichten (#43).</summary>
    AlignAssignments: Boolean;
    /// <summary>Typen bzw. = untereinander stehender Deklarationen ausrichten (#43).</summary>
    AlignDeclarations: Boolean;
    /// <summary>Kommentare am Zeilenende untereinander stehender Zeilen ausrichten (#43).</summary>
    AlignComments: Boolean;
    /// <summary>Beim Formatieren der ganzen Datei die uses sortieren wie /sortuses, ohne zu streichen.</summary>
    SortUses: Boolean;
    Given: TFormatKeys;
    Defaults: TFormatKeys;
    /// <summary>Vorgaben: zwei Leerzeichen, keine Tabs, Schreibweise der Schlüsselwörter erhalten, Leerraum am
    /// Zeilenende entfernen, Leerzeichen um := und nach Komma, neu einrücken; Platzierung von begin und else erhalten,
    /// nichts ausrichten oder sortieren, keine Zeilengrenze, Zeilenende und Zeichensatz unverändert.</summary>
    class function Default: TFormatStyle; static;
    /// <summary>Eine Einrückstufe: Tab, IndentSize Leerzeichen oder (ohne Größe) zwei Leerzeichen.</summary>
    function IndentUnit: string;
  end;


  /// <summary>Geschützte Datei aus assistants.protected (#2608): KI-Assistenten dürfen Dateien, auf die Path passt,
  /// nicht ändern.</summary>
  TProtectedPath = record
    /// <summary>Glob relativ zum Ordner der Konfiguration (*, **, ?), "/" oder "\".</summary>
    Path: string;
    /// <summary>Grund, den der Assistent bei der Ablehnung liest.</summary>
    Reason: string;
    /// <summary>Richtiger Weg statt der Änderung; '' ohne.</summary>
    Use: string;
  end;

  /// <summary>Gelesener Abschnitt eines Features. Die Konfiguration trägt ihn nur mit; Typ, Vorgaben und Leser kennt
  /// das Feature, das ihn auswertet (TConfigurationSections, TConfigurationPart).</summary>
  IConfigurationPart = interface
    ['{6E0B7C52-6B7D-4C0B-9C5E-0D7B1F6A43A1}']
    /// <summary>Schlüssel der obersten Ebene von atlas.json, z. B. "mcp".</summary>
    function Section: string;
  end;

  TServerSettings = record
    /// <summary>Gelesene Abschnitte der Features; Zugriff über TConfigurationPart. Ein Abschnitt fehlt, solange ihn
    /// keine Ebene nennt; dann gelten die Vorgaben des Features.</summary>
    Parts: TArray<IConfigurationPart>;
    /// <summary>Delphi-Version als BDS-Version der Registry, z. B. "37.0" (Produktnummern wie "12" werden
    /// beim Lesen umgerechnet, siehe BdsVersionOf); '' = passend zur ProjectVersion der .dproj, sonst neueste
    /// installierte (#47).</summary>
    DelphiVersion: string;
    /// <summary>Stelle des Werts von "delphiVersion" in der gelesenen Datei, für die Warnung, wenn diese
    /// Version nicht installiert ist (#47); leer ohne Angabe.</summary>
    DelphiVersionRange: TTextRange;
    /// <summary>Älteste Delphi-Version, mit der das Projekt übersetzen muss, als BDS-Version wie DelphiVersion
    /// (#1126); '' = keine. Sprachmerkmale neuerer Versionen meldet die Regel language-feature, und Code-Aktionen
    /// erzeugen sie nicht (TLanguageFeatures.LanguageLevel).</summary>
    MinDelphiVersion: string;
    /// <summary>Sprache der Meldungen (#1458), "de" oder "en"; '' = wie der Client (initialize.locale), sonst
    /// Englisch (TAtlasLocale.Resolve).</summary>
    Language: string;
    /// <summary>Vorgabe-Codepage für Dateien ohne BOM, wenn die Erkennung nicht entscheidet (#121);
    /// 65001 = UTF-8 (Standard), sonst eine ANSI-Codepage wie 1250.</summary>
    DefaultEncoding: Integer;
    /// <summary>Projektdatei relativ zum Ordner der Konfiguration; '' = automatisch suchen.</summary>
    Project: string;
    Config: string;
    Platform: string;
    Rules: TArray<TRuleSetting>;
    /// <summary>Aktives Regelprofil im Editor, '' = standard (#146).</summary>
    Profile: string;
    /// <summary>Regelprofil der Kommandozeile, '' = wie Profile.</summary>
    CliProfile: string;
    /// <summary>Eigene Profile aus "profiles".</summary>
    Profiles: TArray<TRuleProfile>;
    /// <summary>Pfadregeln aus "overrides"; spätere Einträge haben Vorrang.</summary>
    Overrides: TArray<TPathOverride>;
    /// <summary>Test-Units und Testprojekte (DUnit, DUnitX) nicht prüfen.</summary>
    ExcludeTests: Boolean;
    /// <summary>Regelprofil für Test-Units und Testprojekte, '' = wie Profile.</summary>
    TestProfile: string;
    /// <summary>Treffer unter dieser Konfidenz werden ausgeblendet; Vorgabe Medium.</summary>
    MinConfidence: TRuleConfidence;
    /// <summary>"minConfidence" steht ausdrücklich in der Konfiguration und geht dem Profil vor (#146).</summary>
    MinConfidenceGiven: Boolean;
    /// <summary>fix.minConfidence (#1352): Untergrenze der Konfidenz für Sammelkorrekturen; Vorgabe High.</summary>
    FixMinConfidence: TRuleConfidence;
    /// <summary>Glob-Muster relativ zum Ordner der Konfiguration (*, **, ?).</summary>
    Exclude: TArray<string>;
    /// <summary>Anweisungsdateien für KI-Assistenten relativ zu atlas.json (assistants.instructions.file, #2615);
    /// Vorgabe AGENTS.md.</summary>
    AssistantsInstructionFiles: TArray<string>;
    /// <summary>Pflicht-Prüfbefehle im Abschnitt der Anweisungen (assistants.instructions.checks, #2615).</summary>
    AssistantsInstructionChecks: TArray<string>;
    /// <summary>Dateien, die KI-Assistenten nicht ändern dürfen (assistants.protected, #2608).</summary>
    AssistantProtected: TArray<TProtectedPath>;
    /// <summary>Formatierungsstil als JSON-Objekt (Text), sonst ''.</summary>
    Format: string;
    /// <summary>Projektaufgaben (#900) als JSON-Liste (Text), sonst ''. Ausführen tut sie das Plugin; der Server
    /// prüft nur die Datei.</summary>
    Tasks: string;
    /// <summary>Stufe der Prüfung vor dem Compile je Branch (build.gateByBranch, #2634) als JSON-Objekt (Text),
    /// sonst ''. Auswerten tut sie das Plugin; der Server prüft nur die Datei.</summary>
    BuildGateByBranch: string;
    /// <summary>Quelltextstand als Include-Datei (build.sourceInfo, #2628) als JSON-Objekt (Text), sonst ''. Auswerten
    /// tut es das Plugin; der Server prüft nur die Datei.</summary>
    BuildSourceInfo: string;
    /// <summary>Pflichtdateien je Plattform (deployment.required, #2659) als JSON-Objekt (Text), sonst ''. Nutzen
    /// tut sie die Bereitstellungsprüfung des Plugins über atlas.server.loadedLibraries.</summary>
    DeploymentRequired: string;
    /// <summary>Persönliche Tracker-Verbindungen (issues.connections, #1260) als JSON-Liste (Text), sonst ''.
    /// Nutzen tut sie das Plugin; der Server prüft nur die Datei.</summary>
    IssueConnections: string;
    /// <summary>Persönliche Zuordnung Delphi-Projekt → Tracker-Projekt (issues.projects, #1261) als JSON-Liste
    /// (Text), sonst ''. Nutzen tut sie das Plugin; der Server prüft nur die Datei.</summary>
    IssueProjects: string;
    /// <summary>Benannte Abfragen für „Meine Issues“ (issues.queries, #1262) als JSON-Liste (Text), sonst ''.
    /// Nutzen tut sie das Plugin; der Server prüft nur die Datei.</summary>
    IssueQueries: string;
    /// <summary>Ausgewerteter Block "format" (#43).</summary>
    Formatting: TFormatStyle;
    /// <summary>Schnellbefehl "/uses Unit" nach Enter auswerten (#254); false wirkt wie "uses" in
    /// SlashCommandsDisabled.</summary>
    UsesCommand: Boolean;
    /// <summary>Gerüst des Dokumentationskommentars nach dem dritten "/" und die Code-Aktionen dazu
    /// ("completeBlocks.docComment", #88).</summary>
    CompleteBlocksDocComment: Boolean;
    /// <summary>Hauptschalter der experimentellen Funktionen ("experimental.enabled", global, #834). Aus: Die
    /// Schlüssel mit x-experimental fallen schon beim Zusammensetzen der Ebenen weg
    /// (TConfigurationScopes.Effective), es gelten ihre Vorgaben.</summary>
    ExperimentalEnabled: Boolean;
    /// <summary>Kennzahlen überhaupt ("metrics", global): false schaltet die Code Lens der Kennzahlen und
    /// alle Regeln metric-* ab. Eine Regel, die das Projekt unter "rules" ausdrücklich setzt, gilt trotzdem.</summary>
    Metrics: Boolean;
    /// <summary>"uses aufräumen" (source.organizeImports) sortiert alphabetisch; Vorgabe aus,
    /// weil die Reihenfolge die Initialisierung bestimmt (#182).</summary>
    SortUses: Boolean;
    /// <summary>Mit SortUses: nach Namespace gruppiert statt rein alphabetisch (#284).</summary>
    SortUsesByNamespace: Boolean;
    /// <summary>Mit SortUses: nach Herkunft gegliedert (#2794), Vorrang vor SortUsesByNamespace.</summary>
    SortUsesByOrigin: Boolean;
    /// <summary>Darstellung der Gruppen nach Herkunft (#2794): comments oder lines.</summary>
    UsesGroupStyle: string;
    /// <summary>Units, die "ungenutzte uses entfernen" nie entfernt (#284).</summary>
    UsesKeep: TArray<string>;
    /// <summary>Älteste unterstützte Delphi-Version des Projekts (versions.minimum, #574) wie sie dasteht (Produktname
    /// oder BDS-Version); '' = minDelphiVersion, sonst Delphi 12. obsolete-version-branch meldet Zweige, die für alle
    /// Versionen ab ihr gleich ausfallen.</summary>
    VersionsMinimum: string;
    /// <summary>Obergrenze für den Symbolindex in MB; 0 = unbegrenzt (#185).</summary>
    MemoryBudgetMb: Integer;
    /// <summary>Arbeitsthreads für Prüfläufe über mehrere Dateien (#2952, checkThreads): 1 = einer wie bisher,
    /// 0 = automatisch (Kerne - 1), höchstens cMaxCheckThreads. --threads übersteuert.</summary>
    CheckThreads: Integer;
    /// <summary>Befund-Cache (check.cache, #3957): Prüfläufe übernehmen die Befunde unveränderter Dateien aus dem
    /// letzten Lauf. --no-findings-cache übersteuert.</summary>
    CheckFindingsCache: Boolean;
    /// <summary>Zeitlimit für Anfragen in ms (#283); länger laufende werden abgebrochen.</summary>
    RequestTimeoutMs: Integer;
    /// <summary>Absturzfälle sichern und melden (#1355, server.crashCases).</summary>
    ServerCrashCases: Boolean;
    /// <summary>Sicherheitsnetz: Anfrage nach zwei Abstürzen an derselben Datei überspringen (#1355,
    /// server.crashSkip).</summary>
    ServerCrashSkip: Boolean;
    /// <summary>Statusdatei je Server für AtlasMonitor und get_server_status schreiben (#1901,
    /// server.statusFile).</summary>
    ServerStatusFile: Boolean;
    /// <summary>Port der Statusseite aller Server an 127.0.0.1 (#1902, server.statusPort); 0 = aus.</summary>
    ServerStatusPort: Integer;
    /// <summary>Anonymisiertes Diagnoselog (#647): schreiben, Aufbewahrung in Tagen und lokale
    /// Zuordnung Kurz-ID → Name (nur für die eigene Analyse).</summary>
    DiagnosticsLog: Boolean;
    DiagnosticsLogDays: Integer;
    DiagnosticsLogMapFile: Boolean;
    /// <summary>Unit-Zyklen beim Tippen melden (#896, diagnostics.usesCycleLive): uses-cycle in den Diagnosen des
    /// Editors; die projektweite Prüfung (#64) bleibt davon unberührt.</summary>
    DiagnosticsUsesCycleLive: Boolean;
    /// <summary>Im Editor auch Zyklen mit implementation-Kante, als Hinweis (#896,
    /// diagnostics.usesCycleImplementation).</summary>
    DiagnosticsUsesCycleImplementation: Boolean;
    /// <summary>Auch Units der Delphi-Installation und der Bibliothekspfade prüfen, die zu keinem Projekt gehören
    /// (diagnostics.librarySources); aus = im Editor keine Befunde in RTL, VCL und Komponenten.</summary>
    DiagnosticsLibrarySources: Boolean;
    /// <summary>Umfang des Index (#648): alle Projekte der Projektgruppe, alle Units der Projekt-Suchpfade und
    /// der Bibliotheks- und Suchpfade der Installation; False = nur über uses erreichbare (bisher).</summary>
    IndexProjectGroup: Boolean;
    IndexSearchPaths: Boolean;
    IndexLibraryPaths: Boolean;
    /// <summary>Leichter Namensindex der Bibliothek (#4020): Namen aus dem interface-Teil aller Units der
    /// Bibliotheks- und Browsing-Pfade für die Vervollständigung mit uses-Eintrag; entfällt bei IndexLibraryPaths.
    /// </summary>
    IndexLibraryNames: Boolean;
    /// <summary>Verwendungen der Bezeichner in Projekt-Units mit indizieren (#492, für #470).</summary>
    IndexUsages: Boolean;
    /// <summary>Lücken im Index auswerten (#2993): fehlende Units aus uses im Status des Servers, Hinweis bei
    /// get_diagnostics und check_code, Plakette im Statusfeld der IDE; aus = nichts davon (get_index_coverage und
    /// --index-coverage bleiben).</summary>
    IndexCoverage: Boolean;
    /// <summary>Glob-Muster gegen den vollen Pfad ("/" oder ""), die nicht indiziert werden, z. B.
    /// **/Demos/**.</summary>
    IndexExclude: TArray<string>;
    /// <summary>Aufräumen des Cache-Ordners (#905): Caches gelöschter Projekte löschen, Caches nach so vielen
    /// Tagen ohne Benutzung löschen (0 = aus) und Höchstgröße in MB (0 = ohne Grenze).</summary>
    IndexRemoveOrphans: Boolean;
    IndexCacheMaxAgeDays: Integer;
    IndexCacheMaxMb: Integer;
    /// <summary>Protokoll (#265): Stufe (debug/info/warning/error), Logdatei und Mitschnitt.
    /// Der Server übernimmt sie nicht zur Laufzeit; der Client übergibt sie beim Start als
    /// --log-level, --log und --trace.</summary>
    LogLevel: string;
    LogFile: string;
    TraceFile: string;
    /// <summary>Versionsverwaltung (vcs.provider, #571): "auto", "git", "svn" oder "off".</summary>
    VcsProvider: string;
    /// <summary>Eigener Pfad zu git bzw. svn (vcs.git.path, vcs.svn.path, #1285); '' = automatisch suchen.</summary>
    VcsGitPath: string;
    VcsSvnPath: string;
    /// <summary>Zeitlimit je Aufruf von git bzw. svn in Sekunden (vcs.timeoutSeconds, #1285, 1–300).</summary>
    VcsTimeoutSeconds: Integer;
    /// <summary>Persönliche Art und Hauptbranch je Delphi-Projekt (vcs.projects, #1286) als JSON-Liste (Text),
    /// sonst ''. Nutzen tut sie das Plugin; der Server prüft nur die Datei.</summary>
    VcsProjects: string;
    /// <summary>True, wenn AFileName unter ein Muster aus IndexExclude fällt.</summary>
    function IsIndexExcluded(const AFileName: string): Boolean;
    /// <summary>Vorgaben, wenn keine Konfigurationsdatei existiert.</summary>
    class function Default: TServerSettings; static;
    /// <summary>Älteste unterstützte Version für obsolete-version-branch: versions.minimum, sonst MinDelphiVersion,
    /// sonst '' (die Vorgabe Delphi 12 gilt dann in TSupportedVersions).</summary>
    function SupportedMinimum: string;
    /// <summary>Schweregrad aus der Konfiguration oder ADefault.</summary>
    function RuleSeverity(const ARuleId: string; ADefault: TRuleSeverity): TRuleSeverity;
    /// <summary>True, wenn der Pfad (relativ zum Ordner der Konfiguration, "/" oder "\") ausgeschlossen ist.</summary>
    function IsExcluded(const ARelativePath: string): Boolean;
    /// <summary>True für '', eingebaute Profile und Profile aus "profiles".</summary>
    function IsKnownProfile(const AName: string): Boolean;
    /// <summary>Eigenes Profil aus "profiles".</summary>
    function TryFindProfile(const AName: string; out AProfile: TRuleProfile): Boolean;
  end;

  /// <summary>Fehler oder Warnung beim Lesen der Konfiguration, mit Position in der Datei.</summary>
  TConfigurationIssue = record
    Range: TTextRange;
    Message: string;
    IsError: Boolean;
  end;

  TConfigurationChangedEvent = reference to procedure(const ASettings: TServerSettings);

const
  cConfigurationFileName = 'atlas.json';
  /// <summary>Name vor der Umbenennung in Atlas (#403); gilt, solange atlas.json fehlt.</summary>
  cLegacyConfigurationFileName = 'delphi-lsp.json';

/// <summary>True für atlas.json und den früheren Namen (ohne Pfad, ohne Groß-/Kleinschreibung).</summary>
function IsConfigurationFileName(const AFileName: string): Boolean;

/// <summary>Pfad von AFileName im Ordner ADirectory. Fehlt die Datei und existiert nur
/// ALegacyFileName, dann dessen Pfad (Abwärtskompatibilität, #403).</summary>
function ExistingOrLegacyFile(const ADirectory, AFileName, ALegacyFileName: string): string;

/// <summary>Glob-Vergleich: * ohne Trenner, ** über Ordner, ? ein Zeichen; ohne Groß-/Kleinschreibung.</summary>
function MatchesGlob(const APattern, APath: string): Boolean;

/// <summary>
/// "delphiVersion" als BDS-Version der Registry: Produktnummern ("10.3", "11", "12", "13")
/// werden umgerechnet ("12" -> "23.0"), BDS-Versionen ab 14 bleiben. '' für ungültige Angaben.
/// </summary>
function BdsVersionOf(const AText: string): string;

implementation

uses
  Atlas.Text.Glob;

{ TRuleSetting }

class function TRuleSetting.OptionsOf(const ARules: TArray<TRuleSetting>; const AId: string): string;
var
  mRule: TRuleSetting;
begin
  for mRule in ARules do
  begin
    if SameText(mRule.Id, AId) then
    begin
      Exit(mRule.Options);
    end;
  end;
  Result := '';
end;

{ TRuleIdAliases }

class function TRuleIdAliases.Current(const AId: string): string;
var
  mIndex: Integer;
begin
  for mIndex := Low(cFormerIds) to High(cFormerIds) do
  begin
    if SameText(AId, cFormerIds[mIndex]) then
    begin
      Exit(cCurrentIds[mIndex]);
    end;
  end;
  Result := AId;
end;

function IsConfigurationFileName(const AFileName: string): Boolean;
begin
  Result := SameText(AFileName, cConfigurationFileName) or SameText(AFileName, cLegacyConfigurationFileName);
end;

function ExistingOrLegacyFile(const ADirectory, AFileName, ALegacyFileName: string): string;
var
  mLegacy: string;
begin
  Result := IncludeTrailingPathDelimiter(ADirectory) + AFileName;
  if FileExists(Result) then
  begin
    Exit;
  end;
  mLegacy := IncludeTrailingPathDelimiter(ADirectory) + ALegacyFileName;
  if FileExists(mLegacy) then
  begin
    Result := mLegacy;
  end;
end;

function BdsVersionOf(const AText: string): string;
const
  // Produktnummer -> BDS-Version; 10.x über die Nachkommastelle.
  cProducts: array[0..7] of array[0..1] of string = (
    ('10', '17.0'), ('10.1', '18.0'), ('10.2', '19.0'), ('10.3', '20.0'), ('10.4', '21.0'),
    ('11', '22.0'), ('12', '23.0'), ('13', '37.0'));
var
  mText: string;
  mValue: Double;
  mIndex: Integer;
begin
  Result := '';
  mText := Trim(AText);
  if not TryStrToFloat(mText, mValue, TFormatSettings.Invariant) or (mValue <= 0) then
  begin
    Exit;
  end;
  // BDS-Nummern nur bekannter Versionen: 14.0 (XE6) bis 23.0 (Delphi 12) und 37.0 (Delphi 13).
  // Andere Werte wie "99" sind ein Tippfehler und erzeugen eine Konfigurationswarnung (#109).
  if mValue >= 14 then
  begin
    if ((Trunc(mValue) >= 14) and (Trunc(mValue) <= 23)) or (Trunc(mValue) = 37) then
    begin
      Result := mText;
    end;
    Exit;
  end;
  // "12.0", "12.3" usw. meinen Delphi 12; nur bei 10 zählt die Nachkommastelle.
  if Trunc(mValue) <> 10 then
  begin
    mText := IntToStr(Trunc(mValue));
  end
  else if Pos('.', mText) > 0 then
  begin
    mText := '10.' + Copy(mText, Pos('.', mText) + 1, 1);
  end;
  if mText = '10.0' then
  begin
    mText := '10';
  end;
  for mIndex := Low(cProducts) to High(cProducts) do
  begin
    if cProducts[mIndex][0] = mText then
    begin
      Exit(cProducts[mIndex][1]);
    end;
  end;
end;

function MatchesGlob(const APattern, APath: string): Boolean;
begin
  Result := TTextGlob.Matches(APattern, APath);
end;

{ TFormatStyle }

function TFormatStyle.IndentUnit: string;
begin
  if UseTabs then
  begin
    Result := #9;
  end
  else if IndentSize >= 1 then
  begin
    Result := StringOfChar(' ', IndentSize);
  end
  else
  begin
    Result := '  ';
  end;
end;

class function TFormatStyle.Default: TFormatStyle;
begin
  Result.IndentSize := 2;
  Result.UseTabs := False;
  Result.KeywordCase := TKeywordCase.Preserve;
  Result.TrimTrailingWhitespace := True;
  Result.InsertFinalNewline := False;
  Result.SpaceAroundAssignment := True;
  Result.SpaceAfterComma := True;
  Result.EndOfLine := '';
  Result.Charset := '';
  Result.Reindent := True;
  Result.BeginPlacement := TBlockPlacement.Preserve;
  Result.ElsePlacement := TBlockPlacement.Preserve;
  Result.MaxLineLength := 0;
  Result.AlignAssignments := False;
  Result.AlignDeclarations := False;
  Result.AlignComments := False;
  Result.SortUses := False;
  Result.Given := [];
  Result.Defaults := [];
end;

{ TServerSettings }

/// <summary>Vorgaben von Version, Projekt, Regeln und den Unter-Einstellungen.</summary>
procedure SetGeneralDefaults(var ASettings: TServerSettings);
begin
  ASettings.DelphiVersion := '';
  ASettings.MinDelphiVersion := '';
  ASettings.Language := '';
  ASettings.DefaultEncoding := 65001;
  ASettings.Project := '';
  ASettings.Config := '';
  ASettings.Platform := '';
  ASettings.Rules := nil;
  ASettings.Profile := '';
  ASettings.CliProfile := '';
  ASettings.Profiles := nil;
  ASettings.Overrides := nil;
  ASettings.ExcludeTests := False;
  ASettings.TestProfile := '';
  ASettings.MinConfidenceGiven := False;
  ASettings.MinConfidence := TRuleConfidence.Medium;
  ASettings.FixMinConfidence := TRuleConfidence.High;
  ASettings.Exclude := nil;
  ASettings.Format := '';
  ASettings.Formatting := TFormatStyle.Default;
end;

/// <summary>Vorgaben von Slash-Befehlen, uses, totem Code, Tests und DFM-Regeln.</summary>
procedure SetEditorDefaults(var ASettings: TServerSettings);
begin
  ASettings.UsesCommand := True;
  ASettings.CompleteBlocksDocComment := True;
  ASettings.ExperimentalEnabled := False;
  ASettings.Metrics := True;
  ASettings.SortUses := False;
  ASettings.SortUsesByNamespace := False;
  ASettings.SortUsesByOrigin := False;
  ASettings.UsesGroupStyle := 'comments';
  ASettings.UsesKeep := nil;
  ASettings.VersionsMinimum := '';
end;

/// <summary>Vorgaben von Server, Diagnose, KI-Assistenten und Index.</summary>
procedure SetServerDefaults(var ASettings: TServerSettings);
begin
  ASettings.Parts := nil;
  // Wie die Vorgabe des Plugins (#492): darüber zuerst Verwendungen auslagern.
  ASettings.MemoryBudgetMb := 768;
  ASettings.CheckThreads := 1;
  ASettings.CheckFindingsCache := True;
  ASettings.RequestTimeoutMs := 10000;
  ASettings.ServerCrashCases := True;
  ASettings.ServerCrashSkip := True;
  ASettings.ServerStatusFile := True;
  ASettings.DiagnosticsLog := True;
  ASettings.DiagnosticsLogDays := 7;
  ASettings.DiagnosticsLogMapFile := False;
  ASettings.DiagnosticsUsesCycleLive := True;
  ASettings.DiagnosticsUsesCycleImplementation := False;
  ASettings.DiagnosticsLibrarySources := False;
  ASettings.IndexProjectGroup := True;
  ASettings.AssistantsInstructionFiles := TArray<string>.Create('AGENTS.md');
  ASettings.AssistantsInstructionChecks := nil;
  ASettings.AssistantProtected := nil;
  ASettings.IndexSearchPaths := True;
  // Bibliothekspfade ganz zu indizieren dauert bei großen Installationen Minuten; nur auf Wunsch.
  ASettings.IndexLibraryPaths := False;
  ASettings.IndexLibraryNames := True;
  ASettings.IndexUsages := True;
  ASettings.IndexCoverage := True;
  ASettings.IndexExclude := nil;
  ASettings.IndexRemoveOrphans := True;
  ASettings.IndexCacheMaxAgeDays := 14;
  // Ein Bibliotheks-Cache allein hat rund 85 MB (RTL, VCL, FMX je Plattform), ein Projekt 1-10 MB. Mit 256 MB
  // passten keine zwei Projektgruppen hinein: Jedes Öffnen der einen löschte die Caches der anderen, die dann
  // komplett neu eingelesen wurde (zwei Projektgruppen im Wechsel).
  ASettings.IndexCacheMaxMb := 1024;
end;

/// <summary>Vorgaben von Architektur, Abfragen, Hotspots, Protokoll und Versionsverwaltung.</summary>
procedure SetAnalysisDefaults(var ASettings: TServerSettings);
begin
  ASettings.LogLevel := 'info';
  ASettings.LogFile := '';
  ASettings.TraceFile := '';
  ASettings.VcsProvider := 'auto';
  ASettings.VcsGitPath := '';
  ASettings.VcsSvnPath := '';
  ASettings.VcsTimeoutSeconds := 15;
  ASettings.VcsProjects := '';
end;

{ TServerSettings }

function TServerSettings.IsIndexExcluded(const AFileName: string): Boolean;
var
  mPattern: string;
begin
  for mPattern in IndexExclude do
  begin
    if MatchesGlob(mPattern, AFileName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TServerSettings.Default: TServerSettings;
begin
  SetGeneralDefaults(Result);
  SetEditorDefaults(Result);
  SetServerDefaults(Result);
  SetAnalysisDefaults(Result);
end;

function TServerSettings.RuleSeverity(const ARuleId: string; ADefault: TRuleSeverity): TRuleSeverity;
var
  mRule: TRuleSetting;
begin
  for mRule in Rules do
  begin
    if SameText(mRule.Id, ARuleId) and (mRule.Severity <> TRuleSeverity.Default) then
    begin
      Exit(mRule.Severity);
    end;
  end;
  Result := ADefault;
end;

function TServerSettings.IsExcluded(const ARelativePath: string): Boolean;
var
  mPattern: string;
begin
  for mPattern in Exclude do
  begin
    if MatchesGlob(mPattern, ARelativePath) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TServerSettings.SupportedMinimum: string;
begin
  Result := VersionsMinimum;
  if Result = '' then
  begin
    Result := MinDelphiVersion;
  end;
end;

function TServerSettings.IsKnownProfile(const AName: string): Boolean;
var
  mName: string;
  mProfile: TRuleProfile;
begin
  if AName = '' then
  begin
    Exit(True);
  end;
  for mName in cBuiltinProfileNames do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := TryFindProfile(AName, mProfile);
end;

function TServerSettings.TryFindProfile(const AName: string; out AProfile: TRuleProfile): Boolean;
var
  mProfile: TRuleProfile;
begin
  for mProfile in Profiles do
  begin
    if SameText(mProfile.Name, AName) then
    begin
      AProfile := mProfile;
      Exit(True);
    end;
  end;
  // Nicht Default(…): innerhalb von TServerSettings träfe das die gleichnamige Klassenfunktion.
  AProfile.Name := '';
  AProfile.Extends := '';
  AProfile.Categories := nil;
  AProfile.Rules := nil;
  Result := False;
end;

end.
