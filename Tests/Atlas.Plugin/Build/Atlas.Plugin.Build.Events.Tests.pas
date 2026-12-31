unit Atlas.Plugin.Build.Events.Tests;

// Tests für die Compile-Ereignisse (#527) mit gefälschten Ereignissen, ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCompileEventsTests = class
  public
    [Test]
    procedure ProjectOnceWithDurationAndNotifications;
    [Test]
    procedure GroupRunAroundProjects;
    [Test]
    procedure CodeInsightOnlyCounted;
    [Test]
    procedure ParticipantCancelsWithReason;
    [Test]
    procedure ExceptionIsLoggedAndOthersRun;
    /// <summary>#261: Builds auf Auftrag (Claude Code) tragen requestedBy, Builds des Benutzers nicht.</summary>
    [Test]
    procedure RequestedByMarksOwnBuilds;
    /// <summary>#533: Teilnehmer sehen vor dem Compile schon Background und RequestedBy; nach einem Abbruch
    /// erfahren alle den Grund (Läufer #261, Schnellaktion #764).</summary>
    [Test]
    procedure CancelSeesRunAndIsAnnounced;
    /// <summary>#1455: Ein abgemeldeter Teilnehmer bekommt nichts mehr; Abmelden während einer Verteilung gibt ihn
    /// erst danach frei und lässt die übrigen weiterlaufen.</summary>
    [Test]
    procedure RemovedParticipantHearsNothing;
    [Test]
    procedure RemoveDuringDispatch;
    /// <summary>Teilnehmer ist, wer den Vertrag umsetzt, auch ohne die Basisklasse; nach dem Abmelden hält ihn der
    /// Dienst nicht mehr.</summary>
    [Test]
    procedure AcceptsAnyContractParticipant;
    /// <summary>#1775: Compiling zählt laufende Projekte außer Atlas' eigener Hintergrundprüfung.</summary>
    [Test]
    procedure CompilingIgnoresBackgroundChecks;
    /// <summary>Eingesetzte Uhr gilt; ohne sie läuft die Uhr des Systems vorwärts.</summary>
    [Test]
    procedure ClocksUseGivenOrSystem;
    /// <summary>#2302: Schritte in der Reihenfolge des Ablaufs mit gemessener Dauer, dann der Compile; Teilnehmer
    /// ohne Rückmeldung fehlen; atlas/compileFinished trägt steps.</summary>
    [Test]
    procedure StepsInRunOrderWithMeasuredDurations;
    /// <summary>#2302: Ein Abbruch nennt den abbrechenden Schritt, die übrigen und der Compile stehen als nicht
    /// gelaufen; der Server bekommt atlas/compileFinished mit cancelled.</summary>
    [Test]
    procedure CancelListsSkippedSteps;
    /// <summary>#2302: Bricht ein Teilnehmer ohne Schritt ab, steht trotzdem eine Zeile mit dem Grund.</summary>
    [Test]
    procedure CancelWithoutStepStillShowsReason;
    /// <summary>#2302: Der neue Lauf ersetzt den Ablauf des Projekts; AddStep hängt an den letzten an.</summary>
    [Test]
    procedure RunsReplaceAndCanBeExtended;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events;

var
  Clock: Int64;
  Sent: string;

type
  TRecorder = class(TAtlasCompileParticipant)
  public
    Trace: string;
    Cancel: Boolean;
    Fail: Boolean;
    /// <summary>#2302: Kennung des Schritts, den er meldet; '' = keine Rückmeldung.</summary>
    StepId: string;
    /// <summary>Dauer, die sein CancelCompile auf der Uhr verbraucht.</summary>
    WorkMs: Integer;
    procedure GroupStarted(AKind: TAtlasCompileKind); override;
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectStarted(const AProject: TAtlasCompileProject); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64); override;
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
      override;
  end;

{ TRecorder }

procedure TRecorder.GroupStarted(AKind: TAtlasCompileKind);
begin
  Trace := Trace + 'G+' + TAtlasCompileEvents.KindText(AKind) + ' ';
end;

procedure TRecorder.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
  Trace := Trace + Format('G-%s/%d ', [BoolToStr(ASucceeded, True), ADurationMs]);
end;

