unit Atlas.IDE.Build.Tasks.SaveTrigger.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.SaveTrigger;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSaveTriggerTests = class
  private
    FTrigger: TAtlasTaskSaveTrigger;
    FTasks: TAtlasTaskDefinitions;
    function Task(const AName: string; ARunOn: TAtlasTaskRunOn; const AFiles: string = '';
      AOrigin: TAtlasTaskOrigin = TAtlasTaskOrigin.Project): TAtlasTaskDefinition;
    procedure SaveFile(const AFileName: string; ANowMs: UInt64);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NothingSavedNothingPending;
    [Test]
    procedure ManualTaskIsNeverPending;
    [Test]
    procedure SaveTaskMatchingDefaultsIsPending;
    [Test]
    procedure ProjectFileDoesNotTrigger;
    [Test]
    procedure FileOutsideProjectFolderDoesNotTrigger;
    [Test]
    procedure TaskMasksLimitTheFiles;
    [Test]
    procedure WaitsForDebounce;
    [Test]
    procedure EveryFurtherSaveDelaysTheStart;
    [Test]
    procedure SaveAllStartsEachTaskOnce;
    [Test]
    procedure FilesAreCollectedInSaveOrder;
    [Test]
    procedure SameFileTwiceStaysOnce;
    [Test]
    procedure BlockedKeepsPendingAndRunsOnceAfterwards;
    [Test]
    procedure TakeEmptiesPending;
    [Test]
    procedure SameTaskInOtherProjectIsOwnStart;
    [Test]
    procedure ClearDiscardsEverything;
    [Test]
    procedure ClockGoingBackwardsWaits;
    [Test]
    procedure GroupTaskUsesFolderOfGroup;
    [Test]
    procedure GroupTaskWithoutGroupUsesProjectFolder;
    [Test]
    procedure ProjectTaskUsesFolderOfProject;
    [Test]
    procedure GlobalTaskUsesFolderOfProject;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSaveRunsTests = class
  private
    FRuns: TAtlasTaskSaveRuns;
    FTasks: TAtlasTaskDefinitions;
    FEnabled: Boolean;
    FBlocked: Boolean;
    FClockMs: UInt64;
    FStarted: TArray<string>;
    FSaid: TArray<string>;
    /// <summary>Grund, mit dem Run scheitert; '' = Run gelingt.</summary>
    FRefusal: string;
    function Host: TAtlasTaskSaveHost;
    procedure Save(const AFileName: string; ANowMs: UInt64);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SaveStartsTaskAfterDebounce;
    [Test]
    procedure ManualTaskNeverStarts;
    [Test]
    procedure SwitchOffIgnoresSavesAndDiscardsPending;
    [Test]
    procedure BlockedKeepsPendingAndRunsOnce;
    [Test]
    procedure SaveAllStartsEachTaskOnce;
    [Test]
    procedure RefusedTaskIsSaidQuietly;
    [Test]
    procedure DiscardDropsPending;
    [Test]
    procedure WithoutHostFunctionsNothingHappens;
  end;

implementation

uses
  System.SysUtils;

const
  cProject = 'C:\Work\App\App.dproj';
  cGroup = 'C:\Work\All.groupproj';
  cUnit = 'C:\Work\App\Main.pas';

{ TAtlasTaskSaveTriggerTests }

procedure TAtlasTaskSaveTriggerTests.SetUp;
begin
  FTrigger := TAtlasTaskSaveTrigger.Create;
  FTasks := nil;
end;

procedure TAtlasTaskSaveTriggerTests.TearDown;
begin
  FTrigger.Free;
  FTasks := nil;
end;

function TAtlasTaskSaveTriggerTests.Task(const AName: string; ARunOn: TAtlasTaskRunOn; const AFiles: string;
  AOrigin: TAtlasTaskOrigin): TAtlasTaskDefinition;
begin
  Result := Default(TAtlasTaskDefinition);
  Result.Name := AName;
  Result.RunOn := ARunOn;
  Result.Origin := AOrigin;
  if AFiles <> '' then
  begin
    Result.Files := TArray<string>.Create(AFiles);
  end;
  FTasks := FTasks + [Result];
end;

