/// <summary>Tests zu Atlas.IDE.Tracker.Issues.Internals.IssueReactions (#2457): wann ein Klick erlaubt ist, was er
/// sofort zeigt
/// und was nach der Antwort des Trackers gilt.</summary>
/// <remarks>Was wartet (Schreiben, Laden), kann vom Wechsel des Issues, vom „Aktualisieren“ oder vom Ende des Moduls
/// überholt werden; die Reihenfolge bestimmt der Prüfstand.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueReactions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.IssueReactions.TestSupport;

type
  /// <summary>Regeln: was am gezeigten Issue erlaubt ist.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueReactionsRulesTests = class
  private
    /// <summary>Prüfstand ohne gewähltes Issue.</summary>
    FBench: TAtlasIssueReactionsBench;
    /// <summary>Regeln der Ansicht als „Sperre der Stimme/Sperre der Reaktion/Namen“; „nichts“, wenn beides fehlt.
    /// </summary>
    function Rules: string;
  public
    /// <summary>Legt den Prüfstand an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Prüfstand frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vor dem ersten Issue gibt es weder Stimmen noch Reaktionen.</summary>
    [Test]
    procedure NothingBeforeTheFirstIssue;
    /// <summary>Aus dem Zwischenspeicher gezeigt ist alles gesperrt, frisch gelesen frei.</summary>
    [Test]
    procedure LockedUntilRead;
    /// <summary>„Aktualisieren“ sperrt einen gelesenen Stand nicht, das nächste Issue schon.</summary>
    [Test]
    procedure RefreshKeepsTheClicks;
    /// <summary>Nicht geladen: gesperrt mit dem Grund, abgebrochen mit einem Hinweis; der nächste Versuch heißt wieder
    /// „Wird geladen“.</summary>
    [Test]
    procedure FailedIssueLocksWithTheReason;
    /// <summary>Ohne Token gesperrt, auch wenn der Stand gelesen ist.</summary>
    [Test]
    procedure LockedWithoutToken;
    /// <summary>Ein fehlendes Recht sperrt das Reagieren, nicht das Abstimmen.</summary>
    [Test]
    procedure MissingRightLocksReacting;
    /// <summary>Rechte erst nach dem Issue gelesen: Die Sperre folgt in beide Richtungen, ohne neu zu lesen.</summary>
    [Test]
    procedure LaterRightReachesTheWindow;
    /// <summary>Kann der Anbieter keine Stimmen und Reaktionen, fehlt beides.</summary>
    [Test]
    procedure MissingWithoutProvider;
    /// <summary>issues.reactions aus: Beides fehlt, und nach einem Zugang wird nicht gefragt.</summary>
    [Test]
    procedure MissingWithTheSettingOff;
    /// <summary>issues.reactions umgeschaltet, während das Issue offen ist: wirkt sofort in beide Richtungen, ohne neu
    /// zu lesen.</summary>
    [Test]
    procedure SwitchedSettingReachesTheWindow;
    /// <summary>issues.reactions war beim Lesen aus: Eigene Stimme und Reaktionen fehlen im Stand. Eingeschaltet lädt
    /// das Issue einmal neu und bleibt bis dahin gesperrt.</summary>
    [Test]
    procedure SettingOffWhileReadingReadsAgain;
    /// <summary>Token eingetragen bzw. gelöscht, während das Issue offen ist: Die Sperre folgt.</summary>
    [Test]
    procedure ChangedTokenReachesTheWindow;
    /// <summary>Geänderte Einstellungen ohne gewähltes Issue, beim Laden und nach dem Ende stören nicht.</summary>
    [Test]
    procedure ChangedSettingsUnlockNothingUnread;
    /// <summary>Ein neues Fenster bekommt die geltenden Regeln, bevor ein Issue darin steht.</summary>
    [Test]
    procedure NewWindowGetsTheRules;
  end;

  /// <summary>Klick: sofort zeigen, schreiben, neu lesen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueReactionsClickTests = class
  private
    /// <summary>Prüfstand mit dem gelesenen Issue ATL-1.</summary>
    FBench: TAtlasIssueReactionsBench;
  public
    /// <summary>Legt den Prüfstand an und lädt ATL-1.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Prüfstand frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Stimme zählt sofort; geschrieben wird danach, dann lädt das Issue neu.</summary>
    [Test]
    procedure VoteCountsAtOnce;
    /// <summary>Eine Reaktion erscheint sofort am Kommentar.</summary>
    [Test]
    procedure ReactionAppearsAtOnce;
    /// <summary>Zum Entfernen geht die ID der eigenen Reaktion mit.</summary>
    [Test]
    procedure RemovalSendsTheId;
    /// <summary>YouTrack zeigt Anzeigenamen: Ohne den eigenen steht niemand neu im Tooltip, schon gar nicht der
    /// Anmeldename (#4333).</summary>
    [Test]
    procedure LoginIsNoPersonInYouTrack;
    /// <summary>Abgelehnt: alter Stand, die Meldung des Trackers steht in der Fehlerzeile, nichts lädt neu.</summary>
    [Test]
    procedure RejectedVoteIsTakenBack;
    /// <summary>Zurück geht nur das abgelehnte Ziel; eine andere Reaktion am selben Kommentar bleibt.</summary>
    [Test]
    procedure RejectionLeavesTheOtherTargets;
    /// <summary>Während geschrieben wird, ruht dasselbe Ziel; andere gehen.</summary>
    [Test]
    procedure SameTargetRests;
    /// <summary>Eine gesetzte Reaktion ruht, bis neu gelesen ist: Vorher kennt niemand ihre ID.</summary>
    [Test]
    procedure WrittenTargetWaitsForTheNextRead;
    /// <summary>Klicks, die nichts ändern oder nicht erlaubt sind, schreiben nichts.</summary>
    [Test]
    procedure ForbiddenClicksDoNothing;
    /// <summary>Gesperrt seit dem Zeigen: Der Klick prüft noch einmal und nennt den Grund.</summary>
    [Test]
    procedure ClickChecksTheLockAgain;
    /// <summary>Das Token ist seit dem Lesen weg: nichts wird geschrieben, der Grund steht da.</summary>
    [Test]
    procedure ClickWithoutTokenLocks;
    /// <summary>issues.reactions seit dem Lesen aus: nichts wird geschrieben, beides verschwindet.</summary>
    [Test]
    procedure ClickAfterSwitchingOffHides;
    /// <summary>Listen erfahren die gelesene und die durch die eigene Stimme geänderte Zahl, auch wenn inzwischen ein
    /// anderes Issue im Fenster steht; eine Reaktion oder ein abgelehnter Klick ändert keine.</summary>
    [Test]
    procedure WrittenVoteReachesTheLists;
    /// <summary>Ohne Stimmen vom Tracker und mit issues.reactions aus erfahren Listen nichts.</summary>
    [Test]
    procedure UnknownVotesReachNoList;
    /// <summary>Der Hintergrund nimmt nichts an: alter Stand mit Grund, nichts lädt neu.</summary>
    [Test]
    procedure RefusedBackgroundIsTakenBack;
    /// <summary>Netzfehler oder Ausnahme: alter Stand, und das Neulesen klärt, was beim Tracker ankam. Der Hinweis
    /// steht danach noch einmal zur Verfügung.</summary>
    [TestCase('kein Netz', 'False')]
    [TestCase('Ausnahme', 'True')]
    procedure UnsureWriteReadsAgain(ARaises: Boolean);
    /// <summary>Keine Antwort, aber die Stimme kam an: Der neu gelesene Stand enthält sie, der Hinweis entfällt.
    /// </summary>
    [Test]
    procedure ArrivedVoteDropsTheNotice;
    /// <summary>Zwei Klicks ohne Antwort, nur einer kam an: Der Hinweis zum anderen bleibt.</summary>
    [Test]
    procedure MissingClickKeepsItsNotice;
    /// <summary>Nicht mehr da (404): Ist die Reaktion weg, entfällt der Hinweis; fehlt der ganze Kommentar, bleibt er.
    /// </summary>
    [TestCase('Reaktion weg', 'False')]
    [TestCase('Kommentar weg', 'True')]
    procedure MissingTargetNotice(AComment: Boolean);
    /// <summary>Ziel beim Tracker nicht mehr da (404, z. B. Reaktion im Browser entfernt): alter Stand, und das
    /// Neulesen
    /// zeigt, was gilt.</summary>
    [Test]
    procedure MissingTargetReadsAgain;
    /// <summary>Der Hinweis zum Netzfehler verfällt mit dem nächsten Issue und mit einem Fehler beim Laden.</summary>
    [TestCase('anderes Issue', 'True')]
    [TestCase('nicht geladen', 'False')]
    procedure PendingNoticeExpires(AOther: Boolean);
    /// <summary>Der geschriebene Stand steht im Zwischenspeicher, bevor neu geladen wird; ein abgelehnter nicht.
    /// </summary>
    [Test]
    procedure WrittenChangeReachesTheCache;
  end;

  /// <summary>Was ein Schreiben überholen kann: neues Lesen, anderes Issue, neues Fenster, Ende.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueReactionsRaceTests = class
  private
    /// <summary>Prüfstand mit dem gelesenen Issue ATL-1.</summary>
    FBench: TAtlasIssueReactionsBench;
  public
    /// <summary>Legt den Prüfstand an und lädt ATL-1.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Prüfstand frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Während des Schreibens neu gelesen: Dieser Stand gilt mit dem Klick, nach einer Ablehnung ohne ihn.
    /// Geschrieben lädt trotzdem noch einmal.</summary>
    [TestCase('geschrieben', 'True')]
    [TestCase('abgelehnt', 'False')]
    procedure FreshStateWins(ASucceeds: Boolean);
    /// <summary>Nach dem ersten von zwei Klicks lädt das Issue neu, während der zweite noch schreibt: Er bleibt zu
    /// sehen, bis der Tracker geantwortet hat.</summary>
    [Test]
    procedure RunningClickSurvivesTheReload;
    /// <summary>Ein Stand, der den Klick schon enthält, bekommt ihn nicht noch einmal.</summary>
    [Test]
    procedure ReadClickIsNotAppliedTwice;
    /// <summary>Eine gelesene Stimme zählt im Zwischenspeicher nicht doppelt.</summary>
    [Test]
    procedure FreshVoteIsNotCountedTwice;
    /// <summary>Anderes Issue gewählt: Im Fenster steht das bisherige, bis das neue da ist, deshalb gleich ohne den
    /// laufenden Klick. Das Ergebnis ändert am neuen nichts, meldet nichts und lädt nichts neu.</summary>
    [TestCase('geschrieben', 'True')]
    [TestCase('abgelehnt', 'False')]
    procedure AnotherIssueIsLeftAlone(ASucceeds: Boolean);
    /// <summary>Beim Wechsel gehen nur laufende Klicks zurück; ein geschriebener bleibt im Fenster stehen.</summary>
    [Test]
    procedure WrittenClickStaysWhenLeaving;
    /// <summary>Was an einem Issue geschrieben wird, sperrt am nächsten nichts.</summary>
    [Test]
    procedure NextIssueIsNotBlocked;
    /// <summary>Zurück beim ersten Issue, während noch geschrieben wird: Das Ziel ruht, danach lädt es neu.</summary>
    [Test]
    procedure ReturningFindsTheWrite;
    /// <summary>Zurück beim ersten Issue, das noch liest, wenn die Ablehnung kommt: Ohne gezeigten Stand ist nichts
    /// zurückzunehmen, der Grund steht da.</summary>
    [Test]
    procedure RejectionAfterReturningChangesNothing;
    /// <summary>Dasselbe, wenn schon der Stand aus dem Zwischenspeicher mit dem Klick zu sehen ist: Er geht zurück.
    /// </summary>
    [Test]
    procedure RejectionAfterReturningCorrectsTheCachedState;
    /// <summary>Ohne Fenster läuft das Schreiben zu Ende, ein neues Fenster stört nicht.</summary>
    [Test]
    procedure WindowMayGoAndCome;
    /// <summary>Nach Stop zeigt, schreibt und lädt die Steuerung nichts mehr.</summary>
    [Test]
    procedure NothingAfterStop;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.CiBuild.Contract;

