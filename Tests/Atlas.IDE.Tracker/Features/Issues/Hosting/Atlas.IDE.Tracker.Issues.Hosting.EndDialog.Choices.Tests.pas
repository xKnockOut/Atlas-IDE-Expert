/// <summary>Tests zu den Entscheidungen des Dialogs „ATL-123 beenden“ ohne Fenster (#4382).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.EndDialog.Choices.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Workflow;

type
  /// <summary>Zielzustand, Abschluss, Sperren und Meldungen, gemessen mit den Regeln des Roots.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasEndDialogChoicesTests = class
  private const
    /// <summary>Grund der Sperren.</summary>
    cReason = 'Kein Recht';
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Regeln wie in der IDE.</summary>
    FRules: IAtlasEndRules;
  public
    /// <summary>Deutsche Texte und die Regeln des Roots.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zustände vom Tracker stehen hinter den eingestellten, ohne Doppelte.</summary>
    [Test]
    procedure StatesFollowConfiguredOnes;
    /// <summary>Vorwahl ist der erste Zielzustand, ohne Zielzustände „Zustand nicht ändern“.</summary>
    [Test]
    procedure PresetIsFirstEndState;
    /// <summary>Unter einer Zustandsmaschine nur die Übergänge, vorgewählt der erste erlaubte Wunsch.</summary>
    [Test]
    procedure StateMachineOffersTransitions;
    /// <summary>Der Hinweis „nicht erlaubt“ kommt nur, wenn der erste Wunsch ab hier nicht geht.</summary>
    [Test]
    procedure NotAllowedNamesFirstWish;
    /// <summary>Eintrag, Name von Hand und unbekannter Text führen zum passenden Übergang bzw. zu keinem.</summary>
    [Test]
    procedure TransitionFromText;
    /// <summary>Änderung: nicht ändern, Wert, Übergang; Zeilen des Kommentars mit #10.</summary>
    [Test]
    procedure ChangeFromEntry;
    /// <summary>Mit Pull Request bleibt das Issue offen, sonst entscheidet der Zielzustand.</summary>
    [Test]
    procedure ClosePresetFollowsPull;
    /// <summary>„Senden“ nennt den Schließgrund, ohne Recht zum Schließen nicht.</summary>
    [Test]
    procedure SendTextNamesClose;
    /// <summary>„Offen lassen“ heißt mit Pull Request „Schließt der Merge“.</summary>
    [Test]
    procedure KeepOpenTextNamesMerge;
    /// <summary>Ein Duplikat ohne gültiges Original hält das Senden auf, solange noch geschlossen wird.</summary>
    [Test]
    procedure DuplicateNeedsOriginal;
    /// <summary>Der Kommentar nennt das Original, solange der Benutzer ihn nicht geändert hat.</summary>
    [Test]
    procedure DuplicateCommentKeepsOwnText;
    /// <summary>Der Abschluss geht in die Änderung ein; ohne Abschnitt bleibt sie, wie sie ist.</summary>
    [Test]
    procedure ApplyAddsClose;
    /// <summary>Die Zeit nennt den Grund nicht, wenn sie gebucht oder im Projekt aus ist.</summary>
    [Test]
    procedure TimeReasonOnlyWhileOpen;
    /// <summary>Ein geschriebenes Feld nennt keinen Grund.</summary>
    [Test]
    procedure FieldReasonOnlyWhileOpen;
    /// <summary>Ein geschriebener Kommentar nennt keinen Grund, ein zurückgehaltener behält ihn.</summary>
    [Test]
    procedure WithheldCommentKeepsReason;
    /// <summary>Eine geschriebene Übergabe nennt keinen Grund, eine zurückgehaltene behält ihn.</summary>
    [Test]
    procedure WithheldHandOverKeepsReason;
    /// <summary>Der Entwurf entfällt nur, wenn der Kommentar gesendet oder leer ist.</summary>
    [Test]
    procedure DraftEndsWithSentComment;
    /// <summary>Die Ablehnung nennt ein gezeigtes Feld bzw. ein fehlendes aus dem Projekt.</summary>
    [Test]
    procedure RejectionNamesField;
    /// <summary>Hinweis nach einem gescheiterten Lauf: Duplikat, Pull Request, Tracker.</summary>
    [Test]
    procedure FailureNamesCause;
    /// <summary>Schritte mit ihrem Stand.</summary>
    [Test]
    procedure StepsNameTheirState;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.EndSteps,
  Atlas.IDE.Tracker.Issues.Hosting.EndDialog.Choices,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.Text.Lists;

