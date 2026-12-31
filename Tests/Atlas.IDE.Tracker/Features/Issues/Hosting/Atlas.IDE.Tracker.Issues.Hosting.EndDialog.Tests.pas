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
  private const
    /// <summary>Grund der Sperren in den Tests (#2437).</summary>
    cReason = 'Kein Recht ‚Issue bearbeiten‘ in ATL';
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
    /// <summary>Offene Akzeptanzkriterien (#3640) stehen ganz oben und sperren nichts; „Anzeigen“ schließt, ohne zu
    /// senden.</summary>
    [Test]
    procedure AcceptanceOnTop;
    /// <summary>„Beginnen“ ohne Recht (#2437): Die Zeile nennt den Grund und ob ein Teil doch hinausging.</summary>
    [Test]
    procedure StartLineNamesLock;
    /// <summary>Ohne Recht (#2437): Abschnitte grau mit Schloss und Grund; „Senden“ und „Abbrechen“ bleiben.</summary>
    [Test]
    procedure LockedSectionsShowReason;
    /// <summary>Freigeben stellt das Aussehen und die Häkchen wieder her.</summary>
    [Test]
    procedure UnlockRestoresSections;
    /// <summary>Sperren aus der Anfrage gelten beim Öffnen; ohne Sperren sieht der Dialog aus wie bisher.</summary>
    [Test]
    procedure RequestLocksApplyOnOpen;
    /// <summary>Gesperrte Abschnitte gehen nicht hinaus, die übrigen schon.</summary>
    [Test]
    procedure LockedSectionsAreNotSent;
    /// <summary>Bleibt nichts zu senden, endet das Issue ohne Schreiben; der Entwurf bleibt.</summary>
    [Test]
    procedure AllLockedEndsWithoutWriting;
    /// <summary>Kommt die Sperre, während Text im Feld steht, bleibt er nach dem Senden der übrigen Teile im
    /// Entwurf.</summary>
    [Test]
    procedure TypedCommentStaysInDraft;
    /// <summary>Sperre während des Sendens: gilt danach; Geschriebenes bleibt ohne Schloss und gilt als
    /// erledigt.</summary>
    [Test]
    procedure LocksWhileSendingApplyAfterwards;
    /// <summary>Übergeben ohne Kommentar, dann Ablehnung: Der zurückgehaltene Kommentar behält Schloss und
    /// Entwurf.</summary>
    [Test]
    procedure WithheldCommentKeepsLock;
    /// <summary>Kommentar geschrieben, Übergabe ohne Recht: Ihr Häkchen behält das Schloss.</summary>
    [Test]
    procedure WithheldHandOverKeepsLock;
    /// <summary>Geschriebene Felder und gebuchte Zeit bleiben nach einer Ablehnung zu, ohne Schloss; offene Felder
    /// bekommen es.</summary>
    [Test]
    procedure WrittenStepsShowNoLock;
    /// <summary>Ohne Kommentar bleibt nach dem Senden kein Entwurf zurück.</summary>
    [Test]
    procedure EmptyCommentDropsDraft;
    /// <summary>Gesperrter Abschluss (GitHub): „Senden“ neutral, das Issue bleibt offen, kein Original nötig.
    /// </summary>
    [Test]
    procedure LockedCloseKeepsIssueOpen;
    /// <summary>Zeiterfassung im Projekt aus: Das ist der Grund, nicht das Recht; auch nach dem Freigeben.</summary>
    [Test]
    procedure TimeOffOutlastsLock;
    /// <summary>Regeln vom Tracker beschriften den Zustand neu: Das Schloss bleibt.</summary>
    [Test]
    procedure TransitionCaptionKeepsLock;
    /// <summary>„Feld hinzufügen“ gibt es nur, solange Felder frei sind.</summary>
    [Test]
    procedure MissingFieldNeedsRight;
    /// <summary>#2436: Wer den Kommentar sieht, geht mit der Änderung hinaus, als Wert wie als Übergang; ohne Auswahl
    /// gilt die Vorgabe des Projekts.</summary>
    [Test]
    procedure AudienceGoesWithChange;
    /// <summary>#2436: Steht der Kommentar und nur die Übergabe scheiterte, ist er zu, die Übergabe bleibt offen; beim
    /// zweiten Senden geht er mit seinem Fortschritt mit.</summary>
    [Test]
    procedure WrittenCommentLeavesHandOverOpen;
    /// <summary>#4594: Nachgeladene Werte kommen auch nach dem Schließen.</summary>
    [Test]
    procedure ViewSurvivesTheDialog;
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
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Internals.EndSteps,
  Atlas.IDE.Tracker.Issues.Internals.Workflow,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.ValueBox,
  Atlas.IDE.Tracker.Issues.Hosting.EndDialog,
  Atlas.IDE.Tracker.Issues.Hosting.EndDialog.Choices,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.Text.Lists,
  Atlas.Tests.CommentDraftFake;