const
  /// <summary>Antwort des Trackers: gibt es nicht.</summary>
  cNotFound = 404;
  /// <summary>HTTP-Status einer Ablehnung.</summary>
  cForbidden = 403;
  /// <summary>Grund, solange noch gelesen wird.</summary>
  cLoading = 'Wird geladen …';
  /// <summary>Grund ohne Token.</summary>
  cNoToken = 'Für diesen Tracker ist kein Token hinterlegt.';

/// <summary>Ablehnung durch den Tracker mit seiner Meldung.</summary>
function Rejected: TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, cForbidden, 'Nein');
end;

{ TAtlasIssueReactionsRulesTests }

procedure TAtlasIssueReactionsRulesTests.Setup;
begin
  FBench := TAtlasIssueReactionsBench.Create;
end;

procedure TAtlasIssueReactionsRulesTests.TearDown;
begin
  FreeAndNil(FBench);
end;

function TAtlasIssueReactionsRulesTests.Rules: string;
begin
  Result := 'nichts';
  if FBench.View.Rules.Shown then
  begin
    Result := FBench.View.Rules.VoteLock + '/' + FBench.View.Rules.ReactLock + '/' +
      string.Join(',', FBench.View.Rules.Names);
  end;
end;

procedure TAtlasIssueReactionsRulesTests.NothingBeforeTheFirstIssue;
begin
  Assert.AreEqual('nichts', Rules);
  Assert.AreEqual(0, FBench.Connects);
  FBench.ClickVote(True);
  FBench.ClickReaction('4-1', '+1', True);
  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueReactionsRulesTests.LockedUntilRead;
