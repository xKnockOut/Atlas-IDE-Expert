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
///   status=completed, bei Multibranch dazu branch=&lt;Branch&gt;. Es zählt der erste
///   aus dem Repository selbst: Der Filter trifft auch Pull Requests aus Forks.
///   Ohne Workflow im Job zählt vom neuesten Commit je Workflow der letzte Lauf und
///   davon der schlechteste, sonst verdeckte ein beliebiger Workflow den roten Testlauf.
///   Läuft ein Workflow zu ihm noch, zählt sein letzter Lauf auf dem Branch, solange er rot ist;
///   übersprungene und neutrale Läufe sagen nichts aus. Workflow = name.
///   Nach einer Umbenennung nennt GitHub den neuen Namen, der Job noch den alten;
///   dann entscheidet die Kennung des Repositorys.
///   Nummer = run_number, Kennung = id, Ergebnis aus conclusion; ein Lauf, der (bei älteren
///   Servern trotz Filter) nicht fertig ist, bleibt ohne Ergebnis. Keine Läufe
///   = NoBuild.
/// - Testbericht: GitHub hat keinen eigenen. Gelesen werden die Artefakte des
///   Laufs (.../runs/&lt;id&gt;/artifacts), deren Name „junit“, „nunit“ oder
///   „dunitx“ enthält, ohne solche die mit „test-results“ oder „test-report“,
///   sonst die mit „test“ (nicht „latest“, „attest“), als ZIP mit JUnit- oder NUnit-Dateien
///   (TAtlasCiTestArchive); je Name das neueste, weil ein wiederholter Lauf die
///   alten behält. Lässt sich eines davon nicht laden (abgelaufen, zu groß, ohne
///   Token), bleiben die Tests unbekannt; das ist kein Fehler der Abfrage.
/// - Browser: die Seite des Laufs (id), ohne Kennung die Läufe des Workflows
///   (und Branches), aus der eingetragenen Adresse.
/// - Anmeldung: „Authorization: Bearer“ an die API; bei github.com ist das ein
///   anderer Rechner (api.github.com) als der eingetragene.
/// Läufe öffentlicher Repositorys lassen sich ohne Token lesen. Die Zeitgrenze
/// gilt für die ganze Abfrage.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.GitHubActions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract;

