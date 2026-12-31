unit Atlas.IDE.Build.Tasks.Providers.SaveRuns.Tests;

// Tests für die Aufgaben nach dem Speichern (#2299) im Zusammenspiel: Entprellen, Schalter, Sperre während eines
// Builds, „Alle speichern“ und Gründe für „nicht gestartet“; IDE und Läufer sind Fälschungen im Host-Record.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Saves,
  Atlas.IDE.Build.Tasks.Providers.SaveRuns;

type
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
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Internals.SaveTrigger;

const
  cProject = 'C:\Work\App\App.dproj';
  cUnit = 'C:\Work\App\Main.pas';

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
