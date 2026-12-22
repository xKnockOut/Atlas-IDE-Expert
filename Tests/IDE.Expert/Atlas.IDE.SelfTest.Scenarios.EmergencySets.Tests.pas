unit Atlas.IDE.SelfTest.Scenarios.EmergencySets.Tests;

// Tests für die Sätze, die die IDE stören (#3926 „unload“ und „unload-packages“, #4013 „robust“): Sie lesen ohne Fehler,
// jeder Notfallpfad hat ein Szenario, und Prüfpunkte, Funktionen, Datenquellen, Module und Befehle gibt es im Quelltext.
// So bricht ein umbenannter Befehl hier und nicht erst in der IDE. Ob die Szenarien dort bestehen, zeigt erst der Lauf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasEmergencySetsTests = class
  public
    /// <summary>„robust“ hat mindestens vier Szenarien, die übrigen Sätze ihr Szenario je Modul, alle gültig.</summary>
    [Test]
    procedure SetsReadWithoutErrors;
    /// <summary>Projekt, Dateien und Stellen liegen im Demo-Projekt.</summary>
    [Test]
    procedure FilesAndPlacesExist;
    /// <summary>Alle Prüfpunkte gehören Editor, Base oder dem Ablauf selbst.</summary>
    [Test]
    procedure OnlyKnownProbesAreUsed;
    /// <summary>„robust“ löst jede Art von Störung aus.</summary>
    [Test]
    procedure RobustCoversEveryFault;
    /// <summary>Gestörte Funktionen und Datenquellen heißen wie im Quelltext.</summary>
    [Test]
    procedure FaultsNameRealTargets;
    /// <summary>„unload“ meldet je Modul ab und an, wartet dazwischen auf späte Aufrufe und vergleicht danach.</summary>
    [Test]
    procedure UnloadChecksLateCallsAndState;
    /// <summary>Packages entlädt nur der eigene Satz, und zwar immer.</summary>
    [Test]
    procedure OnlyThePackageSetUnloadsPackages;
    /// <summary>Befehle und Module der Szenarien mit Fenster gibt es in der Unit ihres Moduls.</summary>
    [Test]
    procedure WindowScenariosNameRealCommands;
    /// <summary>Aus dem Szenario je Modul wird je Modul eins, und jedes ist gültig.</summary>
    [Test]
    procedure ExpandsPerModule;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Base.Adapters.SelfTestProblems,
  Atlas.IDE.Base.Adapters.SelfTestRecovery,
  Atlas.IDE.Editor.Adapters.SelfTestSource,
  Atlas.IDE.Editor.Completion.Providers.Snippets,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.HangMeter,
  Atlas.IDE.SelfTest.Scenarios.Modules,
  Atlas.IDE.SelfTest.Scenarios.TestSets;

const
  cRobust = 'robust';
  cUnload = 'unload';
  cUnloadPackages = 'unload-packages';
  cSets: array[0..2] of string = (cRobust, cUnload, cUnloadPackages);
  cMinRobust = 4;

type
  /// <summary>Befehl eines Szenarios und die Unit (unter Packages), die ihn anlegt; Module: Kennung des Moduls und
  /// seine Klasse, '' bei Base.</summary>
  TCommandSource = record
    Command: string;
    CommandUnit: string;
    Module: string;
    ModuleUnit: string;
  end;

const
  cCommands: array[0..4] of TCommandSource = (
    (Command: 'Atlas.DiagnosticWindow';
     CommandUnit: 'Atlas.IDE.Base/Source/Core/Diagnostics/Atlas.IDE.Base.Core.Diagnostics.Timing.pas';
     Module: ''; ModuleUnit: ''),
    (Command: 'Atlas.BookmarkWindow';
     CommandUnit: 'Atlas.IDE.Bookmarks/Source/Shell/Atlas.IDE.Bookmarks.Shell.Commands.pas';
     Module: 'atlas.bookmarks';
     ModuleUnit: 'Atlas.IDE.Bookmarks/Source/Adapters/Atlas.IDE.Bookmarks.Adapters.Module.pas'),
    (Command: 'Atlas.BreakpointsWindow';
     CommandUnit: 'Atlas.IDE.Debugger/Source/Shell/Atlas.IDE.Debugger.Shell.Commands.pas';
     Module: 'atlas.debugger';
     ModuleUnit: 'Atlas.IDE.Debugger/Source/Adapters/Atlas.IDE.Debugger.Adapters.Module.pas'),
    (Command: 'Atlas.TestExplorer';
     CommandUnit: 'Atlas.IDE.Tests/Source/Shell/Atlas.IDE.Tests.Shell.Composition.pas';
     Module: 'atlas.tests';
     ModuleUnit: 'Atlas.IDE.Tests/Source/Adapters/Atlas.IDE.Tests.Adapters.Module.pas'),
    (Command: 'Atlas.Architecture';
     CommandUnit: 'Atlas.IDE.Analysis/Source/Shell/Atlas.IDE.Analysis.Shell.Commands.pas';
     Module: 'atlas.analysis';
     ModuleUnit: 'Atlas.IDE.Analysis/Source/Adapters/Atlas.IDE.Analysis.Adapters.Module.pas'));