/// <summary>Zielzustand mit den Zielen AEndStates.</summary>
function StateOf(const AEndStates: string): TAtlasEndStateChoice;
begin
  Result := Default(TAtlasEndStateChoice);
  Result.Options := TAtlasTrackerSyncOptions.Create(True, 'Status', '').WithStart('In Arbeit', False, '')
    .WithEnd(TTextLists.Parse(AEndStates), '');
end;

/// <summary>Zielzustand mit den Zielen AEndStates unter der Zustandsmaschine der Tests.</summary>
function MachineOf(const AEndStates: string): TAtlasEndStateChoice;
begin
  Result := StateOf(AEndStates);
  Result.Rules := NamedRules('offen');
end;

/// <summary>Felder des Dialogs: Zustand AState, Kommentar AComment, ohne Übergabe.</summary>
function EntryOf(const AState, AComment: string): TAtlasEndEntry;
begin
  Result := Default(TAtlasEndEntry);
  Result.State := AState;
  Result.Comment := AComment;
end;

/// <summary>Abschluss AClose von ATL-1 mit dem Original ADuplicateOf.</summary>
function CloseOf(const ARules: IAtlasEndRules; AClose: TAtlasTrackerClose; const ADuplicateOf: string):
  TAtlasEndCloseChoice;
begin
  Result := Default(TAtlasEndCloseChoice);
  Result.Rules := ARules;
  Result.Key := '#7';
  Result.Close := AClose;
  Result.DuplicateOf := ADuplicateOf;
end;

/// <summary>Fehler des Trackers mit dem Text AMessage.</summary>
function Rejected(const AMessage: string): TAtlasTrackerWriteResult;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, AMessage);
end;

{ TAtlasEndDialogChoicesTests }

procedure TAtlasEndDialogChoicesTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FRules := TAtlasEndRules.Create;
end;

procedure TAtlasEndDialogChoicesTests.TearDown;
begin
  FRules := nil;
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasEndDialogChoicesTests.StatesFollowConfiguredOnes;
var
  mState: TAtlasEndStateChoice;
begin
  mState := StateOf('Zur Prüfung, Erledigt');
  Assert.AreEqual('Zustand nicht ändern|Zur Prüfung|Erledigt', string.Join('|', mState.Choices));
  mState.States := TArray<string>.Create('erledigt', 'Offen', 'offen');
  Assert.AreEqual('Zustand nicht ändern|Zur Prüfung|Erledigt|Offen', string.Join('|', mState.Choices));
end;

procedure TAtlasEndDialogChoicesTests.PresetIsFirstEndState;
begin
  Assert.AreEqual('Zur Prüfung', StateOf('Zur Prüfung, Erledigt').Preset);
  Assert.AreEqual('Zustand nicht ändern', StateOf('').Preset);
end;

procedure TAtlasEndDialogChoicesTests.StateMachineOffersTransitions;
var
  mState: TAtlasEndStateChoice;
begin
  mState := MachineOf('Behoben, Offen');
  mState.States := TArray<string>.Create('Neu', 'Zurückgestellt');
  Assert.AreEqual('Zustand nicht ändern|Zur Prüfung geben|Zurückstellen|Abbrechen → Offen',
    string.Join('|', mState.Choices), 'die Zustände selbst stehen nicht zur Wahl');
  Assert.AreEqual('Abbrechen → Offen', mState.Preset);
  Assert.AreEqual('Zustand nicht ändern', MachineOf('Behoben').Preset, 'kein Wunsch ist erreichbar');
  Assert.AreEqual('Übergang (ab „In Bearbeitung“):', mState.Caption);
  mState.Rules.Current := '';
  Assert.AreEqual('Übergang:', mState.Caption);
  Assert.AreEqual('Zielzustand:', StateOf('').Caption);
