unit Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

// Daten des Release-Build-Wächters (#533), die Root (Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard) und Hosting
// (Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseGuard) teilen: Projektoptionen aus der IDE, Verstöße und
// Ergebnis einer Prüfung.

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Art eines Verstoßes; bestimmt Text und Hinweis, wo die Option zu ändern ist.</summary>
  TAtlasReleaseIssue = (DebugDefine, DebugInfo, DebugInfoInExe, StackFrames, Assertions, RangeChecks, OverflowChecks,
    Optimization, DebugDcus, RuntimePackages, MemoryLeaks, DebugUnit, VersionMissing, VersionUnchanged, OutputFolder);
  /// <summary>Ergebnis einer Prüfung vor dem Build.</summary>
  TAtlasReleaseOutcome = (Passed, Reported, Blocked, Overridden);
{$SCOPEDENUMS OFF}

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
    /// <summary>Fundstelle im Projektquelltext (memoryLeaks, debugUnits); Zeile ab 1, sonst 0.</summary>
    FileName: string;
    Line: Integer;
  end;

  TAtlasReleaseFindings = TArray<TAtlasReleaseFinding>;

  /// <summary>Was der Release-Wächter in einem Lauf ergeben hat, für die Schrittübersicht (#2302).</summary>
  TAtlasReleaseRunInfo = record
    Outcome: TAtlasReleaseOutcome;
    Findings: TAtlasReleaseFindings;
  end;

implementation

end.