{ TAtlasEmergencySetsTests }

procedure TAtlasEmergencySetsTests.SetsReadWithoutErrors;
begin
  TAtlasTestSets.AssertReadable(cRobust, cMinRobust);
  TAtlasTestSets.AssertReadable(cUnload, 1);
  TAtlasTestSets.AssertReadable(cUnloadPackages, 1);
end;

procedure TAtlasEmergencySetsTests.FilesAndPlacesExist;
var
  mName: string;
begin
  for mName in cSets do
  begin
    TAtlasTestSets.AssertFilesExist(TAtlasTestSets.Load(mName));
    TAtlasTestSets.AssertPlacesExist(TAtlasTestSets.Load(mName));
  end;
end;

procedure TAtlasEmergencySetsTests.OnlyKnownProbesAreUsed;
var
  mName: string;
  mKnown: TArray<string>;
  mSource: IAtlasSelfTestSource;
  mProbe: TAtlasSelfTestProbe;
begin
  mKnown := TArray<string>.Create(cProbeCompletionItems, cProbeHoverText, cProbeProblemsForFile,
    TAtlasScenarioHangMeter.cProbe);
  mSource := TAtlasSelfTestRecovery.Create(Default(TAtlasSelfTestRecoveryHost));
  for mProbe in mSource.Probes do
  begin
    mKnown := mKnown + TArray<string>.Create(mProbe.Id);
  end;
  for mName in cSets do
  begin
    TAtlasTestSets.AssertProbesKnown(TAtlasTestSets.Load(mName), mKnown);
  end;
end;

procedure TAtlasEmergencySetsTests.RobustCoversEveryFault;
var
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
  mSeen: set of TAtlasFaultKind;
begin
  mSeen := [];
  for mScenario in TAtlasTestSets.Load(cRobust).Scenarios do
  begin
    for mStep in mScenario.Steps do
    begin
      if mStep.Kind = TAtlasScenarioStepKind.Fault then
      begin
        Include(mSeen, mStep.Fault.Kind);
      end;
    end;
  end;
  Assert.IsTrue(mSeen = [Low(TAtlasFaultKind)..High(TAtlasFaultKind)]);
end;

procedure TAtlasEmergencySetsTests.FaultsNameRealTargets;
var
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
  mFeature: TAtlasFeature;
  mSnippets: TAtlasSnippetCompletionProvider;
  mProvider: string;
begin
  mSnippets := TAtlasSnippetCompletionProvider.Create(TAtlasSnippets.BuiltIn);
  try
    mProvider := mSnippets.ProviderName;
  finally
    mSnippets.Free;
  end;
  for mScenario in TAtlasTestSets.Load(cRobust).Scenarios do
  begin
    for mStep in mScenario.Steps do
    begin
      if mStep.Kind <> TAtlasScenarioStepKind.Fault then
      begin
        Continue;
      end;
      case mStep.Fault.Kind of
        TAtlasFaultKind.ProviderThrow:
          Assert.AreEqual(mProvider, mStep.Fault.Name, mScenario.Id);
        TAtlasFaultKind.TimerThrow, TAtlasFaultKind.TimerStall:
          Assert.IsTrue(TAtlasFaultPoints.FindFeature(mStep.Fault.Name, mFeature), mScenario.Id);
        TAtlasFaultKind.ServerKill, TAtlasFaultKind.ServerStall: ;
      end;
    end;
  end;
end;

procedure TAtlasEmergencySetsTests.UnloadChecksLateCallsAndState;
var
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
  mExpectation: TAtlasScenarioExpectation;
  mOrder: string;
  mProbes: TArray<string>;
