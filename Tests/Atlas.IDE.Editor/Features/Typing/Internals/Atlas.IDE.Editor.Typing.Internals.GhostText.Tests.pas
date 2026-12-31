unit Atlas.IDE.Editor.Typing.Internals.GhostText.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Schattentext eines Blocks (#1890): Anzeige in einer Zeile und Übernehmen Wort für Wort.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasGhostTextTests = class
  public
    [Test]
    procedure ShowsBlockInOneLine;
    [Test]
    procedure AcceptsWordByWord;
    [Test]
    procedure WrittenIndentCounts;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Contract.Ghost,
  Atlas.IDE.Editor.Typing.Internals.GhostText;

{ TAtlasGhostTextTests }

procedure TAtlasGhostTextTests.ShowsBlockInOneLine;
var
  mGhost: IAtlasGhostText;
begin
  mGhost := TAtlasGhostText.Create('  try'#13#10'    '#13#10'  finally'#13#10'    X.Free;'#13#10'  end;', 2);
  Assert.AreEqual('try … finally X.Free; end;', mGhost.Display);
  Assert.AreEqual('try'#13#10'    '#13#10'  finally'#13#10'    X.Free;'#13#10'  end;', mGhost.Rest);
  mGhost.Advance('try');
  Assert.AreEqual('… finally X.Free; end;', mGhost.Display, 'Rest ab dem Zeilenumbruch: nur der Rumpf als …');
end;

procedure TAtlasGhostTextTests.AcceptsWordByWord;
var
  mGhost: IAtlasGhostText;
  mWord: string;
begin
  mGhost := TAtlasGhostText.Create('  try'#10'  finally'#10'    X.Free;'#10'  end;', 2);
  mWord := mGhost.NextWord;
  Assert.AreEqual('try', mWord);
  mGhost.Advance(mWord);
  mWord := mGhost.NextWord;
  Assert.AreEqual(#10'  finally', mWord, 'Zeilenumbruch und Einrückung gehören zum nächsten Wort');
  mGhost.Advance(mWord);
  mGhost.Advance(mGhost.NextWord);
  Assert.AreEqual('.', mGhost.NextWord, 'Satzzeichen als eigenes Stück');
  mGhost.Advance('.');
  mGhost.Advance(mGhost.NextWord);
  Assert.AreEqual(';', mGhost.NextWord);
  mGhost.Advance(';');
  mGhost.Advance(mGhost.NextWord);
  Assert.AreEqual(';', mGhost.NextWord);
  Assert.IsFalse(mGhost.Finished);
  mGhost.Advance(';');
  Assert.IsTrue(mGhost.Finished);
  Assert.AreEqual('', mGhost.NextWord);
end;

procedure TAtlasGhostTextTests.WrittenIndentCounts;
begin
  Assert.AreEqual(2, TAtlasGhostText.Written('  try', '  '));
  Assert.AreEqual(0, TAtlasGhostText.Written('  try', '    '), 'tiefer eingerückt: Zeile ersetzen');
  Assert.AreEqual(0, TAtlasGhostText.Written('  try', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGhostTextTests);

end.
