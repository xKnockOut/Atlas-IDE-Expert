unit Atlas.IDE.Designer.Forms.Internals.PropertySearch.Tests;

// Tests für die formularweite Eigenschaftssuche ohne IDE (#524): Bedingungen
// lesen, Treffer über drei Formulare, geerbte Werte aus dem Vorfahrformular
// und die Vorfahrklasse aus dem Quelltext.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasPropertySearchTests = class
  public
    [Test]
    procedure ParsesConditions;
    [Test]
    procedure RejectsBrokenInput;
    [Test]
    procedure FindsTahomaInThreeForms;
    [Test]
    procedure ClassContainsAndSet;
    [Test]
    procedure InheritedValueIsMarked;
    [Test]
    procedure AncestorFromSource;
    [Test]
    procedure EmptyPartIsInvalid;
    [Test]
    procedure FindsEventsAndUnsetValues;
    [Test]
    procedure SearchesForHosting;
    [Test]
    procedure RemembersNewestFirst;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Internals.FormModel,
  Atlas.IDE.Designer.Forms.Contract.FormModel,
  Atlas.IDE.Designer.Forms.Internals.PropertySearch,
  Atlas.IDE.Designer.Forms.Contract.PropertySearch;

/// <summary>Prüfling als IAtlasPropertySearch.</summary>
function PropertySearchLogic: IAtlasPropertySearch;
begin
  Result := TAtlasPropertySearch.Create;
end;

/// <summary>Prüfling als IAtlasFormModel.</summary>
function FormModelLogic: IAtlasFormModel;
begin
  Result := TAtlasFormModel.Create;
end;

const
  cKunden =
    'object frmKunden: TfrmKunden'#13#10 +
    '  Caption = ''Kunden'''#13#10 +
    '  Font.Name = ''Tahoma'''#13#10 +
    '  object lblName: TLabel'#13#10 +
    '    Caption = ''Kundenname'''#13#10 +
    '    Font.Name = ''Tahoma'''#13#10 +
    '  end'#13#10 +
    '  object grdKunden: TDBGrid'#13#10 +
    '    Visible = False'#13#10 +
    '  end'#13#10 +
    'end';
  cAuftrag =
    'object frmAuftrag: TfrmAuftrag'#13#10 +
    '  object edtNr: TEdit'#13#10 +
    '    Font.Name = ''tahoma'''#13#10 +
    '    Hint = ''Auftrags'' + ''nummer'''#13#10 +
    '  end'#13#10 +
    'end';
  cLager =
    'object frmLager: TfrmLager'#13#10 +
    '  object btnOk: TButton'#13#10 +
    '    Font.Name = ''Segoe UI'''#13#10 +
    '  end'#13#10 +
    '  object pnlTahoma: TPanel'#13#10 +
    '    Font.Name = ''Tahoma'''#13#10 +
    '  end'#13#10 +
    'end';
  cBasis =
    'object frmBasis: TfrmBasis'#13#10 +
    '  Font.Name = ''Tahoma'''#13#10 +
    '  object btnHilfe: TButton'#13#10 +
    '    Font.Name = ''Tahoma'''#13#10 +
    '  end'#13#10 +
    '  object btnOk: TButton'#13#10 +
    '    Font.Name = ''Tahoma'''#13#10 +
    '  end'#13#10 +
    'end';
  cKind =
    'inherited frmKind: TfrmKind'#13#10 +
    '  inherited btnOk: TButton'#13#10 +
    '    Font.Name = ''Arial'''#13#10 +
    '  end'#13#10 +
    '  object edtNeu: TEdit'#13#10 +
    '    Font.Name = ''Tahoma'''#13#10 +
    '  end'#13#10 +
    'end';

function Chain(const ATexts: array of string): TArray<TArray<TAtlasFormObject>>;
var
  mText: string;
begin
  Result := nil;
  for mText in ATexts do
  begin
    Result := Result + [FormModelLogic.Parse(mText)];
  end;
end;

function Find(const AQuery: string; const ATexts: array of string): TArray<TAtlasPropertyHit>;
begin
  Result := PropertySearchLogic.Search(PropertySearchLogic.ParseQuery(AQuery), Chain(ATexts));
end;

{ TAtlasPropertySearchTests }

procedure TAtlasPropertySearchTests.ParsesConditions;
var
  mQuery: TAtlasPropertyQuery;
