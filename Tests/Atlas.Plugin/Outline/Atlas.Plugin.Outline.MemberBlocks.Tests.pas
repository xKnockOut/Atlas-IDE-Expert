unit Atlas.Plugin.Outline.MemberBlocks.Tests;

// Unterblöcke in Typen für die Brotkrumenleiste (#1767): const, type und
// class var, Ende an var, Methoden, Eigenschaften und Abschnitten,
// Parameterlisten zählen nicht, Glied hinter dem Sichtbarkeitsabschnitt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasMemberBlocksTests = class
  public
    [Test]
    procedure BlocksInSourceOrder;
    [Test]
    procedure BlockAtCaret;
    [Test]
    procedure BlocksOfTheSectionOnly;
    [Test]
    procedure NestedTypeHasItsOwnBlocks;
    [Test]
    procedure MembersOfABlock;
    [Test]
    procedure PathShowsBlockBehindSection;
    [Test]
    procedure TypeTextSkipsCommentsAndStrings;
    [Test]
    procedure UnitTokensSkipNestedRanges;
    [Test]
    [Category('Benchmark')]
    procedure UnitTokensStayLinear;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  Atlas.Common.Pascal.Parser,
  Lsp.Adapters.DocumentSymbols,
  Atlas.Plugin.Outline.Model,
  Atlas.Plugin.Outline.TypeText,
  Atlas.Plugin.Outline.Breadcrumbs,
  Atlas.Plugin.Outline.MemberBlocks,
  Atlas.IDE.Base.Outline.Hosting.CrumbMenuPlan,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit uBloecke;'#13#10 +                                  // 0
    'interface'#13#10 +                                       // 1
    'type'#13#10 +                                            // 2
    '  TKunde = class'#13#10 +                                // 3
    '  private'#13#10 +                                       // 4
    '    const'#13#10 +                                       // 5
    '      cRabatt = 3;'#13#10 +                              // 6
    ''#13#10 +                                                // 7
    '      cGrenze = 10; // type im Kommentar'#13#10 +        // 8
    '    type'#13#10 +                                        // 9
    '      TInnen = record'#13#10 +                           // 10
    '      const'#13#10 +                                     // 11
    '        cTief = 1;'#13#10 +                              // 12
    '      end;'#13#10 +                                      // 13
    '    class var'#13#10 +                                   // 14
    '      FZaehler: Integer;'#13#10 +                        // 15
    '    var'#13#10 +                                         // 16
    '      FName: string;'#13#10 +                            // 17
    '  public'#13#10 +                                        // 18
    '    procedure Rechne(const AWert: Integer; var AErgebnis: Integer);'#13#10 + // 19
    '    const'#13#10 +                                       // 20
    '      cOffen = ''type'';'#13#10 +                        // 21
    '    property Name: string read FName;'#13#10 +           // 22
    '  end;'#13#10 +                                          // 23
    'implementation'#13#10 +                                  // 24
    'procedure TKunde.Rechne(const AWert: Integer; var AErgebnis: Integer); begin end;'#13#10 + // 25
    'end.';                                                   // 26

