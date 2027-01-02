unit Atlas.IDE.Tracker.Issues.Internals.IssueFields.Tests;

// Steuerung der Feldleiste (#2434): Felder zeigen, lesen und schreiben. Alles, was wartet (Hintergrund, Dialoge), kann
// von einem Wechsel des Issues, „Aktualisieren“ oder dem Ende des Moduls überholt werden; die Reihenfolge bestimmt der
// Prüfstand. Auswahl und Personensuche prüft FieldPrompts.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.IssueFields.TestSupport;

type
  /// <summary>Lesen und Zeigen der Felder.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldsReadTests = class
  private
    /// <summary>Prüfstand ohne gewähltes Issue.</summary>
    FBench: TAtlasIssueFieldsBench;
    /// <summary>Neue Steuerung und neues Fenster; der Zwischenspeicher bleibt.</summary>
    procedure Reopen;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Felder aus dem Zwischenspeicher stehen sofort gesperrt da und werden mit dem Lesen frei.</summary>
    [Test]
    procedure CachedRowsAreLockedUntilRead;
    /// <summary>Ohne Zwischenspeicher steht ein Hinweis da, bis die Felder gelesen sind.</summary>
    [Test]
    procedure UnknownIssueShowsANoteFirst;
    /// <summary>„Aktualisieren“ lässt die Zeilen stehen.</summary>
    [Test]
    procedure RefreshKeepsTheRows;
    /// <summary>Dasselbe Issue lädt neu, etwa nach einem Kommentar: Eine angefangene Eingabe bleibt offen und gilt; ein
    /// anderes Issue schließt sie.</summary>
    [Test]
    procedure RefreshKeepsAnOpenPrompt;
    /// <summary>Die Antwort zum vorigen Issue verfällt; seine Abfrage wird abgebrochen.</summary>
    [Test]
    procedure AnswerForThePreviousIssueExpires;
    /// <summary>Zweimal dasselbe Issue gelesen: Die ältere Antwort zählt nicht, auch nicht im Zwischenspeicher.
    /// </summary>
    [Test]
    procedure OlderAnswerForTheSameIssueExpires;
    /// <summary>Der Tracker führt das Issue inzwischen unter einer anderen Kennung: Der Zwischenspeicher findet es
    /// trotzdem unter der gezeigten.</summary>
    [Test]
    procedure MovedIssueIsFoundInTheCache;
    /// <summary>Lesen gescheitert: Die Zeilen bleiben gesperrt mit dem Grund, ohne Zeilen steht er allein da.</summary>
    [TestCase('mit Zeilen', 'True')]
    [TestCase('ohne Zeilen', 'False')]
    procedure FailedReadLocksWithTheReason(AHasRows: Boolean);
    /// <summary>Die Meldung des Trackers geht vor dem allgemeinen Text.</summary>
    [Test]
    procedure TrackersWordsComeFirst;
    /// <summary>Ausnahme im Hintergrund und nicht gestarteter Hintergrund gelten wie ohne Netz.</summary>
    [TestCase('Ausnahme', 'True')]
    [TestCase('nichts gestartet', 'False')]
    procedure BrokenBackgroundIsLikeNoNetwork(ARaises: Boolean);
    /// <summary>Das Issue selbst ließ sich nicht laden: gesperrt mit dessen Grund; ein noch laufendes Lesen zählt nicht
    /// mehr.</summary>
    [Test]
    procedure FailedIssueLocksTheRows;
    /// <summary>Neuladen abgebrochen: Frisch gelesene Felder bleiben änderbar, eine offene Auswahl bleibt. Sobald das
    /// Fenster wieder zu sehen ist, werden sie einmal gelesen.</summary>
    [Test]
    procedure CancelledReloadKeepsTheFields;
    /// <summary>Abgebrochen, bevor die Felder einmal gelesen waren: gesperrt mit einem Hinweis, gelesen beim nächsten
    /// Zeigen.</summary>
    [Test]
    procedure CancelledFirstLoadWaits;
    /// <summary>Verschwindet das Fenster, schließt die offene Auswahl ohne Änderung; nach Stop tut das nichts mehr.
    /// </summary>
    [Test]
    procedure HiddenWindowClosesTheChoice;
    /// <summary>Scheitert das Issue ohne Zeilen, steht der Grund als Hinweis da.</summary>
    [Test]
    procedure FailedIssueWithoutRowsShowsTheReason;
    /// <summary>Ohne Token wird nicht gelesen; was bekannt ist, steht gesperrt da.</summary>
    [Test]
    procedure WithoutTokenRowsAreLocked;
    /// <summary>Anbieter ohne Felder: Die Leiste fehlt, beim nächsten Issue mit Feldern ist sie da.</summary>
    [Test]
    procedure ProviderWithoutFieldsHidesTheBar;
    /// <summary>issues.preview.fields aus: Die Leiste fehlt, nichts wird gefragt.</summary>
    [Test]
    procedure SwitchedOffNothingIsAsked;
    /// <summary>Abgeschaltet, während ein Feld offen ist: Leiste und Auswahl gehen.</summary>
    [Test]
    procedure SwitchedOffClosesTheBar;
    /// <summary>issues.preview.hiddenFields blendet Felder aus.</summary>
    [Test]
    procedure HiddenFieldsAreLeftOut;
    /// <summary>Solange im Fenster noch der Text eines anderen Issues steht, fehlt die Leiste, auch wenn die Felder
    /// gelesen sind; eine offene Auswahl schließt sich.</summary>
    [Test]
    procedure CoveredBarWaitsForItsIssue;
    /// <summary>Der Text des Issues steht da: Eine Leiste, die es nicht gibt, kommt damit nicht.</summary>
    [Test]
    procedure UncoveringShowsOnlyAnEnabledBar;
  end;

  /// <summary>Schreiben eines Felds.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldsWriteTests = class
  private
    /// <summary>Prüfstand mit dem Issue ATL-1 und geladenen Wertelisten.</summary>
    FBench: TAtlasIssueFieldsBench;
    /// <summary>Feld AFieldId öffnen und die Werte AIds wählen; geschrieben wird erst mit RunAll.</summary>
    procedure Pick(const AFieldId, AIds: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Während des Schreibens steht der alte Wert beschäftigt da, danach der neue; das Issue lädt neu.
    /// </summary>
    [Test]
    procedure WrittenValueIsShownAtOnce;
    /// <summary>Derselbe Wert schreibt nichts.</summary>
    [Test]
    procedure SameValueWritesNothing;
    /// <summary>Eine Eingabe wird geprüft und neutral geschrieben.</summary>
    [Test]
    procedure InputIsCheckedAndWritten;
    /// <summary>Abgelehnt: alter Wert, Meldung unter dem Feld bis zum nächsten Öffnen, kein Neuladen.</summary>
    [Test]
    procedure RejectedChangeKeepsTheValue;
    /// <summary>Ohne Meldung des Trackers nennt Atlas den Grund.</summary>
    [Test]
    procedure RejectionWithoutWordsIsExplained;
    /// <summary>Eine Ablehnung gehört zu ihrem Issue.</summary>
    [Test]
    procedure RejectionEndsWithTheIssue;
    /// <summary>Mehrere Werte: Was andere inzwischen gesetzt haben, bleibt.</summary>
    [Test]
    procedure ForeignValuesSurvive;
    /// <summary>Lässt sich der Stand vor dem Schreiben mehrerer Werte nicht lesen, wird nicht geschrieben.</summary>
    [TestCase('Fehler', 'False,Felder nicht geladen: Nein')]
    [TestCase('Feld fehlt', 'True,Das Issue hat dieses Feld nicht mehr.')]
    procedure WithoutFreshValuesNothingIsWritten(AReads: Boolean; const AExpected: string);
    /// <summary>Ist gerade der Wert dieses Felds nicht lesbar (Boards), nennt die Meldung den Grund und behauptet
    /// nicht,
    /// das Feld gebe es nicht mehr.</summary>
    [Test]
    procedure UnreadFieldIsNotWritten;
    /// <summary>Während eines Schreibens öffnet sich am Issue kein Feld; die anderen sind so lange gesperrt und nennen
    /// den Grund.</summary>
    [Test]
    procedure OneWriteAtATime;
    /// <summary>Zeitlimit oder kein Netz beim Schreiben, ebenso ein nur zum Teil übernommener Wert: Der Tracker kann
    /// die Änderung haben. Die Felder werden still neu gelesen; steht der neue Wert da, verschwindet die Meldung.
    /// </summary>
    [TestCase('angekommen', 'True,0')]
    [TestCase('nicht angekommen', 'False,0')]
    [TestCase('zum Teil übernommen', 'False,200')]
    procedure UncertainWriteIsReadAgain(ATaken: Boolean; AStatus: Integer);
    /// <summary>Nimmt der Tracker die Änderung an, ohne sie ganz zu übernehmen, heißt das nicht „kein Recht“.</summary>
    [Test]
    procedure PartlyTakenIsExplained;
    /// <summary>Scheitert auch das stille Lesen, bleiben Zeilen, Meldung und die Möglichkeit, es wieder zu versuchen.
    /// </summary>
    [Test]
    procedure UncertainWriteWithoutAnswer;
    /// <summary>Scheitert nach der Rückkehr zum Issue auch das Nachlesen, nennt die Sperre den Grund, statt für immer
    /// „Wird geladen“ zu zeigen (#4333).</summary>
    [TestCase('Kein Netz', 'True')]
    [TestCase('Kein Token', 'False')]
    procedure UncertainWriteAfterReturningShowsTheReason(AHasToken: Boolean);
    /// <summary>Nach einem Übergang ist das Neuladen abgebrochen: Der Zustand bleibt gesperrt, nennt aber, dass nichts
    /// mehr lädt.</summary>
    [Test]
    procedure CancelledReloadAfterTransition;
    /// <summary>Abgelehnt, aber der Kommentar steht schon am Issue: Die Meldung sagt es, und das Issue lädt neu.
    /// </summary>
    [Test]
    procedure WrittenCommentIsNamed;
    /// <summary>Die Antwort auf ein Feld zählt auch, wenn der Klick auf ein anderes zuerst ankam.</summary>
    [Test]
    procedure AnswerCountsAfterAnotherClick;
    /// <summary>Eine Antwort, die erst nach dem Wechsel des Issues ankommt, gilt nicht für das neue; die IDs der
    /// Felder sind bei GitHub überall dieselben.</summary>
    [Test]
    procedure LateAnswerDoesNotHitTheNextIssue;
    /// <summary>Beim Schreiben schließt sich eine andere offene Auswahl.</summary>
    [Test]
    procedure WritingClosesAnOpenPrompt;
    /// <summary>Das Ergebnis zu einem früheren Issue ändert nichts am gezeigten und lädt nichts neu.</summary>
    [TestCase('geschrieben', 'True')]
    [TestCase('abgelehnt', 'False')]
    procedure ResultForThePreviousIssueIsDropped(ASucceeds: Boolean);
    /// <summary>Zurück beim ersten Issue, während noch geschrieben wird: beschäftigt, danach der neue Wert.</summary>
    [Test]
    procedure ReturningFindsTheWrite;
    /// <summary>Nach einem Übergang ist der Zustand gesperrt, bis die neuen Übergänge gelesen sind.</summary>
    [Test]
    procedure TransitionWaitsForTheNextRead;
    /// <summary>Ein Lesen, das vor dem Ende des Schreibens begann, bringt den alten Wert nicht zurück.</summary>
    [Test]
    procedure RunningReadDoesNotUndoTheWrite;
    /// <summary>Ohne Token bzw. ohne Hintergrund wird nicht geschrieben, der Grund steht unter dem Feld.</summary>
    [TestCase('kein Token', 'False')]
    [TestCase('nichts gestartet', 'True')]
    procedure WithoutAccessTheReasonIsShown(AHasToken: Boolean);
    /// <summary>Eine Ausnahme beim Lesen davor oder beim Schreiben ist kein Erfolg, sondern wie ohne Netz.</summary>
    [TestCase('beim Lesen', 'True')]
    [TestCase('beim Schreiben', 'False')]
    procedure ExceptionIsNoSuccess(AReading: Boolean);
    /// <summary>Ohne Reload-Verbindung liest die Steuerung selbst neu.</summary>
    [Test]
    procedure WithoutReloadTheFieldsAreReadAgain;
  end;

  /// <summary>Rückfragen vor dem Schreiben. Ein Dialog verarbeitet Nachrichten: Solange er offen ist, kann alles andere
  /// geschehen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldsDialogTests = class
  private
    /// <summary>Prüfstand mit dem Issue ATL-1 und geladenen Wertelisten.</summary>
    FBench: TAtlasIssueFieldsBench;
    /// <summary>Projekt „N“ wählen (Rückfrage) oder Priorität „N“ mit Kommentar (Eingabe).</summary>
    procedure Ask(AProject: Boolean);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Projektwechsel: Rückfrage mit Kennung und Ziel, danach zählt die neue Kennung.</summary>
    [Test]
    procedure ProjectChangesTheKey;
    /// <summary>Kommentar: Er geht mit der Änderung mit; die Überschrift nennt das Feld.</summary>
    [Test]
    procedure CommentGoesWithTheChange;
    /// <summary>#2436: Der Kommentar geht an die Vorgabe des Projekts oder die Wahl im Dialog. Mit dem gemerkten
    /// Kommentar kommt auch seine Wahl wieder; ein neuer beginnt mit der Vorgabe.</summary>
    [Test]
    procedure CommentKeepsItsAudience;
    /// <summary>Ein liegengebliebener Kommentar ohne eigene Wahl folgt der inzwischen eingetragenen Gruppe, und
    /// Gruppen eines früheren Zugangs stehen nicht mehr zur Wahl.</summary>
    [Test]
    procedure KeptAudienceFollowsTheProject;
    /// <summary>Nicht bestätigt bzw. abgebrochen: nichts wird geschrieben.</summary>
    [TestCase('Projekt', 'True')]
    [TestCase('Kommentar', 'False')]
    procedure CancelledWritesNothing(AProject: Boolean);
    /// <summary>Der Dialog fehlt: wie abgebrochen.</summary>
    [TestCase('Projekt', 'True')]
    [TestCase('Kommentar', 'False')]
    procedure MissingDialogWritesNothing(AProject: Boolean);
    /// <summary>Während der Dialog offen ist, wird ein anderes Issue gezeigt: nichts wird geschrieben.</summary>
    [TestCase('Projekt', 'True')]
    [TestCase('Kommentar', 'False')]
    procedure AnotherIssueDuringTheDialog(AProject: Boolean);
    /// <summary>Hin und zurück, während der Dialog offen ist: Die Felder sind noch nicht wieder gelesen, also wird
    /// nichts geschrieben.</summary>
    [TestCase('Projekt', 'True')]
    [TestCase('Kommentar', 'False')]
    procedure ThereAndBackDuringTheDialog(AProject: Boolean);
    /// <summary>Das Modul geht, während der Dialog offen ist.</summary>
    [TestCase('Projekt', 'True')]
    [TestCase('Kommentar', 'False')]
    procedure StopDuringTheDialog(AProject: Boolean);
    /// <summary>Dasselbe Issue wird während des Dialogs neu geladen: Die Änderung gilt.</summary>
    [TestCase('Projekt', 'True')]
    [TestCase('Kommentar', 'False')]
    procedure RefreshDuringTheDialog(AProject: Boolean);
    /// <summary>Während des Dialogs wird ein anderes Feld geschrieben: nicht zwei zugleich.</summary>
    [Test]
    procedure AnotherWriteDuringTheDialog;
    /// <summary>Während des Dialogs ist das Feld gesperrt worden: Der Grund steht darunter, und der Kommentar steht
    /// beim
    /// nächsten Versuch wieder da.</summary>
    [Test]
    procedure LockedDuringTheDialogIsExplained;
    /// <summary>Mehrere Werte mit Kommentar: Was während des Dialogs andere gesetzt haben, bleibt.</summary>
    [Test]
    procedure ForeignValuesDuringTheDialogSurvive;
  end;

  /// <summary>Fenster, Start und Ende.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldsLifeTests = class
  private
    /// <summary>Prüfstand ohne gewähltes Issue.</summary>
    FBench: TAtlasIssueFieldsBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein neues Fenster zeigt den Stand, ohne neu zu lesen; die Auswahl im alten ist vergessen.</summary>
    [Test]
    procedure NewWindowShowsTheState;
    /// <summary>Ohne Fenster läuft alles weiter; wer es öffnet, findet die Felder.</summary>
    [Test]
    procedure WorksWithoutAWindow;
    /// <summary>Vor dem ersten Issue gibt es keine Leiste, und Ereignisse bewirken nichts.</summary>
    [Test]
    procedure NothingBeforeTheFirstIssue;
    /// <summary>Nach Stop zeigt, fragt und schreibt die Steuerung nichts mehr; Abfragen werden abgebrochen.</summary>
    [Test]
    procedure StopEndsEverything;
    /// <summary>Ein laufendes Schreiben endet nach Stop still.</summary>
    [Test]
    procedure WriteEndsSilentlyAfterStop;
    /// <summary>Start löscht im Hintergrund, was im Zwischenspeicher unlesbar ist.</summary>
    [Test]
    procedure StartPrunesTheCache;
  end;

  /// <summary>Sperren von außen, etwa mangels Recht im Tracker.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldsLockTests = class
  private
    /// <summary>Prüfstand mit gelesenen Feldern.</summary>
    FBench: TAtlasIssueFieldsBench;
    /// <summary>Feld AFieldId sperren ('' = keins) und die Leiste nachziehen, wie nach dem Lesen der Rechte.</summary>
    procedure LockField(const AFieldId: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Kommen die Rechte später, folgt die Zeile: gesperrt mit Grund, dann wieder frei; gelesen wird nichts.
    /// </summary>
    [Test]
    procedure RowFollowsTheRights;
    /// <summary>Ein Klick auf das gesperrte Feld öffnet nichts, andere Felder gehen weiter.</summary>
    [Test]
    procedure LockedFieldDoesNotOpen;
    /// <summary>Wird das offene Feld gesperrt, schließt seine Auswahl; eine späte Antwort schreibt nichts.</summary>
    [Test]
    procedure LockClosesTheOpenChoice;
    /// <summary>Die offene Auswahl eines anderen Felds bleibt stehen.</summary>
    [Test]
    procedure OtherChoiceStaysOpen;
    /// <summary>Fehlt das Recht erst nach dem Kommentardialog, wird nichts geschrieben, und der Grund steht da.
    /// </summary>
    [Test]
    procedure RightLostDuringTheDialog;
    /// <summary>Ohne das Recht zu kommentieren bietet die Auswahl keinen Kommentar an, und eine Antwort mit Kommentar
    /// fragt nicht erst danach (#4334).</summary>
    [Test]
    procedure WithoutCommentRightNoDialog;
    /// <summary>Das Recht zu kommentieren fiel im Dialog weg: nichts senden, den Grund nennen.</summary>
    [Test]
    procedure CommentRightLostDuringTheDialog;
    /// <summary>Ohne Fenster und nach Stop geschieht nichts.</summary>
    [Test]
    procedure NothingToFollow;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.Plugin.CiBuild.Contract;

const
  cIssue = 'ATL-1';
  cOtherIssue = 'ATL-2';
  /// <summary>Felder im Blatt des Prüfstands.</summary>
  cFieldCount = 8;
  cLoading = 'Wird geladen …';

/// <summary>„Felder nicht geladen“ mit dem Text zum Fehler AError.</summary>
function ReadProblem(AError: TAtlasCiFetchError): string;
begin
  Result := TAtlasIssueFieldMessages.Fmt(TAtlasIssueFieldMessageId.ReadFailed,
    [TAtlasIssueMessages.FetchError(AError, cIssue)]);
end;

/// <summary>Ablehnung des Trackers mit seiner Meldung AText.</summary>
function Refusal(const AText: string): TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, AText);
end;

/// <summary>Ergebnis ohne Netz.</summary>
function NoNetwork: TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
end;

/// <summary>Alle Wertelisten laden, damit jede Auswahl sofort dasteht; Aufrufe und Zähler danach leer.</summary>
procedure LoadLists(ABench: TAtlasIssueFieldsBench);
begin
  ABench.Tracker.Choices := Letters('HNABCDP');
  ABench.Show(cIssue);
  ABench.Click(cPrio);
  ABench.Click(cLabels);
  ABench.Click(TAtlasIssueFieldIds.cProject);
  ABench.RunAll;
  ABench.Fields.Load;
  ABench.RunAll;
  ABench.Tracker.Calls := '';
end;

{ TAtlasIssueFieldsReadTests }

procedure TAtlasIssueFieldsReadTests.Setup;
begin
  FBench := TAtlasIssueFieldsBench.Create;
end;

procedure TAtlasIssueFieldsReadTests.TearDown;
begin
  FBench.Free;
  FBench := nil;
end;

procedure TAtlasIssueFieldsReadTests.Reopen;
begin
  FBench.NewWindow;
  FBench.Restart;
end;

procedure TAtlasIssueFieldsReadTests.CachedRowsAreLockedUntilRead;
begin
  FBench.Show(cIssue);
  Reopen;
  FBench.Select(cIssue);

  Assert.AreEqual(cFieldCount, Integer(Length(FBench.View.Rows)));
  Assert.AreEqual('H', FBench.Row(cPrio).Text);
  Assert.IsTrue(FBench.Row(cPrio).Locked);
  Assert.AreEqual(cLoading, FBench.Row(cPrio).Hint);
  Assert.IsTrue(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);

  FBench.Tracker.Put(cPrio, 'N');
  FBench.Fields.Load;
  FBench.RunAll;

  Assert.AreEqual('N', FBench.Row(cPrio).Text);
  Assert.IsFalse(FBench.Row(cPrio).Locked);
end;

procedure TAtlasIssueFieldsReadTests.UnknownIssueShowsANoteFirst;
begin
  FBench.Select(cIssue);

  Assert.AreEqual(cLoading, FBench.View.Hint);
  Assert.AreEqual(0, FBench.Pending, 'gelesen wird erst nach dem Issue');

  FBench.Fields.Load;
  FBench.RunAll;

  Assert.AreEqual('', FBench.View.Hint);
  Assert.AreEqual(cFieldCount, Integer(Length(FBench.View.Rows)));
end;

procedure TAtlasIssueFieldsReadTests.RefreshKeepsTheRows;
var
  mShown, mClosed: Integer;
begin
  FBench.Show(cIssue);
  mShown := FBench.View.Shown;
  mClosed := FBench.View.Closed;
  FBench.Select(' atl-1 ');

  Assert.AreEqual(mShown, FBench.View.Shown);
  Assert.AreEqual(mClosed, FBench.View.Closed);

  FBench.Fields.Load;

  Assert.IsFalse(FBench.Row(cPrio).Locked);

  FBench.RunAll;

  Assert.AreEqual(cFieldCount, Integer(Length(FBench.View.Rows)));
end;

procedure TAtlasIssueFieldsReadTests.RefreshKeepsAnOpenPrompt;
var
  mClosed: Integer;
begin
  FBench.Show(cIssue);
  FBench.Click(cPoints);
  mClosed := FBench.View.Closed;
  FBench.Show(cIssue);

  Assert.AreEqual(mClosed, FBench.View.Closed, 'die Eingabe bleibt offen');

  FBench.Submit(cPoints, '13');

  Assert.AreEqual(1, FBench.Pending, 'und gilt');

  FBench.RunAll;
  FBench.Click(cPoints);
  mClosed := FBench.View.Closed;
  FBench.Select(cOtherIssue);

  Assert.AreEqual(mClosed + 1, FBench.View.Closed);

  FBench.Submit(cPoints, '14');

  Assert.AreEqual(0, FBench.Pending, 'gehörte zum vorigen Issue');
end;

procedure TAtlasIssueFieldsReadTests.AnswerForThePreviousIssueExpires;
begin
  FBench.Select(cIssue);
  FBench.Fields.Load;
  FBench.Select(cOtherIssue);

  Assert.AreEqual(1, FBench.Cancels, 'abgebrochen');

  FBench.Fields.Load;
  FBench.RunAt(0);

  Assert.AreEqual(cLoading, FBench.View.Hint);

  FBench.Tracker.Put(cPrio, 'N');
  FBench.RunAll;

  Assert.AreEqual('N', FBench.Row(cPrio).Text);
  Assert.AreEqual('lesen ATL-1|lesen ATL-2|', FBench.Tracker.Calls);
end;

procedure TAtlasIssueFieldsReadTests.OlderAnswerForTheSameIssueExpires;
begin
  FBench.Select(cIssue);
  FBench.Fields.Load;
  FBench.Fields.Load;
  FBench.Tracker.Put(cPrio, 'N');
  FBench.RunAt(1);
  FBench.Tracker.Put(cPrio, 'M');
  FBench.RunAt(0);

  Assert.AreEqual('N', FBench.Row(cPrio).Text);

  Reopen;
  FBench.Select(cIssue);

  Assert.AreEqual('N', FBench.Row(cPrio).Text);
end;

procedure TAtlasIssueFieldsReadTests.MovedIssueIsFoundInTheCache;
begin
  FBench.Tracker.Sheet.Key := 'NEU-7';
  FBench.Show(cIssue);
  Reopen;
  FBench.Select(cIssue);

  Assert.AreEqual('H', FBench.Row(cPrio).Text);
end;

procedure TAtlasIssueFieldsReadTests.FailedReadLocksWithTheReason(AHasRows: Boolean);
begin
  if AHasRows then
  begin
    FBench.Show(cIssue);
  end;
  FBench.Tracker.ReadResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '');
  FBench.Show(cIssue);

  if AHasRows then
  begin
    Assert.AreEqual('H', FBench.Row(cPrio).Text);
    Assert.IsTrue(FBench.Row(cPrio).Locked);
    Assert.AreEqual(ReadProblem(TAtlasCiFetchError.Timeout), FBench.Row(cPrio).Hint);
  end
  else
  begin
    Assert.AreEqual(ReadProblem(TAtlasCiFetchError.Timeout), FBench.View.Hint);
  end;

  // Der nächste Versuch gelingt.
  FBench.Tracker.ReadResult := TAtlasTrackerWriteResult.Ok;
  FBench.Fields.Load;

  Assert.AreEqual(AHasRows, FBench.View.Hint = '', 'ohne Zeilen steht wieder „lädt“ da');

  FBench.RunAll;

  Assert.IsFalse(FBench.Row(cPrio).Locked);
  Assert.AreEqual('H', FBench.Row(cPrio).Text);
