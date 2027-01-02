unit Atlas.Common.Projects.DprojEditor.Tests;

// Tests für Änderungen an der .dproj als Text (#301).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDprojEditorTests = class
  public
    [Test]
    procedure ConfigKeys;
    [Test]
    procedure AddsOnlyToExistingLine;
    [Test]
    procedure PresentValueUnchanged;
    [Test]
    procedure MissingPropertyGetsLine;
    [Test]
    procedure UnknownGroup;
    [Test]
    procedure SetValueReplaces;
    [Test]
    procedure SetValueAddsLine;
    [Test]
    procedure ValueOfReadsGroup;
    /// <summary>#3127: Einträge einer Liste samt Trenner entfernen, den ersten doppelten behalten.</summary>
    [Test]
    procedure RemovesListItems;
    /// <summary>#4619: Das Semikolon einer XML-Entität trennt keine Einträge.</summary>
    [Test]
    procedure RemovesListItemsWithEntities;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.DprojEditor,
  Atlas.Common.Documents.Contract,
  Atlas.Tests.TextEdits;

const
  cDproj =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '        <DCC_UnitSearchPath>Source;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '        <DCC_Define>DEBUG;$(DCC_Define)</DCC_Define>'#13#10 +
    '        <DCC_Optimize>false</DCC_Optimize>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <PropertyGroup Condition="''$(Cfg_2)'' != ''''">'#13#10 +
    '        <DCC_Optimize>true</DCC_Optimize>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <BuildConfiguration Include="Base">'#13#10 +
    '            <Key>Base</Key>'#13#10 +
    '        </BuildConfiguration>'#13#10 +
    '        <BuildConfiguration Include="Debug">'#13#10 +
    '            <Key>Cfg_1</Key>'#13#10 +
    '            <CfgParent>Base</CfgParent>'#13#10 +
    '        </BuildConfiguration>'#13#10 +
    '        <BuildConfiguration Include="Release">'#13#10 +
    '            <Key>Cfg_2</Key>'#13#10 +
    '            <CfgParent>Base</CfgParent>'#13#10 +
    '        </BuildConfiguration>'#13#10 +
    '    </ItemGroup>'#13#10 +
    '</Project>'#13#10;

{ TDprojEditorTests }

procedure TDprojEditorTests.ConfigKeys;
begin
  Assert.AreEqual('Cfg_1', TDprojEditor.ConfigKey(cDproj, 'debug'));
  Assert.AreEqual('Cfg_2', TDprojEditor.ConfigKey(cDproj, 'Release'));
  Assert.AreEqual('Base', TDprojEditor.ConfigKey(cDproj, 'Base'));
  Assert.AreEqual('', TDprojEditor.ConfigKey(cDproj, 'Profil'));
end;

procedure TDprojEditorTests.AddsOnlyToExistingLine;
var
  mNewText: string;
begin
  Assert.AreEqual(Ord(TDprojEditResult.Added), Ord(TDprojEditor.AddToList(cDproj, 'Cfg_1', 'DCC_Define', 'TEST',
    mNewText)));
  Assert.AreEqual(StringReplace(cDproj, '>DEBUG;', '>TEST;DEBUG;', []), mNewText);
  Assert.AreEqual(Ord(TDprojEditResult.Added), Ord(TDprojEditor.AddToList(cDproj, 'Base', 'DCC_UnitSearchPath',
    'Lib\A&B', mNewText)));
  Assert.AreEqual(StringReplace(cDproj, '>Source;', '>Lib\A&amp;B;Source;', []), mNewText);
end;

procedure TDprojEditorTests.PresentValueUnchanged;
var
  mNewText: string;
begin
  Assert.AreEqual(Ord(TDprojEditResult.Present), Ord(TDprojEditor.AddToList(cDproj, 'Cfg_1', 'DCC_Define', 'debug',
    mNewText)));
  Assert.AreEqual(cDproj, mNewText);
  Assert.IsTrue(TDprojEditor.ListContains('Source\;$(X)', 'source'));
  Assert.IsFalse(TDprojEditor.ListContains('Source;$(X)', 'Sour'));
end;

procedure TDprojEditorTests.MissingPropertyGetsLine;
var
  mNewText: string;
begin
  // Bedingung mit Leerzeichen, Eigenschaft fehlt: neue Zeile direkt nach dem öffnenden Tag.
  Assert.AreEqual(Ord(TDprojEditResult.Added), Ord(TDprojEditor.AddToList(cDproj, 'Cfg_2', 'DCC_Define', 'RELEASE',
    mNewText)));
  Assert.AreEqual(StringReplace(cDproj, '''$(Cfg_2)'' != ''''">'#13#10, '''$(Cfg_2)'' != ''''">'#13#10 +
    '        <DCC_Define>RELEASE;$(DCC_Define)</DCC_Define>'#13#10, []), mNewText);
end;

procedure TDprojEditorTests.UnknownGroup;
var
  mNewText: string;
begin
  Assert.AreEqual(Ord(TDprojEditResult.NoGroup), Ord(TDprojEditor.AddToList(cDproj, 'Cfg_9', 'DCC_Define', 'X',
    mNewText)));
  Assert.AreEqual(cDproj, mNewText);
end;

procedure TDprojEditorTests.SetValueReplaces;
var
  mNewText: string;
begin
  Assert.AreEqual(Ord(TDprojEditResult.Added), Ord(TDprojEditor.SetValue(cDproj, 'Cfg_1', 'DCC_Optimize', 'true',
    mNewText)));
  Assert.AreEqual(StringReplace(cDproj, '<DCC_Optimize>false<', '<DCC_Optimize>true<', []), mNewText);
  Assert.AreEqual(Ord(TDprojEditResult.Present), Ord(TDprojEditor.SetValue(cDproj, 'Cfg_2', 'DCC_Optimize', 'true',
    mNewText)));
  Assert.AreEqual(cDproj, mNewText);
end;

procedure TDprojEditorTests.SetValueAddsLine;
var
  mNewText: string;
begin
  // Eigenschaft fehlt in der Gruppe (DCC_Optimize steht nur in Cfg_1/Cfg_2): neue Zeile ohne Listenanhang.
  Assert.AreEqual(Ord(TDprojEditResult.Added), Ord(TDprojEditor.SetValue(cDproj, 'Base', 'DCC_DcuOutput',
    '.\$(Platform)\A&B', mNewText)));
  Assert.AreEqual(StringReplace(cDproj, '''$(Base)''!=''''">'#13#10, '''$(Base)''!=''''">'#13#10 +
    '        <DCC_DcuOutput>.\$(Platform)\A&amp;B</DCC_DcuOutput>'#13#10, []), mNewText);
  Assert.AreEqual(Ord(TDprojEditResult.NoGroup), Ord(TDprojEditor.SetValue(cDproj, 'Cfg_9', 'DCC_Optimize', 'true',
    mNewText)));
  Assert.AreEqual(cDproj, mNewText);
end;

procedure TDprojEditorTests.ValueOfReadsGroup;
var
  mValue: string;
begin
  Assert.IsTrue(TDprojEditor.ValueOf(cDproj, 'Cfg_1', 'DCC_Optimize', mValue));
  Assert.AreEqual('false', mValue);
  // Steht nur in einer anderen Gruppe.
  Assert.IsFalse(TDprojEditor.ValueOf(cDproj, 'Base', 'DCC_Optimize', mValue));
  Assert.AreEqual('', mValue);
end;

procedure TDprojEditorTests.RemovesListItems;
const
  cText = '<P>'#10'  <DCC_UnitSearchPath>..\Common;Alt;..\common\;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#10 +
    '  <DCC_UnitSearchPath>..\Common;Alt</DCC_UnitSearchPath>'#10'</P>';
var
  mIsCommon, mIsAlt: TFunc<string, Boolean>;
  mEdits: TArray<TTextEdit>;
begin
  mIsCommon :=
    function(AItem: string): Boolean
    begin
      Result := SameText(AItem.Replace('\', '/').TrimRight(['/']), '../Common');
    end;
  mIsAlt :=
    function(AItem: string): Boolean
    begin
      Result := SameText(AItem, 'Alt');
    end;
  mEdits := TDprojEditor.ListItemEdits(cText, 'DCC_UnitSearchPath', mIsCommon, True);
  Assert.AreEqual(2, Integer(Length(mEdits)));
  Assert.AreEqual('<P>'#10'  <DCC_UnitSearchPath>..\Common;Alt;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#10 +
    '  <DCC_UnitSearchPath>Alt</DCC_UnitSearchPath>'#10'</P>', TTestEdits.Apply(cText, mEdits));
  // Letzter Eintrag: der Trenner davor geht mit.
  mEdits := TDprojEditor.ListItemEdits(cText, 'DCC_UnitSearchPath', mIsAlt, False);
  Assert.AreEqual('<P>'#10'  <DCC_UnitSearchPath>..\Common;..\common\;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#10 +
    '  <DCC_UnitSearchPath>..\Common</DCC_UnitSearchPath>'#10'</P>', TTestEdits.Apply(cText, mEdits));
  Assert.AreEqual(0, Integer(Length(TDprojEditor.ListItemEdits(cText, 'DCC_IncludePath', mIsAlt, False))));
end;

procedure TDprojEditorTests.RemovesListItemsWithEntities;
const
  cText = '  <DCC_UnitSearchPath>..\R&amp;D;Alt&#38;Neu;Rest</DCC_UnitSearchPath>';
var
  mIs: TFunc<string, Boolean>;
  mSeen: string;
  mEdits: TArray<TTextEdit>;
begin
  mSeen := '';
  mIs :=
    function(AItem: string): Boolean
    begin
      mSeen := mSeen + AItem + '|';
      Result := AItem = '..\R&D';
    end;
  mEdits := TDprojEditor.ListItemEdits(cText, 'DCC_UnitSearchPath', mIs, False);
  Assert.AreEqual('..\R&D|Alt&#38;Neu|Rest|', mSeen, 'Zahlen-Entitäten bleiben stehen.');
  Assert.AreEqual('  <DCC_UnitSearchPath>Alt&#38;Neu;Rest</DCC_UnitSearchPath>', TTestEdits.Apply(cText, mEdits));
end;

initialization
  TDUnitX.RegisterTestFixture(TDprojEditorTests);

end.
