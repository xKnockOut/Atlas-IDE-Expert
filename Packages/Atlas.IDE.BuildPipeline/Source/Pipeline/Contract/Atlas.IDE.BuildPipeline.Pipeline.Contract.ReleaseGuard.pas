/// <summary>Daten des Release-Build-Wächters, die Root und Hosting teilen: Projektoptionen, Verstöße und
/// Ergebnis.</summary>
/// <remarks>
/// Daten des Release-Build-Wächters (#533), die Root (Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard) und Hosting
/// (Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard) teilen: Projektoptionen aus der IDE, Verstöße und Ergebnis
/// einer Prüfung.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Verstoßes; bestimmt Text und Hinweis, wo die Option zu ändern ist.</summary>
  TAtlasReleaseIssue = (DebugDefine, DebugInfo, DebugInfoInExe, StackFrames, Assertions, RangeChecks, OverflowChecks,
    Optimization, DebugDcus, RuntimePackages, MemoryLeaks, DebugUnit, VersionMissing, VersionUnchanged,
    VersionMismatch, OutputFolder, DpiUnaware, MapFile, Sbom, BuildEventPath, BuildEventUnchecked,
    BuildEventConfiguration);
  /// <summary>Art eines Befunds der Stückliste (#3617); wie atlas.server.sbom ihn nennt. Vulnerability = Komponente
  /// mit bekannten Schwachstellen oder ohne Updates, VulnerabilitiesUnchecked = keine Antwort von OSV.dev (#3616, nur
  /// mit sbom.vulnerabilities osv). NotChecked trägt das Plugin selbst ein: Der Server gab im Zeitlimit keine
  /// brauchbare Antwort. Die beiden letzten sind Hinweise und halten den Build nie an.</summary>
  TAtlasReleaseSbomKind = (VersionMissing, LicenseMissing, LicenseDenied, LicenseReview, Vulnerability,
    VulnerabilitiesUnchecked, NotChecked);
  /// <summary>Ergebnis einer Prüfung vor dem Build.</summary>
  TAtlasReleaseOutcome = (Passed, Reported, Blocked, Overridden);
{$SCOPEDENUMS OFF}

  /// <summary>Befund der Stückliste für den Build (#3617): Bibliothek ohne Version oder Lizenz, Lizenz nach
  /// sbom.licenses.deny/review, bekannte Schwachstellen (#3616); FileName und Line nennen den uses-Eintrag in der .dpr
  /// (Line 0 = unbekannt).</summary>
  TAtlasReleaseSbomProblem = record
    Kind: TAtlasReleaseSbomKind;
    Component: string;
    License: string;
    Pattern: string;
    /// <summary>Bei Vulnerability die ganze Meldung des Servers, bei VulnerabilitiesUnchecked der Grund; sonst ''.
    /// </summary>
    Detail: string;
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Ein Build-Ereignis der .dproj (#3950): Name der Eigenschaft (PreBuildEvent, PreLinkEvent,
  /// PostBuildEvent), Befehle der geprüften Konfiguration und der Vergleichskonfiguration ('' = keins) und ob der
  /// Rückgabewert des letzten Befehls den Bau nicht abbricht (IgnoreExitCode true bzw. CancelOnError false).</summary>
  TAtlasReleaseBuildEvent = record
    Name: string;
    Command: string;
    /// <summary>Befehl in der Vergleichskonfiguration für dieselbe Plattform: im Release-Wächter Debug (nur mit
    /// HasDebugConfiguration), im Abschnitt „Build-Ereignisse“ auch umgekehrt Release.</summary>
    OtherCommand: string;
    IgnoresExitCode: Boolean;
    /// <summary>Ereignis AName mit dem Befehl der geprüften und der Vergleichskonfiguration; ein Fehler bricht den
    /// Build ab.</summary>
    class function New(const AName, ACommand, AOtherCommand: string): TAtlasReleaseBuildEvent; static;
  end;

  /// <summary>Projektoptionen, wie die IDE sie für den Build verwendet (Rohwerte mit Erbe; '' = nicht gesetzt).
  /// </summary>
  TAtlasReleaseOptions = record
  public const
    /// <summary>Konfiguration, deren Ausgabeordner ein Release nicht teilen soll.</summary>
    cDebugConfiguration = 'Debug';
  public
    /// <summary>Absoluter Pfad der .dproj.</summary>
    Project: string;
    Configuration: string;
    Platform: string;
    /// <summary>Bedingte Symbole (DCC_Define) mit geerbten Werten.</summary>
    Defines: TArray<string>;
    /// <summary>DCC_DebugInformation: 0/false = aus, 1 (begrenzt), 2/true = an.</summary>
    DebugInformation: string;
    /// <summary>DCC_DebugInfoInExe („Mit Debug-Informationen linken“).</summary>
    DebugInfoInExe: string;
    /// <summary>DCC_GenerateStackFrames.</summary>
    StackFrames: string;
    /// <summary>DCC_AssertionsAtRuntime.</summary>
    Assertions: string;
    /// <summary>DCC_RangeChecking.</summary>
    RangeChecks: string;
    /// <summary>DCC_IntegerOverflowCheck.</summary>
    OverflowChecks: string;
    /// <summary>DCC_Optimize (#2301); fehlt sie, gilt die Vorgabe des Compilers (an).</summary>
    Optimization: string;
    /// <summary>DCC_DebugDCUs („Debug-DCUs verwenden“, #2301).</summary>
    DebugDcus: string;
    /// <summary>UsePackages („Mit Laufzeit-Packages linken“) der geprüften Konfiguration (#2301).</summary>
    RuntimePackages: string;
    /// <summary>UsePackages der Konfiguration Debug für dieselbe Plattform; nur mit HasDebugConfiguration.</summary>
    DebugRuntimePackages: string;
    /// <summary>VerInfo_IncludeVerInfo.</summary>
    IncludeVersionInfo: string;
    /// <summary>VerInfo_AutoGenVersion bzw. VerInfo_AutoIncVersion (Build-Nummer automatisch erhöhen).</summary>
    AutoIncrementVersion: string;
    /// <summary>VerInfo_Keys („FileVersion=1.2.0.0;…“).</summary>
    VersionKeys: string;
    /// <summary>VerInfo_MajorVer, VerInfo_MinorVer, VerInfo_Release, VerInfo_Build.</summary>
    MajorVersion: string;
    MinorVersion: string;
    ReleaseVersion: string;
    BuildVersion: string;
    /// <summary>DCC_ExeOutput der geprüften Konfiguration.</summary>
    OutputFolder: string;
    /// <summary>DCC_MapFile (#2642): 0 aus, 1 Segmente, 2 Publics, 3 detailliert; '' = nicht gesetzt (aus).</summary>
    MapFile: string;
    /// <summary>AppDPIAwarenessMode (#2642): None, System, PerMonitor, PerMonitorV2; '' = nicht gesetzt.</summary>
    DpiMode: string;
    /// <summary>Manifest_File (#2642): die Vorlage der IDE ($(BDS)\bin\default_app.manifest), ein eigenes Manifest
    /// oder None; '' = nicht gesetzt.</summary>
    ManifestFile: string;
    /// <summary>Text des eigenen Manifests (#2642), wenn ManifestFile eines nennt und es lesbar ist; sonst ''.
    /// </summary>
    ManifestText: string;
    /// <summary>Version, die das Programm laut build.releaseVersionSource führt (Konstante oder Tag, #2642), und
    /// woher sie stammt; '' = keine Quelle eingestellt oder nicht aufgelöst (dann keine Prüfung).</summary>
    ExpectedVersion: string;
    ExpectedVersionOrigin: string;
    /// <summary>Befunde der Stückliste (#3617, build.sbom = afterRelease und Prüfung sbom an); der Server liefert sie
    /// vor dem Build.</summary>
    SbomProblems: TArray<TAtlasReleaseSbomProblem>;
    /// <summary>Pre-Build-, Pre-Link- und Post-Build-Ereignis mit geerbten Werten (#3950).</summary>
    BuildEvents: TArray<TAtlasReleaseBuildEvent>;
    /// <summary>Gibt es die Konfiguration Debug? Nur dann gilt DebugOutputFolder.</summary>
    HasDebugConfiguration: Boolean;
    /// <summary>DCC_ExeOutput der Konfiguration Debug für dieselbe Plattform.</summary>
    DebugOutputFolder: string;
    /// <summary>Package (.dpk): ohne memoryLeaks, debugUnits, runtimePackages und outputFolder.</summary>
    IsPackage: Boolean;
    /// <summary>Projektquelltext (.dpr) und sein Text, auch ungespeichert; '' = unbekannt.</summary>
    SourceFile: string;
    Source: string;
    /// <summary>Version des letzten erfolgreichen Release-Builds derselben Konfiguration und Plattform; '' = keiner.
    /// </summary>
    LastVersion: string;
  end;

  TAtlasReleaseFinding = record
    Issue: TAtlasReleaseIssue;
    /// <summary>Regel-ID der Prüfung (release-debug-define …), siehe TAtlasReleaseGuard.cRuleIds.</summary>
    Rule: string;
    /// <summary>Gefundener Wert (Symbol, Option, Version, Ordner, Unit); '' ohne.</summary>
    Value: string;
    /// <summary>Sollwert der Compileroption (nur für Optionen mit Sollwert); bei FollowsDebug der Wert der
    /// Konfiguration Debug.</summary>
    Expected: Boolean;
    /// <summary>Der Sollwert ist „wie Debug“ (runtimePackages=asDebug, #2301).</summary>
    FollowsDebug: Boolean;
    /// <summary>Zusatz zum Wert (#2642): bei VersionMismatch die erwartete Version, bei DpiUnaware das eigene
    /// Manifest, bei MapFile die verlangte Stufe (2 Publics, 3 detailliert); sonst ''.</summary>
    Detail: string;
    /// <summary>Woher die erwartete Version stammt (Konstante oder Tag, VersionMismatch).</summary>
    Origin: string;
    /// <summary>Art des Befunds der Stückliste (Issue = Sbom); Value ist die Bibliothek, Origin die Lizenz und Detail
    /// das Muster aus sbom.licenses.deny/review bzw. die Meldung zu den Schwachstellen (#3616).</summary>
    SbomKind: TAtlasReleaseSbomKind;
    /// <summary>Build-Ereignis des Befunds (#3950, PostBuildEvent …); Value ist der absolute Pfad, das Befehlswort
    /// oder die Konfiguration, in der das Ereignis steht, Detail die, in der es fehlt, Line die Zeile im Ereignis.
    /// </summary>
    Event: string;
    /// <summary>Fundstelle im Projektquelltext (memoryLeaks, debugUnits); Zeile ab 1, sonst 0. Bei buildEvents
    /// die Zeile im Befehl des Ereignisses ohne FileName.</summary>
    FileName: string;
    Line: Integer;
  end;

  TAtlasReleaseFindings = TArray<TAtlasReleaseFinding>;

  /// <summary>Was der Release-Wächter in einem Lauf ergeben hat, für die Schrittübersicht (#2302).</summary>
  TAtlasReleaseRunInfo = record
    Outcome: TAtlasReleaseOutcome;
    Findings: TAtlasReleaseFindings;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Warum sich die Version nicht bestimmen ließ.</summary>
  TAtlasVersionProblem = (None, NoSource, ServerMissing, ConstantFailed, NoTag, NoNumber);
{$SCOPEDENUMS OFF}

  /// <summary>Textwert einer Konstanten: True mit AValue, sonst False mit AError (Text des Servers).</summary>
  TAtlasVersionConstantFunc = reference to function(const APath: string; out AValue, AError: string): Boolean;
  /// <summary>Tag am HEAD der Arbeitskopie: True mit AName, False ohne Tag oder Versionsverwaltung.</summary>
  TAtlasVersionTagFunc = reference to function(out AName: string): Boolean;

  /// <summary>Abfragen der Quelle (#2642); nil = nicht verfügbar (kein Server, keine Versionsverwaltung).</summary>
  TAtlasVersionLookups = record
    Constant: TAtlasVersionConstantFunc;
    Tag: TAtlasVersionTagFunc;
  end;

  TAtlasResolvedVersion = record
    Problem: TAtlasVersionProblem;
    /// <summary>Die Stellen der Version ("2.4.0"), '' bei einem Problem.</summary>
    Version: string;
    /// <summary>Tag statt Konstante.</summary>
    IsTag: Boolean;
    /// <summary>Pfad der Konstanten bzw. Name des Tags.</summary>
    Name: string;
    /// <summary>ConstantFailed: Text des Servers; NoNumber: der Wert ohne Versionsnummer.</summary>
    Detail: string;
  end;

implementation

{ TAtlasReleaseBuildEvent }

class function TAtlasReleaseBuildEvent.New(const AName, ACommand, AOtherCommand: string): TAtlasReleaseBuildEvent;
begin
  Result := Default(TAtlasReleaseBuildEvent);
  Result.Name := AName;
  Result.Command := ACommand;
  Result.OtherCommand := AOtherCommand;
end;

end.