end;

procedure TAtlasIssueFieldsReadTests.TrackersWordsComeFirst;
begin
  FBench.Tracker.ReadResult := Refusal('Kein Zutritt');
  FBench.Show(cIssue);

  Assert.AreEqual('Felder nicht geladen: Kein Zutritt', FBench.View.Hint);
end;

procedure TAtlasIssueFieldsReadTests.BrokenBackgroundIsLikeNoNetwork(ARaises: Boolean);
begin
  if ARaises then
  begin
    FBench.Tracker.RaisesOn := 'lesen';
  end;
  FBench.Refuses := not ARaises;
  FBench.Show(cIssue);

  Assert.AreEqual(ReadProblem(TAtlasCiFetchError.Network), FBench.View.Hint);
end;

procedure TAtlasIssueFieldsReadTests.FailedIssueLocksTheRows;
const
  cReason = 'Zeitlimit';
begin
  FBench.Show(cIssue);
  FBench.Fields.Load;
  FBench.Click(cPoints);
  FBench.Fields.Failed(cReason);

  Assert.IsTrue(FBench.Row(cPrio).Locked);
  Assert.AreEqual(cReason, FBench.Row(cPrio).Hint);

  FBench.RunAll;

  Assert.AreEqual(cReason, FBench.Row(cPrio).Hint, 'die laufende Abfrage zählt nicht mehr');

  FBench.Submit(cPoints, '13');

  Assert.AreEqual(0, FBench.Pending, 'die offene Auswahl auch nicht');

  FBench.Fields.CatchUp;

  Assert.AreEqual(0, FBench.Pending, 'nicht abgebrochen: Das Issue lädt der Benutzer neu');
