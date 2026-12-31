/// <summary>Was das Feature Testing der Shell und den Host-Adaptern anbietet: Lebensdauer, Befehle, Testlisten, Läufe,
/// „Vergleichen“ und Marken der Rinne.</summary>
/// <remarks>
/// Testing.Providers.Service setzt alle Interfaces um; die Shell erzeugt nur den Provider. Ein Aufruf ohne laufende
/// Tests tut nichts bzw. liefert False oder nil. Alles nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Service;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Contract.Marks;

{$SCOPEDENUMS ON}

type
  /// <summary>Befehle des Features. Kennung, Name und Ort in den Menüs bestimmt die Shell.</summary>
  TAtlasTestsAction = (
    // Läufe (#69, #1353, #1770, #585, #1817).
    RunAll, RunFailed, RunAffected, RunStale, RunAtCursor, DebugAtCursor, RunProjectUnits,
    // Fenster „Atlas-Tests“ (#1776, #1773) und Auswertungen (#1779, #1772, #1881, #1783, #2627).
    ShowExplorer, ShowFlaky, CompareValues, ShowSlowest, CleanApprovalFiles, ListUntested, ShowTestProfile,
    // Testfälle und Testunits (#1879, #2173, #1821, #1873, #1880).
    EditCaseTable, SuggestBoundaryCases, NewTestUnitFor, TestFromDebugStop, SetUpLeakCheck,
    // Serien, Benchmarks, Spuren und Suchen (#1782, #2622, #2625, #2400, #3932, #4003).
    RepeatTest, ShuffleTests, ShuffleAgain, MeasureBenchmark, TraceTests, CancelSeries, FindCulprit,
    FindBreakingCommit, FindBreakingChange,
    // Testabdeckung (#275, #2405) und Mutationslauf (#1460, #2406).
    LoadCoverage, ClearCoverage, ShowPatchCoverage, MutateMethod, MutateUnit, MutateChanged, CancelMutation,
    SuggestMutantTest);

  /// <summary>Art der Marken in der Rinne: Testabdeckung (#275), Zweigabdeckung (#2617), Mutationslauf (#1460).
  /// </summary>
  TAtlasTestsMarkKind = (Coverage, Branches, Mutation);

  /// <summary>Lebensdauer des Features: Dienste, Testläufer, Testabdeckung, Einstellungen und Thema.</summary>
  IAtlasTestsLifetime = interface
    ['{0C6B7D52-3E0E-4C43-9B5E-7A6B1C52D8F1}']
    /// <summary>Beim Anmelden: Dienste AServices setzen.</summary>
    procedure Attach(const AServices: TAtlasTestsHostServices);
    /// <summary>Beim Abmelden: Dienste zurücknehmen (Modulregel 3).</summary>
    procedure Detach;
    /// <summary>Testläufer und alles, was mit ihm lebt, anlegen.</summary>
    procedure StartRuns;
    /// <summary>Testläufer und seine Teile freigeben.</summary>
    procedure StopRuns;
    /// <summary>Gibt es den Testläufer?</summary>
    function RunsStarted: Boolean;
    /// <summary>Testabdeckung (#275) starten; sie liest nur einen Bericht und braucht den Testläufer nicht.</summary>
    procedure StartCoverage;
    /// <summary>Testabdeckung beenden.</summary>
    procedure StopCoverage;
    /// <summary>Läuft die Testabdeckung?</summary>
    function CoverageStarted: Boolean;
    /// <summary>Grenzen der Einstellungen des Features anmelden; gelten, bis die Anmeldung gelöst wird.</summary>
    function AddSettingsRule: IAtlasRegistration;
    /// <summary>Geänderte Einstellungen anwenden.</summary>
    procedure ApplySettings;
    /// <summary>Fenster an das geänderte Thema der IDE anpassen.</summary>
    procedure ThemeChanged;
  end;

  /// <summary>Befehle des Features.</summary>
  IAtlasTestsCommands = interface
    ['{5B0C9A6E-7C0F-4C0B-8E4D-2F1B6E9A3D74}']
    /// <summary>Ist AAction nach Einstellungen und Zustand anzubieten?</summary>
    function Visible(AAction: TAtlasTestsAction): Boolean;
    /// <summary>AAction ausführen; nichts, wenn es den Teil dafür gerade nicht gibt.</summary>
    procedure Execute(AAction: TAtlasTestsAction);
  end;

  /// <summary>Testlisten (#2167).</summary>
  IAtlasTestsLists = interface
    ['{E2A41D0B-95C7-4F6A-A3B8-61D07C5F9E20}']
    /// <summary>Namen der Testlisten des gewählten Testprojekts; nil ohne tests.run oder Testläufer.</summary>
    function Names: TArray<string>;
    /// <summary>Testliste AName ausführen.</summary>
    procedure Run(const AName: string);
    /// <summary>Zuletzt benutzte Testliste ausführen; False ohne eine.</summary>
    function RunLast: Boolean;
    /// <summary>Sind Testlisten eingeschaltet (tests.lists)?</summary>
    function Wanted: Boolean;
  end;

  /// <summary>Läufe für Base und andere Module.</summary>
  IAtlasTestsRuns = interface
    ['{91F3C8D7-0A2E-4B65-8D19-C47E5A60B3F2}']
    /// <summary>Build von AProject endete, ASucceeded nach der gemeinsamen Bewertung (#530): Tests nach dem Build.
    /// </summary>
    procedure BuildFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
    /// <summary>Tests ATests aus AFileName ausführen; ohne Testläufer eine Meldung.</summary>
    procedure RunTests(const AFileName: string; const ATests: TArray<string>);
    /// <summary>Alle Tests von ATestProject ausführen; False mit Grund.</summary>
    function RunProject(const ATestProject: string; out AReason: string): Boolean;
    /// <summary>Test AFullName aus AProject im Debugger starten; False mit Grund.</summary>
    function DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
    /// <summary>Stelle des Tests AFullName in AProject.</summary>
    function LocateByName(const AProject, AFullName: string; out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Läuft ein Testlauf oder ein Mutationslauf?</summary>
    function Busy: Boolean;
    /// <summary>AFileName wurde gespeichert: Testunit neu lesen, betroffene Tests ausführen (#1775).</summary>
    procedure FileSaved(const AFileName: string);
  end;

  /// <summary>Erwartet und erhalten der Fehlschläge des letzten Laufs (#1779).</summary>
  IAtlasTestsComparison = interface
    ['{7D2E5F18-B4C9-4A73-9E06-3F8A1D6C0B95}']
    /// <summary>Hat ein Fehlschlag an ALine Werte?</summary>
    function HasValuesAt(ALine: Integer): Boolean;
    /// <summary>Werte des Fehlschlags an ALine vergleichen.</summary>
    procedure CompareAt(ALine: Integer);
    /// <summary>Hat der Test AFullName Werte?</summary>
    function HasValues(const AFullName: string): Boolean;
    /// <summary>Werte des Tests AFullName vergleichen.</summary>
    procedure Compare(const AFullName: string);
  end;

  /// <summary>Marken des Features in der Rinne.</summary>
  IAtlasTestsMarksSource = interface
    ['{C48B06E1-2D57-49FA-B1C3-90E6F7A25D8B}']
    /// <summary>Neue Marken der Art AKind.</summary>
    function NewMarks(AKind: TAtlasTestsMarkKind): IAtlasTestsMarks;
  end;

implementation

end.
