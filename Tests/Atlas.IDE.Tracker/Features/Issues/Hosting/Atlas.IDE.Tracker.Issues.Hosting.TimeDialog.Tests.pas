unit Atlas.IDE.Tracker.Issues.Hosting.TimeDialog.Tests;

// Tests des Dialogs „… buchen?“ (#1267) und der Liste offener Buchungen:
// Frage und gerundete Dauer, Buchung aus den Feldern, ungültige Dauer,
// Fehler im Dialog ohne Wiederholung, Zeiterfassung aus, GitHub ohne
// Kommentar nur lokal, Verwerfen und die Zeilen der Liste. Rechte (#2437):
// „Buchen“ bzw. „Als Kommentar senden“ gesperrt und wieder frei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerTimeDialogTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure QuestionAndRoundedDuration;
    [Test]
    procedure ItemFromFields;
    [Test]
    procedure InvalidDurationBooksNothing;
    /// <summary>Fehler bleiben im Dialog, nichts wird wiederholt; Erfolg schließt mit „gebucht“.</summary>
    [Test]
    procedure BookShowsErrorThenSucceeds;
    [Test]
    procedure TrackingOffLocksBook;
    /// <summary>GitHub: ohne Häkchen nur lokal als gebucht, mit Häkchen als Kommentar gesendet.</summary>
    [Test]
    procedure CommentModeOnlyWithCheck;
    [Test]
    procedure DiscardAndLater;
    [Test]
    procedure ListRowText;
    /// <summary>Ohne Lader für die Woche gibt es keine Reiter; die Liste ist gefüllt.</summary>
    [Test]
    procedure ListWithoutWeekHasNoTabs;
    /// <summary>Beide Reiter erscheinen erst beim Zeigen, vorn steht „Offen“, die Woche ist noch nicht geladen.
    /// </summary>
    [Test]
    procedure ListShowsTabsOnShow;
    /// <summary>„Diese Woche“ lädt beim ersten Wechsel; Buchen und Verwerfen sind dort gesperrt.</summary>
    [Test]
    procedure WeekTabLoadsAndLocksButtons;
    /// <summary>Ohne offene Zeit steht gleich „Diese Woche“ vorn und lädt.</summary>
    [Test]
    procedure WeekComesFirstWithoutOpenTime;
    /// <summary>#2437: Ohne Recht ist „Buchen“ gesperrt (Schloss, Tooltip, Hinweiszeile, Klick, Enter); mit Recht
    /// geht alles wieder.</summary>
    [Test]
    procedure MissingRightLocksBook;
    /// <summary>#2437: Die Fehlerzeile und „Wird gebucht …“ bleiben stehen, wenn Rechte gelesen werden.</summary>
    [Test]
    procedure LockKeepsNotes;
    /// <summary>#2437: Zeiterfassung aus bleibt aus, auch wenn das Recht kommt.</summary>
    [Test]
    procedure TrackingOffOutlivesLock;
    /// <summary>#2437: GitHub ohne Recht zum Kommentieren: nur das Häkchen ist gesperrt, lokal vermerken geht.
    /// </summary>
    [Test]
    procedure CommentLockKeepsLocalBooking;
    /// <summary>#2437: Häkchen schon gesetzt, wenn die Sperre kommt: nichts wird still nur lokal vermerkt.</summary>
    [Test]
    procedure LateCommentLockBlocksChecked;
    /// <summary>#2437: Während der Buchung gibt auch ein neu gelesenes Recht nichts frei; ohne Sperre lässt das Häkchen
    /// die Fehlerzeile stehen.</summary>
    [Test]
    procedure RightsLeaveSendingLocked;
    /// <summary>#4594: Rechte und Arbeitstypen kommen auch nach dem Schließen.</summary>
    [Test]
    procedure ViewSurvivesTheDialog;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  System.DateUtils,
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.Tests.DialogSmoke,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Localization.Strings,  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.TimeDialog,
  Atlas.IDE.Tracker.Issues.Hosting.TimeList,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.Vcl.Controls.ControlLocks;

