/// <summary>Datentypen der Projekt-Zusammenfassung als Vertrag, damit Features sie in ihren Schnittstellen tragen
/// dürfen.</summary>
/// <remarks>
/// Datentypen der Projekt-Zusammenfassung (#592) als Vertrag: Die Willkommensseite und andere Features tragen sie
/// in den Signaturen ihrer Schnittstellen. Lesen und Schreiben der JSON-Datei bleibt in
/// Atlas.Plugin.Projects.Summary und Atlas.Plugin.Projects.Summary.Sections; beide führen die Namen als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Projects.Contract.Summary;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract;

type
  /// <summary>Fund der Pfadprüfung (#759): fehlende Unit oder Define ohne Quelle.</summary>
  TAtlasSetupFinding = record
    Name: string;
    /// <summary>Datei der ersten Stelle, relativ zum Projektordner.</summary>
    FileName: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    /// <summary>Stellen im Projekt.</summary>
    Count: Integer;
    /// <summary>Kein sicherer Fund (Suchpfad mit unbekanntem Makro übersprungen).</summary>
    Uncertain: Boolean;
    /// <summary>Define: ähnliches bekanntes Symbol; Hinweis: Unit im Suchpfad ('' = Package ohne Quelle).</summary>
    Note: string;
    /// <summary>Nur in der Zusammenfassung einer Projektgruppe: Name des Projekts; nicht gespeichert.</summary>
    Project: string;
  end;

  /// <summary>Einrichtung des Projekts für Atlas (#759).</summary>
  TAtlasProjectSetup = record
  public const
    /// <summary>Höchstens so viele Funde je Liste stehen in der Datei.</summary>
    cMaxFindings = 50;
  public
    Known: Boolean;
    /// <summary>„Für dieses Projekt nicht mehr fragen“.</summary>
    Dismissed: Boolean;
    DismissedAt: TDateTime;
    /// <summary>„Suchpfade und Defines prüfen“ lief; die übrigen Felder gelten nur dann.</summary>
    Checked: Boolean;
    CheckedAt: TDateTime;
    Files: Integer;
    Unreadable: Integer;
    /// <summary>Alle fehlenden Units bzw. Defines ohne Quelle, auch über cMaxFindings hinaus.</summary>
    MissingUnitCount: Integer;
    UndefinedDefineCount: Integer;
    MissingUnits: TArray<TAtlasSetupFinding>;
    UndefinedDefines: TArray<TAtlasSetupFinding>;
    /// <summary>Hinweise zu requires-Packages (#759); kein Fehler.</summary>
    Hints: TArray<TAtlasSetupFinding>;
    /// <summary>Davon unsicher (in MissingUnitCount bzw. UndefinedDefineCount enthalten).</summary>
    UncertainUnitCount: Integer;
    UncertainDefineCount: Integer;
    /// <summary>Unbekannte Makros übersprungener Such- und Bibliothekspfade.</summary>
    SkippedMacros: TArray<string>;
    /// <summary>Abschnitt ohne Werte und ohne Listen.</summary>
    class function Empty: TAtlasProjectSetup; static;
    /// <summary>Die letzte Prüfung lief und fand nichts Sicheres (unsichere Funde zählen nicht).</summary>
    function PathsClean: Boolean;
  end;

  /// <summary>Fehlgeschlagener Test des letzten Laufs (#69).</summary>
  TAtlasProjectTestFailure = record
    /// <summary>Voller Name aus dem Bericht von DUnitX (Unit.Fixture.Methode[.Fall]).</summary>
    Test: string;
    Message: string;
    /// <summary>Datei des Tests (absolut); '' ohne Fundstelle.</summary>
    FileName: string;
    /// <summary>Zeile ab 1; 0 = ohne.</summary>
    Line: Integer;
  end;

  /// <summary>Einer der langsamsten Tests des letzten Laufs (#1772).</summary>
  TAtlasProjectSlowTest = record
    /// <summary>Voller Name aus dem Bericht von DUnitX (Unit.Fixture.Methode[.Fall]).</summary>
    Test: string;
    /// <summary>Datei des Tests (absolut); '' ohne Fundstelle.</summary>
    FileName: string;
    /// <summary>Zeile ab 1; 0 = ohne.</summary>
    Line: Integer;
    DurationMs: Integer;
  end;

  /// <summary>Letzter DUnitX-Lauf aus der IDE (#69), Grundlage der Karte Tests (#763).</summary>
  TAtlasProjectTests = record
  public const
    /// <summary>Höchstens so viele fehlgeschlagene Tests stehen in der Datei.</summary>
    cMaxFailures = 50;
    /// <summary>So viele langsamste Tests stehen in der Datei (#1772).</summary>
    cMaxSlowest = 5;
  public
    Known: Boolean;
    /// <summary>Ende des Laufs (UTC).</summary>
    At: TDateTime;
    /// <summary>Testprojekt (.dproj).</summary>
    Project: string;
    Configuration: string;
    Platform: string;
    Passed: Integer;
    Failed: Integer;
    Errors: Integer;
    Skipped: Integer;
    DurationMs: Integer;
    Failures: TArray<TAtlasProjectTestFailure>;
    /// <summary>Die langsamsten Tests, der langsamste zuerst; höchstens cMaxSlowest (#1772).</summary>
    Slowest: TArray<TAtlasProjectSlowTest>;
    /// <summary>Abschnitt ohne Lauf und ohne Listen.</summary>
    class function Empty: TAtlasProjectTests; static;
    /// <summary>Namen der gespeicherten fehlgeschlagenen Tests ohne Doppelte, für --run.</summary>
    function FailedTests: TArray<string>;
    /// <summary>Zahl aller Tests: bestanden, fehlgeschlagen, mit Fehler und übersprungen.</summary>
    function Total: Integer;
  end;

  /// <summary>Letzter erfolgreicher Release-Build einer Konfiguration und Plattform (#533).</summary>
  TAtlasProjectReleaseBuild = record
    Configuration: string;
    Platform: string;
    Version: string;
    /// <summary>Ende des Builds (UTC).</summary>
    At: TDateTime;
    /// <summary>Stückliste (build.sbom, #3617), die nach diesem Build geschrieben wurde: Datei, Format ("CycloneDX
    /// 1.6" bzw. "SPDX 3.0.1") und Zahl der Komponenten; '' bzw. 0 = keine.</summary>
    SbomFile: string;
    SbomFormat: string;
    SbomComponents: Integer;
  end;

  /// <summary>Release-Build-Wächter (#533): letzte Prüfung und Versionen der Release-Builds.</summary>
  TAtlasProjectRelease = record
  public const
    /// <summary>Höchstens so viele Einträge in "builds" (je Konfiguration und Plattform einer).</summary>
    cMaxBuilds = 20;
  public
    Known: Boolean;
    /// <summary>Letzte Prüfung (UTC); 0 = noch keine.</summary>
    CheckedAt: TDateTime;
    Configuration: string;
    Platform: string;
    Findings: Integer;
    /// <summary>Die Prüfung hat den Build abgebrochen (build.gate = block).</summary>
    Blocked: Boolean;
    /// <summary>Regel-IDs der Verstöße ohne Doppelte, z. B. release-debug-define.</summary>
    Rules: TArray<string>;
    Builds: TArray<TAtlasProjectReleaseBuild>;
    /// <summary>Abschnitt ohne Regeln und ohne Builds.</summary>
    class function Empty: TAtlasProjectRelease; static;
    /// <summary>Version des letzten erfolgreichen Release-Builds von AConfiguration/APlatform; '' = keiner.
    /// </summary>
    function VersionOf(const AConfiguration, APlatform: string): string;
    /// <summary>Merkt AVersion für AConfiguration/APlatform (ersetzt den alten Eintrag, neueste zuerst).</summary>
    procedure Remember(const AConfiguration, APlatform, AVersion: string; AAtUtc: TDateTime);
    /// <summary>Merkt die geschriebene Stückliste (#3617) beim Eintrag von AConfiguration/APlatform; gibt es ihn
    /// noch nicht, entsteht er ohne Version.</summary>
    procedure RememberSbom(const AConfiguration, APlatform, AFile, AFormat: string; AComponents: Integer;
      AAtUtc: TDateTime);
  end;

  /// <summary>Befundart einer Übersteuerung (#2639): Regel-ID und Zahl der Treffer.</summary>
  TAtlasProjectGateKind = record
    Rule: string;
    Count: Integer;
    /// <summary>Regel ARule mit ACount Treffern.</summary>
    class function Create(const ARule: string; ACount: Integer): TAtlasProjectGateKind; static;
  end;

  /// <summary>Ein blockierter Build, der einmal mit Grund übersteuert wurde (#2639).</summary>
  TAtlasProjectGateOverride = record
    /// <summary>Zeitpunkt der Entscheidung (UTC).</summary>
    At: TDateTime;
    /// <summary>"gate" (Prüfung vor dem Compile), "release" (Release-Build-Wächter) oder "delivery" (Übergabe);
    /// '' = unbekannt.</summary>
    Source: string;
    /// <summary>Branch bzw. SVN-Pfad der Arbeitskopie; '' = unbekannt.</summary>
    Branch: string;
    /// <summary>Commit bzw. Revision; '' = unbekannt.</summary>
    Commit: string;
    /// <summary>Befundarten mit Zahl der Treffer, die häufigste zuerst.</summary>
    Kinds: TArray<TAtlasProjectGateKind>;
    /// <summary>Grund in einer Zeile; Pflicht.</summary>
    Reason: string;
  end;

  /// <summary>Übersteuerte Builds des Gates (#2639): die letzten Entscheidungen, die neueste vorn.</summary>
  TAtlasProjectGate = record
  public const
    /// <summary>Höchstens so viele Übersteuerungen stehen in der Datei.</summary>
    cMaxOverrides = 10;
    /// <summary>Höchstens so viele Befundarten je Übersteuerung.</summary>
    cMaxKinds = 20;
    /// <summary>Der Grund wird auf diese Länge gekürzt.</summary>
    cMaxReasonLength = 200;
  public
    Known: Boolean;
    Overrides: TArray<TAtlasProjectGateOverride>;
    /// <summary>Abschnitt ohne Ausnahmen.</summary>
    class function Empty: TAtlasProjectGate; static;
    /// <summary>Merkt AEntry vorn; der Grund verliert Zeilenumbrüche und wird gekürzt, die Befundarten werden
    /// begrenzt; bei mehr als cMaxOverrides fallen die ältesten weg.</summary>
    procedure Remember(const AEntry: TAtlasProjectGateOverride);
    /// <summary>Grund in einer Zeile, getrimmt und auf cMaxReasonLength gekürzt.</summary>
    class function CleanReason(const AReason: string): string; static;
    /// <summary>Hat AReason einen Text (nicht nur Leerraum und Zeilenumbrüche)? Ohne Grund gibt es keine
    /// Übersteuerung.</summary>
    class function ReasonValid(const AReason: string): Boolean; static;
  end;

  /// <summary>Letzter Abruf vom Build-Server (#763).</summary>
  TAtlasProjectCi = record
    Known: Boolean;
    /// <summary>Kennung aus TAtlasCiJob.cProviders.</summary>
    Provider: string;
    /// <summary>TAtlasCiJob.Server, z. B. "https://ci.firma.de".</summary>
    Server: string;
    Job: string;
    /// <summary>Branch des Multibranch-Jobs; '' sonst.</summary>
    Branch: string;
    /// <summary>Letzter Versuch (UTC); 0 = noch keiner.</summary>
    Attempt: TDateTime;
    /// <summary>Fehler des letzten Versuchs; None = gelungen.</summary>
    Error: TAtlasCiFetchError;
    /// <summary>Letzter gelungener Abruf (UTC); 0 = noch keiner. Build gilt für diesen Stand.</summary>
    At: TDateTime;
    Build: TAtlasCiBuild;
    /// <summary>Abschnitt ohne Job und ohne Build.</summary>
    class function Empty: TAtlasProjectCi; static;
    /// <summary>Der Stand gehört zu AJob (Anbieter, Server, Job und Branch gleich).</summary>
    function Matches(const AJob: TAtlasCiJob): Boolean;
    /// <summary>Ein Build ist bekannt.</summary>
    function HasBuild: Boolean;
  end;

  /// <summary>Stelle einer Meldung; Zeile und Spalte ab 1, 0 = ohne.</summary>
  TAtlasProjectLocation = record
    FileName: string;
    Line: Integer;
    Column: Integer;
    Code: string;
    Text: string;
    /// <summary>Ohne Datei?</summary>
    function IsEmpty: Boolean;
  end;

  /// <summary>Stand der Versionsverwaltung beim letzten Abfragen.</summary>
  TAtlasProjectVcs = record
    Known: Boolean;
    /// <summary>Zeitpunkt der Abfrage (UTC).</summary>
    At: TDateTime;
    /// <summary>"git", "svn" oder "none" (keine Arbeitskopie bzw. abgeschaltet).</summary>
    Kind: string;
    /// <summary>Git: Branch ('' bei losgelöstem HEAD); SVN: Pfad wie "trunk".</summary>
    Branch: string;
    /// <summary>Git: Tags am HEAD beim letzten Abfragen, höchste Version zuerst, durch Komma getrennt (#2642,
    /// Quelle von build.releaseVersionSource = tag); SVN und ohne Tag ''. SVN-Tags stehen im Pfad (Branch).</summary>
    Tags: string;
    Revision: string;
    /// <summary>Geänderte und neue Dateien; -1 unbekannt.</summary>
    Changed: Integer;
    /// <summary>Commits vor bzw. hinter dem Upstream; -1 unbekannt.</summary>
    Ahead: Integer;
    Behind: Integer;
    /// <summary>Unbekannter Stand; Zähler -1 (unbekannt).</summary>
    class function Empty: TAtlasProjectVcs; static;
    /// <summary>Gehört zu einer Arbeitskopie (Git oder SVN).</summary>
    function InWorkingCopy: Boolean;
  end;

  /// <summary>Stand eines erfolgreichen Builds für den Vergleich mit dem nächsten (#2637): je Konfiguration,
  /// Plattform und Art (make, build) einer. Nur Zahlen und Schlüssel der Meldungen, keine Quelltexte.</summary>
  TAtlasProjectBuildReference = record
    Configuration: string;
    Platform: string;
    /// <summary>make oder build.</summary>
    Kind: string;
    /// <summary>Ende des Builds (UTC).</summary>
    At: TDateTime;
    /// <summary>Dauer des Compiles in ms; 0 = unbekannt.</summary>
    DurationMs: Integer;
    /// <summary>Dateiname der Ausgabe ohne Pfad; '' = unbekannt.</summary>
    OutputName: string;
    /// <summary>Größe der Ausgabe in Byte; 0 = unbekannt.</summary>
    OutputBytes: Int64;
    /// <summary>Schlüssel der Warnungen und Hinweise (Code, Datei, Text), nur bei build: make meldet nur die neu
    /// übersetzten Units. Höchstens TAtlasProjectBuild.cMaxMessages.</summary>
    Messages: TArray<string>;
  end;

  /// <summary>Letzter Build des Benutzers (#527).</summary>
  TAtlasProjectBuild = record
  public const
    /// <summary>Höchstens so viele Vergleichsstände stehen in der Datei.</summary>
    cMaxReferences = 8;
    /// <summary>Höchstens so viele Meldungsschlüssel je Vergleichsstand.</summary>
    cMaxMessages = 200;
  public
    Known: Boolean;
    At: TDateTime;
    Kind: string;
    Configuration: string;
    Platform: string;
    Succeeded: Boolean;
    Errors: Integer;
    Warnings: Integer;
    Hints: Integer;
    /// <summary>Dauer des Compiles in ms (#758); 0 = unbekannt.</summary>
    DurationMs: Integer;
    First: TAtlasProjectLocation;
    /// <summary>Vergleichsstände der letzten erfolgreichen Builds (#2637), der neueste vorn.</summary>
    References: TArray<TAtlasProjectBuildReference>;
    /// <summary>Abschnitt ohne Werte.</summary>
    class function Empty: TAtlasProjectBuild; static;
    /// <summary>Der Stand zu Konfiguration, Plattform und Art (Groß- und Kleinschreibung egal).</summary>
    function ReferenceOf(const AConfiguration, APlatform, AKind: string;
      out AReference: TAtlasProjectBuildReference): Boolean;
    /// <summary>Merkt AReference vorn und ersetzt den Stand gleicher Konfiguration, Plattform und Art; bei mehr
    /// als cMaxReferences fallen die ältesten weg, Schlüssel über cMaxMessages werden abgeschnitten.</summary>
    procedure Remember(const AReference: TAtlasProjectBuildReference);
  end;

  /// <summary>Letzte Hintergrundprüfung (#548).</summary>
  TAtlasProjectCheck = record
    Known: Boolean;
    At: TDateTime;
    Errors: Integer;
    First: TAtlasProjectLocation;
    /// <summary>Abschnitt ohne Werte.</summary>
    class function Empty: TAtlasProjectCheck; static;
  end;

  /// <summary>Werte je Kennzahl der Code-Metriken in der Reihenfolge von TAtlasProjectSummaries.cMetricKeys.</summary>
  TAtlasMetricNumbers = array[0..4] of Integer;

  /// <summary>Code-Metriken des Projekts beim letzten Build (#66), Grundlage des Projektverlaufs (#758).</summary>
  TAtlasProjectMetrics = record
    Known: Boolean;
    /// <summary>Zeitpunkt des Builds (UTC).</summary>
    At: TDateTime;
    Files: Integer;
    Methods: Integer;
    /// <summary>Methoden mit mindestens einer Überschreitung.</summary>
    OverLimits: Integer;
    /// <summary>Mittelwert in Zehnteln (125 = 12,5).</summary>
    AverageTenths: TAtlasMetricNumbers;
    Maximum: TAtlasMetricNumbers;
    /// <summary>Methoden über dem Grenzwert je Kennzahl.</summary>
    Exceeded: TAtlasMetricNumbers;
    /// <summary>Abschnitt ohne Werte.</summary>
    class function Empty: TAtlasProjectMetrics; static;
  end;

  /// <summary>TODO-Einträge des Projekts beim letzten Build (#68), Grundlage des Projektverlaufs (#758).</summary>
  TAtlasProjectTodos = record
    Known: Boolean;
    /// <summary>Zeitpunkt des Builds (UTC).</summary>
    At: TDateTime;
    /// <summary>Dateien mit mindestens einem offenen Eintrag.</summary>
    Files: Integer;
    Open: Integer;
    Done: Integer;
    /// <summary>Marken der offenen Einträge (TODO, FIXME …); Anzahl in KeywordCounts.</summary>
    Keywords: TArray<string>;
    KeywordCounts: TArray<Integer>;
    /// <summary>Abschnitt ohne Marken und Zähler.</summary>
    class function Empty: TAtlasProjectTodos; static;
  end;

  /// <summary>Neue Regeltreffer gegenüber der Baseline (#97).</summary>
  TAtlasProjectRules = record
    Known: Boolean;
    At: TDateTime;
    NewHits: Integer;
    /// <summary>Abschnitt ohne Werte.</summary>
    class function Empty: TAtlasProjectRules; static;
  end;

  /// <summary>Einträge einer Regel in der Baseline (#2606).</summary>
  TAtlasRuleCount = record
    Rule: string;
    Count: Integer;
  end;

  /// <summary>Baseline des Projekts (#97); Grundlage für Projektverlauf (#758) und Einrichtung (#759).</summary>
  TAtlasProjectBaseline = record
    Known: Boolean;
    /// <summary>Zeitpunkt des Lesens (UTC): Build oder Aktualisieren.</summary>
    At: TDateTime;
    /// <summary>Die Datei liegt im Projektordner.</summary>
    Exists: Boolean;
    /// <summary>Die Datei ist eine lesbare Baseline; ohne Datei False.</summary>
    Valid: Boolean;
    Entries: Integer;
    /// <summary>Treffer in der Baseline (Summe von "count").</summary>
    Hits: Integer;
    /// <summary>Treffer in Einträgen, deren Datei es nicht mehr gibt.</summary>
    Orphaned: Integer;
    /// <summary>Letztes Aktualisieren über Atlas (UTC); 0 = unbekannt, dann gelten Added und Removed nicht.</summary>
    Updated: TDateTime;
    Added: Integer;
    Removed: Integer;
    /// <summary>Treffer je Regel (klein, nach Name) beim Lesen der Datei (#2606); wird nicht gespeichert, sondern
    /// geht in den Messpunkt des Builds.</summary>
    Rules: TArray<TAtlasRuleCount>;
    /// <summary>Abschnitt ohne Werte.</summary>
    class function Empty: TAtlasProjectBaseline; static;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Reihen des Projektverlaufs (#758) in der Reihenfolge der Kacheln.</summary>
  TAtlasTrendSeries = (Warnings, RuleHits, Todos, Duration, MethodLength);
  {$SCOPEDENUMS OFF}

  TAtlasTrendNumbers = array[TAtlasTrendSeries] of Integer;

  TAtlasTrendFlags = array[TAtlasTrendSeries] of Boolean;

  /// <summary>Messpunkt des Projektverlaufs (#758): Werte eines Builds.</summary>
  TAtlasTrendPoint = record
    /// <summary>Zeitpunkt des Builds (UTC).</summary>
    At: TDateTime;
    /// <summary>Laufende Nummer des Builds (ab 1).</summary>
    Build: Integer;
    /// <summary>Branch bzw. SVN-Pfad zum Zeitpunkt des Builds; '' = unbekannt.</summary>
    Branch: string;
    /// <summary>Commit bzw. Revision; '' = unbekannt.</summary>
    Commit: string;
    /// <summary>Wert je Reihe in Zehnteln (3 Warnungen = 30, 12,5 s = 125); gilt nur mit Has.</summary>
    Values: TAtlasTrendNumbers;
    /// <summary>Wert bekannt; sonst Lücke.</summary>
    Has: TAtlasTrendFlags;
    /// <summary>Größe der Baseline bekannt (#2606); gilt für BaselineTotal und BaselineRules.</summary>
    HasBaseline: Boolean;
    /// <summary>Treffer in der Baseline zum Zeitpunkt des Builds.</summary>
    BaselineTotal: Integer;
    /// <summary>Treffer je Regel, nach Name; leer bei älteren Punkten, die nur die Gesamtzahl kennen.</summary>
    BaselineRules: TArray<TAtlasRuleCount>;
    /// <summary>Messpunkt zum Zeitpunkt AAtUtc (UTC) für den Build ABuild, ohne Werte.</summary>
    class function Create(AAtUtc: TDateTime; ABuild: Integer): TAtlasTrendPoint; static;
    /// <summary>Setzt den Wert der Reihe ASeries in Zehnteln.</summary>
    procedure SetValue(ASeries: TAtlasTrendSeries; ATenths: Integer);
    /// <summary>Entfernt den Wert der Reihe ASeries.</summary>
    procedure Clear(ASeries: TAtlasTrendSeries);
    /// <summary>Größe der Baseline als Lücke.</summary>
    procedure ClearBaseline;
  end;

  /// <summary>Projektverlauf (#758): Ringpuffer der Messpunkte, älteste zuerst.</summary>
  TAtlasProjectTrends = record
    Known: Boolean;
    /// <summary>Builds bisher; Nummer des nächsten Punkts ist Builds + 1.</summary>
    Builds: Integer;
    Points: TArray<TAtlasTrendPoint>;
    /// <summary>Verlauf ohne Punkte.</summary>
    class function Empty: TAtlasProjectTrends; static;
  end;

  TAtlasProjectSummary = record
    /// <summary>Vollständiger Pfad der Projektdatei (.dproj, .groupproj …).</summary>
    Project: string;
    /// <summary>UTC; 0 = unbekannt.</summary>
    LastOpened: TDateTime;
    LastClosed: TDateTime;
    /// <summary>„Aus Liste entfernen“ auf der Willkommensseite; Öffnen hebt es auf.</summary>
    Hidden: Boolean;
    Vcs: TAtlasProjectVcs;
    Build: TAtlasProjectBuild;
    Check: TAtlasProjectCheck;
    Rules: TAtlasProjectRules;
    Metrics: TAtlasProjectMetrics;
    Todos: TAtlasProjectTodos;
    Baseline: TAtlasProjectBaseline;
    Trends: TAtlasProjectTrends;
    Setup: TAtlasProjectSetup;
    Tests: TAtlasProjectTests;
    Release: TAtlasProjectRelease;
    Gate: TAtlasProjectGate;
    Ci: TAtlasProjectCi;
    /// <summary>Gelesener Text der Datei; ToJson behält daraus alle unbekannten Felder.</summary>
    Raw: string;
    /// <summary>Zusammenfassung des Projekts AProject mit leeren Abschnitten.</summary>
    class function Create(const AProject: string): TAtlasProjectSummary; static;
    /// <summary>Dateiname ohne Endung.</summary>
    function Name: string;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Vorlagen in der Reihenfolge der Auswahlliste; Existing ist die Vorgabe.</summary>
  TAtlasSetupTemplate = (Existing, NewStrict, Legacy);

  TAtlasSetupStep = (Found, Config, Baseline, Paths);
  {$SCOPEDENUMS OFF}

  /// <summary>Was die Schritte brauchen: Dateien neben dem Projekt und der Abschnitt "setup".</summary>
  TAtlasSetupFacts = record
    /// <summary>Projektdatei (.dproj, .groupproj); '' = kein Projekt.</summary>
    Project: string;
    /// <summary>atlas.json oder delphi-lsp.json liegt neben der Projektdatei.</summary>
    ConfigExists: Boolean;
    /// <summary>Baseline liegt im Projektordner.</summary>
    BaselineExists: Boolean;
    Setup: TAtlasProjectSetup;
  end;

implementation

{ TAtlasProjectSetup }

class function TAtlasProjectSetup.Empty: TAtlasProjectSetup;
begin
  Result := Default(TAtlasProjectSetup);
  Result.MissingUnits := nil;
  Result.UndefinedDefines := nil;
end;

function TAtlasProjectSetup.PathsClean: Boolean;
begin
  Result := Checked and (MissingUnitCount <= UncertainUnitCount) and (UndefinedDefineCount <= UncertainDefineCount);
end;

{ TAtlasProjectTests }

class function TAtlasProjectTests.Empty: TAtlasProjectTests;
begin
  Result := Default(TAtlasProjectTests);
  Result.Failures := nil;
  Result.Slowest := nil;
end;

function TAtlasProjectTests.FailedTests: TArray<string>;
var
  mFailure: TAtlasProjectTestFailure;
  mName: string;
  mSeen: Boolean;
begin
  Result := nil;
  for mFailure in Failures do
  begin
    if mFailure.Test = '' then
    begin
      Continue;
    end;
    mSeen := False;
    for mName in Result do
    begin
      if SameText(mName, mFailure.Test) then
      begin
        mSeen := True;
      end;
    end;
    if not mSeen then
    begin
      Result := Result + [mFailure.Test];
    end;
  end;
end;

function TAtlasProjectTests.Total: Integer;
begin
  Result := Passed + Failed + Errors + Skipped;
end;

{ TAtlasProjectRelease }

class function TAtlasProjectRelease.Empty: TAtlasProjectRelease;
begin
  Result := Default(TAtlasProjectRelease);
  Result.Rules := nil;
  Result.Builds := nil;
end;

function TAtlasProjectRelease.VersionOf(const AConfiguration, APlatform: string): string;
var
  mBuild: TAtlasProjectReleaseBuild;
begin
  Result := '';
  for mBuild in Builds do
  begin
    if SameText(mBuild.Configuration, AConfiguration) and SameText(mBuild.Platform, APlatform) then
    begin
      Exit(mBuild.Version);
    end;
  end;
end;

procedure TAtlasProjectRelease.Remember(const AConfiguration, APlatform, AVersion: string; AAtUtc: TDateTime);
var
  mEntry: TAtlasProjectReleaseBuild;
  mKept: TArray<TAtlasProjectReleaseBuild>;
  mBuild: TAtlasProjectReleaseBuild;
begin
  mEntry := Default(TAtlasProjectReleaseBuild);
  for mBuild in Builds do
  begin
    if SameText(mBuild.Configuration, AConfiguration) and SameText(mBuild.Platform, APlatform) then
    begin
      mEntry := mBuild;
    end;
  end;
  mEntry.Configuration := AConfiguration;
  mEntry.Platform := APlatform;
  mEntry.Version := AVersion;
  mEntry.At := AAtUtc;
  mKept := nil;
  mKept := mKept + [mEntry];
  for mBuild in Builds do
  begin
    if (Length(mKept) < cMaxBuilds) and
      not (SameText(mBuild.Configuration, AConfiguration) and SameText(mBuild.Platform, APlatform)) then
    begin
      mKept := mKept + [mBuild];
    end;
  end;
  Builds := mKept;
  Known := True;
end;

procedure TAtlasProjectRelease.RememberSbom(const AConfiguration, APlatform, AFile, AFormat: string;
  AComponents: Integer; AAtUtc: TDateTime);
var
  mIndex: Integer;
  mEntry: TAtlasProjectReleaseBuild;
begin
  for mIndex := 0 to High(Builds) do
  begin
    if SameText(Builds[mIndex].Configuration, AConfiguration) and SameText(Builds[mIndex].Platform, APlatform) then
    begin
      Builds[mIndex].SbomFile := AFile;
      Builds[mIndex].SbomFormat := AFormat;
      Builds[mIndex].SbomComponents := AComponents;
      Known := True;
      Exit;
    end;
  end;
  mEntry := Default(TAtlasProjectReleaseBuild);
  mEntry.Configuration := AConfiguration;
  mEntry.Platform := APlatform;
  mEntry.At := AAtUtc;
  mEntry.SbomFile := AFile;
  mEntry.SbomFormat := AFormat;
  mEntry.SbomComponents := AComponents;
  Builds := [mEntry] + Builds;
  if Length(Builds) > cMaxBuilds then
  begin
    SetLength(Builds, cMaxBuilds);
  end;
  Known := True;
end;

{ TAtlasProjectGateKind }

class function TAtlasProjectGateKind.Create(const ARule: string; ACount: Integer): TAtlasProjectGateKind;
begin
  Result.Rule := ARule;
  Result.Count := ACount;
end;

{ TAtlasProjectGate }

class function TAtlasProjectGate.Empty: TAtlasProjectGate;
begin
  Result := Default(TAtlasProjectGate);
  Result.Overrides := nil;
end;

class function TAtlasProjectGate.CleanReason(const AReason: string): string;
begin
  // Zuerst das Paar, sonst würde aus #13#10 ein doppeltes Leerzeichen.
  Result := StringReplace(AReason, #13#10, ' ', [rfReplaceAll]);
  Result := Trim(StringReplace(StringReplace(Result, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
  if Length(Result) > cMaxReasonLength then
  begin
    Result := Copy(Result, 1, cMaxReasonLength);
  end;
end;

class function TAtlasProjectGate.ReasonValid(const AReason: string): Boolean;
begin
  Result := CleanReason(AReason) <> '';
end;

procedure TAtlasProjectGate.Remember(const AEntry: TAtlasProjectGateOverride);
var
  mEntry: TAtlasProjectGateOverride;
  mKept: TArray<TAtlasProjectGateOverride>;
  mOld: TAtlasProjectGateOverride;
begin
  mEntry := AEntry;
  mEntry.Reason := CleanReason(AEntry.Reason);
  if Length(mEntry.Kinds) > cMaxKinds then
  begin
    SetLength(mEntry.Kinds, cMaxKinds);
  end;
  mKept := nil;
  mKept := mKept + [mEntry];
  for mOld in Overrides do
  begin
    if Length(mKept) < cMaxOverrides then
    begin
      mKept := mKept + [mOld];
    end;
  end;
  Overrides := mKept;
  Known := True;
end;

{ TAtlasProjectCi }

class function TAtlasProjectCi.Empty: TAtlasProjectCi;
begin
  Result := Default(TAtlasProjectCi);
  Result.Build := TAtlasCiBuild.Empty;
end;

function TAtlasProjectCi.Matches(const AJob: TAtlasCiJob): Boolean;
begin
  Result := Known and SameText(Provider, AJob.Provider) and SameText(Server, AJob.Server) and
    SameText(Job, AJob.Job) and SameText(Branch, AJob.JobBranch);
end;

function TAtlasProjectCi.HasBuild: Boolean;
begin
  Result := Known and (Build.Number > 0);
end;

{ TAtlasProjectLocation }

function TAtlasProjectLocation.IsEmpty: Boolean;
begin
  Result := FileName = '';
end;

{ TAtlasProjectVcs }

class function TAtlasProjectVcs.Empty: TAtlasProjectVcs;
begin
  Result := Default(TAtlasProjectVcs);
  Result.Changed := -1;
  Result.Ahead := -1;
  Result.Behind := -1;
end;

function TAtlasProjectVcs.InWorkingCopy: Boolean;
begin
  Result := Known and (SameText(Kind, 'git') or SameText(Kind, 'svn'));
end;

{ TAtlasProjectBuild }

class function TAtlasProjectBuild.Empty: TAtlasProjectBuild;
begin
  Result := Default(TAtlasProjectBuild);
end;

function TAtlasProjectBuild.ReferenceOf(const AConfiguration, APlatform, AKind: string;
  out AReference: TAtlasProjectBuildReference): Boolean;
var
  mReference: TAtlasProjectBuildReference;
begin
  AReference := Default(TAtlasProjectBuildReference);
  Result := False;
  for mReference in References do
  begin
    if SameText(mReference.Configuration, AConfiguration) and SameText(mReference.Platform, APlatform) and
      SameText(mReference.Kind, AKind) then
    begin
      AReference := mReference;
      Exit(True);
    end;
  end;
end;

procedure TAtlasProjectBuild.Remember(const AReference: TAtlasProjectBuildReference);
var
  mEntry: TAtlasProjectBuildReference;
  mKept: TArray<TAtlasProjectBuildReference>;
  mReference: TAtlasProjectBuildReference;
begin
  mEntry := AReference;
  if Length(mEntry.Messages) > cMaxMessages then
  begin
    SetLength(mEntry.Messages, cMaxMessages);
  end;
  mKept := nil;
  mKept := mKept + [mEntry];
  for mReference in References do
  begin
    if (Length(mKept) < cMaxReferences) and not (SameText(mReference.Configuration, AReference.Configuration) and
      SameText(mReference.Platform, AReference.Platform) and SameText(mReference.Kind, AReference.Kind)) then
    begin
      mKept := mKept + [mReference];
    end;
  end;
  References := mKept;
end;

{ TAtlasProjectCheck }

class function TAtlasProjectCheck.Empty: TAtlasProjectCheck;
begin
  Result := Default(TAtlasProjectCheck);
end;

{ TAtlasProjectMetrics }

class function TAtlasProjectMetrics.Empty: TAtlasProjectMetrics;
begin
  Result := Default(TAtlasProjectMetrics);
end;

{ TAtlasProjectTodos }

class function TAtlasProjectTodos.Empty: TAtlasProjectTodos;
begin
  Result := Default(TAtlasProjectTodos);
  Result.Keywords := nil;
  Result.KeywordCounts := nil;
end;

{ TAtlasProjectRules }

class function TAtlasProjectRules.Empty: TAtlasProjectRules;
begin
  Result := Default(TAtlasProjectRules);
end;

{ TAtlasProjectBaseline }

class function TAtlasProjectBaseline.Empty: TAtlasProjectBaseline;
begin
  Result := Default(TAtlasProjectBaseline);
end;

{ TAtlasTrendPoint }

class function TAtlasTrendPoint.Create(AAtUtc: TDateTime; ABuild: Integer): TAtlasTrendPoint;
begin
  Result := Default(TAtlasTrendPoint);
  Result.At := AAtUtc;
  Result.Build := ABuild;
end;

procedure TAtlasTrendPoint.SetValue(ASeries: TAtlasTrendSeries; ATenths: Integer);
begin
  Values[ASeries] := ATenths;
  Has[ASeries] := True;
end;

procedure TAtlasTrendPoint.Clear(ASeries: TAtlasTrendSeries);
begin
  Values[ASeries] := 0;
  Has[ASeries] := False;
end;

procedure TAtlasTrendPoint.ClearBaseline;
begin
  HasBaseline := False;
  BaselineTotal := 0;
  BaselineRules := nil;
end;

{ TAtlasProjectTrends }

class function TAtlasProjectTrends.Empty: TAtlasProjectTrends;
begin
  Result := Default(TAtlasProjectTrends);
  Result.Points := nil;
end;

{ TAtlasProjectSummary }

class function TAtlasProjectSummary.Create(const AProject: string): TAtlasProjectSummary;
begin
  Result := Default(TAtlasProjectSummary);
  Result.Project := AProject;
  Result.Vcs := TAtlasProjectVcs.Empty;
  Result.Build := TAtlasProjectBuild.Empty;
  Result.Check := TAtlasProjectCheck.Empty;
  Result.Rules := TAtlasProjectRules.Empty;
  Result.Metrics := TAtlasProjectMetrics.Empty;
  Result.Todos := TAtlasProjectTodos.Empty;
  Result.Baseline := TAtlasProjectBaseline.Empty;
  Result.Trends := TAtlasProjectTrends.Empty;
  Result.Setup := TAtlasProjectSetup.Empty;
  Result.Tests := TAtlasProjectTests.Empty;
  Result.Release := TAtlasProjectRelease.Empty;
  Result.Gate := TAtlasProjectGate.Empty;
  Result.Ci := TAtlasProjectCi.Empty;
end;

function TAtlasProjectSummary.Name: string;
var
  mIndex: Integer;
begin
  // Ohne ExtractFileName: Der Pfad hat immer „\“, auch wenn die Tests nicht unter Windows laufen.
  Result := Project;
  for mIndex := Length(Result) downto 1 do
  begin
    if CharInSet(Result[mIndex], ['\', '/']) then
    begin
      Result := Copy(Result, mIndex + 1, MaxInt);
      Break;
    end;
  end;
  for mIndex := Length(Result) downto 1 do
  begin
    if Result[mIndex] = '.' then
    begin
      Result := Copy(Result, 1, mIndex - 1);
      Break;
    end;
  end;
end;

end.
