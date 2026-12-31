unit Lsp.Internals.SignatureValues.Tests;

interface

uses
  DUnitX.TestFramework,
  Lsp.Adapters.SignatureHelp;

type
  /// <summary>Erlaubte Werte des aktiven Parameters im Parameter-Hint (#2584).</summary>
  [TestFixture]
  TLspSignatureValuesTests = class
  public
    [Test]
    procedure EnumerationInDeclarationOrder;
    [Test]
    procedure SetShowsElementValues;
    [Test]
    procedure ScopedEnumsAreQualified;
    [Test]
    procedure BooleanAndDefaultValue;
    [Test]
    procedure OtherTypesHaveNoValues;
    [Test]
    procedure WritesValuesInData;
    [Test]
    procedure CutsLongEnumerations;
    [Test]
    [Category('Benchmark')]
    procedure ValuesStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  System.Diagnostics,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Internals.SignatureValues,
  Lsp.Internals.SignatureHelp,
  Atlas.Tests.SourceText;

const
  cFile = 'C:\P\Werte.pas';
  cUnit =
    'unit Werte;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKind = (acCommand, acSetting, acWindow);'#10 +
    '  TKinds = set of TKind;'#10 +
    '{$SCOPEDENUMS ON}'#10 +
    '  TArt = (Klein, Gross);'#10 +
    '{$SCOPEDENUMS OFF}'#10 +
    'procedure Provide(AOwner: TObject; AKind: TKind; ACount: Integer);'#10 +
    'procedure Many(AKinds: TKinds);'#10 +
    'procedure Sized(AArt: TArt);'#10 +
    'procedure Show(AVisible: Boolean = True);'#10 +
    'procedure Lauf;'#10 +
    'implementation'#10 +
    'procedure Provide(AOwner: TObject; AKind: TKind; ACount: Integer); begin end;'#10 +
    'procedure Many(AKinds: TKinds); begin end;'#10 +
    'procedure Sized(AArt: TArt); begin end;'#10 +
    'procedure Show(AVisible: Boolean = True); begin end;'#10 +
    'procedure Lauf;'#10 +
    'begin'#10 +
    '  Provide(nil, acSetting, 3);'#10 +
    '  Many([]);'#10 +
    '  Sized(TArt.Klein);'#10 +
    '  Show(False);'#10 +
    'end;'#10 +
    'end.';

function HelpAfter(const AText, AMarker: string): TSignatureHelp;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(AText, cFile, nil));
  mResolver := TNameResolver.Create(mIndex);
  try
    mTree := TSyntaxTreeCache.Parse(AText);
    try
      Result := TSignatureHelps.HelpAt(TSignatureHelpRequest.Create(mResolver, mIndex, mTree, AText, cFile, nil),
        TTestSource.PositionAfter(AText, AMarker));
    finally
      mTree.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

function ValuesAfter(const AMarker: string): TSignatureValues;
var
  mHelp: TSignatureHelp;
begin
  mHelp := HelpAfter(cUnit, AMarker);
  Assert.IsTrue(mHelp.Found, AMarker);
  Result := mHelp.Signatures[mHelp.ActiveSignature].Values;
end;

{ TLspSignatureValuesTests }

procedure TLspSignatureValuesTests.EnumerationInDeclarationOrder;
var
  mValues: TSignatureValues;
begin
  mValues := ValuesAfter('Provide(nil, ');
  Assert.AreEqual('acCommand,acSetting,acWindow', string.Join(',', mValues.Values));
  Assert.IsFalse(mValues.IsSet);
  Assert.IsFalse(mValues.Scoped);
  Assert.AreEqual('', mValues.DefaultValue);
end;

procedure TLspSignatureValuesTests.SetShowsElementValues;
var
  mValues: TSignatureValues;
begin
  mValues := ValuesAfter('Many([');
  Assert.IsTrue(mValues.IsSet);
  Assert.AreEqual('acCommand,acSetting,acWindow', string.Join(',', mValues.Values));
end;

procedure TLspSignatureValuesTests.ScopedEnumsAreQualified;
var
  mValues: TSignatureValues;
begin
  mValues := ValuesAfter('Sized(');
  Assert.IsTrue(mValues.Scoped);
  Assert.AreEqual('TArt.Klein,TArt.Gross', string.Join(',', mValues.Values));
end;

procedure TLspSignatureValuesTests.BooleanAndDefaultValue;
var
  mValues: TSignatureValues;
begin
  mValues := ValuesAfter('Show(');
  Assert.AreEqual('False,True', string.Join(',', mValues.Values));
  Assert.AreEqual('True', mValues.DefaultValue);
end;

procedure TLspSignatureValuesTests.OtherTypesHaveNoValues;
begin
  Assert.IsFalse(ValuesAfter('Provide(').Found, 'TObject');
  Assert.IsFalse(ValuesAfter('Provide(nil, acSetting, ').Found, 'Integer');
end;

procedure TLspSignatureValuesTests.WritesValuesInData;
var
  mJson: TJSONValue;
  mValues: TJSONObject;
begin
  mJson := TSignatureHelps.ToJson(HelpAfter(cUnit, 'Show('));
  try
    mValues := (mJson as TJSONObject).GetValue<TJSONArray>('signatures').Items[0].GetValue<TJSONObject>(
      'data.values');
    Assert.AreEqual('Boolean', mValues.GetValue<string>('type'));
    Assert.AreEqual(2, Integer(mValues.GetValue<TJSONArray>('values').Count));
    Assert.AreEqual('True', mValues.GetValue<string>('defaultValue'));
  finally
    mJson.Free;
  end;
  mJson := TSignatureHelps.ToJson(HelpAfter(cUnit, 'Provide('));
  try
    Assert.IsNull((mJson as TJSONObject).GetValue<TJSONArray>('signatures').Items[0].FindValue('data.values'));
  finally
    mJson.Free;
  end;
end;

/// <summary>Unit mit einer Aufzählung aus ACount Werten und einem Aufruf.</summary>
function LongUnit(ACount: Integer): string;
var
  mIndex: Integer;
  mValues: string;
begin
  mValues := 'v0';
  for mIndex := 1 to ACount - 1 do
  begin
    mValues := mValues + ', v' + IntToStr(mIndex);
  end;
  Result := 'unit Werte;'#10'interface'#10'type'#10'  TViele = (' + mValues + ');'#10 +
    'procedure Nimm(A: TViele);'#10'implementation'#10'procedure Nimm(A: TViele); begin end;'#10 +
    'procedure Lauf;'#10'begin'#10'  Nimm(v1);'#10'end;'#10'end.';
end;

procedure TLspSignatureValuesTests.CutsLongEnumerations;
var
  mHelp: TSignatureHelp;
begin
  mHelp := HelpAfter(LongUnit(TSignatureValues.cMaxValues + 6), 'Nimm(');
  Assert.AreEqual(TSignatureValues.cMaxValues, Integer(Length(mHelp.Signatures[0].Values.Values)));
  Assert.AreEqual(6, mHelp.Signatures[0].Values.More);
end;

procedure TLspSignatureValuesTests.ValuesStayFast;
var
  mWatch: TStopwatch;
  mRound: Integer;
begin
  // Zehn Parameter-Hints mit Werteauflösung bleiben deutlich unter einer Sekunde.
  mWatch := TStopwatch.StartNew;
  for mRound := 1 to 10 do
  begin
    Assert.IsTrue(HelpAfter(cUnit, 'Provide(nil, ').Signatures[0].Values.Found);
  end;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 1000, IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

end.
