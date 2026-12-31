unit Atlas.IDE.Build.Twin.Hosting.Display.Tests;

// Anzeige des Bau-Zwillings (#2303): wann Statusfeld und Fenster einen neuen Stand bekommen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Display,
  Atlas.IDE.Build.Twin.Hosting.Display;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinDisplayTests = class
  private
    FDisplay: TAtlasTwinDisplay;
    FProject: string;
    FNow: TDateTime;
    /// <summary>So oft wurde das Statusfeld gesetzt.</summary>
    FFields: Integer;
    FField: string;
    FHint: string;
    /// <summary>So oft bekam das Fenster einen Stand.</summary>
    FShown: Integer;
    FState: TAtlasTwinRunState;
    /// <summary>Dienste, die mitzählen.</summary>
    function Services: TAtlasTwinDisplayServices;
    /// <summary>Stand eines Laufs, der seit FNow läuft.</summary>
    function Running: TAtlasTwinRunState;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RunShowsInFieldAndWindow;
    [Test]
    procedure SameFieldIsNotSetAgain;
    [Test]
    procedure RunningTimeGoesOn;
    [Test]
    procedure IdleRefreshStaysQuiet;
    [Test]
    procedure OpenedProjectShowsBeforeTheFirstRun;
    [Test]
    procedure RefusedStartNamesTheOpenedProject;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils;

{ TAtlasTwinDisplayTests }

procedure TAtlasTwinDisplayTests.SetUp;
begin
  FProject := 'A.dproj';
  FNow := EncodeDate(2026, 12, 31) + EncodeTime(14, 0, 0, 0);
  FFields := 0;
  FField := '';
  FHint := '';
  FShown := 0;
  FState := Default(TAtlasTwinRunState);
  FDisplay := TAtlasTwinDisplay.Create(Services);
end;

procedure TAtlasTwinDisplayTests.TearDown;
begin
  FreeAndNil(FDisplay);
  FState := Default(TAtlasTwinRunState);
  FProject := '';
  FField := '';
  FHint := '';
end;

function TAtlasTwinDisplayTests.Services: TAtlasTwinDisplayServices;
begin
  Result := Default(TAtlasTwinDisplayServices);
  Result.Project := function: string begin Result := FProject; end;
  Result.Clock := function: TDateTime begin Result := FNow; end;
  Result.ShowField :=
    procedure(const AText, AHint: string)
    begin
      Inc(FFields);
      FField := AText;
      FHint := AHint;
    end;
  Result.ShowState :=
    procedure(const AState: TAtlasTwinRunState; ANow: TDateTime)
    begin
      Inc(FShown);
      FState := AState;
      Assert.IsTrue(ANow = FNow, 'Zeit der Uhr');
    end;
end;

function TAtlasTwinDisplayTests.Running: TAtlasTwinRunState;
begin
  Result := Default(TAtlasTwinRunState);
  Result.Project := 'Lauf.dproj';
  Result.Phase := TAtlasTwinPhase.Target;
  Result.Target := 1;
  Result.Targets := 1;
  Result.StartedAt := FNow;
  Result.StepStartedAt := FNow;
end;

procedure TAtlasTwinDisplayTests.RunShowsInFieldAndWindow;
begin
  FDisplay.Update(Running);
  Assert.AreEqual(1, FFields);
  Assert.AreNotEqual('', FField);
  Assert.AreNotEqual('', FHint);
  Assert.AreEqual(1, FShown);
  Assert.AreEqual('Lauf.dproj', FState.Project);
  Assert.AreEqual('Lauf.dproj', FDisplay.State.Project);
end;

procedure TAtlasTwinDisplayTests.SameFieldIsNotSetAgain;
begin
  FDisplay.Update(Running);
  FDisplay.Update(Running);
  Assert.AreEqual(1, FFields, 'der Text ist derselbe');
  Assert.AreEqual(2, FShown, 'das Fenster bekommt jeden Stand');
end;

procedure TAtlasTwinDisplayTests.RunningTimeGoesOn;
begin
  FDisplay.Update(Running);
  FNow := IncSecond(FNow, 1);
  FDisplay.Refresh;
  Assert.AreEqual(2, FShown);
end;

procedure TAtlasTwinDisplayTests.IdleRefreshStaysQuiet;
begin
  FDisplay.Refresh;
  Assert.AreEqual(0, FFields);
  Assert.AreEqual(0, FShown);
end;

procedure TAtlasTwinDisplayTests.OpenedProjectShowsBeforeTheFirstRun;
begin
  FProject := 'B.dproj';
  FDisplay.Refresh;
  Assert.AreEqual(1, FShown);
  Assert.AreEqual('B.dproj', FState.Project);
  FDisplay.Update(Running);
  FProject := 'C.dproj';
  FDisplay.Refresh;
  Assert.AreEqual('Lauf.dproj', FState.Project, 'danach bleibt das Projekt des Laufs');
end;

procedure TAtlasTwinDisplayTests.RefusedStartNamesTheOpenedProject;
var
  mState: TAtlasTwinRunState;
begin
  mState := Default(TAtlasTwinRunState);
  mState.Error := 'geht nicht';
  FDisplay.Update(mState);
  Assert.AreEqual('A.dproj', FState.Project);
  Assert.AreEqual('geht nicht', FState.Error);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinDisplayTests);

end.
