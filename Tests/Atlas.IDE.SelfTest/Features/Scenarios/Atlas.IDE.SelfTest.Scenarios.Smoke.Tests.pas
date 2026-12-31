unit Atlas.IDE.SelfTest.Scenarios.Smoke.Tests;

// Tests für den Satz „smoke“ und das Demo-Projekt des Selbsttests (#3638): Der Satz liest ohne Fehler und hat
// mindestens zehn Szenarien, Projekt und Dateien liegen im Repository, jede Stelle (afterText) kommt im Text der Datei
// vor, jeder Prüfpunkt gehört einem Modul, und das Demo-Projekt nennt alle seine Units. So bricht eine Änderung am
// Demo-Projekt oder am Satz hier und nicht erst nachts in der IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSmokeScenarioTests = class
  public
    /// <summary>Der Satz heißt smoke, liest ohne ungültiges Szenario und hat mindestens zehn.</summary>
    [Test]
    procedure SetReadsWithoutErrors;
    /// <summary>Alle vier Bereiche sind vertreten, und es gibt Handschritte.</summary>
    [Test]
    procedure CoversTheAreasAndHasManualSteps;
    /// <summary>Projekt und Datei jedes Szenarios (ohne Handschritt) liegen im Repository.</summary>
    [Test]
    procedure ProjectAndFilesExist;
    /// <summary>Jede Stelle liegt im Text ihrer Datei (afterText kommt oft genug vor).</summary>
    [Test]
    procedure PlacesLieInTheDemoFiles;
    /// <summary>Schritte und Erwartungen nennen nur Prüfpunkte, die Editor und Base anbieten.</summary>
    [Test]
    procedure OnlyKnownProbesAreUsed;
    /// <summary>Das Demo-Projekt nennt in dproj und dpr alle Units seines Ordners Source.</summary>
    [Test]
    procedure DemoProjectListsItsUnits;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.IDE.Base.Adapters.SelfTestProblems,
  Atlas.IDE.Editor.Adapters.SelfTestSource,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.TestSets;

const
  cSmoke = 'smoke';
  cDemoProject = 'Ide/Demo/AtlasDemo.dproj';
  cDemoProgram = 'Ide/Demo/AtlasDemo.dpr';
  cDemoSource = 'Ide/Demo/Source';
  cMinScenarios = 10;
  cAreas: array[0..2] of string = ('Completion', 'Parameter hint', 'Findings');

{ TAtlasSmokeScenarioTests }

procedure TAtlasSmokeScenarioTests.SetReadsWithoutErrors;
begin
  TAtlasTestSets.AssertReadable(cSmoke, cMinScenarios);
end;

procedure TAtlasSmokeScenarioTests.CoversTheAreasAndHasManualSteps;
var
  mSet: TAtlasScenarioSet;
  mScenario: TAtlasScenario;
  mAreas: TArray<string>;
  mArea: string;
  mManual: Integer;
begin
  mSet := TAtlasTestSets.Load(cSmoke);
  mAreas := nil;
  mManual := 0;
  for mScenario in mSet.Scenarios do
  begin
    mAreas := mAreas + [mScenario.Area];
    if mScenario.Manual then
    begin
      Inc(mManual);
    end;
  end;
  for mArea in cAreas do
  begin
    Assert.IsTrue(TAtlasTestSets.Listed(mAreas, mArea), 'Bereich ohne Szenario: ' + mArea);
  end;
  Assert.IsTrue(TAtlasTestSets.Listed(mAreas, 'Hover'), 'Bereich ohne Szenario: Hover');
  Assert.IsTrue(mManual >= 1, 'kein Handschritt');
end;

procedure TAtlasSmokeScenarioTests.ProjectAndFilesExist;
begin
  TAtlasTestSets.AssertFilesExist(TAtlasTestSets.Load(cSmoke));
end;

procedure TAtlasSmokeScenarioTests.PlacesLieInTheDemoFiles;
begin
  TAtlasTestSets.AssertPlacesExist(TAtlasTestSets.Load(cSmoke));
end;

procedure TAtlasSmokeScenarioTests.OnlyKnownProbesAreUsed;
begin
  TAtlasTestSets.AssertProbesKnown(TAtlasTestSets.Load(cSmoke), TArray<string>.Create(cProbeCompletionItems,
    cProbeHoverText, cProbeSignatureText, cProbeSignatureParameter, cProbeProblemsForFile));
end;

procedure TAtlasSmokeScenarioTests.DemoProjectListsItsUnits;
var
  mProject, mProgram, mSource, mFile, mName: string;
  mProjectText, mProgramText: string;
begin
  mProject := TTestData.Path(cDemoProject);
  mProgram := TTestData.Path(cDemoProgram);
  mSource := TTestData.Path(cDemoSource);
  Assert.IsTrue((mProject <> '') and (mProgram <> '') and (mSource <> ''), 'Demo-Projekt nicht gefunden');
  mProjectText := TFile.ReadAllText(mProject, TEncoding.UTF8);
  mProgramText := TFile.ReadAllText(mProgram, TEncoding.UTF8);
  for mFile in TDirectory.GetFiles(mSource, '*.pas') do
  begin
    mName := TPath.GetFileName(mFile);
    Assert.IsTrue(Pos('Source\' + mName, mProjectText) > 0, mName + ' fehlt in AtlasDemo.dproj');
    Assert.IsTrue(Pos('Source\' + mName, mProgramText) > 0, mName + ' fehlt in AtlasDemo.dpr');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSmokeScenarioTests);

end.
