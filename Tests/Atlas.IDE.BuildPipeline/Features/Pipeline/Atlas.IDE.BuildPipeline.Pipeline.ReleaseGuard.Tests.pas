unit Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard.Tests;

// Tests für den Release-Build-Wächter (#533) mit gefälschten Projektoptionen,
// ohne IDE: Textform der Prüfungen, Release-Konfigurationen, jede Prüfung,
// Leck-Meldung im Projektquelltext, Versionen, Ausgabeordner und der Ablauf
// über die Compile-Ereignisse (#527) mit build.gate (#529).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasReleaseGuardTests = class
  public
    [Test]
    procedure ChecksTextDefaultsAndParse;
    [Test]
    procedure NewChecksTextAndTargets;
    [Test]
    procedure DebugUnitsSettingText;
    [Test]
    procedure ReleaseConfigurations;
    /// <summary>Debug-Build, Syntaxprüfung, Clean und Hintergrundprüfung: keine Prüfung.</summary>
    [Test]
    procedure AppliesOnlyToReleaseBuilds;
    [Test]
    procedure CleanReleaseHasNoFindings;
    [Test]
    procedure DebugDefineReported;
    [Test]
    procedure DisabledCheckReportsNothing;
    [Test]
    procedure CompilerOptionsAgainstTargets;
    [Test]
    procedure MissingOptionsUseCompilerDefaults;
    [Test]
    procedure LeakReportOutsideDebugBlock;
    [Test]
    procedure LeakReportGuardedOrHarmless;
    [Test]
    procedure LeakReportBehindNotRelease;
    [Test]
    procedure OptimizationAndDebugDcus;
    [Test]
    procedure RuntimePackagesAgainstDebugOrTarget;
    [Test]
    procedure DebugUnitsInProgramUses;
    [Test]
    procedure DebugUnitsGuardedOrHarmless;
    [Test]
    procedure DebugUnitsMasksAndFastMM;
    [Test]
    procedure UsedUnitsOfProgram;
    [Test]
    procedure VersionMissingOrUnchanged;
    [Test]
    procedure OutputFolderSameAsDebug;
    [Test]
    procedure PackagesSkipSourceAndOutput;
    /// <summary>build.gate = block: derselbe Build startet nicht; warn und off melden nur.</summary>
    [Test]
    procedure GateBlocksBuild;
    /// <summary>#3616: Antwortet OSV.dev nicht, meldet der Wächter das auch mit block nur; mit einem weiteren
    /// Verstoß bricht er ab.</summary>
    [Test]
    procedure MissingAnswerFromOsvNeverBlocks;
    /// <summary>Ebenso, wenn der Server zur ganzen Stückliste keine brauchbare Antwort gab.</summary>
    [Test]
    procedure UncheckedBillOfMaterialsNeverBlocks;
    /// <summary>Zweiter Build mit denselben Verstößen binnen 10 s läuft (bewusst übergangen).</summary>
    [Test]
    procedure SecondBuildWithinOverrideRuns;
    /// <summary>#2639: Mit build.gateOverride fragt der Wächter nach dem Abbruch und übergeht nicht mehr still;
    /// ein Auftrag ohne Benutzer wird blockiert, ohne dass gefragt wird.</summary>
    [Test]
    procedure OverrideOfferedAsksAfterTheCancelAndNeverForJobs;
    /// <summary>#2639: Mit Erlaubnis läuft genau ein Build trotz block, der Wächter meldet ihn als übersteuert; der
    /// nächste Build wird wieder geprüft.</summary>
    [Test]
    procedure GrantLetsExactlyOneBuildRun;
    [Test]
    procedure RemembersVersionAfterSuccess;
    [Test]
    procedure DebugBuildIsNotRead;
    /// <summary>build.gateByBranch (#2634): Dieselbe Stufe wie bei der Prüfung vor dem Compile; der Bericht nennt
    /// den Branch.</summary>
    [Test]
    procedure BranchMappingSetsTheGate;
    /// <summary>Die Einstellung trägt die ermittelte Stufe samt Herkunft.</summary>
    [Test]
    procedure SettingsCarryTheLevel;
    /// <summary>#2302: Ein blockierter Release-Build meldet einen abbrechenden Schritt, der Compile steht als nicht
    /// gelaufen dahinter.</summary>
    [Test]
    procedure StepOfBlockedBuildCancels;
    /// <summary>#2302: Für eine Debug-Konfiguration meldet der Wächter keinen Schritt.</summary>
    [Test]
    procedure NoStepForDebugConfiguration;
  end;

  /// <summary>#2642: Version gegen eine Quelle, DPI-Manifest und Map-Datei.</summary>
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasReleaseDeliveryTests = class
  public
    [Test]
    procedure DeliveryChecksTextAndTargets;
    [Test]
    procedure VersionAgainstTheSource;
    [Test]
    procedure VersionWithoutSourceOrValueIsNotChecked;
    [Test]
    procedure MapFileLevels;
    [Test]
    procedure DpiModeOfTheDefaultManifest;
    [Test]
    procedure DpiOfAnOwnManifest;
    [Test]
    procedure DpiNotReportedWithoutManifestOrForPackages;
    [Test]
    procedure DpiOfManifestText;
    [Test]
    procedure DeliveryChecksCanBeSwitchedOff;
    [Test]
    procedure VersionSourceSettingText;
    [Test]
    procedure SbomChecksOnlyWithProblems;
    [Test]
    procedure SbomProblemsBecomeFindings;
    /// <summary>Eine bekannte Schwachstelle (#3616) behält die Meldung des Servers und die Fundstelle.</summary>
    [Test]
    procedure SbomVulnerabilityKeepsTheServerText;
    [Test]
    procedure SbomSettingValues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Build.GateBranches,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseSource,
  Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard;

const
  cDefaultChecks = 'debugDefine,debugInfo=off,stackFrames=off,assertions=off,rangeChecks=off,overflowChecks=off,' +
    'optimization=on,debugDcus=off,runtimePackages=asDebug,memoryLeaks,debugUnits,versionInfo,versionMatches,outputFolder,dpiAware,mapFile=detailed,sbom,buildEvents';
  /// <summary>Text von build.releaseChecks vor #2301: ohne die vier neuen Prüfungen.</summary>
  cOldChecks = 'debugDefine,debugInfo=off,stackFrames=off,assertions=off,rangeChecks=off,overflowChecks=off,' +
    'memoryLeaks,versionInfo,outputFolder';
  /// <summary>Vorlage der IDE für das Manifest; der DPI-Modus steht dann in AppDPIAwarenessMode.</summary>
  cDefaultManifest = '$(BDS)\bin\default_app.manifest';
  cCleanSource = 'program Kasse;'#13#10#13#10'uses'#13#10'  Vcl.Forms;'#13#10#13#10'begin'#13#10 +
    '  Application.Initialize;'#13#10'  Application.Run;'#13#10'end.'#13#10;

function Settings(const AGate, AChecks: string): TAtlasReleaseSettings;
begin
  Result := TAtlasReleaseSettings.Create(True, AGate, 'Release', AChecks);
end;

/// <summary>Optionen eines sauberen Release-Builds.</summary>
function GoodOptions: TAtlasReleaseOptions;
begin
  Result := Default(TAtlasReleaseOptions);
  Result.Project := 'C:\P\Kasse.dproj';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
  Result.Defines := ['RELEASE'];
  Result.DebugInformation := '0';
  Result.DebugInfoInExe := 'false';
  Result.StackFrames := 'false';
  Result.Assertions := 'false';
  Result.IncludeVersionInfo := 'true';
  Result.VersionKeys := 'CompanyName=Firma;FileVersion=1.2.0.0;ProductVersion=1.2';
  Result.OutputFolder := '.\$(Platform)\$(Config)';
  Result.MapFile := '3';
  Result.DpiMode := 'PerMonitorV2';
  Result.ManifestFile := cDefaultManifest;
  Result.HasDebugConfiguration := True;
  Result.DebugOutputFolder := '.\$(Platform)\$(Config)';
  Result.SourceFile := 'C:\P\Kasse.dpr';
  Result.Source := cCleanSource;
  Result.LastVersion := '1.1.0.0';
end;

function Issues(const AFindings: TAtlasReleaseFindings): string;
var
  mItem: TAtlasReleaseFinding;
begin
  Result := '';
  for mItem in AFindings do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + TAtlasReleaseGuard.cOptionNames[mItem.Issue];
  end;
end;

function Project(const AConfiguration: string; AKind: TAtlasCompileKind): TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'C:\P\Kasse.dproj';
  Result.Kind := AKind;
  Result.Configuration := AConfiguration;
  Result.Platform := 'Win64';