function Options(const AEndStates: string): TAtlasTrackerSyncOptions;
begin
  Result := TAtlasTrackerSyncOptions.Create(True, 'Status', '').WithStart('In Arbeit', False, '').WithEnd(
    TTextLists.Parse(AEndStates), '');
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
  mDialog: TAtlasTrackerEndDialog;
begin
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
    Options('Erledigt').WithEndSteps(['Behoben in Version', 'Ursache'], True), 'Fertig');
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

procedure TAtlasTrackerEndDialogTests.AcceptanceOnTop;
var
  mPlain, mDialog: TAtlasTrackerEndDialog;
  mRequest: TAtlasTrackerEndRequest;
  mPlan: TAtlasTrackerEndPlan;
begin
  mPlain := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(5100));
  try
    Assert.IsNull(mPlain.Parts.Acceptance, 'ohne offene Punkte keine Zeile');
    mRequest := EndRequest(5100);
    mRequest.Acceptance.Text := '2 von 3 Akzeptanzkriterien sind noch offen.';
    mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, mRequest);
    try
      Assert.IsNull(mDialog.Parts.AcceptanceShow, 'ohne Vorschau nichts anzuzeigen');
    finally
      mDialog.Free;
    end;
    mRequest.Acceptance.Show :=
      procedure
      begin
        // Zeigt erst Execute nach dem Schließen.
      end;
    mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, mRequest);
    try
      Assert.AreEqual(mRequest.Acceptance.Text, string(mDialog.Parts.Acceptance.Caption));
      Assert.AreEqual(TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn), mDialog.Parts.Acceptance.Font.Color);
      Assert.IsTrue(mDialog.Parts.Acceptance.Parent.Top < mDialog.Parts.BookTime.Parent.Top, 'ganz oben');
      Assert.IsTrue(mDialog.ClientHeight > mPlain.ClientHeight, 'Platz für die Zeile');
      Assert.IsTrue(mDialog.Parts.Send.Enabled, 'sperrt nichts');
      Assert.IsTrue(mDialog.Plan(mPlan));
      Assert.IsFalse(mDialog.Parts.Hints.ShowsAcceptance);
      Assert.AreEqual('Anzeigen', string(mDialog.Parts.AcceptanceShow.Caption));
      mDialog.Parts.AcceptanceShow.OnClick(mDialog.Parts.AcceptanceShow);
      Assert.IsTrue(mDialog.Parts.Hints.ShowsAcceptance);
      Assert.AreEqual(Integer(mrCancel), Integer(mDialog.ModalResult), 'schließt ohne zu senden');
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
    TAtlasEndResultText.StepsText(mPlan, mProgress));
  mProgress.TimeBooked := True;
  mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'x'));
  Assert.AreEqual('✓ 1 Zeit   ✗ 2 Felder   3 Kommentar   4 Zustand',
    TAtlasEndResultText.StepsText(mPlan, mProgress));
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
  Assert.AreEqual('1 Kommentar   2 Übergang', TAtlasEndResultText.StepsText(mPlan,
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

procedure TAtlasTrackerEndDialogTests.StartLineNamesLock;
begin
  Assert.AreEqual('Atlas: ATL-1 im Tracker nicht nachgeführt, der Branch bleibt. ' + cReason + '.',
    TAtlasWorkflowMessages.StartLockLine('ATL-1', cReason, False));
  Assert.AreEqual('Atlas: ATL-1 im Tracker nur teilweise nachgeführt. ' + cReason + '.',
    TAtlasWorkflowMessages.StartLockLine('ATL-1', cReason, True));
end;

/// <summary>Alle Teile mit AReason gesperrt.</summary>
function LockAll(const AReason: string): TAtlasTrackerWriteLocks;
begin
  Result.Time := AReason;
  Result.Fields := AReason;
  Result.State := AReason;
  Result.Close := AReason;
  Result.Assign := AReason;
  Result.Comment := AReason;
end;

/// <summary>Nur der Kommentar mit AReason gesperrt.</summary>
function LockComment(const AReason: string): TAtlasTrackerWriteLocks;
begin
  Result := TAtlasTrackerWriteLocks.None;
  Result.Comment := AReason;
end;

/// <summary>Zeile „Name: Lage, bedienbar, Hinweis“ für AControl.</summary>
function ControlLook(const AName: string; AControl: TControl): string;
begin
  Result := Format('%s: %d/%d/%d/%d %s „%s“', [AName, AControl.Left, AControl.Top, AControl.Width, AControl.Height,
    BoolToStr(AControl.Enabled, True), AControl.Hint]);
end;

/// <summary>Aussehen der Abschnitte von ADialog als Text: Lage, Beschriftung, Häkchen, Hinweise.</summary>
function Look(ADialog: TAtlasTrackerEndDialog): string;
var
  mParts: TAtlasEndDialogParts;
begin
  mParts := ADialog.Parts;
  Result := string.Join(#10, TArray<string>.Create(
    ControlLook(mParts.BookTime.Caption, mParts.BookTime), BoolToStr(mParts.BookTime.Checked, True),
    ControlLook('Dauer', mParts.Duration), ControlLook('Arbeitstyp', mParts.WorkType),
    ControlLook(mParts.Fields[0].Caption.Caption, mParts.Fields[0].Caption),
    ControlLook('Feld', mParts.Fields[0].Box), ControlLook(mParts.StateLabel.Caption, mParts.StateLabel),
    ControlLook('Zustand', mParts.State), ControlLook(mParts.CloseLabel.Caption, mParts.CloseLabel),
    ControlLook('Erledigt', mParts.CloseCompleted), ControlLook('Duplikat', mParts.CloseDuplicate),
    ControlLook('Original', mParts.DuplicateOf), ControlLook(mParts.CommentLabel.Caption, mParts.CommentLabel),
    BoolToStr(mParts.Comment.ReadOnly, True), ControlLook(mParts.HandOver.Caption, mParts.HandOver),
    BoolToStr(mParts.HandOver.Checked, True), ControlLook('Zuständig', mParts.Assignee),
    ControlLook(mParts.Send.Caption, mParts.Send), ControlLook('Abbrechen', mParts.Cancel)));
end;

/// <summary>Anfrage mit allen Abschnitten: Zeit, Felder, Zustand, Abschluss, Kommentar, Übergabe.</summary>
function FullRequest: TAtlasTrackerEndRequest;
begin
  Result := EndRequest(5100);
  Result.CloseReasons := True;
end;

procedure TAtlasTrackerEndDialogTests.LockedSectionsShowReason;
var
  mDialog: TAtlasTrackerEndDialog;
  mParts: TAtlasEndDialogParts;
  mLeft, mRight: Integer;
begin
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, FullRequest);
  try
    mDialog.Parts.HandOver.Checked := True;
    mLeft := mDialog.Parts.Assignee.Left;
    mRight := mDialog.Parts.Assignee.BoundsRect.Right;
    mDialog.SetLocks(LockAll(cReason));
    mParts := mDialog.Parts;
    Assert.IsFalse(mParts.BookTime.Enabled);
    Assert.IsFalse(mParts.BookTime.Checked, 'nichts wird gebucht');
    Assert.StartsWith('🔒 ', mParts.BookTime.Caption);
    Assert.AreEqual(cReason, mParts.BookTime.Hint);
    Assert.IsFalse(mParts.Duration.Enabled);
    Assert.AreEqual(cReason, mParts.Duration.Hint);
    Assert.IsFalse(mParts.WorkType.Enabled);
    Assert.AreEqual(cReason, mParts.WorkType.Hint);
    Assert.AreEqual('🔒 Behoben in Version:', mParts.Fields[0].Caption.Caption);
    Assert.AreEqual(cReason, mParts.Fields[0].Caption.Hint);
    Assert.IsFalse(mParts.Fields[0].Box.Enabled);
    Assert.AreEqual(cReason, mParts.Fields[0].Box.Hint);
    Assert.StartsWith('🔒 ', mParts.StateLabel.Caption);
    Assert.AreEqual(cReason, mParts.StateLabel.Hint);
    Assert.IsFalse(mParts.State.Enabled);
    Assert.StartsWith('🔒 ', mParts.CloseLabel.Caption);
    Assert.AreEqual(cReason, mParts.CloseCompleted.Parent.Hint, 'über den grauen Knöpfen');
    Assert.IsTrue(mParts.CloseCompleted.Parent.ShowHint);
    Assert.IsFalse(mParts.CloseCompleted.Enabled);
    Assert.StartsWith('🔒 ', mParts.CommentLabel.Caption);
    Assert.IsTrue(mParts.Comment.ReadOnly);
    Assert.IsFalse(mParts.HandOver.Enabled);
    Assert.IsFalse(mParts.HandOver.Checked);
    Assert.StartsWith('🔒 ', mParts.HandOver.Caption);
    Assert.IsFalse(mParts.Assignee.Enabled);
    Assert.IsTrue(mParts.Assignee.Left > mLeft, 'Platz für das Schloss');
    Assert.AreEqual(mRight, mParts.Assignee.BoundsRect.Right);
    Assert.IsTrue(mParts.HandOver.BoundsRect.Right <= mParts.Assignee.Left);
    Assert.IsTrue(mParts.Send.Enabled, 'das aktive Issue lässt sich immer beenden');
    Assert.IsTrue(mParts.Cancel.Enabled);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.UnlockRestoresSections;
