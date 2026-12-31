unit Atlas.IDE.Tracker.Issues.Hosting.ReviewDialog.Tests;

// Tests des Dialogs „ATL-2052 prüfen“ (#2126): Zeilen der Schritte mit
// Zeichen, Einträge „Ergebnis“ mit und ohne
// Zustandsmaschine, Kommentar folgt der Vorlage, bis der Benutzer ihn ändert,
// Rückweg nur nach dem Wechsel, Schließen meldet genau einmal; Sperren ohne
// Recht (#2437).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerReviewDialogTests = class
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
    procedure StepTexts;
    [Test]
    procedure ResultChoicesWithAndWithoutRules;
    [Test]
    procedure CommentFollowsResultsUntilEdited;
    [Test]
    procedure BackOnlyAfterSwitch;
    [Test]
    procedure ChangeUnderStateMachine;
    /// <summary>Ohne „Issue bearbeiten“ (#2437): Ergebnis und „Senden“ grau mit Grund, auch Strg+Enter sendet nicht;
    /// Freigeben stellt alles wieder her.</summary>
    [Test]
    procedure SendNeedsRight;
    /// <summary>Ohne „Kommentieren“ (#2437): Das Ergebnis geht ohne Kommentar hinaus; ohne neues Ergebnis bliebe
    /// nichts, dann ist „Senden“ gesperrt.</summary>
    [Test]
    procedure LockedCommentSendsResultOnly;
    /// <summary>„Senden“ wechselt mit dem Rückweg die Beschriftung: Das Schloss bleibt, und der Knopf wird breiter.
    /// </summary>
    [Test]
    procedure LockSurvivesCaptionChange;
    /// <summary>Sperre während des Sendens gilt danach (#2437).</summary>
    [Test]
    procedure LockWhileSending;
    /// <summary>Die Ansicht reicht Sperren weiter, solange der Dialog lebt.</summary>
    [Test]
    procedure ViewForwardsLocks;
    /// <summary>Der Hinweis der Sperre bleibt, solange sie gilt; andere Hinweise löscht eine Freigabe nicht.</summary>
    [Test]
    procedure NotesOutliveLockChanges;
    /// <summary>Gibt erst die Wahl eines Ergebnisses „Senden“ frei, verschwindet der Hinweis der Sperre.</summary>
    [Test]
    procedure ChoiceClearsLockNote;
    /// <summary>Sperren aus der Anfrage gelten beim Öffnen, der Grund steht auch am einfachen Kommentarfeld.</summary>
    [Test]
    procedure AskLocksApplyOnOpen;
    /// <summary>#2436: Die Auswahl aus der Anfrage steht am Kommentar und geht mit der Änderung hinaus.</summary>
    [Test]
    procedure AskAudienceGoesWithChange;
    /// <summary>#2436: Steht der Kommentar und nur das Ergebnis scheiterte, geht er beim nächsten Senden nicht noch
    /// einmal hinaus; sein Feld ist zu und folgt der Vorlage nicht mehr.</summary>
    [Test]
    procedure WrittenCommentIsNotSentAgain;
    /// <summary>Scheitert auch der Kommentar, bleibt er offen und geht wieder mit; während des Sendens ist das Feld
    /// zu.</summary>
    [Test]
    procedure FailedCommentStaysOpen;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Review,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Internals.Review,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.ReviewDialog,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

function Options: TAtlasTrackerSyncOptions;
begin
  Result := TAtlasTrackerSyncOptions.Create(True, 'Status', '').WithReview(['Zur Prüfung']);
end;

function ReviewRules: IAtlasReviewRules;
begin
  Result := TAtlasReviewRules.Create(Options);
end;

function Rules: TAtlasTrackerStateRules;
begin
  Result := Default(TAtlasTrackerStateRules);
  Result.StateMachine := True;
  Result.FieldId := '82-11';
  Result.Current := 'Zur Prüfung';
  Result.Transitions := [TAtlasTrackerTransition.Create('verifiziert', 'Verifizieren'),
    TAtlasTrackerTransition.Create('offen', 'Zurückgeben')];
