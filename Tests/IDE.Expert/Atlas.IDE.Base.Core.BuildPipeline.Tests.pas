unit Atlas.IDE.Base.Core.BuildPipeline.Tests;

// Tests zu TAtlasBuildPipeline (#1455): Hörer der Compilermeldungen und
// Bewertung kommen und gehen mit dem Modul der Build-Pipeline; die Bewertung
// erreicht jeden Hörer, auch die von Base ohne Modul.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasBuildPipelineTests = class
  public
    [Test]
    procedure MessagesReachEveryListener;
    [Test]
    procedure EvaluateOnlyWhenTaken;
    [Test]
    procedure AnnounceReachesEveryListener;
    [Test]
    procedure FinishedReachesEveryListenerWithTheResult;
    [Test]
    procedure FinishedFailureStopsNoOtherListener;
    /// <summary>Ein Fehler in Meldungen, Bewertung oder Bekanntgabe steht im Ergebnis; die übrigen Beiträge laufen
    /// weiter, und ein späteres Modul kann die Bewertung noch übernehmen.</summary>
    [Test]
    procedure FailuresOfEveryStageAreReported;
    /// <summary>Die Aufrufe ohne Registry gehen an die Registry von Base.</summary>
    [Test]
    procedure OverloadsWithoutRegistryUseBase;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.BuildPipeline,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.Text.LogMarks;

type
  TFakeModule = class(TInterfacedObject, IAtlasModule)
  private
    FStopped: Boolean;
  public
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
  end;

  TFakePipeline = class(TInterfacedObject, IAtlasCompilerMessagesListener, IAtlasBuildEvaluator)
  private
    FTake: Boolean;
  public
    Read: Integer;
    Evaluated: Integer;
    constructor Create(ATake: Boolean);
    procedure MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject);
    function Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean): Boolean;
  end;

  TFakeFinishedListener = class(TInterfacedObject, IAtlasCompileFinishedListener)
  private
    FFail: Boolean;
  public
    Heard: Integer;
    LastSucceeded: Boolean;
    LastBackground: Boolean;
    constructor Create(AFail: Boolean);
    procedure CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
  end;

  TFakeVerdictListener = class(TInterfacedObject, IAtlasBuildVerdictListener)
  public
    Heard: Integer;
    LastErrors: Integer;
    procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
  end;

  /// <summary>Beitrag, der in jeder Stufe der Pipeline wirft.</summary>
  TFailingStage = class(TInterfacedObject, IAtlasCompilerMessagesListener, IAtlasBuildEvaluator,
    IAtlasBuildVerdictListener)
  public
    procedure MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject);
    function Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean): Boolean;
    procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict);
  end;

const
  cStageBroken = 'Stufe kaputt';

{ TFailingStage }

procedure TFailingStage.MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject);
begin
  raise EInvalidOp.Create(cStageBroken);
end;

function TFailingStage.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  ASucceeded: Boolean): Boolean;
begin
  raise EInvalidOp.Create(cStageBroken);
end;

procedure TFailingStage.BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  raise EInvalidOp.Create(cStageBroken);
end;

{ TFakeFinishedListener }

constructor TFakeFinishedListener.Create(AFail: Boolean);
begin
  inherited Create;
  FFail := AFail;
end;

procedure TFakeFinishedListener.CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
begin
  Inc(Heard);
  LastSucceeded := ASucceeded;
  LastBackground := AProject.Background;
  if FFail then
  begin
    raise Exception.Create('Hörer kaputt');
  end;
end;

{ TFakeVerdictListener }

procedure TFakeVerdictListener.BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);
begin
  Inc(Heard);
  LastErrors := AVerdict.Errors;
end;

{ TFakeModule }

function TFakeModule.Info: TAtlasModuleInfo;
begin
  Result := Default(TAtlasModuleInfo);
  Result.Id := 'atlas.buildpipeline';
end;

procedure TFakeModule.Start;
begin
  FStopped := False;
end;

procedure TFakeModule.Stop;
begin
  FStopped := True;
end;

function TFakeModule.IsActive: Boolean;
begin
  Result := not FStopped;
end;

{ TFakePipeline }

constructor TFakePipeline.Create(ATake: Boolean);
begin
  inherited Create;
  FTake := ATake;
end;

procedure TFakePipeline.MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject);
begin
  Inc(Read, Length(AMessages));
