unit Atlas.Common.Projects.ProjectEdits.Tests;

// Einträge in Projektdateien (#3123): Unit in uses bzw. contains, DCCReference in der .dproj.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectEditsTests = class
  public
    [Test]
    procedure UnitGoesToEndOfUses;
    [Test]
    procedure ListedUnitGetsNoEdit;
    [Test]
    procedure ReferenceAfterLast;
    [Test]
    procedure ReferenceWithChildren;
    [Test]
    procedure ReferenceBeforeBuildConfiguration;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Projects.ProjectEdits;

const
  cProgram = 'program P;'#10'uses'#10'  Haupt in ''Haupt.pas'';'#10'begin'#10'end.';
  cProject = '<Project>'#10'    <ItemGroup>'#10'        <DCCReference Include="Haupt.pas"/>'#10'    </ItemGroup>'#10 +
    '</Project>';

procedure TProjectEditsTests.UnitGoesToEndOfUses;
var
  mEdit: TTextEdit;
begin
  Assert.IsTrue(TProjectEdits.UnitProgramEdit(cProgram, 'Kunden.Daten', 'Sub\Kunden.Daten.pas', mEdit));
  Assert.AreEqual(','#10'  Kunden.Daten in ''Sub\Kunden.Daten.pas''', mEdit.NewText);
  Assert.AreEqual(2, mEdit.Range.StartPos.Line);
  Assert.AreEqual(22, mEdit.Range.StartPos.Character);
end;

procedure TProjectEditsTests.ListedUnitGetsNoEdit;
var
  mEdit: TTextEdit;
begin
  Assert.IsFalse(TProjectEdits.UnitProgramEdit(cProgram, 'haupt', 'Haupt.pas', mEdit));
  Assert.IsFalse(TProjectEdits.UnitProgramEdit('program P;'#10'begin'#10'end.', 'A', 'A.pas', mEdit));
end;

procedure TProjectEditsTests.ReferenceAfterLast;
var
  mEdit: TTextEdit;
begin
  Assert.IsTrue(TProjectEdits.ReferenceEdit(cProject, 'Kunden.pas', nil, mEdit));
  Assert.AreEqual(#10'        <DCCReference Include="Kunden.pas"/>', mEdit.NewText);
  Assert.AreEqual(2, mEdit.Range.StartPos.Line);
  Assert.IsFalse(TProjectEdits.ReferenceEdit('<Project/>', 'A.pas', nil, mEdit));
end;

procedure TProjectEditsTests.ReferenceWithChildren;
var
  mEdit: TTextEdit;
begin
  Assert.IsTrue(TProjectEdits.ReferenceEdit(cProject, 'Kunden.pas', TArray<string>.Create('<Form>Kunden</Form>'),
    mEdit));
  Assert.AreEqual(#10'        <DCCReference Include="Kunden.pas">'#10'            <Form>Kunden</Form>'#10 +
    '        </DCCReference>', mEdit.NewText);
end;

procedure TProjectEditsTests.ReferenceBeforeBuildConfiguration;
const
  cEmpty = '<Project>'#10'    <ItemGroup>'#10'        <BuildConfiguration Include="Base"/>'#10'    </ItemGroup>'#10 +
    '</Project>';
var
  mEdit: TTextEdit;
begin
  Assert.IsTrue(TProjectEdits.ReferenceEdit(cEmpty, 'A.pas', nil, mEdit));
  Assert.AreEqual('        <DCCReference Include="A.pas"/>'#10, mEdit.NewText);
  Assert.AreEqual(2, mEdit.Range.StartPos.Line);
  Assert.AreEqual(0, mEdit.Range.StartPos.Character);
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectEditsTests);

end.
