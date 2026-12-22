unit Atlas.IDE.Tracker.Issues.Hosting.EndDialog.Tests;

// Tests des Dialogs „ATL-123 beenden“ (#1266) und der Klappliste mit Eingabe
// von Hand: Vorschläge und Vorgabe des Zielzustands, Änderung aus den
// Feldern, „Senden“ ohne etwas zu schreiben, Fehler im Dialog mit dem Text
// des Trackers (400/401/403/404, Zeitlimit) und die Zeile der Meldungsansicht;
// unter einer Zustandsmaschine (#2122) nur die erlaubten Übergänge; Zeit- und
// Feldzeilen, Schrittanzeige, Fortsetzen und „Feld hinzufügen“ (#2123); größer
// ziehen (#2131); Abschnitt „Abschluss“ mit Schließgrund unter GitHub (#2135).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerEndDialogTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ValueBoxKeepsTextWithoutWindow;
    [Test]
    procedure StateChoicesAndDefault;
    [Test]
    procedure ChangeFromFields;
    [Test]
    procedure SendWithoutWorkWritesNothing;
    /// <summary>Fehler bleiben im Dialog, nichts wird wiederholt; Erfolg schließt mit der Änderung.</summary>
    [Test]
    procedure SendShowsErrorThenSucceeds;
    [Test]
    procedure ErrorTexts;
    [Test]
    procedure SummaryText;
    [Test]
    procedure TransitionsUnderStateMachine;
    [Test]
    procedure SummaryTextWithTransition;
    [Test]
    procedure TimeAndFieldRows;
    [Test]
    procedure StepsAndEndSummary;
    /// <summary>Ablehnung nennt ein nicht gezeigtes Feld: „Feld hinzufügen“, Geschriebenes bleibt gesperrt.</summary>
    [Test]
    procedure RejectionOffersMissingField;
    [Test]
    procedure GrowsWithWindow;
    /// <summary>Vier Möglichkeiten, Vorbelegung nach dem Zustand, Beschriftung von „Senden“ (#2135).</summary>
    [Test]
    procedure CloseSectionFollowsState;
    /// <summary>Duplikat ohne gültiges Original sendet nicht; unbekanntes Original meldet der Lauf (#2135).</summary>
    [Test]
    procedure DuplicateNeedsOriginal;
    [Test]
    procedure SummaryTextWithClose;
    /// <summary>Status im Projekt (#2134): eigene Zeile statt des Zustands, Grund bei fehlender Option.</summary>
    [Test]
    procedure ProjectStatusInOwnLine;
    /// <summary>Hinweise (#2644) stehen über den Schritten, der Dialog wird höher und sendet trotzdem.</summary>
    [Test]
    procedure NotesAboveSteps;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.EndSteps,
  Atlas.IDE.Tracker.Issues.Workflow,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.ValueBox,
  Atlas.IDE.Tracker.Issues.Hosting.EndDialog,
  Atlas.IDE.Tracker.Issues.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.Core.Tracker.TestSupport;

function Options(const AEndStates: string): TAtlasTrackerSyncOptions;
begin
  Result := TAtlasTrackerSyncOptions.Create(True, 'Status', '').WithStart('In Arbeit', False, '').WithEnd(AEndStates, '');
end;

/// <summary>ARequest mit den Regeln des Roots (wie in der IDE).</summary>
function WithRules(const ARequest: TAtlasTrackerEndRequest): TAtlasTrackerEndRequest;
begin
  Result := ARequest;
  Result.Rules := TAtlasEndRules.Create;
end;

function NewGitHubDialog(const AKey: string; const AOptions: TAtlasTrackerSyncOptions;
  const AComment: string): TAtlasTrackerEndDialog;
var
  mRequest: TAtlasTrackerEndRequest;
begin
  mRequest := TAtlasTrackerEndRequest.Create(AKey, AOptions, AComment);
  mRequest.CloseReasons := True;
  Result := TAtlasTrackerEndDialog.CreateDialog(nil, WithRules(mRequest));
end;

function NewDialog(const AKey: string; const AOptions: TAtlasTrackerSyncOptions;
  const AComment: string): TAtlasTrackerEndDialog;
