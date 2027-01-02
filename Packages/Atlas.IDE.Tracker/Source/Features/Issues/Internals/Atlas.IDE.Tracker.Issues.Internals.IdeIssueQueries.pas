/// <summary>Sitzung „Meine Issues“ als Quelle der Abfragen für eigene Kacheln.</summary>
/// <remarks>
/// Abfragen für eigene Kacheln der Willkommensseite (#3807), Anbindung an die IDE: TAtlasIdeIssueQuerySource gibt
/// Atlas.IDE.Tracker.Issues.Internals.IssueQueries die Einstellungen, den Tracker des Delphi-Projekts (derselbe Stand
/// wie „Meine Issues“, TAtlasIdeIssuesContext), Anbieter und Netz, den Hintergrund (TAtlasBackgroundJobs) und die
/// Vorschau „Atlas-Issue“. Hier steht keine Entscheidung; die treffen IssueQueryPlan und IssueQueryRuns.
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeIssueQueries;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.IssueCommands,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueries,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueryPlan,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesServices;

type
  /// <summary>Quelle der Abfragen in der IDE.</summary>
  TAtlasIdeIssueQuerySource = class(TInterfacedObject, IAtlasIssueQuerySource)
  public const
    /// <summary>So lange wartet Stop auf die abgebrochene Anfrage.</summary>
    cStopWaitMs = 1000;
  private
    /// <summary>Zustand der Sitzung.</summary>
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Dienste der Sitzung (Änderungsnummer der Zugänge).</summary>
    FServices: TAtlasIdeIssuesServices;
    /// <summary>Befehle der Sitzung (Vorschau, Browser).</summary>
    FCommands: TAtlasIdeIssueCommands;
    /// <summary>Hintergrund der Anfragen.</summary>
    FJobs: TAtlasBackgroundJobs;
  public
    /// <summary>AContext, AServices und ACommands gehören „Meine Issues“ und leben bis nach Stop.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
      ACommands: TAtlasIdeIssueCommands);
    /// <summary>Beendet den Hintergrund wie Stop.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Book(const AProject: string): TAtlasIssueQueryBook;
    /// <inheritdoc/>
    function ProviderOf(const AName: string): IAtlasTrackerProvider;
    /// <inheritdoc/>
    function TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget):
      IAtlasCiTransport;
    /// <inheritdoc/>
    function AccessNumber: Integer;
    /// <inheritdoc/>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <inheritdoc/>
    procedure Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <inheritdoc/>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.Settings;

{ TAtlasIdeIssueQuerySource }

constructor TAtlasIdeIssueQuerySource.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
  ACommands: TAtlasIdeIssueCommands);
begin
  inherited Create;
  FContext := AContext;
  FServices := AServices;
  FCommands := ACommands;
  FJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Tracker);
end;

destructor TAtlasIdeIssueQuerySource.Destroy;
begin
  FJobs.Free;
  inherited Destroy;
end;

function TAtlasIdeIssueQuerySource.Book(const AProject: string): TAtlasIssueQueryBook;
var
  mSettings: TAtlasTrackerIssuesValues;
  mCached: TAtlasIssuesCachedTarget;
begin
  mSettings := TAtlasTrackerIssuesSettings.Current;
  Result := Default(TAtlasIssueQueryBook);
  Result.Queries := TAtlasTrackerQueries.Read(mSettings.IssuesQueries);
  Result.Connections := TAtlasTrackerConnections.Read(mSettings.IssuesConnections);
  if AProject <> '' then
  begin
    mCached := FContext.CachedTargetOf(AProject);
    Result.ProjectTarget := mCached.Target;
    Result.ProjectConnection := mCached.Connection;
  end;
end;

function TAtlasIdeIssueQuerySource.ProviderOf(const AName: string): IAtlasTrackerProvider;
begin
  Result := FContext.ProviderOf(AName);
end;

function TAtlasIdeIssueQuerySource.TransportOf(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := FContext.TransportOf(AProvider, ATarget);
end;

function TAtlasIdeIssueQuerySource.AccessNumber: Integer;
begin
  Result := FServices.AccessNumber;
end;

function TAtlasIdeIssueQuerySource.Run(const AWork, ADone: TProc): Boolean;
begin
  // ADone beginnt die nächste Anfrage. Auch bei abgeschaltetem Tracker: Sonst stünde die Warteschlange für immer,
  // und die Kachel bliebe auf „lädt“, auch nach dem Wiedereinschalten.
  Result := FJobs.RunAndDeliver(AWork, ADone);
end;

procedure TAtlasIdeIssueQuerySource.Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  FCommands.ShowIssue(ATarget, AKey);
end;

procedure TAtlasIdeIssueQuerySource.Stop;
begin
  FJobs.Stop(cStopWaitMs);
end;

end.