const
  /// <summary>Grund einer Sperre (#2437).</summary>
  cReason = 'Kein Recht in ATL';

type
  /// <summary>Buchungsweg der Tests: zählt und hält die Antwort zurück.</summary>
  TBooker = class
  private
    /// <summary>Wie oft gebucht wurde.</summary>
    FCalls: Integer;
    /// <summary>Antwort der letzten Buchung.</summary>
    FPending: TAtlasTrackerSendDone;
  public
    /// <summary>Dialog für 30 Minuten auf ATL-123 mit diesem Buchungsweg.</summary>
    function Open(AMode: TAtlasTimeBookMode): TAtlasTrackerTimeDialog;
  end;

type
  /// <summary>Zählt, wie oft der Reiter „Diese Woche“ lädt.</summary>
  TWeekLoads = class
  private
    FCount: Integer;
  public
    /// <summary>Lader, der nur zählt; die Antwort bleibt aus.</summary>
    function Loader: TAtlasTimeWeekOpen;
    /// <summary>So oft wurde geladen.</summary>
    property Count: Integer read FCount;
  end;

function TWeekLoads.Loader: TAtlasTimeWeekOpen;
begin
  Result :=
    procedure(const AView: IAtlasTimeWeekView)
    begin
      Inc(FCount);
    end;
end;

/// <summary>Eine offene Zeit: 85 Minuten auf ATL-123.</summary>
function OneOpen: TArray<TAtlasTimeOpen>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Issue := TAtlasTimeIssue.Create('youtrack', 'https://yt.beispiel.de', 'ATL', 'ATL-123');
  Result[0].Seconds := 85 * 60;
end;

/// <summary>Wechsel auf den Reiter AIndex wie durch einen Klick.</summary>
procedure ClickTab(APages: TPageControl; AIndex: Integer);
begin
  APages.ActivePageIndex := AIndex;
  APages.OnChange(APages);
end;

function Day: TDateTime;
begin
  Result := EncodeDate(2026, 10, 28);
end;

{ TBooker }

function TBooker.Open(AMode: TAtlasTimeBookMode): TAtlasTrackerTimeDialog;
begin
  Result := TAtlasTrackerTimeDialog.CreateDialog(nil, TAtlasTimeRequest.Create('ATL-123', 30 * 60, 5, Day, '', AMode));
  Result.OnBook :=
    procedure(const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone)
    begin
      Inc(FCalls);
      FPending := ADone;
    end;
end;

{ TAtlasTrackerTimeDialogTests }

procedure TAtlasTrackerTimeDialogTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTrackerTimeDialogTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasTrackerTimeDialogTests.QuestionAndRoundedDuration;
var
  mDialog: TAtlasTrackerTimeDialog;
begin
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, TAtlasTimeRequest.Create('ATL-123', 87 * 60, 5, Day,
    'Parser repariert', TAtlasTimeBookMode.WorkItem));
  try
    Assert.AreEqual('1 h 25 min auf ATL-123 buchen?', mDialog.Parts.Question.Caption);
    Assert.AreEqual('1:25', mDialog.Parts.Duration.Text, 'auf 5 Minuten gerundet');
    Assert.AreEqual('Parser repariert', mDialog.Parts.Text.Text);
    Assert.AreEqual(Ord(TAtlasTimeDecision.Later), Ord(mDialog.Decision), 'ohne Klick: später');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.ItemFromFields;
var
  mDialog: TAtlasTrackerTimeDialog;
  mItem: TAtlasTrackerWorkItem;
