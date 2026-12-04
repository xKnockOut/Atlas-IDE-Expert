unit Atlas.Plugin.Editor.CodeSnippet.Tests;

// Tests des Codeausschnitts für Vorschauen (#2560): Ränder am Anfang und Ende
// der Datei, Tabs, gemeinsame Einrückung, lange Zeilen gekürzt, umgebende
// Methode als Titel.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCodeSnippetTests = class
  public
    [Test]
    procedure CutsContextAroundLine;
    [Test]
    procedure StopsAtStartOfFile;
    [Test]
    procedure StopsAtEndOfFile;
    [Test]
    procedure OutsideTextIsEmpty;
    [Test]
    procedure ExpandsTabsToTabStops;
    [Test]
    procedure RemovesCommonIndentation;
    [Test]
    procedure ShortensLongLines;
    [Test]
    procedure TitleIsSurroundingMethod;
    [Test]
    procedure NoTitleOutsideMethods;
    /// <summary>Nicht gefundene Stelle: die gemerkten Zeilen statt des Codes, der jetzt dort steht.</summary>
    [Test]
    procedure FromAnchorShowsRememberedLines;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineAnchor,
  Atlas.Plugin.Editor.CodeSnippet;

function Numbered(ACount: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 1 to ACount do
  begin
    Result := Result + 'line' + IntToStr(mIndex) + #13#10;
  end;
end;

procedure TAtlasCodeSnippetTests.CutsContextAroundLine;
var
  mSnippet: TAtlasCodeSnippet;
begin
  mSnippet := TAtlasCodeSnippets.Cut(Numbered(20), 9);
  Assert.AreEqual(Integer(2 * TAtlasCodeSnippets.cContext + 1), Integer(Length(mSnippet.Lines)));
  Assert.AreEqual(6, mSnippet.FirstLine);
  Assert.AreEqual(4, mSnippet.Marked);
  Assert.AreEqual('line10', mSnippet.Lines[mSnippet.Marked]);
  Assert.AreEqual('', mSnippet.Hint);
end;

procedure TAtlasCodeSnippetTests.StopsAtStartOfFile;
var
  mSnippet: TAtlasCodeSnippet;
begin
  mSnippet := TAtlasCodeSnippets.Cut(Numbered(20), 1);
  Assert.AreEqual(1, mSnippet.FirstLine);
  Assert.AreEqual(1, mSnippet.Marked);
  Assert.AreEqual(Integer(6), Integer(Length(mSnippet.Lines)));
  Assert.AreEqual('line1', mSnippet.Lines[0]);
end;

procedure TAtlasCodeSnippetTests.StopsAtEndOfFile;
var
  mSnippet: TAtlasCodeSnippet;
begin
  mSnippet := TAtlasCodeSnippets.Cut('a'#13#10'b'#13#10'c', 2);
  Assert.AreEqual(1, mSnippet.FirstLine);
  Assert.AreEqual(2, mSnippet.Marked);
  Assert.AreEqual(Integer(3), Integer(Length(mSnippet.Lines)));
  Assert.AreEqual('c', mSnippet.Lines[2]);
end;

procedure TAtlasCodeSnippetTests.OutsideTextIsEmpty;
begin
  Assert.IsTrue(TAtlasCodeSnippets.Cut(Numbered(3), 7).IsEmpty);
  Assert.IsTrue(TAtlasCodeSnippets.Cut(Numbered(3), -1).IsEmpty);
  Assert.AreEqual(-1, TAtlasCodeSnippets.Cut('', 5).Marked);
end;

procedure TAtlasCodeSnippetTests.ExpandsTabsToTabStops;
begin
  Assert.AreEqual('    x', TAtlasCodeSnippets.ExpandTabs(#9'x', 4));
  Assert.AreEqual('ab  x', TAtlasCodeSnippets.ExpandTabs('ab'#9'x', 4));
  Assert.AreEqual('abcd    x', TAtlasCodeSnippets.ExpandTabs('abcd'#9'x', 4));
  Assert.AreEqual('kein Tab', TAtlasCodeSnippets.ExpandTabs('kein Tab', 4));
end;

procedure TAtlasCodeSnippetTests.RemovesCommonIndentation;
var
  mSnippet: TAtlasCodeSnippet;
begin
  mSnippet := TAtlasCodeSnippets.Cut('    begin'#13#10#13#10'      Run;'#13#10#9'end;', 2);
  Assert.AreEqual('begin', mSnippet.Lines[0]);
  Assert.AreEqual('', mSnippet.Lines[1]);
  Assert.AreEqual('  Run;', mSnippet.Lines[2]);
  Assert.AreEqual('end;', mSnippet.Lines[3]);
end;

procedure TAtlasCodeSnippetTests.ShortensLongLines;
var
  mLine: string;
  mShort: string;
begin
  mLine := StringOfChar(Char('x'), TAtlasCodeSnippets.cMaxColumns + 20);
  mShort := TAtlasCodeSnippets.Shorten(mLine, TAtlasCodeSnippets.cMaxColumns);
  Assert.AreEqual(Integer(TAtlasCodeSnippets.cMaxColumns), Integer(Length(mShort)));
  Assert.AreEqual(string(TAtlasCodeSnippets.cEllipsis), Copy(mShort, Length(mShort), 1));
  Assert.AreEqual('kurz', TAtlasCodeSnippets.Shorten('kurz   ', TAtlasCodeSnippets.cMaxColumns));
  mShort := TAtlasCodeSnippets.Cut(mLine, 0).Lines[0];
  Assert.AreEqual(Integer(TAtlasCodeSnippets.cMaxColumns), Integer(Length(mShort)));
end;

procedure TAtlasCodeSnippetTests.TitleIsSurroundingMethod;
const
  cText = 'unit U;'#13#10'interface'#13#10'type'#13#10'  TFoo = class'#13#10'    procedure Run;'#13#10 +
    '  end;'#13#10'implementation'#13#10'procedure TFoo.Run;'#13#10'begin'#13#10'  Writeln;'#13#10'end;'#13#10 +
    'end.';
var
  mSnippet: TAtlasCodeSnippet;
begin
  mSnippet := TAtlasCodeSnippets.Cut(cText, 9);
  Assert.AreEqual('TFoo.Run', mSnippet.Title);
  Assert.AreEqual('  Writeln;', mSnippet.Lines[mSnippet.Marked]);
end;

procedure TAtlasCodeSnippetTests.NoTitleOutsideMethods;
begin
  Assert.AreEqual('', TAtlasCodeSnippets.Cut('unit U;'#13#10'interface'#13#10'end.', 1).Title);
end;

procedure TAtlasCodeSnippetTests.FromAnchorShowsRememberedLines;
var
  mAnchor: TAtlasLineAnchor;
  mSnippet: TAtlasCodeSnippet;
begin
  mAnchor := TAtlasLineAnchors.Capture(TAtlasLineAnchors.Lines(Numbered(10)), 5);
  mSnippet := TAtlasCodeSnippets.FromAnchor(mAnchor);
  Assert.AreEqual(Integer(2 * TAtlasLineAnchors.cContextLines + 1), Integer(Length(mSnippet.Lines)));
  Assert.AreEqual('line4', mSnippet.Lines[0]);
  Assert.AreEqual('line6', mSnippet.Lines[mSnippet.Marked]);
  Assert.AreEqual(4, mSnippet.FirstLine);
  Assert.IsTrue(TAtlasCodeSnippets.FromAnchor(Default(TAtlasLineAnchor)).IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeSnippetTests);

end.