procedure TAtlasTaskSaveTriggerTests.SaveFile(const AFileName: string; ANowMs: UInt64);
begin
  FTrigger.Saved(AFileName, cProject, '', FTasks, ANowMs);
end;

procedure TAtlasTaskSaveTriggerTests.NothingSavedNothingPending;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  Assert.IsFalse(FTrigger.Pending);
  Assert.AreEqual(0, Integer(Length(FTrigger.Take(10000, False))));
end;

procedure TAtlasTaskSaveTriggerTests.ManualTaskIsNeverPending;
begin
  Task('Lint', TAtlasTaskRunOn.Manual);
  SaveFile(cUnit, 1000);
  Assert.IsFalse(FTrigger.Pending);
end;

procedure TAtlasTaskSaveTriggerTests.SaveTaskMatchingDefaultsIsPending;
var
  mStarts: TAtlasTaskSaveStarts;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile(cUnit, 1000);
  Assert.IsTrue(FTrigger.Pending);
  mStarts := FTrigger.Take(1000 + TAtlasTaskSaveTrigger.cDebounceMs, False);
  Assert.AreEqual(1, Integer(Length(mStarts)));
  Assert.AreEqual('Lint', mStarts[0].Name);
  Assert.AreEqual(cProject, mStarts[0].Project);
  Assert.AreEqual(1, Integer(Length(mStarts[0].Files)));
  Assert.AreEqual(cUnit, mStarts[0].Files[0]);
end;

procedure TAtlasTaskSaveTriggerTests.ProjectFileDoesNotTrigger;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile('C:\Work\App\App.dproj', 1000);
  Assert.IsFalse(FTrigger.Pending);
end;

procedure TAtlasTaskSaveTriggerTests.FileOutsideProjectFolderDoesNotTrigger;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile('C:\Other\Main.pas', 1000);
  Assert.IsFalse(FTrigger.Pending);
end;

procedure TAtlasTaskSaveTriggerTests.TaskMasksLimitTheFiles;
var
  mStarts: TAtlasTaskSaveStarts;
begin
  Task('Docs', TAtlasTaskRunOn.Save, 'Docs/**');
  SaveFile(cUnit, 1000);
  Assert.IsFalse(FTrigger.Pending);
  SaveFile('C:\Work\App\Docs\Readme.md', 1100);
  mStarts := FTrigger.Take(5000, False);
  Assert.AreEqual(1, Integer(Length(mStarts)));
  Assert.AreEqual('Docs', mStarts[0].Name);
end;

procedure TAtlasTaskSaveTriggerTests.WaitsForDebounce;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile(cUnit, 1000);
  Assert.AreEqual(0, Integer(Length(FTrigger.Take(1000, False))));
  Assert.AreEqual(0, Integer(Length(FTrigger.Take(1000 + TAtlasTaskSaveTrigger.cDebounceMs - 1, False))));
  Assert.IsTrue(FTrigger.Pending);
  Assert.AreEqual(1, Integer(Length(FTrigger.Take(1000 + TAtlasTaskSaveTrigger.cDebounceMs, False))));
end;

procedure TAtlasTaskSaveTriggerTests.EveryFurtherSaveDelaysTheStart;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile(cUnit, 1000);
  SaveFile('C:\Work\App\Other.pas', 2500);
  Assert.AreEqual(0, Integer(Length(FTrigger.Take(1000 + TAtlasTaskSaveTrigger.cDebounceMs, False))));
  Assert.AreEqual(1, Integer(Length(FTrigger.Take(2500 + TAtlasTaskSaveTrigger.cDebounceMs, False))));
end;

procedure TAtlasTaskSaveTriggerTests.SaveAllStartsEachTaskOnce;
var
  mStarts: TAtlasTaskSaveStarts;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  Task('Format', TAtlasTaskRunOn.Save);
  SaveFile('C:\Work\App\A.pas', 1000);
  SaveFile('C:\Work\App\B.pas', 1010);
  SaveFile('C:\Work\App\C.pas', 1020);
  mStarts := FTrigger.Take(5000, False);
  Assert.AreEqual(2, Integer(Length(mStarts)));
  Assert.AreEqual('Lint', mStarts[0].Name);
  Assert.AreEqual('Format', mStarts[1].Name);
end;

