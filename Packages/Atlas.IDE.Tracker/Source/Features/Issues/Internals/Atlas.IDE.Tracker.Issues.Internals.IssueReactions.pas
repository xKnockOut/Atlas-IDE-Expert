/// <summary>Stimmen und Reaktionen im Fenster „Atlas-Issue“: Steuerung zwischen Ansicht und Tracker.</summary>
/// <remarks>
/// Abstimmen und auf Kommentare reagieren (#2457): Steuerung zwischen IAtlasIssueReactionsView und
/// IAtlasTrackerReactions. Zahlen und Personen zeigt die Ansicht selbst aus den Details des Issues; hier steht, was
/// erlaubt ist und was ein Klick auslöst.
/// - Gesperrt ist alles, bis das Issue frisch gelesen ist (Loaded): Ein Stand aus dem Zwischenspeicher kennt weder neue
///   Reaktionen noch sicher die ID der eigenen.
/// - Ein Klick zeigt sofort den neuen Stand und schreibt im Hintergrund. Danach lädt das Issue neu, denn andere können
///   gleichzeitig abgestimmt haben. Bis dahin ruht das Ziel (Stimme bzw. eine Reaktion an einem Kommentar): Die ID
///   einer eben gesetzten Reaktion kennt erst das nächste Lesen.
/// - Abgelehnt: Genau dieses Ziel steht wieder wie vorher da, der Grund in der Fehlerzeile des Fensters. Kam keine
///   Antwort oder ist das Ziel beim Tracker nicht mehr da (404), ist offen, was dort gilt; dann lädt das Issue
///   zusätzlich neu, und der Grund steht danach noch einmal bereit (TakeNotice), weil das Laden die Fehlerzeile leert.
///   Enthält der gelesene Stand den Klick, kam er an, und der Grund entfällt.
/// - Ein laufender Klick gilt an jedem Stand, der inzwischen gezeigt wird, auch am neu gelesenen (WithClicks): Lädt das
///   Issue nach dem ersten von zwei Klicks neu, bleibt der zweite zu sehen.
/// - Das Ergebnis gehört seinem Issue. Beim Wechsel steht im Fenster das bisherige, bis das neue da ist, nach einem
///   Fehler beim Laden sogar länger. Deshalb nimmt Select laufende Klicks dort sofort zurück; ihr Ergebnis steht nur im
///   Protokoll. Der Zwischenspeicher bekommt den geschriebenen Stand trotzdem, damit das Issue beim nächsten Öffnen
///   nicht erst den alten zeigt.
/// - Die Zahl der Stimmen gilt auch für Listen außerhalb des Fensters: Hook Votes nennt die gelesene und die durch eine
///   geschriebene Stimme geänderte, auch wenn inzwischen ein anderes Issue gezeigt wird.
/// - issues.reactions aus oder ein Anbieter ohne Stimmen und Reaktionen: Beides fehlt im Fenster. Umgeschaltet am
///   offenen Fenster wirkt es mit Update. Aus fragt das Laden nicht nach der eigenen Stimme und den eigenen Reaktionen;
///   deshalb lädt das Issue nach dem Einschalten einmal neu.
/// - Reagieren braucht im Tracker dasselbe Recht wie Kommentieren (ReactLock, #2437). Fürs Abstimmen kennt Atlas
///   keines; lehnt der Tracker eine Stimme ab, steht das in der Fehlerzeile. Rechte und Autor des Issues kommen oft
///   erst später: Update zieht die Sperre nach.
/// - Alles Fremde (Fenster, Zugang, Hintergrund, Uhr) kommt über TAtlasIssueReactionsHooks. Nur im Hauptthread; in den
///   Hintergrund gehen nur fertige Interfaces und Werte.
/// - Protokoll anonym: nur das Ergebnis.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueReactions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Contract.ReactionsView,
  Atlas.IDE.Tracker.Issues.Internals.CommitPulls,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache,
  Atlas.IDE.Tracker.Issues.Internals.Reactions;