var
  mDialog: TAtlasTrackerEndDialog;
  mBefore: string;
begin
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, FullRequest);
  try
    mDialog.Parts.HandOver.Checked := True;
    mBefore := Look(mDialog);
    mDialog.SetLocks(LockAll(cReason));
    Assert.AreNotEqual(mBefore, Look(mDialog));
    // Zweimal dieselbe Sperre und ein anderer Grund ändern nichts am Rückweg.
    mDialog.SetLocks(LockAll(cReason));
    mDialog.SetLocks(LockAll('Kein Recht'));
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual(mBefore, Look(mDialog));
    // Abgewählte Häkchen kommen abgewählt zurück.
    mDialog.Parts.BookTime.Checked := False;
    mDialog.Parts.HandOver.Checked := False;
    mBefore := Look(mDialog);
    mDialog.SetLocks(LockAll(cReason));
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual(mBefore, Look(mDialog));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.RequestLocksApplyOnOpen;
var
  mDialog: TAtlasTrackerEndDialog;
  mRequest: TAtlasTrackerEndRequest;
  mFree: string;
begin
  mRequest := FullRequest;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, mRequest);
  try
    mFree := Look(mDialog);
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual(mFree, Look(mDialog), 'volle Rechte: kein Unterschied');
    Assert.IsFalse(mFree.Contains('🔒'));
  finally
    mDialog.Free;
  end;
  mRequest.Locks := LockAll(cReason);
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, mRequest);
  try
    Assert.IsFalse(mDialog.Parts.State.Enabled);
    Assert.IsTrue(mDialog.Parts.Comment.ReadOnly);
    mDialog.BindComment(nil, nil);
    Assert.IsTrue(mDialog.Parts.Comment.ShowHint, 'Grund auch am einfachen Feld');
    Assert.AreEqual(cReason, mDialog.Parts.Comment.Hint);
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual(mFree, Look(mDialog));
  finally
    mDialog.Free;
  end;