begin
  FBench.Select('ATL-1');
  Assert.AreEqual(cLoading + '/' + cLoading + '/+1,eyes,rocket', Rules);
  FBench.ClickVote(True);
  Assert.AreEqual(0, FBench.Pending, 'gesperrt');
  FBench.Show('ATL-1');
  Assert.AreEqual('//+1,eyes,rocket', Rules);
end;

procedure TAtlasIssueReactionsRulesTests.RefreshKeepsTheClicks;
begin
  FBench.Show('ATL-1');
  FBench.Select('atl-1');
  Assert.AreEqual('//+1,eyes,rocket', Rules);
  FBench.Select('ATL-2');
  Assert.AreEqual(cLoading + '/' + cLoading + '/+1,eyes,rocket', Rules);
end;

procedure TAtlasIssueReactionsRulesTests.FailedIssueLocksWithTheReason;
begin
  FBench.Show('ATL-1');
  FBench.Reactions.Failed('Tracker nicht erreichbar.');
  Assert.AreEqual('Tracker nicht erreichbar./Tracker nicht erreichbar./+1,eyes,rocket', Rules);
  FBench.ClickVote(True);
  Assert.AreEqual(0, FBench.Pending, 'gesperrt');
  FBench.Select('ATL-1');
  Assert.AreEqual(cLoading, FBench.View.Rules.VoteLock);
  FBench.Reactions.Failed('');
  Assert.AreEqual('Nicht geladen; „Aktualisieren“ lädt das Issue.', FBench.View.Rules.VoteLock);
end;

procedure TAtlasIssueReactionsRulesTests.LockedWithoutToken;
begin
  FBench.WithToken := False;
  FBench.Select('ATL-1');
  Assert.AreEqual(cNoToken, FBench.View.Rules.VoteLock);
  FBench.Show('ATL-1');
  Assert.AreEqual(cNoToken + '/' + cNoToken + '/+1,eyes,rocket', Rules);
end;

procedure TAtlasIssueReactionsRulesTests.MissingRightLocksReacting;
begin
  FBench.Lock := 'Nur lesend';
  FBench.Show('ATL-1');
  Assert.AreEqual('/Nur lesend/+1,eyes,rocket', Rules);
  FBench.ClickReaction('4-1', '+1', True);
  Assert.AreEqual(0, FBench.Pending);
  FBench.ClickVote(True);
  Assert.AreEqual(1, FBench.Pending);
end;

