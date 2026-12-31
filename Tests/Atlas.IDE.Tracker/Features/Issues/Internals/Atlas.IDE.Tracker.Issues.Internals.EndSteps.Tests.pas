unit Atlas.IDE.Tracker.Issues.Internals.EndSteps.Tests;

// Tests von „Beenden“ in der Reihenfolge des Ablaufs (#2123) ohne Server:
// Zeit → Felder → Kommentar → Übergang gegen einen Anbieter, der jeden Aufruf
// mitschreibt; Anhalten beim ersten Fehler und Wiederaufnahme ohne doppelte
// Zeitbuchung oder zweiten Kommentar; Stand je Schritt; Feldsuche im Text
// einer Ablehnung; Felder beim Beenden je Verbindung (endFields); Prüfung
// des Originals eines Duplikats vor dem ersten Schreiben (#2135); Pull Request
// nach den Feldern und vor dem Kommentar, ohne zweiten beim Fortsetzen (#2136);
// Plan und Änderung ohne die Teile, für die ein Recht fehlt (#2437); Gruppe
// des Kommentars vor dem ersten Schreiben (#2436).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerEndStepsTests = class
  public
    /// <summary>IAtlasEndRules (Dialog „Beenden“) antwortet wie Workflow, Schritte und Meldungen.</summary>
    [Test]
    procedure EndRulesAnswerForDialog;
    [Test]
    procedure PlanSplitsCommentAndTransition;
    [Test]
    procedure RunsInWorkflowOrder;
    [Test]
    procedure StopsAtFirstFailureAndResumes;
    [Test]
    procedure ChangedFieldValueIsWrittenAgain;
    [Test]
    procedure WithoutTimeWriterFailsTimeStep;
    [Test]
    procedure StatesAndFinished;
    [Test]
    procedure MentionedFieldFindsWholeNames;
    [Test]
    procedure EndFieldsPerConnection;
    [Test]
    procedure DuplicateCheckedBeforeWriting;
    /// <summary>Fehlt die Gruppe des Kommentars oder lässt sie sich nicht lesen, wird gar nichts geschrieben, auch
    /// keine Zeit und kein Pull Request (#2436).</summary>
    [Test]
    procedure AudienceCheckedBeforeWriting;
    /// <summary>Die Gruppe wird einmal gesucht und geht mit ihrer Kennung in den Kommentarschritt (#2436).</summary>
    [Test]
    procedure AudienceGoesResolvedToComment;
    /// <summary>Steht der Kommentar schon oder gibt es keinen, wird keine Gruppe gesucht (#2436).</summary>
    [Test]
    procedure NoAudienceCheckWithoutComment;
    /// <summary>Steht der Kommentar und nur die Übergabe scheiterte, schreibt jeder weitere Lauf bloß sie (#2436).
    /// </summary>
    [Test]
    procedure WrittenCommentIsNotRepeated;
    /// <summary>Ohne die abgelehnte Übergabe ist der Schritt nach dem Kommentar fertig (#2436).</summary>
    [Test]
    procedure WrittenCommentAloneFinishesStep;
    /// <summary>Ein Lauf ohne Kommentar und Übergabe lässt den Schritt offen: Wer danach einen Kommentar ergänzt,
    /// schreibt ihn.</summary>
    [Test]
    procedure SkippedCommentCanFollow;
    /// <summary>Der geschriebene Kommentar bleibt im Plan, wie er hinausging; die Übergabe folgt dem Dialog (#2436).
    /// </summary>
    [Test]
    procedure WrittenCommentStaysInPlan;
    [Test]
    procedure CloseGoesWithTransitionPart;
    [Test]
    procedure PullRunsAfterFieldsAndOnlyOnce;
    [Test]
    procedure FailedPullStopsBeforeComment;
    /// <summary>Jede Sperre nimmt nur ihren Teil aus der Änderung (#2437).</summary>
    [Test]
    procedure LockedPartsLeaveChange;
    /// <summary>Gesperrter Abschluss schließt nichts, auch nicht über einen Erledigt-Zustand im Projekt (#2437).
    /// </summary>
    [Test]
    procedure LockedCloseKeepsIssueOpen;
    /// <summary>Gesperrte Schritte fallen aus dem Plan, der Pull Request bleibt; ohne Sperre bleibt alles (#2437).
    /// </summary>
    [Test]
    procedure LockedStepsLeavePlan;
    /// <summary>Was schon geschrieben ist, bleibt im Plan, wie es hinausging (#2437).</summary>
    [Test]
    procedure WrittenStepsStayInPlan;
    /// <summary>Grund des ersten Teils einer Änderung, der gesperrt ist (#2437).</summary>
    [Test]
    procedure ReasonNamesLockedPart;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.EndSteps,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.Workflow,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Transitions,
  Atlas.Text.Lists;

type
  /// <summary>Anbieter, der jeden Schreibzugriff als Zeile mitschreibt; scheitert beim Aufruf FailOn (Text des
  /// Trackers in FailMessage).</summary>
  TFakeEndWriter = class(TInterfacedObject, IAtlasTrackerWriter, IAtlasTrackerTimeWriter, IAtlasTrackerFields)
  private
    function Logged(const ACall: string): TAtlasTrackerWriteResult;
  public
    Calls: TArray<string>;
    FailOn: string;
    FailMessage: string;
    /// <summary>Schließen gelingt nur über den Ersatzweg (Ergebnis mit Fallback).</summary>
    CloseFallback: Boolean;
    /// <summary>Für wen der letzte Kommentar bestimmt war.</summary>
    Audience: TAtlasCommentAudience;
    /// <summary>Die Übergabe scheitert; ein Kommentar steht dann schon (beschränkter Kommentar in YouTrack).</summary>
    RejectAssign: Boolean;
    function Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    function Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
      AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
      out AValues: TArray<string>): TAtlasTrackerWriteResult;
    function TimeSettings(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      ATimeoutMs: Integer; out ASettings: TAtlasTrackerTimeSettings): TAtlasTrackerWriteResult;
    function BookTime(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey: string;
      const AItem: TAtlasTrackerWorkItem; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
    function IsTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean;
    function FieldValues(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey,
      AField: string; ATimeoutMs: Integer; out AValues: TArray<string>): TAtlasTrackerWriteResult;
    function SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; const AKey, AField,
      AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
  end;

{ TFakeEndWriter }

function TFakeEndWriter.Logged(const ACall: string): TAtlasTrackerWriteResult;
begin
  Calls := Calls + [ACall];
  if (FailOn <> '') and (ACall = FailOn) then
  begin
    Exit(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, FailMessage));
  end;
  Exit(TAtlasTrackerWriteResult.Ok);
