unit Atlas.IDE.Build.InternalErrors.Hosting.FixMemory.Tests;

// Gedächtnis der Hilfe bei internen Compilerfehlern (#566): der Schritt, der zuletzt geholfen hat, steht beim nächsten
// Mal oben; der gewählte Schritt wird erst zum erfolgreichen, wenn der nächste Build ohne internen Fehler endet.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.IDE.Build.InternalErrors.Hosting.FixMemory;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasInternalFixMemoryTests = class
  private
    FMemory: TAtlasInternalFixMemory;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NothingIsKnownAtFirst;
    [Test]
    procedure ChosenStepIsPendingUntilItHelped;
    [Test]
    procedure HelpedStepBecomesTheLastOneAndIsOfferedFirst;
    [Test]
    procedure FailedStepIsForgottenWithoutBecomingTheLastOne;
    [Test]
    procedure HelpedWithoutAChoiceChangesNothing;
    [Test]
    procedure EachProjectHasItsOwnMemory;
    [Test]
    procedure ProjectNamesIgnoreCaseAndSlashes;
    [Test]
    procedure TextSurvivesSavingAndLoading;
    [Test]
    procedure PendingStepSurvivesARestartOfTheIde;
    [Test]
    procedure BrokenLinesAreSkipped;
    [Test]
    procedure LoadReplacesTheContent;
    [Test]
    procedure TextIsStable;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract.InternalError,
  Atlas.Plugin.Build.InternalError;

const
  cProjectA = 'C:\P\A.dproj';
  cProjectB = 'C:\P\B.dproj';

{ TAtlasInternalFixMemoryTests }

procedure TAtlasInternalFixMemoryTests.SetUp;
begin
  FMemory := TAtlasInternalFixMemory.Create;
end;

procedure TAtlasInternalFixMemoryTests.TearDown;
begin
  FreeAndNil(FMemory);
end;

procedure TAtlasInternalFixMemoryTests.NothingIsKnownAtFirst;
var
  mStep: TAtlasFixStep;
begin
  Assert.IsFalse(FMemory.Last(cProjectA, mStep));
  Assert.IsFalse(FMemory.Pending(cProjectA, mStep));
  Assert.AreEqual('', FMemory.Text);
end;

procedure TAtlasInternalFixMemoryTests.ChosenStepIsPendingUntilItHelped;
var
  mStep: TAtlasFixStep;
begin
  FMemory.Choose(cProjectA, TAtlasFixStep.CleanBuild);
  Assert.IsTrue(FMemory.Pending(cProjectA, mStep));
  Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mStep));
  Assert.IsFalse(FMemory.Last(cProjectA, mStep));
end;

procedure TAtlasInternalFixMemoryTests.HelpedStepBecomesTheLastOneAndIsOfferedFirst;
var
  mStep: TAtlasFixStep;
  mSteps: TArray<TAtlasFixStep>;
begin
  FMemory.Choose(cProjectA, TAtlasFixStep.RestartIde);
  Assert.IsTrue(FMemory.Helped(cProjectA, mStep));
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mStep));
  Assert.IsFalse(FMemory.Pending(cProjectA, mStep));
  Assert.IsTrue(FMemory.Last(cProjectA, mStep));
  mSteps := TAtlasInternalErrors.Steps(True, mStep);
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mSteps[0]));
end;

procedure TAtlasInternalFixMemoryTests.FailedStepIsForgottenWithoutBecomingTheLastOne;
var
  mStep: TAtlasFixStep;
begin
  FMemory.Choose(cProjectA, TAtlasFixStep.DeleteDcus);
  FMemory.Failed(cProjectA);
  Assert.IsFalse(FMemory.Pending(cProjectA, mStep));
  Assert.IsFalse(FMemory.Last(cProjectA, mStep));
end;

procedure TAtlasInternalFixMemoryTests.HelpedWithoutAChoiceChangesNothing;
var
  mStep: TAtlasFixStep;
begin
  FMemory.Choose(cProjectA, TAtlasFixStep.CleanBuild);
  Assert.IsTrue(FMemory.Helped(cProjectA, mStep));
  Assert.IsFalse(FMemory.Helped(cProjectA, mStep));
  Assert.IsTrue(FMemory.Last(cProjectA, mStep));
  Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mStep));
end;

procedure TAtlasInternalFixMemoryTests.EachProjectHasItsOwnMemory;
var
  mStep: TAtlasFixStep;
