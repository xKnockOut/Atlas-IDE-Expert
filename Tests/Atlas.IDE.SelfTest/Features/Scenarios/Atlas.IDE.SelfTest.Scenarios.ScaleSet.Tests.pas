unit Atlas.IDE.SelfTest.Scenarios.ScaleSet.Tests;

// Tests für den Satz „scale“ (#4381): Er liest ohne Fehler, Dateien, Befehle und Fensterkennungen gibt es im Quelltext,
// jedes Szenario mit Fenster begrenzt die Hänger, und die Zeilen, auf die er wartet, gibt das große Formular her. So
// bricht ein umbenannter Befehl hier und nicht erst in der IDE. Ob die Szenarien dort bestehen, zeigt erst der Lauf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScaleSetTests = class
  public
    /// <summary>Alle Szenarien sind gültig und warten lange genug auf den Index.</summary>
    [Test]
    procedure ReadsWithoutErrors;
    /// <summary>Projektgruppe und Dateien liegen im Repository.</summary>
    [Test]
    procedure FilesExist;
    /// <summary>Alle Prüfpunkte gehören Base oder dem Ablauf selbst.</summary>
    [Test]
    procedure OnlyKnownProbesAreUsed;
    /// <summary>Befehle und Fensterkennungen stehen in der Unit ihres Moduls.</summary>
    [Test]
    procedure CommandsAndWindowsExist;
    /// <summary>Jedes Szenario mit Atlas-Befehl begrenzt den längsten Hänger und wartet auf Zeilen.</summary>
    [Test]
    procedure WindowScenariosLimitHangs;
    /// <summary>Das erste Szenario öffnet nur: Das nächste wartet dann, bis der Index der Gruppe steht.</summary>
    [Test]
    procedure FirstScenarioOnlyOpensTheGroup;
    /// <summary>Nach dem Wechsel in den Designer beginnt die Messung neu: Seine Zeit gehört der IDE.</summary>
    [Test]
    procedure DesignerSwitchIsNotMeasured;
    /// <summary>Das Formular hat so viele Komponenten und Ereignisse, wie die Szenarien erwarten.</summary>
    [Test]
    procedure FormIsLargeEnough;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.IDE.Base.Adapters.SelfTestWindows,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.HangMeter,
  Atlas.IDE.SelfTest.Scenarios.TestSets;

const
  cScale = 'scale';
  cMinScenarios = 9;
  cMinReadyTimeoutMs = 600000;
  cDesignerKey = 'F12';
  cProbeTripped = 'guard.tripped';
  cStructure = 'AtlasStructure';
  cEventMap = 'AtlasEventMap';

type
  /// <summary>Name aus dem Satz (Befehl oder Fensterkennung) und die Unit unter Packages, die ihn festlegt.</summary>
  TNameSource = record
    Name: string;
    UnitFile: string;
  end;

const
  cNames: array[0..8] of TNameSource = (
    (Name: 'Atlas.UnitRelations';
     UnitFile: 'Atlas.IDE.Analysis/Source/Shell/Atlas.IDE.Analysis.Shell.Commands.pas'),
    (Name: 'AtlasUnitRelations';
     UnitFile: 'Atlas.IDE.Analysis/Source/Features/UnitRelations/Hosting/Atlas.IDE.Analysis.UnitRelations.Hosting.Window.pas'),
    (Name: 'Atlas.DocBrowser';
     UnitFile: 'Atlas.IDE.Help/Source/Shell/Atlas.IDE.Help.Shell.Composition.pas'),
    (Name: 'Atlas.DocBrowserHere';
     UnitFile: 'Atlas.IDE.Help/Source/Shell/Atlas.IDE.Help.Shell.Composition.pas'),
    (Name: 'AtlasDocBrowser';
     UnitFile: 'Atlas.IDE.Help/Source/Features/DocBrowser/Hosting/Atlas.IDE.Help.DocBrowser.Hosting.Window.pas'),
    (Name: 'Atlas.DesignerStructure';
     UnitFile: 'Atlas.IDE.Designer/Source/Adapters/Atlas.IDE.Designer.Adapters.Module.pas'),
    (Name: cStructure;
     UnitFile: 'Atlas.IDE.Designer/Source/Features/Forms/Hosting/Atlas.IDE.Designer.Forms.Hosting.StructureDock.pas'),
    (Name: 'Atlas.DesignerEventMap';
     UnitFile: 'Atlas.IDE.Designer/Source/Adapters/Atlas.IDE.Designer.Adapters.Module.pas'),
    (Name: cEventMap;
     UnitFile: 'Atlas.IDE.Designer/Source/Features/Forms/Hosting/Atlas.IDE.Designer.Forms.Hosting.EventDock.pas'));

/// <summary>AName steht als Zeichenkette in der Unit, die cNames dafür nennt.</summary>
procedure AssertNamed(const AScenario, AName: string);
var
  mSource: TNameSource;
  mFile: string;
begin
  for mSource in cNames do
  begin
    if mSource.Name = AName then
    begin
      mFile := TTestData.Path('../Packages/' + mSource.UnitFile);
      Assert.IsTrue(mFile <> '', mSource.UnitFile + ' nicht gefunden');
      Assert.IsTrue(Pos(QuotedStr(AName), TFile.ReadAllText(mFile, TEncoding.UTF8)) > 0,
        Format('%s nennt %s nicht', [mSource.UnitFile, AName]));
      Exit;
    end;
  end;
  Assert.Fail(Format('%s: ohne Fundstelle in cNames: %s', [AScenario, AName]));
end;