end;

{ TAtlasReleaseGuardTests }

procedure TAtlasReleaseGuardTests.ChecksTextDefaultsAndParse;
var
  mChecks: TAtlasReleaseChecks;
begin
  Assert.AreEqual(cDefaultChecks, TAtlasReleaseChecks.Defaults.ToText);
  Assert.AreEqual(cDefaultChecks, TAtlasReleaseChecks.Normalized(''));
  mChecks := TAtlasReleaseChecks.Parse(' -Assertions ; rangeChecks=on, unbekannt, -memoryLeaks, debugInfo=true');
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.Assertions].Enabled);
  Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.RangeChecks].Enabled);
  Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.RangeChecks].Expected);
  Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.DebugInfo].Expected);
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.MemoryLeaks].Enabled);
  Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.VersionInfo].Enabled, 'fehlende Namen mit Vorgabe');
  Assert.AreEqual('debugDefine,debugInfo=on,stackFrames=off,-assertions=off,rangeChecks=on,overflowChecks=off,' +
    'optimization=on,debugDcus=off,runtimePackages=asDebug,-memoryLeaks,debugUnits,versionInfo,versionMatches,outputFolder,dpiAware,mapFile=detailed,sbom,buildEvents',
    mChecks.ToText);
  // Sollwert bleibt auch bei einer abgeschalteten Prüfung erhalten.
  Assert.AreEqual(mChecks.ToText, TAtlasReleaseChecks.Normalized(mChecks.ToText));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, TAtlasBuildPipelineSettings.GateOf(' BLOCK '));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Warn, TAtlasBuildPipelineSettings.GateOf('warn'));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, TAtlasBuildPipelineSettings.GateOf('irgendwas'));
end;

procedure TAtlasReleaseGuardTests.NewChecksTextAndTargets;
var
  mChecks: TAtlasReleaseChecks;
begin
  // Der Text vor #2301 bleibt lesbar; die neuen Namen erscheinen mit ihrer Vorgabe in Normalized.
  Assert.AreEqual(cDefaultChecks, TAtlasReleaseChecks.Normalized(cOldChecks));
  Assert.IsTrue(TAtlasReleaseChecks.Parse(cOldChecks).Items[TAtlasReleaseCheck.Optimization].Enabled);
  Assert.IsTrue(TAtlasReleaseChecks.Parse(cOldChecks).Items[TAtlasReleaseCheck.Optimization].Expected, 'Soll an');
  Assert.IsFalse(TAtlasReleaseChecks.Parse(cOldChecks).Items[TAtlasReleaseCheck.DebugDcus].Expected, 'Soll aus');
  Assert.IsTrue(TAtlasReleaseChecks.Parse(cOldChecks).Items[TAtlasReleaseCheck.RuntimePackages].FollowsDebug,
    'Vorgabe wie Debug');
  mChecks := TAtlasReleaseChecks.Parse('-optimization=off, debugDcus=on, runtimePackages=OFF, -debugUnits');
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.Optimization].Enabled);
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.Optimization].Expected);
  Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.DebugDcus].Expected);
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.RuntimePackages].FollowsDebug);
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.RuntimePackages].Expected);
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.DebugUnits].Enabled);
  Assert.AreEqual('debugDefine,debugInfo=off,stackFrames=off,assertions=off,rangeChecks=off,overflowChecks=off,' +
    '-optimization=off,debugDcus=on,runtimePackages=off,memoryLeaks,-debugUnits,versionInfo,versionMatches,outputFolder,dpiAware,mapFile=detailed,sbom,buildEvents',
    mChecks.ToText);
  Assert.AreEqual(mChecks.ToText, TAtlasReleaseChecks.Normalized(mChecks.ToText));
  Assert.IsTrue(TAtlasReleaseChecks.Parse('runtimePackages=on').Items[TAtlasReleaseCheck.RuntimePackages].Expected);
  Assert.IsTrue(TAtlasReleaseChecks.Parse('runtimePackages=asDebug').Items[TAtlasReleaseCheck.RuntimePackages]
    .FollowsDebug);
  Assert.IsFalse(TAtlasReleaseChecks.Parse('runtimePackages=on').Items[TAtlasReleaseCheck.RuntimePackages]
    .FollowsDebug);
  Assert.AreEqual('debugDefine,debugInfo=off,stackFrames=off,assertions=off,rangeChecks=off,overflowChecks=off,' +
    'optimization=on,debugDcus=off,runtimePackages=on,memoryLeaks,debugUnits,versionInfo,versionMatches,outputFolder,dpiAware,mapFile=detailed,sbom,buildEvents',
    TAtlasReleaseChecks.Normalized('runtimePackages=on'));
end;

procedure TAtlasReleaseGuardTests.DebugUnitsSettingText;
begin
  Assert.AreEqual('TestInsight.*', TAtlasBuildPipelineSettings.cDefaultDebugUnits);
  Assert.AreEqual('', TAtlasBuildPipelineSettings.NormalizedDebugUnits(' ; '), 'bewusst leer: nur FastMM4');
  Assert.AreEqual('TestInsight.*, FastMM4Debug', TAtlasBuildPipelineSettings.NormalizedDebugUnits(
    '["TestInsight.*", "FastMM4Debug"]'));
  Assert.AreEqual('A, B*', TAtlasBuildPipelineSettings.NormalizedDebugUnits(' A ;; B* , a'));
  Assert.AreEqual<Integer>(1, Length(TAtlasReleaseSettings.Create(True, 'off', 'Release', '').DebugUnits));
  Assert.AreEqual<Integer>(2, Length(TAtlasReleaseSettings.Create(True, 'off', 'Release', '')
    .WithDebugUnits('A, B').DebugUnits));
  Assert.AreEqual<Integer>(0, Length(TAtlasReleaseSettings.Create(True, 'off', 'Release', '')
    .WithDebugUnits('').DebugUnits));
end;

procedure TAtlasReleaseGuardTests.ReleaseConfigurations;
var
  mValue: TAtlasReleaseSettings;
begin
  mValue := TAtlasReleaseSettings.Create(True, 'off', 'Ship; staging, Ship', cDefaultChecks);
  Assert.AreEqual(2, Integer(Length(mValue.Configurations)));
  Assert.IsTrue(mValue.IsRelease('Release'), 'Release gilt immer');
  Assert.IsTrue(mValue.IsRelease('release'));
  Assert.IsTrue(mValue.IsRelease('SHIP'));
  Assert.IsTrue(mValue.IsRelease('Staging'));
  Assert.IsFalse(mValue.IsRelease('Debug'));
  Assert.IsFalse(mValue.IsRelease(''));
  Assert.AreEqual('Release, Ship', TAtlasBuildPipelineSettings.NormalizedConfigurations('["Release", "Ship"]'));
  Assert.AreEqual('Release', TAtlasBuildPipelineSettings.NormalizedConfigurations(' Release ,, release'));
end;

procedure TAtlasReleaseGuardTests.AppliesOnlyToReleaseBuilds;
var
  mValue: TAtlasReleaseSettings;
  mInfo: TAtlasCompileProject;
begin
  mValue := Settings('off', cDefaultChecks);
  Assert.IsTrue(TAtlasReleaseGuard.Applies(mValue, Project('Release', TAtlasCompileKind.Build)));
  Assert.IsTrue(TAtlasReleaseGuard.Applies(mValue, Project('Release', TAtlasCompileKind.Make)));
  Assert.IsFalse(TAtlasReleaseGuard.Applies(mValue, Project('Debug', TAtlasCompileKind.Build)), 'Debug-Build');
  Assert.IsFalse(TAtlasReleaseGuard.Applies(mValue, Project('Release', TAtlasCompileKind.Check)), 'Syntaxprüfung');
  Assert.IsFalse(TAtlasReleaseGuard.Applies(mValue, Project('Release', TAtlasCompileKind.Clean)), 'Clean');
  mInfo := Project('Release', TAtlasCompileKind.Make);
  mInfo.Background := True;
  Assert.IsFalse(TAtlasReleaseGuard.Applies(mValue, mInfo), 'Hintergrundprüfung #548');
  mInfo.Background := False;
  mInfo.RequestedBy := 'mcp';
  Assert.IsTrue(TAtlasReleaseGuard.Applies(mValue, mInfo), 'Auftrag #261/#764');
  mValue.Enabled := False;
  Assert.IsFalse(TAtlasReleaseGuard.Applies(mValue, Project('Release', TAtlasCompileKind.Build)), 'abgeschaltet');
end;

