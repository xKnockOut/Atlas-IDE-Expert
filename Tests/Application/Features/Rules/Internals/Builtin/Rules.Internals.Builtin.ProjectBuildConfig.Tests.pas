unit Rules.Internals.Builtin.ProjectBuildConfig.Tests;

// Regeln project-output-shared (#3484) und release-config-debug (#3485): Bau-Einstellungen der .dproj.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectBuildConfigTests = class
  public
    [Test]
    procedure PlatformsShareDcuFolder;
    [Test]
    procedure FixSeparatesPlatforms;
    [Test]
    procedure SeparateFoldersSilent;
    [Test]
    procedure SinglePlatformSilent;
    [Test]
    procedure ConfigurationsOnlyWithOption;
    [Test]
    procedure ValueOutsideBaseWithoutFix;
    [Test]
    procedure ReleaseWithDebugSettings;
    [Test]
    procedure ReleaseFixClearsFinding;
    [Test]
    procedure DebugConfigurationSilent;
    [Test]
    procedure SettingsOptionLimits;
    [Test]
    procedure RulesAreRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Rules.Internals.Builtin.ProjectBuildConfig,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Common.Severity.Contract;

const
  cProgram = 'program Kasse;'#13#10'begin'#13#10'end.';

/// <summary>.dproj mit Debug (Cfg_1), Release (Cfg_2), Win32 und Win64 (wenn AWin64); ABase, ADebug und ARelease
/// sind die Eigenschaften der Gruppen.</summary>
function Project(const ABase, ADebug, ARelease: string; AWin64: Boolean): string;
var
  mWin64: string;
