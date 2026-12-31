/// <summary>Vertrag von „Bauen beim Öffnen“ zwischen Entscheidung und IDE-Seite: Ergebnis, Ziel, Dienste und
/// IAtlasOpenBuild.</summary>
/// <remarks>
/// Bauen beim Öffnen (build.onOpen): Vertrag zwischen der Entscheidung (Atlas.IDE.Build.OpenBuild.Providers.Plan) und
/// der IDE-Seite (Atlas.IDE.Build.OpenBuild.Hosting.Service). Die IDE-Seite meldet, was die IDE öffnet, schließt und
/// baut, und fragt, was fällig ist; die Entscheidung kennt weder Open Tools API noch VCL.</remarks>
unit Atlas.IDE.Build.OpenBuild.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Contract;

const
  /// <summary>Auftraggeber in den Compile-Ereignissen (#527): kein Build des Benutzers, also keine Tests nach dem
  /// Build (#69).</summary>
  cAtlasOpenBuildRequestedBy = 'open';

type
  /// <summary>Ergebnis eines Laufs beim Öffnen.</summary>
  TAtlasOpenBuildResult = record
    Total: Integer;
    Succeeded: Integer;
    Failed: Integer;
    /// <summary>Ohne Ergebnis: abgebrochen (z. B. Release-Wächter mit build.gate = block) oder nie gestartet.
    /// </summary>
    NotBuilt: Integer;
    /// <summary>Projektnamen ohne Endung, in der Reihenfolge des Laufs.</summary>
    FailedNames: TArray<string>;
    NotBuiltNames: TArray<string>;
    /// <summary>Erster Grund eines Abbruchs; '' ohne.</summary>
    CancelReason: string;
    /// <summary>Haben alle Projekte des Laufs gebaut (und gab es welche)?</summary>
    function AllSucceeded: Boolean;
  end;

  /// <summary>Zeile der Zusammenfassung am Ende des Laufs.</summary>
  TAtlasOpenBuildLine = (
    /// <summary>Fehlgeschlagene Projekte.</summary>
    Failed,
    /// <summary>Nicht gebaute Projekte.</summary>
    NotBuilt,
    /// <summary>Grund des Abbruchs.</summary>
    Reason,
    /// <summary>Alles gebaut (nur ohne die anderen Zeilen).</summary>
    Succeeded);

  /// <summary>Konfiguration und Plattform eines Projekts für den Lauf (#1293).</summary>
  TAtlasOpenBuildTarget = record
    /// <summary>Zu setzende Konfiguration bzw. Plattform in der Schreibweise des Projekts; '' = wie eingestellt.
    /// </summary>
    Configuration: string;
    Platform: string;
    /// <summary>Die Vorgabe gibt es im Projekt nicht (Konfiguration bzw. aktivierte Plattform).</summary>
    MissingConfiguration: Boolean;
    MissingPlatform: Boolean;
  end;

  /// <summary>Projekte der geladenen Gruppe AGroupFile (AMembers in Reihenfolge der Gruppe, AActive ihr aktives
  /// Projekt oder ''); False, wenn die Gruppe (noch) nicht geladen ist.</summary>
  TAtlasOpenBuildGroupOf = reference to function(const AGroupFile: string; out AMembers: TArray<string>;
    out AActive: string): Boolean;
  /// <summary>Datei des geladenen Projekts zu AFileName (.dpr/.dpk kennt die IDE meist als .dproj); False, wenn es
  /// (noch) nicht geladen ist.</summary>
  TAtlasOpenBuildProjectOf = reference to function(const AFileName: string; out AProject: string): Boolean;

  /// <summary>Was die IDE-Seite vom Rest von Base braucht; setzt die Shell.</summary>
  TAtlasOpenBuildHost = record
    /// <summary>Im Fortschrittsdialog des eigenen Laufs OK drücken (#548).</summary>
    PressProgressOk: TProc;
    /// <summary>Compilerprüfung oder ein modaler Dialog hält den Compiler.</summary>
    CompilerBusy: TFunc<Boolean>;
  end;

  /// <summary>Entscheidung über das Bauen beim Öffnen; Zeiten in Millisekunden (GetTickCount64).</summary>
  IAtlasOpenBuild = interface
    /// <summary>Liest Running.</summary>
    ['{E973BA3B-A9DF-4B0C-862B-311B2495231E}']
    function GetRunning: Boolean;
    /// <summary>Ein Projekt oder eine Projektgruppe wurde geöffnet.</summary>
    procedure Opened(const AFileName: string; ANowMs: Int64);
    /// <summary>Ein Projekt oder eine Gruppe wird geschlossen.</summary>
    procedure Closed(const AFileName: string);
    /// <summary>Ein Lauf ist fällig. AIdleMs: Zeit seit der letzten Eingabe des Benutzers.</summary>
    function Due(ANowMs: Int64; ADelayMs: Integer; AIdleMs: Int64; ADebugging: Boolean): Boolean;
    /// <summary>Projekte des fälligen Laufs nach build.onOpenScope (AScope) und build.onOpenExclude (AExclude).
    /// </summary>
    function Plan(const AScope, AExclude: string; const AGroupOf: TAtlasOpenBuildGroupOf;
      const AProjectOf: TAtlasOpenBuildProjectOf; ANowMs: Int64): TArray<string>;
    /// <summary>Ein Build der IDE beginnt.</summary>
    procedure BuildStarted;
    /// <summary>Ein Build der IDE ist beendet.</summary>
    procedure BuildFinished;
    /// <summary>Der eigene Lauf mit den Projekten AProjects beginnt zur Zeit ANowMs.</summary>
    procedure RunStarted(const AProjects: TArray<string>; ANowMs: Int64);
    /// <summary>Das Projekt AFileName des Laufs ist fertig, mit oder ohne Erfolg.</summary>
    procedure ProjectFinished(const AFileName: string; ASucceeded: Boolean);
    /// <summary>Das Projekt AFileName des Laufs wurde mit dem Grund AReason abgebrochen.</summary>
    procedure ProjectCancelled(const AFileName, AReason: string);
    /// <summary>Alle Projekte des Laufs haben ein Ergebnis.</summary>
    function RunComplete: Boolean;
    /// <summary>Der eigene Lauf dauert zu lange (Ende nie gemeldet).</summary>
    function RunOverdue(ANowMs: Int64): Boolean;
    /// <summary>Ergebnis des Laufs: Zahl gebaut, gescheitert, nicht gebaut und Grund eines Abbruchs; beendet den
    /// Lauf.</summary>
    function RunFinished: TAtlasOpenBuildResult;
    /// <summary>Ist AFileName eine Projektgruppe (.groupproj)?</summary>
    function IsGroupFile(const AFileName: string): Boolean;
    /// <summary>Ist AFileName ein Projekt (.dproj, .dpr, .dpk) oder eine Projektgruppe?</summary>
    function IsProjectFile(const AFileName: string): Boolean;
    /// <summary>Ziel aus den Vorgaben AWanted… und dem, was das Projekt kennt (#1293).</summary>
    function ChooseTarget(const AWantedConfiguration, AWantedPlatform: string;
      const AConfigurations, APlatforms: TArray<string>): TAtlasOpenBuildTarget;
    /// <summary>Weicht ATarget von der Auswahl im Projekt ab?</summary>
    function Switches(const ATarget: TAtlasOpenBuildTarget; const ACurrentConfiguration,
      ACurrentPlatform: string): Boolean;
    /// <summary>Weicht die Vorgabe AWanted von der Auswahl ACurrent ab? Ohne Vorgabe nie.</summary>
    function Differs(const AWanted, ACurrent: string): Boolean;
    /// <summary>Lohnt die Zusammenfassung am Ende des Laufs?</summary>
    function SummaryNeeded(const AOutcome: TAtlasOpenBuildResult; ANoteCount: Integer): Boolean;
    /// <summary>Schwere der Zusammenfassung: Fehler bei gescheiterten Projekten, Warnung bei nicht gebauten oder
    /// Hinweisen, sonst Info.</summary>
    function SummarySeverity(const AOutcome: TAtlasOpenBuildResult; AHasNotes: Boolean): TAtlasNotificationSeverity;
    /// <summary>Zeilen der Zusammenfassung (gescheitert, nicht gebaut, abgebrochen) nach dem Ergebnis
    /// AOutcome.</summary>
    function SummaryLines(const AOutcome: TAtlasOpenBuildResult): TArray<TAtlasOpenBuildLine>;
    /// <summary>Läuft gerade ein eigener Lauf?</summary>
    property Running: Boolean read GetRunning;
  end;

implementation

{ TAtlasOpenBuildResult }

function TAtlasOpenBuildResult.AllSucceeded: Boolean;
begin
  Result := (Total > 0) and (Succeeded = Total);
end;

end.