procedure TAtlasReleaseGuardTests.CleanReleaseHasNoFindings;
begin
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), GoodOptions)));
end;

procedure TAtlasReleaseGuardTests.DebugDefineReported;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  mOptions.Defines := ['RELEASE', 'debug', 'USE_LOG'];
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('DCC_Define', Issues(mFindings));
  Assert.AreEqual('DEBUG', mFindings[0].Value);
  Assert.AreEqual('release-debug-define', mFindings[0].Rule);
end;

procedure TAtlasReleaseGuardTests.DisabledCheckReportsNothing;
var
  mOptions: TAtlasReleaseOptions;
begin
  mOptions := GoodOptions;
  mOptions.Defines := ['DEBUG'];
  mOptions.Assertions := 'true';
  Assert.AreEqual('DCC_AssertionsAtRuntime', Issues(TAtlasReleaseGuard.Evaluate(
    Settings('block', '-debugDefine'), mOptions)));
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', '-debugDefine,-assertions'), mOptions)));
end;

procedure TAtlasReleaseGuardTests.CompilerOptionsAgainstTargets;
var
  mOptions: TAtlasReleaseOptions;
begin
  mOptions := GoodOptions;
  mOptions.DebugInformation := '2';
  mOptions.DebugInfoInExe := 'true';
  mOptions.StackFrames := 'true';
  mOptions.Assertions := 'true';
  mOptions.RangeChecks := 'true';
  mOptions.OverflowChecks := 'true';
  Assert.AreEqual('DCC_DebugInformation,DCC_DebugInfoInExe,DCC_GenerateStackFrames,DCC_AssertionsAtRuntime,' +
    'DCC_RangeChecking,DCC_IntegerOverflowCheck', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks),
    mOptions)));
  // Sollwert an: Bereichs- und Überlaufprüfung erwünscht, Debug-Informationen auch (dann zählt das Linken nicht).
  Assert.AreEqual('DCC_GenerateStackFrames,DCC_AssertionsAtRuntime', Issues(TAtlasReleaseGuard.Evaluate(
    Settings('off', 'debugInfo=on,rangeChecks=on,overflowChecks=on'), mOptions)));
  mOptions := GoodOptions;
  Assert.AreEqual('DCC_RangeChecking,DCC_IntegerOverflowCheck', Issues(TAtlasReleaseGuard.Evaluate(
    Settings('off', 'rangeChecks=on,overflowChecks=on'), mOptions)), 'Soll an, Option aus');
  mOptions.DebugInformation := '1';
  Assert.AreEqual('DCC_DebugInformation', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks),
    mOptions)), 'begrenzte Debug-Informationen zählen als an');
end;

procedure TAtlasReleaseGuardTests.MissingOptionsUseCompilerDefaults;
var
  mOptions: TAtlasReleaseOptions;
begin
  mOptions := GoodOptions;
  mOptions.DebugInformation := '';
  mOptions.DebugInfoInExe := '';
  mOptions.StackFrames := '';
  mOptions.Assertions := '';
  // $D+ und $C+ sind Vorgabe des Compilers, $W-, $R-, $Q- ebenso.
  Assert.AreEqual('DCC_DebugInformation,DCC_AssertionsAtRuntime',
    Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
  Assert.IsTrue(TAtlasReleaseGuard.IsOn('True', False));
  Assert.IsFalse(TAtlasReleaseGuard.IsOn('0', True));
  Assert.IsTrue(TAtlasReleaseGuard.IsOn('$(Unbekannt)', True));
end;

procedure TAtlasReleaseGuardTests.LeakReportOutsideDebugBlock;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  Assert.AreEqual(3, TAtlasReleaseGuard.LeakReportLine(
    'program Kasse;'#13#10'begin'#13#10'  ReportMemoryLeaksOnShutdown := True;'#13#10'end.'));
  // Im Zweig von {$IFNDEF DEBUG} bzw. nach {$ENDIF} gilt es auch im Release.
  Assert.AreEqual(4, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IFNDEF DEBUG}'#10'{ Kommentar'#10'}System.ReportMemoryLeaksOnShutdown:=true;'#10'{$ENDIF}'#10'end.'));
  Assert.AreEqual(5, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IFDEF DEBUG}'#10'  X := 1;'#10'{$ENDIF}'#10'  ReportMemoryLeaksOnShutdown := True;'#10'end.'));
  Assert.AreEqual(4, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IFDEF DEBUG}'#10'{$ELSE}'#10'  ReportMemoryLeaksOnShutdown := True;'#10'{$ENDIF}'#10'end.'));
  mOptions := GoodOptions;
  mOptions.Source := 'begin'#13#10'  ReportMemoryLeaksOnShutdown := True;'#13#10'end.';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('ReportMemoryLeaksOnShutdown', Issues(mFindings));
  Assert.AreEqual('C:\P\Kasse.dpr', mFindings[0].FileName);
  Assert.AreEqual(2, mFindings[0].Line);
end;

procedure TAtlasReleaseGuardTests.LeakReportGuardedOrHarmless;
begin
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(cCleanSource));
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'  {$IFDEF DEBUG}'#10'  ReportMemoryLeaksOnShutdown := True;'#10'  {$ENDIF}'#10'end.'));
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IF Defined(Debug) and (CompilerVersion > 30)}'#10'ReportMemoryLeaksOnShutdown := True;'#10 +
    '{$IFEND}'#10'end.'));
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IFNDEF DEBUG}'#10'{$ELSE}'#10'ReportMemoryLeaksOnShutdown := True;'#10'{$ENDIF}'#10'end.'));
  // Verschachtelt in einem anderen Block innerhalb von DEBUG.
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(
    '{$IFDEF DEBUG}'#10'{$IFDEF WIN64}'#10'ReportMemoryLeaksOnShutdown := True;'#10'{$ENDIF}'#10'{$ENDIF}'));
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'  // ReportMemoryLeaksOnShutdown := True;'#10'  { ReportMemoryLeaksOnShutdown := True }'#10 +
    '  (* ReportMemoryLeaksOnShutdown := True *)'#10'  S := ''ReportMemoryLeaksOnShutdown := True'';'#10 +
    '  ReportMemoryLeaksOnShutdown := DebugHook <> 0;'#10'  ReportMemoryLeaksOnShutdown := False;'#10'end.'));
end;

procedure TAtlasReleaseGuardTests.LeakReportBehindNotRelease;
begin
  // {$IFNDEF RELEASE} ist eine Klammer wie {$IFDEF DEBUG} (#2301): im Release fällt der Zweig weg.
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IFNDEF RELEASE}'#10'ReportMemoryLeaksOnShutdown := True;'#10'{$ENDIF}'#10'end.'));
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IFDEF RELEASE}'#10'{$ELSE}'#10'ReportMemoryLeaksOnShutdown := True;'#10'{$ENDIF}'#10'end.'));
  Assert.AreEqual(0, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IF not Defined(RELEASE)}'#10'ReportMemoryLeaksOnShutdown := True;'#10'{$IFEND}'#10'end.'));
  // Im Zweig von {$IFDEF RELEASE} gilt es im Release.
  Assert.AreEqual(3, TAtlasReleaseGuard.LeakReportLine(
    'begin'#10'{$IFDEF RELEASE}'#10'ReportMemoryLeaksOnShutdown := True;'#10'{$ENDIF}'#10'end.'));
end;

procedure TAtlasReleaseGuardTests.OptimizationAndDebugDcus;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)),
    'fehlende Optionen: Vorgabe des Compilers (Optimierung an, Debug-DCUs aus)');
  mOptions.Optimization := 'false';
  mOptions.DebugDcus := 'true';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('DCC_Optimize,DCC_DebugDCUs', Issues(mFindings));
  Assert.AreEqual('release-optimization', mFindings[0].Rule);
  Assert.IsTrue(mFindings[0].Expected, 'Optimierung soll an sein');
  Assert.AreEqual('release-debug-dcus', mFindings[1].Rule);
  Assert.IsFalse(mFindings[1].Expected, 'Debug-DCUs sollen aus sein');
  // Soll umgestellt: Profiling-Build mit bewusst abgeschalteter Optimierung.
  Assert.AreEqual('DCC_DebugDCUs', Issues(TAtlasReleaseGuard.Evaluate(Settings('off',
    'optimization=off,debugDcus=off'), mOptions)));
  Assert.AreEqual('DCC_Optimize', Issues(TAtlasReleaseGuard.Evaluate(Settings('off',
    'optimization,debugDcus=on'), mOptions)));
  // Prüfung aus.
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', '-optimization,-debugDcus'), mOptions)));
  // Aktiv, aber in Ordnung.
  mOptions.Optimization := 'true';
  mOptions.DebugDcus := '0';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