begin
  mWin64 := 'False';
  if AWin64 then
  begin
    mWin64 := 'True';
  end;
  Result :=
    '<Project>'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <MainSource>Kasse.dpr</MainSource>'#13#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '        <Base>true</Base>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#13#10 +
    '        <Cfg_1>true</Cfg_1>'#13#10 +
    '        <Base>true</Base>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''">'#13#10 +
    '        <Cfg_2>true</Cfg_2>'#13#10 +
    '        <Base>true</Base>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '        <SanitizedProjectName>Kasse</SanitizedProjectName>'#13#10 + ABase +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '        <DCC_Define>DEBUG;$(DCC_Define)</DCC_Define>'#13#10 + ADebug +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_2)''!=''''">'#13#10 +
    '        <DCC_Define>RELEASE;$(DCC_Define)</DCC_Define>'#13#10 + ARelease +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '        <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10 +
    '        <BuildConfiguration Include="Debug"><Key>Cfg_1</Key></BuildConfiguration>'#13#10 +
    '        <BuildConfiguration Include="Release"><Key>Cfg_2</Key></BuildConfiguration>'#13#10 +
    '    </ItemGroup>'#13#10 +
    '    <ProjectExtensions><BorlandProject><Platforms>'#13#10 +
    '        <Platform value="Win32">True</Platform>'#13#10 +
    '        <Platform value="Win64">' + mWin64 + '</Platform>'#13#10 +
    '    </Platforms></BorlandProject></ProjectExtensions>'#13#10 +
    '</Project>';
end;

function Run(ARule: IRule; const AProject, AConfig: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := 'C:\P\Kasse.dpr';
  mContext.RelativePath := 'Kasse.dpr';
  mContext.Text := cProgram;
  mContext.ReadFile :=
    function(const AName: string; out AData: TBytes): Boolean
    begin
      Result := SameText(AName, 'Kasse.dproj') and (AProject <> '');
      AData := TEncoding.UTF8.GetBytes(AProject);
    end;
  Result := TRuleAssert.ContextFindings(ARule, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

const
  cSharedDcu = '        <DCC_DcuOutput>.\Dcu</DCC_DcuOutput>'#13#10 +
    '        <DCC_ExeOutput>.\Bin\$(Platform)</DCC_ExeOutput>'#13#10;
  cDebugValues = '        <DCC_Optimize>false</DCC_Optimize>'#13#10 +
    '        <DCC_AssertionsAtRuntime>true</DCC_AssertionsAtRuntime>'#13#10;

{ TProjectBuildConfigTests }

procedure TProjectBuildConfigTests.PlatformsShareDcuFolder;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Run(TProjectOutputSharedRule.Create, Project(cSharedDcu, '', '', True), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cProjectOutputSharedRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('Win32 und Win64 schreiben ihre Units in denselben Ordner .\Dcu; eine Plattform überschreibt ' +
    'die Dateien der anderen.', mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('\$(Platform)\$(Config) an DCC_DcuOutput in Kasse.dproj anhängen', mFix.Title);
  Assert.AreEqual('C:\P\Kasse.dproj', mFix.FileName);
  Assert.AreEqual(Project(cSharedDcu, '', '', True), mFix.FileBaseText);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectBuildConfigTests.FixSeparatesPlatforms;
var
  mProject, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mProject := Project(cSharedDcu, '', '', True);
  mFindings := Run(TProjectOutputSharedRule.Create, mProject, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFixed := TTestEdits.ApplyFix(mProject, mFindings[0].Fixes[0]);
  Assert.AreEqual(StringReplace(mProject, '>.\Dcu<', '>.\Dcu\$(Platform)\$(Config)<', []), mFixed);
  mFindings := Run(TProjectOutputSharedRule.Create, mFixed, '{"rules":{"project-output-shared":' +
    '{"cases":["platforms","configurations"]}}}');
  // Die Programme teilen sich je Plattform weiter Debug und Release (Fall configurations), die Units nicht mehr.
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  // Der Ordner erscheint mit eingesetzter Plattform.
  Assert.IsTrue(mFindings[0].Message.StartsWith('Debug und Release schreiben ihre Programme in denselben Ordner ' +
    '.\Bin\Win32;'), mFindings[0].Message);
  Assert.IsTrue(mFindings[1].Message.Contains('.\Bin\Win64;'), mFindings[1].Message);
  mFindings := nil;
end;

procedure TProjectBuildConfigTests.SeparateFoldersSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(TProjectOutputSharedRule.Create, Project(
    '        <DCC_DcuOutput>.\$(Platform)\$(Config)</DCC_DcuOutput>'#13#10, '', '', True), ''))));
  // Unbekanntes Makro: Ordner unklar.
  Assert.AreEqual(0, Integer(Length(Run(TProjectOutputSharedRule.Create, Project(
    '        <DCC_BplOutput>$(UNBEKANNT)\Bpl</DCC_BplOutput>'#13#10, '', '', True), ''))));
  // Ohne .dproj schweigt die Regel.
  Assert.AreEqual(0, Integer(Length(Run(TProjectOutputSharedRule.Create, '', ''))));
end;

procedure TProjectBuildConfigTests.SinglePlatformSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(TProjectOutputSharedRule.Create, Project(cSharedDcu, '', '', False), ''))));
end;

procedure TProjectBuildConfigTests.ConfigurationsOnlyWithOption;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := Run(TProjectOutputSharedRule.Create, Project(cSharedDcu, '', '', False),
    '{"rules":{"project-output-shared":{"cases":["configurations"]}}}');
  mText := TRuleAssert.LineMessages(mFindings);
  Assert.AreEqual(2, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('Debug und Release schreiben ihre Units in denselben Ordner .\Dcu; eine ' +
    'Konfiguration überschreibt die Dateien der anderen.'), mText);
  Assert.IsTrue(mText.Contains('Debug und Release schreiben ihre Programme'), mText);
  mFindings := nil;
end;

procedure TProjectBuildConfigTests.ValueOutsideBaseWithoutFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(TProjectOutputSharedRule.Create, Project('', '        <DCC_DcuOutput>.\Dcu</DCC_DcuOutput>'#13#10,
    '        <DCC_DcuOutput>.\Dcu</DCC_DcuOutput>'#13#10, True), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)), 'Wert steht nicht in der Basis');
  mFindings := nil;
end;

procedure TProjectBuildConfigTests.ReleaseWithDebugSettings;
var
  mProject: string;
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  // Assertions geerbt aus der Basis, Optimierung in Release.
  mProject := Project('        <DCC_AssertionsAtRuntime>true</DCC_AssertionsAtRuntime>'#13#10, '',
    '        <DCC_Optimize>false</DCC_Optimize>'#13#10, True);
  mFindings := Run(TReleaseConfigDebugRule.Create, mProject, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cReleaseConfigDebugRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual('Release baut mit Optimierung aus und Assertions an.', mFindings[0].Message);
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('Release-Werte für Release in Kasse.dproj setzen', mFix.Title);
  Assert.AreEqual('C:\P\Kasse.dproj', mFix.FileName);
  Assert.AreEqual(mProject, mFix.FileBaseText);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectBuildConfigTests.ReleaseFixClearsFinding;
var
  mProject, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mProject := Project('', '', cDebugValues + '        <DCC_DebugInformation>2</DCC_DebugInformation>'#13#10, True);
  mFindings := Run(TReleaseConfigDebugRule.Create, mProject, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Release baut mit Optimierung aus, Assertions an und Debug-Informationen.', mFindings[0].Message);
  mFixed := TTestEdits.ApplyFix(mProject, mFindings[0].Fixes[0]);
  Assert.AreEqual(Project('', '', '        <DCC_Optimize>true</DCC_Optimize>'#13#10 +
    '        <DCC_AssertionsAtRuntime>false</DCC_AssertionsAtRuntime>'#13#10 +
    '        <DCC_DebugInformation>0</DCC_DebugInformation>'#13#10, True), mFixed);
  Assert.AreEqual(0, Integer(Length(Run(TReleaseConfigDebugRule.Create, mFixed, ''))));
  mFindings := nil;
end;

procedure TProjectBuildConfigTests.DebugConfigurationSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run(TReleaseConfigDebugRule.Create, Project('', cDebugValues, '', True), ''))));
  // Ohne Release-Konfiguration, auch mit Debug-Werten in Debug.
  Assert.AreEqual(0, Integer(Length(Run(TReleaseConfigDebugRule.Create, StringReplace(Project('', cDebugValues, '',
    True), '<BuildConfiguration Include="Release"><Key>Cfg_2</Key></BuildConfiguration>', '', []), ''))));
end;

procedure TProjectBuildConfigTests.SettingsOptionLimits;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(TReleaseConfigDebugRule.Create, Project('', '', cDebugValues, True),
    '{"rules":{"release-config-debug":{"settings":["assertions"]}}}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Release baut mit Assertions an.', mFindings[0].Message);
  // Andere Konfiguration als Vorgabe.
  mFindings := Run(TReleaseConfigDebugRule.Create, Project('', cDebugValues, '', True),
    '{"rules":{"release-config-debug":{"configurations":["Debug"]}}}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Debug baut mit Optimierung aus und Assertions an.', mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectBuildConfigTests.RulesAreRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cProjectOutputSharedRuleId));
  Assert.IsTrue(TRuleAssert.IsBuiltin(cReleaseConfigDebugRuleId));
end;

end.