end;

function Built(AErrors: Integer): TAtlasReviewState;
var
  mBuild: TAtlasReviewBuild;
begin
  Result := TAtlasReviewState.Create('ATL-2052', True);
  Result.OwnBranch := 'issue/ATL-2060';
  Result.Branch := 'issue/ATL-2052';
  Result.Marks[TAtlasReviewStep.Saved] := TAtlasReviewMark.Done;
  Result.Marks[TAtlasReviewStep.Switched] := TAtlasReviewMark.Done;
  mBuild := Default(TAtlasReviewBuild);
  mBuild.Platform := 'Win64';
  mBuild.Configuration := 'Debug';
  mBuild.Errors := AErrors;
  mBuild.Succeeded := AErrors = 0;
  Result.Built(mBuild);
end;

{ TAtlasTrackerReviewDialogTests }

procedure TAtlasTrackerReviewDialogTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTrackerReviewDialogTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasTrackerReviewDialogTests.StepTexts;
var
  mState: TAtlasReviewState;
  mRules: IAtlasReviewRules;
begin
  mRules := ReviewRules;
  mState := Built(0);
  Assert.AreEqual('✓ Eigener Stand gemerkt (issue/ATL-2060)',
    TAtlasTrackerReviewDialog.StepText(mState, TAtlasReviewStep.Saved, mRules));
  Assert.AreEqual('✓ Branch gewechselt (issue/ATL-2052)',
    TAtlasTrackerReviewDialog.StepText(mState, TAtlasReviewStep.Switched, mRules));
  Assert.AreEqual('✓ Build Win64 Debug 0/0/0',
    TAtlasTrackerReviewDialog.StepText(mState, TAtlasReviewStep.Build, mRules));
  Assert.AreEqual('○ Tests warten', TAtlasTrackerReviewDialog.StepText(mState, TAtlasReviewStep.Tests, mRules));
  mState.Marks[TAtlasReviewStep.Switched] := TAtlasReviewMark.Failed;
  mState.SwitchError := 'Failed';
  Assert.AreEqual('✗ Wechsel auf issue/ATL-2052 gescheitert (Failed)',
    TAtlasTrackerReviewDialog.StepText(mState, TAtlasReviewStep.Switched, mRules));
  mState.OwnBranch := '';
  Assert.AreEqual('✓ Eigener Stand: kein Branch erkannt, kein Rückweg',
    TAtlasTrackerReviewDialog.StepText(mState, TAtlasReviewStep.Saved, mRules));
end;

procedure TAtlasTrackerReviewDialogTests.ResultChoicesWithAndWithoutRules;
var
  mChoices: TArray<string>;
begin
  mChoices := TAtlasTrackerReviewDialog.ResultChoices(Rules, TArray<string>.Create('Verifiziert', 'Offen'),
    'Zur Prüfung');
  Assert.AreEqual(3, Integer(Length(mChoices)), string.Join('|', mChoices));
  Assert.AreEqual('Zustand nicht ändern', mChoices[0]);
  Assert.AreEqual('Verifizieren → Verifiziert', mChoices[1]);
  Assert.AreEqual('Zurückgeben → Offen', mChoices[2]);
  // Ohne Zustandsmaschine: die Zustände vom Tracker außer dem aktuellen.
  mChoices := TAtlasTrackerReviewDialog.ResultChoices(Default(TAtlasTrackerStateRules),
    TArray<string>.Create('Offen', 'Zur Prüfung', 'Verifiziert'), ' zur prüfung ');
  Assert.AreEqual('Zustand nicht ändern|Offen|Verifiziert', string.Join('|', mChoices));
end;

procedure TAtlasTrackerReviewDialogTests.CommentFollowsResultsUntilEdited;
var
  mDialog: TAtlasTrackerReviewDialog;
  mState: TAtlasReviewState;
