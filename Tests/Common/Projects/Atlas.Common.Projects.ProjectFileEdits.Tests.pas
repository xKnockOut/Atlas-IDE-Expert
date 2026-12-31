unit Atlas.Common.Projects.ProjectFileEdits.Tests;

// Tests der Einträge in .dpr/.dpk und .dproj als Text-Edits (#274, #297, #3125).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectFileEditsTests = class
  public
    [Test]
    procedure ProgramGetsPlainUnit;
    [Test]
    procedure PackageGetsContains;
    [Test]
    procedure ProjectWithoutUnitsGetsReference;
    [Test]
    procedure ProgramEntryWithFormComment;
    [Test]
    procedure ReferenceWithDesignClass;
    [Test]
    procedure ReplacesReferenceAtLine;
    [Test]
    procedure ProgramCodeWithContainsKeepsUsesClause;
    [Test]
    procedure ReferenceEscapesXml;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Projects.ProjectFileEdits,
  Atlas.Tests.TextEdits,
  Atlas.Tests.SourceText,
  Atlas.Common.Documents.Contract;

const
  cProject = '<Project>'#10'    <ItemGroup>'#10'        <DelphiCompile Include="App.dpr"/>'#10 +
    '        <DCCReference Include="Haupt.pas">'#10'            <Form>HauptForm</Form>'#10 +
    '        </DCCReference>'#10'        <DCCReference Include="Alt.pas"/>'#10'    </ItemGroup>'#10'</Project>';

{ TProjectFileEditsTests }

procedure TProjectFileEditsTests.ProgramGetsPlainUnit;
const
  cTests = 'program Tests;'#10'uses'#10'  DUnitX.TestFramework,'#10'  Kunden.Tests in ''Kunden.Tests.pas'';'#10 +
    'begin'#10'end.';
var
  mEdit: TTextEdit;
  mText: string;
