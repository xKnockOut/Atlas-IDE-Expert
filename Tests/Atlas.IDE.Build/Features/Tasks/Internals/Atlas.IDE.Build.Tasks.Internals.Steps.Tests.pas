unit Atlas.IDE.Build.Tasks.Internals.Steps.Tests;

// Tests für den Schritt „Aufgaben vor dem Build“ der Schrittübersicht (#2302): je Entscheidung vor dem Compile
// Ergebnis, Kurztext und Stufe; ohne Entscheidung kein Schritt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskStepsTests = class
  private
    FLanguage: Integer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Aufgaben oder bei laufenden warn-Aufgaben meldet der Teilnehmer nichts.</summary>
    [Test]
    procedure NothingToReportWithoutDecision;
    /// <summary>warn: Die Aufgaben laufen im Hintergrund, der Build läuft weiter.</summary>
    [Test]
    procedure WarnStartsAndPasses;
    /// <summary>block: Der Build bricht ab und startet nach den Aufgaben neu.</summary>
    [Test]
    procedure BlockCancelsAndNamesTheTasks;
    /// <summary>block bei laufenden Aufgaben: abgebrochen, ohne Namen.</summary>
    [Test]
    procedure BusyCancels;
    /// <summary>Freischein nach bestandenem Lauf: bestanden.</summary>
    [Test]
    procedure PassedEarlierIsPassed;
    /// <summary>Nicht gelaufen: nur der Name.</summary>
    [Test]
    procedure NotRunKeepsName;
    /// <summary>Englische Texte.</summary>
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Steps,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Tasks.Internals.PreBuild,
  Atlas.IDE.Build.Tasks.Internals.Steps;

procedure TAtlasTaskStepsTests.SetUp;
begin
  FLanguage := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasTaskStepsTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FLanguage);
end;

procedure TAtlasTaskStepsTests.NothingToReportWithoutDecision;
var
  mStep: TAtlasBuildStep;
begin
  Assert.IsFalse(TAtlasTaskSteps.Decision(TAtlasTaskPreBuildAction.None, 'Check-Delphi12', mStep));
end;

procedure TAtlasTaskStepsTests.WarnStartsAndPasses;
var
  mStep: TAtlasBuildStep;
begin
  Assert.IsTrue(TAtlasTaskSteps.Decision(TAtlasTaskPreBuildAction.StartWarn, 'Check-Delphi12, Tests', mStep));
  Assert.AreEqual('tasks', mStep.Id);
  Assert.AreEqual('Aufgaben vor dem Build', mStep.Name);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  Assert.AreEqual('Check-Delphi12, Tests gestartet', mStep.Text);
  Assert.AreEqual('warn', mStep.Detail);
end;

procedure TAtlasTaskStepsTests.BlockCancelsAndNamesTheTasks;
var
  mStep: TAtlasBuildStep;
begin
  Assert.IsTrue(TAtlasTaskSteps.Decision(TAtlasTaskPreBuildAction.StartAndCancel, 'Check-Delphi12', mStep));
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result));
  Assert.AreEqual('Check-Delphi12 läuft, der Build startet danach neu', mStep.Text);
  Assert.AreEqual('block', mStep.Detail);
end;

procedure TAtlasTaskStepsTests.BusyCancels;
var
  mStep: TAtlasBuildStep;
begin
  Assert.IsTrue(TAtlasTaskSteps.Decision(TAtlasTaskPreBuildAction.Busy, '', mStep));
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result));
  Assert.AreEqual('laufen noch', mStep.Text);
  Assert.AreEqual('block', mStep.Detail);
end;

procedure TAtlasTaskStepsTests.PassedEarlierIsPassed;
var
  mStep: TAtlasBuildStep;
begin
  Assert.IsTrue(TAtlasTaskSteps.Decision(TAtlasTaskPreBuildAction.Passed, 'Check-Delphi12', mStep));
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  Assert.AreEqual('bestanden, Build läuft durch', mStep.Text);
  Assert.AreEqual('block', mStep.Detail);
end;

procedure TAtlasTaskStepsTests.NotRunKeepsName;
var
  mStep: TAtlasBuildStep;
begin
  mStep := TAtlasTaskSteps.NotRun;
  Assert.AreEqual('tasks', mStep.Id);
  Assert.AreEqual('Aufgaben vor dem Build', mStep.Name);
  Assert.AreEqual('', mStep.Text);
end;

procedure TAtlasTaskStepsTests.EnglishTexts;
var
  mStep: TAtlasBuildStep;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.IsTrue(TAtlasTaskSteps.Decision(TAtlasTaskPreBuildAction.StartWarn, 'Tests', mStep));
  Assert.AreEqual('Tasks before the build', mStep.Name);
  Assert.AreEqual('Tests started', mStep.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskStepsTests);

end.