procedure TAtlasTaskSaveTriggerTests.FilesAreCollectedInSaveOrder;
var
  mStarts: TAtlasTaskSaveStarts;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile('C:\Work\App\B.pas', 1000);
  SaveFile('C:\Work\App\A.pas', 1010);
  mStarts := FTrigger.Take(5000, False);
  Assert.AreEqual(2, Integer(Length(mStarts[0].Files)));
  Assert.AreEqual('C:\Work\App\B.pas', mStarts[0].Files[0]);
  Assert.AreEqual('C:\Work\App\A.pas', mStarts[0].Files[1]);
end;

procedure TAtlasTaskSaveTriggerTests.SameFileTwiceStaysOnce;
var
  mStarts: TAtlasTaskSaveStarts;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile('C:\Work\App\A.pas', 1000);
  SaveFile('c:\work\app\a.pas', 1010);
  mStarts := FTrigger.Take(5000, False);
  Assert.AreEqual(1, Integer(Length(mStarts[0].Files)));
end;

procedure TAtlasTaskSaveTriggerTests.BlockedKeepsPendingAndRunsOnceAfterwards;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile(cUnit, 1000);
  Assert.AreEqual(0, Integer(Length(FTrigger.Take(60000, True))));
  Assert.IsTrue(FTrigger.Pending);
  Assert.AreEqual(1, Integer(Length(FTrigger.Take(60500, False))));
  Assert.AreEqual(0, Integer(Length(FTrigger.Take(61000, False))));
end;

procedure TAtlasTaskSaveTriggerTests.TakeEmptiesPending;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile(cUnit, 1000);
  FTrigger.Take(5000, False);
  Assert.IsFalse(FTrigger.Pending);
end;

procedure TAtlasTaskSaveTriggerTests.SameTaskInOtherProjectIsOwnStart;
var
  mStarts: TAtlasTaskSaveStarts;
begin
  Task('Lint', TAtlasTaskRunOn.Save, '**/*.pas');
  FTrigger.Saved('C:\Work\App\A.pas', cProject, '', FTasks, 1000);
  FTrigger.Saved('C:\Work\Lib\B.pas', 'C:\Work\Lib\Lib.dproj', '', FTasks, 1010);
  mStarts := FTrigger.Take(5000, False);
  Assert.AreEqual(2, Integer(Length(mStarts)));
  Assert.AreEqual(cProject, mStarts[0].Project);
  Assert.AreEqual('C:\Work\Lib\Lib.dproj', mStarts[1].Project);
end;

procedure TAtlasTaskSaveTriggerTests.ClearDiscardsEverything;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile(cUnit, 1000);
  FTrigger.Clear;
  Assert.IsFalse(FTrigger.Pending);
  Assert.AreEqual(0, Integer(Length(FTrigger.Take(60000, False))));
end;

procedure TAtlasTaskSaveTriggerTests.ClockGoingBackwardsWaits;
begin
  Task('Lint', TAtlasTaskRunOn.Save);
  SaveFile(cUnit, 100000);
  Assert.AreEqual(0, Integer(Length(FTrigger.Take(50, False))));
  Assert.IsTrue(FTrigger.Pending);
end;

procedure TAtlasTaskSaveTriggerTests.GroupTaskUsesFolderOfGroup;
var
  mStarts: TAtlasTaskSaveStarts;
begin
  Task('All', TAtlasTaskRunOn.Save, 'Lib/**', TAtlasTaskOrigin.Group);
  FTrigger.Saved('C:\Work\Lib\B.pas', cProject, cGroup, FTasks, 1000);
  mStarts := FTrigger.Take(5000, False);
  Assert.AreEqual(1, Integer(Length(mStarts)));
  Assert.AreEqual('All', mStarts[0].Name);
end;

procedure TAtlasTaskSaveTriggerTests.GroupTaskWithoutGroupUsesProjectFolder;
begin
  Task('All', TAtlasTaskRunOn.Save, 'Lib/**', TAtlasTaskOrigin.Group);
  FTrigger.Saved('C:\Work\Lib\B.pas', cProject, '', FTasks, 1000);
  Assert.IsFalse(FTrigger.Pending);
end;

