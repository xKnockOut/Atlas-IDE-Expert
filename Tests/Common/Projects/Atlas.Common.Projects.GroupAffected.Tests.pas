unit Atlas.Common.Projects.GroupAffected.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TGroupAffectedTests = class
  public
    [Test]
    procedure NothingChangedMeansNothingToDo;
    [Test]
    procedure ChangedPackageAndItsUserAreBuiltPackageFirst;
    [Test]
    procedure UnrelatedProjectIsLeftOut;
    [Test]
    procedure DeclaredDependencyCounts;
    [Test]
    procedure DependenceSpreadsOverSeveralLevels;
    [Test]
    procedure ChangedUserDoesNotPullItsPackage;
    [Test]
    procedure NeverBuiltAndOptionsAreReasons;
    [Test]
    procedure PendingProjectIsNotJudgedAndIsNamed;
    [Test]
    procedure CycleDoesNotHang;
    [Test]
    procedure ManyUnitsAreCut;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.GroupOrder,
  Atlas.Common.Projects.GroupAffected;

function Input(const AName, APackage: string; const AUses: TArray<string>; AState: TAffectedState;
  const AUnits: TArray<string>): TAffectedInput;
begin
  Result := Default(TAffectedInput);
  Result.Member.FileName := 'C:\G\' + AName + '.dproj';
  Result.Member.Include := AName + '.dproj';
  Result.Member.PackageName := APackage;
  Result.Member.UsedPackages := AUses;
  Result.State := AState;
  Result.Units := AUnits;
end;

function Names(const AProjects: TArray<TAffectedProject>): string;
var
  mProject: TAffectedProject;
begin
  Result := '';
  for mProject in AProjects do
  begin
    Result := Result + mProject.Name + ';';
  end;
end;

function Quiet(const AName, APackage: string; const AUses: TArray<string>): TAffectedInput;
begin
  Result := Input(AName, APackage, AUses, TAffectedState.Unchanged, nil);
end;

procedure TGroupAffectedTests.NothingChangedMeansNothingToDo;
begin
  Assert.AreEqual(0, Integer(Length(TGroupAffected.Select([Quiet('App', '', ['Core']),
    Quiet('Core', 'Core', nil)]))));
end;

procedure TGroupAffectedTests.ChangedPackageAndItsUserAreBuiltPackageFirst;
var
  mResult: TArray<TAffectedProject>;
begin
  // Die Anwendung steht in der Gruppe vor dem Package; gebaut wird trotzdem das Package zuerst.
  mResult := TGroupAffected.Select([Quiet('App', '', ['Core']), Quiet('Other', '', nil),
    Input('Core', 'Core', nil, TAffectedState.UnitsChanged, ['Core.Utils'])]);
  Assert.AreEqual('Core;App;', Names(mResult));
  Assert.AreEqual('Core.Utils', mResult[0].Detail);
  Assert.IsTrue(mResult[0].Reason = TAffectedReason.UnitsChanged);
  Assert.IsTrue(mResult[1].Reason = TAffectedReason.DependsOn);
  Assert.AreEqual('Core', mResult[1].Detail);
end;

procedure TGroupAffectedTests.UnrelatedProjectIsLeftOut;
begin
  Assert.AreEqual('Other;', Names(TGroupAffected.Select([Quiet('Core', 'Core', nil),
    Input('Other', '', nil, TAffectedState.UnitsChanged, ['U']), Quiet('App', '', ['Core'])])));
end;

procedure TGroupAffectedTests.DeclaredDependencyCounts;
var
  mApp: TAffectedInput;
begin
  mApp := Quiet('App', '', nil);
  mApp.Member.Dependencies := ['c:\g\CORE.dproj'];
  Assert.AreEqual('Core;App;', Names(TGroupAffected.Select([mApp,
    Input('Core', 'Core', nil, TAffectedState.OptionsChanged, nil)])));
end;

procedure TGroupAffectedTests.DependenceSpreadsOverSeveralLevels;
var
  mResult: TArray<TAffectedProject>;
begin
  mResult := TGroupAffected.Select([Quiet('App', '', ['Mid']), Quiet('Mid', 'Mid', ['Base']),
    Input('Base', 'Base', nil, TAffectedState.UnitsChanged, ['B'])]);
  Assert.AreEqual('Base;Mid;App;', Names(mResult));
  Assert.AreEqual('Mid', mResult[2].Detail);
end;

procedure TGroupAffectedTests.ChangedUserDoesNotPullItsPackage;
begin
  Assert.AreEqual('App;', Names(TGroupAffected.Select([Input('App', '', ['Core'], TAffectedState.UnitsChanged,
    ['Main']), Quiet('Core', 'Core', nil)])));
end;

procedure TGroupAffectedTests.NeverBuiltAndOptionsAreReasons;
var
  mResult: TArray<TAffectedProject>;
begin
  mResult := TGroupAffected.Select([Input('A', '', nil, TAffectedState.NeverBuilt, nil),
    Input('B', '', nil, TAffectedState.OptionsChanged, nil)]);
  Assert.IsTrue(mResult[0].Reason = TAffectedReason.NeverBuilt);
  Assert.IsTrue(mResult[1].Reason = TAffectedReason.OptionsChanged);
end;

procedure TGroupAffectedTests.PendingProjectIsNotJudgedAndIsNamed;
var
  mInputs: TArray<TAffectedInput>;
begin
  mInputs := [Input('A', '', nil, TAffectedState.Pending, nil), Quiet('B', '', nil)];
  Assert.AreEqual(0, Integer(Length(TGroupAffected.Select(mInputs))));
  Assert.AreEqual('A', TGroupAffected.PendingNames(mInputs)[0]);
end;

procedure TGroupAffectedTests.CycleDoesNotHang;
begin
  Assert.AreEqual(2, Integer(Length(TGroupAffected.Select([Input('A', 'A', ['B'], TAffectedState.UnitsChanged, ['X']),
    Quiet('B', 'B', ['A'])]))));
end;

procedure TGroupAffectedTests.ManyUnitsAreCut;
begin
  Assert.AreEqual('A, B, C, ...', TGroupAffected.Select([Input('P', '', nil, TAffectedState.UnitsChanged,
    ['A', 'B', 'C', 'D'])])[0].Detail);
end;

initialization
  TDUnitX.RegisterTestFixture(TGroupAffectedTests);

end.