procedure TAtlasIssueReactionsRulesTests.LaterRightReachesTheWindow;
begin
  FBench.Show('ATL-1');
  FBench.Lock := 'Nur lesend';
  FBench.Reactions.Update;
  Assert.AreEqual('/Nur lesend/+1,eyes,rocket', Rules, 'gelesen');
  FBench.Lock := '';
  FBench.Reactions.Update;
  Assert.AreEqual('//+1,eyes,rocket', Rules, 'wieder frei');
end;

procedure TAtlasIssueReactionsRulesTests.MissingWithoutProvider;
begin
  FBench.WithReactions := False;
  FBench.Show('ATL-1');
  Assert.AreEqual('nichts', Rules);
  FBench.WithReactions := True;
  FBench.Show('ATL-2');
  Assert.AreEqual('//+1,eyes,rocket', Rules);
end;

procedure TAtlasIssueReactionsRulesTests.MissingWithTheSettingOff;
begin
  FBench.UseSetting(False);
  FBench.Show('ATL-1');
  Assert.AreEqual('nichts', Rules);
  Assert.AreEqual(0, FBench.Connects, 'kein Zugang gelesen');
  FBench.ClickVote(True);
  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueReactionsRulesTests.SwitchedSettingReachesTheWindow;
begin
  FBench.Show('ATL-1');
  FBench.UseSetting(False);
  FBench.Reactions.Update;
  Assert.AreEqual('nichts', Rules, 'aus');
  FBench.UseSetting(True);
  FBench.Reactions.Update;
  Assert.AreEqual('//+1,eyes,rocket', Rules, 'wieder an');
  Assert.AreEqual('', FBench.Reloads);
end;

procedure TAtlasIssueReactionsRulesTests.SettingOffWhileReadingReadsAgain;
begin
  FBench.UseSetting(False);
  FBench.Show('ATL-2');
  FBench.Reactions.Update;
  Assert.AreEqual('', FBench.Reloads, 'noch aus');
  FBench.UseSetting(True);
  FBench.Reactions.Update;
  Assert.AreEqual('ATL-2|', FBench.Reloads);
  Assert.AreEqual(cLoading + '/' + cLoading + '/+1,eyes,rocket', Rules);
  FBench.Reactions.Update;
  Assert.AreEqual('ATL-2|', FBench.Reloads, 'nur einmal');
  FBench.Show('ATL-2');
  FBench.Reactions.Update;
  Assert.AreEqual('ATL-2|', FBench.Reloads, 'gelesen');
  FBench.ClickVote(True);
  Assert.AreEqual(1, FBench.Pending);
end;

procedure TAtlasIssueReactionsRulesTests.ChangedTokenReachesTheWindow;
begin
  FBench.WithToken := False;
  FBench.Show('ATL-1');
  FBench.WithToken := True;
  FBench.Reactions.Update;
  Assert.AreEqual('//+1,eyes,rocket', Rules);
  FBench.WithToken := False;
  FBench.Reactions.Update;
  Assert.AreEqual(cNoToken + '/' + cNoToken + '/+1,eyes,rocket', Rules);
end;

procedure TAtlasIssueReactionsRulesTests.ChangedSettingsUnlockNothingUnread;
begin
  FBench.Reactions.Update;
  Assert.AreEqual('nichts', Rules, 'kein Issue');
  Assert.AreEqual(0, FBench.Connects);
  FBench.Select('ATL-1');
  FBench.Reactions.Update;
  Assert.AreEqual(cLoading, FBench.View.Rules.VoteLock);
  FBench.Reactions.Failed('Tracker nicht erreichbar.');
  FBench.Reactions.Update;
  Assert.AreEqual('Tracker nicht erreichbar.', FBench.View.Rules.VoteLock);
  FBench.Reactions.Stop;
  FBench.Reactions.Update;
end;

procedure TAtlasIssueReactionsRulesTests.NewWindowGetsTheRules;
begin
  FBench.Show('ATL-1');
  FBench.NewWindow;
  Assert.AreEqual('//+1,eyes,rocket', Rules);
  FBench.ClickVote(True);
  Assert.AreEqual('7*|', FBench.View.Shown);
end;

{ TAtlasIssueReactionsClickTests }

procedure TAtlasIssueReactionsClickTests.Setup;
begin
  FBench := TAtlasIssueReactionsBench.Create;
  FBench.Show('ATL-1');
end;

procedure TAtlasIssueReactionsClickTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TAtlasIssueReactionsClickTests.VoteCountsAtOnce;
begin
  FBench.ClickVote(True);
  Assert.AreEqual('7*|', FBench.View.Shown);
  Assert.AreEqual('', FBench.Tracker.Calls, 'noch nichts geschrieben');
  FBench.RunAll;
  Assert.AreEqual('stimmen ATL-1|', FBench.Tracker.Calls);
  Assert.AreEqual('ATL-1|', FBench.Reloads);
  Assert.AreEqual('7*|', FBench.View.Shown);
  Assert.AreEqual('', FBench.Notice);
  Assert.AreEqual('', FBench.Reactions.TakeNotice);
end;

procedure TAtlasIssueReactionsClickTests.ReactionAppearsAtOnce;
begin
  FBench.ClickReaction('4-2', 'rocket', True);
  Assert.AreEqual('4-2:rocket=1*|', FBench.View.Shown);
  FBench.RunAll;
  Assert.AreEqual('setzen ATL-1 4-2 rocket|', FBench.Tracker.Calls);
  Assert.AreEqual('ATL-1|', FBench.Reloads);