function TRecorder.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  Trace := Trace + 'C';
  if AProject.Background then
  begin
    Trace := Trace + 'b';
  end;
  if AProject.RequestedBy <> '' then
  begin
    Trace := Trace + '[' + AProject.RequestedBy + ']';
  end;
  Trace := Trace + ' ';
  if Fail then
  begin
    raise Exception.Create('kaputt');
  end;
  Inc(Clock, WorkMs);
  Result := Cancel;
  AReason := 'Hinweise vorhanden';
end;

function TRecorder.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
begin
  Result := StepId <> '';
  AStep := Default(TAtlasBuildStep);
  if Result then
  begin
    AStep := TAtlasBuildStep.Make(StepId, 'Schritt ' + StepId, TAtlasBuildStepResult.Passed, 'ok');
  end;
end;

procedure TRecorder.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
  Trace := Trace + 'X(' + AReason + ') ';
end;

procedure TRecorder.ProjectStarted(const AProject: TAtlasCompileProject);
begin
  Trace := Trace + 'P+' + ExtractFileName(AProject.FileName) + ' ';
  if Fail then
  begin
    raise Exception.Create('kaputt');
  end;
end;

procedure TRecorder.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
begin
  Trace := Trace + Format('P-%s/%s/%d ', [ExtractFileName(AProject.FileName), BoolToStr(ASucceeded, True), ADurationMs]);
end;

function MakeEvents: TAtlasCompileEvents;
begin
  Clock := 1000;
  Sent := '';
  Result := TAtlasCompileEvents.Create(
    function: Int64
    begin
      Result := Clock;
    end);
  Result.OnNotify :=
    procedure(const AMethod: string; AParams: TJSONObject)
    begin
      Sent := Sent + AMethod + AParams.ToJSON + #10;
      AParams.Free;
    end;
end;

function Project(const AFileName: string): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := AFileName;
  Result.Kind := TAtlasCompileKind.Build;
  Result.Configuration := 'Debug';
  Result.Platform := 'Win64';
end;

type
  /// <summary>Meldet beim Gruppenstart AVictim ab.</summary>
  TRemover = class(TAtlasCompileParticipant)
  public
    Events: TAtlasCompileEvents;
    Victim: TAtlasCompileParticipant;
    procedure GroupStarted(AKind: TAtlasCompileKind); override;
  end;

  /// <summary>Meldet seine Freigabe.</summary>
  TFreeRecorder = class(TRecorder)
  public
    Freed: PBoolean;
    destructor Destroy; override;
  end;

type
  /// <summary>Teilnehmer ohne die Basisklasse: bricht jeden Compile ab und meldet seine Freigabe.</summary>
  TPlainParticipant = class(TInterfacedObject, IAtlasCompileParticipant)
  private
    FFreed: PBoolean;
  public
    constructor Create(AFreed: PBoolean);
    destructor Destroy; override;
    procedure GroupStarted(AKind: TAtlasCompileKind);
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
    procedure ProjectStarted(const AProject: TAtlasCompileProject);
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
  end;

{ TPlainParticipant }

constructor TPlainParticipant.Create(AFreed: PBoolean);
begin
  inherited Create;
  FFreed := AFreed;
end;

destructor TPlainParticipant.Destroy;
begin
  FFreed^ := True;
  inherited;
end;

procedure TPlainParticipant.GroupStarted(AKind: TAtlasCompileKind);
begin
end;

procedure TPlainParticipant.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
end;

function TPlainParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
begin
  AReason := 'nein';
  Result := True;
end;

procedure TPlainParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
end;

procedure TPlainParticipant.ProjectStarted(const AProject: TAtlasCompileProject);
begin
end;

procedure TPlainParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
end;

function TPlainParticipant.StepReport(const AProject: TAtlasCompileProject; ARan: Boolean;
  out AStep: TAtlasBuildStep): Boolean;
begin
  AStep := Default(TAtlasBuildStep);
  Result := False;
end;

{ TAtlasCompileEventsTests }

procedure TAtlasCompileEventsTests.AcceptsAnyContractParticipant;
var
  mEvents: TAtlasCompileEvents;
  mParticipant: IAtlasCompileParticipant;
  mReason: string;
  mFreed: Boolean;