end;

function TFakePipeline.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  ASucceeded: Boolean): Boolean;
begin
  Inc(Evaluated);
  Result := FTake;
end;

function Project: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'C:\P\Kasse.dproj';
end;

function Messages: TArray<TAtlasCompilerMessage>;
begin
  SetLength(Result, 2);
  Result[0] := Default(TAtlasCompilerMessage);
  Result[1] := Default(TAtlasCompilerMessage);
end;

{ TAtlasBuildPipelineTests }

procedure TAtlasBuildPipelineTests.MessagesReachEveryListener;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mFirst, mSecond: TFakePipeline;
  mKeepFirst, mKeepSecond: IInterface;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TFakeModule.Create as IAtlasModule);
  mFirst := TFakePipeline.Create(False);
  mKeepFirst := mFirst as IAtlasCompilerMessagesListener;
  mSecond := TFakePipeline.Create(False);
  mKeepSecond := mSecond as IAtlasCompilerMessagesListener;
  mScope.Provide(IAtlasCompilerMessagesListener, mKeepFirst);
  mScope.Provide(IAtlasCompilerMessagesListener, mKeepSecond);
  Assert.AreEqual(0, Integer(Length(TAtlasBuildPipeline.MessagesRead(mRegistry, Messages, Project))));
  Assert.AreEqual(2, mFirst.Read);
  Assert.AreEqual(2, mSecond.Read);
  mScope := nil;
  mRegistry.UnregisterModule('atlas.buildpipeline');
  Assert.AreEqual(0, Integer(Length(TAtlasBuildPipeline.MessagesRead(mRegistry, Messages, Project))));
  Assert.AreEqual(2, mFirst.Read, 'nach dem Abmelden nichts mehr');
  mKeepFirst := nil;
  mKeepSecond := nil;
  mRegistry := nil;
end;

procedure TAtlasBuildPipelineTests.EvaluateOnlyWhenTaken;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mDeclines, mTakes: TFakePipeline;
  mKeepDeclines, mKeepTakes: IInterface;
  mFailures: TArray<string>;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  Assert.IsFalse(TAtlasBuildPipeline.Evaluate(mRegistry, Messages, Project, True, mFailures), 'ohne Modul bewertet Base');
  mScope := mRegistry.RegisterModule(TFakeModule.Create as IAtlasModule);
  mDeclines := TFakePipeline.Create(False);
  mKeepDeclines := mDeclines as IAtlasBuildEvaluator;
  mScope.Provide(IAtlasBuildEvaluator, mKeepDeclines);
  Assert.IsFalse(TAtlasBuildPipeline.Evaluate(mRegistry, Messages, Project, True, mFailures), 'nicht übernommen');
  mTakes := TFakePipeline.Create(True);
  mKeepTakes := mTakes as IAtlasBuildEvaluator;
  mScope.Provide(IAtlasBuildEvaluator, mKeepTakes);
  Assert.IsTrue(TAtlasBuildPipeline.Evaluate(mRegistry, Messages, Project, True, mFailures));
  Assert.AreEqual(1, mTakes.Evaluated);
  Assert.AreEqual(0, Integer(Length(mFailures)));
  mScope := nil;
  mRegistry.UnregisterModule('atlas.buildpipeline');
  mKeepDeclines := nil;
  mKeepTakes := nil;
  mFailures := nil;
  mRegistry := nil;
end;

procedure TAtlasBuildPipelineTests.AnnounceReachesEveryListener;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mBase, mModule: TFakeVerdictListener;
  mKeepBase, mKeepModule: IInterface;
  mBaseProvided: IAtlasRegistration;
  mVerdict: TAtlasBuildVerdict;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mBase := TFakeVerdictListener.Create;
  mKeepBase := mBase as IAtlasBuildVerdictListener;
  mBaseProvided := mRegistry.Provide(IAtlasBuildVerdictListener, mKeepBase);
  mScope := mRegistry.RegisterModule(TFakeModule.Create as IAtlasModule);
  mModule := TFakeVerdictListener.Create;
  mKeepModule := mModule as IAtlasBuildVerdictListener;
  mScope.Provide(IAtlasBuildVerdictListener, mKeepModule);
  mVerdict := Default(TAtlasBuildVerdict);
  mVerdict.Errors := 3;
  Assert.AreEqual(0, Integer(Length(TAtlasBuildPipeline.Announce(mRegistry, Messages, Project, mVerdict))));
  Assert.AreEqual(1, mBase.Heard, 'Hörer von Base');
  Assert.AreEqual(1, mModule.Heard, 'Hörer eines Moduls');
  Assert.AreEqual(3, mModule.LastErrors);
  mScope := nil;
  mRegistry.UnregisterModule('atlas.buildpipeline');
  TAtlasBuildPipeline.Announce(mRegistry, Messages, Project, mVerdict);
  Assert.AreEqual(2, mBase.Heard, 'Base hört weiter');
  Assert.AreEqual(1, mModule.Heard, 'nach dem Abmelden nichts mehr');
  mBaseProvided.Revoke;
  mBaseProvided := nil;
  mKeepBase := nil;
  mKeepModule := nil;
  mRegistry := nil;