begin
  Assert.IsTrue(TProjectFileEdits.UsesEntryEdit(cTests, 'Rechnung.Tests', 'Sub\Rechnung.Tests.pas', '', mEdit));
  mText := TTestEdits.Apply(cTests, mEdit);
  Assert.IsTrue(Pos('  Kunden.Tests in ''Kunden.Tests.pas'','#10'  Rechnung.Tests in ''Sub\Rechnung.Tests.pas'';',
    mText) > 0, mText);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
  // Schon eingetragen (auch mit anderer Schreibweise): kein Edit.
  Assert.IsFalse(TProjectFileEdits.UsesEntryEdit(cTests, 'kunden.tests', 'Kunden.Tests.pas', '', mEdit));
  Assert.IsFalse(TProjectFileEdits.UsesEntryEdit('program P;'#10'begin'#10'end.', 'A', 'A.pas', '', mEdit));
end;

procedure TProjectFileEditsTests.PackageGetsContains;
const
  cPackage = 'package Paket;'#10'requires'#10'  rtl,'#10'  vcl;'#10'contains'#10 +
    '  Haupt in ''Haupt.pas'';'#10'end.';
var
  mEdit: TTextEdit;
  mText: string;
begin
  // Units einer .dpk stehen unter contains, nicht unter requires (#299).
  Assert.IsTrue(TProjectFileEdits.UsesEntryEdit(cPackage, 'Knopf', 'Knopf.pas', '', mEdit));
  mText := TTestEdits.Apply(cPackage, mEdit);
  Assert.IsTrue(Pos('  vcl;'#10'contains'#10'  Haupt in ''Haupt.pas'','#10'  Knopf in ''Knopf.pas'';'#10'end.',
    mText) > 0, mText);
  Assert.IsFalse(TProjectFileEdits.UsesEntryEdit(cPackage, 'haupt', 'Haupt.pas', '', mEdit));
end;

procedure TProjectFileEditsTests.ProjectWithoutUnitsGetsReference;
const
  cEmpty = '<Project>'#10'    <ItemGroup>'#10'        <DelphiCompile Include="App.dpr"/>'#10 +
    '        <BuildConfiguration Include="Base">'#10'            <Key>Base</Key>'#10 +
    '        </BuildConfiguration>'#10'    </ItemGroup>'#10'</Project>';
var
  mEdit: TTextEdit;
  mText: string;
begin
  Assert.IsTrue(TProjectFileEdits.ReferenceEdit(cEmpty, 'Werkzeug.pas', '', '', mEdit));
  mText := TTestEdits.Apply(cEmpty, mEdit);
  Assert.IsTrue(Pos('<DelphiCompile Include="App.dpr"/>'#10'        <DCCReference Include="Werkzeug.pas"/>'#10 +
    '        <BuildConfiguration Include="Base">', mText) > 0, mText);
end;


procedure TProjectFileEditsTests.ProgramEntryWithFormComment;
var
  mEdit: TTextEdit;
begin
  Assert.IsTrue(TProjectFileEdits.UsesEntryEdit('program P;'#10'uses'#10'  A in ''A.pas'';'#10'begin'#10'end.', 'Kunde',
    'Kunde.pas', '{frmKunde}', mEdit));
  Assert.AreEqual(','#10'  Kunde in ''Kunde.pas'' {frmKunde}', mEdit.NewText);
end;

procedure TProjectFileEditsTests.ReferenceWithDesignClass;
var
  mEdit: TTextEdit;
  mText: string;
begin
  Assert.IsTrue(TProjectFileEdits.ReferenceEdit(cProject, 'Daten.pas', 'DM', 'TDataModule', mEdit));
  mText := TTestEdits.Apply(cProject, mEdit);
  Assert.IsTrue(Pos('        <DCCReference Include="Alt.pas"/>'#10'        <DCCReference Include="Daten.pas">'#10 +
    '            <Form>DM</Form>'#10'            <FormType>dfm</FormType>'#10 +
    '            <DesignClass>TDataModule</DesignClass>'#10'        </DCCReference>'#10'    </ItemGroup>', mText) > 0,
    mText);
  Assert.IsFalse(TProjectFileEdits.ReferenceEdit('<Project/>', 'A.pas', '', '', mEdit));
end;

procedure TProjectFileEditsTests.ReplacesReferenceAtLine;
var
  mEdit: TTextEdit;
  mText: string;
begin
  // Mehrzeiliges DCCReference ab Zeile 3 wird ganz ersetzt.
  Assert.IsTrue(TProjectFileEdits.ReplaceReferenceEdit(cProject, 3, 'Haupt.pas', 'frmHaupt', '', mEdit));
  mText := TTestEdits.Apply(cProject, mEdit);
  Assert.IsTrue(Pos('"App.dpr"/>'#10'        <DCCReference Include="Haupt.pas">'#10 +
    '            <Form>frmHaupt</Form>'#10'        </DCCReference>'#10'        <DCCReference Include="Alt.pas"/>',
    mText) > 0, mText);
  // Einzeiliges bekommt ein Formular.
  Assert.IsTrue(TProjectFileEdits.ReplaceReferenceEdit(cProject, 6, 'Alt.pas', 'frmAlt', '', mEdit));
  mText := TTestEdits.Apply(cProject, mEdit);
  Assert.IsTrue(Pos('        <DCCReference Include="Alt.pas">'#10'            <Form>frmAlt</Form>'#10 +
    '        </DCCReference>'#10'    </ItemGroup>', mText) > 0, mText);
  Assert.IsFalse(TProjectFileEdits.ReplaceReferenceEdit(cProject, 2, 'App.pas', '', '', mEdit));
end;

procedure TProjectFileEditsTests.ProgramCodeWithContainsKeepsUsesClause;
const
  cCode = 'program P;'#10'uses'#10'  A in ''A.pas'';'#10'begin'#10'  if Liste.Contains(1) then'#10'    Start;'#10'end.';
var
  mEdit: TTextEdit;
  mText: string;
begin
  // "contains" leitet nur in einem Package eine Liste ein (#4544).
  Assert.IsTrue(TProjectFileEdits.UsesEntryEdit(cCode, 'B', 'B.pas', '', mEdit));
  mText := TTestEdits.Apply(cCode, mEdit);
  Assert.IsTrue(Pos('uses'#10'  A in ''A.pas'','#10'  B in ''B.pas'';'#10'begin', mText) > 0, mText);
end;

procedure TProjectFileEditsTests.ReferenceEscapesXml;
begin
  // Pfad, Formular und Klasse stehen in XML (#4545).
  Assert.AreEqual('<DCCReference Include="R&amp;D\A.pas"/>',
    TProjectFileEdits.ReferenceText('R&D\A.pas', '', '', '', #10));
  Assert.AreEqual('<DCCReference Include="R&amp;D\A.pas">'#10'    <Form>frm&amp;A</Form>'#10 +
    '    <FormType>dfm</FormType>'#10'    <DesignClass>TBasis&lt;T&gt;</DesignClass>'#10'</DCCReference>',
    TProjectFileEdits.ReferenceText('R&D\A.pas', 'frm&A', 'TBasis<T>', '', #10));
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectFileEditsTests);

end.
