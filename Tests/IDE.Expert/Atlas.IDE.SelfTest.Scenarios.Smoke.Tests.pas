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
  System.Generics.Collections,
  Atlas.Tests.Files,
  Atlas.IDE.Base.Adapters.SelfTestProblems,
  Atlas.IDE.Editor.Adapters.SelfTestSource,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Paths,
  Atlas.IDE.SelfTest.Scenarios.Places,
  Atlas.IDE.SelfTest.Scenarios.Reader;

const
  cSmokeFile = 'Ide/Scenarios/smoke.json';
  cDemoProject = 'Ide/Demo/AtlasDemo.dproj';
  cDemoProgram = 'Ide/Demo/AtlasDemo.dpr';
  cDemoSource = 'Ide/Demo/Source';
  cMinScenarios = 10;
  cAreas: array[0..2] of string = ('Completion', 'Parameter hint', 'Findings');

/// <summary>Der Satz smoke aus dem Repository; der Test bricht ab, wenn die Datei fehlt.</summary>
function LoadSmoke: TAtlasScenarioSet;
var
  mFile: string;
begin
  mFile := TTestData.Path(cSmokeFile);
  Assert.IsTrue(mFile <> '', 'Tests/' + cSmokeFile + ' nicht gefunden');
  Result := TAtlasScenarioReader.ReadFile(mFile);
end;

/// <summary>Ob AList den Eintrag AText enthält (genau, mit Groß- und Kleinschreibung).</summary>
function Listed(const AList: TArray<string>; const AText: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or (mItem = AText);
  end;
end;

{ TAtlasSmokeScenarioTests }

procedure TAtlasSmokeScenarioTests.SetReadsWithoutErrors;
var
  mSet: TAtlasScenarioSet;
  mScenario: TAtlasScenario;
begin
  mSet := LoadSmoke;
  Assert.AreEqual('smoke', mSet.Id);
  Assert.IsTrue(Length(mSet.Scenarios) >= cMinScenarios, 'zu wenige Szenarien: ' + IntToStr(Length(mSet.Scenarios)));
  for mScenario in mSet.Scenarios do
  begin
    Assert.AreEqual('', mScenario.Invalid, mScenario.Id + ': ' + mScenario.Invalid);
  end;
end;

procedure TAtlasSmokeScenarioTests.CoversTheAreasAndHasManualSteps;
var
  mSet: TAtlasScenarioSet;
  mScenario: TAtlasScenario;
  mAreas: TArray<string>;
  mArea: string;
  mManual: Integer;
begin
  mSet := LoadSmoke;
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
    Assert.IsTrue(Listed(mAreas, mArea), 'Bereich ohne Szenario: ' + mArea);
  end;
  Assert.IsTrue(Listed(mAreas, 'Hover'), 'Bereich ohne Szenario: Hover');
  Assert.IsTrue(mManual >= 1, 'kein Handschritt');
end;

procedure TAtlasSmokeScenarioTests.ProjectAndFilesExist;
var
  mSet: TAtlasScenarioSet;
  mScenario: TAtlasScenario;
begin
  mSet := LoadSmoke;
  for mScenario in mSet.Scenarios do
  begin
    if mScenario.Manual then
    begin
      Continue;
    end;
    Assert.IsTrue(TFile.Exists(TAtlasScenarioPaths.ProjectPath(mScenario)),
      mScenario.Id + ': Projekt fehlt: ' + TAtlasScenarioPaths.ProjectPath(mScenario));
    Assert.IsTrue(TFile.Exists(TAtlasScenarioPaths.FilePath(mScenario)),
      mScenario.Id + ': Datei fehlt: ' + TAtlasScenarioPaths.FilePath(mScenario));
  end;
end;

procedure TAtlasSmokeScenarioTests.PlacesLieInTheDemoFiles;
var
  mSet: TAtlasScenarioSet;
  mScenario: TAtlasScenario;
  mText: string;
  mLine, mCharacter: Integer;
begin
  mSet := LoadSmoke;
  for mScenario in mSet.Scenarios do
  begin
    if mScenario.Manual or (mScenario.Place.Kind = TAtlasScenarioPlaceKind.None) then
    begin
      Continue;
    end;
    mText := TFile.ReadAllText(TAtlasScenarioPaths.FilePath(mScenario), TEncoding.UTF8);
    Assert.IsTrue(TAtlasScenarioPlaces.Resolve(mScenario.Place, mText, mLine, mCharacter),
      mScenario.Id + ': Stelle nicht im Text von ' + mScenario.FileName);
  end;
end;

procedure TAtlasSmokeScenarioTests.OnlyKnownProbesAreUsed;
var
  mSet: TAtlasScenarioSet;
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
  mExpectation: TAtlasScenarioExpectation;
  mKnown: TArray<string>;
begin
  mKnown := TArray<string>.Create(cProbeCompletionItems, cProbeHoverText, cProbeSignatureText,
    cProbeSignatureParameter, cProbeProblemsForFile);
  mSet := LoadSmoke;
  for mScenario in mSet.Scenarios do
  begin
    for mStep in mScenario.Steps do
    begin
      if mStep.Kind = TAtlasScenarioStepKind.WaitFor then
      begin
        Assert.IsTrue(Listed(mKnown, mStep.Condition.Probe), mScenario.Id + ': unbekannter Prüfpunkt ' +
          mStep.Condition.Probe);
      end;
    end;
    for mExpectation in mScenario.Expectations do
    begin
      Assert.IsTrue(Listed(mKnown, mExpectation.Condition.Probe), mScenario.Id + ': unbekannter Prüfpunkt ' +
        mExpectation.Condition.Probe);
    end;
  end;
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
