unit Atlas.IDE.Editor.Hide.Hosting.Steps.Tests;

// Tests für die Schritte zum Rückgängigmachen beim Ausblenden (#4580): Jede Benachrichtigung nimmt ihren eigenen
// Schritt zurück, jeder Schritt gilt einmal.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Editor.Hide.Hosting.Steps;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHideStepsTests = class
  private
    FSteps: TAtlasHideSteps;
    /// <summary>Merkt einen Schritt zur Einstellung AKey.</summary>
    function Added(const AKey: string): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OlderNoticeTakesItsOwnStep;
    [Test]
    procedure StepIsTakenOnce;
    [Test]
    procedure UnknownIdGivesNothing;
    [Test]
    procedure OldIdMissesStepsAfterRestart;
  end;

implementation

{ TAtlasHideStepsTests }

procedure TAtlasHideStepsTests.Setup;
begin
  FSteps := TAtlasHideSteps.Create;
end;

procedure TAtlasHideStepsTests.TearDown;
begin
  FSteps.Free;
end;

function TAtlasHideStepsTests.Added(const AKey: string): Integer;
var
  mStep: TAtlasHideStep;
begin
  mStep := Default(TAtlasHideStep);
  mStep.Key := AKey;
  Result := FSteps.Add(mStep);
end;

procedure TAtlasHideStepsTests.OlderNoticeTakesItsOwnStep;
var
  mFirst, mSecond: Integer;
  mStep: TAtlasHideStep;
begin
  mFirst := Added('eins');
  mSecond := Added('zwei');
  Assert.IsTrue(FSteps.Take(mFirst, mStep));
  Assert.AreEqual('eins', mStep.Key);
  Assert.IsTrue(FSteps.Take(mSecond, mStep), 'der jüngere bleibt');
  Assert.AreEqual('zwei', mStep.Key);
end;

procedure TAtlasHideStepsTests.StepIsTakenOnce;
var
  mId: Integer;
  mStep: TAtlasHideStep;
begin
  mId := Added('eins');
  Assert.IsTrue(FSteps.Take(mId, mStep));
  Assert.IsFalse(FSteps.Take(mId, mStep));
end;

procedure TAtlasHideStepsTests.UnknownIdGivesNothing;
var
  mStep: TAtlasHideStep;
begin
  Assert.IsFalse(FSteps.Take(0, mStep), 'noch kein Schritt');
  Added('eins');
  Assert.IsFalse(FSteps.Take(0, mStep), '0 steht für keinen Schritt');
end;

procedure TAtlasHideStepsTests.OldIdMissesStepsAfterRestart;
var
  mOld: Integer;
  mStep: TAtlasHideStep;
begin
  mOld := Added('alt');
  FSteps.Free;
  FSteps := TAtlasHideSteps.Create;
  Added('neu');
  Assert.IsFalse(FSteps.Take(mOld, mStep));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHideStepsTests);

end.