end;

procedure TAtlasEndDialogChoicesTests.NotAllowedNamesFirstWish;
var
  mState: TAtlasEndStateChoice;
begin
  Assert.AreEqual('„Behoben“ ist ab „In Bearbeitung“ nicht erlaubt.', MachineOf('Behoben, Offen').NotAllowed);
  Assert.AreEqual('', MachineOf('Offen, Behoben').NotAllowed);
  Assert.AreEqual('', MachineOf('').NotAllowed, 'ohne Wunsch');
  mState := MachineOf('Behoben');
  mState.Rules.Current := '';
  Assert.AreEqual('', mState.NotAllowed, 'ohne bekannten Zustand');
end;

procedure TAtlasEndDialogChoicesTests.TransitionFromText;
var
  mState: TAtlasEndStateChoice;
begin
  mState := MachineOf('Offen');
  Assert.AreEqual(2, mState.TransitionOf(' abbrechen → offen '), 'Eintrag der Liste');
  Assert.AreEqual(1, mState.TransitionOf('zurückstellen'), 'Name von Hand');
  Assert.AreEqual(2, mState.TransitionOf('Offen'), 'Ziel von Hand');
  Assert.AreEqual(-1, mState.TransitionOf('Wartet'));
  Assert.AreEqual(-1, mState.TransitionOf('Zustand nicht ändern'));
end;

procedure TAtlasEndDialogChoicesTests.ChangeFromEntry;
var
  mChange: TAtlasTrackerWrite;
  mEntry: TAtlasEndEntry;