end;

procedure TAtlasReleaseGuardTests.RuntimePackagesAgainstDebugOrTarget;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  // Vorgabe asDebug: gleich wie Debug (hier beide aus) meldet nichts.
  mOptions.RuntimePackages := 'false';
  mOptions.DebugRuntimePackages := 'false';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
  mOptions.RuntimePackages := 'true';
  mOptions.DebugRuntimePackages := 'true';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)),
    'gleich wie Debug, auch wenn beide an sind');
  // Release an, Debug aus: die Exe läuft beim Kunden nur mit den BPLs.
  mOptions.DebugRuntimePackages := 'false';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('UsePackages', Issues(mFindings));
  Assert.AreEqual('release-runtime-packages', mFindings[0].Rule);
  Assert.IsTrue(mFindings[0].FollowsDebug);
  Assert.IsFalse(mFindings[0].Expected, 'Debug hat sie aus');
  // Der Unterschied zählt in beide Richtungen.
  mOptions.RuntimePackages := 'false';
  mOptions.DebugRuntimePackages := 'true';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('UsePackages', Issues(mFindings));
  Assert.IsTrue(mFindings[0].Expected, 'Debug hat sie an');
  // Ohne Konfiguration Debug fehlt der Vergleich.
  mOptions.HasDebugConfiguration := False;
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
  // Soll fest: aus bzw. an, unabhängig von Debug.
  mOptions.HasDebugConfiguration := True;
  mOptions.RuntimePackages := 'true';
  mOptions.DebugRuntimePackages := 'true';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', 'runtimePackages=off'), mOptions);
  Assert.AreEqual('UsePackages', Issues(mFindings));
  Assert.IsFalse(mFindings[0].FollowsDebug);
  Assert.IsFalse(mFindings[0].Expected);
  mOptions.RuntimePackages := 'false';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', 'runtimePackages=off'), mOptions)));
  Assert.AreEqual('UsePackages', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', 'runtimePackages=on'),
    mOptions)));
  // Prüfung aus; Packages (.dpk) haben keine auslieferbare Exe.
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', '-runtimePackages=on'), mOptions)));
  mOptions.IsPackage := True;
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', 'runtimePackages=on'), mOptions)));
end;

const
  cDevSource = 'program Kasse;'#13#10#13#10'uses'#13#10'  Vcl.Forms,'#13#10'  TestInsight.Client,'#13#10 +
    '  Kasse.Main in ''Kasse.Main.pas'' {MainForm},'#13#10'  TestInsight.DUnitX;'#13#10#13#10'begin'#13#10'end.'#13#10;

procedure TAtlasReleaseGuardTests.DebugUnitsInProgramUses;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  mOptions.Source := cDevSource;
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('uses,uses', Issues(mFindings));
  Assert.AreEqual('release-debug-units', mFindings[0].Rule);
  Assert.AreEqual('TestInsight.Client', mFindings[0].Value);
  Assert.AreEqual('C:\P\Kasse.dpr', mFindings[0].FileName);
  Assert.AreEqual(5, mFindings[0].Line);
  Assert.AreEqual('TestInsight.DUnitX', mFindings[1].Value);
  Assert.AreEqual(7, mFindings[1].Line);
  // Prüfung aus; ohne Quelltext und bei Packages nichts.
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', '-debugUnits'), mOptions)));
  mOptions.IsPackage := True;
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
  mOptions.IsPackage := False;
  mOptions.Source := '';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
end;

procedure TAtlasReleaseGuardTests.DebugUnitsGuardedOrHarmless;
var
  mOptions: TAtlasReleaseOptions;

  function Count(const ASource: string): Integer;
  begin
    mOptions.Source := ASource;
    Result := Length(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions));
  end;