/// <summary>So oft kommt APart in AText vor.</summary>
function CountOf(const APart, AText: string): Integer;
begin
  Result := (Length(AText) - Length(AText.Replace(APart, ''))) div Length(APart);
end;

/// <summary>Die Zeilen, auf die der Satz im Fenster AWindow wartet; 0 ohne.</summary>
function ExpectedRows(const AWindow: string): Integer;
var
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
begin
  Result := 0;
  for mScenario in TAtlasTestSets.Load(cScale).Scenarios do
  begin
    for mStep in mScenario.Steps do
    begin
      if (mStep.Condition.Probe = cProbeWindowRows) and (mStep.Condition.Argument = AWindow) then
      begin
        Result := mStep.Condition.Number;
      end;
    end;
  end;
end;

/// <summary>Wartet AScenario auf die Zeilen eines Fensters?</summary>
function WaitsForRows(const AScenario: TAtlasScenario): Boolean;
var
  mStep: TAtlasScenarioStep;
begin
  Result := False;
  for mStep in AScenario.Steps do
  begin
    Result := Result or (mStep.Condition.Probe = cProbeWindowRows);
  end;
end;

/// <summary>Verlangt AScenario am Ende „hang.max unter N“?</summary>
function LimitsHangs(const AScenario: TAtlasScenario): Boolean;
var
  mExpectation: TAtlasScenarioExpectation;
begin
  Result := False;
  for mExpectation in AScenario.Expectations do
  begin
    Result := Result or ((mExpectation.Condition.Probe = TAtlasScenarioHangMeter.cProbe) and
      (mExpectation.Condition.Compare = TAtlasScenarioCompare.Below));
  end;
end;

{ TAtlasScaleSetTests }

procedure TAtlasScaleSetTests.ReadsWithoutErrors;
begin
  TAtlasTestSets.AssertReadable(cScale, cMinScenarios);
  Assert.IsTrue(TAtlasTestSets.Load(cScale).ReadyTimeoutMs >= cMinReadyTimeoutMs);
end;

procedure TAtlasScaleSetTests.FilesExist;
begin
  TAtlasTestSets.AssertFilesExist(TAtlasTestSets.Load(cScale));
end;

procedure TAtlasScaleSetTests.OnlyKnownProbesAreUsed;
begin
  TAtlasTestSets.AssertProbesKnown(TAtlasTestSets.Load(cScale),
    TArray<string>.Create(cProbeWindowRows, cProbeTripped, TAtlasScenarioHangMeter.cProbe));
end;

procedure TAtlasScaleSetTests.CommandsAndWindowsExist;
var
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
begin
  for mScenario in TAtlasTestSets.Load(cScale).Scenarios do
  begin
    for mStep in mScenario.Steps do
    begin
      if mStep.Kind = TAtlasScenarioStepKind.Command then
      begin
        AssertNamed(mScenario.Id, mStep.Command);
      end
      else if mStep.Condition.Probe = cProbeWindowRows then
      begin
        AssertNamed(mScenario.Id, mStep.Condition.Argument);
      end;
    end;
  end;
end;

procedure TAtlasScaleSetTests.WindowScenariosLimitHangs;
var
  mScenario: TAtlasScenario;
  mWindows: Integer;
begin
  mWindows := 0;
  for mScenario in TAtlasTestSets.Load(cScale).Scenarios do
  begin
    if WaitsForRows(mScenario) then
    begin
      Inc(mWindows);
      Assert.IsTrue(LimitsHangs(mScenario), mScenario.Id);
    end;
  end;
  Assert.IsTrue(mWindows >= 4, 'je Fenster ein Szenario');
end;

procedure TAtlasScaleSetTests.FirstScenarioOnlyOpensTheGroup;
var
  mFirst: TAtlasScenario;
begin
  mFirst := TAtlasTestSets.Load(cScale).Scenarios[0];
  Assert.IsFalse(WaitsForRows(mFirst), mFirst.Id);
  Assert.IsFalse(LimitsHangs(mFirst), mFirst.Id);
end;

procedure TAtlasScaleSetTests.DesignerSwitchIsNotMeasured;
var
  mScenario: TAtlasScenario;
  mSwitches: Integer;
begin
  mSwitches := 0;
  for mScenario in TAtlasTestSets.Load(cScale).Scenarios do
  begin
    if LimitsHangs(mScenario) and (mScenario.Steps[0].Command = cDesignerKey) then
    begin
      Inc(mSwitches);
      Assert.AreEqual(Ord(TAtlasScenarioStepKind.Restart), Ord(mScenario.Steps[1].Kind), mScenario.Id);
    end;
  end;
  Assert.IsTrue(mSwitches >= 3, 'Struktur, Ereignis-Karte und Ruhe');
end;

procedure TAtlasScaleSetTests.FormIsLargeEnough;
var
  mFile, mText: string;
begin
  mFile := TTestData.Path('Ide/Scale/Scale.BigForm.dfm');
  Assert.IsTrue(mFile <> '', 'Scale.BigForm.dfm nicht gefunden (Tools/New-ScaleForm.ps1)');
  mText := TFile.ReadAllText(mFile, TEncoding.UTF8);
  Assert.IsTrue(ExpectedRows(cStructure) > 0);
  Assert.IsTrue(CountOf('object ', mText) > ExpectedRows(cStructure), 'Komponenten');
  Assert.IsTrue(ExpectedRows(cEventMap) > 0);
  Assert.IsTrue(CountOf('  On', mText) >= ExpectedRows(cEventMap), 'Ereignisse');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScaleSetTests);

end.
