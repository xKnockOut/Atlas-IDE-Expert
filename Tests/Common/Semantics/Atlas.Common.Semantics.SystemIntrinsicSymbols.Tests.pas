unit Atlas.Common.Semantics.SystemIntrinsicSymbols.Tests;

// #880: Bezeichner der Unit System ohne Quelltext (Assigned, SetLength, Integer ...) in Vervollständigung,
// Parameter-Hinweis und Hover, auch ohne indexierte RTL.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Contract;

type
  [TestFixture]
  TSystemIntrinsicSymbolsTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function ItemsAt(const ACode, AMarker: string): TCompletionItems;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KindOfNamesTheIndexKind;
    [Test]
    procedure NameAtSkipsMembersAfterDot;
    [Test]
    procedure CompletionOffersIntrinsicsWithoutUses;
    [Test]
    procedure CompletionOffersBuiltinTypes;
    [Test]
    procedure IndexedSystemDeclarationWins;
    [Test]
    procedure OwnDeclarationHidesIntrinsic;
    [Test]
    procedure SignatureHelpForIntrinsics;
    [Test]
    procedure HoverForIntrinsicsAndTypes;
  end;

implementation

uses
  Lsp.Internals.Completion.Lists,
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SystemIntrinsics,
  Atlas.Common.Semantics.SystemIntrinsicSymbols,
  Lsp.Adapters.Completion,
  Lsp.Adapters.SignatureHelp,
  Lsp.Adapters.Hover,
  Atlas.Common.Localization.Texts,
  Lsp.Adapters.Completion.TestSupport,
  Lsp.Internals.SignatureHelp,
  Atlas.Tests.SourceText;

const
  cHauptFile = 'C:\P\Haupt.pas';

  // Ohne uses: System ist trotzdem eingebunden.
  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '    procedure Bar;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TFoo.Bar;'#10 +
    'var'#10 +
    '  Liste: TArray<Integer>;'#10 +
    'begin'#10 +
    '  |'#10 +
    'end;'#10 +
    'end.';

function WithCode(const ACode: string): string;
begin
  Result := StringReplace(cUnitHaupt, '  |', ACode, []);
end;

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

{ TSystemIntrinsicSymbolsTests }

function TSystemIntrinsicSymbolsTests.ItemsAt(const ACode, AMarker: string): TCompletionItems;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  mText := WithCode(ACode);
  mTree := TPascalParser.Parse(mText);
  try
    Result := TCompletionLists.Collect(FResolver, FIndex, mTree, cHauptFile, TTestSource.PositionAfter(mText, AMarker),
      TCompletionMatching.Prefix);
  finally
    mTree.Free;
  end;
end;

procedure TSystemIntrinsicSymbolsTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TSystemIntrinsicSymbolsTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

procedure TSystemIntrinsicSymbolsTests.KindOfNamesTheIndexKind;
begin
  Assert.AreEqual<TIndexSymbolKind>(TIndexSymbolKind.RecordType,
    TSystemIntrinsicSymbols.KindOf(TSystemIntrinsics.Find('Integer')[0]));
  Assert.AreEqual<TIndexSymbolKind>(TIndexSymbolKind.Routine,
    TSystemIntrinsicSymbols.KindOf(TSystemIntrinsics.Find('Assigned')[0]));
  Assert.AreEqual<TIndexSymbolKind>(TIndexSymbolKind.Constant,
    TSystemIntrinsicSymbols.KindOf(TSystemIntrinsics.Find('CompilerVersion')[0]));
end;

procedure TSystemIntrinsicSymbolsTests.NameAtSkipsMembersAfterDot;
var
  mText, mName: string;
  mTree: TSyntaxTree;
begin
  mText := WithCode('  X := Liste.Length + Length(Liste);');
  mTree := TPascalParser.Parse(mText);
  try
    Assert.IsFalse(TSystemIntrinsicSymbols.NameAt(mTree, TTestSource.PositionAfter(mText, 'Liste.Len'), mName));
    Assert.IsTrue(TSystemIntrinsicSymbols.NameAt(mTree, TTestSource.PositionAfter(mText, '+ Len'), mName));
    Assert.AreEqual('Length', mName);
    Assert.IsFalse(TSystemIntrinsicSymbols.NameAt(mTree, TTestSource.PositionAfter(mText, '  X'), mName));
  finally
    mTree.Free;
  end;
end;

procedure TSystemIntrinsicSymbolsTests.CompletionOffersIntrinsicsWithoutUses;
begin
  Assert.AreEqual(1, CountItems(ItemsAt('  Assi', '  Assi'), 'Assigned'));
  Assert.AreEqual(1, CountItems(ItemsAt('  SetLe', '  SetLe'), 'SetLength'));
  Assert.AreEqual(1, CountItems(ItemsAt('  Leng', '  Leng'), 'Length'));
  // Überladungen erscheinen einmal.
  Assert.AreEqual(1, CountItems(ItemsAt('  Inc', '  Inc'), 'Inc'));
end;

procedure TSystemIntrinsicSymbolsTests.CompletionOffersBuiltinTypes;
begin
  Assert.AreEqual(1, CountItems(ItemsAt('  Int6', '  Int6'), 'Int64'));
  Assert.AreEqual(1, CountItems(ItemsAt('  Card', '  Card'), 'Cardinal'));
  Assert.AreEqual(1, CountItems(ItemsAt('  NativeI', '  NativeI'), 'NativeInt'));
  Assert.AreEqual(1, CountItems(ItemsAt('  Integ', '  Integ'), 'Integer'));
end;

