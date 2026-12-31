unit Atlas.Common.Semantics.InheritedMembers.Tests;

// Tests der geerbten Mitglieder (Atlas.Common.Semantics.InheritedMembers, #2581) und der Antwort von
// atlas.server.inheritedMembers (Lsp.Adapters.InheritedMembers): Kette über mehrere Stufen, Sichtbarkeit (strict
// private, private aus anderer Datei), override über mehrere Stufen, Überladungen, abstrakt offen, generische Vorfahren,
// Vorfahr-Interfaces und eine abgebrochene Kette.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TInheritedMembersTests = class
  public
    [Test]
    procedure ChainNearestFirst;
    [Test]
    procedure VisibilityFromDescendant;
    [Test]
    procedure OverriddenOverSeveralLevels;
    [Test]
    procedure OverloadNeedsMatchingParameters;
    [Test]
    procedure AbstractStaysOpen;
    [Test]
    procedure GenericAncestor;
    [Test]
    procedure InterfaceAncestor;
    [Test]
    procedure MissingAncestor;
    [Test]
    procedure CommandJson;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.InheritedMembers,
  Lsp.Adapters.InheritedMembers,
  Atlas.Tests.SymbolIndex;

const
  cBasis = 'unit Basis;'#10'interface'#10'type'#10'  TBasis = class'#10'  strict private'#10 +
    '    FGeheim: Integer;'#10'  private'#10'    FPrivat: Integer;'#10'  protected'#10 +
    '    procedure Speichern; virtual; abstract;'#10'    procedure Laden; virtual; abstract;'#10 +
    '    procedure Zeichnen; overload; virtual;'#10'    procedure Zeichnen(A: Integer); overload; virtual;'#10 +
    '  public'#10'    property Wert: Integer read FPrivat;'#10'  end;'#10 +
    '  TMitte = class(TBasis)'#10'  protected'#10'    procedure Laden; override;'#10'  end;'#10 +
    '  TListe<T> = class'#10'  public'#10'    procedure Add(const A: T); virtual;'#10'  end;'#10 +
    '  IBasis = interface'#10'    procedure Melden;'#10'  end;'#10 +
    'implementation'#10'procedure TBasis.Zeichnen;'#10'begin'#10'end;'#10 +
    'procedure TBasis.Zeichnen(A: Integer);'#10'begin'#10'end;'#10'procedure TMitte.Laden;'#10'begin'#10'end;'#10 +
    'procedure TListe<T>.Add(const A: T);'#10'begin'#10'end;'#10'end.';
  cKind = 'unit Kind;'#10'interface'#10'uses Basis;'#10'type'#10'  TKind = class(TMitte)'#10'  protected'#10 +
    '    procedure Zeichnen; override;'#10'  end;'#10'  TZahlen = class(TListe<Integer>)'#10'  end;'#10 +
    '  IKind = interface(IBasis)'#10'    procedure Fragen;'#10'  end;'#10 +
    '  TFremd = class(TUnbekannt)'#10'  end;'#10'implementation'#10'procedure TKind.Zeichnen;'#10'begin'#10 +
    'end;'#10'end.';

function CollectOf(const ATypeName: string): TInheritedTypeMembers;
var
  mIndex: ISymbolIndex;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
begin
  mIndex := TTestIndex.Build([cBasis, 'Basis.pas']);
  mTree := TSyntaxTreeCache.Parse(cKind);
  mResolver := TNameResolver.Create(mIndex);
  try
    Result := TInheritedMembers.Collect(mResolver, TIndexExtractor.Extract(mTree, 'Kind.pas'), ATypeName);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

/// <summary>Mitglieder eines Vorfahren als "Name" bzw. "Name(A)" mit Markierungen: ! abstrakt, ~ überschrieben.
/// </summary>
function MembersText(const AAncestor: TInheritedAncestor): string;
var
  mMember: TInheritedMember;
  mText: string;
begin
  Result := '';
  for mMember in AAncestor.Members do
  begin
    mText := mMember.Name;
    if Pos('(', mMember.Signature) > 0 then
    begin
      mText := mText + '(A)';
    end;
    if mMember.IsAbstract then
    begin
      mText := mText + '!';
    end;
    if mMember.Overridden then
    begin
      mText := mText + '~';
    end;
    Result := Result + mText + ' ';
  end;
  Result := Trim(Result);
end;

{ TInheritedMembersTests }

procedure TInheritedMembersTests.ChainNearestFirst;
var
  mMembers: TInheritedTypeMembers;
