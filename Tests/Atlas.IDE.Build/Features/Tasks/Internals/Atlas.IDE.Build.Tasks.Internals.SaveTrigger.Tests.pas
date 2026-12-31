unit Atlas.IDE.Build.Tasks.Internals.SaveTrigger.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Saves,
  Atlas.IDE.Build.Tasks.Internals.SaveTrigger;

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

end.