end;

function TFakeEndWriter.Apply(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; const AChange: TAtlasTrackerWrite; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  if AChange.Transition.Id <> '' then
  begin
    Exit(Logged('transition ' + AChange.Transition.Id));
  end;
  if AChange.State <> '' then
  begin
    Exit(Logged('state ' + AChange.State));
  end;
  if AChange.Close <> TAtlasTrackerClose.ByState then
  begin
    Result := Logged('close ' + IntToStr(Ord(AChange.Close)) + ' ' + AChange.DuplicateOf);
    Result.Fallback := Result.Succeeded and CloseFallback;
    Exit;
  end;
  Audience := AChange.Audience;
  Result := Logged('comment ' + AChange.Comment);
  if RejectAssign and (AChange.Assign <> TAtlasTrackerAssign.Keep) then
  begin
    Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, 'Unbekannter Benutzer');
    Result.CommentWritten := AChange.Comment <> '';
  end;
end;

type
  /// <summary>Nur GET: Issue #418 gibt es, alle anderen nicht.</summary>
  TFakeLookupTransport = class(TInterfacedObject, IAtlasCiTransport)
  public
    Calls: Integer;
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

{ TFakeLookupTransport }

function TFakeLookupTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Inc(Calls);
  AError := TAtlasCiFetchError.None;
  AStatus := 404;
  AText := '{"message":"Not Found"}';
  if AUrl = 'https://api.github.com/repos/beispiel/atlas/issues/418' then
  begin
    AStatus := 200;
    AText := '{"id":9418,"number":418,"title":"Original","state":"open","labels":[],"assignees":[]}';
  end;
  Result := True;
end;

function TFakeEndWriter.Values(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  AKind: TAtlasTrackerValueKind; const AField: string; ATimeoutMs: Integer;
  out AValues: TArray<string>): TAtlasTrackerWriteResult;
begin
  AValues := nil;
  Exit(TAtlasTrackerWriteResult.Ok);
end;

function TFakeEndWriter.TimeSettings(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; ATimeoutMs: Integer; out ASettings: TAtlasTrackerTimeSettings): TAtlasTrackerWriteResult;
begin
  ASettings := Default(TAtlasTrackerTimeSettings);
  Exit(TAtlasTrackerWriteResult.Ok);
end;