begin
  Result := TAtlasTrackerEndDialog.CreateDialog(nil, WithRules(TAtlasTrackerEndRequest.Create(AKey, AOptions,
    AComment)));
end;

{ TAtlasTrackerEndDialogTests }

procedure TAtlasTrackerEndDialogTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTrackerEndDialogTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasTrackerEndDialogTests.ValueBoxKeepsTextWithoutWindow;
var
  mBox: TAtlasValueBox;
begin
  mBox := TAtlasValueBox.Create(nil);
  try
    mBox.Value := ' In Arbeit ';
    mBox.SetValues(TArray<string>.Create('Offen', 'In Arbeit'));
    Assert.AreEqual('In Arbeit', mBox.Value, 'ohne Fenster, ohne Leerraum außen');
    Assert.AreEqual(2, Integer(Length(mBox.Values)));
    Assert.AreEqual<TComboBoxStyle>(csDropDown, mBox.Style, 'Eingabe von Hand');
  finally
    mBox.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.StateChoicesAndDefault;
var
  mChoices: TArray<string>;
  mDialog: TAtlasTrackerEndDialog;
begin
  mChoices := TAtlasTrackerEndTexts.StateChoices(Options('Zur Prüfung, Erledigt'));
  Assert.AreEqual(3, Integer(Length(mChoices)));
  Assert.AreEqual('Zustand nicht ändern', mChoices[0]);
  Assert.AreEqual('Zur Prüfung', mChoices[1]);
  mDialog := NewDialog('ATL-123', Options('Zur Prüfung, Erledigt'), 'Text');
  try
    Assert.AreEqual('ATL-123 beenden', mDialog.Caption);
    Assert.AreEqual('Zur Prüfung', mDialog.Parts.State.Value, 'Vorgabe: der erste Zielzustand');
    // Werte vom Tracker kommen hinter die eingestellten, ohne doppelte.
    mDialog.SetStates(TArray<string>.Create('erledigt', 'Offen'));
    Assert.AreEqual(4, Integer(Length(mDialog.Parts.State.Values)));
    Assert.AreEqual('Offen', mDialog.Parts.State.Values[3]);
    mDialog.SetUsers(TArray<string>.Create('anna', 'bert'));
    Assert.AreEqual(2, Integer(Length(mDialog.Parts.Assignee.Values)));
  finally
    mDialog.Free;
  end;
  mDialog := NewDialog('ATL-1', Options(''), '');
  try
    Assert.AreEqual('Zustand nicht ändern', mDialog.Parts.State.Value, 'ohne Zielzustände');
    Assert.IsFalse(mDialog.Parts.HandOver.Checked);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.ChangeFromFields;
var
  mDialog: TAtlasTrackerEndDialog;
  mChange: TAtlasTrackerWrite;
