unit Atlas.IDE.Build.Tasks.Internals.Setup.Model.Tests;

// Tests für den Stand des Dialogs „Projektaufgaben einrichten“ (#2298): Vorauswahl, geänderte Gruppe und
// Muster, vorhandene Namen und Vorschau.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract.Setup,
  Atlas.IDE.Build.Tasks.Setup.Fakes;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupModelTests = class
  private
    FFake: TAtlasTaskSetupFake;
    FSetup: IAtlasTaskSetup;
    FRoot: string;
    function NewModel(const AExisting: TArray<string>): TObject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PreselectionTakesNewChecksTestsAndBuilds;
    [Test]
    procedure ExistingNamesCannotBeChecked;
    [Test]
    procedure EditedGroupAndMatcherGoIntoTheSelection;
    [Test]
    procedure BeforeBuildNeedsASelectedCheck;
    [Test]
    procedure TargetStaysInRange;
    [Test]
    procedure PreviewFollowsTheSelection;
    [Test]
    procedure ModelWorksThroughTheContract;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Setup.Candidates,
  Atlas.IDE.Build.Tasks.Providers.Setup,
  Atlas.IDE.Build.Tasks.Internals.Setup.Json,
  Atlas.IDE.Build.Tasks.Internals.Setup.Model;

procedure TAtlasTaskSetupModelTests.Setup;
begin
  FFake := TAtlasTaskSetupFake.Create;
  FSetup := TAtlasTaskSetup.Create;
  FRoot := TAtlasTaskSetupFake.Root('atlas');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Check-A.ps1'), '');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Check-B.ps1'), 'param([Parameter(Mandatory)]$X)');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Test-C.py'), '');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Update-D.ps1'), '');
end;

procedure TAtlasTaskSetupModelTests.TearDown;
begin
  FSetup := nil;
  FreeAndNil(FFake);
  FRoot := '';
end;

function TAtlasTaskSetupModelTests.NewModel(const AExisting: TArray<string>): TObject;
begin
  Result := TAtlasTaskSetupModel.Create(FSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '',
    AExisting, FFake.Files));
end;

procedure TAtlasTaskSetupModelTests.PreselectionTakesNewChecksTestsAndBuilds;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    Assert.AreEqual(4, Integer(mModel.Count));
    Assert.IsTrue(mModel.Checked(0), 'Check-A');
    Assert.IsFalse(mModel.Checked(1), 'Check-B hat Pflichtparameter');
    Assert.IsTrue(mModel.Checked(2), 'Test-C');
    Assert.IsFalse(mModel.Checked(3), 'Update-D ist other');
    Assert.AreEqual(2, mModel.SelectedCount);
    Assert.IsTrue(mModel.CanApply);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.ExistingNamesCannotBeChecked;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(TArray<string>.Create('check-a')) as TAtlasTaskSetupModel;
  try
    Assert.IsFalse(mModel.IsNew(0));
    Assert.IsFalse(mModel.Checked(0));
    mModel.SetChecked(0, True);
    Assert.IsFalse(mModel.Checked(0));
    mModel.SetChecked(1, True);
    Assert.IsTrue(mModel.Checked(1));
    Assert.AreEqual(2, mModel.SelectedCount);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.EditedGroupAndMatcherGoIntoTheSelection;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    mModel.SetGroup(0, TAtlasTaskGroup.Build);
    mModel.SetMatcher(0, TAtlasTaskMatcherKind.None);
    Assert.IsTrue(mModel.Selected[0].Group = TAtlasTaskGroup.Build);
    Assert.IsTrue(mModel.Selected[0].Matcher = TAtlasTaskMatcherKind.None);
    // Die Suche selbst bleibt unverändert.
    Assert.IsTrue(mModel.Plan.Candidates[0].Group = TAtlasTaskGroup.Check);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.BeforeBuildNeedsASelectedCheck;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    Assert.IsTrue(mModel.HasSelectedCheck);
    mModel.SetChecked(0, False);
    Assert.IsFalse(mModel.HasSelectedCheck, 'nur noch Test-C');
    mModel.SetGroup(2, TAtlasTaskGroup.Check);
    Assert.IsTrue(mModel.HasSelectedCheck);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.TargetStaysInRange;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    mModel.Target := 5;
    Assert.AreEqual(0, mModel.Target);
    mModel.Target := -1;
    Assert.AreEqual(0, mModel.Target);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.PreviewFollowsTheSelection;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    Assert.IsTrue(Pos('"name": "Check-A"', mModel.Preview) > 0);
    Assert.IsFalse(Pos('"name": "Update-D"', mModel.Preview) > 0);
    mModel.SetChecked(3, True);
    Assert.IsTrue(Pos('"name": "Update-D"', mModel.Preview) > 0);
    Assert.IsFalse(Pos('beforeBuild', mModel.Preview) > 0);
    mModel.BeforeBuildWarn := True;
    Assert.IsTrue(Pos('"beforeBuild": "warn"', mModel.Preview) > 0);
    mModel.SetChecked(0, False);
    mModel.SetChecked(2, False);
    mModel.SetChecked(3, False);
    Assert.AreEqual('', mModel.Preview);
    Assert.IsFalse(mModel.CanApply);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.ModelWorksThroughTheContract;
var
  mModel: IAtlasTaskSetupModel;
begin
  mModel := TAtlasTaskSetupModel.Create(FSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil,
    FFake.Files));
  Assert.AreEqual(4, Integer(mModel.Count));
  Assert.AreEqual(2, mModel.SelectedCount);
  Assert.AreEqual(0, mModel.Target);
  mModel.Target := 3;
  Assert.AreEqual(0, mModel.Target, 'ein Ziel außerhalb bleibt ohne Wirkung');
  Assert.IsFalse(mModel.BeforeBuildWarn);
  Assert.IsTrue(Pos('"beforeBuild"', mModel.Preview) = 0);
  mModel.BeforeBuildWarn := True;
  Assert.IsTrue(mModel.BeforeBuildWarn);
  Assert.IsTrue(Pos('"beforeBuild": "warn"', mModel.Preview) > 0);
  mModel.SetGroup(0, TAtlasTaskGroup.Other);
  Assert.IsTrue(mModel.Candidate(0).Group = TAtlasTaskGroup.Other);
  Assert.IsFalse(mModel.HasSelectedCheck, 'Check-A ist jetzt other, Test-C ist test');
end;

end.