function TFakeEndWriter.BookTime(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey: string; const AItem: TAtlasTrackerWorkItem; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Exit(Logged('time ' + IntToStr(AItem.Minutes)));
end;

function TFakeEndWriter.IsTrackingOff(const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Exit(False);
end;

function TFakeEndWriter.FieldValues(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField: string; ATimeoutMs: Integer; out AValues: TArray<string>): TAtlasTrackerWriteResult;
begin
  AValues := nil;
  Exit(TAtlasTrackerWriteResult.Ok);
end;

function TFakeEndWriter.SetField(const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  const AKey, AField, AValue: string; ATimeoutMs: Integer): TAtlasTrackerWriteResult;
begin
  Exit(Logged('field ' + AField + '=' + AValue));
end;

/// <summary>Zeit 85 min, zwei Felder, Kommentar mit Übergabe und Übergang „Zur Prüfung geben“.</summary>
function FullPlan: TAtlasTrackerEndPlan;
var
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWrite.Empty;
  mChange.StateField := 'Status';
  mChange.Comment := 'Fertig';
  mChange.AssigneeField := 'Assignee';
  mChange.Assign := TAtlasTrackerAssign.User;
  mChange.Assignee := 'anna';
  mChange.Transition := TAtlasTrackerTransition.Create('review', 'Zur Prüfung geben');
  mChange.FieldId := '82-11';
  Result := TAtlasTrackerEndPlan.Create(mChange);
  Result.Time := TAtlasTrackerWorkItem.Create(85, EncodeDate(2026, 11, 12), 'Entwicklung', 'abc');
  Result.AddField('Behoben in Version', '2.1.0');
  Result.AddField('Ursache', 'Fehlende Prüfung');
  Result.AddField('Notiz', '  ');
end;

function CallOf(const AWriter: TFakeEndWriter): TAtlasTrackerEndCall;
begin
  Result := Default(TAtlasTrackerEndCall);
  Result.Writer := AWriter;
  Result.Time := AWriter;
  Result.Fields := AWriter;
  Result.Target := TAtlasTrackerTarget.Create('youtrack', 'https://yt.beispiel.de', 'ATL', '');
  Result.Key := 'ATL-2052';
  Result.TimeoutMs := 5000;
end;

/// <summary>Pull Request mit festem Ergebnis AAnswer; schreibt „pull &lt;Kopf&gt;“ bei AWriter mit.</summary>
function PullRunner(const AWriter: TFakeEndWriter; const AAnswer: TAtlasTrackerPullResult): TAtlasTrackerPullRun;
var
  mWriter: TFakeEndWriter;
  mAnswer: TAtlasTrackerPullResult;
begin
  mWriter := AWriter;
  mAnswer := AAnswer;
  Result :=
    function(const ASpec: TAtlasTrackerPullSpec): TAtlasTrackerPullResult
    begin
      mWriter.Calls := mWriter.Calls + ['pull ' + ASpec.Head];
      Result := mAnswer;
    end;
end;

/// <summary>FullPlan mit Pull Request für Branch 7-statusfeld.</summary>
function PullPlan: TAtlasTrackerEndPlan;
begin
  Result := FullPlan;
  Result.Fields := Copy(Result.Fields, 0, 1);
  Result.Pull := TAtlasTrackerPullSpec.None;
  Result.Pull.Wanted := True;
  Result.Pull.Head := '7-statusfeld';
  Result.Pull.Title := 'Statusfeld';
end;

/// <summary>Schritte, die APlan zu schreiben hat, in ihrer Reihenfolge („1 Zeit   2 Felder“).</summary>
function StepNames(const APlan: TAtlasTrackerEndPlan): string;
const
  cNames: array[TAtlasTrackerEndStep] of string = ('Zeit', 'Felder', 'Pull Request', 'Kommentar', 'Übergang');
var
  mStep: TAtlasTrackerEndStep;
  mNames: TArray<string>;
begin
  mNames := nil;
  for mStep := Low(TAtlasTrackerEndStep) to High(TAtlasTrackerEndStep) do
  begin
    if APlan.Has(mStep) then
    begin
      mNames := mNames + [IntToStr(Length(mNames) + 1) + ' ' + cNames[mStep]];
    end;
  end;
  Result := string.Join('   ', mNames);
end;

{ TAtlasTrackerEndStepsTests }

procedure TAtlasTrackerEndStepsTests.PlanSplitsCommentAndTransition;
var
  mPlan: TAtlasTrackerEndPlan;
begin
  mPlan := FullPlan;
  Assert.AreEqual(2, Integer(Length(mPlan.Fields)), 'leere Felder werden nicht geschrieben');
  Assert.AreEqual('', mPlan.CommentPart.Transition.Id, 'Kommentar ohne Übergang');
  Assert.AreEqual('anna', mPlan.CommentPart.Assignee, 'Übergabe mit dem Kommentar');
  Assert.AreEqual('review', mPlan.TransitionPart.Transition.Id);
  Assert.AreEqual('82-11', mPlan.TransitionPart.FieldId);
  Assert.AreEqual('', mPlan.TransitionPart.Comment, 'Übergang ohne Kommentar');
  Assert.AreEqual<TAtlasTrackerAssign>(TAtlasTrackerAssign.Keep, mPlan.TransitionPart.Assign);
  Assert.IsTrue(mPlan.HasWork);
  Assert.IsFalse(TAtlasTrackerEndPlan.Create(TAtlasTrackerWrite.Empty).HasWork);
end;

procedure TAtlasTrackerEndStepsTests.RunsInWorkflowOrder;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mProgress: TAtlasTrackerEndProgress;
  mPlan: TAtlasTrackerEndPlan;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mPlan := FullPlan;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.AreEqual('time 85|field Behoben in Version=2.1.0|field Ursache=Fehlende Prüfung|comment Fertig|' +
    'transition review', string.Join('|', mWriter.Calls));
  Assert.IsFalse(mProgress.Failed);
  Assert.IsTrue(mProgress.Finished(mPlan));
  Assert.IsTrue(mProgress.Outcome.Succeeded);
end;

procedure TAtlasTrackerEndStepsTests.StopsAtFirstFailureAndResumes;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mProgress: TAtlasTrackerEndProgress;
  mPlan: TAtlasTrackerEndPlan;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mWriter.FailOn := 'transition review';
  mWriter.FailMessage := 'Bitte ‚Behoben in Version‘ setzen.';
  mPlan := FullPlan;
  mPlan.Fields := Copy(mPlan.Fields, 0, 1);
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.IsTrue(mProgress.Failed);
  Assert.AreEqual<TAtlasTrackerEndStep>(TAtlasTrackerEndStep.Transition, mProgress.FailedStep);
  Assert.AreEqual(400, mProgress.Outcome.Status);
  Assert.IsTrue(mProgress.TimeBooked and mProgress.CommentDone);
  Assert.IsTrue(mProgress.Wrote);
  Assert.IsFalse(mProgress.Finished(mPlan));
  // Feld ergänzt, erneut senden: Zeit, erstes Feld und Kommentar nicht noch einmal.
  mWriter.FailOn := '';
  mWriter.Calls := nil;
  mPlan.AddField('Ursache', 'Fehlende Prüfung');
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.AreEqual('field Ursache=Fehlende Prüfung|transition review', string.Join('|', mWriter.Calls));
  Assert.IsTrue(mProgress.Finished(mPlan));
  // Ein Feld scheitert: Name des Feldes, nichts danach.
  mWriter.Calls := nil;
  mWriter.FailOn := 'field Ursache=Fehlende Prüfung';
  mPlan := FullPlan;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.AreEqual('Ursache', mProgress.FailedField);
  Assert.AreEqual<TAtlasTrackerEndStep>(TAtlasTrackerEndStep.Fields, mProgress.FailedStep);
  Assert.AreEqual(3, Integer(Length(mWriter.Calls)), 'kein Kommentar, kein Übergang');
end;

procedure TAtlasTrackerEndStepsTests.ChangedFieldValueIsWrittenAgain;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mProgress: TAtlasTrackerEndProgress;
  mPlan: TAtlasTrackerEndPlan;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mWriter.FailOn := 'comment Fertig';
  mPlan := FullPlan;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.AreEqual<TAtlasTrackerEndStep>(TAtlasTrackerEndStep.Comment, mProgress.FailedStep);
  mWriter.FailOn := '';
  mWriter.Calls := nil;
  mPlan.Fields[0].Value := '2.2.0';
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.AreEqual('field Behoben in Version=2.2.0|comment Fertig|transition review',
    string.Join('|', mWriter.Calls));
end;

procedure TAtlasTrackerEndStepsTests.WithoutTimeWriterFailsTimeStep;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mCall: TAtlasTrackerEndCall;
  mProgress: TAtlasTrackerEndProgress;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mCall := CallOf(mWriter);
  mCall.Time := nil;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, FullPlan, mProgress);
  Assert.AreEqual<TAtlasTrackerEndStep>(TAtlasTrackerEndStep.Time, mProgress.FailedStep);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.UnknownProvider, mProgress.Outcome.Error);
  Assert.AreEqual(0, Integer(Length(mWriter.Calls)), 'nichts geschrieben');
  mCall.Writer := nil;
  TAtlasTrackerEndSteps.Run(mCall, FullPlan, mProgress);
  Assert.IsTrue(mProgress.Failed);
end;

