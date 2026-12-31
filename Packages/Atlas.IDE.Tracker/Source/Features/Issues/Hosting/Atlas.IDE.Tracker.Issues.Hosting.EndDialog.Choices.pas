/// <summary>Entscheidungen des Dialogs „ATL-123 beenden“ ohne Fenster: Zielzustand, Abschluss, Sperren und
/// Meldungen.</summary>
/// <remarks>Der Dialog (Hosting.EndDialog) liest seine Felder, fragt hier und zeigt die Antwort (#4382). Was gesendet
/// wird, entscheidet weiter das Feature über IAtlasEndRules.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.EndDialog.Choices;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Workflow;

type
  /// <summary>Was im Dialog eingetragen ist.</summary>
  TAtlasEndEntry = record
    /// <summary>Text der Klappliste Zielzustand bzw. Übergang.</summary>
    State: string;
    /// <summary>Kommentar mit den Zeilenenden des Memos.</summary>
    Comment: string;
    /// <summary>Häkchen „Zuständigkeit übergeben an“.</summary>
    HandOver: Boolean;
    /// <summary>Name dahinter.</summary>
    Assignee: string;
  end;

  /// <summary>Zielzustand bzw. unter einer Zustandsmaschine (#2122) der Übergang.</summary>
  TAtlasEndStateChoice = record
  strict private
    /// <summary>Einträge je Übergang: „Zustand nicht ändern“, dann Name mit bekanntem Ziel.</summary>
    function TransitionChoices: TArray<string>;
  public
    /// <summary>Einstellungen; EndStates sind die Wunschzustände, der erste ist der liebste.</summary>
    Options: TAtlasTrackerSyncOptions;
    /// <summary>Regeln des Zustandsfeldes vom Tracker.</summary>
    Rules: TAtlasTrackerStateRules;
    /// <summary>Werte des Zustandsfeldes vom Tracker.</summary>
    States: TArray<string>;
    /// <summary>Einträge der Klappliste: „Zustand nicht ändern“, dann die Wunschzustände und die übrigen vom Tracker
    /// ohne Doppelte; unter einer Zustandsmaschine nur die erlaubten Übergänge.</summary>
    function Choices: TArray<string>;
    /// <summary>Vorgewählter Eintrag: der erste (erreichbare) Wunschzustand, sonst „Zustand nicht ändern“.</summary>
    function Preset: string;
    /// <summary>Beschriftung der Klappliste.</summary>
    function Caption: string;
    /// <summary>Hinweis, dass der erste Wunschzustand ab hier nicht erlaubt ist; '' sonst.</summary>
    function NotAllowed: string;
    /// <summary>Übergang zum Text AText (Index in Rules.Transitions): Eintrag der Liste oder von Hand Name, Kennung
    /// bzw. Ziel; -1 = keiner.</summary>
    function TransitionOf(const AText: string): Integer;
    /// <summary>Änderung zu AEntry. Ohne passenden Übergang geht der Text als Wert hinaus; YouTrack begründet die
    /// Ablehnung.</summary>
    function Change(const ARules: IAtlasEndRules; const AEntry: TAtlasEndEntry): TAtlasTrackerWrite;
  end;

  /// <summary>Gewählter Abschluss (#2135, GitHub) mit dem Original eines Duplikats.</summary>
  TAtlasEndCloseChoice = record
    /// <summary>Regeln des Roots.</summary>
    Rules: IAtlasEndRules;
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Gewählter Abschluss; ByState ohne den Abschnitt.</summary>
    Close: TAtlasTrackerClose;
    /// <summary>Text hinter „Duplikat von“.</summary>
    DuplicateOf: string;
    /// <summary>AChange mit dem Abschluss; ohne den Abschnitt unverändert.</summary>
    function Apply(const AChange: TAtlasTrackerWrite): TAtlasTrackerWrite;
    /// <summary>„Duplikat von“ ohne gültiges Original: nicht senden. Ist das Schließen gesperrt (AReason) oder nach
    /// AProgress schon geschrieben, hält es nichts auf.</summary>
    function OriginalMissing(const AReason: string; const AProgress: TAtlasTrackerEndProgress): Boolean;
    /// <summary>„Duplikat von #n.“ für den Kommentar. False ohne gültiges Original oder wenn der Kommentar ACurrent
    /// nicht mehr der vom Dialog eingesetzte AFilled ist.</summary>
    function Comment(const ACurrent, AFilled: string; out AText: string): Boolean;
    /// <summary>Vorbelegung: mit Pull Request „Offen lassen“ (schließt der Merge), sonst nach dem Zielzustand
    /// AState.</summary>
    class function Preset(const ARules: IAtlasEndRules; const AState: string; APull: Boolean): TAtlasTrackerClose;
      static;
    /// <summary>Beschriftung von „Senden“; mit gesperrtem Schließen (AReason) bleibt sie neutral.</summary>
    class function SendText(AClose: TAtlasTrackerClose; const AReason: string; APull: Boolean): string; static;
    /// <summary>Beschriftung von „Offen lassen“; mit Pull Request schließt der Merge („Closes #n“).</summary>
    class function KeepOpenText(APull: Boolean): string; static;
  end;

  /// <summary>Grund je Abschnitt (#2437), '' = frei. Geschriebenes nennt keinen Grund: Es ist ohne Schloss zu.
  /// </summary>
  TAtlasEndLockReasons = record
    /// <summary>Zeit; gebucht (ABooked) oder im Projekt aus (AOff) zählt das Recht nicht.</summary>
    class function Time(const ALocks: TAtlasTrackerWriteLocks; ABooked, AOff: Boolean): string; static;
    /// <summary>Feld, das schon geschrieben ist (ADone) oder nicht.</summary>
    class function Field(const ALocks: TAtlasTrackerWriteLocks; ADone: Boolean): string; static;
    /// <summary>Der Kommentar steht, auch wenn die Übergabe desselben Schritts noch offen ist (#2436).</summary>
    class function CommentStands(const AProgress: TAtlasTrackerEndProgress): Boolean; static;
    /// <summary>Kommentar; ein beim Schreiben von ASent zurückgehaltener behält seinen Grund.</summary>
    class function Comment(const ALocks: TAtlasTrackerWriteLocks; const ASent: TAtlasTrackerWrite;
      const AProgress: TAtlasTrackerEndProgress): string; static;
    /// <summary>Übergabe; eine beim Schreiben von ASent zurückgehaltene behält ihren Grund.</summary>
    class function HandOver(const ALocks: TAtlasTrackerWriteLocks; const ASent: TAtlasTrackerWrite;
      const AProgress: TAtlasTrackerEndProgress): string; static;
    /// <summary>Der Entwurf wird nicht mehr gebraucht: Der Kommentar ging mit ASent hinaus oder AText ist leer.
    /// </summary>
    class function DraftDone(const ASent: TAtlasTrackerWrite; const AText: string): Boolean; static;
  end;

  /// <summary>Feld, an dem der Tracker die Änderung ablehnt (#2123).</summary>
  TAtlasEndRejection = record
    /// <summary>Genanntes Feld; '' ohne.</summary>
    Field: string;
    /// <summary>Field, wenn der Dialog es noch nicht zeigt und das Projekt es kennt; '' sonst.</summary>
    Missing: string;
    /// <summary>Feld zur Ablehnung in AProgress, zuerst unter den gezeigten AShown, dann unter den bekannten AKnown.
    /// </summary>
    class function Find(const ARules: IAtlasEndRules; const AProgress: TAtlasTrackerEndProgress;
      const AShown, AKnown: TArray<string>): TAtlasEndRejection; static;
  end;

  /// <summary>Texte zum Ergebnis eines Laufs.</summary>
  TAtlasEndResultText = record
  strict private
    /// <summary>Name des Schritts AStep; der letzte heißt unter einer Zustandsmaschine „Übergang“.</summary>
    class function StepName(const APlan: TAtlasTrackerEndPlan; AStep: TAtlasTrackerEndStep): string; static;
  public
    /// <summary>Hinweis zu einem gescheiterten Lauf von APlan: unbekanntes Original, Grund ohne Pull Request
    /// (Repository ARepository) oder die Antwort des Trackers.</summary>
    class function Text(const ARules: IAtlasEndRules; const AKey: string; const APlan: TAtlasTrackerEndPlan;
      const AProgress: TAtlasTrackerEndProgress; const ARepository: string): string; static;
    /// <summary>Die Antwort kann ein Feld nennen: nicht bei fehlendem Original oder Pull Request.</summary>
    class function MayNameField(const AProgress: TAtlasTrackerEndProgress): Boolean; static;
    /// <summary>„✓ 1 Zeit   ✗ 2 Felder   3 Kommentar   4 Übergang“: geplante Schritte mit ihrem Stand.</summary>
    class function StepsText(const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress): string;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  /// <summary>Zeichen vor einem geschriebenen Schritt.</summary>
  cDoneMark = '✓ ';
  /// <summary>Zeichen vor dem gescheiterten Schritt.</summary>
  cFailedMark = '✗ ';