begin
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, TAtlasTimeRequest.Create('ATL-123', 60 * 60, 5, Day, '',
    TAtlasTimeBookMode.WorkItem));
  try
    mDialog.SetWorkTypes(TArray<string>.Create('Entwicklung', 'Test'));
    mDialog.Parts.Duration.Text := '1 h 30 min';
    mDialog.Parts.WorkType.Value := ' Entwicklung ';
    mDialog.Parts.Text.Text := 'Zeile 1'#13#10'Zeile 2';
    Assert.IsTrue(mDialog.Item(mItem));
    Assert.AreEqual(90, mItem.Minutes);
    Assert.AreEqual('Entwicklung', mItem.WorkType);
    Assert.AreEqual('Zeile 1'#10'Zeile 2', mItem.Text);
    Assert.IsTrue(SameDate(Day, mItem.Date));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.InvalidDurationBooksNothing;
var
  mDialog: TAtlasTrackerTimeDialog;
  mCalls: Integer;
begin
  mCalls := 0;
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, TAtlasTimeRequest.Create('ATL-123', 30 * 60, 5, Day, '',
    TAtlasTimeBookMode.WorkItem));
  try
    mDialog.OnBook :=
      procedure(const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone)
      begin
        Inc(mCalls);
      end;
    mDialog.Parts.Duration.Text := 'viel';
    mDialog.Parts.Book.Click;
    Assert.AreEqual(0, mCalls);
    Assert.AreEqual(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookInvalid), mDialog.Parts.Note.Caption);
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.BookShowsErrorThenSucceeds;
var
  mDialog: TAtlasTrackerTimeDialog;
  mCalls: Integer;
  mPending: TAtlasTrackerSendDone;
  mBooked: TAtlasTrackerWorkItem;
  mRequest: TAtlasTimeRequest;
begin
  mCalls := 0;
  mPending := nil;
  mRequest := TAtlasTimeRequest.Create('ATL-123', 85 * 60, 5, Day, 'Text', TAtlasTimeBookMode.WorkItem);
  mRequest.ErrorText :=
    function(const AResult: TAtlasTrackerWriteResult): string
    begin
      Result := TAtlasWorkflowMessages.WriteError('ATL-123', AResult);
    end;
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, mRequest);
  try
    mDialog.OnBook :=
      procedure(const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone)
      begin
        Inc(mCalls);
        mBooked := AItem;
        mPending := ADone;
      end;
    mDialog.Parts.Book.Click;
    Assert.AreEqual(1, mCalls);
    Assert.AreEqual(85, mBooked.Minutes);
    Assert.IsTrue(mDialog.Sending);
    Assert.IsFalse(mDialog.Parts.Later.Enabled, 'während der Buchung nicht schließen');
    mDialog.Parts.Book.Click;
    Assert.AreEqual(1, mCalls, 'keine zweite Buchung');
    mPending(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
    Assert.IsFalse(mDialog.Sending);
    Assert.AreEqual('Keine Schreibrechte für ATL-123 (403).', mDialog.Parts.Note.Caption);
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'Dialog bleibt offen');
    Assert.AreEqual(1, mCalls, 'nichts wird wiederholt');
    mDialog.Parts.Book.Click;
    Assert.AreEqual(2, mCalls);
    mPending(TAtlasTrackerWriteResult.Ok);
    Assert.IsTrue(mDialog.Sent);
    Assert.AreEqual(Ord(TAtlasTimeDecision.Booked), Ord(mDialog.Decision));
    Assert.AreEqual(85, mDialog.BookedItem.Minutes);
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerTimeDialogTests.TrackingOffLocksBook;
var
  mDialog: TAtlasTrackerTimeDialog;
  mPending: TAtlasTrackerSendDone;
begin
  mPending := nil;
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, TAtlasTimeRequest.Create('ATL-123', 30 * 60, 5, Day, '',
    TAtlasTimeBookMode.WorkItem));
  try
    mDialog.OnBook :=
      procedure(const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone)
      begin
        mPending := ADone;
      end;
    mDialog.IsTrackingOff :=
      function(const AResult: TAtlasTrackerWriteResult): Boolean
      begin
        Result := AResult.Status = 400;
      end;
    mDialog.Parts.Book.Click;
    mPending(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'Time tracking is disabled'));
    Assert.IsTrue(mDialog.TrackingOff);
    Assert.IsFalse(mDialog.Parts.Book.Enabled);
    Assert.AreEqual(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookOff), mDialog.Parts.Note.Caption);
    Assert.IsTrue(mDialog.Parts.Later.Enabled, 'Später bleibt');
    Assert.IsTrue(mDialog.Parts.Discard.Enabled, 'Verwerfen bleibt');
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerTimeDialogTests.CommentModeOnlyWithCheck;
var
  mDialog: TAtlasTrackerTimeDialog;
  mCalls: Integer;