begin
  mEntry := EntryOf('Wartet', 'a'#13#10'b');
  mEntry.HandOver := True;
  mEntry.Assignee := 'anna';
  mChange := StateOf('Erledigt').Change(FRules, mEntry);
  Assert.AreEqual('Wartet', mChange.State);
  Assert.AreEqual('a'#10'b', mChange.Comment);
  Assert.AreEqual('anna', mChange.Assignee);
  mChange := StateOf('Erledigt').Change(FRules, EntryOf('zustand nicht ändern', 'x'));
  Assert.AreEqual('', mChange.State);
  Assert.AreEqual(Ord(TAtlasTrackerAssign.Keep), Ord(mChange.Assign));
  mChange := MachineOf('Offen').Change(FRules, EntryOf('Zur Prüfung geben', 'x'));
  Assert.AreEqual('review', mChange.Transition.Id);
  Assert.AreEqual('', mChange.State);
  mChange := MachineOf('Offen').Change(FRules, EntryOf('Wartet', 'x'));
  Assert.AreEqual('', mChange.Transition.Id);
  Assert.AreEqual('Wartet', mChange.State, 'ohne Übergang geht der Text als Wert hinaus');
  mChange := MachineOf('Offen').Change(FRules, EntryOf('Zustand nicht ändern', 'x'));
  Assert.AreEqual('', mChange.Transition.Id);
  Assert.AreEqual('', mChange.State);
end;

procedure TAtlasEndDialogChoicesTests.ClosePresetFollowsPull;
begin
  Assert.AreEqual(Ord(TAtlasTrackerClose.KeepOpen),
    Ord(TAtlasEndCloseChoice.Preset(FRules, 'Erledigt', True)));
  Assert.AreEqual(Ord(FRules.DefaultClose('Erledigt')),
    Ord(TAtlasEndCloseChoice.Preset(FRules, 'Erledigt', False)));
  Assert.AreNotEqual(Ord(TAtlasTrackerClose.KeepOpen),
    Ord(TAtlasEndCloseChoice.Preset(FRules, 'Erledigt', False)));
end;

procedure TAtlasEndDialogChoicesTests.SendTextNamesClose;
begin
  Assert.AreEqual('Als Duplikat schließen', TAtlasEndCloseChoice.SendText(TAtlasTrackerClose.Duplicate, '', True));
  Assert.AreEqual('Als nicht geplant schließen',
    TAtlasEndCloseChoice.SendText(TAtlasTrackerClose.NotPlanned, '', False));
  Assert.AreEqual('Senden', TAtlasEndCloseChoice.SendText(TAtlasTrackerClose.Completed, '', False));
  Assert.AreEqual('Pushen und PR anlegen', TAtlasEndCloseChoice.SendText(TAtlasTrackerClose.KeepOpen, '', True));
  Assert.AreEqual('Senden', TAtlasEndCloseChoice.SendText(TAtlasTrackerClose.Duplicate, cReason, False),
    'ohne Recht wird nichts geschlossen');
end;

procedure TAtlasEndDialogChoicesTests.KeepOpenTextNamesMerge;
begin
  Assert.AreEqual('Offen lassen', TAtlasEndCloseChoice.KeepOpenText(False));
  Assert.AreEqual('Schließt der Merge', TAtlasEndCloseChoice.KeepOpenText(True));
end;

procedure TAtlasEndDialogChoicesTests.DuplicateNeedsOriginal;
var
  mProgress: TAtlasTrackerEndProgress;
begin
  mProgress := TAtlasTrackerEndProgress.Empty;
  Assert.IsTrue(CloseOf(FRules, TAtlasTrackerClose.Duplicate, 'x').OriginalMissing('', mProgress));
  Assert.IsTrue(CloseOf(FRules, TAtlasTrackerClose.Duplicate, '#7').OriginalMissing('', mProgress), 'das Issue selbst');
  Assert.IsFalse(CloseOf(FRules, TAtlasTrackerClose.Duplicate, '#12').OriginalMissing('', mProgress));
  Assert.IsFalse(CloseOf(FRules, TAtlasTrackerClose.Completed, 'x').OriginalMissing('', mProgress));
  Assert.IsFalse(CloseOf(FRules, TAtlasTrackerClose.Duplicate, 'x').OriginalMissing(cReason, mProgress),
    'ohne Recht wird nichts geschlossen');
  mProgress.TransitionDone := True;
  Assert.IsFalse(CloseOf(FRules, TAtlasTrackerClose.Duplicate, 'x').OriginalMissing('', mProgress), 'schon geschlossen');
end;

procedure TAtlasEndDialogChoicesTests.DuplicateCommentKeepsOwnText;
var
  mText: string;
begin
  Assert.IsTrue(CloseOf(FRules, TAtlasTrackerClose.Duplicate, '12').Comment('Vorlage', 'Vorlage', mText));
  Assert.AreEqual('Duplikat von #12.', mText);
  Assert.IsFalse(CloseOf(FRules, TAtlasTrackerClose.Duplicate, '12').Comment('Eigener Text', 'Vorlage', mText));
  Assert.IsFalse(CloseOf(FRules, TAtlasTrackerClose.Duplicate, 'x').Comment('Vorlage', 'Vorlage', mText));
end;

procedure TAtlasEndDialogChoicesTests.ApplyAddsClose;
var
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWrite.Empty;
  mChange := CloseOf(FRules, TAtlasTrackerClose.Duplicate, ' 12 ').Apply(mChange);
  Assert.AreEqual(Ord(TAtlasTrackerClose.Duplicate), Ord(mChange.Close));
  Assert.AreEqual('#12', mChange.DuplicateOf);
  mChange := CloseOf(FRules, TAtlasTrackerClose.Duplicate, ' x ').Apply(TAtlasTrackerWrite.Empty);
  Assert.AreEqual('x', mChange.DuplicateOf, 'Ungültiges bleibt lesbar');
  mChange := CloseOf(FRules, TAtlasTrackerClose.ByState, '12').Apply(TAtlasTrackerWrite.Empty);
  Assert.AreEqual(Ord(TAtlasTrackerClose.ByState), Ord(mChange.Close));
  Assert.AreEqual('', mChange.DuplicateOf);
end;

procedure TAtlasEndDialogChoicesTests.TimeReasonOnlyWhileOpen;
var
  mLocks: TAtlasTrackerWriteLocks;
begin
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Time := cReason;
  Assert.AreEqual(cReason, TAtlasEndLockReasons.Time(mLocks, False, False));
  Assert.AreEqual('', TAtlasEndLockReasons.Time(mLocks, True, False), 'gebucht');
  Assert.AreEqual('', TAtlasEndLockReasons.Time(mLocks, False, True), 'Zeiterfassung aus');
end;

procedure TAtlasEndDialogChoicesTests.FieldReasonOnlyWhileOpen;
var
  mLocks: TAtlasTrackerWriteLocks;
begin
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Fields := cReason;
  Assert.AreEqual(cReason, TAtlasEndLockReasons.Field(mLocks, False));
  Assert.AreEqual('', TAtlasEndLockReasons.Field(mLocks, True));
end;

procedure TAtlasEndDialogChoicesTests.WithheldCommentKeepsReason;
var
  mLocks: TAtlasTrackerWriteLocks;
  mSent: TAtlasTrackerWrite;
  mProgress: TAtlasTrackerEndProgress;
begin
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Comment := cReason;
  mSent := TAtlasTrackerWrite.Empty;
  mSent.Comment := 'Fertig';
  mProgress := TAtlasTrackerEndProgress.Empty;
  Assert.AreEqual(cReason, TAtlasEndLockReasons.Comment(mLocks, mSent, mProgress));
  mProgress.CommentWritten := True;
  Assert.AreEqual('', TAtlasEndLockReasons.Comment(mLocks, mSent, mProgress), 'steht, Übergabe noch offen');
  mProgress.CommentWritten := False;
  mProgress.CommentDone := True;
  Assert.AreEqual('', TAtlasEndLockReasons.Comment(mLocks, mSent, mProgress));
  mSent.Comment := '';
  Assert.AreEqual(cReason, TAtlasEndLockReasons.Comment(mLocks, mSent, mProgress), 'zurückgehalten');
end;

procedure TAtlasEndDialogChoicesTests.WithheldHandOverKeepsReason;
var
  mLocks: TAtlasTrackerWriteLocks;
  mSent: TAtlasTrackerWrite;
  mProgress: TAtlasTrackerEndProgress;
begin
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Assign := cReason;
  mSent := TAtlasTrackerWrite.Empty;
  mSent.Assign := TAtlasTrackerAssign.User;
  mProgress := TAtlasTrackerEndProgress.Empty;
  mProgress.CommentWritten := True;
  Assert.AreEqual(cReason, TAtlasEndLockReasons.HandOver(mLocks, mSent, mProgress), 'nur der Kommentar steht');
  mProgress.CommentDone := True;
  Assert.AreEqual('', TAtlasEndLockReasons.HandOver(mLocks, mSent, mProgress));
  mSent.Assign := TAtlasTrackerAssign.Keep;
  Assert.AreEqual(cReason, TAtlasEndLockReasons.HandOver(mLocks, mSent, mProgress), 'zurückgehalten');
end;

procedure TAtlasEndDialogChoicesTests.DraftEndsWithSentComment;
var
  mSent: TAtlasTrackerWrite;
begin
  mSent := TAtlasTrackerWrite.Empty;
  Assert.IsFalse(TAtlasEndLockReasons.DraftDone(mSent, 'zurückgehalten'));
  Assert.IsTrue(TAtlasEndLockReasons.DraftDone(mSent, ' '#13#10));
  mSent.Comment := 'Fertig';
  Assert.IsTrue(TAtlasEndLockReasons.DraftDone(mSent, 'Fertig'));
end;

procedure TAtlasEndDialogChoicesTests.RejectionNamesField;
var
  mProgress: TAtlasTrackerEndProgress;
  mShown, mKnown: TArray<string>;
  mRejection: TAtlasEndRejection;
begin
  mShown := TArray<string>.Create('Ursache');
  mKnown := TArray<string>.Create('Status', 'Ursache', 'Notiz');
  mProgress := TAtlasTrackerEndProgress.Empty;
  mProgress.Outcome := Rejected('Bitte Notiz setzen.');
  mRejection := TAtlasEndRejection.Find(FRules, mProgress, mShown, mKnown);
  Assert.AreEqual('Notiz', mRejection.Field);
  Assert.AreEqual('Notiz', mRejection.Missing);
  mProgress.Outcome := Rejected('Bitte Ursache setzen.');
  mRejection := TAtlasEndRejection.Find(FRules, mProgress, mShown, mKnown);
  Assert.AreEqual('Ursache', mRejection.Field);
  Assert.AreEqual('', mRejection.Missing, 'wird schon gezeigt');
  mProgress.FailedField := 'Version';
  mRejection := TAtlasEndRejection.Find(FRules, mProgress, mShown, mKnown);
  Assert.AreEqual('Version', mRejection.Field, 'der Lauf nennt das Feld selbst');
  Assert.AreEqual('', mRejection.Missing);
  mProgress.FailedField := '';
  mProgress.Outcome := Rejected('Nein.');
  mRejection := TAtlasEndRejection.Find(FRules, mProgress, mShown, mKnown);
  Assert.AreEqual('', mRejection.Field);
  Assert.AreEqual('', mRejection.Missing);
end;

procedure TAtlasEndDialogChoicesTests.FailureNamesCause;
var
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
  mText: string;
begin
  mPlan := TAtlasTrackerEndPlan.Create(TAtlasTrackerWrite.Empty);
  mPlan.Change.DuplicateOf := '#99';
  mProgress := TAtlasTrackerEndProgress.Empty;
  mProgress.Outcome := Rejected('Unknown state');
  mText := FRules.ErrorText('ATL-1', mProgress.Outcome);
  Assert.IsTrue(mText <> '');
  Assert.AreEqual(mText, TAtlasEndResultText.Text(FRules, 'ATL-1', mPlan, mProgress, ''));
  Assert.IsTrue(TAtlasEndResultText.MayNameField(mProgress));
  mProgress.FailedStep := TAtlasTrackerEndStep.PullRequest;
  Assert.AreEqual(mText, TAtlasEndResultText.Text(FRules, 'ATL-1', mPlan, mProgress, ''), 'kein eigener Grund');
  Assert.IsFalse(TAtlasEndResultText.MayNameField(mProgress));
  mProgress.Pull.Outcome := TAtlasTrackerPullOutcome.Dirty;
  Assert.AreEqual(FRules.PullProblem(mProgress.Pull, mPlan.Pull.Head, 'o/r'),
    TAtlasEndResultText.Text(FRules, 'ATL-1', mPlan, mProgress, 'o/r'));
  Assert.AreNotEqual(mText, TAtlasEndResultText.Text(FRules, 'ATL-1', mPlan, mProgress, 'o/r'));
  mProgress.DuplicateMissing := True;
  Assert.Contains(TAtlasEndResultText.Text(FRules, 'ATL-1', mPlan, mProgress, ''), '#99');
  Assert.IsFalse(TAtlasEndResultText.MayNameField(mProgress));
end;

procedure TAtlasEndDialogChoicesTests.StepsNameTheirState;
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
  Assert.AreEqual('1 Zeit   2 Felder   3 Kommentar   4 Zustand', TAtlasEndResultText.StepsText(mPlan, mProgress));
  mProgress.TimeBooked := True;
  mProgress.Fail(mPlan, Rejected('x'));
  Assert.AreEqual('✓ 1 Zeit   ✗ 2 Felder   3 Kommentar   4 Zustand', TAtlasEndResultText.StepsText(mPlan, mProgress));
  mChange.State := '';
  mChange.Transition := TAtlasTrackerTransition.Create('review', 'Zur Prüfung geben');
  Assert.AreEqual('1 Kommentar   2 Übergang', TAtlasEndResultText.StepsText(TAtlasTrackerEndPlan.Create(mChange),
    TAtlasTrackerEndProgress.Empty));
end;

end.
