unit Rules.Internals.Builtin.ProjectFiles.Tests;

// Tests der Regel project-files-out-of-sync (#3125): .dpr bzw. .dpk und .dproj
// weichen in Einträgen, Formularen, MainSource oder requires voneinander ab.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectFilesRuleTests = class
  public
    [Test]
    procedure EntryWithoutReference;
    [Test]
    procedure ReferenceWithoutEntry;
    [Test]
    procedure ReferenceToMissingFile;
    [Test]
    procedure FormDiffers;
    [Test]
    procedure MainSourceNamesOtherFile;
    [Test]
    procedure PackageRequiresAndDcp;
    [Test]
    procedure PathSpellingsMatch;
    [Test]
    procedure ConditionalReferenceCountsOnlyWhenActive;
    [Test]
    procedure SilentWithoutProjectFile;
    [Test]
    procedure MatchingFilesAreSilent;
    /// <summary>#3127: doppelter und nicht vorhandener Suchpfad, auch über Vererbung.</summary>
    [Test]
    procedure SearchPathTwiceAndMissing;
    [Test]
    procedure SearchPathFixRemovesEntries;
    [Test]
    procedure SearchPathListsFromOption;
    [Test]
    procedure SearchPathIntoBuildOutputIsSilent;
    [Test]
    procedure RuleIsRegistered;
  end;

/// <summary>.dproj des Testprogramms Kasse.dpr mit den DCCReference-Zeilen AReferences, auch für die Tests von
/// project-unit-not-listed.</summary>
function KasseProject(const AReferences: string): string;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Rules.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Engine,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.ProjectFiles,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.TextEdits,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cProgram =
    'program Kasse;'#10 +
    'uses'#10 +
    '  Vcl.Forms,'#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt},'#10 +
    '  Daten in ''Daten.pas'' {dmDaten: TDataModule};'#10 +
    '{$R *.res}'#10 +
    'begin'#10 +
    'end.';
  cHaupt = '        <DCCReference Include="Haupt.pas"><Form>frmHaupt</Form></DCCReference>'#10;
  cDaten = '        <DCCReference Include="Daten.pas"><Form>dmDaten</Form><FormType>dfm</FormType>' +
    '<DesignClass>TDataModule</DesignClass></DCCReference>'#10;
  cMainForm = '        <DCCReference Include="Haupt.pas"><Form>frmMain</Form></DCCReference>'#10;

function KasseProject(const AReferences: string): string;
begin
  Result :=
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '    <PropertyGroup>'#10 +
    '        <MainSource>Kasse.dpr</MainSource>'#10 +
    '    </PropertyGroup>'#10 +
    '    <ItemGroup>'#10 +
    '        <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    AReferences +
    '    </ItemGroup>'#10 +
    '</Project>';
end;

