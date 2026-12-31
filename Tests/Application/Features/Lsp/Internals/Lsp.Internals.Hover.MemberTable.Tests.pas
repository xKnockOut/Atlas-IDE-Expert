unit Lsp.Internals.Hover.MemberTable.Tests;

// Mitglieder von Records, Klassen und Interfaces für den Hover (#3076).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Lsp.Internals.Hover.MemberTable;

type
  [TestFixture]
  TMemberTableTests = class
  private
    FIndex: ISymbolIndex;
    function MembersOf(const ATypeName, ASiteFile, ASiteType: string): TMemberTable;
    function Names(const AMembers: TMemberTable): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RecordFieldsPropertiesAndOperators;
    [Test]
    procedure VisibilityDependsOnSite;
    [Test]
    procedure InheritedMembersWithDeclaringType;
    [Test]
    procedure InterfaceWithAncestor;
    [Test]
    procedure WritesJsonAndCollapsedMarkdown;
    [Test]
    procedure CutsAfterMaximum;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Tests.SymbolIndex;

const
  cBaseFile = 'C:\P\Basis.pas';
  cMainFile = 'C:\P\Haupt.pas';
  cBase =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  IBasis = interface'#10 +
    '    procedure Start;'#10 +
    '  end;'#10 +
    '  IMehr = interface(IBasis)'#10 +
    '    function Anzahl: Integer;'#10 +
    '    property Zahl: Integer read Anzahl;'#10 +
    '  end;'#10 +
    '  TBasis = class(TObject, IBasis)'#10 +
    '  private'#10 +
    '    FGeheim: Integer;'#10 +
    '  strict private'#10 +
    '    FStreng: Integer;'#10 +
    '  protected'#10 +
    '    FGeschuetzt: Integer;'#10 +
    '    procedure Intern; virtual;'#10 +
    '  public'#10 +
    '    constructor Create;'#10 +
    '    destructor Destroy; override;'#10 +
    '    procedure Start; virtual; abstract;'#10 +
    '    class function Neu: TBasis;'#10 +
    '    property Geschuetzt: Integer read FGeschuetzt write FGeschuetzt;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'constructor TBasis.Create; begin end;'#10 +
    'destructor TBasis.Destroy; begin end;'#10 +
    'procedure TBasis.Intern; begin end;'#10 +
    'class function TBasis.Neu: TBasis; begin Result := nil; end;'#10 +
    'end.';
  cMain =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  TPunkt = record'#10 +
    '    /// <summary>Waagrecht.</summary>'#10 +
    '    X: Integer;'#10 +
    '    Y: Integer;'#10 +
    '  private'#10 +
    '    FName: string;'#10 +
    '  public'#10 +
    '    case Art: Byte of'#10 +
    '      0: (A: Integer);'#10 +
    '      1: (B: Double);'#10 +
    '  end;'#10 +
    '  TVektor = record'#10 +
    '    FLaenge: Double;'#10 +
    '    property Laenge: Double read FLaenge;'#10 +
    '    class operator Add(const L, R: TVektor): TVektor;'#10 +
    '  end;'#10 +
    '  TKind = class(TBasis)'#10 +
    '  protected'#10 +
    '    procedure Intern; override;'#10 +
    '  public'#10 +
    '    procedure Lauf;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'class operator TVektor.Add(const L, R: TVektor): TVektor; begin end;'#10 +
    'procedure TKind.Intern; begin end;'#10 +
    'procedure TKind.Lauf; begin end;'#10 +
    'end.';

{ TMemberTableTests }

procedure TMemberTableTests.Setup;
begin
  FIndex := TTestIndex.Build([cBase, cBaseFile, cMain, cMainFile]);
end;

procedure TMemberTableTests.TearDown;
begin
  FIndex := nil;
end;

function TMemberTableTests.MembersOf(const ATypeName, ASiteFile, ASiteType: string): TMemberTable;
var
  mLocation: TSymbolLocation;
  mOwner: TUnitIndex;
