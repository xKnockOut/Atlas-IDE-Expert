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
    procedure VersionMissingOrUnchanged;
    [Test]
    procedure OutputFolderSameAsDebug;
    [Test]
    procedure PackagesSkipSourceAndOutput;
    /// <summary>build.gate = block: derselbe Build startet nicht; warn und off melden nur.</summary>
    [Test]
    procedure GateBlocksBuild;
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
  Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard;

const
  cDefaultChecks = 'debugDefine,debugInfo=off,stackFrames=off,assertions=off,rangeChecks=off,overflowChecks=off,' +
    'memoryLeaks,versionInfo,outputFolder';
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
    '-memoryLeaks,versionInfo,outputFolder', mChecks.ToText);
  // Sollwert bleibt auch bei einer abgeschalteten Prüfung erhalten.
  Assert.AreEqual(mChecks.ToText, TAtlasReleaseChecks.Normalized(mChecks.ToText));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Block, TAtlasBuildPipelineSettings.GateOf(' BLOCK '));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Warn, TAtlasBuildPipelineSettings.GateOf('warn'));
  Assert.AreEqual<TAtlasBuildGate>(TAtlasBuildGate.Off, TAtlasBuildPipelineSettings.GateOf('irgendwas'));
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
  Result.Add(mParticipant);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasReleaseGuardTests);

end.