begin
  mOptions := GoodOptions;
  Assert.AreEqual(0, Count(cCleanSource), 'TestInsight nur im Testprojekt: hier nicht in der uses');
  Assert.AreEqual(0, Count('program P;'#10'uses'#10'  A,'#10'{$IFDEF DEBUG}'#10'  TestInsight.Client,'#10'{$ENDIF}'#10 +
    '  B;'#10'begin end.'));
  Assert.AreEqual(0, Count('program P;'#10'uses'#10'  A,'#10'{$IFNDEF RELEASE}'#10'  TestInsight.Client,'#10 +
    '{$ENDIF}'#10'  B;'#10'begin end.'));
  Assert.AreEqual(0, Count('program P;'#10'uses'#10'  A,'#10'{$IF Defined(DEBUG)}'#10'  TestInsight.Client,'#10 +
    '{$IFEND}'#10'  B;'#10'begin end.'));
  Assert.AreEqual(0, Count('program P;'#10'uses'#10'{$IFDEF DEBUG}'#10'  TestInsight.Client'#10'{$ELSE}'#10 +
    '  Vcl.Forms'#10'{$ENDIF};'#10'begin end.'));
  // Im anderen Zweig steht die Unit im Release.
  Assert.AreEqual(1, Count('program P;'#10'uses'#10'{$IFDEF DEBUG}'#10'  Vcl.Forms'#10'{$ELSE}'#10 +
    '  TestInsight.Client'#10'{$ENDIF};'#10'begin end.'));
  // Kommentare, Zeichenketten und der Dateiname hinter in zählen nicht; nur die uses des Programms.
  Assert.AreEqual(0, Count('program P;'#10'uses'#10'  A, // TestInsight.Client'#10'  { TestInsight.Client }'#10 +
    '  B in ''TestInsight.Client.pas'';'#10'begin'#10'  S := ''uses TestInsight.Client'';'#10'end.'));
  // Ein anderes Symbol schützt nicht: Es ist nicht gesagt, dass es im Release fehlt.
  Assert.AreEqual(1, Count('program P;'#10'uses'#10'{$IFDEF TESTINSIGHT}'#10'  TestInsight.Client,'#10'{$ENDIF}'#10 +
    '  B;'#10'begin end.'));
end;

procedure TAtlasReleaseGuardTests.DebugUnitsMasksAndFastMM;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  Assert.IsTrue(TAtlasReleaseGuard.UnitMatches('TestInsight.Client', 'TestInsight.*'));
  Assert.IsTrue(TAtlasReleaseGuard.UnitMatches('testinsight.dunitx', 'TestInsight.*'), 'Groß-/Kleinschreibung egal');
  Assert.IsFalse(TAtlasReleaseGuard.UnitMatches('TestInsightX', 'TestInsight.*'));
  Assert.IsTrue(TAtlasReleaseGuard.UnitMatches('Vcl.Forms', 'Vcl.Forms'));
  Assert.IsFalse(TAtlasReleaseGuard.UnitMatches('Vcl.Forms.Extra', 'Vcl.Forms'));
  Assert.IsTrue(TAtlasReleaseGuard.UnitMatches('App.Debug.Log', '*.Debug.*'));
  Assert.IsTrue(TAtlasReleaseGuard.UnitMatches('Anything', '*'));
  mOptions := GoodOptions;
  mOptions.Source := 'program P;'#10'uses'#10'  FastMM4,'#10'  Vcl.Forms,'#10'  App.Debug.Log;'#10'begin end.';
  // Ohne FullDebugMode ist FastMM4 in Ordnung; die einstellbare Liste greift.
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks).WithDebugUnits('*.Debug.*'), mOptions);
  Assert.AreEqual('uses', Issues(mFindings));
  Assert.AreEqual('App.Debug.Log', mFindings[0].Value);
  // FullDebugMode in den Symbolen der Release-Konfiguration macht FastMM4 zur Entwickler-Unit.
  mOptions.Defines := ['RELEASE', 'FullDebugMode'];
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('uses', Issues(mFindings));
  Assert.AreEqual('FastMM4 (FullDebugMode)', mFindings[0].Value);
  Assert.AreEqual(3, mFindings[0].Line);
  // Mit {$IFDEF DEBUG} geklammert oder bei abgeschalteter Prüfung nichts.
  mOptions.Source := 'program P;'#10'uses'#10'{$IFDEF DEBUG}'#10'  FastMM4,'#10'{$ENDIF}'#10'  Vcl.Forms;'#10'begin end.';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
  mOptions.Source := 'program P;'#10'uses'#10'  FastMM4;'#10'begin end.';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', '-debugUnits'), mOptions)));
end;

procedure TAtlasReleaseGuardTests.UsedUnitsOfProgram;
var
  mUses: TArray<TAtlasReleaseUnitUse>;
begin
  mUses := TAtlasReleaseSource.UsedUnits(cDevSource);
  Assert.AreEqual<Integer>(4, Length(mUses));
  Assert.AreEqual('Vcl.Forms', mUses[0].Name);
  Assert.AreEqual(4, mUses[0].Line);
  Assert.AreEqual('Kasse.Main', mUses[2].Name);
  Assert.AreEqual('TestInsight.DUnitX', mUses[3].Name);
  Assert.IsFalse(mUses[3].Guarded);
  Assert.AreEqual<Integer>(0, Length(TAtlasReleaseSource.UsedUnits('program P;'#10'begin end.')));
  mUses := TAtlasReleaseSource.UsedUnits('program P;'#10'uses'#10'{$IFDEF DEBUG}'#10'  A,'#10'{$ENDIF}'#10'  B;');
  Assert.AreEqual<Integer>(2, Length(mUses));
  Assert.IsTrue(mUses[0].Guarded);
  Assert.IsFalse(mUses[1].Guarded);
end;

procedure TAtlasReleaseGuardTests.VersionMissingOrUnchanged;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  Assert.AreEqual('1.2.0.0', TAtlasReleaseGuard.VersionOf(mOptions));
  mOptions.IncludeVersionInfo := 'false';
  Assert.AreEqual('', TAtlasReleaseGuard.VersionOf(mOptions));
  Assert.AreEqual('VerInfo_IncludeVerInfo', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks),
    mOptions)), 'fehlende Versionsinformationen');
  mOptions := GoodOptions;
  mOptions.LastVersion := '1.2.0.0';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('VerInfo_Keys', Issues(mFindings), 'gleiche Version wie beim letzten Release-Build');
  Assert.AreEqual('1.2.0.0', mFindings[0].Value);
  mOptions.AutoIncrementVersion := 'true';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)),
    'Build-Nummer automatisch erhöht');
  // Ohne FileVersion bzw. mit Makro: Einzelwerte, fehlende mit Vorgabe 1.0.0.0.
  mOptions := GoodOptions;
  mOptions.VersionKeys := 'FileVersion=$(MajorVer).$(MinorVer)';
  mOptions.MinorVersion := '4';
  mOptions.BuildVersion := '17';
  Assert.AreEqual('1.4.0.17', TAtlasReleaseGuard.VersionOf(mOptions));
  mOptions.VersionKeys := 'FileVersion=0.0.0.0';
  Assert.AreEqual('VerInfo_IncludeVerInfo', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks),
    mOptions)), 'Version 0.0.0.0 gilt als fehlend');
end;

procedure TAtlasReleaseGuardTests.OutputFolderSameAsDebug;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  Assert.AreEqual('Win64\Release', TAtlasReleaseGuard.ResolveFolder('.\$(platform)\$(CONFIG)\', 'Release', 'Win64'));
  Assert.AreEqual('.', TAtlasReleaseGuard.ResolveFolder(' .\ ', 'Release', 'Win64'));
  mOptions := GoodOptions;
  mOptions.OutputFolder := 'Bin\$(Platform)';
  mOptions.DebugOutputFolder := '.\bin\Win64\';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions);
  Assert.AreEqual('DCC_ExeOutput', Issues(mFindings));
  Assert.AreEqual('Bin\Win64', mFindings[0].Value);
  mOptions.OutputFolder := '';
  mOptions.DebugOutputFolder := '';
  Assert.AreEqual('DCC_ExeOutput', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)),
    'beide im Projektordner');
  mOptions.HasDebugConfiguration := False;
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)),
    'ohne Konfiguration Debug');
end;

procedure TAtlasReleaseGuardTests.PackagesSkipSourceAndOutput;
var
  mOptions: TAtlasReleaseOptions;
begin
  mOptions := GoodOptions;
  mOptions.IsPackage := True;
  mOptions.Source := 'package P;'#10'begin ReportMemoryLeaksOnShutdown := True; end.';
  mOptions.OutputFolder := '';
  mOptions.DebugOutputFolder := '';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('off', cDefaultChecks), mOptions)));
end;

const
  cOutcomeNames: array[TAtlasReleaseOutcome] of string = ('passed', 'reported', 'blocked', 'overridden');

type
  TGuardRun = class
  public
    Options: TAtlasReleaseOptions;
    Gate: string;
    /// <summary>build.gateByBranch in der Textform und der Branch der Arbeitskopie (#2634).</summary>
    Mapping: string;
    Branch: string;
    Reported: string;
    Remembered: string;
    Reads: Integer;
    Clock: Int64;
    /// <summary>#2302: Ergebnis des Schritts als Text „Ausgang/Verstöße“.</summary>
    StepInfo: string;
    /// <summary>#2639: build.gateOverride, die Erlaubnisse und die gestellten Fragen als Text.</summary>
    OverrideOffered: Boolean;
    Grants: TAtlasGateOverrideGrants;
    Asked: string;
    /// <summary>#2639: je Meldung „Y“, wenn Atlas nach dem Abbruch fragt, sonst „N“.</summary>
    ReportAsking: string;
    constructor Create;
    destructor Destroy; override;
    function Make: TAtlasCompileEvents;
    /// <summary>Hält die Meldung des Wächters fest und liefert deren Text.</summary>
    function ReportOf(const AFindings: TAtlasReleaseFindings; AOutcome: TAtlasReleaseOutcome;
      const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
    /// <summary>Hält die Frage „Build blockiert“ fest.</summary>
    procedure Ask(const AAsk: TAtlasGateOverrideAsk);
    function StepOf(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel; ARan: Boolean): TAtlasBuildStep;
  end;

{ TGuardRun }

constructor TGuardRun.Create;
begin
  inherited Create;
  Grants := TAtlasGateOverrideGrants.Create(
    function: Int64
    begin
      Result := Clock;
    end);
end;

destructor TGuardRun.Destroy;
begin
  Grants.Free;
  inherited;
end;

function TGuardRun.StepOf(const AInfo: TAtlasReleaseRunInfo; const ALevel: TAtlasGateLevel;
  ARan: Boolean): TAtlasBuildStep;
const
  cResults: array[Boolean] of TAtlasBuildStepResult = (TAtlasBuildStepResult.Passed, TAtlasBuildStepResult.Cancelled);
begin
  StepInfo := Format('%s/%d', [cOutcomeNames[AInfo.Outcome], Length(AInfo.Findings)]);
  Result := TAtlasBuildStep.Make('releaseGuard', 'Wächter', cResults[AInfo.Outcome = TAtlasReleaseOutcome.Blocked],
    IntToStr(Length(AInfo.Findings)));
end;

function TGuardRun.Make: TAtlasCompileEvents;
var
  mParticipant: TAtlasReleaseGuardParticipant;
begin
  Result := TAtlasCompileEvents.Create(
    function: Int64
    begin
      Result := Clock;
    end);
  mParticipant := TAtlasReleaseGuardParticipant.Create(
    function(const AProject: TAtlasCompileProject): TAtlasReleaseSettings
    var
      mPlain: TAtlasReleaseSettings;
    begin
      mPlain := Settings(Gate, cDefaultChecks);
      Result := mPlain.WithLevel(TAtlasGateBranches.Resolve(TAtlasGateBranches.Parse(Mapping), Branch, mPlain.Gate))
        .WithOverride(OverrideOffered);
    end,
    function(const AProject: TAtlasCompileProject; out AOptions: TAtlasReleaseOptions): Boolean
    begin
      Inc(Reads);
      AOptions := Options;
      Result := True;
    end,
    function(const AOptions: TAtlasReleaseOptions; const AFindings: TAtlasReleaseFindings;
      AOutcome: TAtlasReleaseOutcome; const ALevel: TAtlasGateLevel; AAsking: Boolean): string
    begin
      Result := ReportOf(AFindings, AOutcome, ALevel, AAsking);
    end,
    procedure(const AOptions: TAtlasReleaseOptions; const AVersion: string)
    begin
      Remembered := Remembered + AOptions.Configuration + '/' + AOptions.Platform + '=' + AVersion + ' ';
    end,
    function: Int64
    begin
      Result := Clock;
    end);
  mParticipant.OnStep := StepOf;
  mParticipant.Grants := Grants;
  mParticipant.OnBlocked :=
    procedure(const AAsk: TAtlasGateOverrideAsk)
    begin
      Ask(AAsk);
    end;
  Result.Add(mParticipant);
end;

function TGuardRun.ReportOf(const AFindings: TAtlasReleaseFindings; AOutcome: TAtlasReleaseOutcome;
  const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
const
  cAsking: array[Boolean] of string = ('N', 'Y');
begin
  ReportAsking := ReportAsking + cAsking[AAsking];
  Reported := Reported + cOutcomeNames[AOutcome];
  if ALevel.ByBranch then
  begin
    Reported := Reported + '[' + ALevel.Branch + ']';
  end;
  Reported := Reported + ':' + Issues(AFindings) + ' ';
  Result := Format('%d Verstöße', [Length(AFindings)]);
end;

procedure TGuardRun.Ask(const AAsk: TAtlasGateOverrideAsk);
var
  mKind: TAtlasProjectGateKind;
begin
  Asked := Asked + Format('%d', [AAsk.Count]);
  for mKind in AAsk.Kinds do
  begin
    Asked := Asked + Format(' %s=%d', [mKind.Rule, mKind.Count]);
  end;
  Asked := Asked + ' | ';
end;

procedure TAtlasReleaseGuardTests.GateBlocksBuild;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'block: der Build startet nicht');
      Assert.AreEqual('Kasse.dproj: 1 Verstöße', mReason);
      Assert.AreEqual('blocked:DCC_Define ', mRun.Reported);
      mRun.Reported := '';
      mRun.Gate := 'warn';
      mRun.Clock := 60000;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mRun.Gate := 'off';
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('reported:DCC_Define reported:DCC_Define ', mRun.Reported, 'warn und off melden nur');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

/// <summary>Hinweis AKind der Stückliste wird mit build.gate = block nur gemeldet; mit einem weiteren Verstoß bricht
/// der Wächter ab.</summary>
procedure CheckNoticeNeverBlocks(AKind: TAtlasReleaseSbomKind);
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
  mProblem: TAtlasReleaseSbomProblem;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mProblem := Default(TAtlasReleaseSbomProblem);
    mProblem.Kind := AKind;
    mProblem.Detail := 'OSV.dev nicht erreichbar';
    mRun.Options.SbomProblems := [mProblem];
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.StartsWith('reported:', mRun.Reported);
      mRun.Options.Defines := ['DEBUG'];
      mRun.Clock := 60000;
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardTests.MissingAnswerFromOsvNeverBlocks;
begin
  CheckNoticeNeverBlocks(TAtlasReleaseSbomKind.VulnerabilitiesUnchecked);
end;

procedure TAtlasReleaseGuardTests.UncheckedBillOfMaterialsNeverBlocks;
begin
  CheckNoticeNeverBlocks(TAtlasReleaseSbomKind.NotChecked);
end;

procedure TAtlasReleaseGuardTests.OverrideOfferedAsksAfterTheCancelAndNeverForJobs;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mRun.OverrideOffered := True;
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('1 release-debug-define=1 | ', mRun.Asked, 'nach dem Abbruch gefragt');
      Assert.AreEqual('Y', mRun.ReportAsking, 'die Meldung weiß, dass Atlas fragt');
      mRun.Clock := 1000 + TAtlasReleaseGuard.cOverrideMs;
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'kein stilles Übergehen binnen 10 s');
      mRun.Asked := '';
      mRun.ReportAsking := '';
      // Der Läufer der Builds auf Auftrag nennt den Auftraggeber an den Ereignissen (#261).
      mEvents.RequestedBy := 'mcp';
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'Auftrag: Abbruch bleibt');
      Assert.AreEqual('', mRun.Asked, 'Aufträge ohne Benutzer bekommen keinen Dialog');
      Assert.AreEqual('N', mRun.ReportAsking, 'Aufträge: die Meldung nennt nichts von einer Frage');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardTests.GrantLetsExactlyOneBuildRun;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mRun.OverrideOffered := True;
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mRun.Grants.Grant(mRun.Options.Project);
      mRun.Reported := '';
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'einmal trotzdem');
      Assert.AreEqual('overridden:DCC_Define ', mRun.Reported);
      mEvents.ProjectStarted(Project('Release', TAtlasCompileKind.Build));
      mEvents.ProjectFinished(mRun.Options.Project, True);
      Assert.IsFalse(mRun.Grants.Active(mRun.Options.Project), 'nach dem Build erloschen');
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'der nächste Build wird wieder geprüft');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardTests.SecondBuildWithinOverrideRuns;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mRun.Clock := 1000;
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mRun.Clock := 1000 + TAtlasReleaseGuard.cOverrideMs;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'zweiter Build binnen 10 s');
      // Danach gilt wieder block, ebenso nach Ablauf der Frist oder mit anderen Verstößen.
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mRun.Clock := mRun.Clock + TAtlasReleaseGuard.cOverrideMs + 1;
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason), 'Frist um');
      mRun.Options.Assertions := 'true';
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'andere Verstöße');
      Assert.AreEqual('blocked:DCC_Define overridden:DCC_Define blocked:DCC_Define blocked:DCC_Define ' +
        'blocked:DCC_Define,DCC_AssertionsAtRuntime ', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardTests.RemembersVersionAfterSuccess;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mEvents.ProjectStarted(Project('Release', TAtlasCompileKind.Build));
      mEvents.ProjectFinished('C:\P\Kasse.dproj', False);
      Assert.AreEqual('', mRun.Remembered, 'fehlgeschlagener Build');
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      mEvents.ProjectStarted(Project('Release', TAtlasCompileKind.Build));
      mEvents.ProjectFinished('C:\P\Kasse.dproj', True);
      Assert.AreEqual('Release/Win64=1.2.0.0 ', mRun.Remembered);
      Assert.AreEqual('passed: passed: ', mRun.Reported);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardTests.DebugBuildIsNotRead;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Debug', TAtlasCompileKind.Build), False, mReason));
      mEvents.ProjectStarted(Project('Debug', TAtlasCompileKind.Build));
      mEvents.ProjectFinished('C:\P\Kasse.dproj', True);
      // Hintergrundprüfung (#548): Events.Background gilt schon vor dem Compile.
      mEvents.Background := True;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Make), False, mReason));
      mEvents.Background := False;
      Assert.AreEqual(0, mRun.Reads, 'keine Optionen gelesen');
      Assert.AreEqual('', mRun.Reported);
      Assert.AreEqual('', mRun.Remembered);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardTests.BranchMappingSetsTheGate;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'warn';
    mRun.Mapping := 'release/*=block; claude/*=off';
    mRun.Branch := 'release/2.5';
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'block auf dem Release-Branch');
      Assert.AreEqual('blocked[release/2.5]:DCC_Define ', mRun.Reported);
      mRun.Reported := '';
      mRun.Branch := 'claude/x';
      mRun.Clock := 60000;
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'off auf dem claude-Branch: der Wächter meldet nur');
      Assert.AreEqual('reported[claude/x]:DCC_Define ', mRun.Reported);
      mRun.Reported := '';
      mRun.Branch := 'feature/y';
      Assert.IsFalse(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason),
        'ohne Treffer gilt build.gate = warn');
      Assert.AreEqual('reported:DCC_Define ', mRun.Reported, 'ohne Zuordnung kein Branch im Bericht');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardTests.SettingsCarryTheLevel;
