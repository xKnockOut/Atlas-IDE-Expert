unit Atlas.IDE.Build.Tasks.Internals.TrustQueue.Tests;

// Gesammelte Fragen nach der Zustimmung vor dem Build (F-26): alle Fragen nacheinander, auch die, die während einer
// Frage dazukommen, danach die Neubauten nacheinander.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Runner,
  Atlas.IDE.Build.Tasks.Contract.Trust,
  Atlas.IDE.Build.Tasks.Internals.TrustQueue;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskTrustQueueTests = class
  private
    FTrust: IAtlasTaskTrust;
    FQueue: IAtlasTaskTrustQueue;
    FAlive: Boolean;
    /// <summary>Fragen und Neubauten in ihrer Reihenfolge, z. B. „?A !A “.</summary>
    FLog: string;
    /// <summary>Läuft während der Frage nach der Aufgabe A (die Nachrichtenschleife des Dialogs).</summary>
    FWhileAsking: TProc;
    FDone: TProc;
    FRefuse: Boolean;
    function Rebuild: TAtlasTasksRebuildFunc;
    procedure Add(const AName: string);
    procedure Pump;
    procedure EndBuild;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AsksAllThenBuildsOneAfterTheOther;
    [Test]
    procedure ProjectAddedDuringAQuestionWaits;
    [Test]
    procedure RefusedBuildDoesNotBlockTheNext;
    [Test]
    procedure NothingAfterTheRunnerIsGone;
  end;

implementation

uses
  Atlas.IDE.Build.Tasks.Internals.TrustStore,
  Atlas.IDE.Build.Tasks.Providers.Trust,
  System.Classes;

procedure TAtlasTaskTrustQueueTests.Setup;
begin
  FLog := '';
  FAlive := True;
  FRefuse := False;
  FTrust := TAtlasTaskTrust.Create(TAtlasTaskTrustMemoryStore.Create,
    function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): TAtlasTaskTrustAnswer
    begin
      FLog := FLog + '?' + ATask.Name + ' ';
      if (ATask.Name = 'A') and Assigned(FWhileAsking) then
      begin
        FWhileAsking();
      end;
      Result := TAtlasTaskTrustAnswer.NotNow;
    end);
  FQueue := TAtlasTaskTrustQueue.Create(FTrust,
    procedure(const AText: string; AShow: Boolean)
    begin
      if AShow then
      begin
        FLog := FLog + 'Grund ';
      end;
    end,
    function: Boolean
    begin
      Result := FAlive;
    end);
end;

procedure TAtlasTaskTrustQueueTests.TearDown;
begin
  FAlive := False;
  Pump;
  FQueue := nil;
  FDone := nil;
  FWhileAsking := nil;
  FTrust := nil;
  FLog := '';
end;

function TAtlasTaskTrustQueueTests.Rebuild: TAtlasTasksRebuildFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject; const ADone: TProc; out AReason: string): Boolean
    begin
      AReason := '';
      FLog := FLog + '!' + ChangeFileExt(ExtractFileName(AProject.FileName), '') + ' ';
      Result := not FRefuse;
      if Result then
      begin
        FDone := ADone;
      end;
    end;
end;

procedure TAtlasTaskTrustQueueTests.Add(const AName: string);
var
  mProject: TAtlasCompileProject;
  mTask: TAtlasTaskDefinition;
begin
  mProject := Default(TAtlasCompileProject);
  mProject.FileName := 'C:\P\' + AName + '.dproj';
  mTask := Default(TAtlasTaskDefinition);
  mTask.Name := AName;
  mTask.Command := 'lint.exe';
  FQueue.Add(mProject, [mTask], Rebuild());
end;

procedure TAtlasTaskTrustQueueTests.Pump;
var
  mStep: Integer;
begin
  for mStep := 1 to 5 do
  begin
    CheckSynchronize(5);
  end;
end;

procedure TAtlasTaskTrustQueueTests.EndBuild;
var
  mDone: TProc;
begin
  mDone := FDone;
  FDone := nil;
  Assert.IsTrue(Assigned(mDone), 'es läuft ein Build');
  mDone();
  Pump;
end;

procedure TAtlasTaskTrustQueueTests.AsksAllThenBuildsOneAfterTheOther;
begin
  Add('A');
  Add('B');
  Assert.AreEqual('', FLog, 'keine Frage im Compile-Ereignis');
  Pump;
  Assert.AreEqual('?A ?B !A ', FLog);
  EndBuild;
  Assert.AreEqual('?A ?B !A !B ', FLog);
  EndBuild;
  Assert.AreEqual('?A ?B !A !B ', FLog);
end;

procedure TAtlasTaskTrustQueueTests.ProjectAddedDuringAQuestionWaits;
begin
  FWhileAsking :=
    procedure
    begin
      Add('B');
      Pump;
      FLog := FLog + 'Antwort ';
    end;
  Add('A');
  Pump;
  Assert.AreEqual('?A Antwort ?B !A ', FLog);
  EndBuild;
  Assert.AreEqual('?A Antwort ?B !A !B ', FLog);
end;

procedure TAtlasTaskTrustQueueTests.RefusedBuildDoesNotBlockTheNext;
begin
  FRefuse := True;
  Add('A');
  Add('B');
  Pump;
  Assert.AreEqual('?A ?B !A Grund !B Grund ', FLog);
end;

procedure TAtlasTaskTrustQueueTests.NothingAfterTheRunnerIsGone;
begin
  Add('A');
  FAlive := False;
  Pump;
  Assert.AreEqual('', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskTrustQueueTests);

end.