end;

procedure TAtlasIssueReactionsClickTests.RemovalSendsTheId;
begin
  FBench.ClickReaction('4-1', 'eyes', False);
  Assert.AreEqual('4-1:+1=1|', FBench.View.Shown);
  FBench.RunAll;
  Assert.AreEqual('entfernen ATL-1 4-1 eyes 7-3|', FBench.Tracker.Calls);
end;

procedure TAtlasIssueReactionsClickTests.LoginIsNoPersonInYouTrack;
var
  mDetails: TAtlasTrackerDetails;
  mReaction: TAtlasTrackerReaction;
  mPeople: string;
begin
  FBench.ClickReaction('4-2', 'rocket', True);
  FBench.RunAll;
  Assert.IsTrue(FBench.Cache.Get(FBench.Target, 'ATL-1', EncodeDate(2026, 12, 22), mDetails));
  mPeople := 'keine Reaktion';
  for mReaction in mDetails.Comments[1].Reactions do
  begin
    mPeople := mReaction.Name + ':' + string.Join(',', mReaction.People);
  end;
  Assert.AreEqual('rocket:', mPeople);
end;

procedure TAtlasIssueReactionsClickTests.RejectedVoteIsTakenBack;
begin
  FBench.Tracker.Outcome := Rejected;
  FBench.ClickVote(True);
  FBench.RunAll;
  Assert.AreEqual('7*|6|', FBench.View.Shown);
  Assert.AreEqual('Stimme nicht gespeichert. Keine Schreibrechte für ATL-1 (403). Antwort des Trackers: Nein',
    FBench.Notice);
  Assert.AreEqual('', FBench.Reloads);
  Assert.AreEqual('', FBench.Reactions.TakeNotice, 'nichts lädt neu');
  FBench.ClickVote(True);
  Assert.AreEqual(1, FBench.Pending, 'noch einmal versuchen');
end;

procedure TAtlasIssueReactionsClickTests.RejectionLeavesTheOtherTargets;
begin
  FBench.Tracker.Outcome := Rejected;
  FBench.ClickReaction('4-1', 'eyes', False);
  FBench.ClickReaction('4-1', '+1', True);
  Assert.AreEqual('4-1:+1=1|4-1:+1=2*|', FBench.View.Shown);
  FBench.RunAt(0);
  Assert.AreEqual('4-1:+1=1|4-1:+1=2*|4-1:+1=2*,eyes=1*|', FBench.View.Shown);
  Assert.AreEqual('Reaktion nicht gespeichert. Keine Schreibrechte für ATL-1 (403). Antwort des Trackers: Nein',
    FBench.Notice);
  FBench.ClickReaction('4-1', 'eyes', False);
  FBench.RunAt(1);
  Assert.AreEqual('entfernen ATL-1 4-1 eyes 7-3|entfernen ATL-1 4-1 eyes 7-3|', FBench.Tracker.Calls,
    'die ID ist wieder da');
end;

procedure TAtlasIssueReactionsClickTests.SameTargetRests;
begin
  FBench.ClickVote(True);
  FBench.ClickVote(False);
  FBench.ClickReaction('4-1', '+1', True);
  FBench.ClickReaction('4-1', '+1', False);
  Assert.AreEqual(2, FBench.Pending);
  FBench.ClickReaction('4-2', '+1', True);
  Assert.AreEqual(3, FBench.Pending, 'anderer Kommentar');
  Assert.AreEqual('7*|4-1:+1=2*,eyes=1*|4-2:+1=1*|', FBench.View.Shown);
end;

procedure TAtlasIssueReactionsClickTests.WrittenTargetWaitsForTheNextRead;
begin
  FBench.ClickReaction('4-2', '+1', True);
  FBench.RunAll;
  FBench.ClickReaction('4-2', '+1', False);
  Assert.AreEqual(0, FBench.Pending, 'ID noch unbekannt');
  // Der Tracker liefert die gesetzte Reaktion mit ihrer ID.
  FBench.Details.Comments := Copy(FBench.Details.Comments);
  SetLength(FBench.Details.Comments[1].Reactions, 1);
  FBench.Details.Comments[1].Reactions[0].Name := '+1';
  FBench.Details.Comments[1].Reactions[0].Count := 1;
  FBench.Details.Comments[1].Reactions[0].Own := True;
  FBench.Details.Comments[1].Reactions[0].OwnId := '7-9';
  FBench.Show('ATL-1');
  FBench.ClickReaction('4-2', '+1', False);
  FBench.RunAll;
  Assert.AreEqual('setzen ATL-1 4-2 +1|entfernen ATL-1 4-2 +1 7-9|', FBench.Tracker.Calls);
end;

procedure TAtlasIssueReactionsClickTests.ForbiddenClicksDoNothing;
begin
  FBench.ClickVote(False);
  FBench.ClickReaction('4-1', 'eyes', True);
  FBench.ClickReaction('4-1', '+1', False);
  FBench.ClickReaction('4-9', '+1', True);
  FBench.ClickReaction('', '+1', True);
  FBench.Details.Votes.Mine := True;
  FBench.Show('ATL-1');
  FBench.ClickVote(True);
  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual('', FBench.View.Shown);
end;

procedure TAtlasIssueReactionsClickTests.ClickChecksTheLockAgain;
begin
  FBench.Lock := 'Nur lesend';
  FBench.ClickReaction('4-1', '+1', True);
  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual('', FBench.View.Shown);
  Assert.AreEqual('Nur lesend', FBench.View.Rules.ReactLock, 'der Tooltip nennt den Grund');