/// <summary>AText steht in AValues (ohne Groß- und Kleinschreibung).</summary>
function Contains(const AValues: TArray<string>; const AText: string): Boolean;
var
  mValue: string;
begin
  Result := False;
  for mValue in AValues do
  begin
    Result := Result or SameText(mValue, AText);
  end;
end;

{ TAtlasEndStateChoice }

function TAtlasEndStateChoice.TransitionChoices: TArray<string>;
var
  mTransition: TAtlasTrackerTransition;
  mKnown: TArray<string>;
begin
  // Die Zustände verraten nur die Ziele der Übergänge.
  mKnown := Options.EndStates + States;
  Result := TArray<string>.Create(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndKeepState));
  for mTransition in Rules.Transitions do
  begin
    Result := Result + [TAtlasTrackerTransitions.ChoiceText(mTransition, mKnown)];
  end;
end;

function TAtlasEndStateChoice.Choices: TArray<string>;
var
  mState: string;
begin
  if Rules.StateMachine then
  begin
    Result := TransitionChoices;
    Exit;
  end;
  Result := TArray<string>.Create(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndKeepState))
    + Options.EndStates;
  for mState in States do
  begin
    if not Contains(Result, mState) then
    begin
      Result := Result + [mState];
    end;
  end;
end;