begin
  mState := Built(0);
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, mState, ReviewRules, TAtlasTrackerReview.cDefaultComment);
  try
    Assert.AreEqual('ATL-2052 prüfen', mDialog.Caption);
    Assert.AreEqual('Geprüft: Build Win64 Debug 0/0/0, Tests warten.', mDialog.Parts.Editor.Text);
    mState.Tested(14, 0);
    mDialog.ShowState(mState);
    Assert.AreEqual('Geprüft: Build Win64 Debug 0/0/0, 14 Tests bestanden.', mDialog.Parts.Editor.Text);
    // Vom Benutzer geändert: bleibt.
    mDialog.Parts.Editor.SetText('Sieht gut aus.');
    mState.Tested(12, 2);
    mDialog.ShowState(mState);
    Assert.AreEqual('Sieht gut aus.', mDialog.Parts.Editor.Text);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerReviewDialogTests.BackOnlyAfterSwitch;
var
  mDialog: TAtlasTrackerReviewDialog;
  mState: TAtlasReviewState;
  mCalls: Integer;
  mReturn: Boolean;
  mEvents: TAtlasReviewDialogEvents;
begin
  mState := TAtlasReviewState.Create('ATL-2052', False);
  mState.OwnBranch := 'issue/ATL-2060';
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, mState, ReviewRules, '');
  try
    Assert.AreEqual('Danach zurück zu issue/ATL-2060 (mein Stand)', mDialog.Parts.Back.Caption);
    Assert.IsFalse(mDialog.Parts.Back.Enabled, 'noch nicht gewechselt');
    Assert.AreEqual('Senden', mDialog.Parts.Send.Caption);
    mState.Branch := 'issue/ATL-2052';
    mState.Marks[TAtlasReviewStep.Switched] := TAtlasReviewMark.Done;
    mDialog.ShowState(mState);
    Assert.IsTrue(mDialog.Parts.Back.Enabled);
    Assert.AreEqual('Senden und zurück', mDialog.Parts.Send.Caption);
    mCalls := 0;
    mReturn := False;
    mEvents := Default(TAtlasReviewDialogEvents);
    mEvents.Closed :=
      procedure(AReturn: Boolean)
      begin
        Inc(mCalls);
        mReturn := AReturn;
      end;
    mDialog.Events := mEvents;
    mDialog.Parts.Later.Click;
    Assert.AreEqual(1, mCalls);
    Assert.IsTrue(mReturn);
  finally
    mDialog.Free;
  end;
  Assert.AreEqual(1, mCalls, 'Freigeben meldet nicht noch einmal');
end;

procedure TAtlasTrackerReviewDialogTests.ChangeUnderStateMachine;
var
  mDialog: TAtlasTrackerReviewDialog;
  mChange: TAtlasTrackerWrite;
begin
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mDialog.SetStates(TArray<string>.Create('Verifiziert', 'Offen'), Rules);
    Assert.AreEqual(3, Integer(mDialog.Parts.Choice.Items.Count));
    Assert.AreEqual(0, mDialog.Parts.Choice.ItemIndex, 'Vorgabe: Zustand nicht ändern');
    mDialog.Parts.Choice.ItemIndex := 1;
    mChange := mDialog.Change;
    Assert.AreEqual('verifiziert', mChange.Transition.Id);
    Assert.AreEqual('82-11', mChange.FieldId);
    Assert.AreEqual('ok', mChange.Comment);
    mDialog.Parts.Choice.ItemIndex := 0;
    Assert.AreEqual('', mDialog.Change.Transition.Id);
  finally
    mDialog.Free;
  end;
end;

/// <summary>Sperren ohne „Issue bearbeiten“ (AUpdate) bzw. „Kommentieren“ (AComment); '' = frei.</summary>
function Locks(const AUpdate, AComment: string): TAtlasTrackerWriteLocks;
begin
  Result := TAtlasTrackerWriteLocks.None;
  Result.State := AUpdate;
  Result.Close := AUpdate;
  Result.Assign := AUpdate;
  Result.Fields := AUpdate;
  Result.Comment := AComment;
end;

