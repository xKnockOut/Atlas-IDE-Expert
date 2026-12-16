unit Atlas.Common.Semantics.RoutineBodies.Tests;

// Rümpfe für „Kann auslösen“ (#2598) und Wirkungen (#3928): Zwischenspeicher (Lesen, Ersetzen, Leeren an der
// Obergrenze), Lesen und Parsen je Lauf, Schlüssel nach Inhalt und Indexstand, Rumpf einer Routine.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRoutineBodiesTests = class
  public
    [Test]
    procedure PutThenTryGet;
    [Test]
    procedure MissingKeyGivesDefault;
    [Test]
    procedure PutReplacesValue;
    [Test]
    procedure ClearsAtLimit;
    [Test]
    procedure ReadsEachFileOnce;
    [Test]
    procedure KeyFollowsContentAndIndex;
    [Test]
    procedure BlockOfFindsBody;
    [Test]
    procedure UnreadableFileHasNoBody;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.RoutineBodies;

const
  cFile = 'C:\P\Rumpf.pas';
  cText =
    'unit Rumpf;'#10 +
    'interface'#10 +
    'procedure Tu;'#10 +
    'procedure Nur; external;'#10 +
    'implementation'#10 +
    'procedure Tu;'#10 +
    'begin'#10 +
    '  Tu;'#10 +
    'end;'#10 +
    'end.';

type
  TTextCache = TFactCache<string>;

procedure TRoutineBodiesTests.PutThenTryGet;
var
  mCache: TTextCache;
  mValue: string;
begin
  mCache := TTextCache.Create;
  try
    mCache.Put('a', 'eins');
    Assert.IsTrue(mCache.TryGet('a', mValue));
    Assert.AreEqual('eins', mValue);
    Assert.AreEqual(1, mCache.Count);
  finally
    mCache.Free;
  end;
end;

procedure TRoutineBodiesTests.MissingKeyGivesDefault;
var
  mCache: TTextCache;
  mValue: string;
begin
  mCache := TTextCache.Create;
  try
    mValue := 'alt';
    Assert.IsFalse(mCache.TryGet('fehlt', mValue));
    Assert.AreEqual('', mValue);
  finally
    mCache.Free;
  end;
end;

procedure TRoutineBodiesTests.PutReplacesValue;
var
  mCache: TTextCache;
  mValue: string;
begin
  mCache := TTextCache.Create;
  try
    mCache.Put('a', 'eins');
    mCache.Put('a', 'zwei');
    Assert.IsTrue(mCache.TryGet('a', mValue));
    Assert.AreEqual('zwei', mValue);
    Assert.AreEqual(1, mCache.Count);
  finally
    mCache.Free;
  end;
end;

procedure TRoutineBodiesTests.ClearsAtLimit;
var
  mCache: TTextCache;
  mIndex: Integer;
  mValue: string;
begin
  mCache := TTextCache.Create;
  try
    for mIndex := 1 to TTextCache.cMaxEntries do
    begin
      mCache.Put(IntToStr(mIndex), 'x');
    end;
    Assert.AreEqual(TTextCache.cMaxEntries, mCache.Count);
    mCache.Put('neu', 'y');
    Assert.AreEqual(1, mCache.Count);
    Assert.IsFalse(mCache.TryGet('1', mValue));
    Assert.IsTrue(mCache.TryGet('neu', mValue));
  finally
    mCache.Free;
  end;
end;

function SymbolOf(const AIndex: ISymbolIndex; const AName: string): TResolvedSymbol;
var
  mUnit: TUnitIndex;
begin
  Assert.IsTrue(AIndex.FindUnit('Rumpf', mUnit));
  Result := TResolvedSymbol.FromIndex(mUnit, AIndex.FindSymbols(AName)[0].Symbol);
end;

function ReaderOf(const AText: string): TDocumentReadText;
begin
  Result :=
    function(const AFileName: string; out AFileText: string): Boolean
    begin
      AFileText := AText;
      Result := True;
    end;