begin
  mCalls := 0;
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, TAtlasTimeRequest.Create('#753', 45 * 60, 5, Day, '',
    TAtlasTimeBookMode.Comment));
  try
    mDialog.OnBook :=
      procedure(const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone)
      begin
        Inc(mCalls);
        ADone(TAtlasTrackerWriteResult.Ok);
      end;
    Assert.IsFalse(mDialog.Parts.AsComment.Checked, 'Vorgabe aus');
    mDialog.Parts.Book.Click;
    Assert.AreEqual(0, mCalls, 'ohne Häkchen nichts gesendet');
    Assert.AreEqual(Ord(TAtlasTimeDecision.Booked), Ord(mDialog.Decision));
    Assert.IsFalse(mDialog.Sent, 'nur lokal vermerkt');
  finally
    mDialog.Free;
  end;
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, TAtlasTimeRequest.Create('#753', 45 * 60, 5, Day, '',
    TAtlasTimeBookMode.Comment));
  try
    mDialog.OnBook :=
      procedure(const AItem: TAtlasTrackerWorkItem; const ADone: TAtlasTrackerSendDone)
      begin
        Inc(mCalls);
        ADone(TAtlasTrackerWriteResult.Ok);
      end;
    mDialog.Parts.AsComment.Checked := True;
    mDialog.Parts.Book.Click;
    Assert.AreEqual(1, mCalls, 'mit Häkchen als Kommentar');
    Assert.IsTrue(mDialog.Sent);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.DiscardAndLater;
var
  mDialog: TAtlasTrackerTimeDialog;