end;

/// <summary>Was ADialog mit den Sperren ALocks sendet: „Zeit|Felder|Zustand|Abschluss|Zuweisung|Kommentar“ mit x für
/// gesendet und - für entfallen.</summary>
function SentParts(ADialog: TAtlasTrackerEndDialog; const ALocks: TAtlasTrackerWriteLocks): string;
var
  mPlan: TAtlasTrackerEndPlan;

  /// <summary>x, wenn AValue gesendet wird.</summary>
  function Mark(AValue: Boolean): string;
  begin
    Result := '-';
    if AValue then
    begin
      Result := 'x';
    end;
  end;

begin
  ADialog.SetLocks(ALocks);
  Assert.IsTrue(ADialog.Plan(mPlan));
  Result := Mark(mPlan.Time.Minutes > 0) + Mark(Length(mPlan.Fields) > 0) + Mark(mPlan.Change.State <> '') +
    Mark(mPlan.Change.Close = TAtlasTrackerClose.Completed) +
    Mark(mPlan.Change.Assign <> TAtlasTrackerAssign.Keep) + Mark(mPlan.Change.Comment <> '');
end;

procedure TAtlasTrackerEndDialogTests.LockedSectionsAreNotSent;
var
  mDialog: TAtlasTrackerEndDialog;
  mLocks: TAtlasTrackerWriteLocks;
begin
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, FullRequest);
  try
    mDialog.Parts.Fields[0].Box.Value := '2.1.0';
    mDialog.Parts.Assignee.Value := 'anna';
    mDialog.Parts.HandOver.Checked := True;
    Assert.AreEqual('xxxxxx', SentParts(mDialog, TAtlasTrackerWriteLocks.None));
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.Time := cReason;
    mDialog.Parts.Duration.Text := 'bald';
    Assert.AreEqual('-xxxxx', SentParts(mDialog, mLocks), 'gesperrte Dauer wird nicht geprüft');
    mDialog.Parts.Duration.Text := '1:25';
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.Fields := cReason;
    Assert.AreEqual('x-xxxx', SentParts(mDialog, mLocks));
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.State := cReason;
    Assert.AreEqual('xx-xxx', SentParts(mDialog, mLocks));
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.Close := cReason;
    Assert.AreEqual('xxx-xx', SentParts(mDialog, mLocks));
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.Assign := cReason;
    Assert.AreEqual('xxxx-x', SentParts(mDialog, mLocks));
    Assert.AreEqual('xxxxx-', SentParts(mDialog, LockComment(cReason)));
    Assert.AreEqual('------', SentParts(mDialog, LockAll(cReason)));
    Assert.AreEqual('xxxxxx', SentParts(mDialog, TAtlasTrackerWriteLocks.None), 'wieder frei');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.AllLockedEndsWithoutWriting;
