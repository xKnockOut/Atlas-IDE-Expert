unit Atlas.IDE.Build.RunningProgram.Hosting.Steps.Tests;

// Tests für den Schritt „Laufendes Programm“ der Schrittübersicht (#2302): Ergebnis und Kurztext je Ausgang, deutsch
// und englisch; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRunningProgramStepsTests = class
  private
    FLanguage: Integer;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Beendet: bestanden mit dem Namen des Programms.</summary>
    [Test]
    procedure StoppedPasses;
    /// <summary>Rückfrage mit Nein: Der Build läuft weiter, das Programm bleibt: Befund.</summary>
    [Test]
    procedure KeptIsAFinding;
    /// <summary>Beenden gescheitert: abgebrochen mit dem Grund als Text.</summary>
    [Test]
    procedure NotStoppedCancelsWithReason;
    /// <summary>Package in anderem Prozess geladen: bestanden mit den Prozessen im Text (der Hinweis steht schon im
    /// Meldungsfenster).</summary>
    [Test]
    procedure LoadedPackageIsOnlyNoted;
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
  Atlas.IDE.Build.RunningProgram.Plan,
  Atlas.IDE.Build.RunningProgram.Hosting.Steps;

function PlanOf(const AProgram: string; const AProcesses: TArray<TAtlasRunningProcess>): TAtlasRunningProgramPlan;
begin
  Result := Default(TAtlasRunningProgramPlan);
  Result.ProgramName := AProgram;
  Result.Processes := AProcesses;
end;

procedure TAtlasRunningProgramStepsTests.SetUp;
begin
  FLanguage := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasRunningProgramStepsTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FLanguage);
end;

procedure TAtlasRunningProgramStepsTests.StoppedPasses;
var
  mStep: TAtlasBuildStep;
begin
  mStep := TAtlasRunningProgramSteps.Stopped(PlanOf('Kasse.exe', nil));
  Assert.AreEqual('runningProgram', mStep.Id);
  Assert.AreEqual('Laufendes Programm', mStep.Name);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  Assert.AreEqual('Kasse.exe beendet', mStep.Text);
end;

procedure TAtlasRunningProgramStepsTests.KeptIsAFinding;
var
  mStep: TAtlasBuildStep;
begin
  mStep := TAtlasRunningProgramSteps.Kept(PlanOf('Kasse.exe', nil));
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Finding), Ord(mStep.Result));
  Assert.AreEqual('Kasse.exe läuft weiter', mStep.Text);
end;

procedure TAtlasRunningProgramStepsTests.NotStoppedCancelsWithReason;
var
  mStep: TAtlasBuildStep;
begin
  mStep := TAtlasRunningProgramSteps.NotStopped('Kasse.exe (Prozess 12) ließ sich nicht beenden');
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mStep.Result));
  Assert.AreEqual('Kasse.exe (Prozess 12) ließ sich nicht beenden', mStep.Text);
end;

procedure TAtlasRunningProgramStepsTests.LoadedPackageIsOnlyNoted;
var
  mStep: TAtlasBuildStep;
begin
  mStep := TAtlasRunningProgramSteps.Package(PlanOf('Atlas.bpl', TArray<TAtlasRunningProcess>.Create(
    TAtlasRunningProcess.Create(1, 'C:\a\bds.exe', 'bds.exe'), TAtlasRunningProcess.Create(2, 'C:\b\x.exe', 'x.exe'))));
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Passed), Ord(mStep.Result));
  Assert.AreEqual('Atlas.bpl geladen in bds.exe, x.exe', mStep.Text);
end;

procedure TAtlasRunningProgramStepsTests.NotRunKeepsName;
var
  mStep: TAtlasBuildStep;
begin
  mStep := TAtlasRunningProgramSteps.NotRun;
  Assert.AreEqual('runningProgram', mStep.Id);
  Assert.AreEqual('Laufendes Programm', mStep.Name);
  Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mStep.Result));
end;

procedure TAtlasRunningProgramStepsTests.EnglishTexts;
var
  mStep: TAtlasBuildStep;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  mStep := TAtlasRunningProgramSteps.Stopped(PlanOf('Kasse.exe', nil));
  Assert.AreEqual('Running program', mStep.Name);
  Assert.AreEqual('Kasse.exe stopped', mStep.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRunningProgramStepsTests);

end.