/// <summary>Aussehen von ADialog als Text: Ergebnis, „Senden“ und Kommentarfeld.</summary>
function Look(ADialog: TAtlasTrackerReviewDialog): string;
var
  mParts: TAtlasReviewDialogParts;
begin
  mParts := ADialog.Parts;
  Result := string.Join('|', TArray<string>.Create(BoolToStr(mParts.Choice.Enabled, True), mParts.Choice.Hint,
    mParts.Send.Caption, BoolToStr(mParts.Send.Enabled, True), mParts.Send.Hint, IntToStr(mParts.Send.Width),
    mParts.CommentLabel.Caption, mParts.CommentLabel.Hint, BoolToStr(mParts.Comment.ReadOnly, True),
    mParts.Comment.Hint, mParts.Note.Caption));
end;

procedure TAtlasTrackerReviewDialogTests.SendNeedsRight;
var
  mDialog: TAtlasTrackerReviewDialog;
  mEvents: TAtlasReviewDialogEvents;
  mSent: Integer;
  mFree: string;
begin
  mSent := 0;
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mEvents := Default(TAtlasReviewDialogEvents);
    mEvents.Send :=
      procedure(const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone)
      begin
        Inc(mSent);
      end;
    mDialog.Events := mEvents;
    mFree := Look(mDialog);
    mDialog.Parts.Locks.Apply(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual(mFree, Look(mDialog), 'volle Rechte: kein Unterschied');
    mDialog.Parts.Locks.Apply(Locks(cReason, ''));
    Assert.IsFalse(mDialog.Parts.Choice.Enabled);
    Assert.AreEqual(cReason, mDialog.Parts.Choice.Hint);
    Assert.IsFalse(mDialog.Parts.Send.Enabled);
    Assert.AreEqual('🔒 Senden und zurück', mDialog.Parts.Send.Caption);
    Assert.AreEqual(cReason, mDialog.Parts.Send.Hint);
    Assert.IsTrue(mDialog.Parts.Later.Enabled, 'später entscheiden geht immer');
    // Strg+Enter im Kommentarfeld fragt den Knopf nicht.
    mDialog.Parts.Editor.Events.Send(mDialog);
    Assert.AreEqual(0, mSent);
    Assert.AreEqual(cReason, mDialog.Parts.Note.Caption);
    mDialog.Parts.Locks.Apply(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual(mFree, Look(mDialog), 'wieder frei, auch der Hinweis ist weg');
    mDialog.Parts.Editor.Events.Send(mDialog);
    Assert.AreEqual(1, mSent);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerReviewDialogTests.LockedCommentSendsResultOnly;
var
  mDialog: TAtlasTrackerReviewDialog;
  mEvents: TAtlasReviewDialogEvents;
  mChange: TAtlasTrackerWrite;
  mSent: Integer;
begin
  mSent := 0;
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mEvents := Default(TAtlasReviewDialogEvents);
    mEvents.Send :=
      procedure(const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone)
      begin
        Inc(mSent);
        mChange := AChange;
      end;
    mDialog.Events := mEvents;
    mDialog.Parts.Comment.Text := 'Getippt';
    mDialog.Parts.Locks.Apply(Locks('', cReason));
    Assert.IsTrue(mDialog.Parts.Comment.ReadOnly);
    Assert.AreEqual('🔒 Kommentar:', mDialog.Parts.CommentLabel.Caption);
    Assert.IsFalse(mDialog.Parts.Send.Enabled, 'Zustand bleibt, Kommentar gesperrt: nichts zu senden');
    Assert.AreEqual(cReason, mDialog.Parts.Send.Hint);
    Assert.IsTrue(mDialog.Parts.Choice.Enabled);
    mDialog.SetStates(TArray<string>.Create('Verifiziert', 'Offen'), Rules);
    mDialog.Parts.Choice.ItemIndex := 1;
    mDialog.Parts.Choice.OnChange(mDialog.Parts.Choice);
    Assert.IsTrue(mDialog.Parts.Send.Enabled, 'das Ergebnis geht auch ohne Kommentar');
    // Neue Zustände setzen die Auswahl zurück.
    mDialog.SetStates(TArray<string>.Create('Verifiziert', 'Offen'), Rules);
    Assert.IsFalse(mDialog.Parts.Send.Enabled);
    mDialog.Parts.Choice.ItemIndex := 1;
    mDialog.Parts.Choice.OnChange(mDialog.Parts.Choice);
    mDialog.Parts.Send.Click;
    Assert.AreEqual(1, mSent);
    Assert.AreEqual('verifiziert', mChange.Transition.Id);
    Assert.AreEqual('', mChange.Comment, 'ohne Recht nicht gesendet');
    Assert.AreEqual('Getippt', mDialog.Parts.Comment.Text, 'Text bleibt für den Entwurf');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerReviewDialogTests.LockSurvivesCaptionChange;
var
  mDialog: TAtlasTrackerReviewDialog;
  mFree: string;
  mWidth: Integer;
begin
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mWidth := mDialog.Parts.Send.Width;
    mDialog.Parts.Locks.Apply(Locks(cReason, ''));
    Assert.IsTrue(mDialog.Parts.Send.Width > mWidth, 'Platz für das Schloss');
    mDialog.Parts.Back.Checked := False;
    mDialog.Parts.Back.OnClick(mDialog.Parts.Back);
    Assert.AreEqual('🔒 Senden', mDialog.Parts.Send.Caption);
    mDialog.Parts.Locks.Apply(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual('Senden', mDialog.Parts.Send.Caption);
    mDialog.Parts.Back.Checked := True;
    mDialog.Parts.Back.OnClick(mDialog.Parts.Back);
    mFree := Look(mDialog);
    Assert.IsFalse(mFree.Contains('🔒'));
    Assert.AreEqual(mWidth, mDialog.Parts.Send.Width);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerReviewDialogTests.LockWhileSending;
var
  mDialog: TAtlasTrackerReviewDialog;
  mEvents: TAtlasReviewDialogEvents;
  mDone: TAtlasTrackerSendDone;
begin
  mDone := nil;
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mEvents := Default(TAtlasReviewDialogEvents);
    mEvents.Send :=
      procedure(const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone)
      begin
        mDone := ADone;
      end;
    mDialog.Events := mEvents;
    mDialog.Parts.Send.Click;
    mDialog.Parts.Locks.Apply(Locks(cReason, ''));
    mDialog.Parts.Locks.Apply(TAtlasTrackerWriteLocks.None);
    Assert.IsFalse(mDialog.Parts.Send.Enabled, 'es wird noch gesendet');
    mDialog.Parts.Locks.Apply(Locks(cReason, ''));
    mDone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, ''));
    Assert.IsFalse(mDialog.Parts.Send.Enabled);
    Assert.AreEqual(cReason, mDialog.Parts.Send.Hint);
    Assert.IsTrue(mDialog.Parts.Later.Enabled);
  finally
    mDialog.Free;
  end;
  mDone := nil;
end;

procedure TAtlasTrackerReviewDialogTests.ViewForwardsLocks;
var
  mDialog: TAtlasTrackerReviewDialog;
  mView: IAtlasReviewDialog;
begin
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mView := TAtlasReviewDialogView.Create(mDialog);
    mView.SetLocks(Locks(cReason, ''));
    Assert.IsFalse(mDialog.Parts.Send.Enabled);
  finally
    mDialog.Free;
  end;
  mView.SetLocks(TAtlasTrackerWriteLocks.None);
  mView := nil;
end;

procedure TAtlasTrackerReviewDialogTests.NotesOutliveLockChanges;
var
  mDialog: TAtlasTrackerReviewDialog;
begin
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mDialog.Parts.Locks.Apply(Locks(cReason, ''));
    mDialog.Parts.Editor.Events.Send(mDialog);
    Assert.AreEqual(cReason, mDialog.Parts.Note.Caption);
    mDialog.Parts.Locks.Apply(Locks(cReason, cReason));
    Assert.AreEqual(cReason, mDialog.Parts.Note.Caption, 'gilt weiter');
    mDialog.ShowNote('Netzfehler');
    mDialog.Parts.Locks.Apply(TAtlasTrackerWriteLocks.None);
    Assert.AreEqual('Netzfehler', mDialog.Parts.Note.Caption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerReviewDialogTests.ChoiceClearsLockNote;
var
  mDialog: TAtlasTrackerReviewDialog;
begin
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mDialog.SetStates(TArray<string>.Create('Verifiziert', 'Offen'), Rules);
    mDialog.Parts.Locks.Apply(Locks('', cReason));
    mDialog.Parts.Editor.Events.Send(mDialog);
    Assert.AreEqual(cReason, mDialog.Parts.Note.Caption);
    mDialog.Parts.Choice.ItemIndex := 1;
    mDialog.Parts.Choice.OnChange(mDialog.Parts.Choice);
    Assert.IsTrue(mDialog.Parts.Send.Enabled);
    Assert.AreEqual('', mDialog.Parts.Note.Caption, 'der Grund gilt nicht mehr');
    mDialog.ShowNote('Netzfehler');
    mDialog.Parts.Choice.ItemIndex := 0;
    mDialog.Parts.Choice.OnChange(mDialog.Parts.Choice);
    Assert.AreEqual('Netzfehler', mDialog.Parts.Note.Caption, 'anderer Hinweis bleibt');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasTrackerReviewDialogTests.AskLocksApplyOnOpen;
var
  mDialogs: TAtlasReviewDialogs;
  mRef: IAtlasReviewDialogs;
  mAsk: TAtlasReviewAsk;
  mDialog: TAtlasTrackerReviewDialog;
begin
  mDialogs := TAtlasReviewDialogs.Create(nil);
  mRef := mDialogs;
  mAsk := Default(TAtlasReviewAsk);
  mAsk.State := Built(0);
  mAsk.Rules := ReviewRules;
  mAsk.Template := 'ok';
  mAsk.Locks := Locks(cReason, cReason);
  mDialog := mDialogs.NewDialog(mAsk);
  try
    Assert.IsFalse(mDialog.Parts.Send.Enabled);
    Assert.IsTrue(mDialog.Parts.Comment.ReadOnly);
    Assert.AreEqual(cReason, mDialog.Parts.Comment.Hint);
    Assert.IsTrue(mDialog.Parts.Comment.ShowHint);
  finally
    mDialog.Free;
  end;
  mRef := nil;
end;

procedure TAtlasTrackerReviewDialogTests.AskAudienceGoesWithChange;
var
  mDialogs: TAtlasReviewDialogs;
  mRef: IAtlasReviewDialogs;
  mAsk: TAtlasReviewAsk;
  mDialog: TAtlasTrackerReviewDialog;
begin
  mDialogs := TAtlasReviewDialogs.Create(nil);
  mRef := mDialogs;
  mAsk := Default(TAtlasReviewAsk);
  mAsk.State := Built(0);
  mAsk.Rules := ReviewRules;
  mAsk.Template := 'ok';
  mAsk.Audience := TAtlasAudienceChoice.Create(FixedDefault('Nur Entwicklung'), nil);
  mDialog := mDialogs.NewDialog(mAsk);
  try
    Assert.IsTrue(mDialog.Parts.Editor.Parts.Audience.Visible);
    Assert.AreEqual('Nur Entwicklung', mDialog.Change.Audience.Group.Name);
    mAsk.Audience.Select(0);
    Assert.IsFalse(mDialog.Change.Audience.Limited);
  finally
    mDialog.Free;
  end;
  mRef := nil;
end;

/// <summary>Abgelehnt mit 400; AWritten: Der Kommentar steht schon.</summary>
function Rejected(AWritten: Boolean): TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, '');
  Result.CommentWritten := AWritten;
end;

procedure TAtlasTrackerReviewDialogTests.WrittenCommentIsNotSentAgain;
var
  mDialog: TAtlasTrackerReviewDialog;
  mEvents: TAtlasReviewDialogEvents;
  mState: TAtlasReviewState;
  mChange: TAtlasTrackerWrite;
  mDone: TAtlasTrackerSendDone;
  mText: string;
  mSent, mClosed: Integer;
begin
  mDone := nil;
  mSent := 0;
  mClosed := 0;
  mState := Built(0);
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, mState, ReviewRules, TAtlasTrackerReview.cDefaultComment);
  try
    mEvents := Default(TAtlasReviewDialogEvents);
    mEvents.Send :=
      procedure(const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone)
      begin
        Inc(mSent);
        mChange := AChange;
        mDone := ADone;
      end;
    mEvents.Closed :=
      procedure(AReturn: Boolean)
      begin
        Inc(mClosed);
      end;
    mDialog.Events := mEvents;
    mDialog.SetStates(TArray<string>.Create('Verifiziert', 'Offen'), Rules);
    mDialog.Parts.Choice.ItemIndex := 1;
    mDialog.Parts.Send.Click;
    mText := mChange.Comment;
    Assert.AreEqual('Geprüft: Build Win64 Debug 0/0/0, Tests warten.', mText);
    mDone(Rejected(True));
    Assert.StartsWith('Der Kommentar steht schon, der Rest nicht.', mDialog.Parts.Note.Caption);
    Assert.IsTrue(mDialog.Parts.Comment.ReadOnly);
    mState.Tested(14, 0);
    mDialog.ShowState(mState);
    Assert.AreEqual(mText, mDialog.Parts.Editor.Text, 'gezeigt wird, was geschrieben ist');
    mDialog.Parts.Choice.ItemIndex := 2;
    mDialog.Parts.Send.Click;
    Assert.AreEqual(2, mSent);
    Assert.AreEqual('', mChange.Comment, 'kein zweiter Kommentar');
    Assert.AreEqual('offen', mChange.Transition.Id);
    mDone(Rejected(False));
    Assert.StartsWith('Der Kommentar steht schon, der Rest nicht.', mDialog.Parts.Note.Caption, 'gilt weiter');
    // Ein später fehlendes Recht betrifft ihn nicht mehr: „Zustand nicht ändern“ schließt nur noch.
    mDialog.Parts.Locks.Apply(Locks('', cReason));
    Assert.AreEqual('Kommentar:', mDialog.Parts.CommentLabel.Caption);
    mDialog.Parts.Choice.ItemIndex := 0;
    mDialog.Parts.Choice.OnChange(mDialog.Parts.Choice);
    mDialog.Parts.Send.Click;
    Assert.AreEqual(2, mSent, 'nichts mehr zu schreiben');
    Assert.AreEqual(1, mClosed);
  finally
    mDialog.Free;
  end;
  mDone := nil;
end;

procedure TAtlasTrackerReviewDialogTests.FailedCommentStaysOpen;
var
  mDialog: TAtlasTrackerReviewDialog;
  mEvents: TAtlasReviewDialogEvents;
  mChange: TAtlasTrackerWrite;
  mDone: TAtlasTrackerSendDone;
begin
  mDone := nil;
  mDialog := TAtlasTrackerReviewDialog.CreateDialog(nil, Built(0), ReviewRules, 'ok');
  try
    mEvents := Default(TAtlasReviewDialogEvents);
    mEvents.Send :=
      procedure(const AChange: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone)
      begin
        mChange := AChange;
        mDone := ADone;
      end;
    mDialog.Events := mEvents;
    mDialog.Parts.Send.Click;
    Assert.IsTrue(mDialog.Parts.Comment.ReadOnly, 'was hinausgeht, steht fest');
    mDone(Rejected(False));
    Assert.IsFalse(mDialog.Parts.Comment.ReadOnly);
    mDialog.Parts.Comment.Text := 'besser';
    mDialog.Parts.Send.Click;
    Assert.AreEqual('besser', mChange.Comment);
  finally
    mDialog.Free;
  end;
  mDone := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerReviewDialogTests);

end.