procedure TAtlasTaskSaveTriggerTests.ProjectTaskUsesFolderOfProject;
begin
  Task('Lint', TAtlasTaskRunOn.Save, 'Lib/**');
  FTrigger.Saved('C:\Work\Lib\B.pas', cProject, cGroup, FTasks, 1000);
  Assert.IsFalse(FTrigger.Pending);
end;

procedure TAtlasTaskSaveTriggerTests.GlobalTaskUsesFolderOfProject;
begin
  Task('Lint', TAtlasTaskRunOn.Save, '', TAtlasTaskOrigin.Global);
  FTrigger.Saved('C:\Work\App\B.pas', cProject, cGroup, FTasks, 1000);
  Assert.IsTrue(FTrigger.Pending);
end;

{ TAtlasTaskSaveRunsTests }

procedure TAtlasTaskSaveRunsTests.SetUp;
begin
  FEnabled := True;
  FBlocked := False;
  FClockMs := 1000;
  FStarted := nil;
  FSaid := nil;
  FRefusal := '';
  FTasks := nil;
  FRuns := TAtlasTaskSaveRuns.Create(Host);
end;

procedure TAtlasTaskSaveRunsTests.TearDown;
begin
  FRuns.Free;
  FRefusal := '';
  FTasks := nil;
  FStarted := nil;
  FSaid := nil;
end;

function TAtlasTaskSaveRunsTests.Host: TAtlasTaskSaveHost;
begin
  Result := Default(TAtlasTaskSaveHost);
  Result.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  Result.Blocked :=
    function: Boolean
    begin
      Result := FBlocked;
    end;
  Result.Clock :=
    function: UInt64
    begin
      Result := FClockMs;
    end;
  Result.Tasks :=
    function(out AProject, AGroup: string): TAtlasTaskDefinitions
    begin
      AProject := cProject;
      AGroup := '';
      Result := FTasks;
    end;
  Result.Run :=
    function(const AStart: TAtlasTaskSaveStart; out AReason: string): Boolean
    begin
      AReason := FRefusal;
      Result := FRefusal = '';
      FStarted := FStarted + [AStart.Name + ':' + IntToStr(Length(AStart.Files))];
    end;
  Result.Say :=
    procedure(AText: string)
    begin
      FSaid := FSaid + [AText];
    end;
end;

procedure TAtlasTaskSaveRunsTests.Save(const AFileName: string; ANowMs: UInt64);
begin
  FClockMs := ANowMs;
  FRuns.FileSaved(AFileName);
end;

procedure TAtlasTaskSaveRunsTests.SaveStartsTaskAfterDebounce;
var
  mTask: TAtlasTaskDefinition;
begin
  mTask := Default(TAtlasTaskDefinition);
  mTask.Name := 'Lint';
  mTask.RunOn := TAtlasTaskRunOn.Save;
  FTasks := TArray<TAtlasTaskDefinition>.Create(mTask);
  Save(cUnit, 1000);
  FRuns.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)), 'noch entprellt');
  Assert.IsTrue(FRuns.Pending);
  FClockMs := 1000 + TAtlasTaskSaveTrigger.cDebounceMs;
  FRuns.Poll;
  Assert.AreEqual(1, Integer(Length(FStarted)));
  Assert.AreEqual('Lint:1', FStarted[0]);
  FRuns.Poll;
  Assert.AreEqual(1, Integer(Length(FStarted)), 'nur einmal');
  Assert.IsFalse(FRuns.Pending);
end;

procedure TAtlasTaskSaveRunsTests.ManualTaskNeverStarts;
var
  mTask: TAtlasTaskDefinition;
begin
  mTask := Default(TAtlasTaskDefinition);
  mTask.Name := 'Lint';
  FTasks := TArray<TAtlasTaskDefinition>.Create(mTask);
  Save(cUnit, 1000);
  FClockMs := 60000;
  FRuns.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)));
  Assert.IsFalse(FRuns.Pending);
end;

procedure TAtlasTaskSaveRunsTests.SwitchOffIgnoresSavesAndDiscardsPending;
var
  mTask: TAtlasTaskDefinition;