begin
  mDialog := NewDialog('ATL-123', Options('Erledigt'), 'Erledigt in x.'#10'abc1234 y');
  try
    Assert.AreEqual('Erledigt in x.'#13#10'abc1234 y', mDialog.Parts.Comment.Text, 'Zeilen für das Memo');
    mDialog.Parts.Assignee.Value := 'anna';
    mDialog.Parts.HandOver.Checked := True;
    mChange := mDialog.Change;
    Assert.AreEqual('Erledigt', mChange.State);
    Assert.AreEqual('Status', mChange.StateField);
    Assert.AreEqual('In Arbeit', mChange.PreviousState);
    Assert.AreEqual('Erledigt in x.'#10'abc1234 y', mChange.Comment, 'Zeilen mit #10 an den Tracker');
    Assert.AreEqual(Ord(TAtlasTrackerAssign.User), Ord(mChange.Assign));
    Assert.AreEqual('anna', mChange.Assignee);
    // „Zustand nicht ändern“ und ohne Häkchen: nur der Kommentar.
    mDialog.Parts.State.Value := 'Zustand nicht ändern';
    mDialog.Parts.HandOver.Checked := False;
    mChange := mDialog.Change;
    Assert.AreEqual('', mChange.State);
    Assert.AreEqual(Ord(TAtlasTrackerAssign.Keep), Ord(mChange.Assign));
    // Zustand von Hand eingetragen.
    mDialog.Parts.State.Value := 'Wartet auf Kunde';
    Assert.AreEqual('Wartet auf Kunde', mDialog.Change.State);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.SendWithoutWorkWritesNothing;
var
  mDialog: TAtlasTrackerEndDialog;
  mCalls: Integer;
begin
  mCalls := 0;
  mDialog := NewDialog('ATL-1', Options(''), '');
  try
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        Inc(mCalls);
      end;
    mDialog.Parts.Send.Click;
    Assert.AreEqual(0, mCalls, 'nichts zu schreiben');
    Assert.IsTrue(mDialog.Sent);
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.SendShowsErrorThenSucceeds;
var
  mDialog: TAtlasTrackerEndDialog;
  mCalls: Integer;
  mPending: TAtlasTrackerEndDone;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mCalls := 0;
  mPending := nil;
  mDialog := NewDialog('ATL-123', Options('Erledigt'), 'Fertig');
  try
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        Inc(mCalls);
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Send.Click;
    Assert.AreEqual(1, mCalls);
    Assert.IsTrue(mDialog.Sending);
    Assert.IsFalse(mDialog.Parts.Cancel.Enabled, 'während des Sendens kein Abbrechen');
    Assert.IsFalse(mDialog.Parts.Send.Enabled);
    mDialog.Parts.Send.Click;
    Assert.AreEqual(1, mCalls, 'kein zweites Senden');
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
    mPending(mProgress);
    Assert.IsFalse(mDialog.Sending);
    Assert.IsFalse(mDialog.Sent);
    Assert.AreEqual('Keine Schreibrechte für ATL-123 (403).', mDialog.Parts.Note.Caption);
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'Dialog bleibt offen');
    Assert.AreEqual(1, mCalls, 'nichts wird wiederholt');
    mDialog.Parts.Send.Click;
    Assert.AreEqual(2, mCalls, 'erneut erst nach Klick');
    mProgress := Default(TAtlasTrackerEndProgress);
    mProgress.CommentDone := True;
    mProgress.TransitionDone := True;
    mProgress.Outcome := TAtlasTrackerWriteResult.Ok;
    mPending(mProgress);
    Assert.IsTrue(mDialog.Sent);
    Assert.AreEqual('Erledigt', mDialog.SentChange.State);
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerEndDialogTests.ErrorTexts;
begin
  Assert.AreEqual('', TAtlasWorkflowMessages.WriteError('ATL-1', TAtlasTrackerWriteResult.Ok));
  Assert.AreEqual('Keine Schreibrechte für ATL-123 (403).', TAtlasWorkflowMessages.WriteError('ATL-123',
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, '')));
  Assert.AreEqual('Zugang für ATL-123 abgelehnt (401): Token prüfen.', TAtlasWorkflowMessages.WriteError('ATL-123',
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 401, '')));
  Assert.AreEqual('ATL-123 nicht gefunden (404).', TAtlasWorkflowMessages.WriteError('ATL-123',
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, 404, '')));
  Assert.AreEqual('Der Tracker lehnt die Änderung an ATL-123 ab (400). Antwort des Trackers: Unknown state',
    TAtlasWorkflowMessages.WriteError('ATL-123', TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400,
    'Unknown state')), 'mit dem Text des Trackers');
  Assert.AreEqual('Der Tracker antwortet nicht (Zeitlimit).', TAtlasWorkflowMessages.WriteError('ATL-1',
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '')));
  Assert.AreEqual('Tracker nicht erreichbar.', TAtlasWorkflowMessages.WriteError('ATL-1',
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '')));
  Assert.AreEqual('Kein Tracker oder kein Token für dieses Projekt.', TAtlasWorkflowMessages.WriteError('ATL-1',
    TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '')));
end;

