/// <summary>CI-Anbieter GitLab CI ohne VCL: Adressen der REST-API v4, Lesen der Antworten und Ablauf einer
/// Abfrage.</summary>
/// <remarks>
/// CI-Anbieter GitLab CI (#1435), ohne VCL und Open Tools API: Adressen der
/// REST-API (v4), Lesen der Antworten und Ablauf einer Abfrage. Das Netz kommt
/// über IAtlasCiTransport von außen, damit alles hier ohne Server testbar ist.
/// - Server: https://gitlab.com oder die Adresse einer selbst gehosteten
///   Instanz (auch mit Pfad, z. B. https://git.firma.de/gitlab). Job: Pfad des
///   Projekts ("gruppe/projekt") oder seine Nummer.
/// - Pipeline: &lt;url&gt;/api/v4/projects/&lt;Projekt&gt;/pipelines mit scope=finished
///   und per_page=1, bei Multibranch dazu ref=&lt;Branch&gt;. Nummer = iid (Nummer im
///   Projekt); die Kennung (id, auch über MaxInt) braucht nur der Testbericht.
///   Keine Pipeline = NotFound.
/// - Testbericht: .../pipelines/&lt;id&gt;/test_report mit den Zählern und den
///   Fällen der Suites; failed und error zählen als fehlgeschlagen. Ohne
///   JUnit-Bericht liefert GitLab nur Nullen: Die Tests bleiben unbekannt, ein
///   fehlender Bericht ist kein Fehler der Abfrage.
/// - Browser: die Seite der Pipeline (id), ohne Kennung die Pipelines des
///   Projekts (und Branches), aus der eingetragenen Adresse; mit einer
///   Projektnummer statt Pfad keine Seite.
/// - Anmeldung: Token im Kopf PRIVATE-TOKEN (Recht read_api).
/// Die Zeitgrenze gilt für die ganze Abfrage (beide Aufrufe zusammen).</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.GitLab;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract;

type
  TAtlasGitLabCiProvider = class(TInterfacedObject, IAtlasCiProvider)
  public const
    cProviderName = TAtlasCiJob.cGitLab;
  public
    /// <summary>Adresse der letzten abgeschlossenen Pipeline; '' ohne Server oder Projekt.</summary>
    class function PipelinesApiUrl(const AJob: TAtlasCiJob): string; static;
    /// <summary>Adresse des Testberichts der Pipeline AId; '' ohne Server, Projekt oder Kennung.</summary>
    class function TestReportApiUrl(const AJob: TAtlasCiJob; AId: Int64): string; static;
    /// <summary>Antwort von .../pipelines lesen; AId ist die Kennung der Pipeline. False mit NotFound ohne
    /// Pipeline, mit Invalid bei ungültiger Antwort.</summary>
    class function ParsePipelines(const AJson: string; out ABuild: TAtlasCiBuild; out AId: Int64;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Antwort von .../test_report in ABuild eintragen; False bei ungültigem JSON.</summary>
    class function ParseTestReport(const AJson: string; var ABuild: TAtlasCiBuild): Boolean; static;
    { IAtlasCiProvider }
    /// <inheritdoc/>
    function Name: string;
    /// <inheritdoc/>
    function Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function BuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild): string;
    /// <inheritdoc/>
    function Login(const AJob: TAtlasCiJob): TAtlasCiLogin;
  end;

implementation

uses
  System.Diagnostics,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.CiReports;

/// <summary>Projekt der API ("gruppe%2Fprojekt" bzw. Nummer); '' ohne Server oder Projekt.</summary>
function ProjectApiUrl(const AJob: TAtlasCiJob): string;
begin
  Result := '';
  if (AJob.Server <> '') and (AJob.Job <> '') then
  begin
    Result := AJob.Url + '/api/v4/projects/' + TAtlasCiReports.Encode(AJob.Job);
  end;
end;

function OutcomeOfStatus(const AStatus: string): TAtlasCiOutcome;
const
  cStatus: array[0..5] of string = ('success', 'failed', 'canceled', 'canceling', 'skipped', 'manual');
  cOutcomes: array[0..5] of TAtlasCiOutcome = (TAtlasCiOutcome.Success, TAtlasCiOutcome.Failure,
    TAtlasCiOutcome.Aborted, TAtlasCiOutcome.Aborted, TAtlasCiOutcome.NotBuilt, TAtlasCiOutcome.NotBuilt);
begin
  Result := TAtlasCiReports.OutcomeOf(AStatus, cStatus, cOutcomes);
end;

{ TAtlasGitLabCiProvider }

class function TAtlasGitLabCiProvider.PipelinesApiUrl(const AJob: TAtlasCiJob): string;
begin
  Result := ProjectApiUrl(AJob);
  if Result = '' then
  begin
    Exit;
  end;
  Result := Result + '/pipelines?scope=finished&per_page=1';
  if AJob.JobBranch <> '' then
  begin
    Result := Result + '&ref=' + TAtlasCiReports.Encode(AJob.JobBranch);
  end;
end;

class function TAtlasGitLabCiProvider.TestReportApiUrl(const AJob: TAtlasCiJob; AId: Int64): string;
begin
  Result := ProjectApiUrl(AJob);
  if (Result <> '') and (AId > 0) then
  begin
    Result := Result + '/pipelines/' + IntToStr(AId) + '/test_report';
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>Felder der Pipeline APipeline in ABuild; False ohne Kennung oder Nummer.</summary>
function ReadPipeline(APipeline: TJSONObject; out ABuild: TAtlasCiBuild; out AId: Int64): Boolean;
var
  mNumber: Int64;