type
  /// <summary>Womit der Hintergrund schreibt.</summary>
  TAtlasIssueReactionsSource = record
    /// <summary>Anbieter; nil, wenn er keine Stimmen und Reaktionen kann.</summary>
    Reactions: IAtlasTrackerReactions;
    /// <summary>Zugang mit Token; nil ohne Token.</summary>
    Transport: IAtlasCiTransport;
  end;

  /// <summary>Anbieter und Zugang zum Tracker ATarget; läuft im Hauptthread, ohne Netz und ohne Dialog.</summary>
  TAtlasIssueReactionsConnect = reference to function(const ATarget: TAtlasTrackerTarget): TAtlasIssueReactionsSource;
  /// <summary>Grund, warum am Issue AKey niemand auf Kommentare reagieren darf, z. B. ein fehlendes Recht; '' = frei.
  /// </summary>
  TAtlasIssueReactionsLock = reference to function(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
  /// <summary>Eigener Anmeldename bei ATarget; '' unbekannt.</summary>
  TAtlasIssueReactionsMe = reference to function(const ATarget: TAtlasTrackerTarget): string;
  /// <summary>Das Issue AKey bei ATarget hat jetzt ACount Stimmen.</summary>
  TAtlasIssueVotesHook = reference to procedure(const ATarget: TAtlasTrackerTarget; const AKey: string;
    ACount: Integer);

  /// <summary>Was die Steuerung von außen braucht; alle gesetzt, wo nichts anderes steht.</summary>
  TAtlasIssueReactionsHooks = record
    /// <summary>Inhalt des Fensters „Atlas-Issue“; nil, solange es keinen gibt.</summary>
    View: TFunc<IAtlasIssueView>;
    /// <summary>Anbieter und Zugang; je Schreiben neu, damit ein eben eingetragenes Token zählt.</summary>
    Connect: TAtlasIssueReactionsConnect;
    /// <summary>Hintergrund, danach Hauptthread.</summary>
    Run: TAtlasCommitPullRun;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
    /// <summary>Grund, warum das Reagieren gesperrt ist; nil = nie.</summary>
    ReactLock: TAtlasIssueReactionsLock;
    /// <summary>Eigener Anmeldename für den sofort gezeigten Tooltip; nil = unbekannt.</summary>
    Me: TAtlasIssueReactionsMe;
    /// <summary>Zahl der Stimmen eines Issues gelesen bzw. durch eine eigene Stimme geändert, für Listen außerhalb des
    /// Fensters; nil = niemand fragt danach.</summary>
    Votes: TAtlasIssueVotesHook;
    /// <summary>Issue neu laden; meldet sich mit Select und danach Loaded bzw. Failed zurück.</summary>
    Reload: TProc<TAtlasIssueHistoryEntry>;
    /// <summary>Zwischenspeicher der Vorschau; gehört dem Aufrufer und lebt mindestens bis Stop.</summary>
    Cache: TAtlasTrackerIssueCache;
  end;

  /// <summary>Steuerung der Stimmen und Reaktionen. Rückrufe des Fensters und des Hintergrunds halten sie am Leben: Der
  /// Besitzer merkt sich eine Interface-Referenz und ruft Stop, statt sie freizugeben.</summary>
  TAtlasIdeIssueReactions = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze eines Schreibens in Millisekunden.</summary>
    cTimeoutMs = 10000;
  private type
    /// <summary>Hinweis zu einem Klick, von dem offen ist, ob er beim Tracker ankam.</summary>
    TNotice = record
      /// <summary>Klick.</summary>
      Change: TAtlasReactionChange;
      /// <summary>Warum es nicht geklappt hat.</summary>
      Text: string;
    end;
    /// <summary>Hinweise für den nächsten frisch geladenen Stand.</summary>
    TNoticeList = record
      /// <summary>Hinweise in der Folge der Klicks.</summary>
      Items: TArray<TNotice>;
      /// <summary>Hinweise vergessen, deren Klick in ADetails steht: Er kam an.</summary>
      procedure DropArrived(const ADetails: TAtlasTrackerDetails);
    end;
    /// <summary>Ein Schreiben: Auftrag und Ergebnis.</summary>
    TJob = record
      /// <summary>Issue, an dem geschrieben wird.</summary>
      Entry: TAtlasIssueHistoryEntry;
      /// <summary>Klick.</summary>
      Change: TAtlasReactionChange;
      /// <summary>Stand des Issues vor dem Klick.</summary>
      Before: TAtlasTrackerDetails;
      /// <summary>Eigener Name wie in People; '' unbekannt.</summary>
      Me: string;
      /// <summary>Anbieter.</summary>
      Reactions: IAtlasTrackerReactions;
      /// <summary>Tracker, Zugang, Zeitgrenze.</summary>
      Call: TAtlasTrackerCall;
      /// <summary>Der Hintergrund hat den Auftrag angenommen.</summary>
      Started: Boolean;
      /// <summary>Ergebnis; bis zur Antwort „kein Netz“, das also auch nach einer Ausnahme gilt.</summary>
      Outcome: TAtlasTrackerWriteResult;
      /// <summary>Im Hintergrund: beim Tracker schreiben.</summary>
      procedure Execute;
      /// <summary>Gescheitert, und der Stand beim Tracker ist offen: keine Antwort, obwohl die Anfrage hinausgegangen
      /// sein kann, oder das Ziel gibt es dort nicht mehr.</summary>
      function Unsure: Boolean;
      /// <summary>Warum es nicht geklappt hat, für die Fehlerzeile.</summary>
      function Problem: string;
    end;
    /// <summary>Ziel, das gerade ruht, mit seinem Klick.</summary>
    TResting = record
      /// <summary>Issue.</summary>
      Entry: TAtlasIssueHistoryEntry;
      /// <summary>Klick, der es beschäftigt.</summary>
      Change: TAtlasReactionChange;
      /// <summary>Eigener Name wie in People; '' unbekannt.</summary>
      Me: string;
      /// <summary>Das Schreiben ist zu Ende, das Ziel wartet nur noch auf das nächste Lesen.</summary>
      Written: Boolean;
      /// <summary>Gescheitert: Der Klick zählt nicht mehr, nur das Ziel ruht noch.</summary>
      Failed: Boolean;
    end;
    /// <summary>Alle Ziele, die gerade ruhen.</summary>
    TRestingList = record
      /// <summary>Ziele in der Folge der Klicks.</summary>
      Items: TArray<TResting>;
      /// <summary>Platz des Ziels von AChange am Issue AEntry in Items; -1, wenn es frei ist.</summary>
      function IndexOf(const AEntry: TAtlasIssueHistoryEntry; const AChange: TAtlasReactionChange): Integer;
      /// <summary>Ziele freigeben, die nur noch auf das Lesen warten. Auch die eines anderen Issues: Bis zu dessen
      /// nächstem Lesen ist dort ohnehin alles gesperrt.</summary>
      procedure DropWritten;
      /// <summary>ADetails des Issues AEntry mit seinen Klicks; ARunning: auch mit denen, die noch geschrieben werden.
      /// </summary>
      function Applied(const AEntry: TAtlasIssueHistoryEntry; const ADetails: TAtlasTrackerDetails;
        ARunning: Boolean): TAtlasTrackerDetails;
      /// <summary>Ziel von AJob freigeben bzw. bis zum nächsten Lesen ruhen lassen (AWaits). Gescheitert zählt sein
      /// Klick nicht mehr.</summary>
      procedure Finish(const AJob: TJob; AWaits: Boolean);
    end;
  private
    /// <summary>Fremdes; leer nach Stop.</summary>
    FHooks: TAtlasIssueReactionsHooks;
    /// <summary>Gezeigtes Issue.</summary>
    FEntry: TAtlasIssueHistoryEntry;
    /// <summary>Es wird eins gezeigt.</summary>
    FHasEntry: Boolean;
    /// <summary>Stand des gezeigten Issues ohne die Klicks seitdem.</summary>
    FShown: TAtlasTrackerDetails;
    /// <summary>FShown gilt: Vom gezeigten Issue ist ein Stand bekannt.</summary>
    FHasShown: Boolean;
    /// <summary>FShown mit den Klicks seitdem.</summary>
    FDetails: TAtlasTrackerDetails;
    /// <summary>Warum der Stand noch nicht zählt; '' = frisch gelesen.</summary>
    FReason: string;
    /// <summary>Es gibt einen Zugang mit Token.</summary>
    FHasAccess: Boolean;
    /// <summary>Es gibt Stimmen und Reaktionen: Einstellung an, und der Anbieter kann sie.</summary>
    FEnabled: Boolean;
    /// <summary>Reaktionen zur Auswahl.</summary>
    FNames: TArray<string>;
    /// <summary>Ziele, die gerade ruhen.</summary>
    FResting: TRestingList;
    /// <summary>Hinweise für den nächsten frisch geladenen Stand.</summary>
    FNotices: TNoticeList;
    /// <summary>Das laufende bzw. letzte Laden fragt nach der eigenen Stimme und den eigenen Reaktionen.</summary>
    FAsksOwn: Boolean;
    /// <summary>Angehalten: Es geschieht nichts mehr.</summary>
    FStopped: Boolean;
    /// <summary>Teilansicht im Fenster; nil ohne.</summary>
    function View: IAtlasIssueReactionsView;
    /// <summary>Wird AEntry gerade gezeigt?</summary>
    function Shows(const AEntry: TAtlasIssueHistoryEntry): Boolean;
    /// <summary>Warum am gezeigten Issue das Abstimmen bzw. mit AReacting das Reagieren nicht geht; '' = Klicks
    /// erlaubt.</summary>
    function LockReason(AReacting: Boolean): string;
    /// <summary>Regeln für die Ansicht.</summary>
    function Rules: TAtlasIssueReactionsRules;
    /// <summary>Regeln an AView geben; nil = nichts.</summary>
    procedure ShowRules(const AView: IAtlasIssueReactionsView);
    /// <summary>Stand des Ziels von AChange in der Ansicht nachreichen.</summary>
    procedure ShowTarget(const AChange: TAtlasReactionChange);
    /// <summary>AText in die Fehlerzeile des Fensters.</summary>
    procedure ShowNotice(const AText: string);
    /// <summary>Zugang zum gezeigten Issue; davon hängt ab, ob es Stimmen und Reaktionen gibt. Mit issues.reactions aus
    /// wird nicht gefragt.</summary>
    function Connect: TAtlasIssueReactionsSource;
    /// <summary>Laufende Klicks am bisherigen Issue in der Ansicht zurücknehmen; die Steuerung verlässt es.</summary>
    procedure TakeBackRunning;
    /// <summary>Wünsche der Ansicht; jeder hält die Steuerung am Leben.</summary>
    function ViewEvents: TAtlasIssueReactionsEvents;
    /// <summary>Geht AChange am gezeigten Issue gerade? Seit dem Zeigen gesperrt: Die Ansicht erfährt den Grund.
    /// </summary>
    function Allowed(const AChange: TAtlasReactionChange): Boolean;
    /// <summary>Klick AChange: prüfen, zeigen, schreiben.</summary>
    procedure Clicked(const AChange: TAtlasReactionChange);
    /// <summary>AChange am gezeigten Issue zeigen und über ASource im Hintergrund schreiben.</summary>
    procedure Send(const ASource: TAtlasIssueReactionsSource; const AChange: TAtlasReactionChange);
    /// <summary>Ergebnis von AJob, im Hauptthread.</summary>
    procedure Written(const AJob: TJob);
    /// <summary>Geschriebenen Stand von AJob in den Zwischenspeicher.</summary>
    procedure Remember(const AJob: TJob);
    /// <summary>AJob ist gescheitert: alter Stand seines Ziels, Grund in die Fehlerzeile.</summary>
    procedure TakeBack(const AJob: TJob);
  public
    /// <summary>Steuerung mit den Verbindungen AHooks.</summary>
    constructor Create(const AHooks: TAtlasIssueReactionsHooks);
    /// <summary>Neuen Inhalt AView des Fensters anbinden: Ereignisse und die geltenden Regeln.</summary>
    procedure Wire(AView: IAtlasIssueView);
    /// <summary>Issue AKey beim Tracker ATarget wird gezeigt; vor seinem Text rufen. Gesperrt, bis Loaded kommt;
    /// dasselbe Issue noch einmal („Aktualisieren“) bleibt frei, wenn es gelesen war.</summary>
    procedure Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>ADetails sind der frisch gelesene Stand des gezeigten Issues; rufen, bevor sie ins Fenster kommen, auch
    /// ohne Fenster.</summary>
    procedure Loaded(const ADetails: TAtlasTrackerDetails);
    /// <summary>ADetails des gezeigten Issues mit den Klicks, die noch nicht darin stehen. So kommt jeder Stand ins
    /// Fenster: nach Select der aus dem Zwischenspeicher, nach Loaded der gelesene.</summary>
    function WithClicks(const ADetails: TAtlasTrackerDetails): TAtlasTrackerDetails;
    /// <summary>Einstellungen, Token oder Rechte geändert bzw. der Autor des Issues ist jetzt bekannt: am offenen
    /// Fenster zeigen, was gilt. War issues.reactions beim Lesen aus und ist jetzt an, lädt das Issue neu.</summary>
    procedure Update;
    /// <summary>Das Issue ließ sich nicht laden: gesperrt mit AReason; '' = abgebrochen.</summary>
    procedure Failed(const AReason: string);
    /// <summary>Hinweis für die Fehlerzeile über dem frisch geladenen Stand ('' ohne); danach leer. Nach dem Zeigen
    /// rufen, denn das leert die Fehlerzeile.</summary>
    function TakeNotice: string;
    /// <summary>Anhalten: Verbindungen lösen; danach wirkungslos. Ein laufendes Schreiben geht still zu Ende.</summary>
    procedure Stop;
    /// <summary>issues.reactions an?</summary>
    class function Active: Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

/// <summary>Ergebnis eines Schreibens fürs Protokoll, ohne Kennung und Inhalt.</summary>
procedure LogWritten(const AOutcome: TAtlasTrackerWriteResult);
const
  cDone = 'Issue-Reaktionen: geschrieben'; // german-ok: Protokoll
  cNotDone = 'Issue-Reaktionen: nicht geschrieben (%s)'; // german-ok: Protokoll
begin
  if AOutcome.Succeeded then
  begin
    TAtlasGuard.Log(cDone);
  end
  else
  begin
    TAtlasGuard.Log(Format(cNotDone, [TAtlasCiBuild.ErrorKey(AOutcome.Error)]));
  end;
end;

/// <summary>Zahl der Stimmen aus ADetails des Issues AEntry an AHook melden, sofern der Tracker sie nennt.</summary>
procedure ReportVotes(const AHook: TAtlasIssueVotesHook; const AEntry: TAtlasIssueHistoryEntry;
  const ADetails: TAtlasTrackerDetails);
begin
  if ADetails.Votes.Known and Assigned(AHook) then
  begin
    AHook(AEntry.Target, AEntry.Key, ADetails.Votes.Count);
  end;
end;

{ TAtlasIdeIssueReactions.TNoticeList }

procedure TAtlasIdeIssueReactions.TNoticeList.DropArrived(const ADetails: TAtlasTrackerDetails);
var
  mIndex: Integer;
begin
  for mIndex := High(Items) downto 0 do
  begin
    if TAtlasReactions.Holds(ADetails, Items[mIndex].Change) then
    begin
      Delete(Items, mIndex, 1);
    end;
  end;
end;

{ TAtlasIdeIssueReactions.TJob }

procedure TAtlasIdeIssueReactions.TJob.Execute;
var
  mComment: TAtlasTrackerComment;
  mReaction: TAtlasTrackerReaction;
begin
  if Change.IsVote then
  begin
    Outcome := Reactions.Vote(Call, Entry.Key, Change.Adds);
  end
  else if TAtlasReactions.Find(Before, Change, mComment, mReaction) then
  begin
    Outcome := Reactions.React(Call, Entry.Key, mComment, mReaction, Change.Adds);
  end;
end;

function TAtlasIdeIssueReactions.TJob.Unsure: Boolean;
begin
  Result := Started and (Outcome.Error in [TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout,
    TAtlasCiFetchError.NotFound]);
end;

function TAtlasIdeIssueReactions.TJob.Problem: string;
const
  cTexts: array[Boolean] of TAtlasReactionMessageId = (TAtlasReactionMessageId.ReactFailed,
    TAtlasReactionMessageId.VoteFailed);
begin
  Result := TAtlasReactionMessages.Fmt(cTexts[Change.IsVote], [TAtlasWorkflowMessages.WriteError(Entry.Key, Outcome)]);
end;

{ TAtlasIdeIssueReactions.TRestingList }

function TAtlasIdeIssueReactions.TRestingList.IndexOf(const AEntry: TAtlasIssueHistoryEntry;
  const AChange: TAtlasReactionChange): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Items) do
  begin
    if Items[mIndex].Change.SameTarget(AChange) and Items[mIndex].Entry.SameAs(AEntry) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TAtlasIdeIssueReactions.TRestingList.DropWritten;