procedure TAtlasTrackerEndDialogTests.SummaryText;
var
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWrite.Empty;
  Assert.AreEqual('', TAtlasWorkflowMessages.SummaryText(mChange));
  mChange.State := 'In Arbeit';
  mChange.Assign := TAtlasTrackerAssign.Me;
  mChange.Comment := 'x';
  Assert.AreEqual('Zustand „In Arbeit“, mir zugewiesen, Kommentar', TAtlasWorkflowMessages.SummaryText(mChange));
  mChange := TAtlasTrackerWrite.Empty;
  mChange.Assign := TAtlasTrackerAssign.User;
  mChange.Assignee := 'anna';
  Assert.AreEqual('an anna übergeben', TAtlasWorkflowMessages.SummaryText(mChange));
end;

procedure TAtlasTrackerEndDialogTests.TransitionsUnderStateMachine;
var
  mDialog: TAtlasTrackerEndDialog;
  mChange: TAtlasTrackerWrite;
begin
  mDialog := NewDialog('ATL-2052', Options('Behoben, Offen'), 'Fertig');
  try
    mDialog.SetStates(TArray<string>.Create('Neu', 'Zurückgestellt', 'Behoben'));
    mDialog.SetRules(NamedRules('offen'));
    Assert.AreEqual('Übergang (ab „In Bearbeitung“):', mDialog.Parts.StateLabel.Caption);
    Assert.AreEqual(4, Integer(Length(mDialog.Parts.State.Values)), 'nur „nicht ändern“ und die Übergänge');
    Assert.AreEqual('Zustand nicht ändern', mDialog.Parts.State.Values[0]);
    Assert.AreEqual('Zur Prüfung geben', mDialog.Parts.State.Values[1]);
    Assert.AreEqual('Zurückstellen', mDialog.Parts.State.Values[2], 'Kennung "zurueckgestellt" verrät kein Ziel');
    Assert.AreEqual('Abbrechen → Offen', mDialog.Parts.State.Values[3], 'Ziel über die Kennung');
    Assert.AreEqual('Abbrechen → Offen', mDialog.Parts.State.Value, '„Behoben“ geht nicht, „Offen“ schon');
    Assert.AreEqual('„Behoben“ ist ab „In Bearbeitung“ nicht erlaubt.', mDialog.Parts.Note.Caption);
    mChange := mDialog.Change;
    Assert.AreEqual('offen', mChange.Transition.Id);
    Assert.AreEqual('82-11', mChange.FieldId);
    Assert.AreEqual('', mChange.State, 'kein Befehl mit dem Wert');
    Assert.AreEqual('Fertig', mChange.Comment);
    mDialog.Parts.State.Value := 'Zur Prüfung geben';
    Assert.AreEqual('review', mDialog.Change.Transition.Id);
    mDialog.Parts.State.Value := 'Zustand nicht ändern';
    Assert.AreEqual('', mDialog.Change.Transition.Id);
    Assert.AreEqual('', mDialog.Change.State);
    // Von Hand: Name eines Übergangs wird zum Übergang, Unbekanntes geht als Wert hinaus.
    mDialog.Parts.State.Value := 'zurückstellen';
    Assert.AreEqual('zurueckgestellt', mDialog.Change.Transition.Id);
    mDialog.Parts.State.Value := 'Wartet';
    Assert.AreEqual('', mDialog.Change.Transition.Id);
    Assert.AreEqual('Wartet', mDialog.Change.State);
  finally
    mDialog.Free;
  end;
  // Ohne Zustandsmaschine bleibt die Liste der Zustände.
  mDialog := NewDialog('ATL-1', Options('Erledigt'), '');
  try
    mDialog.SetRules(Default(TAtlasTrackerStateRules));
    Assert.AreEqual('Erledigt', mDialog.Parts.State.Value);
    Assert.AreEqual('Erledigt', mDialog.Change.State);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.SummaryTextWithTransition;
var
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWrite.Empty;
  mChange.Transition := TAtlasTrackerTransition.Create('start', 'Beginnen');
  mChange.Assign := TAtlasTrackerAssign.Me;
  Assert.AreEqual('Übergang „Beginnen“, mir zugewiesen', TAtlasWorkflowMessages.SummaryText(mChange));
  Assert.AreEqual('Übergang „Beginnen“ → In Bearbeitung, mir zugewiesen',
    TAtlasWorkflowMessages.SummaryText(mChange, 'In Bearbeitung'));