begin
  mQuery := PropertySearchLogic.ParseQuery('Font.Name = ''Tahoma'' und Visible <> True and Caption enthält ''und''');
  Assert.IsTrue(mQuery.Valid);
  Assert.AreEqual(3, Integer(Length(mQuery.Conditions)), '„und“ im String teilt nicht');
  Assert.AreEqual('Font.Name', mQuery.Conditions[0].Path);
  Assert.AreEqual('Tahoma', mQuery.Conditions[0].Value, 'ohne Hochkommas');
  Assert.AreEqual<TAtlasPropertyOp>(TAtlasPropertyOp.NotEquals, mQuery.Conditions[1].Op);
  Assert.AreEqual<TAtlasPropertyOp>(TAtlasPropertyOp.Contains, mQuery.Conditions[2].Op);
  Assert.AreEqual('und', mQuery.Conditions[2].Value);
  mQuery := PropertySearchLogic.ParseQuery('Klasse = TDBGrid und Hint nicht gesetzt und Tag gesetzt');
  Assert.AreEqual('', mQuery.Conditions[0].Path, 'Klasse');
  Assert.AreEqual<TAtlasPropertyOp>(TAtlasPropertyOp.NotSet, mQuery.Conditions[1].Op);
  Assert.AreEqual<TAtlasPropertyOp>(TAtlasPropertyOp.IsSet, mQuery.Conditions[2].Op);
  mQuery := PropertySearchLogic.ParseQuery('Class = TEdit and Hint is set and Caption contains ''x''');
  Assert.IsTrue(mQuery.Valid, 'englisch');
  Assert.AreEqual<TAtlasPropertyOp>(TAtlasPropertyOp.IsSet, mQuery.Conditions[1].Op);
end;

procedure TAtlasPropertySearchTests.RejectsBrokenInput;
begin
  Assert.IsFalse(PropertySearchLogic.ParseQuery('').Valid);
  Assert.AreEqual('Font Name = ''x''', PropertySearchLogic.ParseQuery('Font Name = ''x''').Invalid, 'kein Pfad');
  Assert.AreEqual('Caption =', PropertySearchLogic.ParseQuery('Visible = False und Caption =').Invalid, 'ohne Wert');
  Assert.IsFalse(PropertySearchLogic.ParseQuery('Visible False').Valid);
end;

procedure TAtlasPropertySearchTests.FindsTahomaInThreeForms;
var
  mHits: TArray<TAtlasPropertyHit>;
  mCount: Integer;
  mText: string;
begin
  mCount := 0;
  for mText in TArray<string>.Create(cKunden, cAuftrag, cLager) do
  begin
    mHits := Find('Font.Name = ''Tahoma''', [mText]);
    Inc(mCount, Length(mHits));
  end;
  Assert.AreEqual(4, mCount, 'Formular und Label, Edit (klein geschrieben), Panel; nicht der Button');
  mHits := Find('Font.Name = ''Tahoma''', [cKunden]);
  Assert.AreEqual('frmKunden', mHits[0].Component);
  Assert.AreEqual('TfrmKunden', mHits[0].TypeName);
  Assert.AreEqual('Font.Name = ''Tahoma''', mHits[0].Found);
  Assert.IsFalse(mHits[0].FromAncestor);
end;

procedure TAtlasPropertySearchTests.ClassContainsAndSet;
var
  mHits: TArray<TAtlasPropertyHit>;
begin
  mHits := Find('Klasse = TDBGrid und Visible = False', [cKunden]);
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual('grdKunden', mHits[0].Component);
  Assert.AreEqual('Visible = False', mHits[0].Found, 'Klasse zählt nicht als Wert');
  mHits := Find('Caption enthält ''kunde''', [cKunden]);
  Assert.AreEqual(2, Integer(Length(mHits)), 'Formular und Label');
  mHits := Find('Hint enthält ''nummer''', [cAuftrag]);
  Assert.AreEqual('edtNr', mHits[0].Component, 'verketteter String');
  mHits := Find('Klasse = TButton und Font.Name nicht gesetzt', [cLager]);
  Assert.AreEqual(0, Integer(Length(mHits)));
  mHits := Find('Font.Name <> ''Tahoma''', [cLager]);
  Assert.AreEqual('btnOk', mHits[0].Component, 'gesetzt und anders');
end;

