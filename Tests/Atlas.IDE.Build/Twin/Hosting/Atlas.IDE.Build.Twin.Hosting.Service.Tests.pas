unit Atlas.IDE.Build.Twin.Hosting.Service.Tests;

// Tests des Ablaufs des Bau-Zwillings (#2303) mit gefälschten Diensten.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.Plugin.Build.Contract.Twin,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Hosting.Service;

type
  /// <summary>Fehler, den ein Dienst in den Tests auslöst.</summary>
  ETwinServiceTest = class(Exception);

  /// <summary>Sperre einer Kopie, die mitzählt, wie oft sie freigegeben wird.</summary>
  TCountingLock = class(TInterfacedObject, IAtlasTwinCopyLock)
  private
    /// <summary>Zähler des Tests.</summary>
    FReleased: TProc;
  public
    /// <summary>AReleased läuft bei jedem Release.</summary>
    constructor Create(const AReleased: TProc);
    /// <inheritdoc/>
    procedure Release;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinServiceTests = class
  private
    FService: TAtlasTwinService;
    FProject: string;
    /// <summary>Einstellung build.twin.way.</summary>
    FWay: string;
    FScript: string;
    FTargets: string;
    FBusy: Boolean;
    FStartRefusal: string;
    FCalls: TList<string>;
    FDones: TList<TAtlasTwinDone>;
    FMessages: TList<string>;
    FStopped: Integer;
    FFinishedRows: TArray<TAtlasMatrixRow>;
    FFinishedCount: Integer;
    FFinishedCancelled: Boolean;
    /// <summary>Mit Vorbereitung (Kopie des Arbeitsstands) bauen?</summary>
    FPreparing: Boolean;
    FPrepares: TList<TAtlasTwinPreparedProc>;
    /// <summary>Jeder gemeldete Stand.</summary>
    FStates: TList<TAtlasTwinRunState>;
    /// <summary>Einstellung build.twin.tests.</summary>
    FTestSetting: string;
    FTested: TList<TAtlasMatrixRow>;
    FTestDones: TList<TAtlasTwinTested>;
    /// <summary>Dienst („Prepare“, „Run“, „Test“), der mit einer Ausnahme endet; '' = keiner.</summary>
    FBroken: string;
    /// <summary>So oft wurde eine Kopie freigegeben.</summary>
    FReleased: Integer;
    /// <summary>Vorbereitung mit gesperrter Kopie.</summary>
    function Locked: TAtlasTwinPrepared;
    /// <summary>Vorbereitung, die nicht geht, weil ein anderer Lauf die Kopie hat.</summary>
    function InUse: TAtlasTwinPrepared;
    /// <summary>ATicks Takte.</summary>
    procedure Ticks(ATicks: Integer);
    /// <summary>Löst die Ausnahme aus, wenn AName der gestörte Dienst ist.</summary>
    procedure FailIn(const AName: string);
    /// <summary>Der Lauf ist mit der Meldung der Ausnahme zu Ende, und ein neuer lässt sich starten.</summary>
    procedure CheckEndedByTheException;
    procedure Make;
    function Services: TAtlasTwinServices;
    /// <summary>Der eigene Build ist zu Ende und bleibt es für ATicks Takte.</summary>
    procedure OwnBuildEnds(ATicks: Integer = 3);
    /// <summary>Dienst mit Vorbereitung.</summary>
    procedure MakePreparing;
    /// <summary>Vorbereitung: Kopie von „original“ in „kopie“.</summary>
    function Prepared: TAtlasTwinPrepared;
    /// <summary>Ein Ziel mit Tests nach dem Bau; ASetting = build.twin.tests.</summary>
    procedure MakeTesting(const ASetting: string);
    /// <summary>Ergebniszeile des Testlaufs zu ABuilt mit APassed von zehn Tests.</summary>
    function TestRow(const ABuilt: TAtlasMatrixRow; APassed: Integer): TAtlasMatrixRow;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RefusesWithoutProject;
    /// <summary>Nur die zweite IDE ist gewünscht, ihr Skript fehlt: Der Lauf beginnt erst gar nicht.</summary>
    [Test]
    procedure RefusesWithoutScript;
    /// <summary>Sonst entscheidet der Server, ob es ohne Skript geht.</summary>
    [Test]
    procedure WithoutScriptTheServerDecides;
    /// <summary>Der gemeldete Weg steht im Stand, ein neuer Lauf beginnt ohne.</summary>
    [Test]
    procedure WayIsPartOfTheState;
    [Test]
    procedure WaitsWhileOwnIdeBuilds;
    [Test]
    procedure GapBetweenTwoProjectsIsNotTheEnd;
    [Test]
    procedure WaitsBeforeEveryTarget;
    [Test]
    procedure CancelWhileWaitingEndsTheRun;
    [Test]
    procedure RetriggerWhileWaitingPreparesAgain;
    [Test]
    procedure RunsTargetsOneAfterAnother;
    [Test]
    procedure WithoutTargetsOneCallWithDefaults;
    [Test]
    procedure BadResultIsReportedAndRunContinues;
    [Test]
    procedure CancelStopsAndFinishesCancelled;
    /// <summary>Ließ sich der Prozess beim ersten Mal nicht beenden, versucht es der zweite Klick wieder.</summary>
    [Test]
    procedure CancelAgainStopsAgain;
    [Test]
    procedure StartFailureEndsTheRun;
    [Test]
    procedure LateAnswerAfterFreeIsIgnored;
    [Test]
    procedure SecondStartWhileRunningIsRefused;
    [Test]
    procedure RetriggerStartsARun;
    [Test]
    procedure RetriggerWhileRunningRestarts;
    [Test]
    procedure CancelAfterRetriggerDoesNotRestart;
    [Test]
    procedure RetriggerWaitsWhileOwnIdeBuilds;
    [Test]
    procedure BuildsTheCopyAndNamesTheOriginal;
    [Test]
    procedure PreparationShowsStepAndNote;
    [Test]
    procedure PreparationErrorEndsTheRun;
    [Test]
    procedure CancelWhilePreparingStartsNothing;
    [Test]
    procedure RetriggerWhilePreparingPreparesAgain;
    [Test]
    procedure LatePreparationAfterFreeIsIgnored;
    [Test]
    procedure TestsRunAfterTheirTarget;
    [Test]
    procedure SelectedProjectsAreTestedOneAfterAnother;
    [Test]
    procedure FailedBuildRunsNoTests;
    [Test]
    procedure WithoutSettingNoTests;
    [Test]
    procedure TestRowNamesTheOriginal;
    [Test]
    procedure CancelWhileTestingEndsTheRun;
    [Test]
    procedure RetriggerWhileTestingStartsOver;
    [Test]
    procedure LateTestAnswerAfterFreeIsIgnored;
    [Test]
    procedure ScriptProgressShowsTheRunningProject;
    [Test]
    procedure ScriptErrorExplainsTheMissingResult;
    /// <summary>Endet der Server ohne Ergebnis, steht immer ein Grund da: Exit-Code und letzte Zeile.</summary>
    [Test]
    procedure SilentEndIsNeverASuccess;
    [Test]
    procedure RefusalIsPartOfTheState;
    [Test]
    procedure RunningTestsAreShown;
    [Test]
    procedure CancelledRunKeepsFinishedProjects;
    [Test]
    procedure ExceptionWhilePreparingEndsTheRun;
    [Test]
    procedure ExceptionWhileStartingATargetEndsTheRun;
    [Test]
    procedure ExceptionInALaterTargetKeepsFinishedProjects;
    [Test]
    procedure ExceptionWhileStartingTestsEndsTheRun;
    /// <summary>Ohne Kopie meldet die Vorbereitung ihr Ende sofort: Der Bau startet innerhalb ihres Aufrufs.
    /// </summary>
    [Test]
    procedure NestedExceptionIsReportedOnce;
    [Test]
    procedure LateAnswerAfterAnExceptionStartsNothing;
    [Test]
    procedure CopyIsHeldUntilTheRunEnds;
    [Test]
    procedure CancelledRunFreesTheCopyWithItsEnd;
    [Test]
    procedure RestartFreesTheCopyFirst;
    [Test]
    procedure FreedServiceFreesTheCopy;
    [Test]
    procedure CopyInUseRefusesAStartByHand;
    [Test]
    procedure CopyInUseLetsAnAutomaticRunWait;
    [Test]
    procedure CancelWhileWaitingForTheCopyEndsTheRun;
    [Test]
    procedure RetriggerWhileWaitingForTheCopyTriesAtOnce;
  end;