begin
  mDialog := TAtlasTrackerTimeDialog.CreateDialog(nil, TAtlasTimeRequest.Create('ATL-123', 30 * 60, 5, Day, '',
    TAtlasTimeBookMode.WorkItem));
  try
    Assert.AreEqual(Integer(mrCancel), Integer(mDialog.Parts.Later.ModalResult));
    Assert.IsTrue(mDialog.Parts.Later.Cancel, 'Esc = Später');
    mDialog.Parts.Discard.Click;
    Assert.AreEqual(Ord(TAtlasTimeDecision.Discarded), Ord(mDialog.Decision));
    Assert.AreEqual(Integer(mrAbort), Integer(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.ListRowText;
var
  mItem: TAtlasTimeOpen;
  mText: string;
begin
  mItem.Issue := TAtlasTimeIssue.Create('youtrack', 'https://yt.beispiel.de', 'ATL', 'ATL-123');
  mItem.Seconds := 85 * 60;
  mItem.FirstDay := Trunc(Day) - 1;
  mItem.LastDay := Trunc(Day);
  mText := TAtlasTrackerTimeListDialog.RowText(mItem);
  Assert.IsTrue(mText.StartsWith('ATL-123 · 1 h 25 min · '), mText);
  Assert.IsTrue(mText.Contains(DateToStr(Day - 1)) and mText.Contains(DateToStr(Day)), mText);
  mItem.FirstDay := mItem.LastDay;
  Assert.AreEqual('ATL-123 · 1 h 25 min · ' + DateToStr(Day), TAtlasTrackerTimeListDialog.RowText(mItem));
end;

procedure TAtlasTrackerTimeDialogTests.ListWithoutWeekHasNoTabs;
var
  mDialog: TAtlasTrackerTimeListDialog;
begin
  mDialog := TAtlasTrackerTimeListDialog.CreateDialog(nil, OneOpen, nil);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsTrue(mDialog.Pages = nil, 'keine Reiter');
    Assert.IsTrue(mDialog.WeekPanel = nil, 'keine Woche');
    Assert.IsTrue(mDialog.List.Parent = mDialog, 'die Liste steht im Dialog selbst');
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count));
    Assert.IsTrue(mDialog.BookButton.Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.ListShowsTabsOnShow;
var
  mLoads: TWeekLoads;
  mDialog: TAtlasTrackerTimeListDialog;
begin
  mDialog := nil;
  mLoads := TWeekLoads.Create;
  try
    mDialog := TAtlasTrackerTimeListDialog.CreateDialog(nil, OneOpen, mLoads.Loader());
    Assert.IsTrue(mDialog.Pages <> nil, 'mit Reitern');
    Assert.AreEqual(2, Integer(mDialog.Pages.PageCount));
    Assert.IsFalse(mDialog.Pages.Pages[0].TabVisible, 'vor dem Zeigen kein Reiter');
    Assert.IsFalse(mDialog.Pages.Pages[1].TabVisible, 'vor dem Zeigen kein Reiter');
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsTrue(mDialog.Pages.Pages[0].TabVisible and mDialog.Pages.Pages[1].TabVisible, 'beide sichtbar');
    Assert.AreEqual('Offen', mDialog.Pages.Pages[0].Caption);
    Assert.AreEqual('Diese Woche', mDialog.Pages.Pages[1].Caption);
    Assert.AreEqual(0, Integer(mDialog.Pages.ActivePageIndex), 'vorn steht „Offen“');
    Assert.AreEqual(1, Integer(mDialog.List.Items.Count));
    Assert.IsTrue(mDialog.BookButton.Enabled and mDialog.DiscardButton.Enabled);
    Assert.AreEqual(0, mLoads.Count, 'geladen wird erst auf dem Reiter');
  finally
    mDialog.Free;
    mLoads.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.WeekTabLoadsAndLocksButtons;
var
  mLoads: TWeekLoads;
  mDialog: TAtlasTrackerTimeListDialog;
begin
  mDialog := nil;
  mLoads := TWeekLoads.Create;
  try
    mDialog := TAtlasTrackerTimeListDialog.CreateDialog(nil, OneOpen, mLoads.Loader());
    TAtlasDialogSmoke.Realize(mDialog);
    ClickTab(mDialog.Pages, 1);
    Assert.AreEqual(1, mLoads.Count);
    Assert.AreEqual('Lade …', mDialog.WeekPanel.Summary.Caption);
    Assert.IsFalse(mDialog.BookButton.Enabled, 'Buchen gesperrt');
    Assert.IsFalse(mDialog.DiscardButton.Enabled, 'Verwerfen gesperrt');
    mDialog.BookButton.Click;
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'die Eingabetaste bucht dort nichts');
    ClickTab(mDialog.Pages, 0);
    Assert.IsTrue(mDialog.BookButton.Enabled and mDialog.DiscardButton.Enabled, 'auf „Offen“ wieder frei');
    ClickTab(mDialog.Pages, 1);
    Assert.AreEqual(1, mLoads.Count, 'nur einmal geladen');
  finally
    mDialog.Free;
    mLoads.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.WeekComesFirstWithoutOpenTime;
var
  mLoads: TWeekLoads;
  mDialog: TAtlasTrackerTimeListDialog;
begin
  mDialog := nil;
  mLoads := TWeekLoads.Create;
  try
    mDialog := TAtlasTrackerTimeListDialog.CreateDialog(nil, nil, mLoads.Loader());
    Assert.AreEqual(0, mLoads.Count, 'nicht schon beim Anlegen');
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(1, Integer(mDialog.Pages.ActivePageIndex), 'vorn steht „Diese Woche“');
    Assert.AreEqual(1, mLoads.Count);
    Assert.IsFalse(mDialog.BookButton.Enabled);
  finally
    mDialog.Free;
    mLoads.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.MissingRightLocksBook;
var
  mBooker: TBooker;
  mDialog: TAtlasTrackerTimeDialog;
  mCaption: string;
