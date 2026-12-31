unit Atlas.IDE.Build.Matrix.Providers.Run.Tests;

// Alle Kombinationen bauen (#553): Ablauf mit gefälschtem Builder, ohne IDE. Der Fälscher hält die Antworten zurück,
// bis der Test sie freigibt; so zeigt sich, dass die Kombinationen nacheinander gebaut werden.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.IDE.Build.Framework.MatrixRows.Matrix,
  Atlas.IDE.Build.Matrix.Contract,
  Atlas.IDE.Build.Matrix.Providers.Run;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasMatrixRunTests = class
  private
    FRun: IAtlasMatrixRun;
    FSetting: string;
    FProject: string;
    FBusy: Boolean;
    FRefuse: string;
    FStarted: TList<string>;
    FProjects: TList<string>;
    FGroup: TArray<string>;
    FWaiting: TList<TAtlasBuildDoneProc>;
    FMessages: TList<string>;
    FProgress: TList<string>;
    FFinished: Integer;
    FFinishedRows: TArray<TAtlasMatrixRow>;
    FFinishedCancelled: Boolean;
    function Combo(const AConfig, APlatform: string): TAtlasMatrixCombo;
    procedure FillSettings(var AServices: TAtlasMatrixServices);
    function Services: TAtlasMatrixServices;
    procedure Answer(AIndex: Integer; ASucceeded: Boolean; const AMessages: TArray<TAtlasCompilerMessage>);
    function Warning(const ACode: string; ALine: Integer): TAtlasCompilerMessage;
    function Error(const ACode: string; ALine: Integer): TAtlasCompilerMessage;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildsAllFourCombinationsOneAfterTheOther;
    [Test]
    procedure NextBuildStartsOnlyAfterTheAnswer;
    [Test]
    procedure SettingNarrowsTheSelection;
    [Test]
    procedure WithoutProjectNothingIsBuilt;
    [Test]
    procedure NothingSelectedNothingIsBuilt;
    [Test]
    procedure RunningBuildRefusesTheStart;
    [Test]
    procedure RefusedCombinationIsNotBuiltAndTheRunContinues;
    [Test]
    procedure ErrorAnswerMarksTheRowNotBuilt;
    [Test]
    procedure CancelStopsAfterTheRunningBuild;
    [Test]
    procedure CancelWithoutRunDoesNothing;
    [Test]
    procedure FailureOnlyUnderWin64IsMarked;
    [Test]
    procedure SecondStartWhileRunningIsRefused;
    [Test]
    procedure LateAnswerAfterFreeingIsIgnored;
    [Test]
    procedure ProgressCountsDoneAndIsClearedAtTheEnd;
    [Test]
    procedure RunCanBeRepeated;
    [Test]
    procedure SummaryNamesTheResult;
    [Test]
    procedure GroupBuildsEveryCombinationOfEveryProject;
    [Test]
    procedure GroupWithoutProjectsIsRefused;
    [Test]
    procedure GroupMessagesAreOnlyHereWithinTheirProject;
  end;

implementation

uses
  Atlas.IDE.Build.Matrix.Hosting.Texts;

const
  cProject = 'C:\P\App.dproj';

function TAtlasMatrixRunTests.Combo(const AConfig, APlatform: string): TAtlasMatrixCombo;
begin
  Result.Config := AConfig;
  Result.Platform := APlatform;
end;

function TAtlasMatrixRunTests.Warning(const ACode: string; ALine: Integer): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Severity := TAtlasCompilerSeverity.Warning;
  Result.Code := ACode;
  Result.FileName := 'Unit1.pas';
  Result.Line := ALine;
  Result.Text := 'text ' + ACode;
end;

function TAtlasMatrixRunTests.Error(const ACode: string; ALine: Integer): TAtlasCompilerMessage;
begin
  Result := Warning(ACode, ALine);
  Result.Severity := TAtlasCompilerSeverity.Error;
end;

procedure TAtlasMatrixRunTests.SetUp;
begin
  FStarted := TList<string>.Create;
  FProjects := TList<string>.Create;
  FGroup := nil;
  FWaiting := TList<TAtlasBuildDoneProc>.Create;
  FMessages := TList<string>.Create;
  FProgress := TList<string>.Create;
  FSetting := '';
  FProject := cProject;
  FBusy := False;
  FRefuse := '';
  FFinished := 0;
  FFinishedRows := nil;
  FFinishedCancelled := False;
  FRun := TAtlasMatrixRun.Create(Services);
end;