end;

procedure TAtlasIssueFieldsReadTests.CancelledReloadKeepsTheFields;
var
  mClosed: Integer;
begin
  FBench.Show(cIssue);
  FBench.Click(cPoints);
  mClosed := FBench.View.Closed;
  FBench.Select(cIssue);
  FBench.Fields.Failed('');

  Assert.IsFalse(FBench.Row(cPrio).Locked);
  Assert.AreEqual(mClosed, FBench.View.Closed);

  FBench.Tracker.Calls := '';
  FBench.Tracker.Put(cPrio, 'N');
  FBench.Fields.CatchUp;
  FBench.RunAll;

  Assert.AreEqual('lesen ATL-1|', FBench.Tracker.Calls);
  Assert.AreEqual('N', FBench.Row(cPrio).Text);

  FBench.Fields.CatchUp;

  Assert.AreEqual(0, FBench.Pending, 'nur einmal');
end;

procedure TAtlasIssueFieldsReadTests.CancelledFirstLoadWaits;
begin
  FBench.Select(cIssue);
  FBench.Fields.Failed('');

  Assert.AreEqual(TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NotLoaded), FBench.View.Hint);

  FBench.Fields.CatchUp;
  FBench.RunAll;

  Assert.IsFalse(FBench.Row(cPrio).Locked);

  FBench.Select(cOtherIssue);
  FBench.Fields.Failed('');
  FBench.Fields.Stop;
  FBench.Fields.CatchUp;

  Assert.AreEqual(0, FBench.Pending, 'nach Stop geschieht nichts mehr');
