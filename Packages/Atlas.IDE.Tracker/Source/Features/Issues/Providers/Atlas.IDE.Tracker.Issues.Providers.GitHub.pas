/// <summary>Issue-Tracker GitHub ohne VCL: Adressen der REST-API, Lesen der Antworten und Ablauf einer
/// Abfrage.</summary>
/// <remarks>
/// Issue-Tracker GitHub (#765), ohne VCL und Open Tools API: Adressen der
/// REST-API, Lesen der Antworten und Ablauf einer Abfrage. Das Netz kommt über
/// IAtlasCiTransport von außen, damit alles hier ohne Server testbar ist.
/// - Schnittstelle: github.com → https://api.github.com, GitHub Enterprise →
///   &lt;Server&gt;/api/v3. Das Token geht nur dorthin (ApiServer).
/// - Issues: GET /search/issues?q=&lt;Abfrage&gt; repo:&lt;owner/repo&gt; is:issue
///   &amp;per_page=&lt;Max&gt;&amp;sort=updated&amp;order=desc (Vorgabe der Abfrage
///   "assignee:@me state:open"). Einträge mit "pull_request" sind Pull
///   Requests und entfallen.
/// - Pull Requests: GET /repos/&lt;owner/repo&gt;/pulls?state=open&amp;per_page=50. Ein
///   PR gehört zu Issue N, wenn sein Branch N als eigenes Stück enthält
///   („feature/753-…“, wie Atlas ihn anlegt) oder Titel bzw. Beschreibung
///   „closes/fixes/resolves #N“ sagen.
/// - CI-Ampel: GET /repos/&lt;owner/repo&gt;/commits/&lt;sha&gt;/check-runs; ohne Check
///   Runs der kombinierte Status /commits/&lt;sha&gt;/status. Höchstens cMaxChecks
///   Pull Requests je Abfrage.
/// - Verbindung prüfen (#1260): GET /user (angemeldeter Benutzer).
/// - Vorschau (#1264): GET /repos/&lt;owner/repo&gt;/issues/&lt;n&gt; (Felder, Beschreibung,
///   Labels, Zuständige, Meilenstein, Typ), mit AComments …/comments (die
///   neuesten cMaxComments; sonst nicht abgefragt) und …/timeline für Verweise
///   aus anderen Issues und Pull Requests ("cross-referenced"; im selben
///   Repository öffnen sie im Fenster, sonst im Browser). GitHub kennt keine
///   Anhangsliste: Dateien (/user-attachments/files/…) aus Beschreibung und
///   Kommentaren gelten als Anhänge und öffnen im Browser, weil das Token nur
///   an die API geht.
/// - Zustand und Kommentar (#1266, IAtlasTrackerWriter): Kommentar mit POST
///   …/issues/&lt;n&gt;/comments, danach Labels, Zuständige und Zustand in einem
///   PATCH …/issues/&lt;n&gt; (Zustand = Label, mit issues.github.stateTarget im
///   Projektfeld „Status“, #2134, siehe GitHubProjects; das Label aus „Beginnen“
///   entfällt; ein Erledigt-Zustand schließt das Issue mit state_reason
///   "completed").
///   Schließgrund beim Beenden (#2135): "completed", "not_planned" oder
///   "duplicate" mit duplicate_issue_id (die interne ID des Originals aus
///   …/issues/&lt;m&gt;, vor jedem Schreiben gelesen); lehnt der Server
///   "duplicate" ab (422), schließt Atlas als "not_planned" mit Kommentar.
///   „Mir zuweisen“ fragt vorher /user. Werte für die Klapplisten: Labels
///   (…/labels) und mögliche Zuständige (…/assignees).
/// - Stimmen und Reaktionen (#2457): "reactions" von Issue und Kommentaren,
///   Stimmen sind „+1“ am Issue. Mit TAtlasTrackerCall.Own nennt eine
///   GraphQL-Abfrage danach die eigenen Reaktionen und die Personen
///   (Atlas.IDE.Tracker.Issues.Internals.GitHubReactions).
/// - Bilder der Personen (#2455): "avatar_url" bzw. "avatarUrl", geprüft mit
///   TAtlasAvatars für den eingetragenen Server (TAtlasGitHubParse.UserOf).
/// - Checklisten (#1273, IAtlasTrackerDescriptions): Beschreibung ungekürzt aus
///   GET …/issues/&lt;n&gt; ("body"), zurück mit PATCH …/issues/&lt;n&gt; und {"body": …}.
/// - Verknüpfungen (#1279): …/sub_issues (Unteraufgaben),
///   …/dependencies/blocked_by (hängt ab von) und …/dependencies/blocking
///   (blockiert); abgefragt nur, wenn sub_issues_summary bzw.
///   issue_dependencies_summary des Issues Einträge melden (fehlen die
///   Zusammenfassungen, wird gefragt; 404 heißt: kennt der Server nicht). Ohne
///   „blocked by“ gelten Erwähnungen wie „depends on #12“ oder „Benötigt: #12“
///   im Text (TAtlasTrackerLinks.TextDependencies); deren Zustand liest
///   …/issues/&lt;n&gt;, höchstens TAtlasTrackerLinks.cMaxTextDependencies.
/// - Unteraufgabe anlegen (#1279): POST /repos/&lt;owner/repo&gt;/issues, dann
///   POST …/issues/&lt;Eltern&gt;/sub_issues mit {"sub_issue_id": &lt;id&gt;};
///   Verknüpfen: POST …/issues/&lt;n&gt;/dependencies/blocked_by mit
///   {"issue_id": &lt;id&gt;} (die interne ID aus …/issues/&lt;m&gt;).
/// - Palettensuche (#1270): GET /search/issues?q=repo:&lt;owner/repo&gt; is:issue
///   &lt;Text&gt;&amp;per_page=&lt;Max&gt; ohne Sortierung (beste Treffer zuerst), ohne Pull
///   Requests und Ampeln; eine Kennung ("#42") liest Lookup direkt über
///   /repos/&lt;owner/repo&gt;/issues/42.
/// - Benutzer für @-Erwähnungen (#1278, IAtlasTrackerPeople): die möglichen
///   Zuständigen des Repositorys (…/assignees, eine Seite), gefiltert nach
///   dem getippten Text; GitHub liefert dort keine Anzeigenamen.
/// - Entwicklung (#1269): GET /repos/&lt;owner/repo&gt;/pulls?state=all&amp;per_page=100
///   &amp;sort=updated&amp;direction=desc; zum Issue N gehören die Pull Requests, die
///   PullMentions erkennt oder die „#N“ im Titel tragen (PullRefersTo), mit
///   Zustand (offen, Entwurf, gemergt, geschlossen) und CI-Ampel wie oben,
///   höchstens cMaxChecks Ampeln.
/// - Änderungen (#1271): GET /notifications?since=&lt;Stand&gt; über alle
///   Repositories, bedingt mit If-Modified-Since (IAtlasCiConditional; 304 =
///   nichts Neues), X-Poll-Interval wird zum kleinsten Abstand. Nur Issues;
///   der Grund ("assign", "author", sonst beobachtet) entscheidet über den
///   Umfang. Je Issue …/comments?since=&lt;Stand&gt; (neue Kommentare) und …/events
///   (assigned, closed, reopened); ohne erkennbare Einzelheit bleibt eine
///   allgemeine Änderung. Eigene Aktionen meldet GitHub ohnehin nicht.
/// - Anhängen (#1276, IAtlasTrackerAttach): GitHub nimmt über die API keine
///   Dateien an (CanUpload = False). Texte (Protokoll, Debug-Notiz,
///   Exception-Verlauf) gehen als Kommentar POST /repos/&lt;owner/repo&gt;/issues/
///   &lt;n&gt;/comments mit {"body": …}, Protokolle als Codeblock; Bilder legt die
///   Steuerung in die Zwischenablage und öffnet das Issue im Browser.
/// - Pull Request beim Beenden (#2136, IAtlasTrackerPullRequests): siehe
///   Atlas.IDE.Tracker.Issues.Internals.GitHubPulls.
/// - Pull Requests zu einem Commit (#2588, IAtlasTrackerCommitPulls):
///   Atlas.IDE.Tracker.Issues.Internals.GitHubCommitPulls.
/// - Offene Issues mit Beschreibung (#2139, IAtlasTrackerOpenIssues): siehe
///   Atlas.IDE.Tracker.Issues.Internals.GitHubOpenIssues.
/// - Feldleiste (#2434, IAtlasTrackerIssueFields), Verlauf (#2451,
///   IAtlasTrackerHistory), Stimmen und Reaktionen (#2457,
///   IAtlasTrackerReactions): siehe
///   Atlas.IDE.Tracker.Issues.Internals.GitHubIssuePart. IAtlasTrackerFields
///   fehlt hier mit Absicht: Daran erkennt der Beenden-Dialog Anbieter mit
///   benannten Feldern.
/// - Hilfe beim Tippen von Abfragen (#2438) und Zählen ohne Laden (#2440):
///   erbt der Anbieter über Atlas.IDE.Tracker.Issues.Internals.GitHubParts,
///   ebenso den Befehl auf mehrere Issues (#3804).
/// - Board (#1272, IAtlasTrackerBoards): siehe
///   Atlas.IDE.Tracker.Issues.Internals.GitHubBoards.
/// - Verknüpfte Branches (#2138, IAtlasTrackerBranchLinker): siehe
///   Atlas.IDE.Tracker.Issues.Internals.GitHubLinkedBranches.
/// - Rechte (#2437, IAtlasTrackerRightsReader): siehe
///   Atlas.IDE.Tracker.Issues.Internals.GitHubRights.
/// Die Zeitgrenze gilt für die ganze Abfrage; reicht sie nach der Liste nicht
/// mehr für Pull Requests und Ampeln, bleiben diese unbekannt.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.GitHub;