procedure TAtlasTrackerEndStepsTests.StatesAndFinished;
var
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mPlan := TAtlasTrackerEndPlan.Create(TAtlasTrackerWrite.CommentOnly('x'));
  mProgress := TAtlasTrackerEndProgress.Empty;
  Assert.AreEqual<TAtlasTrackerStepState>(TAtlasTrackerStepState.Skipped,
    mProgress.StateOf(mPlan, TAtlasTrackerEndStep.Time));
  Assert.AreEqual<TAtlasTrackerStepState>(TAtlasTrackerStepState.Pending,
    mProgress.StateOf(mPlan, TAtlasTrackerEndStep.Comment));
  Assert.AreEqual<TAtlasTrackerStepState>(TAtlasTrackerStepState.Skipped,
    mProgress.StateOf(mPlan, TAtlasTrackerEndStep.Transition));
  mProgress.Fail(mPlan, TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  Assert.AreEqual<TAtlasTrackerStepState>(TAtlasTrackerStepState.Failed,
    mProgress.StateOf(mPlan, TAtlasTrackerEndStep.Comment),
    'erster offener Schritt');
  mProgress.CommentDone := True;
  Assert.AreEqual<TAtlasTrackerStepState>(TAtlasTrackerStepState.Done,
    mProgress.StateOf(mPlan, TAtlasTrackerEndStep.Comment));
  Assert.IsTrue(mProgress.Finished(mPlan));
  Assert.IsTrue(TAtlasTrackerEndProgress.Empty.Finished(TAtlasTrackerEndPlan.Create(TAtlasTrackerWrite.Empty)),
    'nichts zu schreiben');
end;

procedure TAtlasTrackerEndStepsTests.MentionedFieldFindsWholeNames;
var
  mNames: TArray<string>;
begin
  mNames := TArray<string>.Create('Version', 'Behoben in Version', 'Ursache');
  Assert.AreEqual('Behoben in Version', TAtlasTrackerEndSteps.MentionedField(
    'Bitte ‚Behoben in Version‘ setzen, bevor das Issue zur Prüfung geht.', mNames), 'der längste Name');
  Assert.AreEqual('Ursache', TAtlasTrackerEndSteps.MentionedField('Field "ursache" is required', mNames),
    'ohne Groß- und Kleinschreibung');
  Assert.AreEqual('', TAtlasTrackerEndSteps.MentionedField('Ursachenanalyse fehlt', mNames), 'nur ganze Wörter');
  Assert.AreEqual('', TAtlasTrackerEndSteps.MentionedField('', mNames));
end;

procedure TAtlasTrackerEndStepsTests.EndFieldsPerConnection;
var
  mItems: TArray<TAtlasTrackerConnection>;
  mOptions: TAtlasTrackerSyncOptions;
begin
  mItems := TAtlasTrackerConnections.Read('[{"name": "Firma", "provider": "youtrack", "url": "https://yt.beispiel.de",' +
    ' "endFields": ["Behoben in Version", "Ursache"]}]');
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual('Behoben in Version|Ursache', string.Join('|', mItems[0].EndFields));
  Assert.Contains(TAtlasTrackerConnections.ToJson(mItems), '"endFields": ["Behoben in Version", "Ursache"]');
  mOptions := TAtlasTrackerSyncOptions.Create(True, '', '').WithEndSteps(TTextLists.Parse('Notiz; Ursache'), False);
  Assert.AreEqual('Notiz|Ursache', string.Join('|', mOptions.EndFields));
  Assert.IsFalse(mOptions.EndTime);
  mOptions := TAtlasTrackerWorkflow.ForConnection(mOptions, mItems,
    TAtlasTrackerTarget.Create('youtrack', 'https://yt.beispiel.de', 'ATL', ''));
  Assert.AreEqual('Behoben in Version|Ursache', string.Join('|', mOptions.EndFields), 'Verbindung vor global');
end;

/// <summary>Beenden von #2109 als Duplikat von ADuplicateOf mit Kommentar.</summary>
function DuplicatePlan(const ADuplicateOf: string): TAtlasTrackerEndPlan;
var
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWrite.CommentOnly('Steckt schon in #418.');
  mChange := TAtlasTrackerWorkflow.WithClose(mChange, TAtlasTrackerClose.Duplicate, ADuplicateOf, 'Duplikat von #418.');
  Result := TAtlasTrackerEndPlan.Create(mChange);
end;

procedure TAtlasTrackerEndStepsTests.DuplicateCheckedBeforeWriting;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mTransport: TFakeLookupTransport;
  mTransportKeep: IAtlasCiTransport;
  mProvider: IAtlasTrackerProvider;
  mCall: TAtlasTrackerEndCall;
  mProgress: TAtlasTrackerEndProgress;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mTransport := TFakeLookupTransport.Create;
  mTransportKeep := mTransport;
  mProvider := TAtlasGitHubTracker.Create;
  mCall := CallOf(mWriter);
  mCall.Provider := mProvider;
  mCall.Target := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
  mCall.Transport := mTransportKeep;
  mCall.Key := '#2109';
  // Duplikat von sich selbst: nichts gefragt, nichts geschrieben.
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, DuplicatePlan('#2109'), mProgress);
  Assert.IsTrue(mProgress.Failed and mProgress.DuplicateMissing);
  Assert.AreEqual(0, mTransport.Calls);
  Assert.AreEqual(0, Integer(Length(mWriter.Calls)));
  // Unbekanntes Issue: eine Abfrage, nichts geschrieben.
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, DuplicatePlan('#999'), mProgress);
  Assert.IsTrue(mProgress.DuplicateMissing);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotFound, mProgress.Outcome.Error);
  Assert.AreEqual<TAtlasTrackerEndStep>(TAtlasTrackerEndStep.Comment, mProgress.FailedStep, 'erster offener Schritt');
  Assert.AreEqual(1, mTransport.Calls);
  Assert.AreEqual(0, Integer(Length(mWriter.Calls)));
  // Vorhanden: Kommentar, dann Schließen als Duplikat (der Kommentar nennt #418, kein Ersatzkommentar).
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, DuplicatePlan('#418'), mProgress);
  Assert.IsFalse(mProgress.Failed);
  Assert.IsFalse(mProgress.DuplicateMissing);
  Assert.AreEqual('comment Steckt schon in #418.|close 3 #418', string.Join('|', mWriter.Calls));
  Assert.IsFalse(mProgress.Fallback);
  // Nach dem Schließen nicht noch einmal prüfen.
  mTransport.Calls := 0;
  TAtlasTrackerEndSteps.Run(mCall, DuplicatePlan('#418'), mProgress);
  Assert.AreEqual(0, mTransport.Calls);