var
  mSettings: TAtlasReleaseSettings;
begin
  mSettings := Settings('warn', cDefaultChecks);
  Assert.IsFalse(mSettings.Level.ByBranch, 'ohne Zuordnung');
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Warn, mSettings.Level.Gate);
  mSettings := mSettings.WithLevel(TAtlasGateBranches.Resolve(TAtlasGateBranches.Parse('main=block'), 'main',
    mSettings.Gate));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, mSettings.Gate);
  Assert.AreEqual('main', mSettings.Level.Branch);
  Assert.IsTrue(mSettings.Enabled, 'die übrigen Einstellungen bleiben');
  Assert.AreEqual(1, Integer(Length(mSettings.Configurations)), 'die Konfigurationen bleiben');
end;

procedure TAtlasReleaseGuardTests.StepOfBlockedBuildCancels;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
  mSteps: TAtlasBuildSteps;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Options.Defines := ['DEBUG'];
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsTrue(mEvents.BeforeCompile(Project('Release', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('blocked/1', mRun.StepInfo);
      mSteps := mEvents.StepsOf('C:\P\Kasse.dproj');
      Assert.AreEqual(2, Integer(Length(mSteps)));
      Assert.AreEqual('releaseGuard', mSteps[0].Id);
      Assert.AreEqual(Ord(TAtlasBuildStepResult.Cancelled), Ord(mSteps[0].Result));
      Assert.AreEqual(Ord(TAtlasBuildStepResult.Skipped), Ord(mSteps[1].Result), 'Compile nicht gelaufen');
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

procedure TAtlasReleaseGuardTests.NoStepForDebugConfiguration;
var
  mRun: TGuardRun;
  mEvents: TAtlasCompileEvents;
  mReason: string;
begin
  mRun := TGuardRun.Create;
  try
    mRun.Options := GoodOptions;
    mRun.Gate := 'block';
    mEvents := mRun.Make;
    try
      Assert.IsFalse(mEvents.BeforeCompile(Project('Debug', TAtlasCompileKind.Build), False, mReason));
      Assert.AreEqual('', mRun.StepInfo);
    finally
      mEvents.Free;
    end;
  finally
    mRun.Free;
  end;
end;

{ TAtlasReleaseDeliveryTests }

procedure TAtlasReleaseDeliveryTests.DeliveryChecksTextAndTargets;
var
  mChecks: TAtlasReleaseChecks;
begin
  Assert.IsTrue(TAtlasReleaseChecks.Defaults.Items[TAtlasReleaseCheck.MapFile].Expected, 'Vorgabe detailliert');
  mChecks := TAtlasReleaseChecks.Parse('mapFile=publics,-dpiAware,versionMatches');
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.MapFile].Expected);
  Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.MapFile].Enabled);
  Assert.IsFalse(mChecks.Items[TAtlasReleaseCheck.DpiAware].Enabled);
  Assert.IsTrue(mChecks.Items[TAtlasReleaseCheck.VersionMatches].Enabled);
  Assert.IsTrue(mChecks.ToText.EndsWith('versionInfo,versionMatches,outputFolder,-dpiAware,mapFile=publics,sbom,' +
    'buildEvents'), mChecks.ToText);
  Assert.IsTrue(TAtlasReleaseChecks.Parse('mapFile=DETAILED').Items[TAtlasReleaseCheck.MapFile].Expected);
  Assert.IsTrue(TAtlasReleaseChecks.Parse('mapFile=on').Items[TAtlasReleaseCheck.MapFile].Expected);
  Assert.IsTrue(TAtlasReleaseChecks.Parse('mapFile').Items[TAtlasReleaseCheck.MapFile].Expected);
  Assert.AreEqual(mChecks.ToText, TAtlasReleaseChecks.Normalized(mChecks.ToText));
  // Ein Sollwert ohne Sollwert-Prüfung bleibt ohne Wirkung.
  Assert.AreEqual(cDefaultChecks, TAtlasReleaseChecks.Normalized('dpiAware=off,versionMatches=off'));