var
  mIndex: Integer;
begin
  for mIndex := High(Items) downto 0 do
  begin
    if Items[mIndex].Written then
    begin
      Delete(Items, mIndex, 1);
    end;
  end;
end;

function TAtlasIdeIssueReactions.TRestingList.Applied(const AEntry: TAtlasIssueHistoryEntry;
  const ADetails: TAtlasTrackerDetails; ARunning: Boolean): TAtlasTrackerDetails;
var
  mResting: TResting;
begin
  Result := ADetails;
  for mResting in Items do
  begin
    // Ein Stand, der den Klick schon enthält, bekommt ihn nicht noch einmal (Alters).
    if mResting.Entry.SameAs(AEntry) and not mResting.Failed and (mResting.Written or ARunning) and
      TAtlasReactions.Alters(Result, mResting.Change) then
    begin
      Result := TAtlasReactions.Changed(Result, mResting.Change, mResting.Me);
    end;
  end;
end;

procedure TAtlasIdeIssueReactions.TRestingList.Finish(const AJob: TJob; AWaits: Boolean);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AJob.Entry, AJob.Change);
  if mIndex < 0 then
  begin
    Exit;
  end;
  if AWaits then
  begin
    Items[mIndex].Written := True;
    Items[mIndex].Failed := not AJob.Outcome.Succeeded;
  end
  else
  begin
    Delete(Items, mIndex, 1);
  end;
