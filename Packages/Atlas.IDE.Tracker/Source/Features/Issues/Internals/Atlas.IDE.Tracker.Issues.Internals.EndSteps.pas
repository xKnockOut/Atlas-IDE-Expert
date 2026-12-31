/// <summary>„Beenden“ in der Reihenfolge des Ablaufs ohne VCL: Zeit, Felder, Zustand, Kommentar und
/// Abschluss.</summary>
/// <remarks>
/// „Beenden“ in der Reihenfolge des Ablaufs (#2123), ohne VCL und Open Tools
/// API. Regeln eines Trackers (YouTrack-Workflows) lassen ein Issue oft erst
/// weiter, wenn Aufwand gebucht und Felder gesetzt sind; sie lehnen den
/// Zustandswechsel sonst mit eigenem Text ab.
/// - TAtlasTrackerEndPlan: was der Dialog schreiben will: Zeit (Work Item),
///   Felder (issues.endFields, nur mit Wert), Kommentar samt Zuständigkeit und
///   zuletzt Zustand bzw. Übergang (#2122).
/// - Run schreibt der Reihe nach Zeit → Felder → Pull Request (#2136) →
///   Kommentar → Übergang und hält beim ersten Fehler an. TAtlasTrackerEndProgress merkt sich, was schon
///   geschrieben ist; ein zweiter Lauf mit demselben Fortschritt überspringt
///   es (keine doppelte Zeitbuchung, kein zweiter Kommentar). Steht der
///   Kommentar und nur die Übergabe desselben Schritts scheiterte (#2436,
///   CommentWritten), schreibt der nächste Lauf bloß sie. Ein Feld zählt
///   mit Namen und Wert: Wer den Wert ändert, schreibt es neu.
/// - Schließgrund „Duplikat“ (#2135): Vor dem ersten Schritt prüft Run, dass
///   das Original nicht das Issue selbst ist und es gibt (Lookup des
///   Anbieters); sonst wird nichts geschrieben (DuplicateMissing).
/// - Sichtbarkeit (#2436): Ebenso sucht Run vor dem ersten Schritt die Gruppe
///   des Kommentars; gibt es sie nicht, wird auch keine Zeit gebucht und kein
///   Pull Request angelegt.
/// - Pull Request (#2136, GitHub): Plan.Pull; den Schritt (Push und Anlegen)
///   führt TAtlasTrackerEndCall.Pull aus, das Ergebnis steht in Progress.Pull.
///   Ein angelegter bzw. vorhandener Pull Request gilt als geschrieben.
/// - MentionedField sucht im Text einer Ablehnung den Namen eines Feldes
///   (ganzes Wort, ohne Groß-/Kleinschreibung; der längste gewinnt), damit der
///   Dialog die Zeile markieren bzw. „Feld hinzufügen“ anbieten kann. Ob eine
///   Regel das Feld nennt, hängt vom Ablauf ab: eine Hilfe, keine Garantie.
/// Alles im Hintergrund; je Schritt höchstens ATimeoutMs, nichts wird
/// wiederholt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.EndSteps;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
{$SCOPEDENUMS ON}
{$SCOPEDENUMS OFF}

  /// <summary>Pull Request ASpec pushen und anlegen (#2136); im Hintergrund.</summary>
  TAtlasTrackerPullRun = reference to function(const ASpec: TAtlasTrackerPullSpec): TAtlasTrackerPullResult;

  /// <summary>Wohin geschrieben wird: Schreibzugriffe des Anbieters (Zeit und Felder dürfen nil sein, dann
  /// scheitert der Schritt mit UnknownProvider), Ziel, Transport, Kennung, Zeitgrenze je Schritt.</summary>
  TAtlasTrackerEndCall = record
    /// <summary>Für die Prüfungen vor dem ersten Schritt: Original eines Duplikats (#2135, Lookup) und Gruppe des
    /// Kommentars (#2436); nil = ohne Prüfung.</summary>
    Provider: IAtlasTrackerProvider;
    Writer: IAtlasTrackerWriter;
    Time: IAtlasTrackerTimeWriter;
    Fields: IAtlasTrackerFields;
    /// <summary>Pull Request anlegen (#2136); nil = der Schritt scheitert mit UnknownProvider.</summary>
    Pull: TAtlasTrackerPullRun;
    Target: TAtlasTrackerTarget;
    Transport: IAtlasCiTransport;
    Key: string;
    TimeoutMs: Integer;
  end;

  TAtlasTrackerEndSteps = class
  public
    /// <summary>Offene Schritte von APlan der Reihe nach schreiben, beim ersten Fehler anhalten. Im Hintergrund.
    /// </summary>
    class procedure Run(const ACall: TAtlasTrackerEndCall; const APlan: TAtlasTrackerEndPlan;
      var AProgress: TAtlasTrackerEndProgress); static;
    /// <summary>Längster Name aus ANames, der in AText als ganzes Wort steht; '' ohne.</summary>
    class function MentionedField(const AText: string; const ANames: TArray<string>): string; static;
  end;

  /// <summary>Regeln des Beenden-Dialogs für das Fenster (IAtlasEndRules): Änderung, Abschluss, Duplikat,
  /// genanntes Feld, Fehlertexte; reicht an TAtlasTrackerWorkflow, TAtlasTrackerEndSteps und die Meldungstexte weiter.
  /// </summary>
  TAtlasEndRules = class(TInterfacedObject, IAtlasEndRules)
  public
    /// <inheritdoc/>
    function EndChange(const AOptions: TAtlasTrackerSyncOptions; const AState, AComment: string;
      AHandOver: Boolean; const AAssignee: string): TAtlasTrackerWrite;
    /// <inheritdoc/>
    function EndTransition(const AOptions: TAtlasTrackerSyncOptions; const ARules: TAtlasTrackerStateRules;
      AIndex: Integer; const AComment: string; AHandOver: Boolean; const AAssignee: string): TAtlasTrackerWrite;
    /// <inheritdoc/>
    function DefaultClose(const AState: string): TAtlasTrackerClose;
    /// <inheritdoc/>
    function WithClose(const AChange: TAtlasTrackerWrite; AClose: TAtlasTrackerClose;
      const ADuplicateOf, ANote: string): TAtlasTrackerWrite;
    /// <inheritdoc/>
    function DuplicateKey(const AKey, AText: string; out ADuplicate: string): Boolean;
    /// <inheritdoc/>
    function MentionedField(const AText: string; const ANames: TArray<string>): string;
    /// <inheritdoc/>
    function ErrorText(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
    /// <inheritdoc/>
    function PullProblem(const APull: TAtlasTrackerPullResult; const AHead, ARepository: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.Character,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Internals.Workflow,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

{ TAtlasTrackerEndSteps }

/// <summary>Lauf hält bei AStep an: Ergebnis merken.</summary>
procedure Stopped(var AProgress: TAtlasTrackerEndProgress; AStep: TAtlasTrackerEndStep;
  const AResult: TAtlasTrackerWriteResult);
begin
  AProgress.Failed := True;
  AProgress.FailedStep := AStep;
  AProgress.Outcome := AResult;
end;

/// <summary>Offene Felder der Reihe nach; False, sobald eines scheitert.</summary>
function RunFields(const ACall: TAtlasTrackerEndCall; const APlan: TAtlasTrackerEndPlan;
  var AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mField: TAtlasTrackerFieldValue;
  mResult: TAtlasTrackerWriteResult;
begin
  for mField in APlan.Fields do
  begin
    if AProgress.FieldDone(mField) then
    begin
      Continue;
    end;
    if ACall.Fields = nil then
    begin
      mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.UnknownProvider, 0, '');
    end
    else
    begin
      mResult := ACall.Fields.SetField(ACall.Target, ACall.Transport, ACall.Key, mField.Name, mField.Value,
        ACall.TimeoutMs);
    end;
    if not mResult.Succeeded then
    begin
      AProgress.FailedField := mField.Name;
      Stopped(AProgress, TAtlasTrackerEndStep.Fields, mResult);
      Exit(False);
    end;
    AProgress.FieldsDone := AProgress.FieldsDone + [mField.Key];
  end;
  Result := True;
end;

/// <summary>Zeit buchen, wenn geplant und noch nicht gebucht; False bei Fehler.</summary>
function RunTime(const ACall: TAtlasTrackerEndCall; const APlan: TAtlasTrackerEndPlan;
  var AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mResult: TAtlasTrackerWriteResult;
begin
  Result := True;
  if not APlan.Has(TAtlasTrackerEndStep.Time) or AProgress.TimeBooked then
  begin
    Exit;
  end;
  if ACall.Time = nil then
  begin
    mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.UnknownProvider, 0, '');
  end
  else
  begin
    mResult := ACall.Time.BookTime(ACall.Target, ACall.Transport, ACall.Key, APlan.Time, ACall.TimeoutMs);
  end;
  AProgress.TimeBooked := mResult.Succeeded;
  if not mResult.Succeeded then
  begin
    Stopped(AProgress, TAtlasTrackerEndStep.Time, mResult);
  end;
  Result := mResult.Succeeded;
end;

/// <summary>Ergebnis eines Pull Requests als Schreibergebnis: Ok, wenn er steht; sonst der Fehler (Dirty, Foreign
/// und PushFailed als Invalid, Text in AProgress.Pull).</summary>
function PullResult(const APull: TAtlasTrackerPullResult): TAtlasTrackerWriteResult;
begin
  if APull.Stands then
  begin
    Result := TAtlasTrackerWriteResult.Ok;
  end
  else if APull.Outcome = TAtlasTrackerPullOutcome.Failed then
  begin
    Result := TAtlasTrackerWriteResult.Failed(APull.Error, APull.Status, APull.Message);
  end
  else
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 0, APull.Message);
  end;
end;

/// <summary>Pull Request pushen und anlegen, wenn geplant und noch keiner steht; False bei Fehler.</summary>
function RunPull(const ACall: TAtlasTrackerEndCall; const APlan: TAtlasTrackerEndPlan;
  var AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mResult: TAtlasTrackerWriteResult;
begin
  Result := True;
  if not APlan.Pull.Wanted or AProgress.Pull.Stands then
  begin
    Exit;
  end;
  if Assigned(ACall.Pull) then
  begin
    AProgress.Pull := ACall.Pull(APlan.Pull);
  end
  else
  begin
    AProgress.Pull := TAtlasTrackerPullResult.Failure(TAtlasCiFetchError.UnknownProvider, 0, '');
  end;
  mResult := PullResult(AProgress.Pull);
  if not mResult.Succeeded then
  begin
    Stopped(AProgress, TAtlasTrackerEndStep.PullRequest, mResult);
  end;
  Result := mResult.Succeeded;
end;

/// <summary>AChange schreiben, wenn es etwas gibt und noch nicht geschrieben ist (ADone); False bei Fehler.
/// </summary>
function RunChange(const ACall: TAtlasTrackerEndCall; const AChange: TAtlasTrackerWrite; AStep: TAtlasTrackerEndStep;
  var ADone: Boolean; var AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mResult: TAtlasTrackerWriteResult;
begin
  Result := True;
  if ADone or not AChange.HasWork then
  begin
    Exit;
  end;
  mResult := ACall.Writer.Apply(ACall.Target, ACall.Transport, ACall.Key, AChange, ACall.TimeoutMs);
  ADone := mResult.Succeeded;
  if not mResult.Succeeded then
  begin
    Stopped(AProgress, AStep, mResult);
  end;
  AProgress.Fallback := AProgress.Fallback or mResult.Fallback;
  if (mResult.Project.Project <> '') or mResult.Project.Denied then
  begin
    AProgress.Project := mResult.Project;
  end;
  Result := mResult.Succeeded;
end;

/// <summary>Kommentar und Übergabe schreiben. Steht der Kommentar aus einem früheren Lauf (#2436), geht nur noch die
/// Übergabe hinaus; ohne sie ist der Schritt fertig. False bei Fehler.</summary>
function RunComment(const ACall: TAtlasTrackerEndCall; const APlan: TAtlasTrackerEndPlan;
  var AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mPart: TAtlasTrackerWrite;
  mDone: Boolean;
begin
  mPart := APlan.CommentPart;
  if AProgress.CommentWritten then
  begin
    mPart.Comment := '';
  end;
  mDone := AProgress.CommentDone or (AProgress.CommentWritten and not mPart.HasWork);
  Result := RunChange(ACall, mPart, TAtlasTrackerEndStep.Comment, mDone, AProgress);
  AProgress.CommentDone := mDone;
  if not Result then
  begin
    AProgress.CommentWritten := AProgress.CommentWritten or AProgress.Outcome.CommentWritten;
    AProgress.Outcome.CommentWritten := AProgress.CommentWritten;
  end;
end;

/// <summary>Original eines Duplikats prüfen, bevor etwas geschrieben wird (#2135): nicht leer, nicht das Issue
/// selbst und beim Tracker vorhanden. False hält den Lauf an.</summary>
function CheckDuplicate(const ACall: TAtlasTrackerEndCall; const APlan: TAtlasTrackerEndPlan;
  var AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mOther: string;
  mIssue: TAtlasTrackerIssue;
  mError: TAtlasCiFetchError;
begin
  Result := True;
  if (APlan.Change.Close <> TAtlasTrackerClose.Duplicate) or AProgress.TransitionDone then
  begin
    Exit;
  end;
  mOther := Trim(APlan.Change.DuplicateOf);
  mError := TAtlasCiFetchError.None;
  if (mOther = '') or SameText(mOther, Trim(ACall.Key)) then
  begin
    mError := TAtlasCiFetchError.Invalid;
  end
  else if (ACall.Provider <> nil) and not ACall.Provider.Lookup(ACall.Target, ACall.Transport, mOther,
    ACall.TimeoutMs, mIssue, mError) then
  begin
    // Lookup meldet False immer mit Grund; ohne Grund gilt das Issue als unbekannt.
    if mError = TAtlasCiFetchError.None then
    begin
      mError := TAtlasCiFetchError.NotFound;
    end;
  end;
  if mError = TAtlasCiFetchError.None then
  begin
    Exit;
  end;
  AProgress.Fail(APlan, TAtlasTrackerWriteResult.Failed(mError, 0, ''));
  AProgress.DuplicateMissing := mError in [TAtlasCiFetchError.Invalid, TAtlasCiFetchError.NotFound];
  Result := False;
end;

/// <summary>Gruppe des Kommentars suchen, bevor etwas geschrieben wird (#2436), und mit ihrer Kennung in APlan
/// eintragen. False hält den Lauf an; ohne Kommentar, nach dem Schreiben und ohne Sichtbarkeit beim Anbieter gibt es
/// nichts zu suchen.</summary>
function CheckAudience(const ACall: TAtlasTrackerEndCall; var APlan: TAtlasTrackerEndPlan;
  var AProgress: TAtlasTrackerEndProgress): Boolean;
var
  mGroups: IAtlasTrackerCommentGroups;
  mAudience: TAtlasCommentAudience;
  mFailure: TAtlasTrackerWriteResult;
begin
  if AProgress.CommentDone or AProgress.CommentWritten or (Trim(APlan.Change.Comment) = '') or
    not Supports(ACall.Provider, IAtlasTrackerCommentGroups, mGroups) then
  begin
    Exit(True);
  end;
  Result := mGroups.ResolveAudience(TAtlasTrackerCall.Create(ACall.Target, ACall.Transport, ACall.TimeoutMs), ACall.Key,
    APlan.Change.Audience, mAudience, mFailure);
  if Result then
  begin
    APlan.Change.Audience := mAudience;
  end
  else
  begin
    Stopped(AProgress, TAtlasTrackerEndStep.Comment, mFailure);
  end;
end;

class procedure TAtlasTrackerEndSteps.Run(const ACall: TAtlasTrackerEndCall; const APlan: TAtlasTrackerEndPlan;
  var AProgress: TAtlasTrackerEndProgress);
var
  mPlan: TAtlasTrackerEndPlan;
  mDone: Boolean;
begin
  AProgress.Failed := False;
  AProgress.FailedField := '';
  AProgress.Outcome := TAtlasTrackerWriteResult.Ok;
  AProgress.DuplicateMissing := False;
  if ACall.Writer = nil then
  begin
    AProgress.Fail(APlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.UnknownProvider, 0, ''));
    Exit;
  end;
  mPlan := APlan;
  if not CheckDuplicate(ACall, mPlan, AProgress) or not CheckAudience(ACall, mPlan, AProgress) or
    not RunTime(ACall, mPlan, AProgress) or not RunFields(ACall, mPlan, AProgress) or
    not RunPull(ACall, mPlan, AProgress) then
  begin
    Exit;
  end;
  if not RunComment(ACall, mPlan, AProgress) then
  begin
    Exit;
  end;
  mDone := AProgress.TransitionDone;
  RunChange(ACall, mPlan.TransitionPart, TAtlasTrackerEndStep.Transition, mDone, AProgress);
  AProgress.TransitionDone := mDone;
end;

/// <summary>AText[AIndex] gehört zu einem Wort: Buchstabe, Ziffer oder Unterstrich (Anführungszeichen wie ‚…‘
/// nicht, anders als TTextChars.IsIdentChar).</summary>
function LetterAt(const AText: string; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 1) and (AIndex <= Length(AText)) and
    (AText[AIndex].IsLetterOrDigit or (AText[AIndex] = '_'));
end;

/// <summary>ANeedle steht in AHaystack (beide klein) als ganzes Wort.</summary>
function HasWord(const AHaystack, ANeedle: string): Boolean;
var
  mAt: Integer;
begin
  mAt := Pos(ANeedle, AHaystack);
  while mAt > 0 do
  begin
    if not LetterAt(AHaystack, mAt - 1) and not LetterAt(AHaystack, mAt + Length(ANeedle)) then
    begin
      Exit(True);
    end;
    mAt := Pos(ANeedle, AHaystack, mAt + 1);
  end;
  Result := False;
end;

class function TAtlasTrackerEndSteps.MentionedField(const AText: string; const ANames: TArray<string>): string;
var
  mText, mName: string;
begin
  Result := '';
  mText := AnsiLowerCase(AText);
  for mName in ANames do
  begin
    if (Trim(mName) <> '') and (Length(Trim(mName)) > Length(Result)) and
      HasWord(mText, AnsiLowerCase(Trim(mName))) then
    begin
      Result := Trim(mName);
    end;
  end;
end;

{ TAtlasEndRules }

function TAtlasEndRules.EndChange(const AOptions: TAtlasTrackerSyncOptions; const AState, AComment: string;
  AHandOver: Boolean; const AAssignee: string): TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWorkflow.EndChange(AOptions, AState, AComment, AHandOver, AAssignee);
end;

function TAtlasEndRules.EndTransition(const AOptions: TAtlasTrackerSyncOptions;
  const ARules: TAtlasTrackerStateRules; AIndex: Integer; const AComment: string; AHandOver: Boolean;
  const AAssignee: string): TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWorkflow.EndTransition(AOptions, ARules, AIndex, AComment, AHandOver, AAssignee);
end;

function TAtlasEndRules.DefaultClose(const AState: string): TAtlasTrackerClose;
begin
  Result := TAtlasTrackerWorkflow.DefaultClose(AState);
end;

function TAtlasEndRules.WithClose(const AChange: TAtlasTrackerWrite; AClose: TAtlasTrackerClose;
  const ADuplicateOf, ANote: string): TAtlasTrackerWrite;
begin
  Result := TAtlasTrackerWorkflow.WithClose(AChange, AClose, ADuplicateOf, ANote);
end;

function TAtlasEndRules.DuplicateKey(const AKey, AText: string; out ADuplicate: string): Boolean;
begin
  Result := TAtlasTrackerWorkflow.DuplicateKey(AKey, AText, ADuplicate);
end;

function TAtlasEndRules.MentionedField(const AText: string; const ANames: TArray<string>): string;
begin
  Result := TAtlasTrackerEndSteps.MentionedField(AText, ANames);
end;

function TAtlasEndRules.ErrorText(const AKey: string; const AResult: TAtlasTrackerWriteResult): string;
begin
  Result := TAtlasWorkflowMessages.WriteError(AKey, AResult);
end;

function TAtlasEndRules.PullProblem(const APull: TAtlasTrackerPullResult; const AHead, ARepository: string): string;
begin
  Result := TAtlasGitHubMessages.PullProblem(APull, AHead, ARepository);
end;

end.