var
  mDialog: TAtlasTrackerEndDialog;
  mFake: TAtlasCommentDraftFake;
  mAssist: IAtlasCommentAssist;
  mCalls: Integer;
begin
  mCalls := 0;
  mFake := TAtlasCommentDraftFake.Create;
  mAssist := mFake;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, FullRequest);
  try
    mDialog.BindComment(mAssist, nil);
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        Inc(mCalls);
      end;
    mDialog.Parts.Close.Choose(TAtlasTrackerClose.Duplicate);
    mDialog.Parts.Comment.Text := 'Getippt';
    mDialog.SetLocks(LockAll(cReason));
    mDialog.Parts.Send.Click;
    Assert.AreEqual(0, mCalls, 'kein Schreiben ohne Recht');
    Assert.IsTrue(mDialog.Sent);
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
    Assert.AreEqual('Getippt', mDialog.Parts.Comment.Text);
    mDialog.Parts.Editor.Unbind;
    Assert.AreEqual('Getippt', mFake.Draft);
    Assert.AreEqual(0, mFake.Deleted);
  finally
    mDialog.Free;
  end;
  mAssist := nil;
end;

procedure TAtlasTrackerEndDialogTests.TypedCommentStaysInDraft;
var
  mDialog: TAtlasTrackerEndDialog;
  mFake: TAtlasCommentDraftFake;
  mAssist: IAtlasCommentAssist;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mPending: TAtlasTrackerEndDone;
begin
  mPending := nil;
  mFake := TAtlasCommentDraftFake.Create;
  mAssist := mFake;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    mDialog.BindComment(mAssist, nil);
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Comment.Text := 'Getippt';
    // Die Rechte treffen erst jetzt ein.
    mDialog.SetLocks(LockComment(cReason));
    Assert.AreEqual('Getippt', mDialog.Parts.Comment.Text);
    mDialog.Parts.Send.Click;
    Assert.AreEqual('', mPlan.Change.Comment, 'ohne Recht nicht gesendet');
    Assert.AreEqual('Erledigt', mPlan.Change.State);
    mProgress.TransitionDone := True;
    mProgress.Outcome := TAtlasTrackerWriteResult.Ok;
    mPending(mProgress);
    Assert.IsTrue(mDialog.Sent);
    mDialog.Parts.Editor.Unbind;
    Assert.AreEqual('Getippt', mFake.Draft, 'im Entwurf');
    Assert.AreEqual(0, mFake.Deleted);
  finally
    mDialog.Free;
  end;
  mPending := nil;
  mAssist := nil;
end;

procedure TAtlasTrackerEndDialogTests.LocksWhileSendingApplyAfterwards;
var
  mDialog: TAtlasTrackerEndDialog;
  mFake: TAtlasCommentDraftFake;
  mAssist: IAtlasCommentAssist;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mPending: TAtlasTrackerEndDone;
begin
  mPending := nil;
  mFake := TAtlasCommentDraftFake.Create;
  mAssist := mFake;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(5100));
  try
    mDialog.BindComment(mAssist, nil);
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Assignee.Value := 'anna';
    mDialog.Parts.HandOver.Checked := True;
    mDialog.Parts.Send.Click;
    mDialog.SetLocks(LockAll(cReason));
    Assert.IsFalse(mDialog.Parts.Send.Enabled, 'es wird noch gesendet');
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.IsFalse(mDialog.Parts.State.Enabled, 'Freigeben wartet auch');
    Assert.IsFalse(mDialog.Parts.BookTime.Enabled, 'auch die Zeit ist zu');
    mDialog.SetLocks(LockAll(cReason));
    // Zeit und Kommentar sind durch, der Übergang wird abgelehnt.
    mProgress.TimeBooked := True;
    mProgress.CommentDone := True;
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
    mPending(mProgress);
    Assert.StartsWith('🔒 ', mDialog.Parts.StateLabel.Caption);
    Assert.IsTrue(Pos('🔒', mDialog.Parts.CommentLabel.Caption) = 0, 'schon geschrieben');
    Assert.IsTrue(Pos('🔒', mDialog.Parts.HandOver.Caption) = 0, 'schon geschrieben');
    Assert.IsTrue(mDialog.Parts.HandOver.Checked);
    Assert.IsTrue(Pos('🔒', mDialog.Parts.BookTime.Caption) = 0, 'schon gebucht');
    Assert.IsTrue(mDialog.Parts.Comment.ReadOnly);
    mPending := nil;
    mDialog.Parts.Send.Click;
    Assert.IsFalse(Assigned(mPending), 'der Zustand entfällt, sonst ist nichts offen');
    Assert.IsTrue(mDialog.Sent);
    Assert.AreEqual('Fertig', mDialog.SentChange.Comment, 'Geschriebenes bleibt im Ergebnis');
    Assert.AreEqual('anna', mDialog.SentChange.Assignee);
    Assert.AreEqual(1, mFake.Deleted, 'gesendeter Kommentar braucht keinen Entwurf');
  finally
    mDialog.Free;
  end;
  mPending := nil;
  mAssist := nil;
