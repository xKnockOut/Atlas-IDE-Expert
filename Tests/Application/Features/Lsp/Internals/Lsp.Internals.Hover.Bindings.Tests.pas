unit Lsp.Internals.Hover.Bindings.Tests;

interface

uses
  DUnitX.TestFramework,
  Lsp.Adapters.Hover;

type
  /// <summary>Eingesetzte Typargumente im Hover über Mitgliedern generischer Typen (#2566).</summary>
  [TestFixture]
  TLspHoverBindingsTests = class
  public
    [Test]
    procedure FieldBindsTypeArgument;
    [Test]
    procedure LocalVariableBindsTypeArgument;
    [Test]
    procedure InlineVariableBindsTypeArgument;
    [Test]
    procedure InheritedMemberBindsOverAncestor;
    [Test]
    procedure NestedGenericsAreSubstitutedCompletely;
    [Test]
    procedure WithoutBindingHoverStaysAsBefore;
    [Test]
    procedure WritesBindingsForTooltip;
    [Test]
    procedure WritesBindingLineInPlainText;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Tests.SourceText;

const
  cFile = 'C:\P\Listen.pas';
  cUnit =
    'unit Listen;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFinding = class'#10 +
    '  end;'#10 +
    '  TList<T> = class'#10 +
    '    constructor Create;'#10 +
    '    function Add(const Value: T): Integer;'#10 +
    '  end;'#10 +
    '  TObjectList<T: class> = class(TList<T>)'#10 +
    '  end;'#10 +
    '  TDictionary<K, V> = class'#10 +
    '    function TryGetValue(const Key: K; out Value: V): Boolean;'#10 +
    '  end;'#10 +
    '  THaupt = class'#10 +
    '    FFindings: TObjectList<TFinding>;'#10 +
    '    FMap: TDictionary<string, TList<TFinding>>;'#10 +
    '    procedure Lauf;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'constructor TList<T>.Create;'#10 +
    'begin'#10 +
    'end;'#10 +
    'function TList<T>.Add(const Value: T): Integer;'#10 +
    'begin'#10 +
    '  Result := 0;'#10 +
    'end;'#10 +
    'function TDictionary<K, V>.TryGetValue(const Key: K; out Value: V): Boolean;'#10 +
    'begin'#10 +
    '  Result := False;'#10 +
    'end;'#10 +
    'procedure THaupt.Lauf;'#10 +
    'var'#10 +
    '  mLocal: TList<TFinding>;'#10 +
    '  mList: TList<TFinding>;'#10 +
    'begin'#10 +
    '  FFindings.Add(nil);'#10 +
    '  FMap.TryGetValue(''k'', mList);'#10 +
    '  mLocal.Add(nil);'#10 +
    '  var mNames := TList<string>.Create;'#10 +
    '  mNames.Add(''x'');'#10 +
    '  Lauf;'#10 +
    'end;'#10 +
    'end.';

function InfoAt(const AMarker: string): THoverInfo;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
  mResolver := TNameResolver.Create(mIndex);
  try
    mTree := TSyntaxTreeCache.Parse(cUnit);
    try
      Result := TLspHover.InfoAt(THoverSource.Create(mResolver, mIndex, nil), mTree, cUnit, cFile,
        TTestSource.PositionOf(cUnit, AMarker, 1));
    finally
      mTree.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

{ TLspHoverBindingsTests }

procedure TLspHoverBindingsTests.FieldBindsTypeArgument;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Add(nil);');
  Assert.AreEqual('function Add(const Value: TFinding): Integer;', mInfo.Declaration);
  Assert.AreEqual('function Add(const Value: T): Integer;', mInfo.Bindings.Generic);
  Assert.AreEqual(1, Integer(Length(mInfo.Bindings.Items)));
  Assert.AreEqual('T', mInfo.Bindings.Items[0].Name);
  Assert.AreEqual('TFinding', mInfo.Bindings.Items[0].TypeText);
  Assert.AreEqual('FFindings: TObjectList<TFinding>', mInfo.Bindings.Origin);