end;

procedure TAtlasIssueReactionsClickTests.ClickWithoutTokenLocks;
begin
  FBench.WithToken := False;
  FBench.ClickVote(True);
  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual('', FBench.View.Shown);
  Assert.AreEqual(cNoToken, FBench.View.Rules.VoteLock);
  Assert.AreEqual(cNoToken, FBench.Notice);
end;

procedure TAtlasIssueReactionsClickTests.ClickAfterSwitchingOffHides;
begin
  FBench.UseSetting(False);
  FBench.ClickVote(True);
  Assert.AreEqual(0, FBench.Pending);
  Assert.IsFalse(FBench.View.Rules.Shown);
  Assert.AreEqual('', FBench.Notice);
end;

procedure TAtlasIssueReactionsClickTests.WrittenVoteReachesTheLists;
begin
  Assert.AreEqual('ATL-1=6|', FBench.VoteCounts, 'gelesen');
  FBench.VoteCounts := '';
  FBench.ClickReaction('4-1', '+1', True);
  FBench.RunAll;
  Assert.AreEqual('', FBench.VoteCounts, 'nur eine Reaktion');
  FBench.ClickVote(True);
  Assert.AreEqual('', FBench.VoteCounts, 'noch nicht geschrieben');
  FBench.Show('ATL-2');
  FBench.RunAll;
  Assert.AreEqual('ATL-2=6|ATL-1=7|', FBench.VoteCounts);
  FBench.Tracker.Outcome := Rejected;
  FBench.ClickVote(True);
  FBench.RunAll;
  Assert.AreEqual('ATL-2=6|ATL-1=7|', FBench.VoteCounts, 'abgelehnt');
end;

procedure TAtlasIssueReactionsClickTests.UnknownVotesReachNoList;
begin
  FBench.VoteCounts := '';
  FBench.Details.Votes.Known := False;
  FBench.Show('ATL-2');
  FBench.Details.Votes.Known := True;
  FBench.UseSetting(False);
  FBench.Show('ATL-3');
  Assert.AreEqual('', FBench.VoteCounts);
end;

procedure TAtlasIssueReactionsClickTests.RefusedBackgroundIsTakenBack;
begin
  FBench.Refuses := True;
  FBench.ClickVote(True);
  Assert.AreEqual('7*|6|', FBench.View.Shown);
  Assert.AreEqual('Stimme nicht gespeichert. Tracker nicht erreichbar.', FBench.Notice);
  Assert.AreEqual('', FBench.Reloads);
  FBench.Refuses := False;
  FBench.ClickVote(True);
  Assert.AreEqual(1, FBench.Pending, 'noch einmal versuchen');
end;

procedure TAtlasIssueReactionsClickTests.UnsureWriteReadsAgain(ARaises: Boolean);
const
  cNotice = 'Stimme nicht gespeichert. Tracker nicht erreichbar.';
begin
  FBench.Tracker.Raises := ARaises;
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  FBench.ClickVote(True);
  FBench.RunAll;
  Assert.AreEqual(Integer(Ord(ARaises)), FBench.Failures);
  Assert.AreEqual('7*|6|', FBench.View.Shown);
  Assert.AreEqual(cNotice, FBench.Notice);
  Assert.AreEqual('ATL-1|', FBench.Reloads);
  FBench.ClickVote(True);
  Assert.AreEqual(0, FBench.Pending, 'erst neu lesen');
  FBench.Show('ATL-1');
  Assert.AreEqual(cNotice, FBench.Reactions.TakeNotice);
  Assert.AreEqual('', FBench.Reactions.TakeNotice, 'nur einmal');
  FBench.ClickVote(True);
  Assert.AreEqual(1, FBench.Pending);
end;

procedure TAtlasIssueReactionsClickTests.ArrivedVoteDropsTheNotice;
begin
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '');
  FBench.ClickVote(True);
  FBench.RunAll;
  Assert.AreNotEqual('', FBench.Notice);
  FBench.Details.Votes.Count := 7;
  FBench.Details.Votes.Own := True;
  FBench.Show('ATL-1');
  Assert.AreEqual('', FBench.Reactions.TakeNotice);
end;

procedure TAtlasIssueReactionsClickTests.MissingClickKeepsItsNotice;
var
  mNotice: string;
begin
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '');
  FBench.ClickReaction('4-2', 'rocket', True);
  FBench.ClickVote(True);
  FBench.RunAt(0);
  mNotice := FBench.Notice;
  FBench.RunAll;
  Assert.AreNotEqual(mNotice, FBench.Notice, 'zuletzt die Stimme');
  FBench.Details.Votes.Count := 7;
  FBench.Details.Votes.Own := True;
  FBench.Show('ATL-1');
  Assert.AreEqual(mNotice, FBench.Reactions.TakeNotice, 'die Reaktion fehlt');
end;

procedure TAtlasIssueReactionsClickTests.MissingTargetNotice(AComment: Boolean);
var
  mNotice: string;
begin
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, cNotFound, '');
  FBench.ClickReaction('4-1', 'eyes', False);
  FBench.RunAll;
  mNotice := FBench.Notice;
  if AComment then
  begin
    Delete(FBench.Details.Comments, 0, 1);
  end
  else
  begin
    // Eigene Kopie: Dieselben Kommentare hält die Steuerung.
    FBench.Details.Comments := Copy(FBench.Details.Comments);
    FBench.Details.Comments[0].Reactions := nil;
    mNotice := '';
  end;
  FBench.Show('ATL-1');
  Assert.AreEqual(mNotice, FBench.Reactions.TakeNotice);
