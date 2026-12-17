/// <summary>CI-Anbieter GitHub Actions ohne VCL: Adressen der REST-API, Lesen der Antwort und Ablauf einer
/// Abfrage.</summary>
/// <remarks>
/// CI-Anbieter GitHub Actions (#1435), ohne VCL und Open Tools API: Adressen
/// der REST-API, Lesen der Antwort und Ablauf einer Abfrage. Das Netz kommt
/// über IAtlasCiTransport von außen, damit alles hier ohne Server testbar ist.
/// - Job: "owner/repo" (alle Workflows) oder "owner/repo/&lt;Workflow&gt;" mit Datei
///   oder Nummer des Workflows ("ci.yml"). Server: https://github.com (API auf
///   api.github.com) oder GitHub Enterprise (API unter &lt;url&gt;/api/v3).
/// - Lauf: .../actions/runs bzw. .../actions/workflows/&lt;wf&gt;/runs mit
///   status=completed&amp;per_page=1, bei Multibranch dazu branch=&lt;Branch&gt;.
///   Nummer = run_number, Ergebnis aus conclusion; ein Lauf, der (bei älteren
///   Servern trotz Filter) nicht fertig ist, bleibt ohne Ergebnis. Keine Läufe
///   = NotFound.
/// - Testbericht: GitHub hat keinen; JUnit-Artefakte (ZIP) liest Atlas noch
///   nicht, die Tests bleiben unbekannt (TestsKnown False).
/// - Browser: die Läufe des Workflows (und Branches) aus der eingetragenen
///   Adresse; die Seite eines einzelnen Laufs bräuchte seine Kennung, die nicht
///   in die Build-Nummer passt.
/// Öffentliche Repositorys lassen sich ohne Token lesen.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.GitHubActions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract;

type
  TAtlasGitHubActionsProvider = class(TInterfacedObject, IAtlasCiProvider)
  public const
    cProviderName = 'github';
  public
    /// <summary>Adresse der Läufe (letzter abgeschlossener zuerst); '' ohne Server oder ohne "owner/repo".</summary>
    class function RunsApiUrl(const AJob: TAtlasCiJob): string; static;
    /// <summary>Antwort von .../runs lesen. False mit NotFound ohne Lauf, mit Invalid bei ungültiger Antwort.
    /// </summary>
    class function ParseRuns(const AJson: string; out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError):
      Boolean; static;
    { IAtlasCiProvider }
    /// <inheritdoc/>
    function Name: string;
    /// <inheritdoc/>
    function Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function BuildPage(const AJob: TAtlasCiJob; ANumber: Integer): string;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.CiReports;

const
  cGitHubServer = 'https://github.com';
  cGitHubApi = 'https://api.github.com';
  // Teile des Jobs: "owner/repo" bzw. "owner/repo/workflow".
  cRepositoryParts = 2;
  cWorkflowParts = 3;

type
  /// <summary>Repository und Workflow aus dem Job.</summary>
  TRepository = record
    Owner: string;
    Name: string;
    Workflow: string;
    /// <summary>"owner/repo" bzw. "owner/repo/workflow" mit Server gelesen.</summary>
    function Read(const AJob: TAtlasCiJob): Boolean;
    /// <summary>Pfad "/owner/repo" mit kodierten Teilen.</summary>
    function Path: string;
  end;

function TRepository.Read(const AJob: TAtlasCiJob): Boolean;
var
  mParts: TArray<string>;
begin
  Self := Default(TRepository);
  mParts := AJob.Job.Split(['/'], TStringSplitOptions.ExcludeEmpty);
  Result := (AJob.Server <> '') and (Length(mParts) >= cRepositoryParts) and
    (Length(mParts) <= cWorkflowParts);
  if not Result then
  begin
    Exit;
  end;
  Owner := Trim(mParts[0]);
  Name := Trim(mParts[1]);
  if Length(mParts) = cWorkflowParts then
  begin
    Workflow := Trim(mParts[cWorkflowParts - 1]);
  end;
end;

function TRepository.Path: string;
begin
  Result := '/' + TAtlasCiReports.Encode(Owner) + '/' + TAtlasCiReports.Encode(Name);
end;

function IsGitHubCom(const AJob: TAtlasCiJob): Boolean;
begin
  Result := SameText(AJob.Server, cGitHubServer) or SameText(AJob.Server, 'https://www.github.com');
end;