begin
  mFreed := False;
  mEvents := MakeEvents;
  try
    mParticipant := TPlainParticipant.Create(@mFreed);
    mEvents.Add(mParticipant);
    Assert.IsTrue(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    Assert.AreEqual('App.dproj: nein', mReason);
    mEvents.Remove(mParticipant);
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    Assert.IsFalse(mFreed);
    mParticipant := nil;
    Assert.IsTrue(mFreed);
  finally
    mEvents.Free;
    // Globaler Text darf den Leck-Monitor nicht über Testgrenzen täuschen.
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.ProjectOnceWithDurationAndNotifications;
var
  mEvents: TAtlasCompileEvents;
  mRecorder: TRecorder;
begin
  mEvents := MakeEvents;
  try
    mRecorder := TRecorder.Create;
    mEvents.Add(mRecorder);
    // Zwei Notifier der IDE melden denselben Beginn.
    mEvents.ProjectStarted(Project('C:\P\App.dproj'));
    mEvents.ProjectStarted(Project('C:\P\App.dproj'));
    Clock := 1250;
    mEvents.ProjectFinished('C:\P\App.dproj', True);
    mEvents.ProjectFinished('C:\P\App.dproj', True);
    Assert.AreEqual('P+App.dproj P-App.dproj/True/250 ', mRecorder.Trace);
    Assert.AreEqual(
      'atlas/compileStarted{"project":"C:\\P\\App.dproj","kind":"build","configuration":"Debug","platform":"Win64"}'#10 +
      'atlas/compileFinished{"project":"C:\\P\\App.dproj","kind":"build","configuration":"Debug","platform":"Win64",' +
      '"success":true,"durationMs":250,"steps":[{"id":"compile","name":"Compile","result":"passed","text":"",' +
      '"durationMs":250}]}'#10, Sent);
  finally
    mEvents.Free;
    // Globaler Text darf den Leck-Monitor nicht über Testgrenzen täuschen.
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.GroupRunAroundProjects;
var
  mEvents: TAtlasCompileEvents;
  mRecorder: TRecorder;
begin
  mEvents := MakeEvents;
  try
    mRecorder := TRecorder.Create;
    mEvents.Add(mRecorder);
    mEvents.GroupStarted(TAtlasCompileKind.Build);
    mEvents.ProjectStarted(Project('C:\P\A.dproj'));
    mEvents.ProjectFinished('C:\P\A.dproj', True);
    mEvents.ProjectStarted(Project('C:\P\B.dproj'));
    Clock := 1100;
    mEvents.ProjectFinished('C:\P\B.dproj', False);
    mEvents.GroupFinished(False);
    Assert.AreEqual('G+build P+A.dproj P-A.dproj/True/0 P+B.dproj P-B.dproj/False/100 G-False/100 ', mRecorder.Trace);
  finally
    mEvents.Free;
    // Globaler Text darf den Leck-Monitor nicht über Testgrenzen täuschen.
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.CodeInsightOnlyCounted;
var
  mEvents: TAtlasCompileEvents;
  mRecorder: TRecorder;
  mReason: string;
begin
  mEvents := MakeEvents;
  try
    mRecorder := TRecorder.Create;
    mRecorder.Cancel := True;
    mEvents.Add(mRecorder);
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), True, mReason));
    Clock := 1040;
    mEvents.CodeInsightFinished;
    Assert.AreEqual('', mRecorder.Trace);
    Assert.AreEqual('', Sent);
    Assert.AreEqual(1, mEvents.CodeInsightCount);
    Assert.AreEqual(Int64(40), mEvents.CodeInsightMs);
  finally
    mEvents.Free;
    // Globaler Text darf den Leck-Monitor nicht über Testgrenzen täuschen.
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.ParticipantCancelsWithReason;
var
  mEvents: TAtlasCompileEvents;
  mRecorder: TRecorder;
  mReason: string;