end;

procedure TAtlasIssueReactionsClickTests.MissingTargetReadsAgain;
var
  mNotice: string;
begin
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, cNotFound, '');
  FBench.ClickReaction('4-1', 'eyes', False);
  FBench.RunAll;
  Assert.AreEqual('4-1:+1=1|4-1:+1=1,eyes=1*|', FBench.View.Shown);
  mNotice := FBench.Notice;
  Assert.AreNotEqual('', mNotice);
  Assert.AreEqual('ATL-1|', FBench.Reloads);
  FBench.ClickReaction('4-1', 'eyes', False);
  Assert.AreEqual(0, FBench.Pending, 'erst neu lesen');
  FBench.Show('ATL-1');
  Assert.AreEqual(mNotice, FBench.Reactions.TakeNotice, 'das Laden leert die Fehlerzeile');
end;

procedure TAtlasIssueReactionsClickTests.PendingNoticeExpires(AOther: Boolean);
begin
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '');
  FBench.ClickVote(True);
  FBench.RunAll;
  if AOther then
  begin
    FBench.Show('ATL-2');
  end
  else
  begin
    FBench.Reactions.Failed('Tracker nicht erreichbar.');
  end;
  Assert.AreEqual('', FBench.Reactions.TakeNotice);
end;

procedure TAtlasIssueReactionsClickTests.WrittenChangeReachesTheCache;
begin
  FBench.ClickVote(True);
  Assert.AreEqual('6 +1=1,eyes=1*', FBench.Cached('ATL-1'), 'noch nicht geschrieben');
  FBench.RunAll;
  Assert.AreEqual('7* +1=1,eyes=1*', FBench.CachedAtReload);
  FBench.ClickReaction('4-1', '+1', True);
  FBench.RunAll;
  Assert.AreEqual('7* +1=2*,eyes=1*', FBench.Cached('ATL-1'));
  FBench.Tracker.Outcome := Rejected;
  FBench.ClickReaction('4-1', 'rocket', True);
  FBench.RunAll;
  Assert.AreEqual('7* +1=2*,eyes=1*', FBench.Cached('ATL-1'), 'abgelehnt');
end;

{ TAtlasIssueReactionsRaceTests }

procedure TAtlasIssueReactionsRaceTests.Setup;
begin
  FBench := TAtlasIssueReactionsBench.Create;
  FBench.Show('ATL-1');
end;

procedure TAtlasIssueReactionsRaceTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TAtlasIssueReactionsRaceTests.FreshStateWins(ASucceeds: Boolean);
const
  cReloads: array[Boolean] of string = ('', 'ATL-1|');
  cBack: array[Boolean] of string = ('4-2:|', '');
begin
  if not ASucceeds then
  begin
    FBench.Tracker.Outcome := Rejected;
  end;
  FBench.ClickReaction('4-2', '+1', True);
  FBench.Details.Votes.Count := 9;
  FBench.Show('ATL-1');
  FBench.ClickReaction('4-2', '+1', True);
  Assert.AreEqual(1, FBench.Pending, 'das Ziel ruht noch');
  FBench.RunAll;
  Assert.AreEqual('4-2:+1=1*|' + cBack[ASucceeds], FBench.View.Shown, 'abgelehnt: am neuen Stand zurückgenommen');
  Assert.AreEqual(cReloads[ASucceeds], FBench.Reloads);
  FBench.Show('ATL-1');
  FBench.ClickVote(True);
  Assert.AreEqual('4-2:+1=1*|' + cBack[ASucceeds] + '10*|', FBench.View.Shown);
end;

procedure TAtlasIssueReactionsRaceTests.RunningClickSurvivesTheReload;
begin
  FBench.ClickVote(True);
  FBench.ClickReaction('4-1', '+1', True);
  FBench.RunAt(0);
  Assert.AreEqual('ATL-1|', FBench.Reloads);
  // Das Neuladen zeigt zuerst den Stand aus dem Zwischenspeicher, danach den gelesenen.
  FBench.Details.Votes.Count := 7;
  FBench.Details.Votes.Own := True;
  Assert.AreEqual('7* +1=2*,eyes=1*', FBench.Drawn(FBench.Details), 'aus dem Zwischenspeicher');
  FBench.Show('ATL-1');
  Assert.AreEqual('7* +1=2*,eyes=1*', FBench.Drawn(FBench.Details), 'gelesen');
  FBench.View.Shown := '';
  FBench.ClickReaction('4-1', 'rocket', True);
  Assert.AreEqual('4-1:+1=2*,eyes=1*,rocket=1*|', FBench.View.Shown, 'der nächste Klick nimmt ihn nicht weg');
  FBench.Tracker.Outcome := Rejected;
  FBench.RunAt(0);
  Assert.AreEqual('4-1:+1=2*,eyes=1*,rocket=1*|4-1:+1=1,eyes=1*,rocket=1*|', FBench.View.Shown, 'abgelehnt');
  Assert.AreEqual('7* +1=1,eyes=1*,rocket=1*', FBench.Drawn(FBench.Details));
end;

procedure TAtlasIssueReactionsRaceTests.ReadClickIsNotAppliedTwice;
begin
  FBench.ClickVote(True);
  FBench.Details.Votes.Count := 7;
  FBench.Details.Votes.Own := True;
  Assert.AreEqual('7* +1=1,eyes=1*', FBench.Drawn(FBench.Details));