end;

/// <summary>CallOf mit YouTrack als Anbieter, der die Gruppen über ATransport liest.</summary>
function AudienceCall(const AWriter: TFakeEndWriter; const ATransport: IAtlasCiTransport): TAtlasTrackerEndCall;
begin
  Result := CallOf(AWriter);
  Result.Provider := TAtlasYouTrackTracker.Create;
  Result.Transport := ATransport;
end;

/// <summary>PullPlan, dessen Kommentar nur AGroup sieht.</summary>
function AudiencePlan(const AGroup: string): TAtlasTrackerEndPlan;
begin
  Result := PullPlan;
  Result.Change.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', AGroup));
end;

procedure TAtlasTrackerEndStepsTests.AudienceCheckedBeforeWriting;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mServer: TFakeTransport;
  mCall: TAtlasTrackerEndCall;
  mProgress: TAtlasTrackerEndProgress;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mServer := TFakeTransport.Create;
  mCall := AudienceCall(mWriter, mServer);
  mCall.Pull := PullRunner(mWriter, TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Created));
  mServer.Answer('https://yt.beispiel.de/api/groups', 200, '[{"id":"3-5","name":"Support"}]');
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, AudiencePlan('Vertrieb'), mProgress);
  Assert.AreEqual('', string.Join('|', mWriter.Calls), 'nichts geschrieben');
  Assert.IsFalse(mProgress.Wrote);
  Assert.IsTrue(mProgress.Failed);
  Assert.AreEqual<TAtlasTrackerEndStep>(TAtlasTrackerEndStep.Comment, mProgress.FailedStep);
  Assert.AreEqual('Vertrieb', mProgress.Outcome.MissingGroup);
  // Gruppen nicht lesbar: ebenso, mit dem Grund.
  mServer := TFakeTransport.Create;
  mCall.Transport := mServer;
  mServer.Answer('https://yt.beispiel.de/api/groups', 401, '');
  TAtlasTrackerEndSteps.Run(mCall, AudiencePlan('Support'), mProgress);
  Assert.AreEqual('', string.Join('|', mWriter.Calls), 'nichts geschrieben');
  Assert.AreEqual(401, mProgress.Outcome.Status);
  mCall.Pull := nil;
end;

procedure TAtlasTrackerEndStepsTests.AudienceGoesResolvedToComment;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mServer: TFakeTransport;
  mCall: TAtlasTrackerEndCall;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mServer := TFakeTransport.Create;
  mCall := AudienceCall(mWriter, mServer);
  mServer.Answer('https://yt.beispiel.de/api/groups', 200, '[{"id":"3-5","name":"Support"}]');
  mPlan := AudiencePlan('Support');
  mPlan.Pull := TAtlasTrackerPullSpec.None;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.IsTrue(mProgress.Finished(mPlan));
  Assert.AreEqual(1, Integer(Length(mServer.Calls)));
  Assert.AreEqual('3-5', mWriter.Audience.Group.Id, 'keine zweite Abfrage im Kommentarschritt');
end;

procedure TAtlasTrackerEndStepsTests.NoAudienceCheckWithoutComment;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mServer: TFakeTransport;
  mCall: TAtlasTrackerEndCall;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mServer := TFakeTransport.Create;
  mCall := AudienceCall(mWriter, mServer);
  mPlan := AudiencePlan('Vertrieb');
  mPlan.Pull := TAtlasTrackerPullSpec.None;
  mProgress := TAtlasTrackerEndProgress.Empty;
  mProgress.TimeBooked := True;
  mProgress.CommentDone := True;
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.IsTrue(mProgress.Finished(mPlan), 'der Kommentar steht schon');
  mPlan.Change.Comment := '';
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.IsTrue(mProgress.Finished(mPlan), 'nur die Übergabe');
  Assert.AreEqual(0, Integer(Length(mServer.Calls)));
end;

/// <summary>Kommentar „Fertig“ mit Übergabe an anna, sonst nichts.</summary>
function HandOverPlan: TAtlasTrackerEndPlan;
begin
  Result := TAtlasTrackerEndPlan.Create(FullPlan.CommentPart);
end;

procedure TAtlasTrackerEndStepsTests.WrittenCommentIsNotRepeated;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mServer: TFakeTransport;
  mCall: TAtlasTrackerEndCall;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mWriter.RejectAssign := True;
  mServer := TFakeTransport.Create;
  mCall := AudienceCall(mWriter, mServer);
  mPlan := HandOverPlan;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.IsTrue(mProgress.Failed);
  Assert.IsFalse(mProgress.CommentDone, 'die Übergabe fehlt');
  Assert.IsTrue(mProgress.CommentWritten);
  Assert.IsTrue(mProgress.Wrote);
  Assert.IsTrue(mProgress.Outcome.CommentWritten, 'die Meldung nennt den Kommentar');
  // Inzwischen gibt es die Gruppe nicht mehr: Der Kommentar steht, gesucht wird sie nicht.
  mPlan.Change.Audience := TAtlasCommentAudience.Only(TAtlasCommentGroup.Create('', 'Vertrieb'));
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.AreEqual('comment Fertig|comment ', string.Join('|', mWriter.Calls), 'nur noch die Übergabe');
  Assert.IsTrue(mProgress.Outcome.CommentWritten, 'auch nach dem zweiten Fehler');
  mWriter.RejectAssign := False;
  mWriter.Calls := nil;
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.AreEqual('comment ', string.Join('|', mWriter.Calls));
  Assert.IsTrue(mProgress.Finished(mPlan));
  Assert.AreEqual(0, Integer(Length(mServer.Calls)));
end;

procedure TAtlasTrackerEndStepsTests.WrittenCommentAloneFinishesStep;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mWriter.RejectAssign := True;
  mPlan := HandOverPlan;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  mWriter.Calls := nil;
  mPlan.Change.Assign := TAtlasTrackerAssign.Keep;
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.AreEqual('', string.Join('|', mWriter.Calls), 'nichts mehr zu schreiben');
  Assert.IsFalse(mProgress.Failed);
  Assert.IsTrue(mProgress.Finished(mPlan));
