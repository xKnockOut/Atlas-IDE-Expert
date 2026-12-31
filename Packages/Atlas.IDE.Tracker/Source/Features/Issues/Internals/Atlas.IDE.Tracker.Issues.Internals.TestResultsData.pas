/// <summary>Daten der Kachel „Testergebnisse“: Projekte, Zusammenfassungen und Jobs, zwischengespeichert.</summary>
/// <remarks>
/// Daten der Kachel „Testergebnisse“ (#763): Projekte der Willkommensseite,
/// ihre Zusammenfassungen aus Base samt Branch (#571; beides über
/// IAtlasTrackerWelcome) und die Jobs aus der .atlas (#486, über TeamOf);
/// liest beides höchstens alle cCacheMs neu. Eigene Unit neben
/// Atlas.IDE.Tracker.Issues.Providers.TestResults (Quelle und Abfrage). Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TestResultsData;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Tracker.Issues.Internals.TestResults,
  Atlas.IDE.Tracker.Issues.Contract.Welcome;

type
  /// <summary>Stand der .atlas für AProject (.dproj); leer, wenn die Einstellung TeamFile aus ist.</summary>
  TAtlasTestResultsTeamLookup = reference to function(const AProject: string): TAtlasTeamSettings;

  /// <summary>Projekte, Zusammenfassungen und Jobs der Kachel; liest .atlas und Zusammenfassungen höchstens alle
  /// cCacheMs neu. Hauptthread.</summary>
  TAtlasTestResultsData = class
  public const
    /// <summary>So lange gelten gelesene Jobs und Zusammenfassungen.</summary>
    cCacheMs = 5000;
  private type
    TCachedJob = record
      Job: TAtlasCiJob;
      Tick: UInt64;
    end;
    TCachedSummary = record
      Summary: TAtlasProjectSummary;
      Tick: UInt64;
    end;
  private
    FLink: IAtlasTrackerWelcome;
    FTeamOf: TAtlasTestResultsTeamLookup;
    FQuerying: TDictionary<string, Boolean>;
    FJobs: TDictionary<string, TCachedJob>;
    FSummaries: TDictionary<string, TCachedSummary>;
    FSelected: string;
    /// <summary>Zusammenfassung des Projekts AProject, zwischengespeichert.</summary>
    function SummaryOf(const AProject: string): TAtlasProjectSummary;
    /// <summary>Job des Build-Servers für AProject und ABranch, zwischengespeichert.</summary>
    function JobOf(const AProject, ABranch: string): TAtlasCiJob;
    /// <summary>Job für AProject und ABranch aus der .atlas lesen.</summary>
    function ReadJob(const AProject, ABranch: string): TAtlasCiJob;
  public
    /// <summary>Daten über ALink und ATeamOf.</summary>
    constructor Create(const ALink: IAtlasTrackerWelcome; const ATeamOf: TAtlasTestResultsTeamLookup);
    destructor Destroy; override;
    /// <summary>Normierter Pfad als Schlüssel.</summary>
    class function KeyOf(const AProject: string): string; static;
    /// <summary>Gezeigte Projekte; ACi = welcomePage.tests.ci (ohne weder .atlas noch Netz).</summary>
    function Projects(ACi: Boolean): TArray<TAtlasTestProject>;
    /// <summary>Zusammenfassung von AProject neu lesen ('' = alle).</summary>
    procedure Forget(const AProject: string);
    /// <summary>Abfrage der Projekte AProjects läuft bzw. ist fertig.</summary>
    procedure SetQuerying(const AProjects: TArray<string>; AQuerying: Boolean);
    /// <summary>Verbindung zur Willkommensseite und .atlas loslassen (Stop); danach keine Projekte.</summary>
    procedure Release;
    /// <summary>Gewähltes Projekt.</summary>
    property Selected: string read FSelected write FSelected;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.TestFetch,
  Atlas.IDE.Base.Foundation.WelcomeTiles;

{ TAtlasTestResultsData }

constructor TAtlasTestResultsData.Create(const ALink: IAtlasTrackerWelcome;
  const ATeamOf: TAtlasTestResultsTeamLookup);
begin
  inherited Create;
  FLink := ALink;
  FTeamOf := ATeamOf;
  FQuerying := TDictionary<string, Boolean>.Create;
  FJobs := TDictionary<string, TCachedJob>.Create;
  FSummaries := TDictionary<string, TCachedSummary>.Create;
end;