begin
  mTask := Default(TAtlasTaskDefinition);
  mTask.Name := 'Lint';
  mTask.RunOn := TAtlasTaskRunOn.Save;
  FTasks := TArray<TAtlasTaskDefinition>.Create(mTask);
  FEnabled := False;
  Save(cUnit, 1000);
  Assert.IsFalse(FRuns.Pending, 'ausgeschaltet merkt nichts vor');
  FEnabled := True;
  Save(cUnit, 2000);
  Assert.IsTrue(FRuns.Pending);
  FEnabled := False;
  FClockMs := 60000;
  FRuns.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)));
  Assert.IsFalse(FRuns.Pending, 'Schalter aus verwirft das Vorgemerkte');
  FEnabled := True;
  FRuns.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)), 'und es kommt nicht zurück');
end;

procedure TAtlasTaskSaveRunsTests.BlockedKeepsPendingAndRunsOnce;
var
  mTask: TAtlasTaskDefinition;
begin
  mTask := Default(TAtlasTaskDefinition);
  mTask.Name := 'Lint';
  mTask.RunOn := TAtlasTaskRunOn.Save;
  FTasks := TArray<TAtlasTaskDefinition>.Create(mTask);
  Save(cUnit, 1000);
  FBlocked := True;
  FClockMs := 60000;
  FRuns.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)), 'während Build oder Debugger nichts');
  Assert.IsTrue(FRuns.Pending);
  FBlocked := False;
  FRuns.Poll;
  Assert.AreEqual(1, Integer(Length(FStarted)), 'danach läuft das Vorgemerkte');
  FRuns.Poll;
  Assert.AreEqual(1, Integer(Length(FStarted)), 'und nur einmal');
end;

procedure TAtlasTaskSaveRunsTests.SaveAllStartsEachTaskOnce;
var
  mTask: TAtlasTaskDefinition;
begin
  mTask := Default(TAtlasTaskDefinition);
  mTask.RunOn := TAtlasTaskRunOn.Save;
  mTask.Name := 'Lint';
  FTasks := TArray<TAtlasTaskDefinition>.Create(mTask);
  mTask.Name := 'Format';
  FTasks := FTasks + [mTask];
  Save('C:\Work\App\A.pas', 1000);
  Save('C:\Work\App\B.pas', 1010);
  Save('C:\Work\App\C.pas', 1020);
  FClockMs := 5000;
  FRuns.Poll;
  Assert.AreEqual(2, Integer(Length(FStarted)));
  Assert.AreEqual('Lint:3', FStarted[0], 'alle drei Dateien in einem Start');
  Assert.AreEqual('Format:3', FStarted[1]);
end;

procedure TAtlasTaskSaveRunsTests.RefusedTaskIsSaidQuietly;
var
  mTask: TAtlasTaskDefinition;
begin
  mTask := Default(TAtlasTaskDefinition);
  mTask.Name := 'Lint';
  mTask.RunOn := TAtlasTaskRunOn.Save;
  FTasks := TArray<TAtlasTaskDefinition>.Create(mTask);
  FRefusal := 'Lint fehlt';
  Save(cUnit, 1000);
  FClockMs := 5000;
  FRuns.Poll;
  Assert.AreEqual(1, Integer(Length(FSaid)));
  Assert.AreEqual('Lint fehlt', FSaid[0]);
  FRuns.Poll;
  Assert.AreEqual(1, Integer(Length(FSaid)), 'nicht bei jedem Takt wieder');
end;

procedure TAtlasTaskSaveRunsTests.DiscardDropsPending;
var
  mTask: TAtlasTaskDefinition;
begin
  mTask := Default(TAtlasTaskDefinition);
  mTask.Name := 'Lint';
  mTask.RunOn := TAtlasTaskRunOn.Save;
  FTasks := TArray<TAtlasTaskDefinition>.Create(mTask);
  Save(cUnit, 1000);
  FRuns.Discard;
  Assert.IsFalse(FRuns.Pending);
  FClockMs := 60000;
  FRuns.Poll;
  Assert.AreEqual(0, Integer(Length(FStarted)));
end;

procedure TAtlasTaskSaveRunsTests.WithoutHostFunctionsNothingHappens;
var
  mRuns: TAtlasTaskSaveRuns;
begin
  mRuns := TAtlasTaskSaveRuns.Create(Default(TAtlasTaskSaveHost));
  try
    mRuns.FileSaved(cUnit);
    mRuns.Poll;
    Assert.IsFalse(mRuns.Pending);
  finally
    mRuns.Free;
  end;
end;

end.