end;

procedure TAtlasIssueFieldsReadTests.HiddenWindowClosesTheChoice;
var
  mClosed: Integer;
begin
  FBench.Show(cIssue);
  FBench.Click(cPoints);
  mClosed := FBench.View.Closed;
  FBench.Fields.ClosePrompts;

  Assert.AreEqual(mClosed + 1, FBench.View.Closed);

  FBench.Submit(cPoints, '13');

  Assert.AreEqual(0, FBench.Pending, 'eine späte Eingabe schreibt nichts');

  FBench.Fields.Stop;
  FBench.Fields.ClosePrompts;

  Assert.AreEqual(mClosed + 1, FBench.View.Closed, 'das Fenster kann nach Stop noch verschwinden');
end;

procedure TAtlasIssueFieldsReadTests.FailedIssueWithoutRowsShowsTheReason;
begin
  FBench.Select(cIssue);
  FBench.Fields.Failed('Zeitlimit');

  Assert.AreEqual('Zeitlimit', FBench.View.Hint);
end;

procedure TAtlasIssueFieldsReadTests.WithoutTokenRowsAreLocked;
var
  mReason: string;
begin
  mReason := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoToken);
  FBench.Show(cIssue);
  Reopen;
  FBench.WithToken := False;
  FBench.Select(cIssue);

  Assert.AreEqual(mReason, FBench.Row(cPrio).Hint);

  FBench.Fields.Load;

  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual(mReason, FBench.Row(cPrio).Hint);
  Assert.IsTrue(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);

  FBench.Show(cOtherIssue);

  Assert.AreEqual(mReason, FBench.View.Hint);
end;

procedure TAtlasIssueFieldsReadTests.ProviderWithoutFieldsHidesTheBar;
begin
  FBench.Show(cIssue);
  FBench.WithFields := False;
  FBench.Show(cOtherIssue);

  Assert.IsFalse(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);
  Assert.AreEqual('lesen ATL-1|', FBench.Tracker.Calls);

  FBench.WithFields := True;
  FBench.Show(cIssue);

  Assert.IsTrue(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);
  Assert.IsFalse(FBench.Row(cPrio).Locked);
end;

procedure TAtlasIssueFieldsReadTests.SwitchedOffNothingIsAsked;
begin
  FBench.UseSettings(False, '');
  FBench.Show(cIssue);
  FBench.Fields.Failed('Zeitlimit');

  Assert.IsFalse(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);
  Assert.AreEqual('', FBench.Tracker.Calls);
  Assert.AreEqual(0, FBench.View.Shown);

  FBench.UseSettings(True, '');
  FBench.Show(cIssue);

  Assert.IsTrue(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);
  Assert.AreEqual('H', FBench.Row(cPrio).Text);
end;

procedure TAtlasIssueFieldsReadTests.SwitchedOffClosesTheBar;
var
  mClosed: Integer;
begin
  FBench.Show(cIssue);
  FBench.Click(cPoints);
  mClosed := FBench.View.Closed;
  FBench.UseSettings(False, '');
  FBench.Fields.Load;

  Assert.AreEqual(mClosed + 1, FBench.View.Closed);
  Assert.IsFalse(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);

  FBench.Submit(cPoints, '13');

  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueFieldsReadTests.HiddenFieldsAreLeftOut;
begin
  FBench.UseSettings(True, 'Prio, labels');
  FBench.Show(cIssue);

  Assert.AreEqual(cFieldCount - 2, Integer(Length(FBench.View.Rows)));
  Assert.AreEqual('', FBench.Row(cPrio).Id);
end;

procedure TAtlasIssueFieldsReadTests.CoveredBarWaitsForItsIssue;
var
  mClosed: Integer;