begin
  for mScenario in TAtlasTestSets.Load(cUnload).Scenarios do
  begin
    mOrder := '';
    for mStep in mScenario.Steps do
    begin
      case mStep.Kind of
        TAtlasScenarioStepKind.Unload: mOrder := mOrder + 'u';
        TAtlasScenarioStepKind.Load: mOrder := mOrder + 'l';
        TAtlasScenarioStepKind.Hold: mOrder := mOrder + 'h';
        TAtlasScenarioStepKind.Command, TAtlasScenarioStepKind.Key, TAtlasScenarioStepKind.WaitFor,
          TAtlasScenarioStepKind.Fault: ;
      end;
    end;
    Assert.AreEqual('uhl', mOrder, mScenario.Id);
    mProbes := nil;
    for mExpectation in mScenario.Expectations do
    begin
      mProbes := mProbes + TArray<string>.Create(mExpectation.Condition.Probe);
    end;
    Assert.IsTrue(TAtlasTestSets.Listed(mProbes, 'module.lateCalls'), mScenario.Id);
    Assert.IsTrue(TAtlasTestSets.Listed(mProbes, 'module.state'), mScenario.Id);
  end;
end;

procedure TAtlasEmergencySetsTests.OnlyThePackageSetUnloadsPackages;
var
  mName: string;
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
begin
  for mName in cSets do
  begin
    for mScenario in TAtlasTestSets.Load(mName).Scenarios do
    begin
      for mStep in mScenario.Steps do
      begin
        if mStep.Kind = TAtlasScenarioStepKind.Unload then
        begin
          Assert.AreEqual(mName = cUnloadPackages, mStep.WholePackage, mScenario.Id);
        end;
      end;
    end;
  end;
end;

/// <summary>Zeile von cCommands zu ACommand; -1 ohne.</summary>
function IndexOfCommand(const ACommand: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := Low(cCommands) to High(cCommands) do
  begin
    if cCommands[mIndex].Command = ACommand then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Die Unit AUnit unter Packages nennt AText als Zeichenkette.</summary>
procedure AssertNamedIn(const AUnit, AText: string);
var
  mFile: string;
begin
  mFile := TTestData.Path('../Packages/' + AUnit);
  Assert.IsTrue(mFile <> '', AUnit + ' nicht gefunden');
  Assert.IsTrue(Pos(QuotedStr(AText), TFile.ReadAllText(mFile, TEncoding.UTF8)) > 0,
    Format('%s nennt %s nicht', [AUnit, AText]));
end;

procedure TAtlasEmergencySetsTests.WindowScenariosNameRealCommands;
var
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
  mIndex: Integer;
  mModule: string;
begin
  for mScenario in TAtlasTestSets.Load(cUnload).Scenarios do
  begin
    mModule := '';
    for mStep in mScenario.Steps do
    begin
      if mStep.Kind = TAtlasScenarioStepKind.Command then
      begin
        mIndex := IndexOfCommand(mStep.Command);
        Assert.IsTrue(mIndex >= 0, mScenario.Id + ': Befehl ohne Fundstelle in cCommands: ' + mStep.Command);
        AssertNamedIn(cCommands[mIndex].CommandUnit, mStep.Command);
        mModule := cCommands[mIndex].Module;
      end
      else if (mStep.Kind = TAtlasScenarioStepKind.Unload) and (mModule <> '') then
      begin
        Assert.AreEqual(mModule, mStep.Command, mScenario.Id);
        AssertNamedIn(cCommands[mIndex].ModuleUnit, mModule);
      end;
    end;
  end;
end;

procedure TAtlasEmergencySetsTests.ExpandsPerModule;
var
  mScenarios: TArray<TAtlasScenario>;
begin
  mScenarios := TAtlasScenarioModules.Expand(TAtlasTestSets.Load(cUnloadPackages).Scenarios,
    TArray<string>.Create('atlas.bookmarks', 'atlas.tests'));
  Assert.AreEqual(2, Integer(Length(mScenarios)));
  Assert.AreEqual('package.atlas.bookmarks', mScenarios[0].Id);
  Assert.AreEqual('package.atlas.tests', mScenarios[1].Id);
  Assert.AreEqual('', mScenarios[0].Invalid);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEmergencySetsTests);

end.