procedure TAtlasMatrixRunTests.TearDown;
begin
  FProject := '';
  FSetting := '';
  FRefuse := '';
  FRun := nil;
  FreeAndNil(FStarted);
  FreeAndNil(FProjects);
  FGroup := nil;
  FreeAndNil(FWaiting);
  FreeAndNil(FMessages);
  FreeAndNil(FProgress);
  FFinishedRows := nil;
end;

procedure TAtlasMatrixRunTests.FillSettings(var AServices: TAtlasMatrixServices);
begin
  AServices.GroupProjects :=
    function: TArray<string>
    begin
      Result := FGroup;
    end;
  AServices.GroupFile :=
    function: string
    begin
      Result := 'C:\P\Suite.groupproj';
    end;
  AServices.Selection :=
    function: string
    begin
      Result := FSetting;
    end;
  AServices.Busy :=
    function: Boolean
    begin
      Result := FBusy;
    end;
end;

function TAtlasMatrixRunTests.Services: TAtlasMatrixServices;
begin
  Result := Default(TAtlasMatrixServices);
  Result.ActiveProject :=
    function: string
    begin
      Result := FProject;
    end;
  Result.Available :=
    function(const AProject: string): TArray<TAtlasMatrixCombo>
    begin
      Result := TArray<TAtlasMatrixCombo>.Create(Combo('Debug', 'Win32'), Combo('Debug', 'Win64'),
        Combo('Release', 'Win32'), Combo('Release', 'Win64'));
    end;
  FillSettings(Result);
  Result.Build :=
    function(const AProject: string; const ACombo: TAtlasMatrixCombo; const ADone: TAtlasBuildDoneProc;
      out AReason: string): Boolean
    begin
      AReason := FRefuse;
      Result := True;
      if (FRefuse <> '') and SameText(TAtlasBuildMatrix.Name(ACombo), 'Debug|Win64') then
      begin
        Result := False;
        Exit;
      end;
      AReason := '';
      FStarted.Add(TAtlasBuildMatrix.Name(ACombo));
      FProjects.Add(AProject);
      FWaiting.Add(ADone);
    end;
  Result.Progress :=
    procedure(ADone, ATotal: Integer; const AName: string)
    begin
      FProgress.Add(IntToStr(ADone) + '/' + IntToStr(ATotal) + ' ' + AName);
    end;
  Result.Finished :=
    procedure(const ARows: TArray<TAtlasMatrixRow>; ACancelled: Boolean)
    begin
      Inc(FFinished);
      FFinishedRows := ARows;
      FFinishedCancelled := ACancelled;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages.Add(AText);
    end;
  Result.NoteText :=
    function(ANote: TAtlasMatrixNote): string
    begin
      Result := TAtlasMatrixStrings.NoteText(ANote);
    end;
end;

procedure TAtlasMatrixRunTests.Answer(AIndex: Integer; ASucceeded: Boolean;
  const AMessages: TArray<TAtlasCompilerMessage>);
var
  mReport: TAtlasBuildReport;
begin
  mReport := Default(TAtlasBuildReport);
  mReport.Succeeded := ASucceeded;
  mReport.DurationMs := 1000 + AIndex;
  mReport.Messages := AMessages;
  FWaiting[AIndex](mReport, '');
end;

procedure TAtlasMatrixRunTests.BuildsAllFourCombinationsOneAfterTheOther;
var
  mIndex: Integer;
begin
  Assert.IsTrue(FRun.Start(False));
  for mIndex := 0 to 3 do
  begin
    Assert.AreEqual(mIndex + 1, Integer(FStarted.Count));
    Answer(mIndex, True, nil);
  end;
  Assert.AreEqual('Debug|Win32,Debug|Win64,Release|Win32,Release|Win64', string.Join(',', FStarted.ToArray));
  Assert.AreEqual(1, FFinished);
  Assert.AreEqual(4, Integer(Length(FFinishedRows)));
  Assert.IsFalse(FRun.Running);
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(FFinishedRows[3].State));
  Assert.AreEqual(Int64(1003), FFinishedRows[3].DurationMs);
end;