end;

procedure TLspHoverBindingsTests.LocalVariableBindsTypeArgument;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Add(nil);'#10'  var');
  Assert.AreEqual('function Add(const Value: TFinding): Integer;', mInfo.Declaration);
  Assert.AreEqual('mLocal: TList<TFinding>', mInfo.Bindings.Origin);
end;

procedure TLspHoverBindingsTests.InlineVariableBindsTypeArgument;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Add(''x'');');
  Assert.AreEqual('function Add(const Value: string): Integer;', mInfo.Declaration);
  Assert.AreEqual(1, Integer(Length(mInfo.Bindings.Items)));
  Assert.AreEqual('T', mInfo.Bindings.Items[0].Name);
  Assert.AreEqual('string', mInfo.Bindings.Items[0].TypeText);
end;

procedure TLspHoverBindingsTests.InheritedMemberBindsOverAncestor;
var
  mInfo: THoverInfo;
begin
  // Add stammt aus TList<T>, FFindings ist TObjectList<TFinding>.
  mInfo := InfoAt('Add(nil);');
  Assert.AreEqual(1, Integer(Length(mInfo.Bindings.Items)));
  Assert.AreEqual('TFinding', mInfo.Bindings.Items[0].TypeText);
end;

procedure TLspHoverBindingsTests.NestedGenericsAreSubstitutedCompletely;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('TryGetValue(''k''');
  Assert.AreEqual('function TryGetValue(const Key: string; out Value: TList<TFinding>): Boolean;',
    mInfo.Declaration);
  Assert.AreEqual(2, Integer(Length(mInfo.Bindings.Items)));
  Assert.AreEqual('K = string, V = TList<TFinding>', mInfo.Bindings.ItemsText);
end;

procedure TLspHoverBindingsTests.WithoutBindingHoverStaysAsBefore;
var
  mInfo: THoverInfo;
begin
  mInfo := InfoAt('Lauf;'#10'end;'#10'end.');
  Assert.AreEqual('procedure Lauf;', mInfo.Declaration);
  Assert.IsTrue(mInfo.Bindings.IsEmpty);
end;

procedure TLspHoverBindingsTests.WritesBindingsForTooltip;
var
  mJson, mBindings: TJSONObject;
  mItems: TJSONArray;
begin
  mJson := InfoAt('Add(nil);').ToAtlasJson;
  try
    Assert.AreEqual('function Add(const Value: TFinding): Integer;', mJson.GetValue<string>('declaration'));
    mBindings := mJson.GetValue('bindings') as TJSONObject;
    Assert.AreEqual('function Add(const Value: T): Integer;', mBindings.GetValue<string>('declaration'));
    Assert.AreEqual('FFindings: TObjectList<TFinding>', mBindings.GetValue<string>('origin'));
    mItems := mBindings.GetValue('items') as TJSONArray;
    Assert.AreEqual(1, Integer(mItems.Count));
    Assert.AreEqual('T', mItems.Items[0].GetValue<string>('name'));
    Assert.AreEqual('TFinding', mItems.Items[0].GetValue<string>('type'));
    // Sprung zum Typ wie bei links.
    Assert.AreEqual(cFile, mItems.Items[0].GetValue<string>('file'));
    Assert.AreEqual(3, mItems.Items[0].GetValue<Integer>('line'));
  finally
    mJson.Free;
  end;
  mJson := InfoAt('Lauf;'#10'end;'#10'end.').ToAtlasJson;
  try
    Assert.IsNull(mJson.GetValue('bindings'));
  finally
    mJson.Free;
  end;
end;

procedure TLspHoverBindingsTests.WritesBindingLineInPlainText;
var
  mText: string;
begin
  mText := InfoAt('Add(nil);').ToPlainText;
  Assert.StartsWith('function Add(const Value: TFinding): Integer;'#10'function Add(const Value: T): Integer;'#10 +
    'T = TFinding', mText);
  Assert.Contains(mText, 'FFindings: TObjectList<TFinding>');
end;

end.