function Lines: TArray<string>;
begin
  Result := cCode.Split([#13#10]);
end;

function Nodes: TAtlasOutlineNodes;
begin
  Result := TOutlineTest.NodesOf(cCode);
end;

function Keywords(const ABlocks: TAtlasMemberBlocks): string;
var
  mBlock: TAtlasMemberBlock;
begin
  Result := '';
  for mBlock in ABlocks do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mBlock.Keyword + '@' + IntToStr(mBlock.Line);
  end;
end;

function BlockAt(ALine, ACharacter: Integer): string;
var
  mPlace: TAtlasMemberBlockPlace;
begin
  mPlace := TAtlasMemberBlockFinder.At(Nodes, Lines, ALine, ACharacter);
  Result := '-';
  if mPlace.Current >= 0 then
  begin
    Result := mPlace.Blocks[mPlace.Current].Keyword;
  end;
end;

function PathAt(ALine, ACharacter: Integer): string;
begin
  Result := TAtlasCrumbMenu.PathOf(TAtlasBreadcrumbs.Path(Nodes, Lines,
    TAtlasCrumbRequest.Create(ALine, ACharacter, '', False,
      [TAtlasCrumbPart.Visibility, TAtlasCrumbPart.MemberBlocks])));
end;

{ TAtlasMemberBlocksTests }

procedure TAtlasMemberBlocksTests.BlocksInSourceOrder;
var
  mList: TAtlasOutlineNodes;
begin
  mList := Nodes;
  // var beendet class var; const und var in der Parameterliste zählen nicht.
  Assert.AreEqual('const@5,type@9,class var@14,const@20',
    Keywords(TAtlasMemberBlockFinder.BlocksOf(mList, Lines, TOutlineTest.Find(mList, 'TKunde'))));
  Assert.AreEqual(0, Integer(Length(TAtlasMemberBlockFinder.BlocksOf(mList, Lines, -1))));
end;

procedure TAtlasMemberBlocksTests.BlockAtCaret;
begin
  Assert.AreEqual('const', BlockAt(6, 6));
  Assert.AreEqual('const', BlockAt(7, 0), 'Leerzeile');
  Assert.AreEqual('type', BlockAt(9, 4), 'Zeile des Schlüsselworts');
  Assert.AreEqual('type', BlockAt(10, 8), 'Kopfzeile des verschachtelten Typs');
  Assert.AreEqual('class var', BlockAt(15, 6));
  Assert.AreEqual('-', BlockAt(16, 4), 'Zeile von var');
  Assert.AreEqual('-', BlockAt(17, 6), 'Feldteil nach var');
  Assert.AreEqual('-', BlockAt(19, 6), 'Methode');
  Assert.AreEqual('const', BlockAt(21, 6));
  Assert.AreEqual('-', BlockAt(22, 6), 'Eigenschaft beendet den Block');
end;

procedure TAtlasMemberBlocksTests.BlocksOfTheSectionOnly;
var
  mPlace: TAtlasMemberBlockPlace;
begin
  mPlace := TAtlasMemberBlockFinder.At(Nodes, Lines, 6, 6);
  Assert.AreEqual('const@5,type@9,class var@14', Keywords(mPlace.Blocks));
  mPlace := TAtlasMemberBlockFinder.At(Nodes, Lines, 21, 6);
  Assert.AreEqual('const@20', Keywords(mPlace.Blocks));
  Assert.AreEqual(0, mPlace.Current);
end;

procedure TAtlasMemberBlocksTests.NestedTypeHasItsOwnBlocks;
var
  mList: TAtlasOutlineNodes;
  mPlace: TAtlasMemberBlockPlace;
begin
  mList := Nodes;
  mPlace := TAtlasMemberBlockFinder.At(mList, Lines, 12, 8);
  Assert.AreEqual(TOutlineTest.Find(mList, 'TInnen'), mPlace.TypeNode);
  Assert.AreEqual('const@11', Keywords(mPlace.Blocks));
  Assert.AreEqual(0, mPlace.Current);
end;

procedure TAtlasMemberBlocksTests.MembersOfABlock;
var
  mList: TAtlasOutlineNodes;
  mPlace: TAtlasMemberBlockPlace;
begin
  mList := Nodes;
  mPlace := TAtlasMemberBlockFinder.At(mList, Lines, 6, 6);
  Assert.AreEqual('cRabatt,cGrenze', TOutlineTest.NamesOf(mList, TAtlasMemberBlockFinder.MembersOf(mList, mPlace, 0)));
  Assert.AreEqual('TInnen', TOutlineTest.NamesOf(mList, TAtlasMemberBlockFinder.MembersOf(mList, mPlace, 1)));
  Assert.AreEqual('FZaehler', TOutlineTest.NamesOf(mList, TAtlasMemberBlockFinder.MembersOf(mList, mPlace, 2)));
  Assert.AreEqual(0, Integer(Length(TAtlasMemberBlockFinder.MembersOf(mList, mPlace, 3))));
end;

procedure TAtlasMemberBlocksTests.PathShowsBlockBehindSection;
var
  mCrumbs: TAtlasCrumbs;
begin
  Assert.AreEqual('TKunde › private › const › cRabatt', PathAt(6, 7));
  Assert.AreEqual('TKunde › private › type › TInnen', PathAt(10, 8));
  Assert.AreEqual('TKunde › TInnen › public › const › cTief', PathAt(12, 9));
  Assert.AreEqual('TKunde › private › FName', PathAt(17, 7));
  mCrumbs := TAtlasBreadcrumbs.Path(Nodes, Lines,
    TAtlasCrumbRequest.Create(6, 7, '', False, [TAtlasCrumbPart.Visibility, TAtlasCrumbPart.MemberBlocks]));
  Assert.AreEqual('kw', mCrumbs[2].Badge.Code);
  Assert.AreEqual(3, Integer(Length(mCrumbs[2].Places)));
  Assert.AreEqual(0, mCrumbs[2].Current);
  Assert.AreEqual(5, mCrumbs[2].Places[0].Line);
  // Ohne Unterblöcke bzw. ohne Abschnitt.
  Assert.AreEqual('TKunde › private › cRabatt', TAtlasCrumbMenu.PathOf(TAtlasBreadcrumbs.Path(Nodes, Lines,
    TAtlasCrumbRequest.Create(6, 7, '', False, [TAtlasCrumbPart.Visibility]))));
  Assert.AreEqual('TKunde › const › cRabatt', TAtlasCrumbMenu.PathOf(TAtlasBreadcrumbs.Path(Nodes, Lines,
    TAtlasCrumbRequest.Create(6, 7, '', False, [TAtlasCrumbPart.MemberBlocks]))));
end;

procedure TAtlasMemberBlocksTests.TypeTextSkipsCommentsAndStrings;
var
  mList: TAtlasOutlineNodes;
  mToken: TAtlasTypeToken;
  mTypeWords: Integer;
begin
  mList := Nodes;
  // „type“ steht im Kommentar (Zeile 8), im String (Zeile 21) und im verschachtelten Typ nicht als Wort.
  mTypeWords := 0;
  for mToken in TAtlasTypeText.Tokens(mList, Lines, TOutlineTest.Find(mList, 'TKunde')) do
  begin
    if mToken.Word and (mToken.Text = 'type') then
    begin
      Inc(mTypeWords);
    end;
  end;
  Assert.AreEqual(1, mTypeWords);
  Assert.IsTrue(TAtlasTypeText.Before(1, 5, 2, 0));
  Assert.IsFalse(TAtlasTypeText.Before(2, 0, 2, 0));
end;

/// <summary>Unit mit ARoutines Routinen zu je vier Zeilen nach „const cA = 1;“, dazu ihre Knoten.</summary>
procedure RoutineUnit(ARoutines: Integer; out ALines: TArray<string>; out ANodes: TAtlasOutlineNodes);
var
  mIndex: Integer;
begin
  ALines := nil;
  ANodes := nil;
  SetLength(ALines, 1 + ARoutines * 4);
  SetLength(ANodes, ARoutines);
  ALines[0] := 'const cA = 1;';
  for mIndex := 0 to ARoutines - 1 do
  begin
    ALines[1 + mIndex * 4] := 'procedure P' + IntToStr(mIndex) + ';';
    ALines[2 + mIndex * 4] := 'begin';
    ALines[3 + mIndex * 4] := '  X := ''{'';';
    ALines[4 + mIndex * 4] := 'end;';
    ANodes[mIndex] := Default(TAtlasOutlineNode);
    ANodes[mIndex].Category := TAtlasOutlineCategory.Routine;
    ANodes[mIndex].Parent := -1;
    ANodes[mIndex].StartLine := 1 + mIndex * 4;
    ANodes[mIndex].EndLine := 4 + mIndex * 4;
    ANodes[mIndex].EndCharacter := Length('end;');
  end;
end;

function TokenText(const ATokens: TAtlasTypeTokens): string;
var
  mToken: TAtlasTypeToken;
begin
  Result := '';
  for mToken in ATokens do
  begin
    Result := Result + mToken.Text + ' ';
  end;
end;

procedure TAtlasMemberBlocksTests.UnitTokensSkipNestedRanges;
var
  mLines: TArray<string>;
  mNodes: TAtlasOutlineNodes;
begin
  RoutineUnit(3, mLines, mNodes);
  // Knoten absichtlich nicht nach Anfang sortiert, einer im anderen.
  mNodes[0].EndLine := mNodes[1].EndLine;
  mNodes := TAtlasOutlineNodes.Create(mNodes[2], mNodes[1], mNodes[0]);
  Assert.AreEqual('const ca = 1 ; ', TokenText(TAtlasTypeText.UnitTokens(mNodes, mLines)));
  mLines := mLines + ['var vB: Integer;'];
  Assert.AreEqual('const ca = 1 ; var vb : integer ; ', TokenText(TAtlasTypeText.UnitTokens(mNodes, mLines)));
  mLines := nil;
  mNodes := nil;
end;

procedure TAtlasMemberBlocksTests.UnitTokensStayLinear;
const
  cRoutines = 20000;
  cLimitMs = 1000;
var
  mLines: TArray<string>;
  mNodes: TAtlasOutlineNodes;
  mWatch: TStopwatch;
  mTokens: TAtlasTypeTokens;
begin
  // Große Unit (Hänger-Bericht, Brotkrumenleiste): Jedes Wort wurde gegen alle Routinen geprüft und an die Liste
  // angehängt, beides quadratisch.
  RoutineUnit(cRoutines, mLines, mNodes);
  mWatch := TStopwatch.StartNew;
  mTokens := TAtlasTypeText.UnitTokens(mNodes, mLines);
  mWatch.Stop;
  Assert.AreEqual(5, Integer(Length(mTokens)));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  mLines := nil;
  mNodes := nil;
  mTokens := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMemberBlocksTests);

end.
