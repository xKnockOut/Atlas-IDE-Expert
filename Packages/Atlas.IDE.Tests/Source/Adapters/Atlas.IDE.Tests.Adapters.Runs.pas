/// <summary>Läufe des Moduls Tests für Base und andere Module: Testläufe, Build-Bewertung, Debuggen und
/// Speichern.</summary>
/// <remarks>
/// Läufe des Moduls Tests für Base und andere Module (#69, #1120, #763, #764, #1775): TAtlasTestsRuns erfüllt
/// IAtlasTestRunner (Auswirkungsanalyse von Base, Willkommensseite), IAtlasTestsSource
/// (Atlas.IDE.Base.Foundation.Tests,
/// Karte Tests und Schnellaktionen der Willkommensseite), IAtlasBuildVerdictListener (Tests nach dem Build, nach
/// derselben Bewertung wie Zusammenfassung und Benachrichtigung, #530) und IAtlasFollowsSaves (Fenster „Atlas-Tests“
/// #1776 und betroffene Tests beim Speichern #1775) und übersetzt sie zur Schnittstelle IAtlasTestsRuns des Features
/// Testing.</remarks>
unit Atlas.IDE.Tests.Adapters.Runs;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Tests.Testing.Contract.Service;

type
  /// <summary>Läufe des Features Testing für Base und andere Module.</summary>
  TAtlasTestsRuns = class(TInterfacedObject, IAtlasBuildVerdictListener, IAtlasTestRunner, IAtlasTestsSource,
    IAtlasFollowsSaves)
  private
    FRuns: IAtlasTestsRuns;
  public
    /// <summary>Adapter über die Läufe ARuns des Features Testing anlegen.</summary>
    constructor Create(const ARuns: IAtlasTestsRuns);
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

constructor TAtlasTestsRuns.Create(const ARuns: IAtlasTestsRuns);
begin
  inherited Create;
  FRuns := ARuns;
end;

procedure TAtlasTestsRuns.BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  // Nach derselben Bewertung wie Zusammenfassung und Benachrichtigung (#530).
  FRuns.BuildFinished(AProject, AVerdict.Effective);
end;

procedure TAtlasTestsRuns.RunTests(const AFileName: string; const ATests: TArray<string>);
begin
  FRuns.RunTests(AFileName, ATests);
end;

function TAtlasTestsRuns.RunProject(const ATestProject: string; out AReason: string): Boolean;
begin
  Result := FRuns.RunProject(ATestProject, AReason);
end;

function TAtlasTestsRuns.DebugByName(const AProject, AFullName: string; out AReason: string): Boolean;
begin
  Result := FRuns.DebugByName(AProject, AFullName, AReason);
end;

function TAtlasTestsRuns.LocateByName(const AProject, AFullName: string; out AFileName: string;
  out ALine: Integer): Boolean;
begin
  Result := FRuns.LocateByName(AProject, AFullName, AFileName, ALine);
end;

function TAtlasTestsRuns.Busy: Boolean;
begin
  Result := FRuns.Busy;
end;

procedure TAtlasTestsRuns.FileSaved(const AFileName: string);
begin
  FRuns.FileSaved(AFileName);
end;

end.
