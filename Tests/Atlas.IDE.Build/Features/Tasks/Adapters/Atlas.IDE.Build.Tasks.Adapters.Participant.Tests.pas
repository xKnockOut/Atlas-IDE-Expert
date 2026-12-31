unit Atlas.IDE.Build.Tasks.Adapters.Participant.Tests;

// Tests für den Teilnehmer der Projektaufgaben an den Compile-Ereignissen (#900, #2302): Er fragt den Läufer vor dem
// Compile, meldet dessen Schritt einmal und tut ohne Läufer nichts.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Build.Tasks.Contract.Runner;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskParticipantTests = class
  private
    FRunner: IAtlasTaskRunner;
    FParticipant: IAtlasCompileParticipant;
    FCalls: TArray<string>;
    FStepId: string;
    function Compile: TAtlasCompileProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutRunnerDoesNothing;
    /// <summary>Der Läufer entscheidet; sein Schritt kommt genau einmal.</summary>
    [Test]
    procedure AsksRunnerAndReportsStepOnce;
    /// <summary>Hat ein anderer Teilnehmer den Compile abgebrochen, fragt er ohne Entscheidung nach dem
    /// Schritt.</summary>
    [Test]
    procedure CompileThatNeverRanAsksWithoutDeciding;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Adapters.Participant;

type
  /// <summary>Läufer, der mitschreibt und den Compile mit einem Schritt abbricht.</summary>
  TRunnerFake = class(TInterfacedObject, IAtlasTaskRunner)
  private
    FTest: TAtlasTaskParticipantTests;
  public
    constructor Create(ATest: TAtlasTaskParticipantTests);
    procedure Tick;
    function Definitions: TAtlasTaskDefinitions;
    function TaskNamesOf(const AProject: string): TArray<string>;
    procedure Choose;
    function RunInProject(const AProject, AName, ATrigger: string; out AReason: string;
      AKind: TAtlasTaskTrustKind): Boolean;
    procedure RunChecks;
    procedure RepeatLast;
    procedure CancelAll;
    procedure ToggleOutput;
    procedure ChooseFindings;
    function MenuItems: TArray<TAtlasTaskMenuItem>;
    procedure RunFromMenu(const AName: string);
    function BeforeCompile(const AProject: TAtlasCompileProject; ADecide: Boolean; out AReason: string;
      out AStep: TAtlasBuildStep): Boolean;
    procedure ApplySettings;
  end;

{ TRunnerFake }

constructor TRunnerFake.Create(ATest: TAtlasTaskParticipantTests);
begin
  inherited Create;
  FTest := ATest;
end;

procedure TRunnerFake.Tick;
begin
end;

function TRunnerFake.Definitions: TAtlasTaskDefinitions;
begin
  Result := nil;
end;

function TRunnerFake.TaskNamesOf(const AProject: string): TArray<string>;
begin
  Result := nil;
end;

procedure TRunnerFake.Choose;
begin
end;

function TRunnerFake.RunInProject(const AProject, AName, ATrigger: string; out AReason: string;
  AKind: TAtlasTaskTrustKind): Boolean;
begin
  AReason := '';
  Result := False;
end;

procedure TRunnerFake.RunChecks;
begin
end;

procedure TRunnerFake.RepeatLast;
begin
end;

procedure TRunnerFake.CancelAll;
begin
end;

procedure TRunnerFake.ToggleOutput;
begin
end;

procedure TRunnerFake.ChooseFindings;
begin
end;

function TRunnerFake.MenuItems: TArray<TAtlasTaskMenuItem>;
begin
  Result := nil;
end;

procedure TRunnerFake.RunFromMenu(const AName: string);
begin
end;

function TRunnerFake.BeforeCompile(const AProject: TAtlasCompileProject; ADecide: Boolean; out AReason: string;
  out AStep: TAtlasBuildStep): Boolean;
begin
  FTest.FCalls := FTest.FCalls + [ExtractFileName(AProject.FileName) + ':' + BoolToStr(ADecide, True)];
  AReason := 'Lint läuft';
  AStep := Default(TAtlasBuildStep);
  AStep.Id := FTest.FStepId;
  Result := ADecide;
end;

procedure TRunnerFake.ApplySettings;
begin
end;

{ TAtlasTaskParticipantTests }

procedure TAtlasTaskParticipantTests.Setup;
begin
  FCalls := nil;
  FStepId := 'tasks';
  FRunner := TRunnerFake.Create(Self);
  FParticipant := TAtlasTaskParticipant.Create(
    function: IAtlasTaskRunner
    begin
      Result := FRunner;
    end);
end;

procedure TAtlasTaskParticipantTests.TearDown;
begin
  FParticipant := nil;
  FRunner := nil;
  FCalls := nil;
  FStepId := '';
end;

function TAtlasTaskParticipantTests.Compile: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'App.dproj';
end;

procedure TAtlasTaskParticipantTests.WithoutRunnerDoesNothing;
var
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  FRunner := nil;
  Assert.IsFalse(FParticipant.CancelCompile(Compile, mReason));
  Assert.AreEqual('', mReason);
  Assert.IsFalse(FParticipant.StepReport(Compile, False, mStep));
end;

procedure TAtlasTaskParticipantTests.AsksRunnerAndReportsStepOnce;
var
  mReason: string;
  mStep: TAtlasBuildStep;
begin
  Assert.IsTrue(FParticipant.CancelCompile(Compile, mReason), 'bricht ab');
  Assert.AreEqual('Lint läuft', mReason);
  Assert.IsTrue(FParticipant.StepReport(Compile, True, mStep), 'Schritt gemeldet');
  Assert.AreEqual('tasks', mStep.Id);
  Assert.IsFalse(FParticipant.StepReport(Compile, True, mStep), 'nur einmal');
  Assert.AreEqual('App.dproj:True', string.Join(',', FCalls));
end;

procedure TAtlasTaskParticipantTests.CompileThatNeverRanAsksWithoutDeciding;
var
  mStep: TAtlasBuildStep;
begin
  Assert.IsTrue(FParticipant.StepReport(Compile, False, mStep));
  Assert.AreEqual('tasks', mStep.Id);
  Assert.AreEqual('App.dproj:False', string.Join(',', FCalls));
end;

end.