end;

procedure TAtlasIssueReactionsRaceTests.FreshVoteIsNotCountedTwice;
begin
  FBench.ClickVote(True);
  FBench.Details.Votes.Count := 7;
  FBench.Details.Votes.Own := True;
  FBench.Show('ATL-1');
  FBench.RunAll;
  Assert.AreEqual('7* +1=1,eyes=1*', FBench.Cached('ATL-1'));
end;

procedure TAtlasIssueReactionsRaceTests.AnotherIssueIsLeftAlone(ASucceeds: Boolean);
begin
  if not ASucceeds then
  begin
    FBench.Tracker.Outcome := Rejected;
  end;
  FBench.ClickVote(True);
  FBench.Show('ATL-2');
  FBench.RunAll;
  Assert.AreEqual('stimmen ATL-1|', FBench.Tracker.Calls);
  Assert.AreEqual('7*|6|', FBench.View.Shown, 'beim Wechsel zurück, danach nichts mehr');
  Assert.AreEqual('', FBench.Notice);
  Assert.AreEqual('', FBench.Reloads);
  Assert.AreEqual('6 +1=1,eyes=1*', FBench.Cached('ATL-2'));
  FBench.ClickVote(True);
  Assert.AreEqual(1, FBench.Pending, 'ATL-2 ist frei');
end;

procedure TAtlasIssueReactionsRaceTests.WrittenClickStaysWhenLeaving;
begin
  FBench.ClickVote(True);
  FBench.RunAll;
  FBench.ClickReaction('4-1', '+1', True);
  FBench.View.Shown := '';
  FBench.Select('ATL-2');
  Assert.AreEqual('4-1:+1=1,eyes=1*|', FBench.View.Shown, 'die Stimme ist geschrieben');
end;

procedure TAtlasIssueReactionsRaceTests.NextIssueIsNotBlocked;
begin
  FBench.ClickVote(True);
  FBench.Show('ATL-2');
  FBench.ClickVote(True);
  FBench.RunAll;
  Assert.AreEqual('stimmen ATL-1|stimmen ATL-2|', FBench.Tracker.Calls);
  Assert.AreEqual('ATL-2|', FBench.Reloads);
end;

procedure TAtlasIssueReactionsRaceTests.ReturningFindsTheWrite;
begin
  FBench.ClickVote(True);
  FBench.Show('ATL-2');
  FBench.Show('ATL-1');
  FBench.ClickVote(True);
  Assert.AreEqual(1, FBench.Pending, 'schreibt noch');
  FBench.RunAll;
  Assert.AreEqual('stimmen ATL-1|', FBench.Tracker.Calls);
  Assert.AreEqual('ATL-1|', FBench.Reloads);
end;

procedure TAtlasIssueReactionsRaceTests.RejectionAfterReturningChangesNothing;
begin
  FBench.Tracker.Outcome := Rejected;
  FBench.ClickVote(True);
  FBench.Select('ATL-2');
  FBench.Select('ATL-1');
  FBench.RunAll;
  Assert.AreEqual('7*|6|', FBench.View.Shown, 'zurück schon beim Wechsel');
  Assert.AreEqual('Stimme nicht gespeichert. Keine Schreibrechte für ATL-1 (403). Antwort des Trackers: Nein',
    FBench.Notice);
  FBench.Show('ATL-1');
  FBench.ClickVote(True);
  Assert.AreEqual(1, FBench.Pending, 'das Ziel ist frei');
end;

procedure TAtlasIssueReactionsRaceTests.RejectionAfterReturningCorrectsTheCachedState;
begin
  FBench.Tracker.Outcome := Rejected;
  FBench.ClickVote(True);
  FBench.Select('ATL-2');
  FBench.Select('ATL-1');
  Assert.AreEqual('7* +1=1,eyes=1*', FBench.Drawn(FBench.Details), 'der Klick läuft noch');
  FBench.View.Shown := '';
  FBench.RunAll;
  Assert.AreEqual('6|', FBench.View.Shown);
end;

procedure TAtlasIssueReactionsRaceTests.WindowMayGoAndCome;
begin
  FBench.Tracker.Outcome := Rejected;
  FBench.ClickVote(True);
  FBench.Window := nil;
  FBench.RunAll;
  FBench.Show('ATL-1');
  FBench.Reactions.Failed('Tracker nicht erreichbar.');
  FBench.NewWindow;
  Assert.AreEqual('Tracker nicht erreichbar.', FBench.View.Rules.VoteLock);
  Assert.AreEqual('', FBench.View.Shown);
end;

procedure TAtlasIssueReactionsRaceTests.NothingAfterStop;
begin
  FBench.ClickVote(True);
  FBench.Reactions.Stop;
  FBench.RunAll;
  FBench.Show('ATL-2');
  FBench.Reactions.Failed('Tracker nicht erreichbar.');
  FBench.ClickVote(True);
  FBench.Reactions.Wire(FBench.Window);
  FBench.Reactions.Stop;
  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual('7*|', FBench.View.Shown);
  Assert.AreEqual('', FBench.View.Rules.VoteLock);
  Assert.AreEqual('', FBench.Reloads);
  Assert.AreEqual('', FBench.Notice);
  Assert.AreEqual('6 +1=1,eyes=1*', FBench.Cached('ATL-1'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueReactionsRulesTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueReactionsClickTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueReactionsRaceTests);

end.