implementation

const
  cOk = '{"steps":[{"project":"C:\\G\\A.dproj","ok":true,"seconds":1,"messages":[]}]}';
  /// <summary>Ein Package und zwei Testprojekte, alle gebaut.</summary>
  cWithTests = '{"steps":[{"project":"A.dproj","ok":true,"seconds":1,"output":"A.bpl","messages":[]},' +
    '{"project":"A.Tests.dproj","ok":true,"seconds":1,"output":"A.Tests.exe","messages":[]},' +
    '{"project":"B.Tests.dproj","ok":true,"seconds":1,"output":"B.Tests.exe","messages":[]}]}';

{ TCountingLock }

constructor TCountingLock.Create(const AReleased: TProc);
begin
  inherited Create;
  FReleased := AReleased;
end;

procedure TCountingLock.Release;
begin
  FReleased();
end;

{ TAtlasTwinServiceTests }

procedure TAtlasTwinServiceTests.SetUp;
begin
  FReleased := 0;
  FCalls := TList<string>.Create;
  FDones := TList<TAtlasTwinDone>.Create;
  FMessages := TList<string>.Create;
  FPrepares := TList<TAtlasTwinPreparedProc>.Create;
  FStates := TList<TAtlasTwinRunState>.Create;
  FTested := TList<TAtlasMatrixRow>.Create;
  FTestDones := TList<TAtlasTwinTested>.Create;
  FTestSetting := '';
  FBroken := '';
  FPreparing := False;
  FProject := 'C:\G\Atlas.groupproj';
  FWay := 'auto';
  FScript := 'C:\T\Build-Ide.ps1';
  FTargets := 'Win64/Debug, Win32/Debug';
  FBusy := False;
  FStartRefusal := '';
  FStopped := 0;
  FFinishedCount := 0;
  FFinishedCancelled := False;
  Make;
end;

procedure TAtlasTwinServiceTests.TearDown;
begin
  FreeAndNil(FService);
  FreeAndNil(FCalls);
  FreeAndNil(FDones);
  FreeAndNil(FMessages);
  FreeAndNil(FPrepares);
  FreeAndNil(FStates);
  FreeAndNil(FTested);
  FreeAndNil(FTestDones);
  FTestSetting := '';
  FBroken := '';
  FProject := '';
  FWay := '';
  FScript := '';
  FTargets := '';
  FStartRefusal := '';
  FFinishedRows := nil;
end;