end;

procedure TAtlasReleaseDeliveryTests.VersionAgainstTheSource;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  mOptions.ExpectedVersion := '1.2.1';
  mOptions.ExpectedVersionOrigin := 'TAtlasVersion.cVersion';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions);
  Assert.AreEqual('VerInfo_Keys', Issues(mFindings));
  Assert.AreEqual<TAtlasReleaseIssue>(TAtlasReleaseIssue.VersionMismatch, mFindings[0].Issue);
  Assert.AreEqual('release-version-matches', mFindings[0].Rule);
  Assert.AreEqual('1.2.0.0', mFindings[0].Value);
  Assert.AreEqual('1.2.1', mFindings[0].Detail);
  Assert.AreEqual('TAtlasVersion.cVersion', mFindings[0].Origin);
  // Dieselbe Version mit einer Stelle mehr im Projekt stimmt.
  mOptions.ExpectedVersion := '1.2.0';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
  mOptions.ExpectedVersion := '1.2';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
end;

procedure TAtlasReleaseDeliveryTests.VersionWithoutSourceOrValueIsNotChecked;
var
  mOptions: TAtlasReleaseOptions;
begin
  // Ohne Quelle (nichts aufgelöst) keine Meldung.
  mOptions := GoodOptions;
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
  // Ohne Versionsinformationen im Projekt meldet versionInfo, nicht versionMatches.
  mOptions.IncludeVersionInfo := 'false';
  mOptions.ExpectedVersion := '9.9.9';
  Assert.AreEqual('VerInfo_IncludeVerInfo', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks),
    mOptions)));
end;

procedure TAtlasReleaseDeliveryTests.MapFileLevels;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  mOptions.MapFile := '';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions);
  Assert.AreEqual('DCC_MapFile', Issues(mFindings));
  Assert.AreEqual<TAtlasReleaseIssue>(TAtlasReleaseIssue.MapFile, mFindings[0].Issue);
  Assert.AreEqual('release-map-file', mFindings[0].Rule);
  Assert.AreEqual('0', mFindings[0].Value);
  Assert.IsTrue(mFindings[0].Expected, 'detailliert verlangt');
  Assert.AreEqual('3', mFindings[0].Detail);
  mOptions.MapFile := '1';
  Assert.AreEqual('DCC_MapFile', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
  // Publics genügt nur, wenn so eingestellt.
  mOptions.MapFile := '2';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions);
  Assert.AreEqual('DCC_MapFile', Issues(mFindings));
  Assert.AreEqual('2', mFindings[0].Value);
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block',
    StringReplace(cDefaultChecks, 'mapFile=detailed', 'mapFile=publics', [])), mOptions)));
  mOptions.MapFile := '0';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', StringReplace(cDefaultChecks, 'mapFile=detailed',
    'mapFile=publics', [])), mOptions);
  Assert.IsFalse(mFindings[0].Expected, 'publics verlangt');
  Assert.AreEqual('2', mFindings[0].Detail);
  mOptions.MapFile := 'xyz';
  Assert.AreEqual('DCC_MapFile', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)),
    'Unbekannter Wert gilt als aus');
end;

/// <summary>Befunde der Stückliste, wie der Server sie liefert (#3617).</summary>
function SbomProblem(AKind: TAtlasReleaseSbomKind; const AComponent, ALicense, APattern: string;
  ALine: Integer): TAtlasReleaseSbomProblem;
begin
  Result := Default(TAtlasReleaseSbomProblem);
  Result.Kind := AKind;
  Result.Component := AComponent;
  Result.License := ALicense;
  Result.Pattern := APattern;
  if ALine > 0 then
  begin
    Result.FileName := 'C:\P\Kasse.dpr';
    Result.Line := ALine;
  end;
end;

procedure TAtlasReleaseDeliveryTests.SbomChecksOnlyWithProblems;
var
  mOptions: TAtlasReleaseOptions;
begin
  Assert.IsTrue(TAtlasReleaseChecks.Defaults.Items[TAtlasReleaseCheck.Sbom].Enabled, 'wirkt erst mit build.sbom');
  mOptions := GoodOptions;
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)),
    'ohne Befunde der Stückliste nichts');
  mOptions.SbomProblems := [SbomProblem(TAtlasReleaseSbomKind.VersionMissing, 'Spring4D', '', '', 12)];
  Assert.AreEqual('build.sbom', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks + ',-sbom'), mOptions)),
    'abschaltbar');
end;

procedure TAtlasReleaseDeliveryTests.SbomProblemsBecomeFindings;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
  mChecks: string;
begin
  mChecks := cDefaultChecks;
  mOptions := GoodOptions;
  mOptions.SbomProblems := [SbomProblem(TAtlasReleaseSbomKind.VersionMissing, 'Spring4D', '', '', 12),
    SbomProblem(TAtlasReleaseSbomKind.LicenseDenied, 'Abc', 'GPL-3.0-only', 'GPL-*', 0)];
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', mChecks), mOptions);
  Assert.AreEqual('build.sbom,build.sbom', Issues(mFindings));
  Assert.AreEqual<TAtlasReleaseIssue>(TAtlasReleaseIssue.Sbom, mFindings[0].Issue);
  Assert.AreEqual('release-sbom', mFindings[0].Rule);
  Assert.AreEqual('Spring4D', mFindings[0].Value);
  Assert.AreEqual(12, mFindings[0].Line, 'Fundstelle im uses der .dpr');
  Assert.AreEqual('C:\P\Kasse.dpr', mFindings[0].FileName);
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.LicenseDenied, mFindings[1].SbomKind);
  Assert.AreEqual('GPL-3.0-only', mFindings[1].Origin);
  Assert.AreEqual('GPL-*', mFindings[1].Detail);
  mOptions.SbomProblems := nil;
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', mChecks), mOptions)));
end;