begin
  mEvents := MakeEvents;
  try
    mRecorder := TRecorder.Create;
    mEvents.Add(mRecorder);
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    mRecorder.Cancel := True;
    Assert.IsTrue(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    Assert.AreEqual('App.dproj: Hinweise vorhanden', mReason);
  finally
    mEvents.Free;
    // Globaler Text darf den Leck-Monitor nicht über Testgrenzen täuschen.
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.ExceptionIsLoggedAndOthersRun;
var
  mEvents: TAtlasCompileEvents;
  mFailing, mSecond: TRecorder;
  mLogged, mReason: string;
begin
  mEvents := MakeEvents;
  try
    mLogged := '';
    mEvents.OnLog :=
      procedure(const AText: string)
      begin
        mLogged := mLogged + AText;
      end;
    mFailing := TRecorder.Create;
    mFailing.Fail := True;
    mSecond := TRecorder.Create;
    mEvents.Add(mFailing);
    mEvents.Add(mSecond);
    mEvents.ProjectStarted(Project('C:\P\App.dproj'));
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    Assert.AreEqual('P+App.dproj C ', mSecond.Trace);
    Assert.Contains(mLogged, 'kaputt');
  finally
    mEvents.Free;
    // Globaler Text darf den Leck-Monitor nicht über Testgrenzen täuschen.
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.RequestedByMarksOwnBuilds;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := MakeEvents;
  try
    mEvents.RequestedBy := 'mcp';
    mEvents.ProjectStarted(Project('C:\P\App.dproj'));
    mEvents.RequestedBy := '';
    mEvents.ProjectFinished('C:\P\App.dproj', False);
    mEvents.ProjectStarted(Project('C:\P\App.dproj'));
    mEvents.ProjectFinished('C:\P\App.dproj', True);
    Assert.AreEqual(
      'atlas/compileStarted{"project":"C:\\P\\App.dproj","kind":"build","configuration":"Debug","platform":"Win64",' +
      '"requestedBy":"mcp"}'#10 +
      'atlas/compileFinished{"project":"C:\\P\\App.dproj","kind":"build","configuration":"Debug","platform":"Win64",' +
      '"requestedBy":"mcp","success":false,"durationMs":0,"steps":[{"id":"compile","name":"Compile",' +
      '"result":"finding","text":"","durationMs":0}]}'#10 +
      'atlas/compileStarted{"project":"C:\\P\\App.dproj","kind":"build","configuration":"Debug","platform":"Win64"}'#10 +
      'atlas/compileFinished{"project":"C:\\P\\App.dproj","kind":"build","configuration":"Debug","platform":"Win64",' +
      '"success":true,"durationMs":0,"steps":[{"id":"compile","name":"Compile","result":"passed","text":"",' +
      '"durationMs":0}]}'#10, Sent);
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.CancelSeesRunAndIsAnnounced;
var
  mEvents: TAtlasCompileEvents;
  mFirst, mSecond: TRecorder;
  mReason: string;
begin
  mEvents := MakeEvents;
  try
    mFirst := TRecorder.Create;
    mSecond := TRecorder.Create;
    mEvents.Add(mFirst);
    mEvents.Add(mSecond);
    mEvents.RequestedBy := 'welcome';
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    mEvents.RequestedBy := '';
    mEvents.Background := True;
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    mEvents.Background := False;
    Assert.AreEqual('C[welcome] Cb ', mFirst.Trace);
    mFirst.Trace := '';
    mSecond.Trace := '';
    mFirst.Cancel := True;
    Assert.IsTrue(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    // Der zweite wird nach dem Abbruch nicht mehr gefragt, erfährt ihn aber.
    Assert.AreEqual('C X(App.dproj: Hinweise vorhanden) ', mFirst.Trace);
    Assert.AreEqual('X(App.dproj: Hinweise vorhanden) ', mSecond.Trace);
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.RemovedParticipantHearsNothing;
var
  mEvents: TAtlasCompileEvents;
  mKept: TRecorder;
  mGone: TFreeRecorder;
  mWasFreed: Boolean;
  mUnknown: IAtlasCompileParticipant;
begin
  mEvents := MakeEvents;
  try
    mKept := TRecorder.Create;
    mGone := TFreeRecorder.Create;
    mWasFreed := False;
    mGone.Freed := @mWasFreed;
    mEvents.Add(mKept);
    mEvents.Add(mGone);
    mEvents.Remove(mGone);
    Assert.IsTrue(mWasFreed, 'sofort frei');
    // Unbekannter Teilnehmer: nichts.
    mUnknown := TRecorder.Create;
    mEvents.Remove(mUnknown);
    mEvents.GroupStarted(TAtlasCompileKind.Make);
    Assert.AreEqual('G+make ', mKept.Trace);
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.StepsInRunOrderWithMeasuredDurations;
var
  mEvents: TAtlasCompileEvents;
  mFirst, mSilent, mThird: TRecorder;
  mSteps: TAtlasBuildSteps;
  mReason: string;
begin
  mEvents := MakeEvents;
  try
    mFirst := TRecorder.Create;
    mFirst.StepId := 'first';
    mFirst.WorkMs := 600;
    mSilent := TRecorder.Create;
    mSilent.WorkMs := 50;
    mThird := TRecorder.Create;
    mThird.StepId := 'third';
    mThird.WorkMs := 3100;
    mEvents.Add(mFirst);
    mEvents.Add(mSilent);
    mEvents.Add(mThird);
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    Assert.AreEqual(0, Integer(Length(mEvents.StepsOf('C:\P\App.dproj'))), 'vor dem Ende noch kein Ablauf');
    mEvents.ProjectStarted(Project('C:\P\App.dproj'));
    Clock := Clock + 41200;
    mEvents.ProjectFinished('C:\P\App.dproj', True);
    mSteps := mEvents.StepsOf('c:\p\app.dproj');
    Assert.AreEqual(3, Integer(Length(mSteps)), 'ohne Rückmeldung fehlt der Teilnehmer');
    Assert.AreEqual('first', mSteps[0].Id);
    Assert.AreEqual(Int64(600), mSteps[0].DurationMs, 'gemessen');
    Assert.AreEqual('third', mSteps[1].Id);
    Assert.AreEqual(Int64(3100), mSteps[1].DurationMs);
    Assert.AreEqual('compile', mSteps[2].Id);
    Assert.AreEqual(Int64(41200), mSteps[2].DurationMs, 'Compile von ProjectStarted bis Ende');
    Assert.IsTrue(Pos('"steps":[{"id":"first"', Sent) > 0, 'steps in der Meldung an den Server');
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.CancelListsSkippedSteps;
var
  mEvents: TAtlasCompileEvents;
  mFirst, mCancelling, mLater: TRecorder;
  mSteps: TAtlasBuildSteps;
  mReason: string;
begin
  mEvents := MakeEvents;
  try
    mFirst := TRecorder.Create;
    mFirst.StepId := 'first';
    mCancelling := TRecorder.Create;
    mCancelling.StepId := 'gate';
    mCancelling.Cancel := True;
    mCancelling.WorkMs := 400;
    mLater := TRecorder.Create;
    mLater.StepId := 'later';
    mEvents.Add(mFirst);
    mEvents.Add(mCancelling);
    mEvents.Add(mLater);
    Assert.IsTrue(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    mSteps := mEvents.StepsOf('C:\P\App.dproj');
    Assert.AreEqual(4, Integer(Length(mSteps)));
    Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mSteps[0].Result));
    Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mSteps[1].Result), 'der abbrechende Schritt');
    Assert.AreEqual(Int64(400), mSteps[1].DurationMs);
    Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mSteps[2].Result), 'nicht gefragt, nur gemeldet');
    Assert.AreEqual(Int64(-1), mSteps[2].DurationMs);
    Assert.AreEqual('compile', mSteps[3].Id);
    Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mSteps[3].Result));
    Assert.IsFalse(mLater.Trace.StartsWith('C'), 'der Spätere wird nicht mehr gefragt');
    Assert.IsTrue(Pos('"cancelled":true,"reason":"App.dproj: Hinweise vorhanden"', Sent) > 0, 'Meldung an den Server');
    Assert.IsTrue(Pos('"success":false', Sent) > 0);
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.CancelWithoutStepStillShowsReason;
var
  mEvents: TAtlasCompileEvents;
  mRecorder: TRecorder;
  mSteps: TAtlasBuildSteps;
  mReason: string;