begin
  FBench.Show(cIssue);
  FBench.Click(cPrio);
  mClosed := FBench.View.Closed;
  FBench.Fields.Cover(True);

  Assert.IsFalse(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);
  Assert.AreEqual(mClosed + 1, FBench.View.Closed);

  FBench.Show(cOtherIssue);

  Assert.IsFalse(TAtlasIssueFlag.Fields in FBench.Window.GetFlags, 'auch nach dem Lesen');

  FBench.Fields.Cover(False);

  Assert.IsTrue(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);
  Assert.AreEqual(cFieldCount, Integer(Length(FBench.View.Rows)));

  FBench.Fields.Cover(True);
  FBench.NewWindow;
  FBench.Fields.Wire(FBench.Window);

  Assert.IsFalse(TAtlasIssueFlag.Fields in FBench.Window.GetFlags, 'im neuen Fenster');
end;

procedure TAtlasIssueFieldsReadTests.UncoveringShowsOnlyAnEnabledBar;
begin
  FBench.WithFields := False;
  FBench.Fields.Cover(True);
  FBench.Show(cIssue);
  FBench.Fields.Cover(False);

  Assert.IsFalse(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);

  FBench.WithFields := True;
  FBench.Show(cIssue);
  FBench.Fields.Stop;
  FBench.Fields.Cover(True);

  Assert.IsTrue(TAtlasIssueFlag.Fields in FBench.Window.GetFlags, 'nach Stop bleibt alles, wie es ist');
end;

{ TAtlasIssueFieldsWriteTests }

procedure TAtlasIssueFieldsWriteTests.Setup;
begin
  FBench := TAtlasIssueFieldsBench.Create;
  LoadLists(FBench);
end;

procedure TAtlasIssueFieldsWriteTests.TearDown;
begin
  FBench.Free;
  FBench := nil;
end;

procedure TAtlasIssueFieldsWriteTests.Pick(const AFieldId, AIds: string);
begin
  FBench.Click(AFieldId);
  FBench.Choose(AFieldId, AIds);
end;

procedure TAtlasIssueFieldsWriteTests.WrittenValueIsShownAtOnce;
begin
  Pick(cPrio, 'N');

  Assert.IsTrue(FBench.Row(cPrio).Busy);
  Assert.AreEqual('H', FBench.Row(cPrio).Text);

  FBench.RunAll;

  Assert.IsFalse(FBench.Row(cPrio).Busy);
  Assert.AreEqual('N', FBench.Row(cPrio).Text);
  Assert.AreEqual('ATL-1|', FBench.Reloads);
  Assert.AreEqual('schreiben ATL-1 prio=N|', FBench.Tracker.Calls);
  Assert.AreEqual('', FBench.Dialogs);
end;

procedure TAtlasIssueFieldsWriteTests.SameValueWritesNothing;
begin
  Pick(cPrio, 'H');

  Assert.AreEqual(0, FBench.Pending);
  Assert.IsFalse(FBench.Row(cPrio).Busy);
end;

procedure TAtlasIssueFieldsWriteTests.InputIsCheckedAndWritten;
begin
  FBench.Click(cPoints);

  Assert.AreEqual('', FBench.View.GetEvents.Check(cPoints, '13'));
  Assert.AreNotEqual('', FBench.View.GetEvents.Check(cPoints, 'viel'));

  FBench.Submit(cPoints, '13');
  FBench.RunAll;

  Assert.AreEqual('schreiben ATL-1 points=13|', FBench.Tracker.Calls);
  Assert.AreEqual('13', FBench.Row(cPoints).Text);
end;

procedure TAtlasIssueFieldsWriteTests.RejectedChangeKeepsTheValue;
begin
  FBench.Tracker.WriteResult := Refusal('Version fehlt');
  Pick(cPrio, 'N');
  FBench.RunAll;

  Assert.AreEqual('H', FBench.Row(cPrio).Text);
  Assert.AreEqual('Version fehlt', FBench.Row(cPrio).Problem);
  Assert.IsFalse(FBench.Row(cPrio).Busy);
  Assert.AreEqual('', FBench.Reloads);

  FBench.Click(cPrio);

  Assert.AreEqual('', FBench.Row(cPrio).Problem, 'beim nächsten Öffnen weg');
end;

procedure TAtlasIssueFieldsWriteTests.RejectionWithoutWordsIsExplained;
begin
  FBench.Tracker.WriteResult := Refusal('');
  Pick(cPrio, 'N');
  FBench.RunAll;

  Assert.AreEqual(TAtlasWorkflowMessages.WriteError(cIssue, Refusal('')), FBench.Row(cPrio).Problem);
end;

procedure TAtlasIssueFieldsWriteTests.RejectionEndsWithTheIssue;
begin
  FBench.Tracker.WriteResult := Refusal('Version fehlt');
  Pick(cPrio, 'N');
  FBench.RunAll;
  FBench.Show(cIssue);

  Assert.AreEqual('Version fehlt', FBench.Row(cPrio).Problem, '„Aktualisieren“ lässt sie stehen');

  FBench.Show(cOtherIssue);
  FBench.Show(cIssue);

  Assert.AreEqual('', FBench.Row(cPrio).Problem);
end;

procedure TAtlasIssueFieldsWriteTests.ForeignValuesSurvive;
begin
  FBench.Click(cLabels);
  FBench.Tracker.Put(cLabels, 'ABC');
  FBench.Choose(cLabels, 'A,D');
  FBench.RunAll;

  Assert.AreEqual('lesen ATL-1|schreiben ATL-1 labels=ACD|', FBench.Tracker.Calls);
  Assert.AreEqual('A, C, D', FBench.Row(cLabels).Text);
end;

procedure TAtlasIssueFieldsWriteTests.WithoutFreshValuesNothingIsWritten(AReads: Boolean; const AExpected: string);
begin
  if AReads then
  begin
    FBench.Tracker.Sheet.Fields := nil;
  end
  else
  begin
    FBench.Tracker.ReadResult := Refusal('Nein');
  end;
  Pick(cLabels, 'A');
  FBench.RunAll;

  Assert.AreEqual('lesen ATL-1|', FBench.Tracker.Calls);
  Assert.AreEqual(AExpected, FBench.Row(cLabels).Problem);
  Assert.AreEqual('A, B', FBench.Row(cLabels).Text);
  Assert.AreEqual('', FBench.Reloads);
end;

procedure TAtlasIssueFieldsWriteTests.OneWriteAtATime;
var
  mPrompts: Integer;
begin
  Pick(cPrio, 'N');
  mPrompts := FBench.View.Prompts;
  FBench.Click(cPoints);
  FBench.Click(cPrio);

  Assert.AreEqual(mPrompts, FBench.View.Prompts);
  Assert.IsTrue(FBench.Row(cPoints).Locked);
  Assert.AreEqual('Am Issue wird gerade ein Feld gespeichert.', FBench.Row(cPoints).Hint);
  Assert.IsFalse(FBench.Row(cPrio).Locked, 'das Feld selbst zeigt „wird gespeichert“');

  FBench.RunAll;

  Assert.IsFalse(FBench.Row(cPoints).Locked);

  FBench.Click(cPoints);

  Assert.AreEqual(mPrompts + 1, FBench.View.Prompts);
end;

procedure TAtlasIssueFieldsWriteTests.UncertainWriteIsReadAgain(ATaken: Boolean; AStatus: Integer);
var
  mError: TAtlasCiFetchError;
begin
  mError := TAtlasCiFetchError.Timeout;
  if AStatus <> 0 then
  begin
    mError := TAtlasCiFetchError.Invalid;
  end;
  FBench.Tracker.WriteResult := TAtlasTrackerWriteResult.Failed(mError, AStatus, 'Unklar');
  Pick(cPrio, 'N');
  FBench.RunAt(0);

  Assert.AreEqual('H', FBench.Row(cPrio).Text);
  Assert.AreEqual('Unklar', FBench.Row(cPrio).Problem);
  Assert.IsFalse(FBench.Row(cPrio).Locked);

  if ATaken then
  begin
    FBench.Tracker.Put(cPrio, 'N');
  end;
  FBench.RunAll;

  Assert.AreEqual('schreiben ATL-1 prio=N|lesen ATL-1|', FBench.Tracker.Calls);
  Assert.AreEqual('', FBench.Reloads);
  if ATaken then
  begin
    Assert.AreEqual('N', FBench.Row(cPrio).Text);
    Assert.AreEqual('', FBench.Row(cPrio).Problem);
  end
  else
  begin
    Assert.AreEqual('H', FBench.Row(cPrio).Text);
    Assert.AreEqual('Unklar', FBench.Row(cPrio).Problem);
  end;
end;