end;

procedure TAtlasTrackerEndStepsTests.SkippedCommentCanFollow;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mPlan: TAtlasTrackerEndPlan;
  mProgress: TAtlasTrackerEndProgress;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mWriter.FailOn := 'transition review';
  mPlan := TAtlasTrackerEndPlan.Create(FullPlan.TransitionPart);
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.IsFalse(mProgress.CommentDone, 'nichts geschrieben');
  mWriter.FailOn := '';
  mWriter.Calls := nil;
  mPlan.Change.Comment := 'Nachtrag';
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), mPlan, mProgress);
  Assert.AreEqual('comment Nachtrag|transition review', string.Join('|', mWriter.Calls));
end;

procedure TAtlasTrackerEndStepsTests.WrittenCommentStaysInPlan;
var
  mLocks: TAtlasTrackerWriteLocks;
  mProgress: TAtlasTrackerEndProgress;
  mPlan, mEdited: TAtlasTrackerEndPlan;
begin
  mProgress := TAtlasTrackerEndProgress.Empty;
  mProgress.CommentWritten := True;
  mEdited := HandOverPlan;
  mEdited.Change.Comment := 'anders';
  mEdited.Change.Assignee := 'berta';
  mPlan := TAtlasTrackerWriteLocks.None.AllowedPlan(mEdited, HandOverPlan, mProgress);
  Assert.AreEqual('Fertig', mPlan.Change.Comment);
  Assert.AreEqual('berta', mPlan.Change.Assignee, 'die Übergabe ist noch offen');
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Comment := 'kein Recht';
  mLocks.Assign := 'kein Recht';
  mPlan := mLocks.AllowedPlan(mEdited, HandOverPlan, mProgress);
  Assert.AreEqual('Fertig', mPlan.Change.Comment);
  Assert.AreEqual<TAtlasTrackerAssign>(TAtlasTrackerAssign.Keep, mPlan.Change.Assign);
end;

procedure TAtlasTrackerEndStepsTests.CloseGoesWithTransitionPart;
var
  mPlan: TAtlasTrackerEndPlan;
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mProgress: TAtlasTrackerEndProgress;
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWorkflow.WithClose(TAtlasTrackerWrite.CommentOnly('Wird nicht umgesetzt.'),
    TAtlasTrackerClose.NotPlanned, '#5', 'x');
  Assert.AreEqual('', mChange.DuplicateOf, 'Original nur beim Duplikat');
  mPlan := TAtlasTrackerEndPlan.Create(mChange);
  Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.ByState, mPlan.CommentPart.Close, 'Kommentar schließt nicht');
  Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.NotPlanned, mPlan.TransitionPart.Close);
  Assert.IsTrue(mPlan.Has(TAtlasTrackerEndStep.Transition), 'Schließen ist ein Schritt');
  mPlan := DuplicatePlan('#418');
  Assert.AreEqual('#418', mPlan.TransitionPart.DuplicateOf);
  Assert.AreEqual('', mPlan.TransitionPart.DuplicateNote, 'Kommentar nennt #418 schon');
  Assert.AreEqual('', mPlan.CommentPart.DuplicateOf);
  // Ersatzweg des Anbieters kommt im Fortschritt an.
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mWriter.CloseFallback := True;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(CallOf(mWriter), TAtlasTrackerEndPlan.Create(mChange), mProgress);
  Assert.IsTrue(mProgress.Finished(TAtlasTrackerEndPlan.Create(mChange)));
  Assert.IsTrue(mProgress.Fallback);
end;

procedure TAtlasTrackerEndStepsTests.PullRunsAfterFieldsAndOnlyOnce;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mProgress: TAtlasTrackerEndProgress;
  mCall: TAtlasTrackerEndCall;
  mPlan: TAtlasTrackerEndPlan;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mWriter.FailOn := 'transition review';
  mCall := CallOf(mWriter);
  mCall.Pull := PullRunner(mWriter, TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Created));
  mPlan := PullPlan;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.AreEqual('time 85|field Behoben in Version=2.1.0|pull 7-statusfeld|comment Fertig|transition review',
    string.Join('|', mWriter.Calls));
  Assert.IsTrue(mProgress.Wrote);
  // Fortsetzen nach dem abgelehnten Übergang: kein zweiter Pull Request.
  mWriter.FailOn := '';
  mWriter.Calls := nil;
  TAtlasTrackerEndSteps.Run(mCall, mPlan, mProgress);
  Assert.AreEqual('transition review', string.Join('|', mWriter.Calls));
  Assert.IsTrue(mProgress.Finished(mPlan));
  Assert.AreEqual<TAtlasTrackerPullOutcome>(TAtlasTrackerPullOutcome.Created, mProgress.Pull.Outcome);
end;

procedure TAtlasTrackerEndStepsTests.FailedPullStopsBeforeComment;
var
  mWriter: TFakeEndWriter;
  mKeep: IAtlasTrackerWriter;
  mProgress: TAtlasTrackerEndProgress;
  mCall: TAtlasTrackerEndCall;
begin
  mWriter := TFakeEndWriter.Create;
  mKeep := mWriter;
  mCall := CallOf(mWriter);
  mCall.Pull := PullRunner(mWriter, TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Dirty));
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, PullPlan, mProgress);
  Assert.IsTrue(mProgress.Failed);
  Assert.AreEqual<TAtlasTrackerEndStep>(TAtlasTrackerEndStep.PullRequest, mProgress.FailedStep);
  Assert.AreEqual('time 85|field Behoben in Version=2.1.0|pull 7-statusfeld', string.Join('|', mWriter.Calls),
    'kein Kommentar, kein Übergang');
  // Ohne Runner scheitert der Schritt, statt still nichts anzulegen.
  mWriter.Calls := nil;
  mCall.Pull := nil;
  mProgress := TAtlasTrackerEndProgress.Empty;
  TAtlasTrackerEndSteps.Run(mCall, PullPlan, mProgress);
  Assert.AreEqual<TAtlasTrackerEndStep>(TAtlasTrackerEndStep.PullRequest, mProgress.FailedStep);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.UnknownProvider, mProgress.Pull.Error);