interface

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.GitHubApi,
  Atlas.IDE.Tracker.Issues.Internals.GitHubParts,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Tracker.Issues.Contract.Attach,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  TAtlasGitHubTracker = class(TAtlasGitHubParts, IAtlasTrackerProvider, IAtlasTrackerWriter,
    IAtlasTrackerDescriptions, IAtlasTrackerLinkWriter, IAtlasTrackerBoards, IAtlasTrackerPeople, IAtlasTrackerAttach,
    IAtlasTrackerBranchLinker, IAtlasTrackerPullRequests, IAtlasTrackerCommitPulls, IAtlasTrackerOpenIssues)
  public const
    cProviderName = TAtlasGitHubApi.cProviderName;
    cQuery = TAtlasGitHubApi.cDefaultQuery;
    cApiHost = TAtlasGitHubApi.cApiHost;
    /// <summary>Höchstens so viele Pull Requests bekommen eine Ampel.</summary>
    cMaxChecks = 8;
    /// <summary>Höchstens so viele offene Pull Requests werden gelesen.</summary>
    cMaxPulls = TAtlasGitHubApi.cMaxPulls;
    /// <summary>Einträge je Seite für Kommentare und Zeitleiste (#1264).</summary>
    cMaxPageSize = TAtlasGitHubApi.cMaxPageSize;
  private const
    /// <summary>Höchstens so viele Issues je Abfrage bekommen Kommentare und Ereignisse (#1271).</summary>
    cMaxChangedIssues = 20;
  public
    { IAtlasTrackerProvider }
    /// <inheritdoc/>
    function Name: string;
    /// <inheritdoc/>
    function Caption: string;
    /// <inheritdoc/>
    function DefaultQuery: string;
    /// <inheritdoc/>
    function ApiServer(const ATarget: TAtlasTrackerTarget): string;
    /// <inheritdoc/>
    function Fetch(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; ATimeoutMs, AMax: Integer;
      out AIssues: TArray<TAtlasTrackerIssue>; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function IssuePage(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <inheritdoc/>
    function PullRequestPage(const ATarget: TAtlasTrackerTarget; ANumber: Integer): string;
    /// <inheritdoc/>
    function ProbeUrl(const ATarget: TAtlasTrackerTarget): string;
    /// <inheritdoc/>
    function ListUrl(const ATarget: TAtlasTrackerTarget; AMax: Integer): string;
    /// <inheritdoc/>
    function SentQuery(const ATarget: TAtlasTrackerTarget): string;
    /// <inheritdoc/>
    function ParseList(const AText: string; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>): Boolean;
    /// <inheritdoc/>
    function LocaleUrl(const ATarget: TAtlasTrackerTarget): string;
    /// <inheritdoc/>
    function Details(const ACall: TAtlasTrackerCall; const AKey: string; AComments: Boolean;
      out ADetails: TAtlasTrackerDetails; out AError: TAtlasCiFetchError): Boolean;
    { IAtlasTrackerWriter }
    /// <inheritdoc/>
    function Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
      out AValues: TArray<string>): TAtlasTrackerWriteResult;
    { IAtlasTrackerDescriptions }
    /// <inheritdoc/>
    function Description(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      ATimeoutMs: Integer; out AText: string; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function UpdateDescription(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      const AKey, AText: string; ATimeoutMs: Integer; out AError: TAtlasCiFetchError): Boolean;
    { IAtlasTrackerLinkWriter }
    /// <inheritdoc/>
    function CreateSubtask(const ACall: TAtlasTrackerCall; const AParentKey, ATitle,
      ADescription: string; out AKey: string; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function AddLink(const ACall: TAtlasTrackerCall; const AKey: string; AKind: TAtlasTrackerLinkKind;
      const AOtherKey: string; out AError: TAtlasCiFetchError): Boolean;
    { IAtlasTrackerBoards (#1272): über TAtlasGitHubBoards }
    /// <inheritdoc/>
    function LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function MoveCard(const AMove: TAtlasBoardMove; const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
    { IAtlasTrackerProvider: Suche und einzelnes Issue (#1270) }
    /// <inheritdoc/>
    function Search(const ACall: TAtlasTrackerCall; const AText: string; AMax: Integer;
      out AIssues: TArray<TAtlasTrackerIssue>; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function Lookup(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      const AKey: string; ATimeoutMs: Integer; out AIssue: TAtlasTrackerIssue; out AError: TAtlasCiFetchError): Boolean;
    { IAtlasTrackerPeople }
    /// <inheritdoc/>
    function Users(const ACall: TAtlasTrackerCall; const AText: string; AMax: Integer;
      out AUsers: TArray<TAtlasTrackerUser>; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function Development(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      const AKey: string; ATimeoutMs: Integer; out ADevelopment: TAtlasTrackerDevelopment;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function Changes(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      ATimeoutMs: Integer; var APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>;
      out AError: TAtlasCiFetchError): Boolean;
    { IAtlasTrackerAttach (#1276) }
    /// <inheritdoc/>
    function CanUpload: Boolean;
    /// <inheritdoc/>
    function Upload(const ATarget: TAtlasTrackerTarget; const ASend: IAtlasCiPost;
      const AKey: string; const AFiles: TAtlasAttachFiles; ATimeoutMs: Integer;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function Comment(const ATarget: TAtlasTrackerTarget; const ASend: IAtlasCiPost; const ANote: TAtlasAttachNote;
      ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function CommentText(const AComment: string; const AFiles: TAtlasAttachFiles): string;
    { IAtlasTrackerBranchLinker (#2138): über TAtlasGitHubLinkedBranches }
    /// <inheritdoc/>
    function SameRepository(const ATarget: TAtlasTrackerTarget; const AOriginUrl: string): Boolean;
    /// <inheritdoc/>
    function LinkBranch(const ACall: TAtlasTrackerCall; const AKey, ABranch, ABase: string): TAtlasTrackerBranchLink;
    { IAtlasTrackerPullRequests (#2136): über TAtlasGitHubPulls; SameRepository wie oben }
    /// <inheritdoc/>
    function CreatePull(const ACall: TAtlasTrackerCall; const AKey: string;
      const ASpec: TAtlasTrackerPullSpec): TAtlasTrackerPullResult;
    { IAtlasTrackerCommitPulls (#2588): über TAtlasGitHubCommitPulls }
    /// <inheritdoc/>
    function CommitPulls(const ACall: TAtlasTrackerCall; const ACommit: string;
      out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
    { IAtlasTrackerOpenIssues (#2139): über TAtlasGitHubOpenIssues }
    /// <inheritdoc/>
    function OpenIssues(const ACall: TAtlasTrackerCall; AMax: Integer; AComments: Boolean;
      out AIssues: TArray<TAtlasIssueText>; out AError: TAtlasCiFetchError): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse,
  Atlas.IDE.Tracker.Issues.Internals.GitHubMentions,
  Atlas.IDE.Tracker.Issues.Internals.GitHubReads,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.Internals.Links,
  Atlas.IDE.Tracker.Issues.Internals.GitHubJson,
  Atlas.IDE.Tracker.Issues.Internals.GitHubProjects,
  Atlas.IDE.Tracker.Issues.Internals.GitHubLinkedBranches,
  Atlas.IDE.Tracker.Issues.Internals.GitHubPulls,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommitPulls,
  Atlas.IDE.Tracker.Issues.Internals.GitHubOpenIssues,
  Atlas.IDE.Tracker.Issues.Internals.GitHubReactions,
  Atlas.IDE.Tracker.Issues.Internals.GitHubBoards,
  Atlas.IDE.Tracker.Issues.Internals.Attach,
  Atlas.Text.Json;

const
  /// <summary>„Unprocessable Entity“: GitHub lehnt den Inhalt ab, z. B. den Schließgrund „duplicate“ auf einem
  /// älteren Server (#2135).</summary>
  cUnprocessable = 422;

{ TAtlasGitHubTracker }

function TAtlasGitHubTracker.Name: string;
begin
  Result := TAtlasGitHubApi.cProviderName;
end;

function TAtlasGitHubTracker.Caption: string;
begin
  Result := 'GitHub';
end;

function TAtlasGitHubTracker.DefaultQuery: string;
begin
  Result := cQuery;
end;

function TAtlasGitHubTracker.ApiServer(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := TAtlasTrackerTarget.Create('', TAtlasGitHubApi.Base(ATarget), '', '').Server;
end;

/// <summary>CI-Ampel des Stands ASha in der restlichen Zeit: Check Runs, sonst der ältere kombinierte Status
/// (externe CI wie Jenkins).</summary>
function ChecksOf(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const ASha: string): TAtlasTrackerChecks;
var
  mText: string;
begin
  Result := TAtlasTrackerChecks.Unknown;
  if TAtlasGitHubApi.GetInTime(ACall, AWatch, TAtlasGitHubApi.CheckRunsUrl(ACall.Target, ASha), mText) then
  begin
    TAtlasGitHubParse.ParseCheckRuns(mText, Result);
  end;
  if (Result = TAtlasTrackerChecks.Unknown)
    and TAtlasGitHubApi.GetInTime(ACall, AWatch, TAtlasGitHubApi.StatusUrl(ACall.Target, ASha), mText) then
  begin
    TAtlasGitHubParse.ParseStatus(mText, Result);
  end;
end;

/// <summary>Noch eine Ampel: weniger als cMaxChecks abgefragt, Zeit übrig, Stand bekannt; zählt AChecked hoch.
/// </summary>
function TakeCheck(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const ASha: string;
  var AChecked: Integer): Boolean;
begin
  Result := (AChecked < TAtlasGitHubTracker.cMaxChecks) and (TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs) > 0)
    and (TAtlasGitHubApi.CheckRunsUrl(ACall.Target, ASha) <> '');
  if Result then
  begin
    Inc(AChecked);
  end;
end;

/// <summary>Der erste Pull Request zu AIssue (PullMentions) mit Ampel, solange TakeCheck es erlaubt.</summary>
procedure AddPullRequest(var AIssue: TAtlasTrackerIssue; const APulls: TArray<TAtlasGitHubPull>;
  const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; var AChecked: Integer);
var
  mPull: TAtlasGitHubPull;
begin
  for mPull in APulls do
  begin
    if TAtlasGitHubParse.PullMentions(mPull, AIssue.Number) then
    begin
      AIssue.PullRequest.Number := mPull.Number;
      AIssue.PullRequest.Draft := mPull.Draft;
      if TakeCheck(ACall, AWatch, mPull.Sha, AChecked) then
      begin
        AIssue.PullRequest.Checks := ChecksOf(ACall, AWatch, mPull.Sha);
      end;
      Exit;
    end;
  end;
end;

/// <summary>Pull Requests und Ampeln in der restlichen Zeit; was fehlt, bleibt unbekannt.</summary>
procedure AddPullRequests(var AIssues: TArray<TAtlasTrackerIssue>; const ACall: TAtlasTrackerCall;
  const AWatch: TStopwatch);
var
  mText: string;
  mPulls: TArray<TAtlasGitHubPull>;
  mIndex, mChecked: Integer;
begin
  if (Length(AIssues) = 0) or not TAtlasGitHubApi.GetInTime(ACall, AWatch, TAtlasGitHubApi.PullsUrl(ACall.Target),
    mText) or not TAtlasGitHubParse.ParsePulls(mText, mPulls) then
  begin
    Exit;
  end;
  mChecked := 0;
  for mIndex := 0 to High(AIssues) do
  begin
    AddPullRequest(AIssues[mIndex], mPulls, ACall, AWatch, mChecked);
  end;
end;

function TAtlasGitHubTracker.Fetch(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  ATimeoutMs, AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mText: string;
begin
  AIssues := nil;
  AError := TAtlasCiFetchError.None;
  Result := False;
  if not ATarget.Configured or (ATransport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  if not TAtlasGitHubApi.GetText(ATransport, TAtlasGitHubApi.SearchUrl(ATarget, AMax), ATimeoutMs, mText, AError) then
  begin
    Exit;
  end;
  Result := TAtlasGitHubParse.ParseIssues(mText, ATarget.Server, AMax, AIssues);
  if Result then
  begin
    AddPullRequests(AIssues, TAtlasTrackerCall.Create(ATarget, ATransport, ATimeoutMs), mWatch);
  end
  else
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

function TAtlasGitHubTracker.IssuePage(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
begin
  Result := TAtlasGitHubApi.IssuePage(ATarget, AKey);
end;

function TAtlasGitHubTracker.PullRequestPage(const ATarget: TAtlasTrackerTarget; ANumber: Integer): string;
begin
  Result := '';
  if (ATarget.Server = '') or (ATarget.Project = '') or (ANumber <= 0) then
  begin
    Exit;
  end;
  Result := ATarget.Server + '/' + TTextUris.PercentEncode(ATarget.Project) + '/pull/' + IntToStr(ANumber);
end;

function TAtlasGitHubTracker.ProbeUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := TAtlasGitHubApi.Base(ATarget);
  if Result <> '' then
  begin
    Result := Result + '/user';
  end;
end;

function TAtlasGitHubTracker.ListUrl(const ATarget: TAtlasTrackerTarget; AMax: Integer): string;
begin
  Result := TAtlasGitHubApi.SearchUrl(ATarget, AMax);
end;

function TAtlasGitHubTracker.SentQuery(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := TAtlasGitHubApi.SearchText(ATarget);
end;

function TAtlasGitHubTracker.ParseList(const AText: string; AMax: Integer;
  out AIssues: TArray<TAtlasTrackerIssue>): Boolean;
begin
  // Das Ziel ist hier unbekannt, die Bilder bleiben leer; geprüft wird nur, ob die Abfrage Issues findet.
  Result := TAtlasGitHubParse.ParseIssues(AText, '', AMax, AIssues);
end;

function TAtlasGitHubTracker.LocaleUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  // Die Suchbegriffe von GitHub sind in jeder Sprache englisch.
  Result := '';
end;

/// <summary>Seite APage der Kommentare unter AUrl in der restlichen Zeit; False ohne.</summary>
function CommentsPage(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const AUrl: string; APage: Integer;
  out AComments: TArray<TAtlasTrackerComment>): Boolean;
var
  mText: string;
begin
  AComments := nil;
  Result := TAtlasGitHubApi.GetInTime(ACall, AWatch, AUrl + '/comments?per_page=' +
    IntToStr(TAtlasGitHubApi.cMaxPageSize) + '&page=' + IntToStr(APage), mText)
    and TAtlasGitHubParse.ParseComments(mText, ACall.Target.Server, AComments);
end;

/// <summary>Die neuesten cMaxComments von ACount Kommentaren: letzte Seite, bei Bedarf die davor.</summary>
function LatestComments(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const AUrl: string;
  ACount: Integer): TArray<TAtlasTrackerComment>;
var
  mPage: Integer;
  mOlder: TArray<TAtlasTrackerComment>;
begin
  Result := nil;
  mPage := (ACount + TAtlasGitHubApi.cMaxPageSize - 1) div TAtlasGitHubApi.cMaxPageSize;
  if (ACount <= 0) or not CommentsPage(ACall, AWatch, AUrl, mPage, Result) then
  begin
    Exit;
  end;
  if (mPage > 1) and (Length(Result) < TAtlasTrackerDetails.cMaxComments)
    and CommentsPage(ACall, AWatch, AUrl, mPage - 1, mOlder) then
  begin
    Result := mOlder + Result;
  end;
  if Length(Result) > TAtlasTrackerDetails.cMaxComments then
  begin
    Result := Copy(Result, Length(Result) - TAtlasTrackerDetails.cMaxComments, TAtlasTrackerDetails.cMaxComments);
  end;
end;

/// <summary>Verweise aus der Zeitleiste in der restlichen Zeit; leer ohne.</summary>
function TimelineLinks(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch;
  const AUrl: string): TArray<TAtlasTrackerLink>;
var
  mText: string;
begin
  Result := nil;
  if TAtlasGitHubApi.GetInTime(ACall, AWatch, AUrl + '/timeline?per_page=' + IntToStr(TAtlasGitHubApi.cMaxPageSize),
    mText) then
  begin
    TAtlasGitHubParse.ParseTimeline(mText, ACall.Target.Project, Result);
  end;
end;

/// <summary>Verknüpfungen der Art AKind von AUrl in ALinks übernehmen; True, wenn welche kamen.</summary>
function MergeRelated(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const AUrl: string;
  AKind: TAtlasTrackerLinkKind; var ALinks: TArray<TAtlasTrackerLink>): Boolean;
var
  mText: string;
  mLinks: TArray<TAtlasTrackerLink>;
begin
  Result := TAtlasGitHubApi.GetInTime(ACall, AWatch, AUrl, mText)
    and TAtlasGitHubParse.ParseRelated(mText, ACall.Target.Project, AKind, mLinks);
  if Result then
  begin
    TAtlasGitHubParse.MergeLinks(ALinks, mLinks);
    Result := Length(mLinks) > 0;
  end;
end;

/// <summary>ALinks enthält schon „hängt ab von“ AKey.</summary>
function HasDependency(const ALinks: TArray<TAtlasTrackerLink>; const AKey: string): Boolean;
var
  mLink: TAtlasTrackerLink;
begin
  Result := False;
  for mLink in ALinks do
  begin
    if SameText(mLink.Key, AKey) and (mLink.Kind = TAtlasTrackerLinkKind.DependsOn) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>„Hängt ab von“ AKey aus dem Text, mit Titel und Zustand, wenn die Zeit reicht.</summary>
function TextDependencyLink(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch;
  const AKey: string): TAtlasTrackerLink;
var
  mText: string;
  mOther: TAtlasTrackerDetails;
  mCount: Integer;
begin
  Result := Default(TAtlasTrackerLink);
  Result.Key := AKey;
  Result.Local := True;
  Result.Kind := TAtlasTrackerLinkKind.DependsOn;
  Result.Relation := cGitHubRelationDependsOn;
  Result.Page := TAtlasGitHubApi.IssuePage(ACall.Target, AKey);
  if TAtlasGitHubApi.GetInTime(ACall, AWatch, TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey), mText)
    and TAtlasGitHubParse.ParseDetails(mText, ACall.Target.Server, mOther, mCount) then
  begin
    Result.Title := TAtlasGitHubJson.Shorten(mOther.Title, TAtlasTrackerTextLimits.cTitle);
    Result.State := mOther.State;
    Result.StateKnown := True;
    Result.Resolved := mOther.State.StartsWith('closed', True);
  end;
end;

/// <summary>Verknüpfungen (#1279) in der restlichen Zeit: Unteraufgaben, „blocked by“, „blocking“, sonst
/// Abhängigkeiten aus dem Text.</summary>
procedure LoadRelations(const ACall: TAtlasTrackerCall; const AUrl: string; const ASummary: TAtlasGitHubLinkSummary;
  const AWatch: TStopwatch; var ADetails: TAtlasTrackerDetails);
var
  mPerPage, mKey: string;
  mBlockers: Boolean;
  mNumber: Integer;
begin
  mPerPage := '?per_page=' + IntToStr(TAtlasGitHubApi.cMaxPageSize);
  // Nur fragen, was die Zusammenfassung meldet; ohne Zusammenfassung (-1) trotzdem.
  if ASummary.SubIssues <> 0 then
  begin
    MergeRelated(ACall, AWatch, AUrl + '/sub_issues' + mPerPage, TAtlasTrackerLinkKind.Subtask, ADetails.Links);
  end;
  mBlockers := (ASummary.BlockedBy <> 0) and MergeRelated(ACall, AWatch, AUrl + '/dependencies/blocked_by' +
    mPerPage, TAtlasTrackerLinkKind.DependsOn, ADetails.Links);
  if ASummary.Blocking <> 0 then
  begin
    MergeRelated(ACall, AWatch, AUrl + '/dependencies/blocking' + mPerPage, TAtlasTrackerLinkKind.Blocks,
      ADetails.Links);
  end;
  if mBlockers then
  begin
    Exit;
  end;
  // Ohne „blocked by“: Abhängigkeiten aus dem Text, Zustand je Issue nachgefragt.
  for mNumber in TAtlasTrackerLinks.TextDependencies(ADetails.Description) do
  begin
    mKey := '#' + IntToStr(mNumber);
    if (mNumber <> ADetails.Number) and not HasDependency(ADetails.Links, mKey) then
    begin
      TAtlasGitHubParse.MergeLinks(ADetails.Links, TArray<TAtlasTrackerLink>.Create(TextDependencyLink(ACall, AWatch,
        mKey)));
    end;
  end;
end;

function TAtlasGitHubTracker.Details(const ACall: TAtlasTrackerCall; const AKey: string; AComments: Boolean;
  out ADetails: TAtlasTrackerDetails; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mUrl, mText: string;
  mCount: Integer;
begin
  ADetails := TAtlasTrackerDetails.Empty;
  AError := TAtlasCiFetchError.None;
  Result := False;
  mUrl := TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey);
  if (mUrl = '') or (ACall.Transport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  if not TAtlasGitHubApi.GetText(ACall.Transport, mUrl, ACall.TimeoutMs, mText, AError) then
  begin
    Exit;
  end;
  Result := TAtlasGitHubParse.ParseDetails(mText, ACall.Target.Server, ADetails, mCount);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  ADetails.Page := IssuePage(ACall.Target, ADetails.Key);
  // Kommentare und Verweise in der restlichen Zeit; was fehlt, bleibt leer.
  ADetails.CommentsLoaded := AComments;
  if AComments then
  begin
    ADetails.Comments := LatestComments(ACall, mWatch, mUrl, mCount);
  end;
  ADetails.Links := TimelineLinks(ACall, mWatch, mUrl);
  LoadRelations(ACall, mUrl, TAtlasGitHubParse.ParseLinkSummary(mText), mWatch, ADetails);
  ADetails.Attachments := TAtlasGitHubParse.FileAttachments(ADetails);
  // Eigene Stimme und Reaktionen (#2457) zuletzt: Fehlt dafür die Zeit, stehen wenigstens die Zahlen da.
  if ACall.Own then
  begin
    TAtlasGitHubReactions.Load(ACall, mWatch, ADetails);
  end;
end;

/// <summary>Interne ID des Issues AKey über GET; 0 mit AError.</summary>
function IssueId(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
  ATimeoutMs: Integer; out AError: TAtlasCiFetchError): Int64;
var
  mStatus: Integer;
  mText: string;
begin
  Result := 0;
  if not ATransport.Get(TAtlasGitHubApi.IssueApiUrl(ATarget, AKey), ATimeoutMs, mStatus, mText, AError) then
  begin
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasGitHubApi.ErrorOfStatus(mStatus);
    Exit;
  end;
  Result := TAtlasGitHubParse.ParseIssueId(mText);
  if Result = 0 then
  begin
    AError := TAtlasCiFetchError.Invalid;
  end;
end;

/// <summary>Zustand im Projektfeld statt als Label (#2134): nach issues.github.stateTarget, nur mit Zustand und nicht
/// beim Schließen als „nicht geplant“ oder „Duplikat“.</summary>
function UsesProject(const AChange: TAtlasTrackerWrite): Boolean;
begin
  Result := AChange.GitHub.ToProject and (Trim(AChange.State) <> '') and
    not (AChange.Close in [TAtlasTrackerClose.NotPlanned, TAtlasTrackerClose.Duplicate]);
end;

/// <summary>AChange ohne Label für den Zustand (der steht im Projekt); ein Erledigt-Zustand schließt weiter.</summary>
function WithoutStateLabel(const AChange: TAtlasTrackerWrite): TAtlasTrackerWrite;
begin
  Result := AChange;
  if (Result.Close = TAtlasTrackerClose.ByState) and TAtlasGitHubApi.ClosesIssue(Result.State) then
  begin
    Result.Close := TAtlasTrackerClose.Completed;
  end;
  Result.State := '';
end;

/// <summary>"node_id" des Issues aus seiner REST-Antwort (für GraphQL); '' ohne.</summary>
function NodeIdOf(const AText: string): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    if mValue is TJSONObject then
    begin
      Result := TJsonRead.Text(TJSONObject(mValue), 'node_id');
    end;
  finally
    mValue.Free;
  end;
end;

type
  /// <summary>Was ein PATCH außer der Änderung braucht: Issue, eigener Login, Original eines Duplikats und die
  /// gelesenen Labels und Zuständigen.</summary>
  TGitHubPatch = record
    Key: string;
    Me: string;
    DuplicateId: Int64;
    Labels: TArray<string>;
    Assignees: TArray<string>;
  end;

/// <summary>AAnswer auf den PATCH-Inhalt ABody zu APatch; ASent False = nicht gesendet. Was GitHub still übergeht, gilt
/// nicht als geschrieben (#4334).</summary>
function PatchResult(ASent: Boolean; const ABody: string; const APatch: TGitHubPatch;
  const AAnswer: TAtlasCiResponse): TAtlasTrackerWriteResult;
begin
  Result := TAtlasGitHubApi.WriteResult(ASent, AAnswer);
  if Result.Succeeded then
  begin
    Result := TAtlasGitHubParse.AssignmentTaken(ABody, APatch.Labels, APatch.Assignees, AAnswer);
  end;
end;

/// <summary>PATCH mit Labels, Zuständigen und Zustand; lehnt der Server „Duplikat“ ab (422, ältere
/// GitHub-Enterprise-Server), schließt er als „nicht geplant“ und schreibt AChange.DuplicateNote als Kommentar
/// (#2135, Ergebnis mit Fallback).</summary>
function SendPatch(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const ASend: IAtlasCiSend;
  const AChange: TAtlasTrackerWrite; const APatch: TGitHubPatch): TAtlasTrackerWriteResult;
var
  mBody, mUrl: string;
  mSent: Boolean;
  mResponse: TAtlasCiResponse;
begin
  Result := TAtlasTrackerWriteResult.Ok;
  mUrl := TAtlasGitHubApi.IssueApiUrl(ACall.Target, APatch.Key);
  mBody := TAtlasGitHubApi.PatchJson(APatch.Labels, APatch.Assignees, AChange, APatch.Me, APatch.DuplicateId);
  if mBody = '' then
  begin
    Exit;
  end;
  mSent := ASend.Send('PATCH', mUrl, mBody, TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs), mResponse);
  Result := PatchResult(mSent, mBody, APatch, mResponse);
  if (Result.Status <> cUnprocessable) or (AChange.Close <> TAtlasTrackerClose.Duplicate) then
  begin
    Exit;
  end;
  mBody := TAtlasGitHubApi.PatchJson(APatch.Labels, APatch.Assignees, AChange, APatch.Me, 0);
  mSent := ASend.Send('PATCH', mUrl, mBody, TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs), mResponse);
  Result := PatchResult(mSent, mBody, APatch, mResponse);
  if Result.Succeeded and (Trim(AChange.DuplicateNote) <> '') then
  begin
    Result := TAtlasGitHubApi.PostComment(ACall.Target, ASend, APatch.Key,
      AChange.DuplicateNote, TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs));
  end;
  Result.Fallback := Result.Succeeded;
end;

/// <summary>Labels, Zuständige und Zustand nach AChange; nichts, wenn sich nichts ändert. Mit Projektstatus (#2134)
/// geht der Zustand zuerst ins Projektfeld „Status“, vor dem Schließen.</summary>
function PatchAssignment(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const AKey: string;
  const AChange: TAtlasTrackerWrite; const AMe: string; ADuplicateId: Int64): TAtlasTrackerWriteResult;
var
  mSend: IAtlasCiSend;
  mText: string;
  mStatus: Integer;
  mPatch: TGitHubPatch;
  mChange: TAtlasTrackerWrite;
  mStep: TAtlasGitHubStatusStep;
begin
  Result := TAtlasGitHubReads.Text(TAtlasGitHubReads.InTime(ACall, AWatch),
    TAtlasGitHubApi.IssueApiUrl(ACall.Target, AKey), mText, mStatus);
  if not Result.Succeeded or not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit;
  end;
  mPatch.Key := AKey;
  mPatch.Me := AMe;
  mPatch.DuplicateId := ADuplicateId;
  if not TAtlasGitHubParse.ParseAssignment(mText, mPatch.Labels, mPatch.Assignees) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, mStatus, ''));
  end;
  mChange := AChange;
  mStep := Default(TAtlasGitHubStatusStep);
  if UsesProject(AChange) then
  begin
    mStep := TAtlasGitHubProjects.Run(ACall, AWatch, mSend, NodeIdOf(mText), AChange);
    if not mStep.Outcome.Succeeded then
    begin
      Result := mStep.Outcome;
      Result.Project := mStep.Status;
      Exit;
    end;
    if mStep.Handled then
    begin
      mChange := WithoutStateLabel(AChange);
    end;
  end;
  Result := SendPatch(ACall, AWatch, mSend, mChange, mPatch);
  Result.Project := mStep.Status;
end;

/// <summary>Interne ID des Originals eines Duplikats (#2135); vor jedem Schreiben, damit ein ungültiges, unbekanntes
/// oder dasselbe Issue nichts ändert.</summary>
function DuplicateIdOf(const ACall: TAtlasTrackerCall; const AKey, ADuplicateOf: string;
  out AId: Int64): TAtlasTrackerWriteResult;
var
  mError: TAtlasCiFetchError;
begin
  AId := 0;
  if (TAtlasGitHubApi.NumberOfKey(ADuplicateOf) = 0) or
    (TAtlasGitHubApi.NumberOfKey(ADuplicateOf) = TAtlasGitHubApi.NumberOfKey(AKey)) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, ''));
  end;
  AId := IssueId(ACall.Target, ACall.Transport, ADuplicateOf, ACall.TimeoutMs, mError);
  Result := TAtlasTrackerWriteResult.Ok;
  if AId = 0 then
  begin
    Result := TAtlasTrackerWriteResult.Failed(mError, 0, '');
  end;
end;

function TAtlasGitHubTracker.Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
var
  mWatch: TStopwatch;
  mSend: IAtlasCiSend;
  mCall: TAtlasTrackerCall;
  mUrl, mMe: string;
  mDuplicateId: Int64;
begin
  Result := TAtlasTrackerWriteResult.Ok;
  if not AChange.HasWork then
  begin
    Exit;
  end;
  mUrl := TAtlasGitHubApi.IssueApiUrl(ATarget, AKey);
  if (mUrl = '') or not Supports(ATransport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  mCall := TAtlasTrackerCall.Create(ATarget, ATransport, ATimeoutMs);
  mWatch := TStopwatch.StartNew;
  mMe := '';
  mDuplicateId := 0;
  // Duplikat (#2135): Original zuerst auflösen; ein ungültiges, unbekanntes oder dasselbe Issue schreibt nichts.
  if AChange.Close = TAtlasTrackerClose.Duplicate then
  begin
    Result := DuplicateIdOf(mCall, AKey, AChange.DuplicateOf, mDuplicateId);
  end;
  if Result.Succeeded and (AChange.Assign = TAtlasTrackerAssign.Me) then
  begin
    Result := TAtlasGitHubReads.Me(mCall, mMe);
  end;
  // Zuerst der Kommentar: Fehlen die Schreibrechte, ändert sich nichts am Issue.
  if Result.Succeeded and (Trim(AChange.Comment) <> '') then
  begin
    Result := TAtlasGitHubApi.PostComment(ATarget, mSend, AKey, AChange.Comment,
      TAtlasGitHubApi.Remaining(mWatch, ATimeoutMs));
  end;
  if Result.Succeeded and ((Trim(AChange.State) <> '') or (AChange.Assign <> TAtlasTrackerAssign.Keep) or
    AChange.Closes) then
  begin
    Result := PatchAssignment(mCall, mWatch, AKey, AChange, mMe, mDuplicateId);
    // Ein zweiter Versuch schriebe den Kommentar sonst doppelt (#2436).
    Result.CommentWritten := not Result.Succeeded and (Trim(AChange.Comment) <> '');
  end;
end;

function TAtlasGitHubTracker.Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
  out AValues: TArray<string>): TAtlasTrackerWriteResult;
var
  mUrl, mText, mField: string;
  mStatus: Integer;
  mError: TAtlasCiFetchError;
begin
  AValues := nil;
  Result := TAtlasTrackerWriteResult.Ok;
  // Projekte und Optionen ihres Statusfeldes (#2134) über GraphQL.
  if AKind in [TAtlasTrackerValueKind.Projects, TAtlasTrackerValueKind.ProjectStates] then
  begin
    Result := TAtlasGitHubProjects.Values(TAtlasTrackerCall.Create(ATarget, ATransport, ATimeoutMs), AField,
      AKind = TAtlasTrackerValueKind.ProjectStates, AValues);
  end;
  // GitHub kennt sonst keine Felder: Zustände sind Labels, zuständig sind Benutzer.
  if AKind in [TAtlasTrackerValueKind.StateFields, TAtlasTrackerValueKind.UserFields,
    TAtlasTrackerValueKind.VersionFields, TAtlasTrackerValueKind.Projects, TAtlasTrackerValueKind.ProjectStates] then
  begin
    Exit;
  end;
  mUrl := TAtlasGitHubApi.Base(ATarget);
  if (mUrl = '') or (ATarget.Project = '') or (ATransport = nil) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  if AKind = TAtlasTrackerValueKind.Users then
  begin
    mUrl := TAtlasGitHubApi.AssigneesUrl(ATarget);
    mField := 'login';
  end
  else
  begin
    mUrl := TAtlasGitHubApi.LabelsUrl(ATarget);
    mField := 'name';
  end;
  if not ATransport.Get(mUrl, ATimeoutMs, mStatus, mText, mError) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(mError, 0, ''));
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasGitHubApi.ErrorOfStatus(mStatus), mStatus,
      TAtlasGitHubApi.ErrorMessage(mText)));
  end;
  if not TAtlasGitHubParse.ParseNames(mText, mField, AValues) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, mStatus, '');
  end;
end;

function TAtlasGitHubTracker.Description(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; ATimeoutMs: Integer; out AText: string; out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mJson: string;
  mStatus: Integer;
begin
  AText := '';
  AError := TAtlasCiFetchError.None;
  Result := False;
  mUrl := TAtlasGitHubApi.IssueApiUrl(ATarget, AKey);
  if (mUrl = '') or (ATransport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  if not ATransport.Get(mUrl, ATimeoutMs, mStatus, mJson, AError) then
  begin
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasGitHubApi.ErrorOfStatus(mStatus);
    Exit;
  end;
  if not TAtlasGitHubParse.ParseBody(mJson, AText) or (Length(AText) > TAtlasTrackerDetails.cMaxDescription) then
  begin
    AText := '';
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  Result := True;
end;

function TAtlasGitHubTracker.UpdateDescription(const ATarget: TAtlasTrackerTarget;
  const ATransport: IAtlasCiTransport; const AKey, AText: string; ATimeoutMs: Integer;
  out AError: TAtlasCiFetchError): Boolean;
var
  mUrl: string;
  mResponse: TAtlasCiResponse;
  mSend: IAtlasCiSend;
begin
  AError := TAtlasCiFetchError.None;
  Result := False;
  mUrl := TAtlasGitHubApi.IssueApiUrl(ATarget, AKey);
  if (mUrl = '') or not Supports(ATransport, IAtlasCiSend, mSend) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  if Length(AText) > TAtlasTrackerDetails.cMaxDescription then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  if not mSend.Send('PATCH', mUrl, TAtlasGitHubApi.BodyJson(AText), ATimeoutMs, mResponse) then
  begin
    AError := mResponse.Error;
    Exit;
  end;
  if mResponse.Status <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasGitHubApi.ErrorOfStatus(mResponse.Status);
    Exit;
  end;
  Result := True;
end;

/// <summary>POST mit AStatus 200/201 als Erfolg.</summary>
function Posted(const APost: IAtlasCiSend; const AUrl, ABody: string; ATimeoutMs: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
var
  mResponse: TAtlasCiResponse;
begin
  Result := False;
  AError := TAtlasCiFetchError.None;
  if not APost.Send('POST', AUrl, ABody, ATimeoutMs, mResponse) then
  begin
    AText := '';
    AError := mResponse.Error;
    Exit;
  end;
  AText := mResponse.Text;
  if (mResponse.Status <> TAtlasHttpStatus.cOk) and (mResponse.Status <> TAtlasHttpStatus.cCreated) then
  begin
    AError := TAtlasGitHubApi.ErrorOfStatus(mResponse.Status);
    Exit;
  end;
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

function TAtlasGitHubTracker.CreateSubtask(const ACall: TAtlasTrackerCall; const AParentKey, ATitle,
  ADescription: string; out AKey: string; out AError: TAtlasCiFetchError): Boolean;
var
  mPost: IAtlasCiSend;
  mWatch: TStopwatch;
  mParent, mText: string;
  mId: Int64;
  mNumber: Integer;
  mValue: TJSONValue;
begin
  AKey := '';
  AError := TAtlasCiFetchError.NotConfigured;
  Result := False;
  mParent := TAtlasGitHubApi.IssueApiUrl(ACall.Target, AParentKey);
  if (mParent = '') or (ACall.Transport = nil) or not Supports(ACall.Transport, IAtlasCiSend, mPost) then
  begin
    Exit;
  end;
  if Trim(ATitle) = '' then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  if not Posted(mPost,
    TAtlasGitHubApi.Base(ACall.Target) + '/repos/' + TTextUris.PercentEncode(ACall.Target.Project) + '/issues',
    TAtlasGitHubApi.NewIssueBody(ATitle, ADescription), ACall.TimeoutMs, mText, AError) then
  begin
    Exit;
  end;
  mId := TAtlasGitHubParse.ParseIssueId(mText);
  mNumber := 0;
  mValue := TJSONObject.ParseJSONValue(mText);
  try
    if mValue is TJSONObject then
    begin
      mNumber := TAtlasGitHubJson.IntOf(TJSONObject(mValue), 'number');
    end;
  finally
    mValue.Free;
  end;
  if (mId = 0) or (mNumber = 0) then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  AKey := '#' + IntToStr(mNumber);
  Result := Posted(mPost, mParent + '/sub_issues', TAtlasGitHubApi.IdBody('sub_issue_id', mId),
    TAtlasGitHubApi.Remaining(mWatch, ACall.TimeoutMs),
    mText, AError);
end;

function TAtlasGitHubTracker.AddLink(const ACall: TAtlasTrackerCall; const AKey: string; AKind: TAtlasTrackerLinkKind;
  const AOtherKey: string; out AError: TAtlasCiFetchError): Boolean;
var
  mPost: IAtlasCiSend;
  mWatch: TStopwatch;
  mBlocked, mBlocker, mText: string;
  mId: Int64;
begin
  AError := TAtlasCiFetchError.NotConfigured;
  Result := False;
  if (ACall.Transport = nil) or not Supports(ACall.Transport, IAtlasCiSend, mPost) then
  begin
    Exit;
  end;
  // „hängt ab von“: AKey wird von AOtherKey blockiert; „blockiert“: umgekehrt.
  if AKind = TAtlasTrackerLinkKind.DependsOn then
  begin
    mBlocked := AKey;
    mBlocker := AOtherKey;
  end
  else if AKind = TAtlasTrackerLinkKind.Blocks then
  begin
    mBlocked := AOtherKey;
    mBlocker := AKey;
  end
  else
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  if (TAtlasGitHubApi.IssueApiUrl(ACall.Target, mBlocked) = '') or (TAtlasGitHubApi.IssueApiUrl(ACall.Target,
    mBlocker) = '') or
    (TAtlasGitHubApi.NumberOfKey(mBlocked) = TAtlasGitHubApi.NumberOfKey(mBlocker)) then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  mId := IssueId(ACall.Target, ACall.Transport, mBlocker, ACall.TimeoutMs, AError);
  if mId = 0 then
  begin
    Exit;
  end;
  Result := Posted(mPost, TAtlasGitHubApi.IssueApiUrl(ACall.Target, mBlocked) + '/dependencies/blocked_by',
    TAtlasGitHubApi.IdBody('issue_id', mId),
    TAtlasGitHubApi.Remaining(mWatch, ACall.TimeoutMs), mText, AError);
end;


function TAtlasGitHubTracker.LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
  out AError: TAtlasCiFetchError): Boolean;
var
  mBoards: IAtlasTrackerBoards;
begin
  mBoards := TAtlasGitHubBoards.Create;
  Result := mBoards.LoadBoard(ARequest, ASnapshot, AError);
end;

function TAtlasGitHubTracker.MoveCard(const AMove: TAtlasBoardMove;
  const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
var
  mBoards: IAtlasTrackerBoards;
begin
  mBoards := TAtlasGitHubBoards.Create;
  Result := mBoards.MoveCard(AMove, ASnapshot);
end;

function TAtlasGitHubTracker.Search(const ACall: TAtlasTrackerCall; const AText: string; AMax: Integer;
  out AIssues: TArray<TAtlasTrackerIssue>; out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mText: string;
  mStatus: Integer;
begin
  AIssues := nil;
  AError := TAtlasCiFetchError.None;
  Result := False;
  mUrl := TAtlasGitHubApi.TextSearchUrl(ACall.Target, AText, AMax);
  if not ACall.Target.Configured or (mUrl = '') or (ACall.Transport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  if not ACall.Transport.Get(mUrl, ACall.TimeoutMs, mStatus, mText, AError) then
  begin
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasGitHubApi.ErrorOfStatus(mStatus);
    Exit;
  end;
  if not TAtlasGitHubParse.ParseIssues(mText, ACall.Target.Server, AMax, AIssues) then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  Result := True;
end;

function TAtlasGitHubTracker.Lookup(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; ATimeoutMs: Integer; out AIssue: TAtlasTrackerIssue; out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mText: string;
  mStatus, mComments: Integer;
  mDetails: TAtlasTrackerDetails;
begin
  AIssue := TAtlasTrackerIssue.Empty;
  AError := TAtlasCiFetchError.None;
  Result := False;
  mUrl := TAtlasGitHubApi.IssueApiUrl(ATarget, AKey);
  if (mUrl = '') or (ATransport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  if not ATransport.Get(mUrl, ATimeoutMs, mStatus, mText, AError) then
  begin
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasGitHubApi.ErrorOfStatus(mStatus);
    Exit;
  end;
  if not TAtlasGitHubParse.ParseDetails(mText, ATarget.Server, mDetails, mComments) then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  AIssue := mDetails.Issue;
  Result := True;
end;

function TAtlasGitHubTracker.Users(const ACall: TAtlasTrackerCall; const AText: string; AMax: Integer;
  out AUsers: TArray<TAtlasTrackerUser>; out AError: TAtlasCiFetchError): Boolean;
var
  mUrl, mText: string;
  mStatus: Integer;
  mUsers: TArray<TAtlasTrackerUser>;
begin
  AUsers := nil;
  AError := TAtlasCiFetchError.None;
  Result := False;
  mUrl := TAtlasGitHubApi.AssigneesUrl(ACall.Target);
  if (mUrl = '') or (ACall.Transport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  if not ACall.Transport.Get(mUrl, ACall.TimeoutMs, mStatus, mText, AError) then
  begin
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasGitHubApi.ErrorOfStatus(mStatus);
    Exit;
  end;
  if not TAtlasGitHubParse.ParseUsers(mText, ACall.Target.Server, mUsers) then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  // GitHub filtert …/assignees nicht: der getippte Text entscheidet hier.
  AUsers := TAtlasTrackerUser.Filter(mUsers, AText, AMax);
  Result := True;
end;

/// <summary>Pull Request für den Reiter „Entwicklung“, ohne Seite und Ampel.</summary>
function DevelopmentPullOf(const APull: TAtlasGitHubPull): TAtlasTrackerPull;
begin
  Result := Default(TAtlasTrackerPull);
  Result.Number := APull.Number;
  Result.Title := TAtlasGitHubJson.Shorten(APull.Title, TAtlasTrackerIssue.cMaxTitle);
  Result.Branch := APull.Branch;
  Result.State := TAtlasGitHubParse.PullState(APull);
  Result.Updated := APull.Updated;
  Result.Checks := TAtlasTrackerChecks.Unknown;
end;

/// <summary>Verknüpfte Branches von AKey (#2138); leer ohne Schreibweg oder bei einem Fehler.</summary>
function LinkedBranchesOf(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const AKey: string): TArray<string>;
var
  mSend: IAtlasCiSend;
  mError: TAtlasCiFetchError;
begin
  Result := nil;
  if Supports(ACall.Transport, IAtlasCiSend, mSend) and not TAtlasGitHubLinkedBranches.Linked(
    TAtlasTrackerCall.Create(ACall.Target, ACall.Transport, TAtlasGitHubApi.Remaining(AWatch, ACall.TimeoutMs)), mSend,
    AKey, Result, mError) then
  begin
    Result := nil;
  end;
end;

function TAtlasGitHubTracker.Development(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; ATimeoutMs: Integer; out ADevelopment: TAtlasTrackerDevelopment;
  out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mCall: TAtlasTrackerCall;
  mUrl, mText: string;
  mNumber, mChecked: Integer;
  mPulls: TArray<TAtlasGitHubPull>;
  mGitHubPull: TAtlasGitHubPull;
  mPull: TAtlasTrackerPull;
begin
  ADevelopment := TAtlasTrackerDevelopment.Empty;
  AError := TAtlasCiFetchError.None;
  Result := False;
  mUrl := TAtlasGitHubApi.AllPullsUrl(ATarget);
  mNumber := TAtlasGitHubApi.NumberOfKey(AKey);
  if (mUrl = '') or (mNumber = 0) or (ATransport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  if not TAtlasGitHubApi.GetText(ATransport, mUrl, ATimeoutMs, mText, AError) then
  begin
    Exit;
  end;
  Result := TAtlasGitHubParse.ParsePulls(mText, mPulls);
  if not Result then
  begin
    AError := TAtlasCiFetchError.Invalid;
    Exit;
  end;
  mCall := TAtlasTrackerCall.Create(ATarget, ATransport, ATimeoutMs);
  mChecked := 0;
  for mGitHubPull in mPulls do
  begin
    if Length(ADevelopment.Pulls) >= TAtlasTrackerDevelopment.cMaxPulls then
    begin
      Break;
    end;
    if TAtlasGitHubParse.PullRefersTo(mGitHubPull, mNumber) then
    begin
      mPull := DevelopmentPullOf(mGitHubPull);
      mPull.Page := PullRequestPage(ATarget, mGitHubPull.Number);
      // Ampel in der restlichen Zeit, wie in der Liste: Check Runs, sonst der kombinierte Status.
      if TakeCheck(mCall, mWatch, mGitHubPull.Sha, mChecked) then
      begin
        mPull.Checks := ChecksOf(mCall, mWatch, mGitHubPull.Sha);
      end;
      ADevelopment.Pulls := ADevelopment.Pulls + [mPull];
    end;
  end;
  // Verknüpfte Branches (#2138) in der restlichen Zeit; ein Fehler dabei (z. B. Enterprise ohne die Abfrage) lässt
  // nur die Liste leer.
  ADevelopment.LinkedBranches := LinkedBranchesOf(mCall, mWatch, AKey);
end;

/// <summary>Benachrichtigungen seit APoll.Since, bedingt mit If-Modified-Since, wenn der Transport es kann;
/// übernimmt X-Poll-Interval in APoll.PollSeconds. False ohne Antwort.</summary>
function GetNotifications(const ACall: TAtlasTrackerCall; var APoll: TAtlasTrackerPoll;
  out AResponse: TAtlasCiResponse): Boolean;
var
  mConditional: IAtlasCiConditional;
  mUrl: string;
begin
  AResponse := Default(TAtlasCiResponse);
  mUrl := TAtlasGitHubApi.NotificationsUrl(ACall.Target, APoll.Since);
  if Supports(ACall.Transport, IAtlasCiConditional, mConditional) then
  begin
    Result := mConditional.GetConditional(mUrl, APoll.LastModified, ACall.TimeoutMs, AResponse);
  end
  else
  begin
    Result := ACall.Transport.Get(mUrl, ACall.TimeoutMs, AResponse.Status, AResponse.Text, AResponse.Error);
  end;
  if Result and (AResponse.PollSeconds > 0) then
  begin
    APoll.PollSeconds := AResponse.PollSeconds;
  end;
end;

/// <summary>Änderungen an einem Issue: neue Kommentare und Ereignisse; ohne erkennbare Einzelheit eine
/// allgemeine Änderung.</summary>
function ThreadChanges(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const ABase: string;
  const AThread: TAtlasGitHubThread; const APoll: TAtlasTrackerPoll): TArray<TAtlasTrackerChange>;
var
  mIssueUrl, mText: string;
  mThread: TAtlasGitHubThread;
  mMore: TArray<TAtlasTrackerChange>;
  mCommentsRead: Boolean;
begin
  Result := nil;
  mThread := AThread;
  mThread.Server := ACall.Target.Server;
  mIssueUrl := ABase + '/repos/' + TTextUris.PercentEncode(AThread.Repository) + '/issues/' +
    IntToStr(AThread.Number);
  mCommentsRead := TAtlasGitHubApi.GetInTime(ACall, AWatch, mIssueUrl + '/comments?since=' +
    TTextUris.PercentEncode(TAtlasGitHubApi.IsoTime(APoll.Since)) + '&per_page=' +
    IntToStr(TAtlasGitHubApi.cMaxPageSize), mText)
    and TAtlasGitHubParse.ParseCommentChanges(mText, mThread, APoll, mMore);
  if mCommentsRead then
  begin
    Result := Result + mMore;
  end;
  if TAtlasGitHubApi.GetInTime(ACall, AWatch, mIssueUrl + '/events?per_page=' + IntToStr(TAtlasGitHubApi.cMaxPageSize),
    mText) and TAtlasGitHubParse.ParseEventChanges(mText, mThread, APoll.Me, APoll.Since, mMore) then
  begin
    Result := Result + mMore;
  end;
  if TAtlasGitHubMentions.NeedsIssue(AThread) then
  begin
    if not TAtlasGitHubApi.GetInTime(ACall, AWatch, mIssueUrl, mText) then
    begin
      mText := '';
    end;
    Result := TAtlasGitHubMentions.Select(mText, mThread, APoll, Result, mCommentsRead);
  end
  // Nichts Erkennbares (z. B. ältere Ereignisse auf späteren Seiten): allgemeine Änderung.
  else if Length(Result) = 0 then
  begin
    Result := [TAtlasGitHubParse.ChangeOf(AThread, TAtlasTrackerChangeKind.Other, '', AThread.Updated)];
  end;
end;

/// <summary>Änderungen der Issues im Umfang, mit Einzelheiten höchstens cMaxChangedIssues; die übrigen melden sich
/// ohne (#4534), denn APoll.Latest steigt auf den jüngsten Stand aller (auch ein Kommentar, den GitHub später stempelt
/// als die Benachrichtigung, kommt nicht noch einmal).</summary>
function CollectChanges(const ACall: TAtlasTrackerCall; const AWatch: TStopwatch; const ABase: string;
  const AThreads: TArray<TAtlasGitHubThread>; var APoll: TAtlasTrackerPoll): TArray<TAtlasTrackerChange>;
var
  mThread: TAtlasGitHubThread;
  mChange: TAtlasTrackerChange;
  mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  for mThread in AThreads do
  begin
    if mThread.Updated > APoll.Latest then
    begin
      APoll.Latest := mThread.Updated;
    end;
    if not TAtlasGitHubParse.InScope(mThread.Reason, APoll.Scope) then
    begin
      Continue;
    end;
    Inc(mCount);
    if mCount <= TAtlasGitHubTracker.cMaxChangedIssues then
    begin
      Result := Result + ThreadChanges(ACall, AWatch, ABase, mThread, APoll);
    end
    else
    begin
      Result := Result + [TAtlasGitHubParse.ChangeOf(mThread, TAtlasTrackerChangeKind.Other, '', mThread.Updated)];
    end;
  end;
  for mChange in Result do
  begin
    if mChange.Time > APoll.Latest then
    begin
      APoll.Latest := mChange.Time;
    end;
  end;
end;

function TAtlasGitHubTracker.Changes(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  ATimeoutMs: Integer; var APoll: TAtlasTrackerPoll; out AChanges: TArray<TAtlasTrackerChange>;
  out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mCall: TAtlasTrackerCall;
  mBase: string;
  mThreads: TArray<TAtlasGitHubThread>;
  mResponse: TAtlasCiResponse;
begin
  AChanges := nil;
  AError := TAtlasCiFetchError.None;
  Result := False;
  mBase := TAtlasGitHubApi.Base(ATarget);
  if (mBase = '') or (ATransport = nil) then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit;
  end;
  mCall := TAtlasTrackerCall.Create(ATarget, ATransport, ATimeoutMs);
  mWatch := TStopwatch.StartNew;
  APoll.FailedStatus := 0;
  APoll.FailedMessage := '';
  APoll.NoteMissingLogin;
  if not GetNotifications(mCall, APoll, mResponse) then
  begin
    AError := mResponse.Error;
    APoll.FailedStatus := mResponse.Status;
  end
  else if mResponse.Status = TAtlasHttpStatus.cNotModified then
  begin
    // Unverändert seit der letzten Antwort.
    Result := True;
  end
  else if mResponse.Status <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasGitHubApi.ErrorOfStatus(mResponse.Status);
    APoll.FailedStatus := mResponse.Status;
  end
  else if not TAtlasGitHubParse.ParseNotifications(mResponse.Text, APoll.Since, mThreads) then
  begin
    // 200 ohne Liste: z. B. eine HTML-Seite (Anmeldung, Proxy) statt JSON.
    AError := TAtlasCiFetchError.Invalid;
    APoll.FailedStatus := mResponse.Status;
  end
  else
  begin
    if mResponse.LastModified <> '' then
    begin
      APoll.LastModified := mResponse.LastModified;
    end;
    Result := True;
    AChanges := CollectChanges(mCall, mWatch, mBase, mThreads, APoll);
  end;
end;

function TAtlasGitHubTracker.CanUpload: Boolean;
begin
  Result := False;
end;

function TAtlasGitHubTracker.Upload(const ATarget: TAtlasTrackerTarget; const ASend: IAtlasCiPost;
  const AKey: string; const AFiles: TAtlasAttachFiles; ATimeoutMs: Integer; out AError: TAtlasCiFetchError): Boolean;
begin
  // Die API von GitHub nimmt keine Dateien an; TAtlasAttachSender nimmt dann den Rückfall.
  AError := TAtlasCiFetchError.NotConfigured;
  Result := False;
end;

function TAtlasGitHubTracker.Comment(const ATarget: TAtlasTrackerTarget; const ASend: IAtlasCiPost;
  const ANote: TAtlasAttachNote; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
var
  mResponse: TAtlasCiResponse;
begin
  Result := TAtlasTrackerWriteResult.Ok;
  if TAtlasAttachSender.Post(ASend, TAtlasGitHubApi.CommentsUrl(ATarget, ANote.Key), 'application/json',
    TAtlasAttachComment.JsonBody('body', ANote.Markdown), ATimeoutMs, mResponse) then
  begin
    Exit;
  end;
  Result.Error := mResponse.Error;
  Result.Status := mResponse.Status;
  if mResponse.Status <> 0 then
  begin
    Result.Error := TAtlasGitHubApi.ErrorOfStatus(mResponse.Status);
  end;
end;

function TAtlasGitHubTracker.CommentText(const AComment: string; const AFiles: TAtlasAttachFiles): string;
begin
  Result := TAtlasAttachComment.WithTexts(AComment, AFiles, TAtlasAttachComment.cMaxTextsLength);
end;

function TAtlasGitHubTracker.SameRepository(const ATarget: TAtlasTrackerTarget; const AOriginUrl: string): Boolean;
begin
  Result := TAtlasGitHubLinkedBranches.SameRepository(ATarget, AOriginUrl);
end;

function TAtlasGitHubTracker.LinkBranch(const ACall: TAtlasTrackerCall; const AKey, ABranch,
  ABase: string): TAtlasTrackerBranchLink;
var
  mSend: IAtlasCiSend;
begin
  if not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerBranchLink.Failure(TAtlasCiFetchError.NotConfigured, ''));
  end;
  Result := TAtlasGitHubLinkedBranches.Link(ACall, mSend, AKey, ABranch, ABase);
end;

function TAtlasGitHubTracker.CommitPulls(const ACall: TAtlasTrackerCall; const ACommit: string;
  out APulls: TArray<TAtlasCommitPull>; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubCommitPulls.Fetch(ACall, ACommit, APulls, AError);
end;

function TAtlasGitHubTracker.CreatePull(const ACall: TAtlasTrackerCall; const AKey: string;
  const ASpec: TAtlasTrackerPullSpec): TAtlasTrackerPullResult;
var
  mSend: IAtlasCiSend;
begin
  if not Supports(ACall.Transport, IAtlasCiSend, mSend) then
  begin
    Exit(TAtlasTrackerPullResult.Failure(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
  Result := TAtlasGitHubPulls.Create(ACall, mSend, AKey, ASpec);
end;

function TAtlasGitHubTracker.OpenIssues(const ACall: TAtlasTrackerCall; AMax: Integer; AComments: Boolean;
  out AIssues: TArray<TAtlasIssueText>; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasGitHubOpenIssues.Load(ACall, AMax, AComments, AIssues, AError);
end;

end.
