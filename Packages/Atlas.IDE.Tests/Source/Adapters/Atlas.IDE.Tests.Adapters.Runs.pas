/// <summary>Läufe des Moduls Tests für Base und andere Module: Testläufe, Build-Bewertung, Debuggen und
/// Speichern.</summary>
/// <remarks>
/// Läufe des Moduls Tests für Base und andere Module (#69, #1120, #763, #764, #1775): TAtlasTestsRuns erfüllt
/// IAtlasTestRunner (Auswirkungsanalyse von Base, Willkommensseite), IAtlasTestsSource
/// (Atlas.IDE.Base.Foundation.Tests,
/// Karte Tests und Schnellaktionen der Willkommensseite), IAtlasBuildVerdictListener (Tests nach dem Build, nach
/// derselben Bewertung wie Zusammenfassung und Benachrichtigung, #530) und IAtlasFollowsSaves (Fenster „Atlas-Tests“
/// #1776 und betroffene Tests beim Speichern #1775). Was dahinter steht (Läufer, Debugger-Teil, Tests beim Speichern),
/// reicht die Shell (Atlas.IDE.Tests.Shell.Runs) als Methodenreferenzen in TAtlasTestsRunsHooks herein; der Adapter
/// kennt keine Unit des Features.</remarks>
unit Atlas.IDE.Tests.Adapters.Runs;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Base.Foundation.Tests;

type
  /// <summary>IAtlasBuildVerdictListener.BuildEvaluated.</summary>
  TAtlasTestsBuildEvaluatedProc = reference to procedure(const AMessages: TArray<TAtlasCompilerMessage>;
    const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
  /// <summary>IAtlasTestRunner.RunTests.</summary>
  TAtlasTestsRunTestsProc = reference to procedure(const AFileName: string; const ATests: TArray<string>);
  /// <summary>IAtlasTestsSource.RunProject.</summary>
  TAtlasTestsRunProjectFunc = reference to function(const ATestProject: string; out AReason: string): Boolean;
  /// <summary>IAtlasTestsSource.DebugByName.</summary>
  TAtlasTestsDebugByNameFunc = reference to function(const AProject, AFullName: string;
    out AReason: string): Boolean;
  /// <summary>IAtlasTestsSource.LocateByName.</summary>
  TAtlasTestsLocateByNameFunc = reference to function(const AProject, AFullName: string; out AFileName: string;
    out ALine: Integer): Boolean;
  /// <summary>Gespeicherte Datei (IAtlasFollowsSaves.FileSaved).</summary>
  TAtlasTestsFileProc = reference to procedure(const AFileName: string);

  /// <summary>Was die Läufe aus der Shell brauchen; jede Referenz ist gesetzt.</summary>
  TAtlasTestsRunsHooks = record
    BuildEvaluated: TAtlasTestsBuildEvaluatedProc;
    RunTests: TAtlasTestsRunTestsProc;
    RunProject: TAtlasTestsRunProjectFunc;
    DebugByName: TAtlasTestsDebugByNameFunc;
    LocateByName: TAtlasTestsLocateByNameFunc;
    Busy: TFunc<Boolean>;
    FileSaved: TAtlasTestsFileProc;
  end;

  TAtlasTestsRuns = class(TInterfacedObject, IAtlasBuildVerdictListener, IAtlasTestRunner, IAtlasTestsSource,
    IAtlasFollowsSaves)
  private
    FHooks: TAtlasTestsRunsHooks;
  public
    /// <summary>Adapter mit den Haken AHooks anlegen, über die er die Läufe der Shell erreicht.</summary>
    constructor Create(const AHooks: TAtlasTestsRunsHooks);
    /// <inheritdoc/>
    procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
    /// <inheritdoc/>
    procedure RunTests(const AFileName: string; const ATests: TArray<string>);
    /// <inheritdoc/>
    function RunProject(const ATestProject: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function LocateByName(const AProject, AFullName: string; out AFileName: string; out ALine: Integer): Boolean;
    /// <inheritdoc/>
    function Busy: Boolean;
    /// <inheritdoc/>
    procedure FileSaved(const AFileName: string);
  end;

implementation

{ TAtlasTestsRuns }

constructor TAtlasTestsRuns.Create(const AHooks: TAtlasTestsRunsHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasTestsRuns.BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  FHooks.BuildEvaluated(AMessages, AProject, AVerdict);
end;

procedure TAtlasTestsRuns.RunTests(const AFileName: string; const ATests: TArray<string>);
begin
  FHooks.RunTests(AFileName, ATests);
end;

function TAtlasTestsRuns.RunProject(const ATestProject: string; out AReason: string): Boolean;
begin
  Result := FHooks.RunProject(ATestProject, AReason);
end;

function TAtlasTestsRuns.DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
begin
  Result := FHooks.DebugByName(AProject, AFullName, AReason);
end;

function TAtlasTestsRuns.LocateByName(const AProject, AFullName: string; out AFileName: string;
  out ALine: Integer): Boolean;
begin
  Result := FHooks.LocateByName(AProject, AFullName, AFileName, ALine);
end;

function TAtlasTestsRuns.Busy: Boolean;
begin
  Result := FHooks.Busy();
end;

procedure TAtlasTestsRuns.FileSaved(const AFileName: string);
begin
  FHooks.FileSaved(AFileName);
end;

end.