end;

function EndRequest(ASeconds: Int64): TAtlasTrackerEndRequest;
begin
  Result := TAtlasTrackerEndRequest.Create('ATL-2052',
    Options('Erledigt').WithEndSteps('Behoben in Version, Ursache', True), 'Fertig');
  Result.Time := TAtlasTrackerEndTime.Create(ASeconds, 1, EncodeDate(2026, 11, 12), 'abc1234 Fix');
  Result.Rules := TAtlasEndRules.Create;
end;

procedure TAtlasTrackerEndDialogTests.TimeAndFieldRows;
var
  mDialog: TAtlasTrackerEndDialog;
  mPlan: TAtlasTrackerEndPlan;
begin
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(5100));
  try
    Assert.IsNotNull(mDialog.Parts.BookTime, 'Abschnitt „Zeit“');
    Assert.IsTrue(mDialog.Parts.BookTime.Checked);
    Assert.AreEqual('1:25', mDialog.Parts.Duration.Text);
    Assert.AreEqual(2, Integer(Length(mDialog.Parts.Fields)));
    Assert.AreEqual('Behoben in Version', mDialog.Parts.Fields[0].Name);
    Assert.AreEqual('Behoben in Version:', mDialog.Parts.Fields[0].Caption.Caption);
    mDialog.Rows.SetWorkTypes(TArray<string>.Create('Entwicklung', 'Test'));
    mDialog.Parts.WorkType.Value := 'Entwicklung';
    mDialog.Rows.SetFieldValues('behoben in version', TArray<string>.Create('2.1.0', '2.0.1'));
    Assert.AreEqual(2, Integer(Length(mDialog.Parts.Fields[0].Box.Values)));
    mDialog.Parts.Fields[0].Box.Value := '2.1.0';
    Assert.IsTrue(mDialog.Plan(mPlan));
    Assert.AreEqual(85, mPlan.Time.Minutes);
    Assert.AreEqual('Entwicklung', mPlan.Time.WorkType);
    Assert.AreEqual(1, Integer(Length(mPlan.Fields)), 'leeres Feld „Ursache“ entfällt');
    Assert.AreEqual('2.1.0', mPlan.Fields[0].Value);
    Assert.AreEqual('Erledigt', mPlan.Change.State);
    mDialog.Parts.Duration.Text := 'bald';
    Assert.IsFalse(mDialog.Plan(mPlan), 'ungültige Dauer');
    mDialog.Parts.BookTime.Checked := False;
    Assert.IsTrue(mDialog.Plan(mPlan));
    Assert.AreEqual(0, mPlan.Time.Minutes, 'abgewählt: keine Buchung');
    mDialog.Rows.SetTimeOff;
    Assert.IsFalse(mDialog.Parts.BookTime.Enabled, 'Zeiterfassung im Projekt aus');
  finally
    mDialog.Free;
  end;
  // Ohne erfasste Zeit kein Abschnitt.
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    Assert.IsNull(mDialog.Parts.BookTime);
    Assert.IsTrue(mDialog.Plan(mPlan));
    Assert.AreEqual(0, mPlan.Time.Minutes);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.NotesAboveSteps;
var
  mPlain, mDialog: TAtlasTrackerEndDialog;
  mRequest: TAtlasTrackerEndRequest;
  mPlan: TAtlasTrackerEndPlan;
begin
  mPlain := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    Assert.AreEqual(0, Integer(Length(mPlain.Parts.Notes)));
    mRequest := EndRequest(0);
    mRequest.Notes := TArray<string>.Create('Punkte mit rotem Test: „A“', 'Punkte ohne Test: „B“');
    mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, mRequest);
    try
      Assert.AreEqual(2, Integer(Length(mDialog.Parts.Notes)));
      Assert.AreEqual('Punkte mit rotem Test: „A“', mDialog.Parts.Notes[0].Caption);
      Assert.IsTrue(mDialog.Parts.Notes[0].Top < mDialog.Parts.Notes[1].Top, 'Reihenfolge');
      Assert.IsTrue(mDialog.Parts.Notes[1].Top < mDialog.Parts.Steps.Parent.Top, 'über den Schritten');
      Assert.IsTrue(mDialog.ClientHeight > mPlain.ClientHeight, 'Platz für die Hinweise');
      Assert.IsTrue(mDialog.Parts.Send.Enabled, 'hält nichts auf');
      Assert.IsTrue(mDialog.Plan(mPlan));
    finally
      mDialog.Free;
    end;
  finally
    mPlain.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.StepsAndEndSummary;