end;

procedure TAtlasTrackerEndDialogTests.WithheldCommentKeepsLock;
var
  mDialog: TAtlasTrackerEndDialog;
  mFake: TAtlasCommentDraftFake;
  mAssist: IAtlasCommentAssist;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mPending: TAtlasTrackerEndDone;
begin
  mPending := nil;
  mFake := TAtlasCommentDraftFake.Create;
  mAssist := mFake;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    mDialog.BindComment(mAssist, nil);
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Comment.Text := 'Getippt';
    mDialog.Parts.Assignee.Value := 'anna';
    mDialog.Parts.HandOver.Checked := True;
    mDialog.SetLocks(LockComment(cReason));
    mDialog.Parts.Send.Click;
    mProgress.CommentDone := True;
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'x'));
    mPending(mProgress);
    Assert.StartsWith('🔒 ', mDialog.Parts.CommentLabel.Caption, 'nicht geschrieben');
    mDialog.SetLocks(LockAll(cReason));
    Assert.IsTrue(Pos('🔒', mDialog.Parts.HandOver.Caption) = 0, 'schon übergeben');
    mDialog.Parts.Send.Click;
    Assert.IsTrue(mDialog.Sent);
    mDialog.Parts.Editor.Unbind;
    Assert.AreEqual('Getippt', mFake.Draft);
  finally
    mDialog.Free;
  end;
  mPending := nil;
  mAssist := nil;
end;

procedure TAtlasTrackerEndDialogTests.WithheldHandOverKeepsLock;
var
  mDialog: TAtlasTrackerEndDialog;
  mLocks: TAtlasTrackerWriteLocks;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mPending: TAtlasTrackerEndDone;
begin
  mPending := nil;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Assignee.Value := 'anna';
    mDialog.Parts.HandOver.Checked := True;
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.Assign := cReason;
    mDialog.SetLocks(mLocks);
    mDialog.Parts.Send.Click;
    Assert.AreEqual('Fertig', mPlan.Change.Comment);
    mProgress.CommentDone := True;
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'x'));
    mPending(mProgress);
    Assert.StartsWith('🔒 ', mDialog.Parts.HandOver.Caption, 'nicht übergeben');
    Assert.IsFalse(mDialog.Parts.HandOver.Checked);
    Assert.IsTrue(Pos('🔒', mDialog.Parts.CommentLabel.Caption) = 0, 'schon geschrieben');
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerEndDialogTests.WrittenStepsShowNoLock;
var
  mDialog: TAtlasTrackerEndDialog;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mPending: TAtlasTrackerEndDone;
begin
  mPending := nil;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(5100));
  try
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Fields[0].Box.Value := '2.1.0';
    mDialog.Parts.Send.Click;
    mProgress.TimeBooked := True;
    mProgress.FieldsDone := [mPlan.Fields[0].Key];
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
    mPending(mProgress);
    Assert.IsFalse(mDialog.Parts.BookTime.Enabled, 'schon gebucht');
    mDialog.SetLocks(LockAll(cReason));
    Assert.AreEqual('Behoben in Version:', mDialog.Parts.Fields[0].Caption.Caption, 'schon geschrieben');
    Assert.IsFalse(mDialog.Parts.Fields[0].Box.Enabled);
    Assert.AreEqual('🔒 Ursache:', mDialog.Parts.Fields[1].Caption.Caption);
    Assert.IsTrue(mDialog.Plan(mPlan));
    Assert.AreEqual(1, Integer(Length(mPlan.Fields)), 'Geschriebenes bleibt im Ergebnis');
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerEndDialogTests.EmptyCommentDropsDraft;
var
  mDialog: TAtlasTrackerEndDialog;
  mFake: TAtlasCommentDraftFake;
  mAssist: IAtlasCommentAssist;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mPending: TAtlasTrackerEndDone;
begin
  mPending := nil;
  mFake := TAtlasCommentDraftFake.Create;
  mAssist := mFake;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    mDialog.BindComment(mAssist, nil);
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Comment.Text := '';
    mDialog.Parts.Send.Click;
    Assert.AreEqual('', mPlan.Change.Comment);
    mProgress.TransitionDone := True;
    mProgress.Outcome := TAtlasTrackerWriteResult.Ok;
    mPending(mProgress);
    Assert.IsTrue(mDialog.Sent);
    Assert.AreEqual(1, mFake.Deleted);
  finally
    mDialog.Free;
  end;
  mPending := nil;
  mAssist := nil;
