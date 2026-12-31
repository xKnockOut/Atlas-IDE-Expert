unit Editing.Internals.UnitTemplates.Tests;

// Tests für die Gerüste neuer Formulare, Frames, Datenmodule und Komponenten (#299).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUnitTemplatesTests = class
  public
    [Test]
    procedure FormUnitParses;
    [Test]
    procedure FormUnitWithoutVariable;
    [Test]
    procedure FormDfmParses;
    [Test]
    procedure InheritedDfm;
    [Test]
    procedure ComponentUnitRegisters;
    [Test]
    procedure ProgramGetsUsesAndCreateForm;
    [Test]
    procedure ProgramFrameWithoutCreateForm;
    [Test]
    procedure ProjectGetsReference;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Editing.Internals.UnitTemplates,
  Atlas.Tests.TextEdits,
  Atlas.Tests.SourceText,
  Atlas.Common.Documents.Contract;

{ TUnitTemplatesTests }

procedure TUnitTemplatesTests.FormUnitParses;
var
  mText: string;
  mSpec: TFormUnitSpec;
begin
  mSpec := TFormUnitSpec.Create('KundenForm', 'TKundenForm', TFormKind.Form);
  mSpec.GlobalVariable := True;
  mText := TUnitTemplates.FormUnit(mSpec, #13#10);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
  Assert.IsTrue(Pos('  TKundenForm = class(TForm)'#13#10, mText) > 0, mText);
  Assert.IsTrue(Pos('var'#13#10'  KundenForm: TKundenForm;', mText) > 0, mText);
  Assert.IsTrue(Pos('{$R *.dfm}', mText) > 0, mText);
  mSpec := TFormUnitSpec.Create('Daten', 'TDM', TFormKind.DataModule);
  mSpec.GlobalVariable := True;
  mText := TUnitTemplates.FormUnit(mSpec, #10);
  Assert.IsTrue(Pos('uses'#10'  System.SysUtils, System.Classes;', mText) > 0, mText);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
end;

procedure TUnitTemplatesTests.FormUnitWithoutVariable;
var
  mText: string;
  mSpec: TFormUnitSpec;
begin
  mSpec := TFormUnitSpec.Create('Kunde', 'TKundeForm', TFormKind.Form);
  mSpec.Ancestor := 'TBasisForm';
  mSpec.AncestorUnit := 'BasisForm';
  mText := TUnitTemplates.FormUnit(mSpec, #10);
  Assert.AreEqual(0, Pos('var', mText), mText);
  Assert.IsTrue(Pos('class(TBasisForm)', mText) > 0, mText);
  Assert.IsTrue(Pos('Vcl.Dialogs,'#10'  BasisForm;', mText) > 0, mText);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
end;

procedure TUnitTemplatesTests.FormDfmParses;
var
  mKind: TFormKind;
  mDocument: TDfmDocument;
begin
  for mKind := Low(TFormKind) to High(TFormKind) do
  begin
    mDocument := TDfmParser.Parse(TUnitTemplates.FormDfm('TAdresse', mKind, False, #13#10));
    try
      Assert.AreEqual(0, Integer(Length(mDocument.Errors)));
      Assert.AreEqual('Adresse', mDocument.Root.Name);
      Assert.AreEqual('TAdresse', mDocument.Root.TypeName);
    finally
      mDocument.Free;
    end;
  end;
end;

procedure TUnitTemplatesTests.InheritedDfm;
var
  mDocument: TDfmDocument;
begin
  mDocument := TDfmParser.Parse(TUnitTemplates.FormDfm('TKundeForm', TFormKind.Form, True, #10));
  try
    Assert.AreEqual(0, Integer(Length(mDocument.Errors)));
    Assert.AreEqual<TDfmObjectKind>(TDfmObjectKind.Inherited_, mDocument.Root.Kind);
  finally
    mDocument.Free;
  end;
end;

procedure TUnitTemplatesTests.ComponentUnitRegisters;
var
  mText: string;
begin
  mText := TUnitTemplates.ComponentUnit('MyButton', 'TMyButton', 'TButton', 'Vcl.StdCtrls', 'Eigene', #10);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
  Assert.IsTrue(Pos('  TMyButton = class(TButton)', mText) > 0, mText);
  Assert.IsTrue(Pos('  published'#10, mText) > 0, mText);
  Assert.IsTrue(Pos('  RegisterComponents(''Eigene'', [TMyButton]);', mText) > 0, mText);
  Assert.IsTrue(Pos('System.Classes, Vcl.StdCtrls;', mText) > 0, mText);
end;

const
  cProgramText =
    'program App;'#10#10'uses'#10'  Vcl.Forms,'#10'  Haupt in ''Haupt.pas'' {HauptForm};'#10#10'{$R *.res}'#10#10 +
    'begin'#10'  Application.Initialize;'#10'  Application.CreateForm(THauptForm, HauptForm);'#10 +
    '  Application.Run;'#10'end.';

procedure TUnitTemplatesTests.ProgramGetsUsesAndCreateForm;
var
  mEdits: TArray<TTextEdit>;
  mText: string;
begin
  Assert.IsTrue(TUnitTemplates.ProgramEdits(cProgramText, 'KundenForm', 'KundenForm.pas', 'TKundenForm',
    TFormKind.Form, mEdits));
  Assert.AreEqual(2, Integer(Length(mEdits)));
  // Hinteres Edit zuerst.
  mText := TTestEdits.Apply(TTestEdits.Apply(cProgramText, mEdits[1]), mEdits[0]);
  Assert.IsTrue(Pos('  Haupt in ''Haupt.pas'' {HauptForm},'#10'  KundenForm in ''KundenForm.pas'' {KundenForm};',
    mText) > 0, mText);
  Assert.IsTrue(Pos('  Application.CreateForm(TKundenForm, KundenForm);'#10'  Application.Run;', mText) > 0, mText);
  Assert.IsTrue(TTestSource.Parses(mText), mText);
end;

procedure TUnitTemplatesTests.ProgramFrameWithoutCreateForm;
var
  mEdits: TArray<TTextEdit>;
begin
  Assert.IsTrue(TUnitTemplates.ProgramEdits(cProgramText, 'Adresse', 'Adresse.pas', 'TAdresseFrame',
    TFormKind.Frame, mEdits));
  Assert.AreEqual(1, Integer(Length(mEdits)));
  Assert.AreEqual(','#10'  Adresse in ''Adresse.pas'' {AdresseFrame: TFrame}', mEdits[0].NewText);
  Assert.IsFalse(TUnitTemplates.ProgramEdits('program P;'#10'begin'#10'end.', 'A', 'A.pas', 'TA', TFormKind.Form,
    mEdits));
end;

procedure TUnitTemplatesTests.ProjectGetsReference;
const
  cProject = '<Project>'#10'    <ItemGroup>'#10'        <DelphiCompile Include="App.dpr"/>'#10 +
    '        <DCCReference Include="Haupt.pas">'#10'            <Form>HauptForm</Form>'#10 +
    '        </DCCReference>'#10'    </ItemGroup>'#10'</Project>';
var
  mEdit: TTextEdit;
  mText: string;
begin
  Assert.IsTrue(TUnitTemplates.ProjectEdit(cProject, 'Daten.pas', 'TDM', TFormKind.DataModule, True, mEdit));
  mText := TTestEdits.Apply(cProject, mEdit);
  Assert.IsTrue(Pos('        </DCCReference>'#10'        <DCCReference Include="Daten.pas">'#10 +
    '            <Form>DM</Form>'#10'            <FormType>dfm</FormType>'#10 +
    '            <DesignClass>TDataModule</DesignClass>'#10'        </DCCReference>'#10'    </ItemGroup>', mText) > 0,
    mText);
  Assert.IsTrue(TUnitTemplates.ProjectEdit(cProject, 'Werkzeug.pas', '', TFormKind.Form, False, mEdit));
  Assert.AreEqual(#10'        <DCCReference Include="Werkzeug.pas"/>', mEdit.NewText);
  Assert.IsFalse(TUnitTemplates.ProjectEdit('<Project/>', 'A.pas', 'TA', TFormKind.Form, True, mEdit));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitTemplatesTests);

end.
