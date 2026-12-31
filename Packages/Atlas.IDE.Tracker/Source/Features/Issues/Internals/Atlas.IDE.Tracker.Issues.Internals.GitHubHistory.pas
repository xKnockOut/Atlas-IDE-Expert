/// <summary>Verlauf eines GitHub-Issues aus seiner Timeline.</summary>
/// <remarks>
/// GitHub-Teil des Reiters „Verlauf“ (#2451): GET …/issues/&lt;n&gt;/timeline, 100 Einträge je Seite. Die Timeline
/// beginnt mit dem ältesten Eintrag und nennt ihre Länge nicht; Atlas liest sie deshalb bis zur ersten kurzen Seite
/// und dreht sie dann um. Nach cMaxPages vollen Seiten ist Schluss (Truncated), es fehlen dann die neuesten Einträge.
/// Übernommen werden Labels, Zuständige, Meilenstein, Titel, Erwähnungen, Schließen, Öffnen und Kommentare; andere
/// Ereignisse (Abos, Commits …) entfallen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubHistory;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Internals.GitHubJson;

type
  /// <summary>Verlauf eines Issues bei GitHub (Ablauf von IAtlasTrackerHistory).</summary>
  TAtlasGitHubHistory = class
  public const
    /// <summary>Höchstens so viele Seiten der Timeline (1000 Einträge).</summary>
    cMaxPages = 10;
  public
    /// <summary>Siehe IAtlasTrackerHistory.ReadHistory. Die erste Seite trägt den ganzen Verlauf; ab einem Cursor
    /// kommt nichts mehr. Fehlt eine Seite der Timeline, scheitert die Abfrage. AUserOf liest die Personen.
    /// </summary>
    class function Read(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
      const AUserOf: TAtlasGitHubUserReader; out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages;

type
  /// <summary>Wie ein Ereignis mit höchstens einem Wert zur Änderung wird.</summary>
  TEventRule = record
    /// <summary>Name des Ereignisses ("labeled").</summary>
    Event: string;
    /// <summary>Art der Änderung.</summary>
    Kind: TAtlasIssueActivityKind;
    /// <summary>Objekt im Ereignis mit dem Wert; '' = das Ereignis selbst.</summary>
    Part: string;
    /// <summary>Feld mit dem Wert; '' ohne.</summary>
    Field: string;
    /// <summary>Der Wert wurde entfernt.</summary>
    Removes: Boolean;
    /// <summary>Zählt auch ohne Wert.</summary>
    Optional: Boolean;
  end;

const
  /// <summary>Ereignisse mit höchstens einem Wert.</summary>
  cEventRules: array[0..8] of TEventRule = (
    (Event: 'labeled'; Kind: TAtlasIssueActivityKind.LabelName; Part: 'label'; Field: 'name'),
    (Event: 'unlabeled'; Kind: TAtlasIssueActivityKind.LabelName; Part: 'label'; Field: 'name'; Removes: True),
    (Event: 'assigned'; Kind: TAtlasIssueActivityKind.Assignee; Part: 'assignee'; Field: 'login'),
    (Event: 'unassigned'; Kind: TAtlasIssueActivityKind.Assignee; Part: 'assignee'; Field: 'login'; Removes: True),
    (Event: 'milestoned'; Kind: TAtlasIssueActivityKind.Milestone; Part: 'milestone'; Field: 'title'),
    (Event: 'demilestoned'; Kind: TAtlasIssueActivityKind.Milestone; Part: 'milestone'; Field: 'title';
      Removes: True),
    (Event: 'closed'; Kind: TAtlasIssueActivityKind.Closed; Field: 'state_reason'; Optional: True),
    (Event: 'reopened'; Kind: TAtlasIssueActivityKind.Reopened; Optional: True),
    (Event: 'commented'; Kind: TAtlasIssueActivityKind.Comment; Field: 'body'; Optional: True));
  /// <summary>Wer etwas getan hat, das erste gefüllte Feld gilt: "assigner" vor "actor", weil dort beim Zuweisen der
  /// Zugewiesene stehen kann; "user" bei Kommentaren.</summary>
  cAuthorFields: array[0..2] of string = ('assigner', 'actor', 'user');

type
  /// <summary>Sammelt die Seiten der Timeline.</summary>
  TActivityCollector = class
  strict private
    /// <summary>Gelesene Änderungen, älteste zuerst.</summary>
    FItems: TList<TAtlasIssueActivity>;
    /// <summary>Tracker des Issues; Erwähnungen aus seinem Repository stehen ohne dessen Namen.</summary>
    FTarget: TAtlasTrackerTarget;
    /// <summary>Liest Personen samt Bild.</summary>
    FUserOf: TAtlasGitHubUserReader;
    /// <summary>Gelesene volle Seiten.</summary>
    FFullPages: Integer;
    /// <summary>Person, die AEvent ausgelöst hat; leer bei einem gelöschten Konto.</summary>
    function AuthorOf(AEvent: TJSONObject): TAtlasTrackerUser;
    /// <summary>Nimmt die bekannten Ereignisse einer Seite auf; immer True.</summary>
    function Take(AItems: TJSONArray): Boolean;
  public
    /// <summary>Leere Sammlung für ein Issue aus ATarget; AUserOf liest die Personen.</summary>
    constructor Create(const ATarget: TAtlasTrackerTarget; const AUserOf: TAtlasGitHubUserReader);
    /// <summary>Gibt die Liste frei.</summary>
    destructor Destroy; override;
    /// <summary>Liest die Timeline AUrl (mit Query, ohne Seite), höchstens TAtlasGitHubHistory.cMaxPages Seiten.
    /// </summary>
    function Read(const ACall: TAtlasTrackerCall; const AUrl: string): TAtlasTrackerWriteResult;
    /// <summary>Änderungen, neueste zuerst; Truncated, wenn alle Seiten voll waren.</summary>
    function Page: TAtlasIssueActivityPage;
  end;

/// <summary>Zeichenkette AName aus AObject, einzeilig und gekürzt.</summary>
function ShortText(AObject: TJSONObject; const AName: string): string;
begin
  Result := TAtlasGitHubJson.Shorten(TJsonRead.Text(AObject, AName), TAtlasTrackerTextLimits.cTitle);
end;

/// <summary>Wert von AEvent nach ARule, einzeilig und gekürzt (ein Kommentar erst bei cBody); '' ohne.</summary>
function RuleValue(AEvent: TJSONObject; const ARule: TEventRule): string;
var
  mPart: TJSONObject;
begin
  mPart := AEvent;
  if ARule.Part <> '' then
  begin
    mPart := TJsonRead.Obj(AEvent, ARule.Part);
  end;
  Result := ShortText(mPart, ARule.Field);
  if ARule.Kind = TAtlasIssueActivityKind.Comment then
  begin
    Result := TAtlasGitHubJson.Shorten(TJsonRead.Text(mPart, ARule.Field), TAtlasTrackerTextLimits.cBody);
  end;
end;

/// <summary>AEvent namens AName nach cEventRules in AActivity; False für andere und, wo er zählt, ohne Wert.</summary>
function ReadByRule(AEvent: TJSONObject; const AName: string; var AActivity: TAtlasIssueActivity): Boolean;
var
  mRule: TEventRule;
  mValues: TArray<string>;
begin
  Result := False;
  for mRule in cEventRules do
  begin
    if mRule.Event = AName then
    begin
      mValues := nil;
      if RuleValue(AEvent, mRule) <> '' then
      begin
        mValues := [RuleValue(AEvent, mRule)];
      end;
      AActivity.Kind := mRule.Kind;
      if mRule.Removes then
      begin
        AActivity.Removed := mValues;
      end
      else
      begin
        AActivity.Added := mValues;
      end;
      Result := mRule.Optional or (mValues <> nil);
    end;
  end;
end;

/// <summary>Neuer Titel aus AEvent ("renamed"); False ohne.</summary>
function ReadRenamed(AEvent: TJSONObject; var AActivity: TAtlasIssueActivity): Boolean;
var
  mRename: TJSONObject;
begin
  mRename := TJsonRead.Obj(AEvent, 'rename');
  AActivity.Kind := TAtlasIssueActivityKind.Summary;
  AActivity.Removed := [ShortText(mRename, 'from')];
  AActivity.Added := [ShortText(mRename, 'to')];
  Result := AActivity.Added[0] <> '';
end;

/// <summary>Issue bzw. Pull Request, das dieses erwähnt ("cross-referenced"), als „#12 Titel“, aus einem anderen
/// Repository als AProject mit dessen Namen davor; False ohne Nummer.</summary>
function ReadMention(AEvent: TJSONObject; const AProject: string; var AActivity: TAtlasIssueActivity): Boolean;
var
  mIssue: TJSONObject;
  mNumber: Integer;
  mText, mRepository: string;
begin
  mIssue := TJsonRead.Obj(TJsonRead.Obj(AEvent, 'source'), 'issue');
  mNumber := TAtlasGitHubJson.IntOf(mIssue, 'number');
  mText := Format('#%d %s', [mNumber, TJsonRead.Text(mIssue, 'title')]);
  mRepository := TJsonRead.Text(TJsonRead.Obj(mIssue, 'repository'), 'full_name');
  if not SameText(mRepository, AProject) then
  begin
    mText := mRepository + mText;
  end;
  AActivity.Kind := TAtlasIssueActivityKind.Mention;
  AActivity.Added := [TAtlasGitHubJson.Shorten(mText, TAtlasTrackerTextLimits.cTitle)];
  Result := mNumber > 0;
end;

/// <summary>AEvent als Änderung an einem Issue aus AProject, ohne Urheber; False für unbekannte Ereignisse und solche
/// ohne Wert.</summary>
function ActivityOf(AEvent: TJSONObject; const AProject: string; out AActivity: TAtlasIssueActivity): Boolean;
var
  mName: string;
begin
  AActivity := Default(TAtlasIssueActivity);
  AActivity.Time := TJsonRead.IsoTime(AEvent, 'created_at', True);
  mName := TJsonRead.Text(AEvent, 'event');
  if mName = 'renamed' then
  begin
    Result := ReadRenamed(AEvent, AActivity);
  end
  else if mName = 'cross-referenced' then
  begin
    Result := ReadMention(AEvent, AProject, AActivity);
  end
  else
  begin
    Result := ReadByRule(AEvent, mName, AActivity);
  end;
end;

{ TActivityCollector }

constructor TActivityCollector.Create(const ATarget: TAtlasTrackerTarget; const AUserOf: TAtlasGitHubUserReader);
begin
  inherited Create;
  FTarget := ATarget;
  FUserOf := AUserOf;
  FItems := TList<TAtlasIssueActivity>.Create;
end;

destructor TActivityCollector.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TActivityCollector.AuthorOf(AEvent: TJSONObject): TAtlasTrackerUser;
var
  mField: string;
begin
  Result := Default(TAtlasTrackerUser);
  for mField in cAuthorFields do
  begin
    if Result.Login = '' then
    begin
      Result := FUserOf(TJsonRead.Obj(AEvent, mField), FTarget.Server);
    end;
  end;
end;

function TActivityCollector.Take(AItems: TJSONArray): Boolean;
var
  mItem: TJSONValue;
  mActivity: TAtlasIssueActivity;
begin
  for mItem in AItems do
  begin
    if (mItem is TJSONObject) and ActivityOf(TJSONObject(mItem), FTarget.Project, mActivity) then
    begin
      mActivity.Author := AuthorOf(TJSONObject(mItem));
      FItems.Add(mActivity);
    end;
  end;
  if AItems.Count >= TAtlasIssuePages.cPageSize then
  begin
    Inc(FFullPages);
  end;
  Result := True;
end;

function TActivityCollector.Read(const ACall: TAtlasTrackerCall; const AUrl: string): TAtlasTrackerWriteResult;
begin
  Result := TAtlasIssuePages.ReadPages(ACall, TStopwatch.StartNew, TAtlasGitHubHistory.cMaxPages,
    TAtlasIssuePages.PageUrls(AUrl), Take);
end;

function TActivityCollector.Page: TAtlasIssueActivityPage;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasIssueActivityPage);
  SetLength(Result.Items, FItems.Count);
  for mIndex := 0 to FItems.Count - 1 do
  begin
    Result.Items[FItems.Count - 1 - mIndex] := FItems[mIndex];
  end;
  Result.Truncated := FFullPages >= TAtlasGitHubHistory.cMaxPages;
end;

{ TAtlasGitHubHistory }

class function TAtlasGitHubHistory.Read(const ACall: TAtlasTrackerCall; const AKey, ACursor: string;
  const AUserOf: TAtlasGitHubUserReader; out APage: TAtlasIssueActivityPage): TAtlasTrackerWriteResult;
var
  mUrl: string;
  mCollector: TActivityCollector;
begin
  APage := Default(TAtlasIssueActivityPage);
  mUrl := TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey);
  if (mUrl = '') or (ACall.Transport = nil) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  if ACursor <> '' then
  begin
    Exit(TAtlasTrackerWriteResult.Ok);
  end;
  mUrl := mUrl + '/timeline?per_page=' + IntToStr(TAtlasIssuePages.cPageSize);
  mCollector := TActivityCollector.Create(ACall.Target, AUserOf);
  try
    Result := mCollector.Read(ACall, mUrl);
    if Result.Succeeded then
    begin
      APage := mCollector.Page;
    end;
  finally
    mCollector.Free;
  end;
end;

end.