end;

procedure TAtlasTrackerEndDialogTests.LockedCloseKeepsIssueOpen;
var
  mDialog: TAtlasTrackerEndDialog;
  mLocks: TAtlasTrackerWriteLocks;
  mPlan: TAtlasTrackerEndPlan;
  mCalls: Integer;
begin
  mCalls := 0;
  mDialog := NewGitHubDialog('#7', Options('Erledigt'), 'Fertig.');
  try
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        Inc(mCalls);
        mPlan := APlan;
      end;
    mDialog.Parts.Close.Choose(TAtlasTrackerClose.Duplicate);
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.Close := cReason;
    mDialog.SetLocks(mLocks);
    Assert.AreEqual('Senden', mDialog.Parts.Send.Caption, 'es wird nichts geschlossen');
    Assert.IsFalse(mDialog.Parts.DuplicateOf.Enabled);
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual('Als Duplikat schließen', mDialog.Parts.Send.Caption, 'Wahl bleibt');
    Assert.IsTrue(mDialog.Parts.DuplicateOf.Enabled);
    mDialog.Parts.Send.Click;
    Assert.AreEqual(0, mCalls, 'frei fehlt das Original');
    mDialog.SetLocks(mLocks);
    mDialog.Parts.State.Value := 'Zur Prüfung';
    mDialog.Parts.State.OnChange(mDialog.Parts.State);
    Assert.AreEqual('Senden', mDialog.Parts.Send.Caption);
    mDialog.Parts.Send.Click;
    Assert.AreEqual(1, mCalls, 'gesperrt braucht es kein Original');
    Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.KeepOpen, mPlan.Change.Close);
    Assert.AreEqual('', mPlan.Change.DuplicateOf);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.TimeOffOutlastsLock;
var
  mDialog: TAtlasTrackerEndDialog;
  mLocks: TAtlasTrackerWriteLocks;
  mOff: string;
begin
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Time := cReason;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, FullRequest);
  try
    mDialog.SetTimeOff;
    mOff := Look(mDialog);
    mDialog.SetLocks(mLocks);
    Assert.AreEqual(mOff, Look(mDialog), 'erst aus, dann ohne Recht');
  finally
    mDialog.Free;
  end;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, FullRequest);
  try
    mDialog.SetLocks(mLocks);
    mDialog.SetTimeOff;
    Assert.AreEqual(mOff, Look(mDialog), 'erst ohne Recht, dann aus');
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual(mOff, Look(mDialog), 'bleibt aus');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.TransitionCaptionKeepsLock;
var
  mDialog: TAtlasTrackerEndDialog;
  mLocks: TAtlasTrackerWriteLocks;
  mPlan: TAtlasTrackerEndPlan;
begin
  mDialog := NewDialog('ATL-2052', Options('Offen'), 'Fertig');
  try
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.State := cReason;
    mDialog.SetLocks(mLocks);
    mDialog.SetRules(NamedRules('offen'));
    Assert.AreEqual('🔒 Übergang (ab „In Bearbeitung“):', mDialog.Parts.StateLabel.Caption);
    Assert.AreEqual(cReason, mDialog.Parts.StateLabel.Hint);
    Assert.IsTrue(mDialog.Plan(mPlan));
    Assert.AreEqual('', mPlan.Change.Transition.Id, 'kein Übergang ohne Recht');
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual('Übergang (ab „In Bearbeitung“):', mDialog.Parts.StateLabel.Caption);
    Assert.AreEqual('Übergang (ab „In Bearbeitung“):', mDialog.Parts.StateLabel.Hint);
    Assert.IsTrue(mDialog.Plan(mPlan));
    Assert.AreEqual('offen', mPlan.Change.Transition.Id);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.MissingFieldNeedsRight;
var
  mDialog: TAtlasTrackerEndDialog;
  mLocks: TAtlasTrackerWriteLocks;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mPending: TAtlasTrackerEndDone;
begin
  mPending := nil;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    mDialog.SetKnownFields(TArray<string>.Create('Notiz'));
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.Send.Click;
    mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'Bitte Notiz setzen.'));
    mPending(mProgress);
    Assert.IsTrue(mDialog.Parts.AddField.Visible);
    mLocks := TAtlasTrackerWriteLocks.None;
    mLocks.Fields := cReason;
    mDialog.SetLocks(mLocks);
    Assert.IsFalse(mDialog.Parts.AddField.Visible, 'das Feld ginge nicht hinaus');
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.IsTrue(mDialog.Parts.AddField.Visible);
    mDialog.Parts.AddField.Click;
    Assert.AreEqual(3, Integer(Length(mDialog.Parts.Fields)));
    mDialog.SetLocks(mLocks);
    Assert.IsFalse(mDialog.Parts.Fields[2].Box.Enabled, 'auch die hinzugefügte Zeile');
    mDialog.SetLocks(TAtlasTrackerWriteLocks.None);
    Assert.IsFalse(mDialog.Parts.AddField.Visible, 'schon hinzugefügt');
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerEndDialogTests.AudienceGoesWithChange;
var
  mDialog: TAtlasTrackerEndDialog;
  mAudience: IAtlasAudienceChoice;