function TAtlasTwinServiceTests.Services: TAtlasTwinServices;
begin
  Result := Default(TAtlasTwinServices);
  Result.Project := function: string begin Result := FProject; end;
  Result.Way := function: string begin Result := FWay; end;
  Result.Script := function: string begin Result := FScript; end;
  Result.Targets := function: string begin Result := FTargets; end;
  Result.Busy := function: Boolean begin Result := FBusy; end;
  Result.Run :=
    function(const AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean
    begin
      FailIn('Run');
      AReason := FStartRefusal;
      Result := FStartRefusal = '';
      if Result then
      begin
        FCalls.Add(AArguments);
        FDones.Add(ADone);
      end;
    end;
  if FPreparing then
  begin
    Result.Prepare :=
      procedure(const AProject: string; const ADone: TAtlasTwinPreparedProc)
      begin
        FPrepares.Add(ADone);
        FailIn('Prepare');
      end;
  end;
  Result.Changed :=
    procedure(const AState: TAtlasTwinRunState)
    begin
      FStates.Add(AState);
      if (AState.Phase = TAtlasTwinPhase.Idle) and (Length(AState.Rows) > 0) then
      begin
        FFinishedRows := AState.Rows;
        FFinishedCancelled := AState.Cancelled;
        Inc(FFinishedCount);
      end;
    end;
  Result.Tests := function: string begin Result := FTestSetting; end;
  Result.Test :=
    procedure(const ABuilt: TAtlasMatrixRow; const ADone: TAtlasTwinTested)
    begin
      FailIn('Test');
      FTested.Add(ABuilt);
      FTestDones.Add(ADone);
    end;
  Result.Stop := procedure begin Inc(FStopped); end;
  Result.Message := procedure(AText: string) begin FMessages.Add(AText); end;
end;

procedure TAtlasTwinServiceTests.FailIn(const AName: string);
begin
  if FBroken = AName then
  begin
    raise ETwinServiceTest.Create('Zugriff verweigert');
  end;
end;

procedure TAtlasTwinServiceTests.CheckEndedByTheException;
begin
  Assert.IsFalse(FService.Running, 'das Ende, auf das der Ablauf sonst wartet, kommt nie');
  Assert.Contains(FMessages.Last, 'Zugriff verweigert');
  Assert.Contains(FService.State.Error, 'Zugriff verweigert');
  Assert.IsFalse(FService.State.Cancelled, 'niemand hat abgebrochen');
  FBroken := '';
  Assert.IsTrue(FService.Start, 'der nächste Lauf startet wieder');
end;

procedure TAtlasTwinServiceTests.Make;
begin
  FreeAndNil(FService);
  FService := TAtlasTwinService.Create(Services);
end;

procedure TAtlasTwinServiceTests.OwnBuildEnds(ATicks: Integer);
var
  mTick: Integer;
begin
  FBusy := False;
  for mTick := 1 to ATicks do
  begin
    FService.Tick;
  end;
end;

procedure TAtlasTwinServiceTests.MakePreparing;
begin
  FPreparing := True;
  FTargets := 'Win64/Debug';
  Make;
end;

function TAtlasTwinServiceTests.Prepared: TAtlasTwinPrepared;
begin
  Result := Default(TAtlasTwinPrepared);
  Result.Project := 'kopie' + PathDelim + 'Atlas.groupproj';
  Result.Root := 'original';
  Result.Copy := 'kopie';
end;

function TAtlasTwinServiceTests.Locked: TAtlasTwinPrepared;
begin
  Result := Prepared;
  Result.Lock := TCountingLock.Create(procedure begin Inc(FReleased); end);
end;

function TAtlasTwinServiceTests.InUse: TAtlasTwinPrepared;
begin
  Result := Default(TAtlasTwinPrepared);
  Result.Error := 'andere IDE';
  Result.CopyInUse := True;
end;

procedure TAtlasTwinServiceTests.Ticks(ATicks: Integer);
var
  mTick: Integer;
begin
  for mTick := 1 to ATicks do
  begin
    FService.Tick;
  end;
end;

procedure TAtlasTwinServiceTests.MakeTesting(const ASetting: string);
begin
  FTestSetting := ASetting;
  FTargets := 'Win64/Debug';
  Make;
end;

function TAtlasTwinServiceTests.TestRow(const ABuilt: TAtlasMatrixRow; APassed: Integer): TAtlasMatrixRow;
begin
  Result := Default(TAtlasMatrixRow);
  Result.Combo := ABuilt.Combo;
  Result.IsTestRun := True;
  Result.State := TAtlasMatrixState.Succeeded;
  Result.TestsPassed := APassed;
  Result.TestsTotal := 10;
end;

procedure TAtlasTwinServiceTests.RefusesWithoutProject;
begin
  FProject := '';
  Assert.IsFalse(FService.Start);
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RefusesWithoutScript;
begin
  FWay := 'ide';
  FScript := '';
  Assert.IsFalse(FService.Start);
  Assert.AreEqual(0, Integer(FCalls.Count));
  Assert.IsFalse(FService.Running);
end;

procedure TAtlasTwinServiceTests.WithoutScriptTheServerDecides;
begin
  FScript := '';
  Assert.IsTrue(FService.Start);
  Assert.IsTrue(FCalls[0].Contains('--build-way auto'), FCalls[0]);
  Assert.IsFalse(FCalls[0].Contains('--build-script'), FCalls[0]);
end;

procedure TAtlasTwinServiceTests.WayIsPartOfTheState;
begin
  FTargets := 'Win64/Debug';
  FService.Start;
  Assert.AreEqual(Ord(TAtlasTwinWay.Unknown), Ord(FStates.Last.Way));
  FService.TakeProgress('{"way":"compiler"}'#10);
  Assert.AreEqual(Ord(TAtlasTwinWay.Compiler), Ord(FStates.Last.Way));
  FDones[0](cOk, 0, '');
  Assert.AreEqual(Ord(TAtlasTwinWay.Compiler), Ord(FStates.Last.Way), 'auch nach dem Lauf');
  FService.Start;
  Assert.AreEqual(Ord(TAtlasTwinWay.Unknown), Ord(FStates.Last.Way));
end;

procedure TAtlasTwinServiceTests.WaitsWhileOwnIdeBuilds;
begin
  FBusy := True;
  Assert.IsTrue(FService.Start);
  Assert.AreEqual(0, Integer(FCalls.Count), 'nie zwei Bauten gleichzeitig');
  Assert.AreEqual(Ord(TAtlasTwinPhase.Waiting), Ord(FService.State.Phase));
  FService.Tick;
  FService.Tick;
  Assert.AreEqual(0, Integer(FCalls.Count));
  Assert.AreEqual(2, Integer(FMessages.Count), 'Beginn und einmal der Grund, nicht jeder Takt');
  OwnBuildEnds;
  Assert.AreEqual(1, Integer(FCalls.Count));
  Assert.AreEqual(Ord(TAtlasTwinPhase.Target), Ord(FService.State.Phase));
  FService.Tick;
  Assert.AreEqual(1, Integer(FCalls.Count), 'das Ziel läuft schon');
end;

procedure TAtlasTwinServiceTests.GapBetweenTwoProjectsIsNotTheEnd;
begin
  FBusy := True;
  FService.Start;
  OwnBuildEnds(2);
  FBusy := True;
  FService.Tick;
  OwnBuildEnds(2);
  Assert.AreEqual(0, Integer(FCalls.Count), 'die Gruppe baut noch');
  OwnBuildEnds(1);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.WaitsBeforeEveryTarget;
begin
  Assert.IsTrue(FService.Start);
  FBusy := True;
  FDones[0](cOk, 0, '');
  Assert.AreEqual(1, Integer(FCalls.Count), 'der eigene Build begann während des ersten Ziels');
  Assert.AreEqual('Win32/Debug', FService.State.StepTarget);
  OwnBuildEnds;
  Assert.AreEqual(2, Integer(FCalls.Count));
  Assert.IsTrue(FCalls[1].Contains('--platform Win32'), FCalls[1]);
end;

procedure TAtlasTwinServiceTests.CancelWhileWaitingEndsTheRun;
begin
  FBusy := True;
  FService.Start;
  FService.Cancel;
  Assert.IsFalse(FService.Running, 'es läuft nichts, dessen Ende noch käme');
  Assert.IsTrue(FService.State.Cancelled);
  OwnBuildEnds;
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RetriggerWhileWaitingPreparesAgain;
begin
  MakePreparing;
  FBusy := True;
  FService.Start;
  FPrepares[0](Prepared);
  Assert.AreEqual(Ord(TAtlasTwinPhase.Waiting), Ord(FService.State.Phase));
  FService.Retrigger;
  Assert.AreEqual(2, Integer(FPrepares.Count), 'der neue Stand wird kopiert');
  FBusy := False;
  FPrepares[1](Prepared);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RunsTargetsOneAfterAnother;
begin
  Assert.IsTrue(FService.Start);
  Assert.AreEqual(1, Integer(FCalls.Count), 'erst das erste Ziel');
  Assert.IsTrue(FCalls[0].Contains('--platform Win64'), FCalls[0]);
  FDones[0](cOk, 0, '');
  Assert.AreEqual(2, Integer(FCalls.Count));
  Assert.IsTrue(FCalls[1].Contains('--platform Win32'), FCalls[1]);
  Assert.IsTrue(FService.Running);
  FDones[1](cOk, 0, '');
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(1, FFinishedCount);
  Assert.AreEqual(2, Integer(Length(FFinishedRows)));
  Assert.IsFalse(FFinishedCancelled);
  Assert.AreEqual('Win32', FFinishedRows[1].Combo.Platform);
end;

procedure TAtlasTwinServiceTests.WithoutTargetsOneCallWithDefaults;
begin
  FTargets := '';
  Assert.IsTrue(FService.Start);
  Assert.IsFalse(FCalls[0].Contains('--platform'), FCalls[0]);
  FDones[0](cOk, 0, '');
  Assert.AreEqual(1, Integer(FCalls.Count));
  Assert.AreEqual(1, FFinishedCount);
end;

procedure TAtlasTwinServiceTests.BadResultIsReportedAndRunContinues;
begin
  Assert.IsTrue(FService.Start);
  FDones[0]('Fehler: Project fehlt', 1, '');
  Assert.AreEqual(2, Integer(FCalls.Count), 'das nächste Ziel läuft trotzdem');
  FDones[1](cOk, 0, '');
  Assert.AreEqual(1, Integer(Length(FFinishedRows)));
  Assert.IsTrue(FMessages.Count >= 2);
end;

procedure TAtlasTwinServiceTests.CancelStopsAndFinishesCancelled;
begin
  Assert.IsTrue(FService.Start);
  FDones[0](cOk, 0, '');
  FService.Cancel;
  Assert.AreEqual(1, FStopped);
  FDones[1]('', 1, 'abgebrochen');
  Assert.IsFalse(FService.Running);
  Assert.IsTrue(FFinishedCancelled);
  Assert.AreEqual(2, Integer(FCalls.Count), 'kein drittes Ziel');
end;

procedure TAtlasTwinServiceTests.CancelAgainStopsAgain;
begin
  Assert.IsTrue(FService.Start);
  FService.Cancel;
  FService.Cancel;
  Assert.AreEqual(2, FStopped);
  FDones[0]('', 1, '');
  Assert.IsFalse(FService.Running);
  FService.Cancel;
  Assert.AreEqual(2, FStopped, 'es läuft nichts mehr');
end;

procedure TAtlasTwinServiceTests.StartFailureEndsTheRun;
begin
  FStartRefusal := 'pwsh fehlt';
  Assert.IsTrue(FService.Start);
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(0, Integer(FCalls.Count));
  Assert.AreEqual(0, FFinishedCount, 'ohne Zeilen kein Fenster');
end;

procedure TAtlasTwinServiceTests.LateAnswerAfterFreeIsIgnored;
var
  mDone: TAtlasTwinDone;
begin
  Assert.IsTrue(FService.Start);
  mDone := FDones[0];
  FreeAndNil(FService);
  Assert.AreEqual(1, FStopped, 'der Prozess wird beim Freigeben beendet');
  mDone(cOk, 0, '');
  Assert.AreEqual(0, FFinishedCount);
  Assert.AreEqual(1, Integer(FCalls.Count));
  Make;
end;

procedure TAtlasTwinServiceTests.SecondStartWhileRunningIsRefused;
begin
  Assert.IsTrue(FService.Start);
  Assert.IsFalse(FService.Start);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RetriggerStartsARun;
begin
  FService.Retrigger;
  Assert.IsTrue(FService.Running);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RetriggerWhileRunningRestarts;
begin
  Assert.IsTrue(FService.Start);
  FService.Retrigger;
  Assert.AreEqual(1, FStopped, 'der laufende Bau wird beendet');
  FDones[0]('', 1, 'abgebrochen');
  Assert.AreEqual(0, FFinishedCount, 'kein Ergebnis des abgebrochenen Laufs');
  Assert.IsTrue(FService.Running, 'neu gestartet');
  Assert.AreEqual(2, Integer(FCalls.Count));
  Assert.IsTrue(FCalls[1].Contains('--platform Win64'), 'wieder vom ersten Ziel an');
  FDones[1](cOk, 0, '');
  FDones[2](cOk, 0, '');
  Assert.AreEqual(1, FFinishedCount);
  Assert.IsFalse(FFinishedCancelled);
end;

procedure TAtlasTwinServiceTests.CancelAfterRetriggerDoesNotRestart;
begin
  Assert.IsTrue(FService.Start);
  FService.Retrigger;
  FService.Cancel;
  FDones[0]('', 1, 'abgebrochen');
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RetriggerWaitsWhileOwnIdeBuilds;
begin
  FBusy := True;
  FService.Retrigger;
  Assert.IsTrue(FService.Running);
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.BuildsTheCopyAndNamesTheOriginal;
var
  mCopy, mOriginal: string;
begin
  mCopy := 'kopie' + PathDelim + 'S' + PathDelim;
  mOriginal := 'original' + PathDelim + 'S' + PathDelim;
  MakePreparing;
  Assert.IsTrue(FService.Start);
  Assert.AreEqual(0, Integer(FCalls.Count), 'erst die Kopie, dann der Bau');
  FPrepares[0](Prepared);
  Assert.IsTrue(FCalls[0].Contains('--build ' + Prepared.Project), FCalls[0]);
  FDones[0](('{"steps":[{"project":"' + mCopy + 'App.dproj","ok":false,"seconds":1,"messages":[' +
    '{"file":"' + mCopy + 'A.pas","line":3,"severity":"error","text":"x"},' +
    '{"file":"fremd.pas","line":1,"severity":"error","text":"y"}]}]}').Replace('\', '\\'), 0, '');
  Assert.AreEqual(mOriginal + 'A.pas', FFinishedRows[0].Messages[0].FileName, 'ein Klick öffnet das Original');
  Assert.AreEqual('fremd.pas', FFinishedRows[0].Messages[1].FileName);
end;

procedure TAtlasTwinServiceTests.PreparationShowsStepAndNote;
var
  mPrepared: TAtlasTwinPrepared;
begin
  MakePreparing;
  FService.Start;
  Assert.AreEqual(1, Integer(FStates.Count));
  Assert.AreEqual(Ord(TAtlasTwinPhase.Copying), Ord(FStates[0].Phase));
  Assert.AreEqual(1, Integer(FMessages.Count));
  mPrepared := Prepared;
  mPrepared.Note := 'zwei Dateien kopiert';
  FPrepares[0](mPrepared);
  Assert.AreEqual('zwei Dateien kopiert', FMessages[1]);
  Assert.AreEqual(Ord(TAtlasTwinPhase.Target), Ord(FStates[1].Phase));
  Assert.AreEqual('Win64/Debug', FStates[1].StepTarget);
end;

procedure TAtlasTwinServiceTests.PreparationErrorEndsTheRun;
var
  mPrepared: TAtlasTwinPrepared;
begin
  MakePreparing;
  FService.Start;
  mPrepared := Prepared;
  mPrepared.Error := 'A.pas: gesperrt';
  FPrepares[0](mPrepared);
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(0, Integer(FCalls.Count));
  Assert.AreEqual(0, FFinishedCount);
  Assert.AreEqual(2, Integer(FMessages.Count), 'nur der Grund, keine zweite Meldung über einen Abbruch');
  Assert.AreEqual('A.pas: gesperrt', FMessages[1]);
  Assert.AreEqual(Ord(TAtlasTwinPhase.Idle), Ord(FStates.Last.Phase));
  Assert.AreEqual('A.pas: gesperrt', FStates.Last.Error);
end;

procedure TAtlasTwinServiceTests.CancelWhilePreparingStartsNothing;
begin
  MakePreparing;
  FService.Start;
  FService.Cancel;
  Assert.AreEqual(1, FStopped);
  Assert.IsTrue(FService.Running, 'bis die Kopie endet');
  FPrepares[0](Prepared);
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.RetriggerWhilePreparingPreparesAgain;
begin
  MakePreparing;
  FService.Start;
  FService.Retrigger;
  FPrepares[0](Prepared);
  Assert.AreEqual(2, Integer(FPrepares.Count));
  Assert.AreEqual(0, Integer(FCalls.Count));
  FPrepares[1](Prepared);
  Assert.AreEqual(1, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.LatePreparationAfterFreeIsIgnored;
var
  mDone: TAtlasTwinPreparedProc;
begin
  MakePreparing;
  FService.Start;
  mDone := FPrepares[0];
  FreeAndNil(FService);
  mDone(Prepared);
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.TestsRunAfterTheirTarget;
begin
  MakeTesting('A.Tests');
  FTargets := 'Win64/Debug, Win32/Debug';
  FService.Start;
  FDones[0](cWithTests, 0, '');
  Assert.AreEqual(1, Integer(FTested.Count));
  Assert.AreEqual('A.Tests.exe', FTested[0].Output);
  Assert.AreEqual(1, Integer(FCalls.Count), 'das nächste Ziel wartet auf die Tests');
  Assert.AreEqual(Ord(TAtlasTwinPhase.Tests), Ord(FStates.Last.Phase));
  Assert.AreEqual('A.Tests', FStates.Last.Step);
  FTestDones[0](TestRow(FTested[0], 10));
  Assert.AreEqual(2, Integer(FCalls.Count));
  Assert.Contains(FMessages.Last, '10');
  FDones[1](cOk, 0, '');
  Assert.AreEqual(5, Integer(Length(FFinishedRows)), 'drei Projekte, ein Testlauf, das zweite Ziel');
  Assert.IsTrue(FFinishedRows[3].IsTestRun);
  Assert.Contains(FMessages.Last, '4', 'die Schlussmeldung zählt nur gebaute Projekte');
end;

procedure TAtlasTwinServiceTests.SelectedProjectsAreTestedOneAfterAnother;
begin
  MakeTesting('*.Tests');
  FService.Start;
  FDones[0](cWithTests, 0, '');
  Assert.AreEqual(1, Integer(FTested.Count));
  FTestDones[0](TestRow(FTested[0], 10));
  Assert.AreEqual(2, Integer(FTested.Count));
  Assert.AreEqual('B.Tests.dproj', FTested[1].Combo.Project);
  Assert.AreEqual(0, FFinishedCount);
  FTestDones[1](TestRow(FTested[1], 9));
  Assert.AreEqual(1, FFinishedCount);
  Assert.IsFalse(FService.Running);
end;

procedure TAtlasTwinServiceTests.FailedBuildRunsNoTests;
begin
  MakeTesting('*.Tests');
  FService.Start;
  FDones[0](string(cWithTests).Replace('"ok":true', '"ok":false'), 0, '');
  Assert.AreEqual(0, Integer(FTested.Count), 'ein altes Testprogramm sagt nichts über diesen Stand');
  Assert.AreEqual(1, FFinishedCount);
end;

procedure TAtlasTwinServiceTests.WithoutSettingNoTests;
begin
  MakeTesting('');
  FService.Start;
  FDones[0](cWithTests, 0, '');
  Assert.AreEqual(0, Integer(FTested.Count));
  Assert.AreEqual(1, FFinishedCount);
end;

procedure TAtlasTwinServiceTests.TestRowNamesTheOriginal;
var
  mRow: TAtlasMatrixRow;
begin
  MakePreparing;
  FTestSetting := 'A.Tests';
  FService.Start;
  FPrepares[0](Prepared);
  FDones[0](string(cWithTests).Replace('"A.Tests.', '"kopie' + PathDelim + 'A.Tests.').Replace('\', '\\'), 0, '');
  Assert.AreEqual('kopie' + PathDelim + 'A.Tests.dproj', FTested[0].Combo.Project, 'das Programm liegt in der Kopie');
  mRow := TestRow(FTested[0], 9);
  SetLength(mRow.Messages, 1);
  mRow.Messages[0].FileName := 'kopie' + PathDelim + 'A.Tests.pas';
  FTestDones[0](mRow);
  Assert.AreEqual('original' + PathDelim + 'A.Tests.pas', FFinishedRows[3].Messages[0].FileName);
  Assert.AreEqual('original' + PathDelim + 'A.Tests.dproj', FFinishedRows[3].Combo.Project);
  Assert.AreEqual('original' + PathDelim + 'A.Tests.dproj', FFinishedRows[1].Combo.Project);
end;

procedure TAtlasTwinServiceTests.CancelWhileTestingEndsTheRun;
begin
  MakeTesting('*.Tests');
  FService.Start;
  FDones[0](cWithTests, 0, '');
  FService.Cancel;
  Assert.AreEqual(1, FStopped);
  FTestDones[0](TestRow(FTested[0], 0));
  Assert.IsFalse(FService.Running);
  Assert.IsTrue(FFinishedCancelled);
  Assert.AreEqual(1, Integer(FTested.Count), 'kein zweiter Testlauf');
  Assert.AreEqual(4, Integer(Length(FFinishedRows)));
  Assert.AreEqual(Ord(TAtlasMatrixState.Cancelled), Ord(FFinishedRows[3].State));
  Assert.AreEqual(0, FFinishedRows[3].TestsTotal, 'das Ergebnis des abgebrochenen Testlaufs gilt nicht');
end;

procedure TAtlasTwinServiceTests.RetriggerWhileTestingStartsOver;
begin
  MakeTesting('*.Tests');
  FService.Start;
  FDones[0](cWithTests, 0, '');
  FService.Retrigger;
  FTestDones[0](TestRow(FTested[0], 0));
  Assert.AreEqual(2, Integer(FCalls.Count));
  Assert.AreEqual(Ord(TAtlasTwinPhase.Target), Ord(FStates.Last.Phase), 'der neue Lauf hat begonnen');
  Assert.AreEqual(0, Integer(Length(FStates.Last.Rows)), 'ohne Zeilen des abgebrochenen');
  FDones[1](cOk, 0, '');
  Assert.AreEqual(1, Integer(FTested.Count), 'die wartenden Testläufe des alten Laufs sind vergessen');
  Assert.IsFalse(FFinishedCancelled);
end;

procedure TAtlasTwinServiceTests.LateTestAnswerAfterFreeIsIgnored;
var
  mDone: TAtlasTwinTested;
begin
  MakeTesting('A.Tests');
  FService.Start;
  FDones[0](cWithTests, 0, '');
  mDone := FTestDones[0];
  FreeAndNil(FService);
  mDone(TestRow(FTested[0], 10));
  Assert.AreEqual(0, FFinishedCount);
end;

procedure TAtlasTwinServiceTests.ScriptProgressShowsTheRunningProject;
begin
  FService.Start;
  FService.TakeProgress('{"projects":["A.dproj","B.dproj"]}'#10'{"building":"A.dproj"}'#10);
  Assert.AreEqual(Ord(TAtlasTwinPhase.Project), Ord(FService.State.Phase));
  Assert.AreEqual('A', FService.State.Step);
  Assert.AreEqual(4, FService.State.Total, 'zwei Projekte in zwei Zielen');
  FDones[0](cOk, 0, '');
  Assert.AreEqual(1, Integer(Length(FService.State.Rows)), 'das Ergebnis ersetzt den Fortschritt');
end;

procedure TAtlasTwinServiceTests.ScriptErrorExplainsTheMissingResult;
begin
  FTargets := 'Win64/Debug';
  FService.Start;
  FService.TakeProgress('{"projects":["A.dproj"]}'#10'{"error":"Die Bau-IDE hat sich beendet."}'#10);
  FDones[0]('', 1, '');
  Assert.Contains(FMessages[1], 'Die Bau-IDE hat sich beendet.');
  Assert.AreEqual('Die Bau-IDE hat sich beendet.', FService.State.Error);
  Assert.AreEqual(1, Integer(Length(FFinishedRows)));
  Assert.AreEqual(Ord(TAtlasMatrixState.NotBuilt), Ord(FFinishedRows[0].State));
end;

procedure TAtlasTwinServiceTests.SilentEndIsNeverASuccess;
begin
  FTargets := 'Win64/Debug';
  FService.Start;
  FDones[0]('', 217, '');
  Assert.Contains(FService.State.Error, '217');
  FService.Start;
  FService.TakeProgress('{"way":"compiler"}'#10'Runtime error 217 at 00401000'#10'{"projects":["A.dproj"]}'#10);
  FDones[1]('', 217, '');
  Assert.Contains(FService.State.Error, '217)');
  Assert.Contains(FService.State.Error, 'Runtime error 217 at 00401000');
  FService.Start;
  Assert.AreEqual('', FService.State.Error);
  FDones[2]('', 3, '');
  Assert.Contains(FService.State.Error, '3', 'die Zeile des vorigen Laufs zählt nicht');
end;

procedure TAtlasTwinServiceTests.RefusalIsPartOfTheState;
begin
  FProject := '';
  Assert.IsFalse(FService.Start);
  Assert.AreEqual(FMessages[0], FStates.Last.Error);
  FProject := 'C:\G\Atlas.groupproj';
  Assert.IsTrue(FService.Start);
  Assert.AreEqual('', FStates.Last.Error);
  Assert.IsFalse(FService.Start, 'läuft schon');
  Assert.AreEqual('', FStates.Last.Error, 'der laufende Lauf hat keinen Fehler');
end;

procedure TAtlasTwinServiceTests.RunningTestsAreShown;
begin
  MakeTesting('A.Tests');
  FService.Start;
  FDones[0](cWithTests, 0, '');
  Assert.AreEqual(4, Integer(Length(FService.State.Rows)));
  Assert.IsTrue(FService.State.Rows[3].IsTestRun);
  Assert.AreEqual(Ord(TAtlasMatrixState.Building), Ord(FService.State.Rows[3].State));
end;

procedure TAtlasTwinServiceTests.CancelledRunKeepsFinishedProjects;
begin
  FService.Start;
  FService.TakeProgress('{"projects":["A.dproj","B.dproj"]}'#10 +
    '{"step":{"project":"A.dproj","ok":true,"seconds":1,"messages":[]}}'#10'{"building":"B.dproj"}'#10);
  FService.Cancel;
  FDones[0]('', 1, 'abgebrochen');
  Assert.AreEqual(1, FFinishedCount);
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(FFinishedRows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Cancelled), Ord(FFinishedRows[1].State));
end;

procedure TAtlasTwinServiceTests.ExceptionWhilePreparingEndsTheRun;
begin
  MakePreparing;
  FBroken := 'Prepare';
  Assert.WillRaise(procedure begin FService.Start; end, ETwinServiceTest, 'das Protokoll führt der Aufrufer');
  CheckEndedByTheException;
end;

procedure TAtlasTwinServiceTests.ExceptionWhileStartingATargetEndsTheRun;
begin
  FBroken := 'Run';
  Assert.WillRaise(procedure begin FService.Start; end, ETwinServiceTest);
  CheckEndedByTheException;
end;

procedure TAtlasTwinServiceTests.ExceptionInALaterTargetKeepsFinishedProjects;
begin
  FService.Start;
  FBroken := 'Run';
  Assert.WillRaise(procedure begin FDones[0](cOk, 0, ''); end, ETwinServiceTest);
  Assert.AreEqual(1, Integer(Length(FService.State.Rows)));
  CheckEndedByTheException;
end;

procedure TAtlasTwinServiceTests.ExceptionWhileStartingTestsEndsTheRun;
begin
  MakeTesting('*.Tests');
  FService.Start;
  FBroken := 'Test';
  Assert.WillRaise(procedure begin FDones[0](cWithTests, 0, ''); end, ETwinServiceTest);
  Assert.AreEqual(4, Integer(Length(FFinishedRows)), 'drei Projekte und der gescheiterte Testlauf');
  Assert.AreEqual(Ord(TAtlasMatrixState.NotBuilt), Ord(FFinishedRows[3].State));
  CheckEndedByTheException;
end;

procedure TAtlasTwinServiceTests.NestedExceptionIsReportedOnce;
var
  mServices: TAtlasTwinServices;
begin
  mServices := Services;
  mServices.Prepare :=
    procedure(const AProject: string; const ADone: TAtlasTwinPreparedProc)
    begin
      ADone(Prepared);
    end;
  FreeAndNil(FService);
  FService := TAtlasTwinService.Create(mServices);
  FBroken := 'Run';
  Assert.WillRaise(procedure begin FService.Start; end, ETwinServiceTest);
  Assert.AreEqual(2, Integer(FMessages.Count), 'Beginn und einmal der Grund');
  CheckEndedByTheException;
end;

procedure TAtlasTwinServiceTests.LateAnswerAfterAnExceptionStartsNothing;
begin
  MakePreparing;
  FBroken := 'Prepare';
  Assert.WillRaise(procedure begin FService.Start; end, ETwinServiceTest);
  FBroken := '';
  FPrepares[0](Prepared);
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.CopyIsHeldUntilTheRunEnds;
begin
  MakePreparing;
  FTestSetting := '*.Tests';
  FService.Start;
  FPrepares[0](Locked);
  Assert.AreEqual(0, FReleased, 'der Bau läuft');
  FDones[0](cWithTests, 0, '');
  FTestDones[0](TestRow(FTested[0], 10));
  Assert.AreEqual(0, FReleased, 'die Tests laufen auch aus der Kopie');
  FTestDones[1](TestRow(FTested[1], 10));
  Assert.IsFalse(FService.Running);
  Assert.AreEqual(1, FReleased);
end;

procedure TAtlasTwinServiceTests.CancelledRunFreesTheCopyWithItsEnd;
begin
  MakePreparing;
  FService.Start;
  FPrepares[0](Locked);
  FService.Cancel;
  Assert.AreEqual(0, FReleased, 'der Prozess schreibt noch in die Kopie');
  FDones[0]('', 1, '');
  Assert.AreEqual(1, FReleased);
  FService.Start;
  FService.Cancel;
  FPrepares[1](Locked);
  Assert.AreEqual(2, FReleased, 'abgebrochen, während die Kopie entstand');
end;

procedure TAtlasTwinServiceTests.RestartFreesTheCopyFirst;
begin
  MakePreparing;
  FService.Start;
  FPrepares[0](Locked);
  FService.Retrigger;
  FDones[0]('', 1, '');
  Assert.AreEqual(2, Integer(FPrepares.Count));
  Assert.AreEqual(1, FReleased, 'der neue Lauf nimmt dieselbe Kopie');
end;

procedure TAtlasTwinServiceTests.FreedServiceFreesTheCopy;
begin
  MakePreparing;
  FService.Start;
  FPrepares[0](Locked);
  FreeAndNil(FService);
  Assert.AreEqual(1, FStopped);
  Assert.AreEqual(1, FReleased);
end;

procedure TAtlasTwinServiceTests.CopyInUseRefusesAStartByHand;
begin
  MakePreparing;
  FService.Start;
  FPrepares[0](InUse);
  Assert.IsFalse(FService.Running);
  Assert.AreEqual('andere IDE', FMessages.Last);
  Assert.AreEqual('andere IDE', FService.State.Error, 'steht auch im Fenster');
  Assert.AreEqual(0, Integer(FCalls.Count));
end;

procedure TAtlasTwinServiceTests.CopyInUseLetsAnAutomaticRunWait;
var
  mMessages: Integer;
begin
  MakePreparing;
  FService.Retrigger;
  FPrepares[0](InUse);
  Assert.AreEqual(Ord(TAtlasTwinPhase.CopyInUse), Ord(FService.State.Phase));
  Assert.AreEqual('', FService.State.Error, 'kein Fehler, den niemand ausgelöst hat');
  mMessages := FMessages.Count;
  Ticks(TAtlasTwinCopyUse.cRetryTicks - 1);
  Assert.AreEqual(1, Integer(FPrepares.Count));
  Ticks(1);
  Assert.AreEqual(2, Integer(FPrepares.Count), 'zweiter Versuch');
  Ticks(TAtlasTwinCopyUse.cRetryTicks);
  Assert.AreEqual(2, Integer(FPrepares.Count), 'er läuft noch');
  FPrepares[1](InUse);
  Ticks(TAtlasTwinCopyUse.cRetryTicks);
  Assert.AreEqual(mMessages, Integer(FMessages.Count), 'der Grund steht nur einmal da');
  FPrepares[2](Locked);
  Assert.AreEqual(1, Integer(FCalls.Count), 'nachgeholt');
end;

procedure TAtlasTwinServiceTests.CancelWhileWaitingForTheCopyEndsTheRun;
begin
  MakePreparing;
  FService.Retrigger;
  FPrepares[0](InUse);
  FService.Cancel;
  Assert.IsFalse(FService.Running);
  Ticks(TAtlasTwinCopyUse.cRetryTicks);
  Assert.AreEqual(1, Integer(FPrepares.Count));
end;

procedure TAtlasTwinServiceTests.RetriggerWhileWaitingForTheCopyTriesAtOnce;
begin
  MakePreparing;
  FService.Retrigger;
  FPrepares[0](InUse);
  FService.Retrigger;
  Assert.AreEqual(2, Integer(FPrepares.Count));
  FPrepares[1](InUse);
  Assert.IsTrue(FService.Running, 'auch der neu begonnene Lauf wartet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinServiceTests);

end.
