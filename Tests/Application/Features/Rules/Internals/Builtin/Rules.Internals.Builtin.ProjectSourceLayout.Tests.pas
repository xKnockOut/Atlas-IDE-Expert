unit Rules.Internals.Builtin.ProjectSourceLayout.Tests;

// Regel project-source-layout (#3126): Aufbau der .dpr, den die IDE beim Pflegen der Projektquelle erwartet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectSourceLayoutTests = class
  public
    [Test]
    procedure NameDiffers;
    [Test]
    procedure NameEqualCaseInsensitive;
    [Test]
    procedure ResourceMissing;
    [Test]
    procedure ResourcePresent;
    [Test]
    procedure InitializeAfterCreateForm;
    [Test]
    procedure InitializeMissing;
    [Test]
    procedure ConsoleNoInitializeCheck;
    [Test]
    procedure EntryInSecondUses;
    [Test]
    procedure CasesOptionLimits;
    [Test]
    procedure DunitxRunnerOnlyBasicCases;
    [Test]
    procedure LiveSilent;
    [Test]
    procedure UnitAndPackageSilent;
    [Test]
    procedure NameFromInvalidFileNameSilent;
    [Test]
    procedure RegionWithResTextNotResource;
    [Test]
    procedure FmxAndLibrary;
    [Test]
    procedure LibraryWithFormsNoInitializeCheck;
    /// <summary>#3488: absoluter Pfad hinter in, Korrektur mit ..\.</summary>
    [Test]
    procedure AbsolutePathRelativeFix;
    /// <summary>#4588: Die Korrektur in der .dproj nennt den Text, auf den sie sich bezieht.</summary>
    [Test]
    procedure PathFixInProjectKeepsBaseText;
    [Test]
    procedure AbsolutePathOtherDriveWithoutFix;
    [Test]
    procedure AbsolutePathInPackage;
    /// <summary>#3488: Schreibweise weicht von der Datei ab; nur mit Option.</summary>
    [Test]
    procedure PathCaseOnlyWithOption;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.InactiveRegions,
  Rules.Contract,
  Rules.Internals.Builtin.ProjectSourceLayout,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cDprFile = 'C:\P\Kasse.dpr';
  cLayoutGood =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Application.Initialize;'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';
  cResourceMissing = '{$R *.res} fehlt: keine Versionsinfo und kein Symbol.';

function RunLayout(const AFileName, AText, AConfig: string; ALive: Boolean): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := AFileName;
  mContext.RelativePath := ExtractFileName(AFileName);
  mContext.Text := AText;
  mContext.Live := ALive;
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  Result := TRuleAssert.ContextFindings(TProjectSourceLayoutRule.Create, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

function RunPaths(const AFileName, AText, AConfig: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := AFileName;
  mContext.RelativePath := ExtractFileName(AFileName);
  mContext.Text := AText;
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  mContext.ListUnits :=
    function(const AFolder: string): TArray<string>
    begin
      Result := TArray<string>.Create('C:\P\Forms\Kunden.pas', 'C:\P\Forms\Sub\Artikel.pas', 'C:\Shared\Hilfen.pas');
    end;
  Result := TRuleAssert.ContextFindings(TProjectSourceLayoutRule.Create, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

function Layout(const AText: string): TArray<TRuleFinding>;
begin
  Result := RunLayout(cDprFile, AText, '', False);
end;

{ TProjectSourceLayoutTests }

procedure TProjectSourceLayoutTests.NameDiffers;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := RunLayout('C:\P\Kassensystem.dpr', cLayoutGood, '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Projektname "Kasse" weicht vom Dateinamen "Kassensystem" ab.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(cProjectSourceLayoutRuleId, mFindings[0].RuleId);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(8, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(13, mFindings[0].Range.EndPos.Character);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('Kassensystem', mFix.Edits[0].NewText);
  Assert.AreEqual(8, mFix.Edits[0].Range.StartPos.Character);
  Assert.AreEqual(13, mFix.Edits[0].Range.EndPos.Character);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.NameEqualCaseInsensitive;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunLayout('C:\P\KASSE.dpr', cLayoutGood, '', False);
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := RunLayout('C:\P\Atlas.Tests.dpr', StringReplace(cLayoutGood, 'program Kasse;',
    'program Atlas.Tests;', []), '', False);
  Assert.AreEqual(0, Integer(Length(mFindings)), 'Punkte im Namen: ' + TRuleAssert.LineMessages(mFindings));
  mFindings := RunLayout('C:\P\Atlas.Tests.dpr', StringReplace(cLayoutGood, 'program Kasse;',
    'program Atlas.Test;', []), '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Projektname "Atlas.Test" weicht vom Dateinamen "Atlas.Tests" ab.', mFindings[0].Message);
  Assert.AreEqual(18, mFindings[0].Range.EndPos.Character, 'ganzer Name mit Punkt');
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.ResourceMissing;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Layout(StringReplace(cLayoutGood, '{$R *.res}'#13#10, '', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cResourceMissing, mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line, 'am Kopf');
  mFix := mFindings[0].Fixes[0];
  Assert.IsTrue(mFix.Safe);
  Assert.AreEqual('{$R *.res}'#13#10#13#10, mFix.Edits[0].NewText);
  Assert.AreEqual(4, mFix.Edits[0].Range.StartPos.Line, 'vor begin');
  Assert.AreEqual(0, mFix.Edits[0].Range.StartPos.Character);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.ResourcePresent;
begin
  Assert.AreEqual(0, Integer(Length(Layout(cLayoutGood))));
  Assert.AreEqual(0, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$RESOURCE *.RES}', [])))));
  Assert.AreEqual(0, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}',
    '{$R ''..\Res\Symbol.res''}', [])))), 'eigene .res');
  Assert.AreEqual(1, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$R Kasse.dfm}', [])))));
  Assert.AreEqual(1, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}',
    '{$IFDEF NIE}{$R *.res}{$ENDIF}', [])))), 'inaktiver Zweig zählt nicht');