begin
  mEvents := MakeEvents;
  try
    mRecorder := TRecorder.Create;
    mRecorder.Cancel := True;
    mEvents.Add(mRecorder);
    Assert.IsTrue(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    mSteps := mEvents.StepsOf('C:\P\App.dproj');
    Assert.AreEqual(2, Integer(Length(mSteps)));
    Assert.AreEqual('other', mSteps[0].Id);
    Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mSteps[0].Result));
    Assert.AreEqual('Hinweise vorhanden', mSteps[0].Text);
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.RunsReplaceAndCanBeExtended;
var
  mEvents: TAtlasCompileEvents;
  mRecorder: TRecorder;
  mReason: string;
begin
  mEvents := MakeEvents;
  try
    mRecorder := TRecorder.Create;
    mRecorder.StepId := 'a';
    mEvents.Add(mRecorder);
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    mEvents.ProjectStarted(Project('C:\P\App.dproj'));
    mEvents.ProjectFinished('C:\P\App.dproj', True);
    Assert.AreEqual(2, Integer(Length(mEvents.StepsOf('C:\P\App.dproj'))));
    mEvents.AddStep('C:\P\App.dproj', TAtlasBuildStep.Make('tests', 'Tests', TAtlasBuildStepResult.Passed, '3/3'));
    Assert.AreEqual(3, Integer(Length(mEvents.StepsOf('C:\P\App.dproj'))));
    Assert.AreEqual('tests', mEvents.StepsOf('C:\P\App.dproj')[2].Id);
    // Neuer Lauf ohne Rückmeldung des Teilnehmers: nur noch der Compile.
    mRecorder.StepId := '';
    Assert.IsFalse(mEvents.BeforeCompile(Project('C:\P\App.dproj'), False, mReason));
    mEvents.ProjectStarted(Project('C:\P\App.dproj'));
    mEvents.ProjectFinished('C:\P\App.dproj', True);
    Assert.AreEqual(1, Integer(Length(mEvents.StepsOf('C:\P\App.dproj'))));
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