end;

{ TAtlasIdeIssueReactions }

constructor TAtlasIdeIssueReactions.Create(const AHooks: TAtlasIssueReactionsHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FShown := TAtlasTrackerDetails.Empty;
  FDetails := FShown;
end;

class function TAtlasIdeIssueReactions.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesReactions;
end;

function TAtlasIdeIssueReactions.View: IAtlasIssueReactionsView;
var
  mView: IAtlasIssueView;
begin
  Result := nil;
  mView := FHooks.View();
  if mView <> nil then
  begin
    Result := mView.Parts.Reactions;
  end;
end;

function TAtlasIdeIssueReactions.Shows(const AEntry: TAtlasIssueHistoryEntry): Boolean;
begin
  Result := FHasEntry and FEntry.SameAs(AEntry);
end;

function TAtlasIdeIssueReactions.LockReason(AReacting: Boolean): string;
begin
  Result := FReason;
  if not FHasAccess then
  begin
    Result := TAtlasReactionMessages.Text(TAtlasReactionMessageId.NoToken);
  end;
  if AReacting and (Result = '') and FHasEntry and Assigned(FHooks.ReactLock) then
  begin
    Result := FHooks.ReactLock(FEntry.Target, FEntry.Key);
  end;
end;

function TAtlasIdeIssueReactions.Rules: TAtlasIssueReactionsRules;
begin
  Result := Default(TAtlasIssueReactionsRules);
  if FEnabled then
  begin
    Result.Shown := True;
    Result.VoteLock := LockReason(False);
    Result.ReactLock := LockReason(True);
    Result.Names := FNames;
  end;
end;

procedure TAtlasIdeIssueReactions.ShowRules(const AView: IAtlasIssueReactionsView);
begin
  if AView <> nil then
  begin
    AView.SetRules(Rules);
  end;
end;

procedure TAtlasIdeIssueReactions.ShowTarget(const AChange: TAtlasReactionChange);
var
  mView: IAtlasIssueReactionsView;
  mComment: TAtlasTrackerComment;
  mReaction: TAtlasTrackerReaction;
begin
  mView := View;
  if mView = nil then
  begin
    Exit;
  end;
  if AChange.IsVote then
  begin
    mView.ShowVotes(FDetails.Votes);
  end
  else if TAtlasReactions.Find(FDetails, AChange, mComment, mReaction) then
  begin
    mView.ShowReactions(AChange.CommentId, mComment.Reactions);
  end;
end;

procedure TAtlasIdeIssueReactions.ShowNotice(const AText: string);
var
  mView: IAtlasIssueView;
begin
  mView := FHooks.View();
  if mView <> nil then
  begin
    mView.ShowError(AText, TAtlasIssueFix.None);
  end;
end;

function TAtlasIdeIssueReactions.Connect: TAtlasIssueReactionsSource;
begin
  Result := Default(TAtlasIssueReactionsSource);
  if Active then
  begin
    Result := FHooks.Connect(FEntry.Target);
  end;
  FHasAccess := Result.Transport <> nil;
  FEnabled := Result.Reactions <> nil;
  FNames := nil;
  if FEnabled then
  begin
    FNames := Result.Reactions.ReactionNames;
  end;
end;

procedure TAtlasIdeIssueReactions.TakeBackRunning;
var
  mResting: TResting;
begin
  if not FHasShown then
  begin
    Exit;
  end;
  FDetails := FResting.Applied(FEntry, FShown, False);
  for mResting in FResting.Items do
  begin
    if mResting.Entry.SameAs(FEntry) and not mResting.Written then
    begin
      ShowTarget(mResting.Change);
    end;
  end;
end;

function TAtlasIdeIssueReactions.ViewEvents: TAtlasIssueReactionsEvents;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReactions;
begin
  mKeep := Self;
  mOwner := Self;
  Result := Default(TAtlasIssueReactionsEvents);
  Result.Vote :=
    procedure(AAdds: Boolean)
    begin
      if mKeep <> nil then
      begin
        mOwner.Clicked(TAtlasReactionChange.Vote(AAdds));
      end;
    end;
  Result.React :=
    procedure(ACommentId, AName: string; AAdds: Boolean)
    begin
      if mKeep <> nil then
      begin
        mOwner.Clicked(TAtlasReactionChange.Reaction(ACommentId, AName, AAdds));
      end;
    end;
end;

procedure TAtlasIdeIssueReactions.Wire(AView: IAtlasIssueView);
var
  mView: IAtlasIssueReactionsView;
begin
  if FStopped or (AView = nil) then
  begin
    Exit;
  end;
  mView := AView.Parts.Reactions;
  if mView <> nil then
  begin
    mView.Events := ViewEvents;
    ShowRules(mView);
  end;
end;

procedure TAtlasIdeIssueReactions.Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mEntry: TAtlasIssueHistoryEntry;
  mOther: Boolean;
begin
  if FStopped then
  begin
    Exit;
  end;
  mEntry := TAtlasIssueHistoryEntry.Create(ATarget, AKey);
  mOther := not Shows(mEntry);
  if mOther then
  begin
    TakeBackRunning;
    FShown := TAtlasTrackerDetails.Empty;
    FHasShown := False;
    FDetails := FShown;
    FNotices.Items := nil;
  end;
  FEntry := mEntry;
  FAsksOwn := Active;
  FHasEntry := True;
  if mOther or (FReason <> '') then
  begin
    FReason := TAtlasReactionMessages.Text(TAtlasReactionMessageId.Loading);
  end;
  Connect;
  ShowRules(View);
end;

procedure TAtlasIdeIssueReactions.Loaded(const ADetails: TAtlasTrackerDetails);
begin
  if FStopped or not FHasEntry then
  begin
    Exit;
  end;
  FResting.DropWritten;
  FNotices.DropArrived(ADetails);
  WithClicks(ADetails);
  FReason := '';
  Connect;
  ShowRules(View);
  if FEnabled then
  begin
    ReportVotes(FHooks.Votes, FEntry, ADetails);
  end;
end;

function TAtlasIdeIssueReactions.WithClicks(const ADetails: TAtlasTrackerDetails): TAtlasTrackerDetails;
begin
  Result := ADetails;
  if FStopped or not FHasEntry then
  begin
    Exit;
  end;
  FShown := ADetails;
  FHasShown := True;
  FDetails := FResting.Applied(FEntry, FShown, True);
  Result := FDetails;
end;

procedure TAtlasIdeIssueReactions.Update;
var
  mAsks: Boolean;
begin
  if FStopped or not FHasEntry then
  begin
    Exit;
  end;
  mAsks := Active and not FAsksOwn;
  if mAsks then
  begin
    FAsksOwn := True;
    FReason := TAtlasReactionMessages.Text(TAtlasReactionMessageId.Loading);
  end;
  Connect;
  ShowRules(View);
  if mAsks then
  begin
    FHooks.Reload(FEntry);
  end;
end;

procedure TAtlasIdeIssueReactions.Failed(const AReason: string);
begin
  if FStopped or not FHasEntry then
  begin
    Exit;
  end;
  FReason := AReason;
  if FReason = '' then
  begin
    FReason := TAtlasReactionMessages.Text(TAtlasReactionMessageId.NotLoaded);
  end;
  // Das Fenster nennt jetzt den Grund, warum das Laden gescheitert ist.
  FNotices.Items := nil;
  ShowRules(View);
end;

function TAtlasIdeIssueReactions.TakeNotice: string;
begin
  Result := '';
  if FNotices.Items <> nil then
  begin
    Result := FNotices.Items[High(FNotices.Items)].Text;
  end;
  FNotices.Items := nil;
end;

procedure TAtlasIdeIssueReactions.Stop;
begin
  FStopped := True;
  FHooks := Default(TAtlasIssueReactionsHooks);
end;

function TAtlasIdeIssueReactions.Allowed(const AChange: TAtlasReactionChange): Boolean;
begin
  Result := False;
  if FStopped or not FHasEntry then
  begin
    Exit;
  end;
  if LockReason(not AChange.IsVote) <> '' then
  begin
    ShowRules(View);
    Exit;
  end;
  // Ungesperrt steht im Fenster genau das Issue, dessen Stand FDetails ist.
  Result := (FResting.IndexOf(FEntry, AChange) < 0) and TAtlasReactions.Alters(FDetails, AChange);
end;

procedure TAtlasIdeIssueReactions.Clicked(const AChange: TAtlasReactionChange);
var
  mSource: TAtlasIssueReactionsSource;
begin
  if not Allowed(AChange) then
  begin
    Exit;
  end;
  mSource := Connect;
  if (mSource.Reactions <> nil) and (mSource.Transport <> nil) then
  begin
    Send(mSource, AChange);
    Exit;
  end;
  // Seit dem Lesen ist das Token weg, oder issues.reactions ist aus: Dann verschwindet beides ohne Hinweis.
  ShowRules(View);
  if FEnabled then
  begin
    ShowNotice(LockReason(not AChange.IsVote));
  end;
end;

procedure TAtlasIdeIssueReactions.Send(const ASource: TAtlasIssueReactionsSource; const AChange: TAtlasReactionChange);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueReactions;
  mJob: TJob;
  mResting: TResting;
begin
  mKeep := Self;
  mOwner := Self;
  mJob := Default(TJob);
  mJob.Entry := FEntry;
  mJob.Change := AChange;
  mJob.Before := FDetails;
  if Assigned(FHooks.Me) then
  begin
    // YouTrack nennt Personen mit dem Anzeigenamen: Der Anmeldename stünde dort wie eine zweite Person.
    mJob.Me := TAtlasReactions.PersonName(FDetails, FHooks.Me(FEntry.Target),
      SameText(FEntry.Target.Provider, TAtlasTrackerTarget.cGitHub));
  end;
  mJob.Reactions := ASource.Reactions;
  mJob.Call := TAtlasTrackerCall.Create(FEntry.Target, ASource.Transport, cTimeoutMs);
  mJob.Started := True;
  mJob.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  mResting := Default(TResting);
  mResting.Entry := FEntry;
  mResting.Change := AChange;
  mResting.Me := mJob.Me;
  FResting.Items := FResting.Items + [mResting];
  FDetails := FResting.Applied(FEntry, FShown, True);
  ShowTarget(AChange);
  if not FHooks.Run(
    procedure
    begin
      mJob.Execute;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Written(mJob);
      end;
    end) then
  begin
    mJob.Started := False;
    Written(mJob);
  end;
end;

procedure TAtlasIdeIssueReactions.Written(const AJob: TJob);
var
  mShown, mReads: Boolean;
begin
  if FStopped then
  begin
    Exit;
  end;
  LogWritten(AJob.Outcome);
  mShown := Shows(AJob.Entry);
  mReads := mShown and (AJob.Outcome.Succeeded or AJob.Unsure);
  FResting.Finish(AJob, mReads);
  if AJob.Outcome.Succeeded then
  begin
    // Vor dem Neuladen: Das zeigt zuerst den Stand aus dem Zwischenspeicher.
    Remember(AJob);
    if AJob.Change.IsVote then
    begin
      ReportVotes(FHooks.Votes, AJob.Entry, TAtlasReactions.Changed(AJob.Before, AJob.Change, AJob.Me));
    end;
  end
  else if mShown then
  begin
    TakeBack(AJob);
  end;
  if mReads then
  begin
    FHooks.Reload(AJob.Entry);
  end;
end;

procedure TAtlasIdeIssueReactions.Remember(const AJob: TJob);
var
  mDetails: TAtlasTrackerDetails;
begin
  // Auf dem Stand dort, nicht auf dem gezeigten: Er kann inzwischen neuer sein und zählt dann nichts doppelt.
  if FHooks.Cache.Get(AJob.Entry.Target, AJob.Entry.Key, FHooks.Now(), mDetails) then
  begin
    FHooks.Cache.Put(AJob.Entry.Target, TAtlasReactions.Changed(mDetails, AJob.Change, AJob.Me));
  end;
end;

procedure TAtlasIdeIssueReactions.TakeBack(const AJob: TJob);
var
  mNotice: TNotice;
begin
  if FHasShown then
  begin
    // Sein Klick zählt seit Finish nicht mehr.
    FDetails := FResting.Applied(FEntry, FShown, True);
    ShowTarget(AJob.Change);
  end;
  ShowNotice(AJob.Problem);
  if AJob.Unsure then
  begin
    mNotice.Change := AJob.Change;
    mNotice.Text := AJob.Problem;
    FNotices.Items := FNotices.Items + [mNotice];
  end;
end;

end.