var
  mChange: TAtlasTrackerWrite;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mChange := TAtlasTrackerWrite.Empty;
  mChange.Comment := 'Fertig';
  mChange.State := 'Erledigt';
  mPlan := TAtlasTrackerEndPlan.Create(mChange);
  mPlan.Time := TAtlasTrackerWorkItem.Create(85, EncodeDate(2026, 11, 12), '', '');
  mPlan.AddField('Ursache', 'Tippfehler');
  mProgress := TAtlasTrackerEndProgress.Empty;
  Assert.AreEqual('1 Zeit   2 Felder   3 Kommentar   4 Zustand',
    TAtlasTrackerEndTexts.StepsText(mPlan, mProgress));
  mProgress.TimeBooked := True;
  mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'x'));
  Assert.AreEqual('✓ 1 Zeit   ✗ 2 Felder   3 Kommentar   4 Zustand',
    TAtlasTrackerEndTexts.StepsText(mPlan, mProgress));
  Assert.AreEqual('Zeit 1 h 25 min gebucht', TAtlasWorkflowMessages.EndSummary(mPlan, mProgress));
  mProgress.FieldsDone := [mPlan.Fields[0].Key];
  mProgress.CommentDone := True;
  mProgress.TransitionDone := True;
  Assert.AreEqual('Zeit 1 h 25 min gebucht, Felder Ursache, Zustand „Erledigt“, Kommentar',
    TAtlasWorkflowMessages.EndSummary(mPlan, mProgress));
  // Unter einer Zustandsmaschine heißt der letzte Schritt „Übergang“; ohne Zeit fällt er weg.
  mChange.State := '';
  mChange.Transition := TAtlasTrackerTransition.Create('review', 'Zur Prüfung geben');
  mPlan := TAtlasTrackerEndPlan.Create(mChange);
  Assert.AreEqual('1 Kommentar   2 Übergang', TAtlasTrackerEndTexts.StepsText(mPlan,
    TAtlasTrackerEndProgress.Empty));
end;

procedure TAtlasTrackerEndDialogTests.RejectionOffersMissingField;
var
  mDialog: TAtlasTrackerEndDialog;
  mPending: TAtlasTrackerEndDone;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mCalls: Integer;
begin
  mPending := nil;
  mCalls := 0;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    mDialog.Rows.SetKnownFields(TArray<string>.Create('Status', 'Behoben in Version', 'Ursache', 'Notiz'));
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        Inc(mCalls);
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Send.Click;
    // Kommentar geschrieben, Übergang abgelehnt mit dem Text der Workflow-Regel.
    mProgress.CommentDone := True;
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400,
      'Bitte Notiz setzen, bevor das Issue zur Prüfung geht.'));
    mPending(mProgress);
    Assert.IsFalse(mDialog.Sent);
    Assert.AreEqual('✓ 1 Kommentar   ✗ 2 Zustand', mDialog.Parts.Steps.Caption);
    Assert.IsTrue(mDialog.Parts.Comment.ReadOnly, 'Geschriebenes gesperrt');
    Assert.IsTrue(mDialog.Parts.AddField.Visible);
    Assert.AreEqual('Feld „Notiz“ hinzufügen', mDialog.Parts.AddField.Caption);
    Assert.EndsWith('Feld „Notiz“ ergänzen und erneut senden.', mDialog.Parts.Note.Caption);
    mDialog.Parts.AddField.Click;
    Assert.IsFalse(mDialog.Parts.AddField.Visible);
    Assert.AreEqual(3, Integer(Length(mDialog.Parts.Fields)));
    Assert.AreEqual('Notiz', mDialog.Parts.Fields[2].Name);
    mDialog.Parts.Fields[2].Box.Value := 'geprüft';
    mDialog.Parts.Send.Click;
    Assert.AreEqual(2, mCalls);
    Assert.IsTrue(mProgress.CommentDone, 'Fortschritt geht mit');
    Assert.AreEqual('geprüft', mPlan.Fields[0].Value);
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerEndDialogTests.GrowsWithWindow;
const
  cMore = 120;