procedure TAtlasIssueFieldsWriteTests.UnreadFieldIsNotWritten;
begin
  FBench.Tracker.Sheet.Fields := Copy(FBench.Tracker.Sheet.Fields);
  FBench.Tracker.Sheet.Fields[1].Problem := 'Kein Leserecht';
  Pick(cLabels, 'A');
  FBench.RunAll;

  Assert.AreEqual('lesen ATL-1|', FBench.Tracker.Calls);
  Assert.AreEqual('Felder nicht geladen: Kein Leserecht', FBench.Row(cLabels).Problem);
end;

procedure TAtlasIssueFieldsWriteTests.PartlyTakenIsExplained;
begin
  FBench.Tracker.WriteResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 200, '');
  Pick(cPrio, 'N');
  FBench.RunAt(0);

  Assert.AreEqual('Der Tracker hat die Änderung nicht vollständig übernommen.', FBench.Row(cPrio).Problem);

  FBench.Tracker.Put(cPrio, 'L');
  FBench.RunAll;

  Assert.AreEqual('L', FBench.Row(cPrio).Text, 'zeigt, was jetzt gilt');
  Assert.AreEqual('Der Tracker hat die Änderung nicht vollständig übernommen.', FBench.Row(cPrio).Problem);
end;

procedure TAtlasIssueFieldsWriteTests.UncertainWriteWithoutAnswer;
begin
  FBench.Tracker.WriteResult := NoNetwork;
  FBench.Tracker.ReadResult := NoNetwork;
  Pick(cPrio, 'N');
  FBench.RunAll;

  Assert.AreEqual('schreiben ATL-1 prio=N|lesen ATL-1|', FBench.Tracker.Calls);
  Assert.AreEqual(TAtlasWorkflowMessages.WriteError(cIssue, NoNetwork), FBench.Row(cPrio).Problem);
  Assert.IsFalse(FBench.Row(cPrio).Locked);
end;

procedure TAtlasIssueFieldsWriteTests.UncertainWriteAfterReturningShowsTheReason(AHasToken: Boolean);
begin
  FBench.Tracker.WriteResult := NoNetwork;
  FBench.Tracker.ReadResult := NoNetwork;
  Pick(cPrio, 'N');
  FBench.Select(cOtherIssue);
  FBench.Select(cIssue);
  FBench.Fields.Load;

  Assert.AreEqual(cLoading, FBench.Row(cPrio).Hint, 'aus dem Zwischenspeicher');

  FBench.WithToken := AHasToken;
  FBench.RunAt(0);
  FBench.RunAll;

  if AHasToken then
  begin
    Assert.AreEqual(ReadProblem(TAtlasCiFetchError.Network), FBench.Row(cPrio).Hint);
  end
  else
  begin
    Assert.AreEqual(TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoToken), FBench.Row(cPrio).Hint);
  end;
  Assert.IsTrue(FBench.Row(cPrio).Locked);
end;

procedure TAtlasIssueFieldsWriteTests.CancelledReloadAfterTransition;
begin
  Pick(cState, 'fertig');
  FBench.RunAll;
  FBench.Select(cIssue);
  FBench.Fields.Failed('');

  Assert.AreEqual(TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NotLoaded), FBench.Row(cState).Hint);
  Assert.IsFalse(FBench.Row(cPrio).Locked);

  FBench.Fields.CatchUp;
  FBench.RunAll;

  Assert.IsFalse(FBench.Row(cState).Locked);
end;

procedure TAtlasIssueFieldsWriteTests.WrittenCommentIsNamed;
begin
  FBench.Tracker.WriteResult := Refusal('Version fehlt.');
  FBench.Tracker.WriteResult.CommentWritten := True;
  FBench.Comment := 'Eilt';
  FBench.Click(cState);
  FBench.ChooseWithComment(cState, 'fertig');
  FBench.RunAll;

  Assert.AreEqual('Version fehlt. Der Kommentar wurde schon geschrieben.', FBench.Row(cState).Problem);
  Assert.AreEqual('ATL-1|', FBench.Reloads, 'zeigt den Kommentar');

  FBench.Click(cState);
  FBench.ChooseWithComment(cState, 'fertig');

  Assert.AreEqual('', FBench.Offered, 'nicht noch einmal');
end;

procedure TAtlasIssueFieldsWriteTests.AnswerCountsAfterAnotherClick;
begin
  FBench.Click(cPrio);
  FBench.Click(cPoints);
  FBench.Choose(cPrio, 'N');
  FBench.RunAll;

  Assert.AreEqual('schreiben ATL-1 prio=N|', FBench.Tracker.Calls);
end;

procedure TAtlasIssueFieldsWriteTests.LateAnswerDoesNotHitTheNextIssue;
begin
  FBench.Click(cPrio);
  FBench.Show(cOtherIssue);
  FBench.Choose(cPrio, 'N');

  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueFieldsWriteTests.WritingClosesAnOpenPrompt;
var
  mClosed: Integer;
begin
  FBench.Click(cPrio);
  FBench.Click(cPoints);
  mClosed := FBench.View.Closed;
  FBench.Choose(cPrio, 'N');

  Assert.AreEqual(mClosed + 1, FBench.View.Closed);

  FBench.Submit(cPoints, '13');

  Assert.AreEqual(1, FBench.Pending, 'eine schon unterwegs befindliche Antwort zählt nicht');
end;

procedure TAtlasIssueFieldsWriteTests.ResultForThePreviousIssueIsDropped(ASucceeds: Boolean);
begin
  if not ASucceeds then
  begin
    FBench.Tracker.WriteResult := Refusal('Nein');
  end;
  Pick(cPrio, 'N');
  FBench.Select(cOtherIssue);
  FBench.Fields.Load;
  FBench.RunAt(1);

  Assert.IsFalse(FBench.Row(cPrio).Busy);

  FBench.RunAll;

  Assert.AreEqual('H', FBench.Row(cPrio).Text);
  Assert.AreEqual('', FBench.Row(cPrio).Problem);
  Assert.AreEqual('', FBench.Reloads);
  Assert.AreEqual('lesen ATL-2|schreiben ATL-1 prio=N|', FBench.Tracker.Calls);
end;

procedure TAtlasIssueFieldsWriteTests.ReturningFindsTheWrite;
begin
  Pick(cPrio, 'N');
  FBench.Select(cOtherIssue);
  FBench.Select(cIssue);

  Assert.IsTrue(FBench.Row(cPrio).Busy);

  FBench.RunAll;

  Assert.IsFalse(FBench.Row(cPrio).Busy);
  Assert.AreEqual('N', FBench.Row(cPrio).Text);
  Assert.AreEqual('ATL-1|', FBench.Reloads);
end;

procedure TAtlasIssueFieldsWriteTests.TransitionWaitsForTheNextRead;
begin
  Pick(cState, 'fertig');
  FBench.RunAll;

  Assert.AreEqual('schreiben ATL-1 state=fertig|', FBench.Tracker.Calls);
  Assert.IsTrue(FBench.Row(cState).Locked);
  Assert.IsFalse(FBench.Row(cPrio).Locked);

  FBench.Tracker.Put(cState, 'F');
  FBench.Show(cIssue);

  Assert.AreEqual('F', FBench.Row(cState).Text);
  Assert.IsFalse(FBench.Row(cState).Locked);
end;

procedure TAtlasIssueFieldsWriteTests.RunningReadDoesNotUndoTheWrite;
begin
  Pick(cPrio, 'N');
  FBench.Fields.Load;
  FBench.RunAt(0);
  FBench.RunAll;

  Assert.AreEqual('N', FBench.Row(cPrio).Text);
end;

procedure TAtlasIssueFieldsWriteTests.WithoutAccessTheReasonIsShown(AHasToken: Boolean);
var
  mExpected: string;
begin
  mExpected := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId.NoToken);
  if AHasToken then
  begin
    mExpected := TAtlasWorkflowMessages.WriteError(cIssue, NoNetwork);
  end;
  FBench.WithToken := AHasToken;
  FBench.Refuses := True;
  Pick(cPrio, 'N');

  Assert.AreEqual(mExpected, FBench.Row(cPrio).Problem);
  Assert.IsFalse(FBench.Row(cPrio).Busy);
  Assert.AreEqual('H', FBench.Row(cPrio).Text);
end;

procedure TAtlasIssueFieldsWriteTests.ExceptionIsNoSuccess(AReading: Boolean);
var
  mExpected: string;