begin
  mBooker := TBooker.Create;
  mDialog := mBooker.Open(TAtlasTimeBookMode.WorkItem);
  try
    mCaption := string(mDialog.Parts.Book.Caption);
    mDialog.SetLock(cReason);
    Assert.IsFalse(mDialog.Parts.Book.Enabled);
    Assert.AreEqual(TAtlasControlLocks.LockedCaption(mCaption, cReason), string(mDialog.Parts.Book.Caption));
    Assert.AreEqual(cReason, mDialog.Parts.Book.Hint);
    Assert.AreEqual(cReason, string(mDialog.Parts.Note.Caption), 'Hinweiszeile');
    Assert.IsTrue(mDialog.Parts.Later.Default and not mDialog.Parts.Book.Default, 'Enter: später');
    mDialog.Parts.Book.OnClick(mDialog.Parts.Book);
    Assert.AreEqual(0, mBooker.FCalls, 'Klick bucht nicht');
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'offen');
    Assert.IsTrue(mDialog.Parts.Later.Enabled and mDialog.Parts.Discard.Enabled and mDialog.Parts.Duration.Enabled,
      'der Rest bleibt');
    mDialog.SetLock('');
    Assert.IsTrue(mDialog.Parts.Book.Enabled);
    Assert.AreEqual(mCaption, string(mDialog.Parts.Book.Caption));
    Assert.AreEqual('', string(mDialog.Parts.Note.Caption));
    Assert.IsTrue(mDialog.Parts.Book.Default and not mDialog.Parts.Later.Default, 'Enter: buchen');
    mDialog.Parts.Book.Click;
    Assert.AreEqual(1, mBooker.FCalls);
  finally
    mDialog.Free;
    mBooker.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.LockKeepsNotes;
var
  mBooker: TBooker;
  mDialog: TAtlasTrackerTimeDialog;
begin
  mBooker := TBooker.Create;
  mDialog := mBooker.Open(TAtlasTimeBookMode.WorkItem);
  try
    mDialog.SetOffCheck(nil);
    mDialog.Parts.Duration.Text := 'viel';
    mDialog.Parts.Book.Click;
    mDialog.SetLock('');
    Assert.AreEqual(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookInvalid), string(mDialog.Parts.Note.Caption),
      'nichts geändert: Fehlerzeile bleibt');
    mDialog.Parts.Duration.Text := '0:30';
    mDialog.Parts.Book.Click;
    mDialog.SetLock(cReason);
    Assert.AreEqual(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookSending), string(mDialog.Parts.Note.Caption),
      'während der Buchung');
    mBooker.FPending(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
    Assert.IsFalse(mDialog.Parts.Book.Enabled, 'danach gesperrt');
    Assert.AreEqual(cReason, mDialog.Parts.Book.Hint);
    mDialog.SetLock('');
    Assert.IsTrue(mDialog.Parts.Book.Enabled);
  finally
    mDialog.Free;
    mBooker.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.TrackingOffOutlivesLock;
var
  mBooker: TBooker;
  mDialog: TAtlasTrackerTimeDialog;
begin
  mBooker := TBooker.Create;
  mDialog := mBooker.Open(TAtlasTimeBookMode.WorkItem);
  try
    mDialog.SetTrackingOff;
    mDialog.SetLock(cReason);
    mDialog.SetLock('');
    Assert.IsFalse(mDialog.Parts.Book.Enabled);
    Assert.IsTrue(mDialog.Parts.Later.Default and not mDialog.Parts.Book.Default);
    Assert.AreEqual(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookOff), string(mDialog.Parts.Note.Caption));
  finally
    mDialog.Free;
    mBooker.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.CommentLockKeepsLocalBooking;
var
  mBooker: TBooker;
  mDialog: TAtlasTrackerTimeDialog;
begin
  mBooker := TBooker.Create;
  mDialog := mBooker.Open(TAtlasTimeBookMode.Comment);
  try
    mDialog.SetLock(cReason);
    Assert.IsFalse(mDialog.Parts.AsComment.Enabled);
    Assert.AreEqual(cReason, mDialog.Parts.AsComment.Hint);
    Assert.IsTrue(mDialog.Parts.Book.Enabled, 'lokal vermerken');
    Assert.AreEqual(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookLocalOnly), string(mDialog.Parts.Note.Caption));
    mDialog.SetLock('');
    Assert.IsTrue(mDialog.Parts.AsComment.Enabled, 'wieder frei');
    Assert.AreEqual('', mDialog.Parts.AsComment.Hint);
    mDialog.SetLock(cReason);
    mDialog.Parts.Book.Click;
    Assert.AreEqual(0, mBooker.FCalls);
    Assert.AreEqual(Ord(TAtlasTimeDecision.Booked), Ord(mDialog.Decision));
  finally
    mDialog.Free;
    mBooker.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.LateCommentLockBlocksChecked;