var
  mDialog: TAtlasTrackerEndDialog;
  mStateWidth, mEditorHeight, mSendTop: Integer;
begin
  mDialog := NewDialog('ATL-1', Options('Erledigt'), '');
  try
    Assert.AreEqual<TFormBorderStyle>(bsSizeable, mDialog.BorderStyle);
    Assert.AreEqual(mDialog.Height, Integer(mDialog.Constraints.MinHeight), 'kleiner als gebaut geht nicht');
    mStateWidth := mDialog.Parts.State.Width;
    mEditorHeight := mDialog.Parts.Editor.Height;
    mSendTop := mDialog.Parts.Send.Parent.Top;
    mDialog.Width := mDialog.Width + mDialog.ScaleValue(cMore);
    mDialog.Height := mDialog.Height + mDialog.ScaleValue(cMore);
    Assert.AreEqual(mStateWidth + mDialog.ScaleValue(cMore), mDialog.Parts.State.Width, 'Zielzustand breiter');
    Assert.AreEqual(mDialog.Parts.State.Width, mDialog.Parts.Assignee.Width, 'Zuständig gleich breit');
    Assert.AreEqual(mEditorHeight + mDialog.ScaleValue(cMore), mDialog.Parts.Editor.Height, 'Kommentar höher');
    Assert.AreEqual(mSendTop + mDialog.ScaleValue(cMore), mDialog.Parts.Send.Parent.Top, 'Knöpfe bleiben unten');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.CloseSectionFollowsState;
var
  mDialog: TAtlasTrackerEndDialog;