end;

function KeyText(ABodies: TRoutineBodies; const ASymbol: TResolvedSymbol): string;
begin
  Assert.IsTrue(ABodies.KeyOf(ASymbol, Result));
end;

procedure TRoutineBodiesTests.ReadsEachFileOnce;
var
  mReads: Integer;
  mBodies: TRoutineBodies;
  mText: string;
begin
  mReads := 0;
  mBodies := TRoutineBodies.Create(
    function(const AFileName: string; out AFileText: string): Boolean
    begin
      Inc(mReads);
      AFileText := cText;
      Result := True;
    end, nil);
  try
    Assert.IsTrue(mBodies.TextOf(cFile, mText));
    Assert.IsTrue(mBodies.TextOf(LowerCase(cFile), mText));
    Assert.AreEqual(cText, mText);
    Assert.AreEqual(1, mReads);
    Assert.AreSame(mBodies.TreeOf(cFile), mBodies.TreeOf(cFile));
  finally
    mBodies.Free;
  end;
end;

procedure TRoutineBodiesTests.KeyFollowsContentAndIndex;
var
  mIndex: ISymbolIndex;
  mSymbol: TResolvedSymbol;
  mFirst, mSecond: TRoutineBodies;
  mKey: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cText, cFile, nil));
  mSymbol := SymbolOf(mIndex, 'Tu');
  Assert.AreEqual(UpperCase(cFile) + '|' + IntToStr(mSymbol.SelectionRange.StartPos.Line) + ':' +
    IntToStr(mSymbol.SelectionRange.StartPos.Character), TRoutineBodies.RoutineKey(mSymbol));
  mFirst := TRoutineBodies.Create(ReaderOf(cText), mIndex);
  mSecond := TRoutineBodies.Create(ReaderOf(cText + ' '), mIndex);
  try
    Assert.IsTrue(mFirst.KeyOf(mSymbol, mKey));
    Assert.IsTrue(mKey.StartsWith(TRoutineBodies.RoutineKey(mSymbol) + '|'), mKey);
    Assert.AreNotEqual(mKey, KeyText(mSecond, mSymbol));
    mIndex.AddUnit(TIndexExtractor.ExtractText(cText, cFile, nil));
    Assert.AreNotEqual(mKey, KeyText(mFirst, mSymbol));
  finally
    mSecond.Free;
    mFirst.Free;
  end;
end;

procedure TRoutineBodiesTests.BlockOfFindsBody;
var
  mIndex: ISymbolIndex;
  mBodies: TRoutineBodies;
  mBlock: TSyntaxNode;
  mTree: TSyntaxTree;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cText, cFile, nil));
  mBodies := TRoutineBodies.Create(ReaderOf(cText), mIndex);
  try
    mBlock := mBodies.BlockOf(SymbolOf(mIndex, 'Tu'), mTree);
    Assert.IsNotNull(mBlock);
    Assert.AreEqual<TSyntaxKind>(TSyntaxKind.Block, mBlock.Kind);
    Assert.AreSame(mBodies.TreeOf(cFile), mTree);
    Assert.IsNull(mBodies.BlockOf(SymbolOf(mIndex, 'Nur'), mTree));
  finally
    mBodies.Free;
  end;
end;

procedure TRoutineBodiesTests.UnreadableFileHasNoBody;
var
  mIndex: ISymbolIndex;
  mBodies: TRoutineBodies;
  mTree: TSyntaxTree;
  mKey: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cText, cFile, nil));
  mBodies := TRoutineBodies.Create(nil, mIndex);
  try
    Assert.IsFalse(mBodies.KeyOf(SymbolOf(mIndex, 'Tu'), mKey));
    Assert.IsNull(mBodies.TreeOf(cFile));
    Assert.IsNull(mBodies.BlockOf(SymbolOf(mIndex, 'Tu'), mTree));
  finally
    mBodies.Free;
  end;
end;

end.
