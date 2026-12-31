unit Rules.Internals.Builtin.XmlDoc.Blocks.Tests;

// Tests der gemeinsamen Bausteine von xmldoc-mismatch und xmldoc-inheritdoc
// (#2427): ///-Blöcke, Deklaration dahinter, umgebender Typ, Name und override.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TXmlDocBlocksTests = class
  public
    [Test]
    procedure BlocksJoinFollowingLines;
    [Test]
    procedure DeclarationBehindBlock;
    [Test]
    procedure ContainerNameAndOverride;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.XmlDoc.Blocks;

const
  cSource = 'unit Kunden;'#10'interface'#10'type'#10'  TAussen = class'#10'  public type'#10 +
    '    TInnen = class'#10'      /// <summary>Lädt.</summary>'#10'      ///   <remarks>Nur so.</remarks>'#10 +
    '      [Weak]'#10'      procedure Lade; override;'#10'    end;'#10'  end;'#10'//// kein Block'#10 +
    'implementation'#10'end.';

procedure TXmlDocBlocksTests.BlocksJoinFollowingLines;
var
  mTree: TSyntaxTree;
  mBlocks: TArray<TDocBlock>;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  try
    mBlocks := DocBlocks(mTree.Tokens, TTextLines.SplitLines(cSource));
    Assert.AreEqual(1, Integer(Length(mBlocks)), 'vier Schrägstriche sind kein Block');
    Assert.AreEqual(' <summary>Lädt.</summary>'#10'   <remarks>Nur so.</remarks>', mBlocks[0].Xml);
    Assert.AreEqual('      ', mBlocks[0].Indent);
    Assert.AreEqual(6, mBlocks[0].Lines[0]);
    Assert.AreEqual(7, mBlocks[0].Lines[1]);
    Assert.AreEqual(1, mBlocks[0].RowOf(Pos('<remarks>', mBlocks[0].Xml)));
    Assert.IsTrue(mBlocks[0].OwnsLines(Pos('<remarks>', mBlocks[0].Xml), Length(mBlocks[0].Xml) + 1));
    Assert.IsFalse(mBlocks[0].OwnsLines(Pos('Lädt', mBlocks[0].Xml), Length(mBlocks[0].Xml) + 1));
  finally
    mTree.Free;
  end;
end;

procedure TXmlDocBlocksTests.DeclarationBehindBlock;
var
  mTree: TSyntaxTree;
  mBlocks: TArray<TDocBlock>;
  mToken: Integer;
  mMap: TDictionary<Integer, TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  mMap := TDictionary<Integer, TSyntaxNode>.Create;
  try
    mBlocks := DocBlocks(mTree.Tokens, TTextLines.SplitLines(cSource));
    mToken := DeclarationToken(mTree.Tokens, mBlocks[0].LastToken);
    Assert.IsTrue(mToken >= 0);
    Assert.AreEqual('procedure', mTree.Tokens[mToken].Text, 'Attribut übersprungen');
    CollectDeclarations(mTree.Root, mMap);
    Assert.IsTrue(mMap.TryGetValue(mTree.Tokens[mToken].Offset, mNode));
    Assert.IsTrue(mNode.Kind = TSyntaxKind.RoutineHeader);
    Assert.AreEqual('Lade', mNode.Name);
    Assert.IsTrue(DocDeclaration(mTree.Tokens, mMap, mBlocks[0]) = mNode);
    Assert.AreEqual('Lade', DeclarationNameRange(mTree.Tokens, mNode).TextIn(TTextLines.SplitLines(cSource)));
  finally
    mMap.Free;
    mTree.Free;
  end;
end;

procedure TXmlDocBlocksTests.ContainerNameAndOverride;
var
  mTree: TSyntaxTree;
  mBlocks: TArray<TDocBlock>;
  mMap: TDictionary<Integer, TSyntaxNode>;
  mNode: TSyntaxNode;
  mToken, mFrom, mTo: Integer;
begin
  mTree := TSyntaxTreeCache.Parse(cSource);
  mMap := TDictionary<Integer, TSyntaxNode>.Create;
  try
    mBlocks := DocBlocks(mTree.Tokens, TTextLines.SplitLines(cSource));
    mToken := DeclarationToken(mTree.Tokens, mBlocks[0].LastToken);
    CollectDeclarations(mTree.Root, mMap);
    mNode := mMap[mTree.Tokens[mToken].Offset];
    Assert.AreEqual('TAussen.TInnen', ContainerOf(mNode));
    Assert.IsTrue(Overrides(mNode));
    Assert.IsTrue(NameRange(mTree.Tokens, mToken, mFrom, mTo));
    Assert.AreEqual('Lade', mTree.Tokens[mFrom].Text);
    Assert.AreEqual(mFrom, mTo);
  finally
    mMap.Free;
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TXmlDocBlocksTests);

end.