begin
  ABuild := TAtlasCiBuild.Empty;
  Result := TJsonRead.TryInt64(APipeline, 'id', AId) and (AId > 0) and
    TJsonRead.TryInt64(APipeline, 'iid', mNumber) and (mNumber > 0) and (mNumber <= MaxInt);
  if not Result then
  begin
    AId := 0;
    Exit;
  end;
  ABuild.Number := Integer(mNumber);
  ABuild.RunId := AId;
  ABuild.Outcome := OutcomeOfStatus(TJsonRead.Text(APipeline, 'status'));
  ABuild.StartedUtc := TJsonRead.IsoTime(APipeline, 'created_at', True);
  ABuild.DurationMs := TAtlasCiReports.DurationMs(ABuild.StartedUtc,
    TJsonRead.IsoTime(APipeline, 'updated_at', True));
end;

class function TAtlasGitLabCiProvider.ParsePipelines(const AJson: string; out ABuild: TAtlasCiBuild; out AId: Int64;
  out AError: TAtlasCiFetchError): Boolean;
var
  mList: TJSONArray;
  mPipeline: TJSONObject;
begin
  ABuild := TAtlasCiBuild.Empty;
  AId := 0;
  mList := TJsonRead.ParseArray(AJson);
  try
    Result := TAtlasCiReports.FirstItem(mList, mPipeline, AError) and ReadPipeline(mPipeline, ABuild, AId);
  finally
    mList.Free;
  end;
  if not Result and (AError = TAtlasCiFetchError.None) then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

/// <summary>Fehlgeschlagene Fälle (failed, error) der Suite ASuite sammeln.</summary>
procedure ReadCases(ASuite: TJSONObject; var ABuild: TAtlasCiBuild);
var
  mCase: TJSONObject;
  mStatus, mClassName, mTest: string;
begin
  for mCase in TJsonRead.Objects(ASuite, 'test_cases') do
  begin
    mStatus := TJsonRead.Text(mCase, 'status');
    if not (SameText(mStatus, 'failed') or SameText(mStatus, 'error')) then
    begin
      Continue;
    end;
    mClassName := TJsonRead.TrimmedText(mCase, 'classname');
    mTest := TJsonRead.TrimmedText(mCase, 'name');
    if (mClassName <> '') and (mTest <> '') then
    begin
      mTest := mClassName + '.' + mTest;
    end;
    TAtlasCiReports.AddFailure(ABuild, mTest, TJsonRead.StrictText(mCase, 'system_output'));
  end;
end;

class function TAtlasGitLabCiProvider.ParseTestReport(const AJson: string; var ABuild: TAtlasCiBuild): Boolean;
var
  mRoot, mSuite: TJSONObject;
  mSum: TAtlasCiBuild;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := mRoot <> nil;
    // Ohne JUnit-Bericht nur Nullen: Die Tests bleiben unbekannt.
    if not Result or (TJsonRead.Int(mRoot, 'total_count') <= 0) then
    begin
      Exit;
    end;
    mSum := TAtlasCiBuild.Empty;
    for mSuite in TJsonRead.Objects(mRoot, 'test_suites') do
    begin
      ReadCases(mSuite, mSum);
    end;
    ABuild.TestsKnown := True;
    ABuild.Passed := TJsonRead.Int(mRoot, 'success_count');
    ABuild.Failed := TJsonRead.Int(mRoot, 'failed_count') + TJsonRead.Int(mRoot, 'error_count');
    ABuild.Skipped := TJsonRead.Int(mRoot, 'skipped_count');
    ABuild.Failures := mSum.Failures;
    if ABuild.Failed < Length(ABuild.Failures) then
    begin
      ABuild.Failed := Length(ABuild.Failures);
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasGitLabCiProvider.Name: string;
begin
  Result := cProviderName;
end;

function TAtlasGitLabCiProvider.Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer; out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mText: string;
  mId: Int64;
begin
  mWatch := TStopwatch.StartNew;
  Result := TAtlasCiReports.CanFetch(AJob, ATransport, ABuild, AError) and
    TAtlasCiReports.GetJson(ATransport, PipelinesApiUrl(AJob), ATimeoutMs, mText, AError) and
    ParsePipelines(mText, ABuild, mId, AError);
  // Testbericht in der restlichen Zeit; fehlt er oder reicht die Zeit nicht, bleiben die Tests unbekannt.
  if Result and TAtlasCiReports.GetInRest(ATransport, TestReportApiUrl(AJob, mId), ATimeoutMs, mWatch, mText) then
  begin
    ParseTestReport(mText, ABuild);
  end;
end;

function TAtlasGitLabCiProvider.BuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild): string;
var
  mPart: string;
  mNumber: Int64;
begin
  Result := '';
  // Eine Projektnummer hat keine Seite unter einem Pfad.
  if (ABuild.Number <= 0) or (AJob.Server = '') or (AJob.Job = '') or TryStrToInt64(AJob.Job, mNumber) then
  begin
    Exit;
  end;
  Result := AJob.Url;
  for mPart in AJob.Job.Split(['/'], TStringSplitOptions.ExcludeEmpty) do
  begin
    Result := Result + '/' + TAtlasCiReports.Encode(Trim(mPart));
  end;
  Result := Result + '/-/pipelines';
  if ABuild.RunId > 0 then
  begin
    Result := Result + '/' + IntToStr(ABuild.RunId);
  end
  else if AJob.JobBranch <> '' then
  begin
    Result := Result + '?ref=' + TAtlasCiReports.Encode(AJob.JobBranch);
  end;
end;

function TAtlasGitLabCiProvider.Login(const AJob: TAtlasCiJob): TAtlasCiLogin;
begin
  Result := TAtlasCiLogin.Create(TAtlasCiLoginKind.PrivateToken, AJob.Server);
end;

end.