var
  mBooker: TBooker;
  mDialog: TAtlasTrackerTimeDialog;
begin
  mBooker := TBooker.Create;
  mDialog := mBooker.Open(TAtlasTimeBookMode.Comment);
  try
    mDialog.Parts.AsComment.Checked := True;
    mDialog.SetLock(cReason);
    Assert.IsFalse(mDialog.Parts.Book.Enabled, 'Kommentar geht nicht');
    Assert.AreEqual(cReason, string(mDialog.Parts.Note.Caption));
    Assert.IsTrue(mDialog.Parts.AsComment.Enabled, 'Häkchen lässt sich entfernen');
    mDialog.Parts.Book.OnClick(mDialog.Parts.Book);
    Assert.AreEqual(Ord(TAtlasTimeDecision.Later), Ord(mDialog.Decision));
    mDialog.Parts.AsComment.Checked := False;
    Assert.IsTrue(mDialog.Parts.Book.Enabled, 'lokal vermerken');
    Assert.IsFalse(mDialog.Parts.AsComment.Enabled);
    Assert.AreEqual(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookLocalOnly), string(mDialog.Parts.Note.Caption));
  finally
    mDialog.Free;
    mBooker.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.RightsLeaveSendingLocked;
var
  mBooker: TBooker;
  mDialog: TAtlasTrackerTimeDialog;
  mError: string;
begin
  mBooker := TBooker.Create;
  mDialog := mBooker.Open(TAtlasTimeBookMode.Comment);
  try
    mDialog.Parts.AsComment.Checked := True;
    mDialog.Parts.Book.Click;
    Assert.AreEqual(1, mBooker.FCalls);
    mDialog.SetLock(cReason);
    mDialog.SetLock('');
    Assert.IsFalse(mDialog.Parts.Book.Enabled, 'Buchen');
    Assert.IsFalse(mDialog.Parts.AsComment.Enabled, 'Häkchen');
    mBooker.FPending(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
    Assert.IsTrue(mDialog.Parts.Book.Enabled, 'nach dem Fehler wieder frei');
    Assert.IsTrue(mDialog.Parts.AsComment.Enabled, 'nach dem Fehler wieder frei');
    mError := string(mDialog.Parts.Note.Caption);
    Assert.AreNotEqual(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeBookLocalOnly), mError);
    mDialog.Parts.AsComment.Checked := False;
    Assert.AreEqual(mError, string(mDialog.Parts.Note.Caption), 'der Fehler bleibt lesbar');
  finally
    mDialog.Free;
    mBooker.Free;
  end;
end;

procedure TAtlasTrackerTimeDialogTests.ViewSurvivesTheDialog;
var
  mBooker: TBooker;
  mDialog: TAtlasTrackerTimeDialog;
  mView: TAtlasTimeBookDialogView;
  mHold: IAtlasTimeBookView;
begin
  mBooker := TBooker.Create;
  try
    mDialog := mBooker.Open(TAtlasTimeBookMode.WorkItem);
    try
      mView := TAtlasTimeBookDialogView.Create(mDialog);
      mHold := mView;
      mHold.SetLock(cReason);
      Assert.IsFalse(mDialog.Parts.Book.Enabled, 'solange er offen ist, geht alles durch');
      mView.Forget;
    finally
      mDialog.Free;
    end;
    mHold.SetLock('');
    mHold.SetWorkTypes(nil);
    mHold.SetTrackingOff;
    mHold.SetOffCheck(nil);
    mHold := nil;
  finally
    mBooker.Free;
  end;
  Assert.IsTrue(TAtlasTrackerTimeDialog.GetInterfaceEntry(IAtlasTimeBookView) = nil,
    'nie das Formular selbst herausgeben');
end;

end.