end;

procedure TProjectSourceLayoutTests.InitializeAfterCreateForm;
const
  cLate =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    '  Application.Initialize;'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Layout(cLate);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Application.Initialize steht nach dem ersten Application.CreateForm.', mFindings[0].Message);
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Line);
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual(2, Integer(Length(mFix.Edits)), 'Zeile verschieben');
  Assert.AreEqual('  Application.Initialize;'#13#10, mFix.Edits[0].NewText);
  Assert.AreEqual(6, mFix.Edits[0].Range.StartPos.Line);
  Assert.AreEqual('', mFix.Edits[1].NewText);
  Assert.AreEqual(7, mFix.Edits[1].Range.StartPos.Line);
  Assert.AreEqual(8, mFix.Edits[1].Range.EndPos.Line);
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.InitializeMissing;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Layout(StringReplace(cLayoutGood, '  Application.Initialize;'#13#10, '', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Application.Initialize fehlt.', mFindings[0].Message);
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Line, 'am Hauptblock');
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('  Application.Initialize;'#13#10, mFix.Edits[0].NewText);
  Assert.AreEqual(6, mFix.Edits[0].Range.StartPos.Line, 'vor dem ersten CreateForm');
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.ConsoleNoInitializeCheck;
const
  cConsole =
    'program Werkzeug;'#13#10 +
    '{$APPTYPE CONSOLE}'#13#10 +
    'uses'#13#10 +
    '  System.SysUtils;'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Writeln(''x'');'#13#10 +
    'end.';
begin
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Werkzeug.dpr', cConsole, '', False))));
end;

procedure TProjectSourceLayoutTests.EntryInSecondUses;
const
  cTwo =
    'program Kasse;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    'uses'#13#10 +
    '  Kunden in ''Kunden.pas'';'#13#10 +
    '{$R *.res}'#13#10 +
    'begin'#13#10 +
    '  Application.Initialize;'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Layout(cTwo);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Projekteintrag "Kunden" steht in einer zweiten uses-Klausel; die IDE pflegt nur die erste.',
    mFindings[0].Message);
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.AbsolutePathRelativeFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Layout(StringReplace(cLayoutGood, '{frmHaupt};', '{frmHaupt},'#13#10 +
    '  Hilfen in ''C:\Shared\Hilfen.pas'';', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Pfad von Hilfen ist absolut; das Projekt bricht in einem anderen Ordner.', mFindings[0].Message);
  Assert.AreEqual(4, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(12, mFindings[0].Range.StartPos.Character, 'am Pfad');
  Assert.AreEqual('Relativen Pfad ..\Shared\Hilfen.pas einsetzen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual('''..\Shared\Hilfen.pas''', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := Layout(StringReplace(cLayoutGood, '''Haupt.pas''', '''C:\P\Forms\Haupt.pas''', []));
  Assert.AreEqual('''Forms\Haupt.pas''', mFindings[0].Fixes[0].Edits[0].NewText, 'Unterordner');
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.PathFixInProjectKeepsBaseText;
const
  cProject = '<Project>'#13#10'    <PropertyGroup>'#13#10'        <MainSource>Kasse.dpr</MainSource>'#13#10 +
    '    </PropertyGroup>'#13#10'    <ItemGroup>'#13#10 +
    '        <DCCReference Include="C:\Shared\Hilfen.pas"/>'#13#10'    </ItemGroup>'#13#10'</Project>';
var
  mContext: TRuleContext;
  mFindings: TArray<TRuleFinding>;
  mOthers: TArray<TRuleFileEdits>;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := cDprFile;
  mContext.RelativePath := ExtractFileName(cDprFile);
  mContext.Text := StringReplace(cLayoutGood, '{frmHaupt};', '{frmHaupt},'#13#10 +
    '  Hilfen in ''C:\Shared\Hilfen.pas'';', []);
  mContext.ReadFile :=
    function(const AName: string; out AData: TBytes): Boolean
    begin
      Result := SameText(AName, 'Kasse.dproj');
      AData := TEncoding.UTF8.GetBytes(cProject);
    end;
  mFindings := TRuleAssert.ContextFindings(TProjectSourceLayoutRule.Create, mContext, '');
  mContext := Default(TRuleContext);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mOthers := mFindings[0].Fixes[0].OtherFiles;
  Assert.AreEqual(1, Integer(Length(mOthers)));
  Assert.AreEqual('C:\P\Kasse.dproj', mOthers[0].FileName);
  Assert.AreEqual(cProject, mOthers[0].BaseText);
end;

procedure TProjectSourceLayoutTests.AbsolutePathOtherDriveWithoutFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Layout(StringReplace(cLayoutGood, '''Haupt.pas''', '''D:\Fremd\Haupt.pas''', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  mFindings := Layout(StringReplace(cLayoutGood, '''Haupt.pas''', '''\\server\Haupt.pas''', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), 'UNC: ' + TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.AbsolutePathInPackage;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunLayout('C:\P\Paket.dpk', 'package Paket;'#13#10'requires rtl;'#13#10'contains'#13#10 +
    '  Hilfen in ''C:\Shared\Hilfen.pas'',  Eigen in ''Eigen.pas'';'#13#10'end.', '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('''..\Shared\Hilfen.pas''', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.PathCaseOnlyWithOption;
const
  cEntries = '{frmHaupt},'#13#10'  Kunden in ''forms\kunden.pas'','#13#10 +
    '  Artikel in ''Forms\Sub\Artikel.pas'','#13#10'  Hilfen in ''..\shared\Hilfen.pas'';';
var
  mText: string;
  mFindings: TArray<TRuleFinding>;
begin
  mText := StringReplace(cLayoutGood, '{frmHaupt};', cEntries, []);
  mFindings := RunPaths(cDprFile, mText, '');
  Assert.AreEqual(0, Integer(Length(mFindings)), 'Vorgabe aus: ' + TRuleAssert.LineMessages(mFindings));
  mFindings := RunPaths(cDprFile, mText, '{"rules": {"project-source-layout": {"cases": ["path-case"]}}}');
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Schreibweise von Kunden weicht von der Datei ab (Forms\Kunden.pas).', mFindings[0].Message);
  Assert.AreEqual('''Forms\Kunden.pas''', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual('''..\Shared\Hilfen.pas''', mFindings[1].Fixes[0].Edits[0].NewText, 'nur hinter ..\ verglichen');
  Assert.AreEqual('Schreibweise von Hilfen weicht von der Datei ab (Shared\Hilfen.pas).', mFindings[1].Message);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.CasesOptionLimits;
const
  cBad =
    'program Anders;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms;'#13#10 +
    'begin'#13#10 +
    '  Application.Run;'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  Assert.AreEqual(3, Integer(Length(Layout(cBad))), 'name, resource, initialize');
  mFindings := RunLayout(cDprFile, cBad, '{"rules": {"project-source-layout": {"cases": ["resource"]}}}', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cResourceMissing, mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.DunitxRunnerOnlyBasicCases;
const
  cRunner =
    'program Tests;'#13#10 +
    'uses'#13#10 +
    '  Vcl.Forms,'#13#10 +
    '  DUnitX.TestFramework;'#13#10 +
    'begin'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunLayout('C:\P\Tests.dpr', cRunner, '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cResourceMissing, mFindings[0].Message);
  mFindings := RunLayout('C:\P\Dienst.dpr', StringReplace(StringReplace(cRunner, 'DUnitX.TestFramework',
    'Vcl.SvcMgr', []), 'program Tests', 'program Dienst', []), '', False);
  Assert.AreEqual(1, Integer(Length(mFindings)), 'Dienst: ' + TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.LiveSilent;
begin
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Anders.dpr', cLayoutGood, '', True))), 'nur projektweit');
end;

procedure TProjectSourceLayoutTests.UnitAndPackageSilent;
const
  cUnit = 'unit Kasse;'#13#10'interface'#13#10'implementation'#13#10'end.';
  cPackage = 'package Paket;'#13#10'requires'#13#10'  rtl;'#13#10'end.';
begin
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Anders.pas', cUnit, '', False))), 'Unit');
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Anders.dpk', cPackage, '', False))), 'Package');
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Anders.dpr', cUnit, '', False))), 'Unit in .dpr');
end;

procedure TProjectSourceLayoutTests.NameFromInvalidFileNameSilent;
begin
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Mein-Tool.dpr', cLayoutGood, '', False))), 'Bindestrich');
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\1Kasse.dpr', cLayoutGood, '', False))), 'Ziffer vorn');
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Meine Kasse.dpr', cLayoutGood, '', False))), 'Leerzeichen');
  Assert.AreEqual(0, Integer(Length(RunLayout('C:\P\Kasse..Neu.dpr', cLayoutGood, '', False))), 'leerer Teil');
  Assert.AreEqual(1, Integer(Length(RunLayout('C:\P\Kasse.Neu.dpr', cLayoutGood, '', False))), 'Punkte erlaubt');
end;

procedure TProjectSourceLayoutTests.RegionWithResTextNotResource;
begin
  Assert.AreEqual(1, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$REGION ''x.res''}'#13#10 +
    '{$ENDREGION}', [])))), 'REGION');
  Assert.AreEqual(1, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$RANGECHECKS ON} // a.res',
    [])))), 'RANGECHECKS');
  Assert.AreEqual(0, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '{$R'#9'*.res}', [])))),
    'Tabulator');
  Assert.AreEqual(0, Integer(Length(Layout(StringReplace(cLayoutGood, '{$R *.res}', '(*$R *.res*)', [])))),
    'Klammer-Stern');
end;

procedure TProjectSourceLayoutTests.FmxAndLibrary;
const
  cLibrary =
    'library Kasse;'#13#10 +
    'uses'#13#10 +
    '  System.SysUtils;'#13#10 +
    'begin'#13#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Layout(StringReplace(StringReplace(cLayoutGood, 'Vcl.Forms', 'FMX.Forms', []),
    '  Application.Initialize;'#13#10, '', []));
  Assert.AreEqual(1, Integer(Length(mFindings)), 'FMX: ' + TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Application.Initialize fehlt.', mFindings[0].Message);
  mFindings := Layout(cLibrary);
  Assert.AreEqual(1, Integer(Length(mFindings)), 'Bibliothek: ' + TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cResourceMissing, mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectSourceLayoutTests.LibraryWithFormsNoInitializeCheck;
const
  // DLL mit Formularen (FireDAC-Beispiel DLL_Sharing): Application.Initialize gehört ins Programm, nicht in die DLL.
  cLibrary =
    'library Kasse;'#13#10 +
    'uses'#13#10 +
    '  Forms,'#13#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#13#10 +
    '{$R *.res}'#13#10 +
    'procedure Zeige; stdcall;'#13#10 +
    'begin'#13#10 +
    '  Application.CreateForm(TfrmHaupt, frmHaupt);'#13#10 +
    'end;'#13#10 +
    'exports Zeige;'#13#10 +
    'begin'#13#10 +
    'end.';
begin
  Assert.AreEqual(0, Integer(Length(Layout(cLibrary))), TRuleAssert.LineMessages(Layout(cLibrary)));
end;

end.