function OutcomeOfConclusion(const AConclusion: string): TAtlasCiOutcome;
const
  cConclusions: array[0..7] of string = ('success', 'neutral', 'failure', 'timed_out', 'startup_failure',
    'cancelled', 'skipped', 'action_required');
  cOutcomes: array[0..7] of TAtlasCiOutcome = (TAtlasCiOutcome.Success, TAtlasCiOutcome.Success,
    TAtlasCiOutcome.Failure, TAtlasCiOutcome.Failure, TAtlasCiOutcome.Failure, TAtlasCiOutcome.Aborted,
    TAtlasCiOutcome.NotBuilt, TAtlasCiOutcome.NotBuilt);
begin
  Result := TAtlasCiReports.OutcomeOf(AConclusion, cConclusions, cOutcomes);
end;

{ TAtlasGitHubActionsProvider }

class function TAtlasGitHubActionsProvider.RunsApiUrl(const AJob: TAtlasCiJob): string;
var
  mRepository: TRepository;
begin
  Result := '';
  if not mRepository.Read(AJob) then
  begin
    Exit;
  end;
  if IsGitHubCom(AJob) then
  begin
    Result := cGitHubApi;
  end
  else
  begin
    Result := AJob.Url + '/api/v3';
  end;
  Result := Result + '/repos' + mRepository.Path + '/actions';
  if mRepository.Workflow <> '' then
  begin
    Result := Result + '/workflows/' + TAtlasCiReports.Encode(mRepository.Workflow);
  end;
  Result := Result + '/runs?status=completed&per_page=1';
  if AJob.JobBranch <> '' then
  begin
    Result := Result + '&branch=' + TAtlasCiReports.Encode(AJob.JobBranch);
  end;
end;

/// <summary>Felder des Laufs ARun in ABuild; False ohne Nummer.</summary>
function ReadRun(ARun: TJSONObject; out ABuild: TAtlasCiBuild): Boolean;
var
  mNumber: Int64;
begin
  ABuild := TAtlasCiBuild.Empty;
  Result := TJsonRead.TryInt64(ARun, 'run_number', mNumber) and (mNumber > 0) and (mNumber <= MaxInt);
  if not Result then
  begin
    Exit;
  end;
  ABuild.Number := Integer(mNumber);
  if SameText(TJsonRead.Text(ARun, 'status'), 'completed') then
  begin
    ABuild.Outcome := OutcomeOfConclusion(TJsonRead.Text(ARun, 'conclusion'));
  end;
  ABuild.StartedUtc := TJsonRead.IsoTime(ARun, 'run_started_at', True);
  ABuild.DurationMs := TAtlasCiReports.DurationMs(ABuild.StartedUtc, TJsonRead.IsoTime(ARun, 'updated_at', True));
end;

class function TAtlasGitHubActionsProvider.ParseRuns(const AJson: string; out ABuild: TAtlasCiBuild;
  out AError: TAtlasCiFetchError): Boolean;
var
  mRoot, mRun: TJSONObject;
begin
  ABuild := TAtlasCiBuild.Empty;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := TAtlasCiReports.FirstItem(TJsonRead.Items(mRoot, 'workflow_runs'), mRun, AError) and
      ReadRun(mRun, ABuild);
  finally
    mRoot.Free;
  end;
  if not Result and (AError = TAtlasCiFetchError.None) then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

function TAtlasGitHubActionsProvider.Name: string;
begin
  Result := cProviderName;
end;

function TAtlasGitHubActionsProvider.Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer; out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
var
  mText: string;
begin
  Result := False;
  if not TAtlasCiReports.CanFetch(AJob, ATransport, ABuild, AError) then
  begin
    Exit;
  end;
  if RunsApiUrl(AJob) = '' then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
  end
  else if TAtlasCiReports.GetJson(ATransport, RunsApiUrl(AJob), ATimeoutMs, mText, AError) then
  begin
    Result := ParseRuns(mText, ABuild, AError);
  end;
end;

function TAtlasGitHubActionsProvider.BuildPage(const AJob: TAtlasCiJob; ANumber: Integer): string;
var
  mRepository: TRepository;
begin
  Result := '';
  if (ANumber <= 0) or not mRepository.Read(AJob) then
  begin
    Exit;
  end;
  if IsGitHubCom(AJob) then
  begin
    Result := cGitHubServer;
  end
  else
  begin
    Result := AJob.Url;
  end;
  Result := Result + mRepository.Path + '/actions';
  if mRepository.Workflow <> '' then
  begin
    Result := Result + '/workflows/' + TAtlasCiReports.Encode(mRepository.Workflow);
  end;
  if AJob.JobBranch <> '' then
  begin
    Result := Result + '?query=' + TAtlasCiReports.Encode('branch:' + AJob.JobBranch);
  end;
end;

end.