begin
  for mLocation in FIndex.FindSymbols(ATypeName) do
  begin
    if (mLocation.Symbol.Container = '') and FIndex.FindFile(mLocation.FileName, mOwner) then
    begin
      Exit(TMemberTable.Collect(FIndex, mOwner, mLocation.Symbol, TMemberSite.Create(ASiteFile, ASiteType)));
    end;
  end;
  Assert.Fail(ATypeName);
  Result := Default(TMemberTable);
end;

function TMemberTableTests.Names(const AMembers: TMemberTable): string;
var
  mMember: TMemberRow;
begin
  Result := '';
  for mMember in AMembers.Members do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mMember.Name;
  end;
end;

procedure TMemberTableTests.RecordFieldsPropertiesAndOperators;
var
  mMembers: TMemberTable;
begin
  mMembers := MembersOf('TPunkt', cMainFile, '');
  Assert.AreEqual('record', mMembers.TypeKind);
  Assert.AreEqual('X,Y,FName,Art,A,B', Names(mMembers));
  Assert.AreEqual('Integer', mMembers.Members[0].TypeName);
  Assert.AreEqual('Waagrecht.', mMembers.Members[0].Summary);
  Assert.AreEqual('0', mMembers.Members[4].VariantBranch);
  Assert.AreEqual('1', mMembers.Members[5].VariantBranch);
  // private eines Records nur in der eigenen Unit.
  Assert.AreEqual('X,Y,Art,A,B', Names(MembersOf('TPunkt', cBaseFile, '')));
  mMembers := MembersOf('TVektor', cMainFile, '');
  Assert.AreEqual('FLaenge,Laenge,Add', Names(mMembers));
  Assert.AreEqual('read', mMembers.Members[1].Access);
  Assert.AreEqual<TMemberRowKind>(TMemberRowKind.Operator, mMembers.Members[2].Kind, 'class operator');
  Assert.IsTrue(mMembers.Members[2].IsClass);
end;

procedure TMemberTableTests.VisibilityDependsOnSite;
begin
  // Außerhalb der Unit und ohne Nachfahren: nur public.
  Assert.AreEqual('Create,Destroy,Start,Neu,Geschuetzt', Names(MembersOf('TBasis', cMainFile, '')));
  // In einem Nachfahren auch protected.
  Assert.AreEqual('FGeschuetzt,Intern,Create,Destroy,Start,Neu,Geschuetzt',
    Names(MembersOf('TBasis', cMainFile, 'TKind')));
  // In der eigenen Unit auch private, strict private nur im Typ selbst.
  Assert.AreEqual('FGeheim,FGeschuetzt,Intern,Create,Destroy,Start,Neu,Geschuetzt',
    Names(MembersOf('TBasis', cBaseFile, '')));
  Assert.AreEqual('FGeheim,FStreng,FGeschuetzt,Intern,Create,Destroy,Start,Neu,Geschuetzt',
    Names(MembersOf('TBasis', cBaseFile, 'TBasis')));
  // Verschachtelte Typen gehören zum Bereich der umgebenden: strict private von TBasis in TBasis.TInnen, protected
  // in einem Typ, der in einem Nachfahren verschachtelt ist.
  Assert.AreEqual('FGeheim,FStreng,FGeschuetzt,Intern,Create,Destroy,Start,Neu,Geschuetzt',
    Names(MembersOf('TBasis', cBaseFile, 'TBasis.TInnen')));
  Assert.AreEqual('FGeschuetzt,Intern,Create,Destroy,Start,Neu,Geschuetzt',
    Names(MembersOf('TBasis', cMainFile, 'TKind.TInnen')));
end;

procedure TMemberTableTests.InheritedMembersWithDeclaringType;
var
  mMembers: TMemberTable;
  mMember: TMemberRow;