function TAtlasEndStateChoice.Preset: string;
var
  mChoices: TArray<string>;
  mIndex: Integer;
begin
  mChoices := Choices;
  if Rules.StateMachine then
  begin
    mIndex := TAtlasTrackerTransitions.Preferred(Rules, Options.EndStates) + 1;
  end
  else
  begin
    mIndex := Min(1, Length(Options.EndStates));
  end;
  Result := mChoices[mIndex];
end;

function TAtlasEndStateChoice.Caption: string;
begin
  if not Rules.StateMachine then
  begin
    Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndState);
  end
  else if Rules.Current = '' then
  begin
    Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndTransition);
  end
  else
  begin
    Result := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerEndTransitionFrom, [Rules.Current]);
  end;
end;

function TAtlasEndStateChoice.NotAllowed: string;
begin
  Result := '';
  if (Length(Options.EndStates) = 0) or (Rules.Current = '') then
  begin
    Exit;
  end;
  if TAtlasTrackerTransitions.Into(Rules, TArray<string>.Create(Options.EndStates[0])) < 0 then
  begin
    Result := TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerEndNotAllowed,
      [Options.EndStates[0], Rules.Current]);
  end;
end;

function TAtlasEndStateChoice.TransitionOf(const AText: string): Integer;
var
  mChoices: TArray<string>;
  mIndex: Integer;
begin
  mChoices := TransitionChoices;
  for mIndex := 1 to High(mChoices) do
  begin
    if SameText(Trim(AText), mChoices[mIndex]) then
    begin
      Exit(mIndex - 1);
    end;
  end;
  // Von Hand eingetragen: Name, Kennung oder Ziel eines Übergangs.
  Result := TAtlasTrackerTransitions.Preferred(Rules, TArray<string>.Create(Trim(AText)));
end;

function TAtlasEndStateChoice.Change(const ARules: IAtlasEndRules; const AEntry: TAtlasEndEntry): TAtlasTrackerWrite;
var
  mState, mComment: string;
  mTransition: Integer;
