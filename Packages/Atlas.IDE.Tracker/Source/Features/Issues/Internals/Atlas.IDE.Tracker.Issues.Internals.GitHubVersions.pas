/// <summary>Meilensteine eines GitHub-Repositorys: lesen, blockierte Issues zählen, offene Issues, Nummer zum
/// Verschieben und Schließen.</summary>
/// <remarks>
/// IAtlasTrackerVersions für GitHub, ohne VCL und Open Tools API:
/// - Liste: GET /repos/&lt;owner/repo&gt;/milestones, höchstens die ersten 100 offenen. Offen und erledigt stehen am
///   Meilenstein; GitHub zählt dabei Pull Requests mit.
/// - Blockiert: Issues des Meilensteins, bei denen issue_dependencies_summary mindestens einen offenen Blocker nennt,
///   ohne Pull Requests. Gelesen werden höchstens cMaxPages Seiten, danach gilt „mindestens“. Server ohne die
///   Zusammenfassung (ältere GitHub Enterprise): unbekannt, nie 0.
/// - Schließen: PATCH …/milestones/&lt;Nummer&gt;.
/// Versionsfeld und Zählbaustein der Anfrage braucht GitHub nicht. ARequest.Call.TimeoutMs gilt für alles zusammen;
/// wiederholt wird nichts.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubVersions;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
  /// <summary>Meilensteine aus GitHub; zustandslos.</summary>
  TAtlasGitHubVersions = class(TInterfacedObject, IAtlasTrackerVersions)
  public const
    /// <summary>Höchstens so viele Seiten offener Issues je Meilenstein beim Zählen der blockierten.</summary>
    cMaxPages = 3;
  public
    { IAtlasTrackerVersions }
    /// <inheritdoc/>
    function Load(const ARequest: TAtlasTrackerVersionRequest; out ASnapshot: TAtlasTrackerVersionSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function OpenQuery(const AField: TAtlasTrackerVersionField; const AVersion: TAtlasTrackerVersion): string;
    /// <inheritdoc/>
    function OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function MoveOf(const AField: TAtlasTrackerVersionField; const AFrom, ATo: TAtlasTrackerVersion;
      const AKeys: TArray<string>): TAtlasTrackerVersionMove;
    /// <inheritdoc/>
    function MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Diagnostics,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubJson,
  Atlas.IDE.Tracker.Issues.Internals.GitHubPulls,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueGitHub,
  Atlas.IDE.Tracker.Issues.Internals.VersionsPlan;

const
  // Begriffe der Suchsprache; der Titel des Meilensteins folgt in Anführungszeichen.
  cOpenTerm = 'is:open ';
  cMilestoneTerm = 'milestone:';

/// <summary>„milestone:"v2.2.0"“ für Suche und Sammelbefehl; ein Anführungszeichen im Titel lässt sich in der
/// Suchsprache nicht schreiben und entfällt (Aufrufer fragen dann nicht, siehe Speakable).</summary>
function MilestoneTerm(const AVersion: TAtlasTrackerVersion): string;
begin
  Result := cMilestoneTerm + '"' + AVersion.Name.Replace('"', '') + '"';
end;

/// <summary>Lässt sich der Titel von AVersion in der Suchsprache schreiben? Mit einem Anführungszeichen nicht.
/// </summary>
function Speakable(const AVersion: TAtlasTrackerVersion): Boolean;
begin
  Result := Pos('"', AVersion.Name) = 0;
end;

/// <summary>Nummer des Meilensteins AVersion; 0, wenn keine gültig ist.</summary>
function NumberOf(const AVersion: TAtlasTrackerVersion): Integer;
begin
  Result := StrToIntDef(AVersion.Id, 0);
end;

/// <summary>Meilenstein AMilestone als Version; blockiert bleibt unbekannt, solange er offene Issues hat.</summary>
function VersionOf(const AMilestone: TAtlasGitHubMilestone): TAtlasTrackerVersion;
begin
  Result := Default(TAtlasTrackerVersion);
  Result.Id := IntToStr(AMilestone.Number);
  Result.Name := AMilestone.Title;
  // GitHub speichert den gewählten Tag als 07:00 bzw. 08:00 UTC.
  Result.ReleaseDate := DateOf(AMilestone.DueOn);
  Result.Ordinal := AMilestone.Number;
  Result.Page := AMilestone.Page;
  Result.Counts.Open := AMilestone.OpenCount;
  Result.Counts.Done := AMilestone.ClosedCount;
  if AMilestone.OpenCount > 0 then
  begin
    Result.Counts.Blocked := TAtlasTrackerVersionCounts.cUnknown;
  end;
end;

/// <summary>Issue aus einem Eintrag der Liste; nil für Pull Requests und anderes.</summary>
function IssueObject(AItem: TJSONValue): TJSONObject;
begin
  Result := TJsonRead.AsObject(AItem);
  if TJsonRead.Value(Result, 'pull_request') <> nil then
  begin
    Result := nil;
  end;
end;

/// <summary>Reicht höchstens AMaxPages Seiten der offenen Issues des Meilensteins ANumber an ATake; False mit AError,
/// wenn eine fehlt.</summary>
function ReadOpen(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; ANumber, AMaxPages: Integer;
  const ATake: TAtlasIssuePageTake; out AError: TAtlasCiFetchError): Boolean;
var
  mBase: string;
begin
  mBase := TAtlasGitHubPulls.RepositoryUrl(ACall.Target);
  if (ACall.Transport = nil) or (mBase = '') or (ANumber <= 0) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  mBase := mBase + '/issues?milestone=' + IntToStr(ANumber) + '&state=open&per_page=' +
    IntToStr(TAtlasIssuePages.cPageSize) + '&page=';
  Result := TAtlasIssuePages.Read(ACall, AWatch, AMaxPages,
    function(APage: Integer): string
    begin
      Result := mBase + IntToStr(APage + 1);
    end, ATake, AError);
end;

/// <summary>Zählt in AItems die Issues mit offenen Blockern zu ABlocked; ein Issue ohne diese Angabe macht ABlocked
/// unbekannt.</summary>
procedure AddBlocked(AItems: TJSONArray; var ABlocked: Integer);
var
  mItem: TJSONValue;
  mIssue: TJSONObject;
  mBlockers: Integer;
begin
  for mItem in AItems do
  begin
    mIssue := IssueObject(mItem);
    if (mIssue <> nil) and (ABlocked >= 0) then
    begin
      mBlockers := TAtlasGitHubParse.BlockedBy(mIssue);
      if mBlockers < 0 then
      begin
        ABlocked := TAtlasTrackerVersionCounts.cUnknown;
      end
      else if mBlockers > 0 then
      begin
        Inc(ABlocked);
      end;
    end;
  end;
end;

/// <summary>Blockierte Issues von AVersion zählen; False mit AError, wenn eine Seite fehlt.</summary>
function CountBlocked(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; var AVersion: TAtlasTrackerVersion;
  out AError: TAtlasCiFetchError): Boolean;
var
  mBlocked, mRead: Integer;
begin
  mBlocked := 0;
  mRead := 0;
  Result := ReadOpen(ACall, AWatch, NumberOf(AVersion), TAtlasGitHubVersions.cMaxPages,
    function(AItems: TJSONArray): Boolean
    begin
      Inc(mRead, AItems.Count);
      AddBlocked(AItems, mBlocked);
      // Ohne die Angabe an einem Issue ändern weitere Seiten nichts mehr.
      Result := mBlocked >= 0;
    end, AError);
  if Result then
  begin
    AVersion.Counts.Blocked := mBlocked;
    AVersion.Counts.BlockedAtLeast := (mBlocked >= 0) and
      (mRead >= TAtlasGitHubVersions.cMaxPages * TAtlasIssuePages.cPageSize);
  end;
end;

/// <summary>Kennung und Titel der Issues aus AItems aufnehmen, bis AMax erreicht ist; False = genug.</summary>
function TakeIssues(AItems: TJSONArray; AIssues: TList<TAtlasTrackerIssue>; AMax: Integer): Boolean;
var
  mItem: TJSONValue;
  mObject: TJSONObject;
  mIssue: TAtlasTrackerIssue;
begin
  for mItem in AItems do
  begin
    mObject := IssueObject(mItem);
    mIssue := TAtlasTrackerIssue.Empty;
    mIssue.Number := TAtlasGitHubJson.IntOf(mObject, 'number');
    if (mIssue.Number > 0) and (AIssues.Count < AMax) then
    begin
      mIssue.Key := '#' + IntToStr(mIssue.Number);
      mIssue.Title := TAtlasGitHubJson.Shorten(TJsonRead.Text(mObject, 'title'), TAtlasTrackerIssue.cMaxTitle);
      AIssues.Add(mIssue);
    end;
  end;
  Result := AIssues.Count < AMax;
end;

/// <summary>Offene Meilensteine des Repositorys als Versionen; False mit AError ohne Liste.</summary>
function ReadMilestones(const ACall: TAtlasTrackerCall; out AVersions: TArray<TAtlasTrackerVersion>;
  out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mText: string;
  mMilestones: TArray<TAtlasGitHubMilestone>;
  mIndex: Integer;
begin
  AVersions := nil;
  AError := TAtlasCiFetchError.NotConfigured;
  mUrl := TAtlasGitHubNewIssue.MilestonesUrl(ACall.Target);
  Result := (ACall.Transport <> nil) and (mUrl <> '') and
    TAtlasGitHubApi.GetText(ACall.Transport, mUrl, ACall.TimeoutMs, mText, AError);
  if not Result then
  begin
    if AError = TAtlasCiFetchError.NotFound then
    begin
      // GitHub nennt ein verborgenes Repository „nicht gefunden“.
      AError := TAtlasCiFetchError.Unauthorized;
    end;
    Exit;
  end;
  Result := TAtlasGitHubNewIssue.ParseMilestones(mText, mMilestones);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  SetLength(AVersions, Length(mMilestones));
  for mIndex := 0 to High(mMilestones) do
  begin
    AVersions[mIndex] := VersionOf(mMilestones[mIndex]);
  end;
end;

{ TAtlasGitHubVersions }

function TAtlasGitHubVersions.Load(const ARequest: TAtlasTrackerVersionRequest;
  out ASnapshot: TAtlasTrackerVersionSnapshot; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mVersions: TArray<TAtlasTrackerVersion>;
  mIndex: Integer;
begin
  ASnapshot := Default(TAtlasTrackerVersionSnapshot);
  ASnapshot.Kind := TAtlasTrackerVersionKind.Milestone;
  ASnapshot.Setting := ARequest.Setting;
  mWatch := TStopwatch.StartNew;
  Result := ReadMilestones(ARequest.Call, mVersions, AError);
  if not Result then
  begin
    Exit;
  end;
  ASnapshot.Versions := TAtlasTrackerVersionPlan.Pending(mVersions, ASnapshot.Later);
  for mIndex := 0 to High(ASnapshot.Versions) do
  begin
    if (ASnapshot.CountsError = TAtlasCiFetchError.None) and (ASnapshot.Versions[mIndex].Counts.Open > 0) then
    begin
      CountBlocked(ARequest.Call, mWatch, ASnapshot.Versions[mIndex], ASnapshot.CountsError);
    end;
  end;
end;

function TAtlasGitHubVersions.OpenQuery(const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion): string;
begin
  Result := '';
  if Speakable(AVersion) then
  begin
    Result := cOpenTerm + MilestoneTerm(AVersion);
  end;
end;

function TAtlasGitHubVersions.OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
  out AError: TAtlasCiFetchError): Boolean;
var
  mIssues: TList<TAtlasTrackerIssue>;
begin
  AIssues := nil;
  mIssues := TList<TAtlasTrackerIssue>.Create;
  try
    Result := ReadOpen(ACall, TStopwatch.StartNew, NumberOf(AVersion), MaxInt,
      function(AItems: TJSONArray): Boolean
      begin
        Result := TakeIssues(AItems, mIssues, AMax);
      end, AError);
    if Result then
    begin
      AIssues := mIssues.ToArray;
    end;
  finally
    mIssues.Free;
  end;
end;

function TAtlasGitHubVersions.MoveOf(const AField: TAtlasTrackerVersionField; const AFrom,
  ATo: TAtlasTrackerVersion; const AKeys: TArray<string>): TAtlasTrackerVersionMove;
begin
  Result := Default(TAtlasTrackerVersionMove);
  Result.Keys := Copy(AKeys);
  Result.Command := MilestoneTerm(ATo);
end;

function TAtlasGitHubVersions.MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
var
  mUrl: string;
  mSend: IAtlasCiSend;
  mSent: Boolean;
  mResponse: TAtlasCiResponse;
begin
  mUrl := TAtlasGitHubPulls.RepositoryUrl(ACall.Target);
  if (mUrl = '') or (NumberOf(AVersion) <= 0) or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mSent := mSend.Send('PATCH', mUrl + '/milestones/' + IntToStr(NumberOf(AVersion)), '{"state":"closed"}',
    ACall.TimeoutMs, mResponse);
  Result := TAtlasGitHubApi.WriteResult(mSent, mResponse);
end;

end.