procedure TAtlasPropertySearchTests.InheritedValueIsMarked;
var
  mHits: TArray<TAtlasPropertyHit>;
  mHit: TAtlasPropertyHit;
  mNames: string;
begin
  mHits := Find('Font.Name = ''Tahoma''', [cKind, cBasis]);
  mNames := '';
  for mHit in mHits do
  begin
    mNames := mNames + mHit.Component + ':' + BoolToStr(mHit.FromAncestor, True) + ' ';
  end;
  Assert.AreEqual('frmKind:True btnHilfe:True edtNeu:False ', mNames,
    'btnOk ist im Kind überschrieben; Formular und btnHilfe erben');
  mHits := Find('Font.Name = ''Arial''', [cKind, cBasis]);
  Assert.AreEqual('btnOk', mHits[0].Component);
  Assert.IsFalse(mHits[0].FromAncestor, 'im Kind gesetzt');
end;

procedure TAtlasPropertySearchTests.AncestorFromSource;
const
  cUnit =
    'type'#13#10 +
    '  TfrmKindHilfe = class(TForm)'#13#10 +
    '  end;'#13#10 +
    '  TfrmKind = class (Basis.TfrmBasis)'#13#10 +
    '    btnOk: TButton;'#13#10 +
    '  end;';
begin
  Assert.AreEqual('Basis.TfrmBasis', PropertySearchLogic.AncestorOf(cUnit, 'TfrmKind'));
  Assert.AreEqual('TForm', PropertySearchLogic.AncestorOf(cUnit, 'tfrmkindhilfe'));
  Assert.AreEqual('', PropertySearchLogic.AncestorOf(cUnit, 'TfrmFehlt'));
end;

procedure TAtlasPropertySearchTests.EmptyPartIsInvalid;
var
  mQuery: TAtlasPropertyQuery;
begin
  mQuery := PropertySearchLogic.ParseQuery('Visible = False und  und Hint gesetzt');
  Assert.IsFalse(mQuery.Valid);
  Assert.AreEqual(' ', mQuery.Invalid, 'leerer Teil zwischen zwei „und“');
  Assert.AreEqual(0, Integer(Length(mQuery.Conditions)));
end;

procedure TAtlasPropertySearchTests.FindsEventsAndUnsetValues;
const
  cDialog =
    'object frmDialog: TfrmDialog'#13#10 +
    '  object btnOk: TButton'#13#10 +
    '    OnClick = btnOkClick'#13#10 +
    '  end'#13#10 +
    '  object btnAbbrechen: TButton'#13#10 +
    '    Hint = ''Abbruch'''#13#10 +
    '  end'#13#10 +
    'end';
var
  mHits: TArray<TAtlasPropertyHit>;
begin
  mHits := Find('OnClick = btnOkClick', [cDialog]);
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual('btnOk', mHits[0].Component);
  Assert.AreEqual('TButton', mHits[0].TypeName);
  mHits := Find('Klasse = TButton und Hint nicht gesetzt', [cDialog]);
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual('btnOk', mHits[0].Component);
end;

procedure TAtlasPropertySearchTests.SearchesForHosting;
var
  mSearch: IAtlasPropertySearch;
  mHits: TArray<TAtlasPropertyHit>;
begin
  mSearch := TAtlasPropertySearch.Create;
  Assert.AreEqual('Caption =', mSearch.ParseQuery('Visible = False und Caption =').Invalid);
  mHits := mSearch.Search(mSearch.ParseQuery('Font.Name = ''Arial'''), Chain([cKind, cBasis]));
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual('btnOk', mHits[0].Component);
  Assert.AreEqual('TForm', mSearch.AncestorOf('type'#13#10'  TfrmHilfe = class(TForm)'#13#10'  end;', 'TfrmHilfe'));
  Assert.AreEqual('', mSearch.AncestorOf('', 'TfrmHilfe'));
end;

procedure TAtlasPropertySearchTests.RemembersNewestFirst;
begin
  Assert.AreEqual('b|a|c', string.Join('|', PropertySearchLogic.Remember('b', TArray<string>.Create('a', 'B', 'c'),
    5)));
  Assert.AreEqual('d|a', string.Join('|', PropertySearchLogic.Remember('d', TArray<string>.Create('a', 'b', 'c'), 2)),
    'höchstens zwei');
  Assert.AreEqual('x', string.Join('|', PropertySearchLogic.Remember('x', nil, 5)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPropertySearchTests);

end.
