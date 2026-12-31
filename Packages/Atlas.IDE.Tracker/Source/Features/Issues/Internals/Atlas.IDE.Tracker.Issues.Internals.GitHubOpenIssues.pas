/// <summary>Offene Issues eines GitHub-Repositorys samt Beschreibung und Kommentaren.</summary>
/// <remarks>
/// Abruf für die Issue-Nennungen im Code (#2139):
/// - Issues: GET …/repos/&lt;owner/repo&gt;/issues?state=open&amp;per_page=100&amp;page=n. Die
///   Liste enthält auch Pull Requests (Eintrag mit "pull_request"); sie zählen
///   für die Seite, aber nicht als Issue. Anders als /search/issues gilt hier
///   weder die Grenze von 1000 Treffern noch das knappe Suchlimit.
/// - Kommentare auf Wunsch: GET …/issues/comments, neueste zuerst, höchstens
///   cMaxCommentPages Seiten für das ganze Repository statt einer Anfrage je
///   Issue; die Nummer steht am Ende von "issue_url".
/// Rechte: Leserecht auf Issues; öffentliche Repositorys gehen ohne Token.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubOpenIssues;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  /// <summary>Liest die offenen Issues von GitHub.</summary>
  TAtlasGitHubOpenIssues = class
  public const
    /// <summary>Höchstens so viele Seiten Kommentare (die neuesten 1000).</summary>
    cMaxCommentPages = 10;
  public
    /// <summary>Siehe IAtlasTrackerOpenIssues.OpenIssues.</summary>
    class function Load(const ACall: TAtlasTrackerCall; AMax: Integer; AComments: Boolean;
      out AIssues: TArray<TAtlasIssueText>; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.GitHubPulls,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages;

const
  /// <summary>Adresse der offenen Issues hinter dem Repository; Seitengröße und Seite ab 1.</summary>
  cIssuesPath = '%s/issues?state=open&per_page=%d&page=%d';
  /// <summary>Adresse der Kommentare aller Issues, neueste zuerst.</summary>
  cCommentsPath = '%s/issues/comments?sort=updated&direction=desc&per_page=%d&page=%d';

type
  /// <summary>Sammelt Issues und ordnet Kommentare ihrer Nummer zu.</summary>
  TIssueCollector = class
  strict private
    /// <summary>Gelesene Issues in der Reihenfolge der Liste.</summary>
    FIssues: TList<TAtlasIssueText>;
    /// <summary>Platz in FIssues je Kennung.</summary>
    FSlots: TDictionary<string, Integer>;
    /// <summary>Höchstzahl der Issues.</summary>
    FMax: Integer;
    /// <summary>Nimmt die Issues einer Seite auf, ohne Pull Requests; False bei erreichter Höchstzahl.</summary>
    function TakeIssues(AItems: TJSONArray): Boolean;
    /// <summary>Hängt die Kommentare einer Seite an ihre Issues; immer True.</summary>
    function TakeComments(AItems: TJSONArray): Boolean;
  public
    /// <summary>Sammler für höchstens AMax Issues.</summary>
    constructor Create(AMax: Integer);
    /// <summary>Gibt die Listen frei.</summary>
    destructor Destroy; override;
    /// <summary>Liest die Issues von ARepository, mit AComments danach die Kommentare; False mit AError.</summary>
    function Read(const ACall: TAtlasTrackerCall; const ARepository: string; AComments: Boolean;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Alle gesammelten Issues.</summary>
    function Issues: TArray<TAtlasIssueText>;
  end;

/// <summary>Adressen der Seiten von APath (Repository, Seitengröße, Seite) unter ARepository.</summary>
function PagesOf(const APath, ARepository: string): TFunc<Integer, string>;
begin
  Result :=
    function(APage: Integer): string
    begin
      Result := Format(APath, [ARepository, TAtlasIssuePages.cPageSize, APage + 1]);
    end;
end;

/// <summary>Letzter Abschnitt von AUrl als Kennung ("…/issues/42" wird "#42").</summary>
function KeyOfUrl(const AUrl: string): string;
begin
  Result := '#' + AUrl.Substring(AUrl.LastIndexOf('/') + 1);
end;

{ TIssueCollector }

constructor TIssueCollector.Create(AMax: Integer);
begin
  inherited Create;
  FMax := AMax;
  FIssues := TList<TAtlasIssueText>.Create;
  FSlots := TDictionary<string, Integer>.Create;
end;

destructor TIssueCollector.Destroy;
begin
  FSlots.Free;
  FIssues.Free;
  inherited Destroy;
end;

function TIssueCollector.TakeIssues(AItems: TJSONArray): Boolean;
var
  mValue: TJSONValue;
  mItem: TJSONObject;
  mKey: string;
begin
  for mValue in AItems do
  begin
    mItem := TJsonRead.AsObject(mValue);
    if (mItem = nil) or (FIssues.Count >= FMax) or (mItem.Values['pull_request'] <> nil)
      or (TJsonRead.Int(mItem, 'number') <= 0) then
    begin
      Continue;
    end;
    mKey := '#' + IntToStr(TJsonRead.Int(mItem, 'number'));
    if FSlots.TryAdd(mKey, FIssues.Count) then
    begin
      FIssues.Add(TAtlasIssueText.Create(mKey, TJsonRead.Text(mItem, 'title'), TJsonRead.Text(mItem, 'body')));
    end;
  end;
  Result := FIssues.Count < FMax;
end;

function TIssueCollector.TakeComments(AItems: TJSONArray): Boolean;
var
  mValue: TJSONValue;
  mItem: TJSONObject;
  mSlot: Integer;
  mIssue: TAtlasIssueText;
begin
  Result := True;
  for mValue in AItems do
  begin
    mItem := TJsonRead.AsObject(mValue);
    if (mItem <> nil) and FSlots.TryGetValue(KeyOfUrl(TJsonRead.Text(mItem, 'issue_url')), mSlot) then
    begin
      mIssue := FIssues[mSlot];
      mIssue.Comments := mIssue.Comments + [TJsonRead.Text(mItem, 'body')];
      FIssues[mSlot] := mIssue;
    end;
  end;
end;

function TIssueCollector.Read(const ACall: TAtlasTrackerCall; const ARepository: string; AComments: Boolean;
  out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Result := TAtlasIssuePages.Read(ACall, mWatch, MaxInt, PagesOf(cIssuesPath, ARepository), TakeIssues, AError);
  if Result and AComments then
  begin
    Result := TAtlasIssuePages.Read(ACall, mWatch, TAtlasGitHubOpenIssues.cMaxCommentPages,
      PagesOf(cCommentsPath, ARepository), TakeComments, AError);
  end;
end;

function TIssueCollector.Issues: TArray<TAtlasIssueText>;
begin
  Result := FIssues.ToArray;
end;

{ TAtlasGitHubOpenIssues }

class function TAtlasGitHubOpenIssues.Load(const ACall: TAtlasTrackerCall; AMax: Integer; AComments: Boolean;
  out AIssues: TArray<TAtlasIssueText>; out AError: TAtlasCiFetchError): Boolean;
var
  mRepository: string;
  mCollector: TIssueCollector;
begin
  AIssues := nil;
  mRepository := TAtlasGitHubPulls.RepositoryUrl(ACall.Target);
  if (ACall.Transport = nil) or (mRepository = '') then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  mCollector := TIssueCollector.Create(AMax);
  try
    Result := mCollector.Read(ACall, mRepository, AComments, AError);
    if Result then
    begin
      AIssues := mCollector.Issues;
    end;
  finally
    mCollector.Free;
  end;
end;

end.