procedure TAtlasReleaseDeliveryTests.SbomVulnerabilityKeepsTheServerText;
var
  mOptions: TAtlasReleaseOptions;
  mProblem: TAtlasReleaseSbomProblem;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  mProblem := SbomProblem(TAtlasReleaseSbomKind.Vulnerability, 'libeay32.dll', '', '', 7);
  mProblem.Detail := 'libeay32.dll 1.0.2.21: CVE-2023-0286';
  mOptions.SbomProblems := [mProblem];
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions);
  Assert.AreEqual('build.sbom', Issues(mFindings));
  Assert.AreEqual<TAtlasReleaseSbomKind>(TAtlasReleaseSbomKind.Vulnerability, mFindings[0].SbomKind);
  Assert.AreEqual('libeay32.dll', mFindings[0].Value);
  Assert.AreEqual('libeay32.dll 1.0.2.21: CVE-2023-0286', mFindings[0].Detail);
  Assert.AreEqual(7, mFindings[0].Line, 'uses-Eintrag der ladenden Unit');
end;

procedure TAtlasReleaseDeliveryTests.SbomSettingValues;
begin
  Assert.AreEqual('off', TAtlasBuildPipelineSettings.NormalizedSbom(''));
  Assert.AreEqual('off', TAtlasBuildPipelineSettings.NormalizedSbom('quatsch'));
  Assert.AreEqual('afterRelease', TAtlasBuildPipelineSettings.NormalizedSbom(' AFTERRELEASE '));
  Assert.IsTrue(TAtlasBuildPipelineSettings.SbomIsOn('afterrelease'));
  Assert.IsFalse(TAtlasBuildPipelineSettings.SbomIsOn('off'));
  Assert.AreEqual('cyclonedx', TAtlasBuildPipelineSettings.NormalizedSbomFormat(''));
  Assert.AreEqual('spdx', TAtlasBuildPipelineSettings.NormalizedSbomFormat(' SPDX '));
  Assert.AreEqual('cyclonedx', TAtlasBuildPipelineSettings.NormalizedSbomFormat('xml'));
end;

procedure TAtlasReleaseDeliveryTests.DpiModeOfTheDefaultManifest;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  mOptions.DpiMode := 'System';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions);
  Assert.AreEqual('AppDPIAwarenessMode', Issues(mFindings));
  Assert.AreEqual<TAtlasReleaseIssue>(TAtlasReleaseIssue.DpiUnaware, mFindings[0].Issue);
  Assert.AreEqual('release-dpi-aware', mFindings[0].Rule);
  Assert.AreEqual('System', mFindings[0].Value);
  // Nicht gesetzt: die IDE meldet das Programm als nicht DPI-bewusst.
  mOptions.DpiMode := '';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions);
  Assert.AreEqual('AppDPIAwarenessMode', Issues(mFindings));
  Assert.AreEqual('none', mFindings[0].Value);
  mOptions.DpiMode := 'permonitorv2';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
  mOptions.DpiMode := 'PerMonitor';
  Assert.AreEqual('AppDPIAwarenessMode', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks),
    mOptions)));
end;

procedure TAtlasReleaseDeliveryTests.DpiOfAnOwnManifest;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := GoodOptions;
  mOptions.ManifestFile := 'Kasse.manifest';
  // Der Modus der Option gilt bei einem eigenen Manifest nicht, sein Text schon.
  mOptions.DpiMode := 'System';
  mOptions.ManifestText := '<assembly><application xmlns="urn:schemas-microsoft-com:asm.v3"><windowsSettings>' +
    '<dpiAwareness xmlns="http://schemas.microsoft.com/SMI/2016/WindowsSettings">PerMonitorV2, PerMonitor' +
    '</dpiAwareness></windowsSettings></application></assembly>';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
  mOptions.ManifestText := '<assembly><windowsSettings><dpiAware>true</dpiAware></windowsSettings></assembly>';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions);
  Assert.AreEqual('AppDPIAwarenessMode', Issues(mFindings));
  Assert.AreEqual('true', mFindings[0].Value);
  Assert.AreEqual('Kasse.manifest', mFindings[0].Detail);
  mOptions.ManifestText := '<assembly><windowsSettings></windowsSettings></assembly>';
  mFindings := TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions);
  Assert.AreEqual('none', mFindings[0].Value);
  // Nicht lesbar: keine Meldung.
  mOptions.ManifestText := '';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
end;

procedure TAtlasReleaseDeliveryTests.DpiNotReportedWithoutManifestOrForPackages;
var
  mOptions: TAtlasReleaseOptions;
  mManifest: string;
begin
  mOptions := GoodOptions;
  mOptions.DpiMode := 'None';
  for mManifest in ['', 'None', '(None)', ' none '] do
  begin
    mOptions.ManifestFile := mManifest;
    Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)), mManifest);
  end;
  mOptions.ManifestFile := cDefaultManifest;
  Assert.AreEqual('AppDPIAwarenessMode', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks),
    mOptions)));
  mOptions.IsPackage := True;
  mOptions.Source := '';
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)),
    'Packages haben kein Manifest');
end;

procedure TAtlasReleaseDeliveryTests.DpiOfManifestText;
begin
  Assert.AreEqual('PerMonitorV2', TAtlasReleaseGuard.DpiOfManifest(
    '<dpiAwareness xmlns="x">PerMonitorV2</dpiAwareness>'));
  Assert.AreEqual('PerMonitorV2', TAtlasReleaseGuard.DpiOfManifest(
    '<ms:DPIAWARENESS>  PerMonitorV2 , PerMonitor </ms:DPIAWARENESS>'));
  Assert.AreEqual('system', TAtlasReleaseGuard.DpiOfManifest('<dpiAwareness>system</dpiAwareness>'));
  Assert.AreEqual('true/pm', TAtlasReleaseGuard.DpiOfManifest('<dpiAware>true/pm</dpiAware>'));
  // dpiAwareness geht vor dpiAware.
  Assert.AreEqual('PerMonitorV2', TAtlasReleaseGuard.DpiOfManifest(
    '<dpiAware>true</dpiAware><dpiAwareness>PerMonitorV2</dpiAwareness>'));
  Assert.AreEqual('', TAtlasReleaseGuard.DpiOfManifest('<assembly/>'));
  Assert.AreEqual('', TAtlasReleaseGuard.DpiOfManifest(''));
end;

procedure TAtlasReleaseDeliveryTests.DeliveryChecksCanBeSwitchedOff;
var
  mOptions: TAtlasReleaseOptions;
  mChecks: string;
begin
  mOptions := GoodOptions;
  mOptions.MapFile := '0';
  mOptions.DpiMode := 'None';
  mOptions.ExpectedVersion := '7.7.7';
  Assert.AreEqual('VerInfo_Keys,AppDPIAwarenessMode,DCC_MapFile',
    Issues(TAtlasReleaseGuard.Evaluate(Settings('block', cDefaultChecks), mOptions)));
  mChecks := StringReplace(cDefaultChecks, 'versionMatches', '-versionMatches', []);
  mChecks := StringReplace(mChecks, 'dpiAware', '-dpiAware', []);
  mChecks := StringReplace(mChecks, 'mapFile', '-mapFile', []);
  Assert.AreEqual('', Issues(TAtlasReleaseGuard.Evaluate(Settings('block', mChecks), mOptions)));
end;

procedure TAtlasReleaseDeliveryTests.VersionSourceSettingText;
begin
  Assert.AreEqual('', TAtlasBuildPipelineSettings.NormalizedVersionSource(''));
  Assert.AreEqual('tag', TAtlasBuildPipelineSettings.NormalizedVersionSource(' TAG '));
  Assert.AreEqual('Atlas.Version.TAtlasVersion.cVersion',
    TAtlasBuildPipelineSettings.NormalizedVersionSource(' Atlas.Version.TAtlasVersion.cVersion '));
  Assert.AreEqual('Version.cVersion', TAtlasBuildPipelineSettings.NormalizedVersionSource('Version.cVersion'));
  // Ohne Unit, mit Leerstellen, leeren oder ungültigen Teilen: keine Quelle.
  Assert.AreEqual('', TAtlasBuildPipelineSettings.NormalizedVersionSource('cVersion'));
  Assert.AreEqual('', TAtlasBuildPipelineSettings.NormalizedVersionSource('Unit..Name'));
  Assert.AreEqual('', TAtlasBuildPipelineSettings.NormalizedVersionSource('Unit.Name x'));
  Assert.AreEqual('', TAtlasBuildPipelineSettings.NormalizedVersionSource('Unit.1Name'));
  Assert.AreEqual('', TAtlasBuildPipelineSettings.NormalizedVersionSource('Unit.Name.'));
  Assert.IsTrue(TAtlasBuildPipelineSettings.VersionSourceIsTag(' Tag'));
  Assert.IsFalse(TAtlasBuildPipelineSettings.VersionSourceIsTag('Unit.Tag'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasReleaseGuardTests);
  TDUnitX.RegisterTestFixture(TAtlasReleaseDeliveryTests);

end.