procedure TAtlasMatrixRunTests.NextBuildStartsOnlyAfterTheAnswer;
begin
  Assert.IsTrue(FRun.Start(False));
  Assert.AreEqual(1, Integer(FStarted.Count), 'nur die erste');
  Assert.IsTrue(FRun.Running);
  Assert.AreEqual(Ord(TAtlasMatrixState.Building), Ord(FRun.Rows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(FRun.Rows[1].State));
  Answer(0, True, nil);
  Assert.AreEqual(2, Integer(FStarted.Count));
end;

procedure TAtlasMatrixRunTests.SettingNarrowsTheSelection;
begin
  FSetting := 'Release|Win64, Debug|Win32';
  Assert.IsTrue(FRun.Start(False));
  Answer(0, True, nil);
  Answer(1, True, nil);
  Assert.AreEqual('Debug|Win32,Release|Win64', string.Join(',', FStarted.ToArray));
  Assert.AreEqual(2, Integer(Length(FFinishedRows)));
end;

procedure TAtlasMatrixRunTests.WithoutProjectNothingIsBuilt;
begin
  FProject := '';
  Assert.IsFalse(FRun.Start(False));
  Assert.AreEqual(0, Integer(FStarted.Count));
  Assert.AreEqual(1, Integer(FMessages.Count));
  Assert.AreEqual(0, FFinished);
end;

procedure TAtlasMatrixRunTests.NothingSelectedNothingIsBuilt;
begin
  FSetting := 'Debug|Linux64';
  Assert.IsFalse(FRun.Start(False));
  Assert.AreEqual(0, Integer(FStarted.Count));
  Assert.AreEqual(1, Integer(FMessages.Count));
end;

procedure TAtlasMatrixRunTests.RunningBuildRefusesTheStart;
begin
  FBusy := True;
  Assert.IsFalse(FRun.Start(False));
  Assert.AreEqual(0, Integer(FStarted.Count));
  Assert.IsFalse(FRun.Running);
end;

procedure TAtlasMatrixRunTests.RefusedCombinationIsNotBuiltAndTheRunContinues;
begin
  FRefuse := 'Debugger läuft';
  Assert.IsTrue(FRun.Start(False));
  Answer(0, True, nil);
  // Debug|Win64 wird abgelehnt: sofort weiter mit Release|Win32.
  Assert.AreEqual(2, Integer(FStarted.Count));
  Answer(1, True, nil);
  Answer(2, True, nil);
  Assert.AreEqual(1, FFinished);
  Assert.AreEqual(Ord(TAtlasMatrixState.NotBuilt), Ord(FFinishedRows[1].State));
  Assert.AreEqual('Debugger läuft', FFinishedRows[1].Reason);
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(FFinishedRows[3].State));
end;

procedure TAtlasMatrixRunTests.ErrorAnswerMarksTheRowNotBuilt;
var
  mReport: TAtlasBuildReport;
begin
  FSetting := 'Debug|Win32,Debug|Win64';
  Assert.IsTrue(FRun.Start(False));
  mReport := Default(TAtlasBuildReport);
  FWaiting[0](mReport, 'Compiler nicht erreichbar');
  Answer(1, True, nil);
  Assert.AreEqual(Ord(TAtlasMatrixState.NotBuilt), Ord(FFinishedRows[0].State));
  Assert.AreEqual('Compiler nicht erreichbar', FFinishedRows[0].Reason);
end;

procedure TAtlasMatrixRunTests.CancelStopsAfterTheRunningBuild;
begin
  Assert.IsTrue(FRun.Start(False));
  Answer(0, True, nil);
  FRun.Cancel;
  Assert.AreEqual(2, Integer(FStarted.Count), 'der laufende Build wird nicht angehalten');
  Answer(1, False, nil);
  Assert.AreEqual(2, Integer(FStarted.Count), 'kein dritter Build');
  Assert.AreEqual(1, FFinished);
  Assert.IsTrue(FFinishedCancelled);
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(FFinishedRows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Failed), Ord(FFinishedRows[1].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Cancelled), Ord(FFinishedRows[2].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Cancelled), Ord(FFinishedRows[3].State));
  Assert.IsFalse(FRun.Running);
end;

procedure TAtlasMatrixRunTests.CancelWithoutRunDoesNothing;
begin
  FRun.Cancel;
  Assert.AreEqual(0, Integer(FMessages.Count));
  Assert.AreEqual(0, FFinished);
end;

procedure TAtlasMatrixRunTests.FailureOnlyUnderWin64IsMarked;
begin
  FSetting := 'Debug|Win32,Debug|Win64';
  Assert.IsTrue(FRun.Start(False));
  Answer(0, True, TArray<TAtlasCompilerMessage>.Create(Warning('W1036', 30)));
  Answer(1, False, TArray<TAtlasCompilerMessage>.Create(Warning('W1036', 30), Error('E2010', 12)));
  Assert.AreEqual(0, FFinishedRows[0].OnlyHereCount);
  Assert.AreEqual(1, FFinishedRows[1].OnlyHereCount);
  Assert.IsTrue(FFinishedRows[1].OnlyHere[1]);
  Assert.AreEqual(1, FFinishedRows[1].Errors);
  Assert.AreEqual(1, FFinishedRows[1].Warnings);
end;