begin
  // In einer Methode von TKind: auch das geschützte Feld des Vorfahren.
  mMembers := MembersOf('TKind', cMainFile, 'TKind');
  // Intern ist in TKind protected und verdeckt das geerbte.
  Assert.AreEqual('Intern,Lauf,FGeschuetzt,Create,Destroy,Start,Neu,Geschuetzt', Names(mMembers));
  Assert.AreEqual('TBasis', string.Join(',', mMembers.Ancestors));
  for mMember in mMembers.Members do
  begin
    if mMember.Name = 'Intern' then
    begin
      Assert.AreEqual('TKind', mMember.DeclaringType);
      Assert.AreEqual('override', string.Join(',', mMember.Directives));
    end
    else if mMember.Name = 'Destroy' then
    begin
      Assert.AreEqual<TMemberRowKind>(TMemberRowKind.Destructor_, mMember.Kind);
      Assert.AreEqual('TBasis', mMember.DeclaringType);
      Assert.AreEqual(cBaseFile, mMember.FileName);
    end;
  end;
  Assert.AreEqual('IBasis', string.Join(',', MembersOf('TBasis', cMainFile, '').Interfaces));
end;

procedure TMemberTableTests.InterfaceWithAncestor;
var
  mMembers: TMemberTable;
begin
  mMembers := MembersOf('IMehr', cMainFile, '');
  Assert.AreEqual('interface', mMembers.TypeKind);
  Assert.AreEqual('Anzahl,Zahl,Start', Names(mMembers));
  Assert.AreEqual('IBasis', string.Join(',', mMembers.Ancestors));
end;

procedure TMemberTableTests.WritesJsonAndCollapsedMarkdown;
var
  mMembers: TMemberTable;
  mJson: TJSONObject;
  mItem: TJSONValue;
  mLanguage: TTextLanguage;
  mText: string;
begin
  mMembers := MembersOf('TVektor', cMainFile, '');
  mJson := mMembers.ToJson('members');
  try
    Assert.AreEqual('TVektor', mJson.GetValue<string>('type'));
    Assert.AreEqual('record', mJson.GetValue<string>('kind'));
    Assert.AreEqual('members', mJson.GetValue<string>('view'));
    mItem := (mJson.GetValue('members') as TJSONArray).Items[1];
    Assert.AreEqual('Laenge', mItem.GetValue<string>('name'));
    Assert.AreEqual('property', mItem.GetValue<string>('kind'));
    Assert.AreEqual('public', mItem.GetValue<string>('visibility'));
    Assert.AreEqual('read', mItem.GetValue<string>('access'));
    Assert.AreEqual(cMainFile, mItem.GetValue<string>('file'));
    Assert.AreEqual(17, mItem.GetValue<Integer>('line'));
    mItem := (mJson.GetValue('members') as TJSONArray).Items[2];
    Assert.AreEqual('operator', mItem.GetValue<string>('kind'));
    Assert.IsTrue(mItem.GetValue<Boolean>('class'));
  finally
    mJson.Free;
  end;
  Assert.IsNull(Default(TMemberTable).ToJson('members'));
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := MembersOf('TKind', cMainFile, 'TKind').ToMarkdown;
    Assert.Contains(mText, '**Members**');
    Assert.Contains(mText, '- `FGeschuetzt: Integer` · from TBasis');
    Assert.Contains(mText, '- `Geschuetzt: Integer` read/write · from TBasis');
    Assert.Contains(mText, '- Methods (6): Intern, Lauf, Create, Destroy, Start, Neu');
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

procedure TMemberTableTests.CutsAfterMaximum;
var
  mText: string;
  mIndex: Integer;
  mOwner: TUnitIndex;
  mLocation: TSymbolLocation;
  mMembers: TMemberTable;
begin
  mText := 'unit Viele;'#10'interface'#10'type'#10'  TViele = record'#10;
  for mIndex := 1 to TMemberTable.cMaxMembers + 5 do
  begin
    mText := mText + '    F' + IntToStr(mIndex) + ': Integer;'#10;
  end;
  mText := mText + '  end;'#10'implementation'#10'end.';
  FIndex := TTestIndex.Build([mText, 'C:\P\Viele.pas']);
  for mLocation in FIndex.FindSymbols('TViele') do
  begin
    Assert.IsTrue(FIndex.FindFile(mLocation.FileName, mOwner));
    mMembers := TMemberTable.Collect(FIndex, mOwner, mLocation.Symbol, TMemberSite.Create('', ''));
    Assert.AreEqual(TMemberTable.cMaxMembers, Integer(Length(mMembers.Members)));
    Assert.AreEqual(5, mMembers.Omitted);
  end;
end;

end.