end;

procedure TAtlasBuildPipelineTests.FinishedReachesEveryListenerWithTheResult;
var
  mRegistry: IAtlasModuleRegistry;
  mBase: TFakeFinishedListener;
  mKeepBase: IInterface;
  mProvided: IAtlasRegistration;
  mProject: TAtlasCompileProject;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mBase := TFakeFinishedListener.Create(False);
  mKeepBase := mBase as IAtlasCompileFinishedListener;
  mProvided := mRegistry.Provide(IAtlasCompileFinishedListener, mKeepBase);
  mProject := Project;
  mProject.Background := True;
  Assert.AreEqual(0, Integer(Length(TAtlasBuildPipeline.Finished(mRegistry, Messages, mProject, True))));
  Assert.AreEqual(1, mBase.Heard);
  Assert.IsTrue(mBase.LastSucceeded);
  Assert.IsTrue(mBase.LastBackground, 'auch die Hintergrundprüfung');
  TAtlasBuildPipeline.Finished(mRegistry, nil, Project, False);
  Assert.AreEqual(2, mBase.Heard);
  Assert.IsFalse(mBase.LastSucceeded);
  mProvided.Revoke;
  mProvided := nil;
  TAtlasBuildPipeline.Finished(mRegistry, nil, Project, True);
  Assert.AreEqual(2, mBase.Heard, 'nach dem Abmelden nichts mehr');
  mKeepBase := nil;
  mRegistry := nil;
end;

procedure TAtlasBuildPipelineTests.FinishedFailureStopsNoOtherListener;
var
  mRegistry: IAtlasModuleRegistry;
  mBroken, mGood: TFakeFinishedListener;
  mKeepBroken, mKeepGood: IInterface;
  mFirst, mSecond: IAtlasRegistration;
  mFailures: TArray<string>;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mBroken := TFakeFinishedListener.Create(True);
  mKeepBroken := mBroken as IAtlasCompileFinishedListener;
  mFirst := mRegistry.Provide(IAtlasCompileFinishedListener, mKeepBroken);
  mGood := TFakeFinishedListener.Create(False);
  mKeepGood := mGood as IAtlasCompileFinishedListener;
  mSecond := mRegistry.Provide(IAtlasCompileFinishedListener, mKeepGood);
  mFailures := TAtlasBuildPipeline.Finished(mRegistry, nil, Project, True);
  Assert.AreEqual(1, Integer(Length(mFailures)));
  Assert.IsTrue(mFailures[0].Contains('Hörer kaputt'));
  Assert.AreEqual(1, mGood.Heard, 'der zweite Hörer läuft trotzdem');
  mFirst.Revoke;
  mSecond.Revoke;
  mFirst := nil;
  mSecond := nil;
  mKeepBroken := nil;
  mKeepGood := nil;
  mFailures := nil;
  mRegistry := nil;
end;

/// <summary>Ein Fehler steht genau einmal im Ergebnis, mit Klasse und Meldung.</summary>
procedure AssertOneStageFailure(const AFailures: TArray<string>; const AStep: string);
begin
  Assert.AreEqual(1, Integer(Length(AFailures)), AStep);
  Assert.AreEqual('EInvalidOp: ' + TLogMarks.Text(cStageBroken), AFailures[0], AStep);
end;

