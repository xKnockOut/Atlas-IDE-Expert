unit Atlas.Common.Projects.FileModel.Tests;

// Tests für das Lesemodell der Projektdateien .dpr, .dpk und .dproj (#3125).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectFileModelTests = class
  public
    [Test]
    procedure ReadsEntriesWithForm;
    [Test]
    procedure MarksConditionalEntry;
    [Test]
    procedure MarksSecondUses;
    [Test]
    procedure ConditionalIgnoresApostropheInComment;
    [Test]
    procedure ReadsRequires;
    [Test]
    procedure ReadsDcpAndForm;
    [Test]
    procedure SkipsReferenceWithFalseCondition;
    [Test]
    procedure SearchPathsMarkInherited;
    [Test]
    procedure SearchPathsUnresolvedMacro;
    [Test]
    procedure SearchPathsKeepRepeatedEntry;
    [Test]
    procedure SameFileIgnoresCaseAndSlash;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.FileModel;

const
  cDproj =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <MainSource>Demo.dpr</MainSource>'#13#10 +
    '        <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '        <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <Base>true</Base>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '        <DCC_UnitSearchPath>Source;$(DCC_UnitSearchPath);$(FehltNoch)\Lib</DCC_UnitSearchPath>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)">'#13#10 +
    '            <MainSource>MainSource</MainSource>'#13#10 +
    '        </DelphiCompile>'#13#10 +
    '        <DCCReference Include="rtl.dcp"/>'#13#10 +
    '        <DCCReference Include="Haupt.pas">'#13#10 +
    '            <Form>frmHaupt</Form>'#13#10 +
    '        </DCCReference>'#13#10 +
    '        <DCCReference Include="Nur64.pas" Condition="''$(Platform)''==''Win64''"/>'#13#10 +
    '    </ItemGroup>'#13#10 +
    '</Project>'#13#10;

function Options(const APlatform: string): TDprojOptions;
begin
  Result := Default(TDprojOptions);
  Result.Platform := APlatform;
end;

{ TProjectFileModelTests }

procedure TProjectFileModelTests.ReadsEntriesWithForm;
var
  mEntries: TArray<TProjectEntry>;