begin
  FMemory.Choose(cProjectA, TAtlasFixStep.CleanBuild);
  FMemory.Helped(cProjectA, mStep);
  FMemory.Choose(cProjectB, TAtlasFixStep.RestartIde);
  FMemory.Helped(cProjectB, mStep);
  Assert.IsTrue(FMemory.Last(cProjectA, mStep));
  Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mStep));
  Assert.IsTrue(FMemory.Last(cProjectB, mStep));
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mStep));
end;

procedure TAtlasInternalFixMemoryTests.ProjectNamesIgnoreCaseAndSlashes;
var
  mStep: TAtlasFixStep;
begin
  FMemory.Choose('C:/P/A.dproj', TAtlasFixStep.CleanBuild);
  Assert.IsTrue(FMemory.Pending('c:\p\a.DPROJ', mStep));
end;

procedure TAtlasInternalFixMemoryTests.TextSurvivesSavingAndLoading;
var
  mOther: TAtlasInternalFixMemory;
  mStep: TAtlasFixStep;
begin
  FMemory.Choose(cProjectA, TAtlasFixStep.CleanBuild);
  FMemory.Helped(cProjectA, mStep);
  FMemory.Choose(cProjectB, TAtlasFixStep.DeleteDcus);
  FMemory.Helped(cProjectB, mStep);
  mOther := TAtlasInternalFixMemory.Create;
  try
    mOther.Load(FMemory.Text);
    Assert.IsTrue(mOther.Last(cProjectA, mStep));
    Assert.AreEqual(Ord(TAtlasFixStep.CleanBuild), Ord(mStep));
    Assert.IsTrue(mOther.Last(cProjectB, mStep));
    Assert.AreEqual(Ord(TAtlasFixStep.DeleteDcus), Ord(mStep));
    Assert.AreEqual(FMemory.Text, mOther.Text);
  finally
    mOther.Free;
  end;
end;

procedure TAtlasInternalFixMemoryTests.PendingStepSurvivesARestartOfTheIde;
var
  mOther: TAtlasInternalFixMemory;
  mStep: TAtlasFixStep;
begin
  FMemory.Choose(cProjectA, TAtlasFixStep.RestartIde);
  mOther := TAtlasInternalFixMemory.Create;
  try
    mOther.Load(FMemory.Text);
    Assert.IsTrue(mOther.Helped(cProjectA, mStep));
    Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mStep));
    Assert.IsTrue(mOther.Last(cProjectA, mStep));
  finally
    mOther.Free;
  end;
end;

procedure TAtlasInternalFixMemoryTests.BrokenLinesAreSkipped;
var
  mStep: TAtlasFixStep;
begin
  FMemory.Load('nonsense' + #10 + 'last' + #9 + #9 + 'clean-build' + #10 + 'last' + #9 + 'c:\p\a.dproj' + #9 + 'bogus' +
    #10 + 'other' + #9 + 'c:\p\a.dproj' + #9 + 'clean-build' + #10 + #13#10 + 'last' + #9 + 'c:\p\b.dproj' + #9 +
    'restart-ide' + #13#10);
  Assert.IsFalse(FMemory.Last(cProjectA, mStep));
  Assert.IsTrue(FMemory.Last(cProjectB, mStep));
  Assert.AreEqual(Ord(TAtlasFixStep.RestartIde), Ord(mStep));
end;

procedure TAtlasInternalFixMemoryTests.LoadReplacesTheContent;
var
  mStep: TAtlasFixStep;
begin
  FMemory.Choose(cProjectA, TAtlasFixStep.CleanBuild);
  FMemory.Load('');
  Assert.IsFalse(FMemory.Pending(cProjectA, mStep));
  Assert.AreEqual('', FMemory.Text);
end;

procedure TAtlasInternalFixMemoryTests.TextIsStable;
var
  mStep: TAtlasFixStep;
  mFirst: string;
begin
  FMemory.Choose(cProjectB, TAtlasFixStep.DeleteDcus);
  FMemory.Helped(cProjectB, mStep);
  FMemory.Choose(cProjectA, TAtlasFixStep.CleanBuild);
  FMemory.Helped(cProjectA, mStep);
  mFirst := FMemory.Text;
  FMemory.Load(mFirst);
  Assert.AreEqual(mFirst, FMemory.Text);
  Assert.IsTrue(Pos('C:\P\A.DPROJ', mFirst) < Pos('C:\P\B.DPROJ', mFirst));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasInternalFixMemoryTests);

end.