function Run(const ASource, AFileName, AProject: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
begin
  mTree := TPascalParser.Parse(ASource);
  try
    mContext := Default(TRuleContext);
    mContext.RelativePath := AFileName;
    mContext.UnitName := ChangeFileExt(AFileName, '');
    mContext.Text := ASource;
    mContext.Tree := mTree;
    mContext.FileName := 'C:\P\' + AFileName;
    mContext.ReadFile :=
      function(const AName: string; out AData: TBytes): Boolean
      begin
        Result := (AProject <> '') and SameText(AName, ChangeFileExt(AFileName, '.dproj'));
        AData := TEncoding.UTF8.GetBytes(AProject);
      end;
    mContext.FileExists :=
      function(const AName: string): Boolean
      begin
        Result := not AName.EndsWith('Druck.pas');
      end;
    Result := TRuleEngine.Run([IRule(TProjectFilesOutOfSyncRule.Create)], TServerSettings.Default, mContext);
  finally
    mTree.Free;
  end;
end;

{ TProjectFilesRuleTests }

procedure TProjectFilesRuleTests.EntryWithoutReference;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := Run(cProgram, 'Kasse.dpr', KasseProject(cHaupt));
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.AreEqual(1, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('4:2 "Daten" steht in Kasse.dpr, aber nicht als DCCReference in Kasse.dproj.'), mText);
  Assert.AreEqual(cProjectFilesOutOfSyncRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('C:\P\Kasse.dproj', mFindings[0].Fixes[0].FileName);
  mText := TTestEdits.Apply(KasseProject(cHaupt), mFindings[0].Fixes[0].Edits[0]);
  Assert.IsTrue(mText.Contains('</DCCReference>'#10'        <DCCReference Include="Daten.pas">'#10 +
    '            <Form>dmDaten</Form>'#10'            <FormType>dfm</FormType>'#10 +
    '            <DesignClass>TDataModule</DesignClass>'#10'        </DCCReference>'#10'    </ItemGroup>'), mText);
end;

procedure TProjectFilesRuleTests.ReferenceWithoutEntry;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := Run(cProgram, 'Kasse.dpr', KasseProject(cHaupt + cDaten +
    '        <DCCReference Include="Sub\Bericht.pas"><Form>frmBericht</Form></DCCReference>'#10));
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.AreEqual(1, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('0:8 "Bericht" steht als DCCReference in Kasse.dproj (Zeile 9), aber nicht in ' +
    'Kasse.dpr.'), mText);
  Assert.AreEqual('', mFindings[0].Fixes[0].FileName);
  Assert.AreEqual(','#10'  Bericht in ''Sub\Bericht.pas'' {frmBericht}',
    mFindings[0].Fixes[0].Edits[0].NewText);
end;

procedure TProjectFilesRuleTests.ReferenceToMissingFile;
var
  mText: string;
begin
  mText := TRuleAssert.PositionMessages(Run(cProgram, 'Kasse.dpr', KasseProject(cHaupt + cDaten +
    '        <DCCReference Include="Druck.pas"/>'#10)));
  Assert.IsTrue(mText.Contains('0:8 DCCReference "Druck" in Kasse.dproj (Zeile 9) verweist auf eine Datei, die es ' +
    'nicht gibt, und fehlt in Kasse.dpr.'), mText);
  Assert.IsFalse(mText.Contains('steht als DCCReference'), mText);
end;

procedure TProjectFilesRuleTests.FormDiffers;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := Run(cProgram, 'Kasse.dpr', KasseProject(cMainForm + cDaten));
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.AreEqual(1, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('3:2 Formular von "Haupt" weicht ab: Kasse.dpr nennt "frmHaupt", Kasse.dproj nennt ' +
    '"frmMain".'), mText);
  mText := TTestEdits.Apply(KasseProject(cMainForm + cDaten), mFindings[0].Fixes[0].Edits[0]);
  Assert.IsTrue(mText.Contains('        <DCCReference Include="Haupt.pas">'#10'            <Form>frmHaupt</Form>'#10 +
    '        </DCCReference>'#10'        <DCCReference Include="Daten.pas">'), mText);
  // Ohne Kommentar in der .dpr ist unklar, welche Seite stimmt: Treffer ohne Korrektur.
  mFindings := Run(cProgram.Replace(' {frmHaupt}', ''), 'Kasse.dpr', KasseProject(cHaupt + cDaten));
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.IsTrue(mText.Contains('Kasse.dpr nennt keines, Kasse.dproj nennt "frmHaupt".'), mText);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Verweis auf die Regel, die es korrigieren kann.
  Assert.IsTrue(mText.Contains('Den Kommentar in Kasse.dpr korrigiert project-form-comment anhand der ' +
    'Formulardatei, die .dproj mit.'), mText);
end;

procedure TProjectFilesRuleTests.MainSourceNamesOtherFile;
var
  mText: string;
begin
  mText := TRuleAssert.PositionMessages(Run(cProgram, 'Kasse.dpr',
    KasseProject(cHaupt + cDaten).Replace('<MainSource>Kasse.dpr</MainSource>', '<MainSource>Alt.dpr</MainSource>')));
  Assert.IsTrue(mText.Contains('0:8 Kasse.dproj nennt als MainSource "Alt.dpr", nicht diese Datei.'), mText);
end;

procedure TProjectFilesRuleTests.PackageRequiresAndDcp;
const
  cPackage = 'package Werkzeug;'#10'requires'#10'  rtl,'#10'  vcl;'#10'contains'#10'  Haupt in ''Haupt.pas'';'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := Run(cPackage, 'Werkzeug.dpk', KasseProject('        <DCCReference Include="rtl.dcp"/>'#10 +
    '        <DCCReference Include="dbrtl.dcp"/>'#10'        <DCCReference Include="Haupt.pas"/>'#10).Replace(
    'Kasse.dpr', 'Werkzeug.dpk'));
  mText := TRuleAssert.PositionMessages(mFindings);
  Assert.AreEqual(2, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('3:2 Package "vcl" steht in requires, aber nicht als DCCReference in Werkzeug.dproj.'),
    mText);
  Assert.IsTrue(mText.Contains('0:8 DCCReference "dbrtl.dcp" in Werkzeug.dproj (Zeile 8) fehlt in requires.'), mText);
end;

procedure TProjectFilesRuleTests.PathSpellingsMatch;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(cProgram.Replace('''Daten.pas''', '''sub/Daten.pas'''),
    'Kasse.dpr', KasseProject(cHaupt + cDaten.Replace('"Daten.pas"', '"SUB\daten.pas"')))));
end;

procedure TProjectFilesRuleTests.ConditionalReferenceCountsOnlyWhenActive;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(cProgram, 'Kasse.dpr', KasseProject(cHaupt + cDaten +
    '        <DCCReference Include="Linux.pas" Condition="''$(Platform)''==''Linux64''"/>'#10))));
end;

procedure TProjectFilesRuleTests.SilentWithoutProjectFile;
begin
  Assert.AreEqual(0, Integer(Length(Run(cProgram, 'Kasse.dpr', ''))));
  Assert.AreEqual(0, Integer(Length(Run(cProgram, 'Kasse.dpr', '<Project><ItemGroup></Project>'))));
  Assert.AreEqual(0, Integer(Length(Run('unit Haupt;'#10'interface'#10'implementation'#10'end.', 'Haupt.pas',
    KasseProject('')))));
end;

procedure TProjectFilesRuleTests.MatchingFilesAreSilent;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(Run(cProgram, 'Kasse.dpr', KasseProject(cHaupt + cDaten))));
end;

const
  cSearchProject =
    '<Project>'#10 +
    '    <PropertyGroup>'#10 +
    '        <MainSource>Kasse.dpr</MainSource>'#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#10 +
    '        <Base>true</Base>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''">'#10 +
    '        <Cfg_1>true</Cfg_1>'#10 +
    '        <Base>true</Base>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#10 +
    '        <DCC_UnitSearchPath>..\Common;..\Common\;..\Alt\Lib;$(BDS)\lib;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#10 +
    '    </PropertyGroup>'#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#10 +
    '        <DCC_UnitSearchPath>..\common;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#10 +
    '        <DCC_IncludePath>Inc;$(DCC_IncludePath)</DCC_IncludePath>'#10 +
    '    </PropertyGroup>'#10 +
    '    <ItemGroup>'#10 +
    '        <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    '        <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#10 +
    '        <BuildConfiguration Include="Debug"><Key>Cfg_1</Key></BuildConfiguration>'#10 +
    '    </ItemGroup>'#10 +
    '    <ProjectExtensions><BorlandProject><Platforms>'#10 +
    '        <Platform value="Win32">True</Platform>'#10 +
    '    </Platforms></BorlandProject></ProjectExtensions>'#10 +
    '</Project>';

function RunSearch(const AProject, AConfigJson: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := TServerSettings.Default;
  if AConfigJson <> '' then
  begin
    mSettings := TConfigurationParser.Parse(AConfigJson, mIssues);
  end;
  mTree := TPascalParser.Parse(cProgram);
  try
    mContext := Default(TRuleContext);
    mContext.RelativePath := 'Kasse.dpr';
    mContext.UnitName := 'Kasse';
    mContext.Text := cProgram;
    mContext.Tree := mTree;
    mContext.FileName := 'C:\P\Kasse.dpr';
    mContext.ReadFile :=
      function(const AName: string; out AData: TBytes): Boolean
      begin
        Result := SameText(AName, 'Kasse.dproj');
        AData := TEncoding.UTF8.GetBytes(AProject);
      end;
    mContext.FolderExists :=
      function(const AName: string): Boolean
      begin
        Result := not AName.Contains('Alt');
      end;
    Result := TRuleEngine.Run([IRule(TSearchPathInvalidRule.Create)], mSettings, mContext);
  finally
    mTree.Free;
  end;
end;

procedure TProjectFilesRuleTests.SearchPathTwiceAndMissing;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := RunSearch(cSearchProject, '');
  mText := TRuleAssert.PositionMessages(mFindings);
  // ..\Common doppelt in Base (mit Trenner) und über Vererbung in Debug; ..\Alt\Lib fehlt; $(BDS) bleibt still.
  Assert.AreEqual(2, Integer(Length(mFindings)), mText);
  Assert.IsTrue(mText.Contains('0:8 Suchpfad "..\Common" steht doppelt in DCC_UnitSearchPath (Debug/Win32).'),
    mText);
  Assert.IsTrue(mText.Contains('0:8 Suchpfad "..\Alt\Lib" in DCC_UnitSearchPath gibt es nicht (Debug/Win32).'),
    mText);
  Assert.IsFalse(mText.Contains('BDS'), mText);
  Assert.AreEqual(cSearchPathInvalidRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
end;

procedure TProjectFilesRuleTests.SearchPathFixRemovesEntries;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := RunSearch(cSearchProject, '');
  // Doppelt: der erste Eintrag der Datei bleibt, die späteren gehen.
  Assert.AreEqual(cSearchProject, mFindings[0].Fixes[0].FileBaseText);
  Assert.AreEqual('C:\P\Kasse.dproj', mFindings[0].Fixes[0].FileName);
  mText := TTestEdits.Apply(cSearchProject, mFindings[0].Fixes[0].Edits);
  Assert.IsTrue(mText.Contains('<DCC_UnitSearchPath>..\Common;..\Alt\Lib;$(BDS)\lib;$(DCC_UnitSearchPath)<'), mText);
  Assert.IsTrue(mText.Contains('<DCC_UnitSearchPath>$(DCC_UnitSearchPath)<'), mText);
  mText := TTestEdits.Apply(cSearchProject, mFindings[1].Fixes[0].Edits);
  Assert.IsTrue(mText.Contains('<DCC_UnitSearchPath>..\Common;..\Common\;$(BDS)\lib;$(DCC_UnitSearchPath)<'), mText);
end;

procedure TProjectFilesRuleTests.SearchPathListsFromOption;
begin
  // Nur DCC_IncludePath: Inc gibt es, also still.
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunSearch(cSearchProject,
    '{"rules": {"search-path-invalid": {"paths": ["DCC_IncludePath"]}}}')));
end;

procedure TProjectFilesRuleTests.SearchPathIntoBuildOutputIsSilent;
var
  mText: string;
begin
  // DCUs anderer Packages unter dem eigenen Ausgabebaum entstehen erst beim Bau; daneben zählt es weiter.
  mText := TRuleAssert.PositionMessages(RunSearch(cSearchProject.Replace('<DCC_UnitSearchPath>..\Common;..\Common\;',
    '<DCC_DcuOutput>..\Ausgabe\$(Platform)\$(Config)\Dcu</DCC_DcuOutput>' +
    '<DCC_ExeOutput>.\$(Platform)\$(Config)</DCC_ExeOutput>' +
    '<DCC_UnitSearchPath>..\Common;..\Common\;..\Ausgabe\Win32\Debug\Alt;.\Win32\Alt;'), ''));
  Assert.IsTrue(mText.Contains('"..\Alt\Lib" in DCC_UnitSearchPath gibt es nicht'), mText);
  Assert.IsFalse(mText.Contains('Ausgabe'), mText);
  Assert.IsFalse(mText.Contains('Win32\Alt'), mText);
end;

procedure TProjectFilesRuleTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Integer;
begin
  mFound := 0;
  for mRule in BuiltinRules do
  begin
    if (mRule.Descriptor.Id = cProjectFilesOutOfSyncRuleId) or (mRule.Descriptor.Id = cSearchPathInvalidRuleId) then
    begin
      Inc(mFound);
    end;
  end;
  Assert.AreEqual(2, mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectFilesRuleTests);

end.