{ TRemover }

procedure TRemover.GroupStarted(AKind: TAtlasCompileKind);
begin
  Events.Remove(Victim);
end;

{ TFreeRecorder }

destructor TFreeRecorder.Destroy;
begin
  if Freed <> nil then
  begin
    Freed^ := True;
  end;
  inherited;
end;

procedure TAtlasCompileEventsTests.RemoveDuringDispatch;
var
  mEvents: TAtlasCompileEvents;
  mRemover: TRemover;
  mVictim: TFreeRecorder;
  mLast: TRecorder;
  mWasFreed: Boolean;
begin
  mEvents := MakeEvents;
  try
    mRemover := TRemover.Create;
    mVictim := TFreeRecorder.Create;
    mLast := TRecorder.Create;
    mWasFreed := False;
    mVictim.Freed := @mWasFreed;
    mRemover.Events := mEvents;
    mRemover.Victim := mVictim;
    mEvents.Add(mRemover);
    mEvents.Add(mVictim);
    mEvents.Add(mLast);
    mEvents.GroupStarted(TAtlasCompileKind.Build);
    Assert.IsTrue(mWasFreed, 'nach der Verteilung frei');
    Assert.AreEqual('G+build ', mLast.Trace, 'die übrigen laufen weiter');
    mRemover.Victim := nil;
    mEvents.GroupStarted(TAtlasCompileKind.Make);
    Assert.AreEqual('G+build G+make ', mLast.Trace);
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.CompilingIgnoresBackgroundChecks;
var
  mEvents: TAtlasCompileEvents;
begin
  mEvents := MakeEvents;
  try
    Assert.IsFalse(mEvents.Compiling, 'vor dem Lauf');
    mEvents.Background := True;
    mEvents.ProjectStarted(Project('C:\P\A.dproj'));
    Assert.IsFalse(mEvents.Compiling, 'Hintergrundprüfung zählt nicht');
    mEvents.ProjectFinished('C:\P\A.dproj', True);
    mEvents.Background := False;
    mEvents.ProjectStarted(Project('C:\P\B.dproj'));
    Assert.IsTrue(mEvents.Compiling, 'Build des Benutzers');
    mEvents.ProjectFinished('C:\P\B.dproj', True);
    Assert.IsFalse(mEvents.Compiling, 'nach dem Lauf');
  finally
    mEvents.Free;
    Sent := '';
  end;
end;

procedure TAtlasCompileEventsTests.ClocksUseGivenOrSystem;
var
  mFirst: Int64;
begin
  Assert.AreEqual(Int64(42), TAtlasClocks.Millis(
    function: Int64
    begin
      Result := 42;
    end));
  mFirst := TAtlasClocks.Millis(nil);
  Assert.IsTrue(mFirst > 0, 'Systemuhr');
  Assert.IsTrue(TAtlasClocks.Millis(nil) >= mFirst, 'Systemuhr läuft nicht rückwärts');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompileEventsTests);

end.