begin
  mAudience := TAtlasAudienceChoice.Create(FixedDefault('Nur Entwicklung'), nil);
  mDialog := NewDialog('ATL-2052', Options('Behoben, Offen'), 'Fertig');
  try
    Assert.IsFalse(mDialog.Change.Audience.Chosen);
    Assert.IsFalse(mDialog.Parts.Editor.Parts.Audience.Visible);
    mDialog.BindComment(nil, mAudience);
    Assert.IsTrue(mDialog.Parts.Editor.Parts.Audience.Visible);
    Assert.AreEqual('Nur Entwicklung', mDialog.Change.Audience.Group.Name, 'Wert');
    mDialog.SetRules(NamedRules('offen'));
    Assert.AreEqual('offen', mDialog.Change.Transition.Id);
    Assert.AreEqual('Nur Entwicklung', mDialog.Change.Audience.Group.Name, 'Übergang');
    mAudience.Select(0);
    Assert.IsTrue(mDialog.Change.Audience.Chosen);
    Assert.IsFalse(mDialog.Change.Audience.Limited, 'ausdrücklich für alle');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerEndDialogTests.WrittenCommentLeavesHandOverOpen;
var
  mDialog: TAtlasTrackerEndDialog;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mResult: TAtlasTrackerWriteResult;
  mPending: TAtlasTrackerEndDone;
begin
  mPending := nil;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(0));
  try
    mDialog.OnSend :=
      procedure(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress;
        const ADone: TAtlasTrackerEndDone)
      begin
        mPlan := APlan;
        mProgress := AProgress;
        mPending := ADone;
      end;
    mDialog.Parts.HandOver.Checked := True;
    mDialog.Parts.Assignee.Value := 'ana';
    mDialog.Parts.Send.Click;
    mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'Unbekannter Benutzer');
    mResult.CommentWritten := True;
    mProgress.CommentWritten := True;
    mProgress.Fail(mPlan, mResult);
    mPending(mProgress);
    Assert.IsTrue(mDialog.Parts.Comment.ReadOnly, 'steht schon');
    Assert.IsTrue(mDialog.Parts.HandOver.Enabled);
    Assert.IsTrue(mDialog.Parts.Assignee.Enabled);
    Assert.StartsWith('Der Kommentar steht schon, der Rest nicht.', mDialog.Parts.Note.Caption);
    // Ein später fehlendes Recht sperrt nur, was noch offen ist.
    mDialog.SetLocks(LockComment(cReason));
    Assert.IsTrue(Pos('🔒', mDialog.Parts.CommentLabel.Caption) = 0);
    mDialog.Parts.Assignee.Value := 'anna';
    mDialog.Parts.Send.Click;
    Assert.IsTrue(mProgress.CommentWritten);
    Assert.AreEqual('Fertig', mPlan.Change.Comment);
    Assert.AreEqual('anna', mPlan.Change.Assignee);
  finally
    mDialog.Free;
  end;
  mPending := nil;
end;

procedure TAtlasTrackerEndDialogTests.ViewSurvivesTheDialog;
var
  mDialog: TAtlasTrackerEndDialog;
  mView: TAtlasEndDialogView;
  mHold: IAtlasEndView;
begin
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, EndRequest(5100));
  try
    mView := TAtlasEndDialogView.Create(mDialog);
    mHold := mView;
    Assert.IsTrue(mHold.ShowsTime, 'solange er offen ist, geht alles durch');
    mView.Forget;
  finally
    mDialog.Free;
  end;
  Assert.IsFalse(mHold.ShowsTime);
  Assert.AreEqual(0, Integer(Length(mHold.FieldNames)));
  mHold.SetUsers(nil);
  mHold.SetStates(nil);
  mHold.SetRules(Default(TAtlasTrackerStateRules));
  mHold.SetFieldValues('Typ', nil);
  mHold.SetKnownFields(nil);
  mHold.SetWorkTypes(nil);
  mHold.SetTimeOff;
  mHold.BindComment(nil, nil);
  mHold.SetLocks(Default(TAtlasTrackerWriteLocks));
  Assert.IsTrue(TAtlasTrackerEndDialog.GetInterfaceEntry(IAtlasEndView) = nil,
    'nie das Formular selbst herausgeben');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerEndDialogTests);

end.