end;

procedure TAtlasTrackerEndStepsTests.EndRulesAnswerForDialog;
var
  mRules: IAtlasEndRules;
  mOptions: TAtlasTrackerSyncOptions;
  mStates: TAtlasTrackerStateRules;
  mChange: TAtlasTrackerWrite;
  mDuplicate: string;
begin
  mRules := TAtlasEndRules.Create;
  mOptions := TAtlasTrackerSyncOptions.Create(True, 'Status', '').WithStart('In Arbeit', True, '').WithEnd(
    ['Erledigt'], '');
  mChange := mRules.EndChange(mOptions, 'Erledigt', ' Fertig ', True, ' anna ');
  Assert.AreEqual('Erledigt', mChange.State);
  Assert.AreEqual('Fertig', mChange.Comment);
  Assert.AreEqual('anna', mChange.Assignee);
  mStates := Default(TAtlasTrackerStateRules);
  mStates.StateMachine := True;
  mStates.FieldId := '82-11';
  mStates.Transitions := TArray<TAtlasTrackerTransition>.Create(TAtlasTrackerTransition.Create('review', 'Prüfen'));
  mChange := mRules.EndTransition(mOptions, mStates, 0, 'Fertig', False, '');
  Assert.AreEqual('review', mChange.Transition.Id);
  Assert.AreEqual('Fertig', mChange.Comment);
  Assert.AreEqual(Ord(TAtlasTrackerClose.Completed), Ord(mRules.DefaultClose('Done')));
  Assert.AreEqual(Ord(TAtlasTrackerClose.KeepOpen), Ord(mRules.DefaultClose('In Arbeit')));
  mChange := mRules.WithClose(TAtlasTrackerWrite.Empty, TAtlasTrackerClose.NotPlanned, '', '');
  Assert.AreEqual(Ord(TAtlasTrackerClose.NotPlanned), Ord(mChange.Close));
  Assert.IsTrue(mRules.DuplicateKey('#7', ' 418 ', mDuplicate));
  Assert.AreEqual('#418', mDuplicate);
  Assert.IsFalse(mRules.DuplicateKey('#7', '7', mDuplicate), 'nicht das Issue selbst');
  Assert.AreEqual('Ursache', mRules.MentionedField('Field "ursache" is required',
    TArray<string>.Create('Version', 'Ursache')));
  Assert.AreEqual(TAtlasWorkflowMessages.WriteError('#7', TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound,
    404, '')), mRules.ErrorText('#7', TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, 404, '')));
  Assert.IsTrue(Pos('404', mRules.ErrorText('#7', TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, 404,
    ''))) > 0);
  Assert.AreEqual('', mRules.ErrorText('#7', TAtlasTrackerWriteResult.Ok));
  Assert.AreEqual(TAtlasGitHubMessages.Text(TAtlasGitHubMessageId.EndPullDirty), mRules.PullProblem(
    TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Dirty), 'f/7', 'beispiel/atlas'));
  Assert.AreEqual('', mRules.PullProblem(TAtlasTrackerPullResult.Make(TAtlasTrackerPullOutcome.Created), 'f/7',
    'beispiel/atlas'));
end;

/// <summary>Änderung mit allem: Zustand, Übergang, Abschluss als Duplikat, Übergabe, Sprint und Kommentar.</summary>
function FullChange: TAtlasTrackerWrite;
begin
  Result := FullPlan.Change;
  Result.State := 'Erledigt';
  Result.PreviousState := 'In Arbeit';
  Result.Close := TAtlasTrackerClose.Duplicate;
  Result.DuplicateOf := '#418';
  Result.DuplicateNote := 'Duplikat von #418.';
  Result.Sprint := TAtlasTrackerSprintRef.Create('Board', 'Sprint 4', 0);
end;

procedure TAtlasTrackerEndStepsTests.LockedPartsLeaveChange;
var
  mLocks: TAtlasTrackerWriteLocks;
  mChange: TAtlasTrackerWrite;
begin
  mChange := TAtlasTrackerWriteLocks.None.Allowed(FullChange);
  Assert.AreEqual('Erledigt', mChange.State, 'ohne Sperre unverändert');
  Assert.AreEqual('review', mChange.Transition.Id);
  Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.Duplicate, mChange.Close);
  Assert.AreEqual<TAtlasTrackerAssign>(TAtlasTrackerAssign.User, mChange.Assign);
  Assert.IsTrue(mChange.Sprint.IsSet);
  Assert.AreEqual('Fertig', mChange.Comment);
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.State := 'kein Recht';
  mChange := mLocks.Allowed(FullChange);
  Assert.AreEqual('', mChange.State + mChange.PreviousState + mChange.Transition.Id + mChange.FieldId, 'Zustand');
  Assert.AreEqual('Fertig', mChange.Comment);
  Assert.AreEqual('anna', mChange.Assignee);
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Assign := 'kein Recht';
  mChange := mLocks.Allowed(FullChange);
  Assert.AreEqual<TAtlasTrackerAssign>(TAtlasTrackerAssign.Keep, mChange.Assign, 'Übergabe');
  Assert.AreEqual('', mChange.Assignee);
  Assert.IsFalse(mChange.Sprint.IsSet, 'Sprint');
  Assert.AreEqual('Erledigt', mChange.State);
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Comment := 'kein Recht';
  mChange := mLocks.Allowed(FullChange);
  Assert.AreEqual('', mChange.Comment);
  Assert.AreEqual('', mChange.DuplicateNote, 'Ersatz für „Duplikat“ wäre auch ein Kommentar');
  Assert.AreEqual('#418', mChange.DuplicateOf);
  Assert.AreEqual('Erledigt', mChange.State);
  Assert.AreEqual<TAtlasTrackerAssign>(TAtlasTrackerAssign.User, mChange.Assign);
end;

procedure TAtlasTrackerEndStepsTests.LockedCloseKeepsIssueOpen;
var
  mLocks: TAtlasTrackerWriteLocks;
  mChange: TAtlasTrackerWrite;
