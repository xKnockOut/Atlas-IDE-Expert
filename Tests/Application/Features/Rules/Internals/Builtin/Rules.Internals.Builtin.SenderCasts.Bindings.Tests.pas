unit Rules.Internals.Builtin.SenderCasts.Bindings.Tests;

// Tests der Bindungen von Handlern an Komponenten (#3401): aus der Formulardatei (Klasse genau), aus Zuweisungen im
// Code (Feldtyp, Klasse der Formulardatei), aus geerbten Formularen (der nähere Vorfahr gewinnt) und der Umgang mit
// Komponenten, die die Unit nicht kennt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSenderBindingsTests = class
  public
    [Test]
    procedure FormBindingsCarryTheExactClass;
    [Test]
    procedure CodeBindingUsesTheFieldTypeAndIsNotExact;
    [Test]
    procedure CodeBindingOfAFormComponentIsExact;
    [Test]
    procedure SelfPrefixAndForeignObjects;
    [Test]
    procedure NearerFormWinsOverTheAncestor;
    [Test]
    procedure WithoutFormAndAssignmentsThereAreNone;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Ancestry,
  Rules.Contract,
  Rules.Internals.Trees,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Builtin.SenderCasts.Bindings;

const
  cUnitHead = 'unit Kunde;'#10'interface'#10'uses'#10'  Vcl.Forms, Vcl.StdCtrls, Vcl.Menus;'#10'type'#10 +
    '  TfrmKunde = class(TForm)'#10'    btnSpeichern: TButton;'#10'    mnuSpeichern: TMenuItem;'#10 +
    '    procedure SpeichernClick(Sender: TObject);'#10'    procedure FormCreate(Sender: TObject);'#10'  end;'#10 +
    'implementation'#10;
  cNoCode = cUnitHead + 'procedure TfrmKunde.FormCreate(Sender: TObject);'#10'begin'#10'end;'#10'end.';
  cKundeDfm = 'object frmKunde: TfrmKunde'#10'  object btnSpeichern: TButton'#10'    OnClick = SpeichernClick'#10 +
    '  end'#10'  object mnuSpeichern: TMenuItem'#10'    OnClick = SpeichernClick'#10'  end'#10'end'#10;

/// <summary>Bindungen als "Handler:Komponente:Klasse:exakt" je Eintrag, getrennt mit " | ".</summary>
function BindingsOf(const ASource, AFormText: string; const ANames, ATexts: TArray<string>): string;
var
  mTree: TSyntaxTree;
  mContext: TRuleContext;
  mAncestry: TAncestry;
  mBinding: TSenderBinding;
begin
  Result := '';
  mTree := TSyntaxTreeCache.Parse(ASource, nil);
  mContext := TRuleAssert.EmptyContext;
  mContext.Text := ASource;
  mContext.Tree := mTree;
  mContext.FormText := AFormText;
  if Length(ANames) > 0 then
  begin
    mContext.ReadFile := TRuleAssert.FileReader(ANames, ATexts);
  end;
  mAncestry := TAncestry.Create(nil, TIndexExtractor.Extract(mTree, ''));
  try
    for mBinding in TSenderBindings.Collect(mContext, mAncestry, TIndexExtractor.Extract(mTree, '')) do
    begin
      Result := Result + IfThen(Result = '', '', ' | ') + mBinding.Handler + ':' + mBinding.Component + ':' +
        mBinding.ComponentClass + ':' + BoolToStr(mBinding.Exact, True);
    end;
  finally
    mAncestry.Free;
    mTree.Free;
    mContext.ReadFile := nil;
  end;
end;

{ TSenderBindingsTests }

procedure TSenderBindingsTests.FormBindingsCarryTheExactClass;
begin
  Assert.AreEqual('SpeichernClick:btnSpeichern:TButton:True | SpeichernClick:mnuSpeichern:TMenuItem:True',
    BindingsOf(cNoCode, cKundeDfm, nil, nil));
end;

procedure TSenderBindingsTests.CodeBindingUsesTheFieldTypeAndIsNotExact;
begin
  Assert.AreEqual('SpeichernClick:mnuSpeichern:TMenuItem:False', BindingsOf(cUnitHead +
    'procedure TfrmKunde.FormCreate(Sender: TObject);'#10'begin'#10'  mnuSpeichern.OnClick := SpeichernClick;'#10 +
    'end;'#10'end.', '', nil, nil));
end;

procedure TSenderBindingsTests.CodeBindingOfAFormComponentIsExact;
begin
  Assert.AreEqual('SpeichernClick:btnSpeichern:TButton:True | SpeichernClick:mnuSpeichern:TMenuItem:True | ' +
    'Anders:btnSpeichern:TButton:True', BindingsOf(cUnitHead + 'procedure TfrmKunde.FormCreate(Sender: TObject);'#10 +
    'begin'#10'  btnSpeichern.OnEnter := Anders;'#10'end;'#10'end.', cKundeDfm, nil, nil));
end;

procedure TSenderBindingsTests.SelfPrefixAndForeignObjects;
begin
  // Self.Komponente zählt wie die Komponente, Komponenten anderer Objekte haben keine bekannte Klasse.
  Assert.AreEqual('A:Self.btnSpeichern:TButton:False | B:Form2.btnSpeichern::False', BindingsOf(cUnitHead +
    'procedure TfrmKunde.FormCreate(Sender: TObject);'#10'begin'#10'  Self.btnSpeichern.OnClick := A;'#10 +
    '  Form2.btnSpeichern.OnClick := B;'#10'end;'#10'end.', '', nil, nil));
end;

procedure TSenderBindingsTests.NearerFormWinsOverTheAncestor;
const
  cBaseDfm = 'object frmKunde: TfrmKunde'#10'  object btnSpeichern: TButton'#10'    OnClick = SpeichernClick'#10 +
    '  end'#10'  object chkAlt: TCheckBox'#10'    OnClick = AltClick'#10'  end'#10'end'#10;
  cNewDfm = 'inherited frmKundeNeu: TfrmKundeNeu'#10'  inherited btnSpeichern: TButton'#10'    OnClick = NeuClick'#10 +
    '  end'#10'end'#10;
  cNewPas = 'unit KundeNeu;'#10'interface'#10'uses'#10'  Kunde;'#10'type'#10'  TfrmKundeNeu = class(TfrmKunde)'#10 +
    '  end;'#10'implementation'#10'end.';
begin
  // btnSpeichern ist im nahen Formular an NeuClick gebunden und nicht mehr an SpeichernClick; chkAlt kommt vom
  // Vorfahren. Die Methoden gehören der Klasse des geprüften Formulars.
  Assert.AreEqual('NeuClick:btnSpeichern:TButton:True | AltClick:chkAlt:TCheckBox:True',
    BindingsOf(cNewPas, cNewDfm, TArray<string>.Create('Kunde.dfm', 'Kunde.pas'), TArray<string>.Create(cBaseDfm,
    'unit Kunde;'#10'interface'#10'uses Vcl.Forms;'#10'type'#10'  TfrmKunde = class(TForm)'#10'  end;'#10 +
    'implementation'#10'end.')));
end;

procedure TSenderBindingsTests.WithoutFormAndAssignmentsThereAreNone;
begin
  Assert.AreEqual('', BindingsOf(cNoCode, '', nil, nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TSenderBindingsTests);

end.