type
  TAtlasGitHubActionsProvider = class(TInterfacedObject, IAtlasCiProvider, IAtlasCiRefresh)
  public const
    cProviderName = TAtlasCiJob.cGitHub;
    /// <summary>Höchstens so viele Artefakte mit Testberichten werden geladen; bei mehr bleiben die Tests
    /// unbekannt.</summary>
    cMaxReportArtifacts = 10;
    /// <summary>So viele Läufe holt Atlas: Läufe aus Forks fallen weg, von den eigenen zählt der erste bzw. der
    /// schlechteste zum neuesten Commit.</summary>
    cMaxRuns = 20;
  public
    /// <summary>Adresse der Läufe (letzter abgeschlossener zuerst); '' ohne Server oder ohne "owner/repo".</summary>
    class function RunsApiUrl(const AJob: TAtlasCiJob): string; static;
    /// <summary>Letzten Lauf des Repositorys ARepository ("owner/repo") aus der Antwort von .../runs lesen; Läufe aus
    /// Forks zählen nicht, auch wenn ihr Branch gleich heißt. False mit NoBuild ohne Lauf, mit Invalid bei
    /// ungültiger Antwort.</summary>
    class function ParseRuns(const AJson, ARepository: string; out ABuild: TAtlasCiBuild;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Wie ParseRuns, wenn der Job keinen Workflow nennt: vom neuesten Commit je Workflow der letzte Lauf und
    /// davon der schlechteste (bei Gleichstand der neueste), mit dem Namen seines Workflows; ein roter Workflow, der
    /// zum neuesten Commit noch keinen fertigen Lauf hat, zählt mit. Übersprungene und neutrale Läufe zählen nur,
    /// wenn es keine anderen gibt.</summary>
    class function ParseAllWorkflows(const AJson, ARepository: string; out ABuild: TAtlasCiBuild;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Kennungen der Artefakte mit Testberichten aus der Antwort von .../artifacts, je Name das neueste (ein
    /// wiederholter Lauf behält die alten). Leer ohne passende und auch, wenn sich nicht alle laden lassen
    /// (abgelaufen, zu groß, mehr als cMaxReportArtifacts, Liste unvollständig): Eine Teilsumme wäre
    /// falsch.</summary>
    class function ReportArtifacts(const AJson: string): TArray<Int64>; static;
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
    { IAtlasCiRefresh }
    /// <inheritdoc/>
    function Refresh(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
      var ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
  end;

implementation

uses
  System.StrUtils,
  System.Diagnostics,
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.CiTestArchive,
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
    /// <summary>"owner/repo" wie im Feld full_name der API.</summary>
    function FullName: string;
  end;

  /// <summary>Ein Artefakt eines Laufs.</summary>
  TArtifact = record
    /// <summary>Kennung; ein späteres Artefakt hat eine höhere.</summary>
    Id: Int64;
    /// <summary>Name aus dem Workflow.</summary>
    Name: string;
    /// <summary>Lässt es sich laden (nicht abgelaufen, nicht zu groß)?</summary>
    Loadable: Boolean;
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

function TRepository.FullName: string;
begin
  Result := Owner + '/' + Name;
end;

function IsGitHubCom(const AJob: TAtlasCiJob): Boolean;
begin
  Result := SameText(AJob.Server, cGitHubServer) or SameText(AJob.Server, 'https://www.github.com');
end;

/// <summary>Adresse ".../repos/owner/repo/actions" der API; '' ohne Server oder ohne "owner/repo".</summary>
function ActionsApiUrl(const AJob: TAtlasCiJob; out ARepository: TRepository): string;
begin
  Result := '';
  if not ARepository.Read(AJob) then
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
  Result := Result + '/repos' + ARepository.Path + '/actions';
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
  Result := ActionsApiUrl(AJob, mRepository);
  if Result = '' then
  begin
    Exit;
  end;
  if mRepository.Workflow <> '' then
  begin
    Result := Result + '/workflows/' + TAtlasCiReports.Encode(mRepository.Workflow);
  end;
  Result := Result + '/runs?status=completed&per_page=' + IntToStr(cMaxRuns);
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
  if TJsonRead.TryInt64(ARun, 'id', mNumber) then
  begin
    ABuild.RunId := mNumber;
  end;
  if SameText(TJsonRead.Text(ARun, 'status'), 'completed') then
  begin
    ABuild.Outcome := OutcomeOfConclusion(TJsonRead.Text(ARun, 'conclusion'));
  end;
  ABuild.StartedUtc := TJsonRead.IsoTime(ARun, 'run_started_at', True);
  ABuild.DurationMs := TAtlasCiReports.DurationMs(ABuild.StartedUtc, TJsonRead.IsoTime(ARun, 'updated_at', True));
end;

/// <summary>Entstand der Lauf ARun im Repository ARepository selbst? Entscheidend ist der Name oder, nach einer
/// Umbenennung, dieselbe Kennung wie die des Repositorys, dem der Lauf gehört. Ein gelöschter Fork hat keine.</summary>
function IsOwnRun(ARun: TJSONObject; const ARepository: string): Boolean;
var
  mHead: TJSONObject;
  mHeadId, mOwnId: Int64;
begin
  mHead := TJsonRead.Obj(ARun, 'head_repository');
  Result := SameText(TJsonRead.Text(mHead, 'full_name'), ARepository) or
    (TJsonRead.TryInt64(mHead, 'id', mHeadId) and
    TJsonRead.TryInt64(TJsonRead.Obj(ARun, 'repository'), 'id', mOwnId) and (mHeadId = mOwnId));
end;

/// <summary>Läufe in ARoot, die im Repository ARepository selbst entstanden, neueste zuerst. Der Filter „branch“ der
/// API trifft auch Pull Requests aus Forks, deren Branch gleich heißt.</summary>
function OwnRuns(ARoot: TJSONObject; const ARepository: string): TArray<TJSONObject>;
var
  mRun: TJSONObject;
begin
  Result := nil;
  for mRun in TJsonRead.Objects(ARoot, 'workflow_runs') do
  begin
    if IsOwnRun(mRun, ARepository) then
    begin
      Result := Result + [mRun];
    end;
  end;
end;

/// <summary>Läufe aus ARuns, die etwas aussagen: ohne übersprungene und neutrale; gibt es nur solche, alle.</summary>
function TellingRuns(const ARuns: TArray<TJSONObject>): TArray<TJSONObject>;
var
  mRun: TJSONObject;
begin
  Result := nil;
  for mRun in ARuns do
  begin
    if not MatchText(TJsonRead.Text(mRun, 'conclusion'), ['skipped', 'neutral']) then
    begin
      Result := Result + [mRun];
    end;
  end;
  if Length(Result) = 0 then
  begin
    Result := ARuns;
  end;
end;

/// <summary>Steht in ARuns schon ein Lauf des Workflows von ARun?</summary>
function HasWorkflow(const ARuns: TArray<TJSONObject>; ARun: TJSONObject): Boolean;
var
  mRun: TJSONObject;
begin
  Result := False;
  for mRun in ARuns do
  begin
    Result := Result or
      (TJsonRead.Int64Or(mRun, 'workflow_id', 0) = TJsonRead.Int64Or(ARun, 'workflow_id', 0));
  end;
end;

/// <summary>Ist ARun fehlgeschlagen?</summary>
function IsRed(ARun: TJSONObject): Boolean;
begin
  Result := OutcomeOfConclusion(TJsonRead.Text(ARun, 'conclusion')) = TAtlasCiOutcome.Failure;
end;

/// <summary>Zum neuesten Commit in ARuns (neueste zuerst) je Workflow der letzte Lauf. Für Workflows, die zu ihm noch
/// keinen fertigen Lauf haben, der letzte davor auf demselben Branch, wenn er rot ist: Sonst verschwände der rote Stand
/// nach jedem Push, bis die Tests durch sind (#4348).</summary>
function LatestCommitRuns(const ARuns: TArray<TJSONObject>): TArray<TJSONObject>;
var
  mRun: TJSONObject;
  mSeen: TArray<TJSONObject>;
  mLatest: Boolean;
begin
  Result := nil;
  mSeen := nil;
  for mRun in ARuns do
  begin
    mLatest := TJsonRead.Text(mRun, 'head_sha') = TJsonRead.Text(ARuns[0], 'head_sha');
    if (mLatest or (TJsonRead.Text(mRun, 'head_branch') = TJsonRead.Text(ARuns[0], 'head_branch'))) and
      not HasWorkflow(mSeen, mRun) then
    begin
      mSeen := mSeen + [mRun];
      if mLatest or IsRed(mRun) then
      begin
        Result := Result + [mRun];
      end;
    end;
  end;
end;

/// <summary>Schlechtester Lauf aus ARuns mit dem Namen seines Workflows, bei Gleichstand der vordere; False, wenn
/// keiner lesbar ist.</summary>
function ReadWorstRun(const ARuns: TArray<TJSONObject>; out ABuild: TAtlasCiBuild): Boolean;
const
  // Je höher, desto schlechter.
  cSeverity: array[TAtlasCiOutcome] of Integer = (2, 0, 4, 5, 3, 1);
var
  mRun: TJSONObject;
  mBuild: TAtlasCiBuild;
begin
  Result := False;
  ABuild := TAtlasCiBuild.Empty;
  for mRun in ARuns do
  begin
    if ReadRun(mRun, mBuild) and (not Result or (cSeverity[mBuild.Outcome] > cSeverity[ABuild.Outcome])) then
    begin
      ABuild := mBuild;
      ABuild.Workflow := TJsonRead.Text(mRun, 'name');
      Result := True;
    end;
  end;
end;

/// <summary>Lauf aus der Antwort AJson lesen: mit AAllWorkflows der schlechteste zum neuesten Commit, sonst der letzte.
/// </summary>
function ParseAnswer(const AJson, ARepository: string; AAllWorkflows: Boolean; out ABuild: TAtlasCiBuild;
  out AError: TAtlasCiFetchError): Boolean;
var
  mRoot, mRun: TJSONObject;
  mRuns: TArray<TJSONObject>;
begin
  ABuild := TAtlasCiBuild.Empty;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := TAtlasCiReports.FirstItem(TJsonRead.Items(mRoot, 'workflow_runs'), mRun, AError);
    if Result then
    begin
      mRuns := OwnRuns(mRoot, ARepository);
      if Length(mRuns) = 0 then
      begin
        Result := False;
        AError := TAtlasCiFetchError.NoBuild;
      end
      else if AAllWorkflows then
      begin
        Result := ReadWorstRun(LatestCommitRuns(TellingRuns(mRuns)), ABuild);
      end
      else
      begin
        Result := ReadRun(mRuns[0], ABuild);
      end;
    end;
  finally
    mRoot.Free;
  end;
  if not Result and (AError = TAtlasCiFetchError.None) then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

class function TAtlasGitHubActionsProvider.ParseRuns(const AJson, ARepository: string; out ABuild: TAtlasCiBuild;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := ParseAnswer(AJson, ARepository, False, ABuild, AError);
end;

class function TAtlasGitHubActionsProvider.ParseAllWorkflows(const AJson, ARepository: string;
  out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := ParseAnswer(AJson, ARepository, True, ABuild, AError);
end;

/// <summary>Stelle des Artefakts AName in AItems; -1 ohne.</summary>
function IndexOfArtifact(const AItems: TArray<TArtifact>; const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AItems) do
  begin
    if AItems[mIndex].Name = AName then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Artefakte in ARoot, je Name nur das neueste: Nach einer Wiederholung des Laufs liefert die API die
/// Artefakte aller Versuche.</summary>
function LatestArtifacts(ARoot: TJSONObject): TArray<TArtifact>;
var
  mItem: TJSONObject;
  mArtifact: TArtifact;
  mSize: Int64;
  mIndex: Integer;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, 'artifacts') do
  begin
    if not TJsonRead.TryInt64(mItem, 'id', mArtifact.Id) then
    begin
      Continue;
    end;
    mArtifact.Name := TJsonRead.Text(mItem, 'name');
    mArtifact.Loadable := not TJsonRead.Flag(mItem, 'expired') and
      TJsonRead.TryInt64(mItem, 'size_in_bytes', mSize) and (mSize <= TAtlasCiTestArchive.cMaxArchiveBytes);
    mIndex := IndexOfArtifact(Result, mArtifact.Name);
    if mIndex < 0 then
    begin
      Result := Result + [mArtifact];
    end
    else if Result[mIndex].Id < mArtifact.Id then
    begin
      Result[mIndex] := mArtifact;
    end;
  end;
end;

/// <summary>AName ohne die Wörter, die „test“ enthalten, aber keinen Test meinen („latest-setup“, „attestation“).
/// In „FormatTests“ und „FormulaTests“ stecken sie nur der Buchstabenfolge nach; dort trennt das große T.</summary>
function WithoutFalseTests(const AName: string): string;
const
  cFalseTests: array[0..5] of string = ('latest', 'Latest', 'LATEST', 'attest', 'Attest', 'ATTEST');
var
  mWord: string;
begin
  Result := AName;
  for mWord in cFalseTests do
  begin
    Result := Result.Replace(mWord, '');
  end;
end;

/// <summary>Enthält AName, ohne Leerzeichen, "-" und "_", eines der Wörter AWords (ohne Groß-/Kleinschreibung)?
/// „latest“ und „attestation“ zählen nicht als „test“.</summary>
function ContainsAny(const AName: string; const AWords: array of string): Boolean;
var
  mWord, mName: string;
begin
  Result := False;
  mName := WithoutFalseTests(AName).Replace(' ', '').Replace('-', '').Replace('_', '');
  for mWord in AWords do
  begin
    Result := Result or ContainsText(mName, mWord);
  end;
end;

/// <summary>Artefakte aus AItems, deren Name eines der Wörter AWords enthält.</summary>
function ArtifactsNamed(const AItems: TArray<TArtifact>; const AWords: array of string): TArray<TArtifact>;
var
  mArtifact: TArtifact;
begin
  Result := nil;
  for mArtifact in AItems do
  begin
    if ContainsAny(mArtifact.Name, AWords) then
    begin
      Result := Result + [mArtifact];
    end;
  end;
end;

/// <summary>Die Artefakte mit Testberichten: zuerst nach dem Format benannte, dann „test-results“ und ähnliche, sonst
/// jedes mit „test“.</summary>
function NamedReports(const AItems: TArray<TArtifact>): TArray<TArtifact>;
begin
  Result := ArtifactsNamed(AItems, ['junit', 'nunit', 'dunitx']);
  if Length(Result) = 0 then
  begin
    Result := ArtifactsNamed(AItems, ['testresult', 'testreport']);
  end;
  if Length(Result) = 0 then
  begin
    Result := ArtifactsNamed(AItems, ['test']);
  end;
end;

class function TAtlasGitHubActionsProvider.ReportArtifacts(const AJson: string): TArray<Int64>;
var
  mRoot: TJSONObject;
  mReports: TArray<TArtifact>;
  mArtifact: TArtifact;
  mComplete: Boolean;
begin
  Result := nil;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    mReports := NamedReports(LatestArtifacts(mRoot));
    mComplete := (Length(mReports) <= cMaxReportArtifacts) and
      (TJsonRead.Int(mRoot, 'total_count') <= Length(TJsonRead.Objects(mRoot, 'artifacts')));
  finally
    mRoot.Free;
  end;
  for mArtifact in mReports do
  begin
    mComplete := mComplete and mArtifact.Loadable;
    Result := Result + [mArtifact.Id];
  end;
  if not mComplete then
  begin
    Result := nil;
  end;
end;

/// <summary>Lädt die Artefakte AIds in AZips, in der Zeit, die von ATimeoutMs nach AWatch bleibt; False schon, wenn
/// eines fehlt.</summary>
function LoadArtifacts(const AArtifacts: IAtlasCiArtifacts; const AApi: string; const AIds: TArray<Int64>;
  ATimeoutMs: Integer; const AWatch: TStopwatch; out AZips: TArray<TBytes>): Boolean;
var
  mIndex, mRest, mStatus: Integer;
  mError: TAtlasCiFetchError;
begin
  AZips := nil;
  SetLength(AZips, Length(AIds));
  Result := True;
  mIndex := 0;
  while Result and (mIndex <= High(AIds)) do
  begin
    // Ohne Restzeit nicht mehr fragen.
    mRest := TAtlasCiReports.RestMs(ATimeoutMs, AWatch);
    Result := (mRest > 0) and AArtifacts.GetArtifact(AApi + '/artifacts/' + IntToStr(AIds[mIndex]) + '/zip', mRest,
      TAtlasCiTestArchive.cMaxArchiveBytes, mStatus, AZips[mIndex], mError) and (mStatus = TAtlasHttpStatus.cOk);
    Inc(mIndex);
  end;
end;

/// <summary>Weiterlesen, solange von ATimeoutMs nach AWatch Zeit bleibt und die IDE nicht endet.</summary>
function WhileInTime(ATimeoutMs: Integer; const AWatch: TStopwatch): TFunc<Boolean>;
var
  mWatch: TStopwatch;
begin
  mWatch := AWatch;
  Result :=
    function: Boolean
    begin
      Result := not TAtlasShutdown.Signalled and (TAtlasCiReports.RestMs(ATimeoutMs, mWatch) > 0);
    end;
end;

/// <summary>Ist ABuild noch der Lauf AKnown, dessen Tests bekannt sind? Ein wiederholter Lauf behält die Kennung und
/// beginnt neu.</summary>
function SameRun(const ABuild, AKnown: TAtlasCiBuild): Boolean;
begin
  Result := AKnown.TestsKnown and (ABuild.RunId > 0) and (ABuild.RunId = AKnown.RunId) and (ABuild.StartedUtc > 0) and
    (Abs(ABuild.StartedUtc - AKnown.StartedUtc) < OneSecond / 2);
end;

/// <summary>Tests aus den Artefakten des Laufs ABuild.RunId in ABuild, in der Zeit, die von ATimeoutMs nach AWatch
/// bleibt; ohne lesbaren Bericht bleibt ABuild unverändert.</summary>
procedure ReadTests(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport; ATimeoutMs: Integer;
  const AWatch: TStopwatch; var ABuild: TAtlasCiBuild);
var
  mRepository: TRepository;
  mArtifacts: IAtlasCiArtifacts;
  mApi, mText: string;
  mZips: TArray<TBytes>;
begin
  mApi := ActionsApiUrl(AJob, mRepository);
  // Ohne Anmeldung gibt GitHub keine Artefakte heraus; die Anfragen zählten nur gegen das Limit (60 je Stunde).
  if (ABuild.RunId <= 0) or not Supports(ATransport, IAtlasCiArtifacts, mArtifacts) or not mArtifacts.SignedIn or
    not TAtlasCiReports.GetInRest(ATransport, mApi + '/runs/' + IntToStr(ABuild.RunId) + '/artifacts?per_page=100',
    ATimeoutMs, AWatch, mText) then
  begin
    Exit;
  end;
  // Eine Teilsumme wäre falsch: Fehlt ein Artefakt, bleiben die Tests unbekannt.
  if LoadArtifacts(mArtifacts, mApi, TAtlasGitHubActionsProvider.ReportArtifacts(mText), ATimeoutMs, AWatch,
    mZips) then
  begin
    TAtlasCiTestArchive.Read(mZips, ABuild, WhileInTime(ATimeoutMs, AWatch));
  end;
end;

function TAtlasGitHubActionsProvider.Name: string;
begin
  Result := cProviderName;
end;

function TAtlasGitHubActionsProvider.Fetch(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer; out ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
begin
  ABuild := TAtlasCiBuild.Empty;
  Result := Refresh(AJob, ATransport, ATimeoutMs, ABuild, AError);
end;

function TAtlasGitHubActionsProvider.Refresh(const AJob: TAtlasCiJob; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer; var ABuild: TAtlasCiBuild; out AError: TAtlasCiFetchError): Boolean;
var
  mKnown: TAtlasCiBuild;
  mText: string;
  mWatch: TStopwatch;
  mRepository: TRepository;
begin
  Result := False;
  mKnown := ABuild;
  mWatch := TStopwatch.StartNew;
  if not TAtlasCiReports.CanFetch(AJob, ATransport, ABuild, AError) then
  begin
    Exit;
  end;
  if not mRepository.Read(AJob) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
  end
  else if TAtlasCiReports.GetJson(ATransport, RunsApiUrl(AJob), ATimeoutMs, mText, AError) then
  begin
    if mRepository.Workflow = '' then
    begin
      Result := ParseAllWorkflows(mText, mRepository.FullName, ABuild, AError);
    end
    else
    begin
      Result := ParseRuns(mText, mRepository.FullName, ABuild, AError);
    end;
  end;
  if Result and SameRun(ABuild, mKnown) then
  begin
    // Alle Artefakte noch einmal zu laden und zu lesen brächte dieselben Zahlen.
    ABuild.TestsKnown := True;
    ABuild.Passed := mKnown.Passed;
    ABuild.Failed := mKnown.Failed;
    ABuild.Skipped := mKnown.Skipped;
    ABuild.Failures := mKnown.Failures;
  end
  else if Result then
  begin
    ReadTests(AJob, ATransport, ATimeoutMs, mWatch, ABuild);
  end;
end;

function TAtlasGitHubActionsProvider.BuildPage(const AJob: TAtlasCiJob; const ABuild: TAtlasCiBuild): string;
var
  mRepository: TRepository;
begin
  Result := '';
  if (ABuild.Number <= 0) or not mRepository.Read(AJob) then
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
  if ABuild.RunId > 0 then
  begin
    Exit(Result + '/runs/' + IntToStr(ABuild.RunId));
  end;
  if mRepository.Workflow <> '' then
  begin
    Result := Result + '/workflows/' + TAtlasCiReports.Encode(mRepository.Workflow);
  end;
  if AJob.JobBranch <> '' then
  begin
    Result := Result + '?query=' + TAtlasCiReports.Encode('branch:' + AJob.JobBranch);
  end;
end;

function TAtlasGitHubActionsProvider.Login(const AJob: TAtlasCiJob): TAtlasCiLogin;
begin
  Result := TAtlasCiLogin.Create(TAtlasCiLoginKind.Token, AJob.Server);
  if IsGitHubCom(AJob) then
  begin
    Result.Server := cGitHubApi;
  end;
end;

end.