begin
  mDialog := NewDialog('ATL-1', Options('Erledigt'), '');
  try
    Assert.IsNull(mDialog.Parts.CloseCompleted, 'ohne Schließgründe kein Abschnitt');
    Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.ByState, mDialog.Change.Close);
  finally
    mDialog.Free;
  end;
  mDialog := NewGitHubDialog('#7', Options('Erledigt'), 'Fertig.');
  try
    Assert.IsTrue(mDialog.Parts.CloseCompleted.Checked, 'Erledigt-Zustand: erledigt');
    Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.Completed, mDialog.Change.Close);
    Assert.IsFalse(mDialog.Parts.DuplicateOf.Enabled);
    Assert.AreEqual('Senden', mDialog.Parts.Send.Caption);
    mDialog.Parts.Close.Choose(TAtlasTrackerClose.NotPlanned);
    Assert.IsTrue(mDialog.Parts.CloseNotPlanned.Checked);
    Assert.IsFalse(mDialog.Parts.CloseCompleted.Checked);
    Assert.AreEqual('Als nicht geplant schließen', mDialog.Parts.Send.Caption);
    Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.NotPlanned, mDialog.Change.Close);
    mDialog.Parts.Close.Choose(TAtlasTrackerClose.Duplicate);
    Assert.IsTrue(mDialog.Parts.DuplicateOf.Enabled);
    Assert.AreEqual('Als Duplikat schließen', mDialog.Parts.Send.Caption);
    mDialog.Parts.DuplicateOf.Text := '418';
    Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.Duplicate, mDialog.Change.Close);
    Assert.AreEqual('#418', mDialog.Change.DuplicateOf);
    mDialog.Parts.Close.Choose(TAtlasTrackerClose.KeepOpen);
    Assert.AreEqual('', mDialog.Change.State, 'offen lassen nimmt den Erledigt-Zustand zurück');
  finally
    mDialog.Free;
  end;
  mDialog := NewGitHubDialog('#7', Options('Zur Prüfung'), '');
  try
    Assert.IsTrue(mDialog.Parts.CloseKeepOpen.Checked, 'anderer Zustand: offen lassen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.DuplicateNeedsOriginal;
var
  mDialog: TAtlasTrackerEndDialog;
  mCalls: Integer;
  mPending: TAtlasTrackerEndDone;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mCalls := 0;
  mPending := nil;
  mDialog := NewGitHubDialog('#7', Options('Erledigt'), '');
  try
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        Inc(mCalls);
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Close.Choose(TAtlasTrackerClose.Duplicate);
    mDialog.Parts.Send.Click;
    Assert.AreEqual(0, mCalls, 'ohne Original');
    Assert.AreEqual('Bitte das Original angeben (z. B. #123), nicht das Issue selbst.', mDialog.Parts.Note.Caption);
    mDialog.Parts.DuplicateOf.Text := '#7';
    mDialog.Parts.Send.Click;
    Assert.AreEqual(0, mCalls, 'nicht das Issue selbst');
    mDialog.Parts.DuplicateOf.Text := '#999';
    mDialog.Parts.Send.Click;
    Assert.AreEqual(1, mCalls);
    Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.Duplicate, mPlan.Change.Close);
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, 404, ''));
    mProgress.DuplicateMissing := True;
    mPending(mProgress);
    Assert.AreEqual('Das Original #999 gibt es im Repository nicht.', mDialog.Parts.Note.Caption);
    Assert.IsFalse(mDialog.Sent);
    Assert.IsTrue(mDialog.Parts.CloseDuplicate.Enabled, 'nichts geschrieben: Abschluss bleibt änderbar');
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerEndDialogTests.SummaryTextWithClose;
var
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWorkflow.WithClose(TAtlasTrackerWrite.CommentOnly('x'), TAtlasTrackerClose.Duplicate,
    '#418', '');
  Assert.AreEqual('als Duplikat von #418 geschlossen, Kommentar', TAtlasWorkflowMessages.SummaryText(mChange));
  mChange := TAtlasTrackerWorkflow.WithClose(TAtlasTrackerWrite.Empty, TAtlasTrackerClose.NotPlanned, '', '');
  Assert.AreEqual('als nicht geplant geschlossen', TAtlasWorkflowMessages.SummaryText(mChange));
  mChange := TAtlasTrackerWorkflow.WithClose(TAtlasTrackerWrite.Empty, TAtlasTrackerClose.Completed, '', '');
  Assert.AreEqual('geschlossen', TAtlasWorkflowMessages.SummaryText(mChange));
end;

procedure TAtlasTrackerEndDialogTests.ProjectStatusInOwnLine;
var
  mChange: TAtlasTrackerWrite;
  mResult: TAtlasTrackerWriteResult;
  mLines: TArray<string>;
begin
  mChange := TAtlasTrackerWrite.Empty;
  mChange.State := 'In Progress';
  mChange.Assign := TAtlasTrackerAssign.Me;
  mResult := TAtlasTrackerWriteResult.Ok;
  mResult.Project.Project := 'Atlas 2.1';
  mResult.Project.Before := 'Todo';
  mResult.Project.After := 'In Progress';
  mLines := TAtlasWorkflowMessages.StartLines('#7', mChange, mResult);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.IsFalse(mLines[0].Contains('In Progress'), mLines[0]);
  Assert.AreEqual('#7: Status im Projekt „Atlas 2.1“ Todo → In Progress', mLines[1]);
  // Nur der Zustand: allein die Zeile zum Projekt.
  mChange.Assign := TAtlasTrackerAssign.Keep;
  Assert.AreEqual(1, Integer(Length(TAtlasWorkflowMessages.StartLines('#7', mChange, mResult))));
  // Ohne Projekt wie bisher: der Zustand steht in der Zeile.
  mLines := TAtlasWorkflowMessages.StartLines('#7', mChange, TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.IsTrue(mLines[0].Contains('In Progress'), mLines[0]);
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, '');
  mResult.Project.Project := 'Atlas 2.1';
  mResult.Project.MissingOption := 'In Arbeit';
  Assert.AreEqual('#7: Das Statusfeld im Projekt „Atlas 2.1“ hat keine Option „In Arbeit“; nichts geändert.',
    TAtlasWorkflowMessages.WriteError('#7', mResult));
  mLines := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerEndDialogTests);

end.