begin
  mMembers := CollectOf('TKind');
  Assert.IsTrue(mMembers.Found);
  Assert.AreEqual(2, Integer(Length(mMembers.Ancestors)));
  Assert.AreEqual('TMitte', mMembers.Ancestors[0].Name);
  Assert.AreEqual(1, mMembers.Ancestors[0].Depth);
  Assert.AreEqual('TBasis', mMembers.Ancestors[1].Name);
  Assert.AreEqual(2, mMembers.Ancestors[1].Depth);
  Assert.AreEqual('Basis', mMembers.Ancestors[1].UnitName);
  Assert.AreEqual('', mMembers.Missing);
end;

procedure TInheritedMembersTests.VisibilityFromDescendant;
var
  mText: string;
begin
  mText := MembersText(CollectOf('TKind').Ancestors[1]);
  // strict private nie, private nur aus derselben Datei: weder FGeheim noch FPrivat.
  Assert.IsFalse(mText.Contains('FGeheim'), mText);
  Assert.IsFalse(mText.Contains('FPrivat'), mText);
  Assert.IsTrue(mText.Contains('Wert'), mText);
end;

procedure TInheritedMembersTests.OverriddenOverSeveralLevels;
var
  mMembers: TInheritedTypeMembers;
begin
  mMembers := CollectOf('TKind');
  // Laden überschreibt TMitte; für TKind ist TMitte.Laden selbst nicht überschrieben.
  Assert.AreEqual('Laden', MembersText(mMembers.Ancestors[0]));
  Assert.IsTrue(MembersText(mMembers.Ancestors[1]).Contains('Laden!~'), MembersText(mMembers.Ancestors[1]));
end;

procedure TInheritedMembersTests.OverloadNeedsMatchingParameters;
var
  mText: string;
begin
  mText := MembersText(CollectOf('TKind').Ancestors[1]);
  Assert.IsTrue(mText.Contains('Zeichnen~'), mText);
  Assert.IsTrue(mText.Contains('Zeichnen(A) '), mText);
end;

procedure TInheritedMembersTests.AbstractStaysOpen;
var
  mText: string;
begin
  mText := MembersText(CollectOf('TKind').Ancestors[1]);
  Assert.AreEqual('Speichern! Laden!~ Zeichnen~ Zeichnen(A) Wert', mText);
end;

procedure TInheritedMembersTests.GenericAncestor;
var
  mMembers: TInheritedTypeMembers;
begin
  mMembers := CollectOf('TZahlen');
  Assert.AreEqual(1, Integer(Length(mMembers.Ancestors)));
  Assert.AreEqual('Add(A)', MembersText(mMembers.Ancestors[0]));
end;

procedure TInheritedMembersTests.InterfaceAncestor;
var
  mMembers: TInheritedTypeMembers;
begin
  mMembers := CollectOf('IKind');
  Assert.AreEqual(1, Integer(Length(mMembers.Ancestors)));
  Assert.AreEqual('IBasis', mMembers.Ancestors[0].Name);
  Assert.AreEqual('Melden', MembersText(mMembers.Ancestors[0]));
end;

procedure TInheritedMembersTests.MissingAncestor;
var
  mMembers: TInheritedTypeMembers;
begin
  mMembers := CollectOf('TFremd');
  Assert.IsTrue(mMembers.Found);
  Assert.AreEqual(0, Integer(Length(mMembers.Ancestors)));
  Assert.AreEqual('TUnbekannt', mMembers.Missing);
end;

procedure TInheritedMembersTests.CommandJson;
var
  mJson: TJSONObject;
  mAncestor, mMember: TJSONObject;
begin
  mJson := TLspInheritedMembers.ToJson(CollectOf('TKind'));
  try
    Assert.IsTrue(mJson.GetValue<Boolean>('found'));
    Assert.AreEqual('', mJson.GetValue<string>('missing'));
    mAncestor := mJson.GetValue<TJSONArray>('ancestors').Items[1] as TJSONObject;
    Assert.AreEqual('TBasis', mAncestor.GetValue<string>('name'));
    Assert.AreEqual(2, mAncestor.GetValue<Integer>('depth'));
    Assert.IsFalse(mAncestor.GetValue<Boolean>('library'));
    mMember := mAncestor.GetValue<TJSONArray>('members').Items[0] as TJSONObject;
    Assert.AreEqual('Speichern', mMember.GetValue<string>('name'));
    Assert.AreEqual('method', mMember.GetValue<string>('kind'));
    Assert.AreEqual('protected', mMember.GetValue<string>('visibility'));
    Assert.AreEqual(9, mMember.GetValue<Integer>('line'));
    Assert.IsTrue(mMember.GetValue<Boolean>('abstract'));
    Assert.IsFalse(mMember.GetValue<Boolean>('overridden'));
  finally
    mJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TInheritedMembersTests);

end.