begin
  mComment := StringReplace(AEntry.Comment, #13#10, #10, [rfReplaceAll]);
  mState := AEntry.State;
  if SameText(mState, TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndKeepState)) then
  begin
    mState := '';
  end;
  mTransition := -1;
  if Rules.StateMachine and (mState <> '') then
  begin
    mTransition := TransitionOf(mState);
  end;
  if mTransition >= 0 then
  begin
    Result := ARules.EndTransition(Options, Rules, mTransition, mComment, AEntry.HandOver, AEntry.Assignee);
  end
  else
  begin
    Result := ARules.EndChange(Options, mState, mComment, AEntry.HandOver, AEntry.Assignee);
  end;
end;

{ TAtlasEndCloseChoice }

function TAtlasEndCloseChoice.Apply(const AChange: TAtlasTrackerWrite): TAtlasTrackerWrite;
var
  mKey: string;
begin
  Result := AChange;
  if Close = TAtlasTrackerClose.ByState then
  begin
    Exit;
  end;
  if not Rules.DuplicateKey(Key, DuplicateOf, mKey) then
  begin
    mKey := Trim(DuplicateOf);
  end;
  Result := Rules.WithClose(AChange, Close, mKey,
    TAtlasGitHubStrings.Fmt(TAtlasGitHubTextId.EndDuplicateComment, [mKey]));
end;

function TAtlasEndCloseChoice.OriginalMissing(const AReason: string;
  const AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mKey: string;
begin
  Result := (Close = TAtlasTrackerClose.Duplicate) and not AProgress.TransitionDone and (AReason = '') and
    not Rules.DuplicateKey(Key, DuplicateOf, mKey);
end;

function TAtlasEndCloseChoice.Comment(const ACurrent, AFilled: string; out AText: string): Boolean;
var
  mKey: string;
begin
  AText := '';
  Result := Rules.DuplicateKey(Key, DuplicateOf, mKey) and (ACurrent = AFilled);
  if Result then
  begin
    AText := TAtlasGitHubStrings.Fmt(TAtlasGitHubTextId.EndDuplicateComment, [mKey]);
  end;
end;

class function TAtlasEndCloseChoice.Preset(const ARules: IAtlasEndRules; const AState: string;
  APull: Boolean): TAtlasTrackerClose;
begin
  Result := TAtlasTrackerClose.KeepOpen;
  if not APull then
  begin
    Result := ARules.DefaultClose(AState);
  end;
end;

class function TAtlasEndCloseChoice.SendText(AClose: TAtlasTrackerClose; const AReason: string;
  APull: Boolean): string;
begin
  // Ohne Recht wird nichts geschlossen, was auch immer gewählt ist.
  if (AClose = TAtlasTrackerClose.Duplicate) and (AReason = '') then
  begin
    Result := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndSendDuplicate);
  end
  else if (AClose = TAtlasTrackerClose.NotPlanned) and (AReason = '') then
  begin
    Result := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndSendNotPlanned);
  end
  else if APull then
  begin
    Result := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndSendPull);
  end
  else
  begin
    Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerEndSend);
  end;
end;

class function TAtlasEndCloseChoice.KeepOpenText(APull: Boolean): string;
begin
  Result := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndCloseKeepOpen);
  if APull then
  begin
    Result := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndCloseByMerge);
  end;
end;

{ TAtlasEndLockReasons }

class function TAtlasEndLockReasons.Time(const ALocks: TAtlasTrackerWriteLocks; ABooked, AOff: Boolean): string;
begin
  Result := '';
  if not ABooked and not AOff then
  begin
    Result := ALocks.Time;
  end;
end;

class function TAtlasEndLockReasons.Field(const ALocks: TAtlasTrackerWriteLocks; ADone: Boolean): string;
begin
  Result := '';
  if not ADone then
  begin
    Result := ALocks.Fields;
  end;
end;

class function TAtlasEndLockReasons.CommentStands(const AProgress: TAtlasTrackerEndProgress): Boolean;
begin
  Result := AProgress.CommentDone or AProgress.CommentWritten;
end;

class function TAtlasEndLockReasons.Comment(const ALocks: TAtlasTrackerWriteLocks; const ASent: TAtlasTrackerWrite;
  const AProgress: TAtlasTrackerEndProgress): string;