begin
  FBench.Tracker.RaisesOn := 'schreiben';
  mExpected := TAtlasWorkflowMessages.WriteError(cIssue, NoNetwork);
  if AReading then
  begin
    FBench.Tracker.RaisesOn := 'lesen';
    mExpected := ReadProblem(TAtlasCiFetchError.Network);
  end;
  Pick(cLabels, 'A');
  FBench.RunAll;

  Assert.AreEqual(1, FBench.Failures);
  Assert.AreEqual(mExpected, FBench.Row(cLabels).Problem);
  Assert.AreEqual('A, B', FBench.Row(cLabels).Text);
  Assert.AreEqual('', FBench.Reloads);
end;

procedure TAtlasIssueFieldsWriteTests.WithoutReloadTheFieldsAreReadAgain;
begin
  FBench.WithReload := False;
  FBench.Restart;
  LoadLists(FBench);
  FBench.Tracker.Put(cPrio, 'N');
  Pick(cPrio, 'N');
  FBench.RunAll;

  Assert.AreEqual('schreiben ATL-1 prio=N|lesen ATL-1|', FBench.Tracker.Calls);
end;

{ TAtlasIssueFieldsDialogTests }

procedure TAtlasIssueFieldsDialogTests.Setup;
begin
  FBench := TAtlasIssueFieldsBench.Create;
  LoadLists(FBench);
end;

procedure TAtlasIssueFieldsDialogTests.TearDown;
begin
  FBench.Free;
  FBench := nil;
end;

procedure TAtlasIssueFieldsDialogTests.Ask(AProject: Boolean);
begin
  if AProject then
  begin
    FBench.Click(TAtlasIssueFieldIds.cProject);
    FBench.Choose(TAtlasIssueFieldIds.cProject, 'N');
  end
  else
  begin
    FBench.Click(cPrio);
    FBench.ChooseWithComment(cPrio, 'N');
  end;
end;

procedure TAtlasIssueFieldsDialogTests.ProjectChangesTheKey;
begin
  FBench.Tracker.NewKey := 'NEU-7';
  Ask(True);

  Assert.AreEqual('ATL-1 nach „N“ verschieben? Die Kennung ändert sich.|', FBench.Dialogs);

  FBench.RunAll;

  Assert.AreEqual('schreiben ATL-1 $project=N|', FBench.Tracker.Calls);
  Assert.AreEqual('NEU-7|', FBench.Reloads);
  Assert.IsTrue(FBench.Row(cPrio).Locked, 'unter der alten Kennung lässt sich nichts mehr ändern');
end;

procedure TAtlasIssueFieldsDialogTests.CommentGoesWithTheChange;
begin
  FBench.Comment := 'Eilt';
  Ask(False);
  FBench.RunAll;

  Assert.AreEqual('Kommentar zu „prio“|', FBench.Dialogs);
  Assert.AreEqual('schreiben ATL-1 prio=N „Eilt“|', FBench.Tracker.Calls);
end;

