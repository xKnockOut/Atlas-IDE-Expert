unit Atlas.IDE.Tracker.Issues.Hosting.TimeDialog.Tests;

// Tests des Dialogs „… buchen?“ (#1267) und der Liste offener Buchungen:
// Frage und gerundete Dauer, Buchung aus den Feldern, ungültige Dauer,
// Fehler im Dialog ohne Wiederholung, Zeiterfassung aus, GitHub ohne
// Kommentar nur lokal, Verwerfen und die Zeilen der Liste.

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
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  System.DateUtils,
  Vcl.Controls,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Localization.Strings,  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.EndDialog,
  Atlas.IDE.Tracker.Issues.Hosting.TimeDialog,
  Atlas.IDE.Tracker.Issues.Hosting.TimeList,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Texts;

function Day: TDateTime;
begin
  Result := EncodeDate(2026, 10, 28);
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

end.