procedure TAtlasBuildPipelineTests.FailuresOfEveryStageAreReported;
var
  mRegistry: IAtlasModuleRegistry;
  mScope: IAtlasModuleScope;
  mBroken: IInterface;
  mGood: TFakePipeline;
  mKeepGood: IInterface;
  mVerdict: TFakeVerdictListener;
  mKeepVerdict: IInterface;
  mFailures: TArray<string>;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mScope := mRegistry.RegisterModule(TFakeModule.Create as IAtlasModule);
  mBroken := TFailingStage.Create as IAtlasBuildEvaluator;
  mGood := TFakePipeline.Create(True);
  mKeepGood := mGood as IAtlasBuildEvaluator;
  mVerdict := TFakeVerdictListener.Create;
  mKeepVerdict := mVerdict as IAtlasBuildVerdictListener;
  mScope.Provide(IAtlasCompilerMessagesListener, mBroken);
  mScope.Provide(IAtlasCompilerMessagesListener, mKeepGood);
  mScope.Provide(IAtlasBuildEvaluator, mBroken);
  mScope.Provide(IAtlasBuildEvaluator, mKeepGood);
  mScope.Provide(IAtlasBuildVerdictListener, mBroken);
  mScope.Provide(IAtlasBuildVerdictListener, mKeepVerdict);
  AssertOneStageFailure(TAtlasBuildPipeline.MessagesRead(mRegistry, Messages, Project), 'Meldungen');
  Assert.AreEqual(2, mGood.Read, 'der zweite Hörer liest trotzdem');
  Assert.IsTrue(TAtlasBuildPipeline.Evaluate(mRegistry, Messages, Project, True, mFailures),
    'das zweite Modul übernimmt');
  AssertOneStageFailure(mFailures, 'Bewertung');
  Assert.AreEqual(1, mGood.Evaluated);
  AssertOneStageFailure(TAtlasBuildPipeline.Announce(mRegistry, Messages, Project, Default(TAtlasBuildVerdict)),
    'Bekanntgabe');
  Assert.AreEqual(1, mVerdict.Heard, 'der zweite Hörer hört trotzdem');
  mScope := nil;
  mRegistry.UnregisterModule('atlas.buildpipeline');
  mBroken := nil;
  mKeepGood := nil;
  mKeepVerdict := nil;
  mRegistry := nil;
end;

procedure TAtlasBuildPipelineTests.OverloadsWithoutRegistryUseBase;
var
  mPipeline: TFakePipeline;
  mFinished: TFakeFinishedListener;
  mVerdict: TFakeVerdictListener;
  mKeepPipeline, mKeepFinished, mKeepVerdict: IInterface;
  mProvided: TArray<IAtlasRegistration>;
  mRegistration: IAtlasRegistration;
  mFailures: TArray<string>;
begin
  mPipeline := TFakePipeline.Create(True);
  mKeepPipeline := mPipeline as IAtlasBuildEvaluator;
  mFinished := TFakeFinishedListener.Create(False);
  mKeepFinished := mFinished as IAtlasCompileFinishedListener;
  mVerdict := TFakeVerdictListener.Create;
  mKeepVerdict := mVerdict as IAtlasBuildVerdictListener;
  mProvided := [AtlasModuleRegistry.Provide(IAtlasCompilerMessagesListener, mKeepPipeline),
    AtlasModuleRegistry.Provide(IAtlasBuildEvaluator, mKeepPipeline),
    AtlasModuleRegistry.Provide(IAtlasCompileFinishedListener, mKeepFinished),
    AtlasModuleRegistry.Provide(IAtlasBuildVerdictListener, mKeepVerdict)];
  try
    Assert.AreEqual(0, Integer(Length(TAtlasBuildPipeline.MessagesRead(Messages, Project))));
    Assert.AreEqual(2, mPipeline.Read);
    Assert.IsTrue(TAtlasBuildPipeline.Evaluate(Messages, Project, False, mFailures));
    Assert.AreEqual(1, mPipeline.Evaluated);
    Assert.AreEqual(0, Integer(Length(TAtlasBuildPipeline.Finished(Messages, Project, False))));
    Assert.AreEqual(1, mFinished.Heard);
    Assert.IsFalse(mFinished.LastSucceeded);
    Assert.AreEqual(0, Integer(Length(TAtlasBuildPipeline.Announce(Messages, Project, Default(TAtlasBuildVerdict)))));
    Assert.AreEqual(1, mVerdict.Heard);
  finally
    for mRegistration in mProvided do
    begin
      mRegistration.Revoke;
    end;
  end;
end;

end.