begin
  mEntries := TProjectFileModel.ReadSource('C:\P\Demo.dpr',
    'program Demo;'#13#10'uses'#13#10'  Haupt in ''Haupt.pas'' {frmHaupt},'#13#10 +
    '  System.SysUtils;'#13#10'begin'#13#10'end.'#13#10);
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.AreEqual('Haupt', mEntries[0].UnitName);
  Assert.AreEqual('Haupt.pas', mEntries[0].InPath);
  Assert.AreEqual('C:\P\Haupt.pas', mEntries[0].FileName);
  Assert.AreEqual('frmHaupt', mEntries[0].FormName);
  Assert.AreEqual(3, mEntries[0].Line);
  Assert.AreEqual(3, mEntries[0].Column);
  Assert.IsFalse(mEntries[0].InConditional);
  Assert.IsFalse(mEntries[0].SecondUses);
  Assert.AreEqual('System.SysUtils', mEntries[1].UnitName);
  Assert.AreEqual('', mEntries[1].InPath);
  Assert.AreEqual('', mEntries[1].FormName);
  Assert.AreEqual(4, mEntries[1].Line);
end;

procedure TProjectFileModelTests.MarksConditionalEntry;
var
  mEntries: TArray<TProjectEntry>;
begin
  mEntries := TProjectFileModel.ReadSource('C:\P\Demo.dpr',
    'program Demo;'#13#10'uses'#13#10'  A in ''A.pas'','#13#10'  {$IFDEF DEBUG}'#13#10'  B in ''B.pas'','#13#10 +
    '  {$ENDIF}'#13#10'  C in ''C.pas'';'#13#10'begin'#13#10'end.'#13#10);
  Assert.AreEqual(3, Integer(Length(mEntries)));
  Assert.IsFalse(mEntries[0].InConditional);
  Assert.AreEqual('B', mEntries[1].UnitName);
  Assert.IsTrue(mEntries[1].InConditional);
  Assert.IsFalse(mEntries[2].InConditional);
end;

procedure TProjectFileModelTests.MarksSecondUses;
var
  mEntries: TArray<TProjectEntry>;
begin
  mEntries := TProjectFileModel.ReadSource('C:\P\Demo.dpr',
    'program Demo;'#13#10'uses A;'#13#10'uses B;'#13#10'begin'#13#10'end.'#13#10);
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.IsFalse(mEntries[0].SecondUses);
  Assert.AreEqual('B', mEntries[1].UnitName);
  Assert.IsTrue(mEntries[1].SecondUses);
end;

procedure TProjectFileModelTests.ConditionalIgnoresApostropheInComment;
var
  mEntries: TArray<TProjectEntry>;
begin
  mEntries := TProjectFileModel.ReadSource('C:\P\Demo.dpr',
    'program Demo;'#13#10'uses'#13#10'  { Don''t touch }'#13#10'  A,'#13#10'  {$IFDEF DEBUG}'#13#10 +
    '  B,'#13#10'  {$ENDIF}'#13#10'  (* it''s fine *)'#13#10'  C,'#13#10'  {$IFDEF X} { $ENDIF } (* $ENDIF *)'#13#10 +
    '  D,'#13#10'  {$ENDIF}'#13#10'  E;'#13#10'begin'#13#10'end.'#13#10);
  Assert.AreEqual(5, Integer(Length(mEntries)));
  Assert.IsFalse(mEntries[0].InConditional);
  Assert.IsTrue(mEntries[1].InConditional);
  Assert.IsFalse(mEntries[2].InConditional);
  Assert.IsTrue(mEntries[3].InConditional);
  Assert.IsFalse(mEntries[4].InConditional);
end;

procedure TProjectFileModelTests.ReadsRequires;
const
  cDpk = 'package Demo;'#13#10'requires'#13#10'  rtl,'#13#10'  vcl;'#13#10'contains'#13#10 +
    '  Haupt in ''Haupt.pas'';'#13#10'end.'#13#10;
var
  mRequires: TArray<string>;
  mEntries: TArray<TProjectEntry>;
begin
  mRequires := TProjectFileModel.ReadRequires(cDpk);
  Assert.AreEqual(2, Integer(Length(mRequires)));
  Assert.AreEqual('rtl', mRequires[0]);
  Assert.AreEqual('vcl', mRequires[1]);
  mEntries := TProjectFileModel.ReadSource('C:\P\Demo.dpk', cDpk);
  Assert.AreEqual(1, Integer(Length(mEntries)));
  Assert.AreEqual('Haupt', mEntries[0].UnitName);
  Assert.IsFalse(mEntries[0].SecondUses);
end;

procedure TProjectFileModelTests.ReadsDcpAndForm;
var
  mMainSource: string;
  mReferences: TArray<TDprojReference>;
begin
  Assert.IsTrue(TProjectFileModel.ReadDproj('C:\P\Demo.dproj', cDproj, Options('Win32'), mMainSource,
    mReferences));
  Assert.AreEqual('C:\P\Demo.dpr', mMainSource);
  Assert.AreEqual(2, Integer(Length(mReferences)));
  Assert.AreEqual('rtl.dcp', mReferences[0].Include);
  Assert.AreEqual('', mReferences[0].FormName);
  Assert.AreEqual(17, mReferences[0].Line);
  Assert.AreEqual('Haupt.pas', mReferences[1].Include);
  Assert.AreEqual('C:\P\Haupt.pas', mReferences[1].FileName);
  Assert.AreEqual('frmHaupt', mReferences[1].FormName);
  Assert.AreEqual(18, mReferences[1].Line);
  Assert.IsFalse(TProjectFileModel.ReadDproj('C:\P\Demo.dproj', '<kein', Options(''), mMainSource, mReferences));
end;

procedure TProjectFileModelTests.SkipsReferenceWithFalseCondition;
var
  mMainSource: string;
  mReferences: TArray<TDprojReference>;
begin
  Assert.IsTrue(TProjectFileModel.ReadDproj('C:\P\Demo.dproj', cDproj, Options('Win64'), mMainSource,
    mReferences));
  Assert.AreEqual(3, Integer(Length(mReferences)));
  Assert.AreEqual('Nur64.pas', mReferences[2].Include);
  Assert.AreEqual(21, mReferences[2].Line);
end;

procedure TProjectFileModelTests.SearchPathsMarkInherited;
var
  mEntries: TArray<TSearchPathEntry>;
begin
  mEntries := TProjectFileModel.SearchPaths('C:\P\Demo.dproj', cDproj, Options(''));
  Assert.AreEqual(3, Integer(Length(mEntries)));
  Assert.AreEqual('DCC_UnitSearchPath', mEntries[0].ListName);
  Assert.AreEqual('Source', mEntries[0].Raw);
  Assert.AreEqual(11, mEntries[0].Line);
  Assert.IsFalse(mEntries[0].&Inherited);
  Assert.IsTrue(mEntries[0].Resolved);
  Assert.AreEqual('$(DCC_UnitSearchPath)', mEntries[1].Raw);
  Assert.IsTrue(mEntries[1].&Inherited);
end;

procedure TProjectFileModelTests.SearchPathsUnresolvedMacro;
var
  mEntries: TArray<TSearchPathEntry>;
begin
  mEntries := TProjectFileModel.SearchPaths('C:\P\Demo.dproj', cDproj, Options(''));
  Assert.AreEqual(3, Integer(Length(mEntries)));
  Assert.AreEqual('$(FehltNoch)\Lib', mEntries[2].Raw);
  Assert.IsFalse(mEntries[2].&Inherited);
  Assert.IsFalse(mEntries[2].Resolved);
  Assert.AreEqual('', mEntries[2].Expanded);
  Assert.AreEqual('C:\P\Source', mEntries[0].Expanded);
end;

procedure TProjectFileModelTests.SearchPathsKeepRepeatedEntry;
var
  mEntries: TArray<TSearchPathEntry>;
begin
  mEntries := TProjectFileModel.SearchPaths('C:\P\Demo.dproj', StringReplace(cDproj, 'Source;', 'Source;Source;', []),
    Options(''));
  Assert.AreEqual(4, Integer(Length(mEntries)), 'derselbe Eintrag zweimal in einer Liste');
  Assert.AreEqual('Source', mEntries[1].Raw);
end;

procedure TProjectFileModelTests.SameFileIgnoresCaseAndSlash;
begin
  Assert.IsTrue(TProjectFileModel.SameFile('C:\P\Src\Haupt.pas', 'c:/p/src/HAUPT.pas'));
  Assert.IsTrue(TProjectFileModel.SameFile('C:\P\Src\..\Haupt.pas', 'C:\P\Haupt.pas'));
  Assert.IsFalse(TProjectFileModel.SameFile('C:\P\Haupt.pas', 'C:\P\Neben.pas'));
end;

end.