procedure TSystemIntrinsicSymbolsTests.IndexedSystemDeclarationWins;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  // Liegt System.pas im Index, kommt der Eintrag von dort, nicht doppelt aus der Liste.
  FIndex.AddUnit(TIndexExtractor.ExtractText('unit System;'#10'interface'#10 +
    'function Length(const S: string): Integer;'#10'implementation'#10 +
    'function Length(const S: string): Integer; begin end;'#10'end.', 'C:\Lib\System.pas', nil));
  mItems := ItemsAt('  Leng', '  Leng');
  Assert.AreEqual(1, CountItems(mItems, 'Length'));
  for mItem in mItems.Items do
  begin
    if SameText(mItem.Name, 'Length') then
    begin
      Assert.AreEqual('C:\Lib\System.pas', mItem.SourceFile);
    end;
  end;
end;

procedure TSystemIntrinsicSymbolsTests.OwnDeclarationHidesIntrinsic;
var
  mText: string;
  mTree: TSyntaxTree;
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  // Ohne Eingabe keine Liste von System (die Antwort ist dann ohnehin unvollständig).
  mItems := ItemsAt('  ', #10'begin'#10'  ');
  Assert.AreEqual(0, CountItems(mItems, 'Assigned'));
  Assert.IsTrue(mItems.Incomplete);
  // Eine eigene Routine gleichen Namens verdeckt den Eintrag.
  mText := StringReplace(WithCode('  Assi'), 'procedure TFoo.Bar;',
    'function Assigned(P: Pointer): Boolean;'#10'begin'#10'end;'#10'procedure TFoo.Bar;', []);
  mTree := TPascalParser.Parse(mText);
  try
    mItems := TCompletionLists.Collect(FResolver, FIndex, mTree, cHauptFile, TTestSource.PositionAfter(mText, '  Assi'),
      TCompletionMatching.Prefix);
  finally
    mTree.Free;
  end;
  Assert.AreEqual(1, CountItems(mItems, 'Assigned'));
  for mItem in mItems.Items do
  begin
    if SameText(mItem.Name, 'Assigned') then
    begin
      Assert.AreEqual(cHauptFile, mItem.SourceFile);
    end;
  end;
end;

procedure TSystemIntrinsicSymbolsTests.SignatureHelpForIntrinsics;
var
  mText: string;
  mTree: TSyntaxTree;
  mHelp: TSignatureHelp;
begin
  mText := WithCode('  SetLength(Liste, ');
  mTree := TPascalParser.Parse(mText);
  try
    mHelp := TSignatureHelps.HelpAt(TSignatureHelpRequest.Create(FResolver, FIndex, mTree, mText, cHauptFile, NoText),
      TTestSource.PositionAfter(mText, 'Liste, '));
    Assert.IsTrue(mHelp.Found);
    Assert.AreEqual(1, Integer(Length(mHelp.Signatures)));
    Assert.AreEqual('procedure SetLength(var S; NewLength: NativeInt)', mHelp.Signatures[0].Text);
    Assert.AreEqual(1, mHelp.ActiveParameter);
    Assert.AreNotEqual('', mHelp.Signatures[0].Documentation);
  finally
    mTree.Free;
  end;
  mText := WithCode('  Inc(Liste[0], ');
  mTree := TPascalParser.Parse(mText);
  try
    mHelp := TSignatureHelps.HelpAt(TSignatureHelpRequest.Create(FResolver, FIndex, mTree, mText, cHauptFile, NoText),
      TTestSource.PositionAfter(mText, '[0], '));
    Assert.AreEqual(2, Integer(Length(mHelp.Signatures)));
    // Die erste Überladung hat nur einen Parameter.
    Assert.AreEqual(1, mHelp.ActiveSignature);
  finally
    mTree.Free;
  end;
  // Nach einem Punkt ist Length ein Mitglied, keine Routine von System.
  mText := WithCode('  Liste.Length(');
  mTree := TPascalParser.Parse(mText);
  try
    mHelp := TSignatureHelps.HelpAt(TSignatureHelpRequest.Create(FResolver, FIndex, mTree, mText, cHauptFile, NoText),
      TTestSource.PositionAfter(mText, 'Length('));
    Assert.IsFalse(mHelp.Found);
  finally
    mTree.Free;
  end;
end;

procedure TSystemIntrinsicSymbolsTests.HoverForIntrinsicsAndTypes;
var
  mText: string;
  mTree: TSyntaxTree;
  mInfo: THoverInfo;
begin
  mText := WithCode('  if Assigned(Self) then Exit;');
  mTree := TPascalParser.Parse(mText);
  try
    mInfo := TLspHover.InfoAt(THoverSource.Create(FResolver, FIndex, NoText), mTree, mText, cHauptFile,
      TTestSource.PositionAfter(mText, 'if Assi'));
    Assert.AreEqual('function Assigned(const P): Boolean;', mInfo.Declaration);
    Assert.AreEqual('System', mInfo.UnitName);
    Assert.AreNotEqual('', mInfo.Documentation);
  finally
    mTree.Free;
  end;
  mText := StringReplace(WithCode('  '), 'TArray<Integer>', 'Int64', []);
  mTree := TPascalParser.Parse(mText);
  try
    mInfo := TLspHover.InfoAt(THoverSource.Create(FResolver, FIndex, NoText), mTree, mText, cHauptFile,
      TTestSource.PositionAfter(mText, 'Liste: Int'));
    Assert.IsTrue(mInfo.Declaration.StartsWith('type Int64'), mInfo.Declaration);
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSystemIntrinsicSymbolsTests);

end.