begin
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Close := 'kein Recht';
  mChange := mLocks.Allowed(FullChange);
  Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.KeepOpen, mChange.Close);
  Assert.AreEqual('', mChange.DuplicateOf + mChange.DuplicateNote);
  Assert.AreEqual('Erledigt', mChange.State, 'Zustand im Projekt bleibt');
  // Ohne Abschnitt „Abschluss“ (Beginnen, Prüfen) schlösse sonst der Zustand.
  mChange := FullChange;
  mChange.Close := TAtlasTrackerClose.ByState;
  Assert.AreEqual<TAtlasTrackerClose>(TAtlasTrackerClose.KeepOpen, mLocks.Allowed(mChange).Close);
  mLocks.State := 'kein Recht';
  Assert.IsFalse(TAtlasTrackerEndPlan.Create(mLocks.Allowed(FullChange)).Has(TAtlasTrackerEndStep.Transition));
end;

procedure TAtlasTrackerEndStepsTests.LockedStepsLeavePlan;
var
  mLocks: TAtlasTrackerWriteLocks;
  mPlan: TAtlasTrackerEndPlan;
begin
  mPlan := TAtlasTrackerWriteLocks.None.AllowedPlan(PullPlan, FullPlan, TAtlasTrackerEndProgress.Empty);
  Assert.AreEqual('1 Zeit   2 Felder   3 Pull Request   4 Kommentar   5 Übergang', StepNames(mPlan));
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Time := 'kein Recht';
  Assert.AreEqual('1 Felder   2 Pull Request   3 Kommentar   4 Übergang',
    StepNames(mLocks.AllowedPlan(PullPlan, FullPlan, TAtlasTrackerEndProgress.Empty)));
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.Fields := 'kein Recht';
  Assert.AreEqual('1 Zeit   2 Pull Request   3 Kommentar   4 Übergang',
    StepNames(mLocks.AllowedPlan(PullPlan, FullPlan, TAtlasTrackerEndProgress.Empty)));
  mLocks := TAtlasTrackerWriteLocks.None;
  mLocks.State := 'kein Recht';
  Assert.AreEqual('1 Zeit   2 Felder   3 Pull Request   4 Kommentar',
    StepNames(mLocks.AllowedPlan(PullPlan, FullPlan, TAtlasTrackerEndProgress.Empty)));
  mLocks.Comment := 'kein Recht';
  mPlan := mLocks.AllowedPlan(PullPlan, FullPlan, TAtlasTrackerEndProgress.Empty);
  Assert.AreEqual('1 Zeit   2 Felder   3 Pull Request   4 Kommentar', StepNames(mPlan), 'Übergabe bleibt');
  Assert.AreEqual('', mPlan.Change.Comment);
  mLocks.Assign := 'kein Recht';
  Assert.AreEqual('1 Zeit   2 Felder   3 Pull Request',
    StepNames(mLocks.AllowedPlan(PullPlan, FullPlan, TAtlasTrackerEndProgress.Empty)));
end;

procedure TAtlasTrackerEndStepsTests.WrittenStepsStayInPlan;
var
  mLocks: TAtlasTrackerWriteLocks;
  mProgress: TAtlasTrackerEndProgress;
  mSent, mPlan: TAtlasTrackerEndPlan;
begin
  mLocks.Time := 'kein Recht';
  mLocks.Fields := 'kein Recht';
  mLocks.State := 'kein Recht';
  mLocks.Close := 'kein Recht';
  mLocks.Assign := 'kein Recht';
  mLocks.Comment := 'kein Recht';
  mSent := FullPlan;
  mProgress := TAtlasTrackerEndProgress.Empty;
  mProgress.TimeBooked := True;
  mProgress.FieldsDone := TArray<string>.Create(mSent.Fields[1].Key);
  mProgress.CommentDone := True;
  mPlan := mLocks.AllowedPlan(FullPlan, mSent, mProgress);
  Assert.AreEqual(85, mPlan.Time.Minutes, 'gebuchte Zeit');
  Assert.AreEqual(1, Integer(Length(mPlan.Fields)), 'nur das geschriebene Feld');
  Assert.AreEqual('Ursache', mPlan.Fields[0].Name);
  Assert.AreEqual('Fertig', mPlan.Change.Comment);
  Assert.AreEqual('anna', mPlan.Change.Assignee);
  Assert.AreEqual<TAtlasTrackerAssign>(TAtlasTrackerAssign.User, mPlan.Change.Assign);
  Assert.IsTrue(mProgress.Finished(mPlan), 'nichts offen');
  // Der Kommentar war beim Senden gesperrt: Er gilt auch nach der Freigabe nicht als geschrieben.
  mSent.Change.Comment := '';
  mPlan := TAtlasTrackerWriteLocks.None.AllowedPlan(FullPlan, mSent, mProgress);
  Assert.AreEqual('', mPlan.Change.Comment);
end;

procedure TAtlasTrackerEndStepsTests.ReasonNamesLockedPart;
var
  mLocks: TAtlasTrackerWriteLocks;
  mChange: TAtlasTrackerWrite;
begin
  mLocks := TAtlasTrackerWriteLocks.None;
  Assert.AreEqual('', mLocks.ReasonFor(FullChange));
  mLocks.State := 'Zustand';
  mLocks.Assign := 'Zuweisung';
  mLocks.Comment := 'Kommentar';
  Assert.AreEqual('Zustand', mLocks.ReasonFor(FullChange));
  mChange := FullChange;
  mChange.State := '';
  Assert.AreEqual('Zustand', mLocks.ReasonFor(mChange), 'Übergang');
  mChange.Transition := TAtlasTrackerTransition.Create('', '');
  Assert.AreEqual('Zuweisung', mLocks.ReasonFor(mChange));
  mChange.Assign := TAtlasTrackerAssign.Keep;
  Assert.AreEqual('Zuweisung', mLocks.ReasonFor(mChange), 'Sprint');
  mChange.Sprint := TAtlasTrackerSprintRef.None;
  Assert.AreEqual('Kommentar', mLocks.ReasonFor(mChange));
  Assert.AreEqual('', mLocks.ReasonFor(TAtlasTrackerWrite.Empty), 'nichts zu schreiben');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerEndStepsTests);

end.