procedure TAtlasIssueFieldsDialogTests.CommentKeepsItsAudience;
begin
  FBench.DefaultGroup := 'Team A';
  FBench.Comment := 'Eilt';
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Audience.Offer(TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
      FBench.Audience.Select(2);
      FBench.Fields.Failed('Zeitlimit.');
    end;
  Ask(False);
  FBench.Show(cIssue);
  FBench.DuringDialog := nil;
  Ask(False);
  FBench.RunAll;

  Assert.Contains(FBench.Tracker.Calls, 'schreiben ATL-1 prio=N „Eilt“ für Team B|');

  FBench.Tracker.Calls := '';
  FBench.Click(cPrio);
  FBench.RunAll;
  FBench.ChooseWithComment(cPrio, 'H');
  FBench.RunAll;

  Assert.Contains(FBench.Tracker.Calls, 'schreiben ATL-1 prio=H „Eilt“ für Team A|');
end;

procedure TAtlasIssueFieldsDialogTests.KeptAudienceFollowsTheProject;
begin
  FBench.Comment := 'Eilt';
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Audience.Offer(TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
      FBench.Fields.Failed('Zeitlimit.');
    end;
  Ask(False);
  FBench.DuringDialog := nil;
  FBench.DefaultGroup := 'Team A';
  FBench.Show(cIssue);
  Ask(False);
  FBench.RunAll;

  Assert.Contains(FBench.Tracker.Calls, 'schreiben ATL-1 prio=N „Eilt“ für Team A|');
  Assert.AreEqual<Integer>(2, Length(FBench.Audience.Rows), 'Für alle, Team A');
end;

procedure TAtlasIssueFieldsDialogTests.CancelledWritesNothing(AProject: Boolean);
begin
  FBench.Agrees := False;
  FBench.Comment := 'Eilt';
  Ask(AProject);

  Assert.AreNotEqual('', FBench.Dialogs);
  Assert.AreEqual(0, FBench.Pending);
  Assert.IsFalse(FBench.Row(cPrio).Busy);
end;

procedure TAtlasIssueFieldsDialogTests.MissingDialogWritesNothing(AProject: Boolean);
begin
  FBench.WithDialogs := False;
  FBench.Restart;
  LoadLists(FBench);
  Ask(AProject);

  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueFieldsDialogTests.AnotherIssueDuringTheDialog(AProject: Boolean);
begin
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Show(cOtherIssue);
    end;
  Ask(AProject);
  FBench.RunAll;

  Assert.AreEqual('lesen ATL-2|', FBench.Tracker.Calls);
  Assert.IsFalse(FBench.Row(cPrio).Busy);
  Assert.AreEqual('', FBench.Reloads);
end;

procedure TAtlasIssueFieldsDialogTests.ThereAndBackDuringTheDialog(AProject: Boolean);
begin
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Select(cOtherIssue);
      FBench.Select(cIssue);
    end;
  Ask(AProject);

  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueFieldsDialogTests.StopDuringTheDialog(AProject: Boolean);
var
  mShown: Integer;
begin
  mShown := 0;
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Fields.Stop;
      mShown := FBench.View.Shown;
    end;
  Ask(AProject);

  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual(mShown, FBench.View.Shown);
end;

procedure TAtlasIssueFieldsDialogTests.RefreshDuringTheDialog(AProject: Boolean);
begin
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Show(cIssue);
    end;
  Ask(AProject);
  FBench.RunAll;

  Assert.Contains(FBench.Tracker.Calls, 'lesen ATL-1|schreiben ATL-1 ');
  Assert.AreEqual('ATL-1|', FBench.Reloads);
end;

procedure TAtlasIssueFieldsDialogTests.AnotherWriteDuringTheDialog;
begin
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Click(cPoints);
      FBench.Submit(cPoints, '13');
    end;
  Ask(False);

  Assert.AreEqual(1, FBench.Pending);

  FBench.RunAll;

  Assert.AreEqual('schreiben ATL-1 points=13|', FBench.Tracker.Calls);
end;

procedure TAtlasIssueFieldsDialogTests.LockedDuringTheDialogIsExplained;
begin
  FBench.Comment := 'Eilt';
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Fields.Failed('Zeitlimit.');
    end;
  Ask(False);

  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual(
    'Änderung nicht gesendet: Zeitlimit. Der Kommentar steht beim nächsten „Mit Kommentar …“ wieder da.',
    FBench.Row(cPrio).Problem);

  Ask(True);
  FBench.Show(cIssue);
  FBench.DuringDialog := nil;
  Ask(False);

  Assert.AreEqual('Eilt', FBench.Offered);

  FBench.RunAll;
  FBench.Click(cPrio);
  FBench.RunAll;
  FBench.ChooseWithComment(cPrio, 'H');

  Assert.AreEqual('', FBench.Offered, 'gesendet');
end;

procedure TAtlasIssueFieldsDialogTests.ForeignValuesDuringTheDialogSurvive;
begin
  FBench.DuringDialog :=
    procedure
    begin
      FBench.Tracker.Put(cLabels, 'ABC');
      FBench.Show(cIssue);
    end;
  FBench.Click(cLabels);
  FBench.ChooseWithComment(cLabels, 'A,D');
  FBench.RunAll;

  Assert.Contains(FBench.Tracker.Calls, 'schreiben ATL-1 labels=ACD|');
end;

{ TAtlasIssueFieldsLifeTests }

procedure TAtlasIssueFieldsLifeTests.Setup;
begin
  FBench := TAtlasIssueFieldsBench.Create;
end;

procedure TAtlasIssueFieldsLifeTests.TearDown;
begin
  FBench.Free;
  FBench := nil;
end;

procedure TAtlasIssueFieldsLifeTests.NewWindowShowsTheState;
begin
  FBench.Show(cIssue);
  FBench.Click(cPoints);
  FBench.NewWindow;
  FBench.Fields.Wire(FBench.Window);
  FBench.Submit(cPoints, '13');

  Assert.IsTrue(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);
  Assert.AreEqual(cFieldCount, Integer(Length(FBench.View.Rows)));
  Assert.AreEqual(0, FBench.Pending);

  FBench.Click(cPoints);

  Assert.AreEqual(1, FBench.View.Prompts);
end;

procedure TAtlasIssueFieldsLifeTests.WorksWithoutAWindow;
begin
  FBench.Window := nil;
  FBench.Fields.Wire(nil);
  FBench.Show(cIssue);
  FBench.NewWindow;
  FBench.Fields.Wire(FBench.Window);

  Assert.AreEqual('H', FBench.Row(cPrio).Text);
end;

procedure TAtlasIssueFieldsLifeTests.NothingBeforeTheFirstIssue;
begin
  FBench.Fields.Load;
  FBench.Fields.Failed('Zeitlimit');
  FBench.Click(cPrio);
  FBench.Choose(cPrio, 'N');

  Assert.IsFalse(TAtlasIssueFlag.Fields in FBench.Window.GetFlags);
  Assert.AreEqual(0, FBench.View.Shown);
  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueFieldsLifeTests.StopEndsEverything;
var
  mShown, mClosed: Integer;
begin
  FBench.Show(cIssue);
  FBench.Fields.Load;
  FBench.Click(cPrio);
  FBench.Fields.Stop;

  Assert.AreEqual(2, FBench.Cancels, 'Felder und Werteliste abgebrochen');

  mShown := FBench.View.Shown;
  mClosed := FBench.View.Closed;
  FBench.RunAll;
  FBench.Click(cPoints);
  FBench.Search('a');
  FBench.Choose(cPrio, 'N');
  FBench.Fields.Start;
  FBench.Fields.Load;
  FBench.Fields.Failed('Zeitlimit');
  FBench.Fields.Wire(FBench.Window);
  FBench.Show(cOtherIssue);
  FBench.Fields.Stop;

  Assert.AreEqual(mShown, FBench.View.Shown);
  Assert.AreEqual(mClosed, FBench.View.Closed);
  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueFieldsLifeTests.WriteEndsSilentlyAfterStop;
var
  mShown: Integer;
begin
  LoadLists(FBench);
  FBench.Click(cPrio);
  FBench.Choose(cPrio, 'N');
  FBench.Cancels := 0;
  FBench.Fields.Stop;
  mShown := FBench.View.Shown;
  FBench.RunAll;

  Assert.AreEqual(0, FBench.Cancels, 'halb geschrieben wäre schlimmer');
  Assert.AreEqual('schreiben ATL-1 prio=N|', FBench.Tracker.Calls);
  Assert.AreEqual(mShown, FBench.View.Shown);
  Assert.AreEqual('', FBench.Reloads);
end;

procedure TAtlasIssueFieldsLifeTests.StartPrunesTheCache;
var
  mFolder, mFile: string;
begin
  mFolder := TPath.Combine(FBench.Folder, 'tracker');
  TDirectory.CreateDirectory(mFolder);
  mFile := TPath.Combine(mFolder, 'ALT-1.fields');
  TFile.WriteAllText(mFile, 'unlesbar', TEncoding.UTF8);
  FBench.Fields.Start;

  Assert.IsTrue(TFile.Exists(mFile), 'nicht im Hauptthread');

  FBench.RunAll;

  Assert.IsFalse(TFile.Exists(mFile));
end;

{ TAtlasIssueFieldsLockTests }

procedure TAtlasIssueFieldsLockTests.Setup;
begin
  FBench := TAtlasIssueFieldsBench.Create;
  LoadLists(FBench);
end;

procedure TAtlasIssueFieldsLockTests.TearDown;
begin
  FBench.Free;
  FBench := nil;
end;

procedure TAtlasIssueFieldsLockTests.LockField(const AFieldId: string);
begin
  FBench.LockedId := AFieldId;
  FBench.Fields.UpdateLocks;
end;

procedure TAtlasIssueFieldsLockTests.RowFollowsTheRights;
begin
  LockField(cPrio);

  Assert.IsTrue(FBench.Row(cPrio).Locked);
  Assert.AreEqual('Kein Recht an ATL-1', FBench.Row(cPrio).Hint);
  Assert.AreEqual('H', FBench.Row(cPrio).Text);
  Assert.IsFalse(FBench.Row(cPoints).Locked);

  LockField('');

  Assert.IsFalse(FBench.Row(cPrio).Locked);
  Assert.AreEqual(0, FBench.Pending);
end;

procedure TAtlasIssueFieldsLockTests.LockedFieldDoesNotOpen;
var
  mPrompts: Integer;
begin
  LockField(cPrio);
  mPrompts := FBench.View.Prompts;
  FBench.Click(cPrio);

  Assert.AreEqual(mPrompts, FBench.View.Prompts);

  FBench.Click(cPoints);

  Assert.AreEqual(mPrompts + 1, FBench.View.Prompts);
end;

procedure TAtlasIssueFieldsLockTests.LockClosesTheOpenChoice;
var
  mClosed: Integer;
begin
  FBench.Click(cPrio);
  mClosed := FBench.View.Closed;
  LockField(cPrio);

  Assert.AreEqual(mClosed + 1, FBench.View.Closed);

  FBench.Choose(cPrio, 'N');

  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual('H', FBench.Row(cPrio).Text);
end;

procedure TAtlasIssueFieldsLockTests.OtherChoiceStaysOpen;
var
  mClosed: Integer;
begin
  FBench.Click(cPoints);
  mClosed := FBench.View.Closed;
  LockField(cPrio);

  Assert.AreEqual(mClosed, FBench.View.Closed);

  FBench.Submit(cPoints, '13');

  Assert.AreEqual(1, FBench.Pending);
end;

procedure TAtlasIssueFieldsLockTests.WithoutCommentRightNoDialog;
begin
  FBench.Comment := 'Eilt';
  FBench.CommentLocked := True;
  FBench.Click(cPrio);
  Assert.AreEqual('', FBench.View.Prompt.CommentCaption);
  FBench.ChooseWithComment(cPrio, 'N');

  Assert.AreEqual(0, FBench.Pending);
  Assert.AreEqual('', FBench.Dialogs, 'kein Text, der dann nicht hinausgeht');
  Assert.Contains(FBench.Row(cPrio).Problem, 'Kein Kommentar an ATL-1');

  FBench.Click(cPrio);
  FBench.Choose(cPrio, 'N');
  Assert.AreEqual(1, FBench.Pending, 'ohne Kommentar geht die Änderung hinaus');
end;

procedure TAtlasIssueFieldsLockTests.CommentRightLostDuringTheDialog;
begin
  FBench.Comment := 'Eilt';
  FBench.DuringDialog :=
    procedure
    begin
      FBench.CommentLocked := True;
    end;
  FBench.Click(cPrio);
  FBench.ChooseWithComment(cPrio, 'N');

  Assert.AreEqual(0, FBench.Pending);
  Assert.Contains(FBench.Row(cPrio).Problem, 'Kein Kommentar an ATL-1');
end;

procedure TAtlasIssueFieldsLockTests.RightLostDuringTheDialog;
begin
  FBench.Comment := 'Eilt';
  FBench.DuringDialog :=
    procedure
    begin
      LockField(cPrio);
    end;
  FBench.Click(cPrio);
  FBench.ChooseWithComment(cPrio, 'N');

  Assert.AreEqual(0, FBench.Pending);
  Assert.Contains(FBench.Row(cPrio).Problem, 'Kein Recht an ATL-1');
end;

procedure TAtlasIssueFieldsLockTests.NothingToFollow;
var
  mShown: Integer;
begin
  FBench.Window := nil;
  mShown := FBench.View.Shown;
  LockField(cPrio);

  Assert.AreEqual(mShown, FBench.View.Shown, 'ohne Fenster');

  FBench.NewWindow;
  FBench.Fields.Wire(FBench.Window);

  Assert.IsTrue(FBench.Row(cPrio).Locked, 'ein neues Fenster kennt die Sperre');

  FBench.Fields.Stop;
  mShown := FBench.View.Shown;
  LockField('');

  Assert.AreEqual(mShown, FBench.View.Shown, 'nach Stop');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldsReadTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldsWriteTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldsDialogTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldsLifeTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldsLockTests);

end.