procedure TAtlasMatrixRunTests.SecondStartWhileRunningIsRefused;
begin
  Assert.IsTrue(FRun.Start(False));
  Assert.IsFalse(FRun.Start(False));
  Assert.AreEqual(1, Integer(FStarted.Count));
end;

procedure TAtlasMatrixRunTests.LateAnswerAfterFreeingIsIgnored;
begin
  Assert.IsTrue(FRun.Start(False));
  FRun := nil;
  Answer(0, True, nil);
  Assert.AreEqual(1, Integer(FStarted.Count), 'kein weiterer Build');
  Assert.AreEqual(0, FFinished);
end;

procedure TAtlasMatrixRunTests.ProgressCountsDoneAndIsClearedAtTheEnd;
begin
  FSetting := 'Debug|Win32,Release|Win32';
  Assert.IsTrue(FRun.Start(False));
  Answer(0, True, nil);
  Answer(1, True, nil);
  Assert.AreEqual('0/2 Debug|Win32', FProgress[0]);
  Assert.AreEqual('1/2 Release|Win32', FProgress[1]);
  Assert.AreEqual('0/0 ', FProgress[FProgress.Count - 1], 'Anzeige weg');
end;

procedure TAtlasMatrixRunTests.RunCanBeRepeated;
begin
  FSetting := 'Debug|Win32';
  Assert.IsTrue(FRun.Start(False));
  Answer(0, True, nil);
  Assert.IsTrue(FRun.Start(False));
  Answer(1, False, nil);
  Assert.AreEqual(2, FFinished);
  Assert.AreEqual(Ord(TAtlasMatrixState.Failed), Ord(FFinishedRows[0].State));
  Assert.IsFalse(FFinishedCancelled);
end;

procedure TAtlasMatrixRunTests.SummaryNamesTheResult;
begin
  FSetting := 'Debug|Win32,Debug|Win64';
  Assert.IsTrue(FRun.Start(False));
  Answer(0, True, nil);
  Answer(1, False, nil);
  Assert.IsTrue(FMessages[FMessages.Count - 1].Contains('1'), FMessages[FMessages.Count - 1]);
  Assert.IsTrue(FMessages[FMessages.Count - 1].Contains('App'), FMessages[FMessages.Count - 1]);
end;

procedure TAtlasMatrixRunTests.GroupBuildsEveryCombinationOfEveryProject;
begin
  FGroup := TArray<string>.Create('C:\P\A.dproj', 'C:\P\B.dproj');
  FSetting := 'Debug|Win32, Release|Win64';
  Assert.IsTrue(FRun.Start(True));
  Answer(0, True, nil);
  Answer(1, True, nil);
  Answer(2, True, nil);
  Answer(3, True, nil);
  Assert.AreEqual('Debug|Win32,Release|Win64,Debug|Win32,Release|Win64', string.Join(',', FStarted.ToArray));
  Assert.AreEqual('C:\P\A.dproj,C:\P\A.dproj,C:\P\B.dproj,C:\P\B.dproj', string.Join(',', FProjects.ToArray));
  Assert.AreEqual(4, Integer(Length(FFinishedRows)));
  Assert.AreEqual('B: Debug|Win32', TAtlasBuildMatrix.Caption(FFinishedRows[2].Combo));
  Assert.IsTrue(FMessages[0].Contains('Suite'), 'Name der Gruppe in der Meldung');
end;

procedure TAtlasMatrixRunTests.GroupWithoutProjectsIsRefused;
begin
  FGroup := nil;
  Assert.IsFalse(FRun.Start(True));
  Assert.AreEqual(0, Integer(FStarted.Count));
  Assert.AreEqual(1, Integer(FMessages.Count));
end;

procedure TAtlasMatrixRunTests.GroupMessagesAreOnlyHereWithinTheirProject;
var
  mWarning: TArray<TAtlasCompilerMessage>;
begin
  FGroup := TArray<string>.Create('C:\P\A.dproj', 'C:\P\B.dproj');
  FSetting := 'Debug|Win32, Debug|Win64';
  mWarning := TArray<TAtlasCompilerMessage>.Create(Warning('W1', 5));
  Assert.IsTrue(FRun.Start(True));
  Answer(0, True, mWarning);
  Answer(1, True, nil);
  Answer(2, True, mWarning);
  Answer(3, True, mWarning);
  Assert.AreEqual(1, FFinishedRows[0].OnlyHereCount, 'in A nur unter Win32');
  Assert.AreEqual(0, FFinishedRows[2].OnlyHereCount, 'in B unter beiden');
  Assert.AreEqual(0, FFinishedRows[3].OnlyHereCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMatrixRunTests);

end.