begin
  Result := ALocks.Comment;
  if CommentStands(AProgress) and (ASent.Comment <> '') then
  begin
    Result := '';
  end;
end;

class function TAtlasEndLockReasons.HandOver(const ALocks: TAtlasTrackerWriteLocks; const ASent: TAtlasTrackerWrite;
  const AProgress: TAtlasTrackerEndProgress): string;
begin
  Result := ALocks.Assign;
  if AProgress.CommentDone and (ASent.Assign <> TAtlasTrackerAssign.Keep) then
  begin
    Result := '';
  end;
end;

class function TAtlasEndLockReasons.DraftDone(const ASent: TAtlasTrackerWrite; const AText: string): Boolean;
begin
  Result := (ASent.Comment <> '') or (Trim(AText) = '');
end;

{ TAtlasEndRejection }

class function TAtlasEndRejection.Find(const ARules: IAtlasEndRules; const AProgress: TAtlasTrackerEndProgress;
  const AShown, AKnown: TArray<string>): TAtlasEndRejection;
begin
  Result.Missing := '';
  Result.Field := AProgress.FailedField;
  if Result.Field = '' then
  begin
    Result.Field := ARules.MentionedField(AProgress.Outcome.Message, AShown);
  end;
  if Result.Field = '' then
  begin
    Result.Missing := ARules.MentionedField(AProgress.Outcome.Message, AKnown);
    Result.Field := Result.Missing;
  end;
end;

{ TAtlasEndResultText }

class function TAtlasEndResultText.StepName(const APlan: TAtlasTrackerEndPlan; AStep: TAtlasTrackerEndStep): string;
begin
  case AStep of
    TAtlasTrackerEndStep.Time:
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepTime);
    TAtlasTrackerEndStep.Fields:
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepFields);
    TAtlasTrackerEndStep.PullRequest:
      Result := TAtlasGitHubStrings.Text(TAtlasGitHubTextId.EndPullStep);
    TAtlasTrackerEndStep.Comment:
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepComment);
  else
    Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepState);
    if APlan.Change.Transition.Id <> '' then
    begin
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerStepTransition);
    end;
  end;
end;

class function TAtlasEndResultText.Text(const ARules: IAtlasEndRules; const AKey: string;
  const APlan: TAtlasTrackerEndPlan; const AProgress: TAtlasTrackerEndProgress; const ARepository: string): string;
begin
  Result := '';
  if AProgress.DuplicateMissing then
  begin
    Result := TAtlasGitHubStrings.Fmt(TAtlasGitHubTextId.EndDuplicateUnknown, [APlan.Change.DuplicateOf]);
  end
  else if AProgress.FailedStep = TAtlasTrackerEndStep.PullRequest then
  begin
    // Kein Pull Request: ungesicherte Änderungen, Fork bzw. Push gescheitert (#2136).
    Result := ARules.PullProblem(AProgress.Pull, APlan.Pull.Head, ARepository);
  end;
  if Result = '' then
  begin
    Result := ARules.ErrorText(AKey, AProgress.Outcome);
  end;
end;

class function TAtlasEndResultText.MayNameField(const AProgress: TAtlasTrackerEndProgress): Boolean;
begin
  Result := not AProgress.DuplicateMissing and (AProgress.FailedStep <> TAtlasTrackerEndStep.PullRequest);
end;

class function TAtlasEndResultText.StepsText(const APlan: TAtlasTrackerEndPlan;
  const AProgress: TAtlasTrackerEndProgress): string;
var
  mStep: TAtlasTrackerEndStep;
  mParts: TArray<string>;
  mMark: string;
begin
  mParts := nil;
  for mStep := Low(TAtlasTrackerEndStep) to High(TAtlasTrackerEndStep) do
  begin
    case AProgress.StateOf(APlan, mStep) of
      TAtlasTrackerStepState.Skipped:
        Continue;
      TAtlasTrackerStepState.Done:
        mMark := cDoneMark;
      TAtlasTrackerStepState.Failed:
        mMark := cFailedMark;
    else
      mMark := '';
    end;
    mParts := mParts + [mMark + IntToStr(Length(mParts) + 1) + ' ' + StepName(APlan, mStep)];
  end;
  Result := string.Join('   ', mParts);
end;

end.