destructor TAtlasTestResultsData.Destroy;
begin
  FSummaries.Free;
  FJobs.Free;
  FQuerying.Free;
  inherited;
end;

function TAtlasTestResultsData.SummaryOf(const AProject: string): TAtlasProjectSummary;
var
  mCached: TCachedSummary;
  mVcs: TAtlasProjectVcs;
begin
  // Die Zusammenfassung nicht bei jedem Zeichnen lesen.
  if FSummaries.TryGetValue(KeyOf(AProject), mCached) and
    TAtlasTestFetchPlan.Fresh(mCached.Tick, GetTickCount64, cCacheMs) then
  begin
    Exit(mCached.Summary);
  end;
  if (FLink = nil) or not FLink.LoadSummary(AProject, Result) then
  begin
    Result := TAtlasProjectSummary.Create(AProject);
  end;
  // Branch frisch aus dieser Sitzung, sonst der gespeicherte.
  mVcs := TAtlasProjectVcs.Empty;
  if FLink <> nil then
  begin
    mVcs := FLink.VcsOf(AProject);
  end;
  if mVcs.Branch <> '' then
  begin
    Result.Vcs := mVcs;
  end;
  mCached.Summary := Result;
  mCached.Tick := GetTickCount64;
  FSummaries.AddOrSetValue(KeyOf(AProject), mCached);
end;

function TAtlasTestResultsData.JobOf(const AProject, ABranch: string): TAtlasCiJob;
var
  mKey: string;
  mCached: TCachedJob;
begin
  // .atlas nicht bei jedem Zeichnen lesen.
  mKey := KeyOf(AProject) + '|' + ABranch;
  if FJobs.TryGetValue(mKey, mCached) and TAtlasTestFetchPlan.Fresh(mCached.Tick, GetTickCount64, cCacheMs) then
  begin
    Exit(mCached.Job);
  end;
  Result := ReadJob(AProject, ABranch);
  mCached.Job := Result;
  mCached.Tick := GetTickCount64;
  FJobs.AddOrSetValue(mKey, mCached);
end;

function TAtlasTestResultsData.ReadJob(const AProject, ABranch: string): TAtlasCiJob;
var
  mTeam: TAtlasTeamSettings;
begin
  Result := TAtlasTestFetchPlan.NoJob;
  if not Assigned(FTeamOf) then
  begin
    Exit;
  end;
  try
    mTeam := FTeamOf(AProject);
    Result := TAtlasTestFetchPlan.JobOfProject(mTeam.Ci,
      TAtlasTrackerIssuesSettings.Current.WelcomePageTestsCiProvider, ABranch,
      AProject);
  except
    // .atlas nicht lesbar: ohne Build-Server.
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Tracker, E);
    end;
  end;
end;

class function TAtlasTestResultsData.KeyOf(const AProject: string): string;
begin
  Result := SummaryNormalizedPath(AProject);
end;

function TAtlasTestResultsData.Projects(ACi: Boolean): TArray<TAtlasTestProject>;
var
  mProject: TAtlasWelcomeProject;
  mItem: TAtlasTestProject;
begin
  Result := nil;
  if FLink = nil then
  begin
    Exit;
  end;
  for mProject in FLink.Projects do
  begin
    mItem := Default(TAtlasTestProject);
    mItem.Project := mProject.Project;
    mItem.Summary := SummaryOf(mProject.Project);
    mItem.Job := TAtlasTestFetchPlan.NoJob;
    // Ohne welcomePage.tests.ci weder .atlas lesen noch Netz.
    if ACi then
    begin
      mItem.Job := JobOf(mProject.Project, mItem.Summary.Vcs.Branch);
    end;
    mItem.Querying := FQuerying.ContainsKey(KeyOf(mProject.Project));
    Result := Result + [mItem];
  end;
end;

procedure TAtlasTestResultsData.Release;
begin
  FLink := nil;
  FTeamOf := nil;
end;

procedure TAtlasTestResultsData.Forget(const AProject: string);
begin
  if AProject = '' then
  begin
    FSummaries.Clear;
  end
  else
  begin
    FSummaries.Remove(KeyOf(AProject));
  end;
end;

procedure TAtlasTestResultsData.SetQuerying(const AProjects: TArray<string>; AQuerying: Boolean);
var
  mProject: string;
begin
  for mProject in AProjects do
  begin
    if AQuerying then
    begin
      FQuerying.AddOrSetValue(KeyOf(mProject), True);
    end
    else
    begin
      FQuerying.Remove(KeyOf(mProject));
    end;
  end;
end;

end.
