unit Atlas.Plugin.Outline.DeclarationBlocks.Tests;

// Deklarationsblock der Unit in der Brotkrumenleiste (#1766): Blöcke beider
// Teile, Ende an Routinen und Schlüsselwörtern, lokale Blöcke und
// Unterblöcke in Typen zählen nicht, Glieder im Pfad.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasDeclarationBlocksTests = class
  public
    [Test]
    procedure BlocksOfBothSections;
    [Test]
    procedure BlockAtCaret;
    [Test]
    procedure MembersOfABlock;
    [Test]
    procedure PathShowsSectionAndBlock;
    [Test]
    procedure NoBlockInRoutinesAndWithoutSetting;
    /// <summary>Schlüsselwörter in Parameterlisten und anonymen Records teilen keinen Block (#4580).</summary>
    [Test]
    procedure ParametersAndRecordsDoNotEndABlock;
    /// <summary>Wörter in mehrzeiligen Strings beginnen keinen Block (#4581).</summary>
    [Test]
    procedure MultiLineStringsAreNoBlocks;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Parser,
  Lsp.Adapters.DocumentSymbols,
  Atlas.Plugin.Outline.Model,
  Atlas.Plugin.Outline.Breadcrumbs,
  Atlas.Plugin.Outline.DeclarationBlocks,
  Atlas.IDE.Base.Outline.Hosting.CrumbMenuPlan,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit uKunden;'#13#10 +                                  // 0
    'interface'#13#10 +                                      // 1
    'uses'#13#10 +                                           // 2
    '  System.SysUtils;'#13#10 +                             // 3
    'type'#13#10 +                                           // 4
    '  TKunde = class'#13#10 +                               // 5
    '  private'#13#10 +                                      // 6
    '    const cMax = 3;'#13#10 +                            // 7
    '    var FName: string;'#13#10 +                         // 8
    '  end;'#13#10 +                                         // 9
    'const'#13#10 +                                          // 10
    '  cRabatt = 5;'#13#10 +                                 // 11
    '  // var im Kommentar'#13#10 +                          // 12
    '  cText = ''type'';'#13#10 +                            // 13
    'resourcestring'#13#10 +                                 // 14
    '  sKundeFehlt = ''Kunde fehlt'';'#13#10 +               // 15
    'procedure Lade(const AName: string);'#13#10 +           // 16
    'var'#13#10 +                                            // 17
    '  gZaehler: Integer;'#13#10 +                           // 18
    'threadvar'#13#10 +                                      // 19
    '  tDaten: Integer;'#13#10 +                             // 20
    'implementation'#13#10 +                                 // 21
    'const'#13#10 +                                          // 22
    '  cIntern = 1;'#13#10 +                                 // 23
    'procedure Lade(const AName: string);'#13#10 +           // 24
    'var'#13#10 +                                            // 25
    '  mWert: Integer;'#13#10 +                              // 26
    'begin'#13#10 +                                          // 27
    'end;'#13#10 +                                           // 28
    'label'#13#10 +                                          // 29
    '  Weiter;'#13#10 +                                      // 30
    'initialization'#13#10 +                                 // 31
    '  gZaehler := 0;'#13#10 +                               // 32
    'end.';                                                  // 33

function Lines: TArray<string>;
begin
  Result := cCode.Split([#13#10]);
end;

function Nodes: TAtlasOutlineNodes;
begin
  Result := TOutlineTest.NodesOf(cCode);
end;

function Path(ALine, ACharacter: Integer; AParts: TAtlasCrumbParts): string; overload;
begin
  Result := TAtlasCrumbMenu.PathOf(TAtlasBreadcrumbs.Path(Nodes, Lines,
    TAtlasCrumbRequest.Create(ALine, ACharacter, '', False, AParts)));
end;

function Path(ALine, ACharacter: Integer): string; overload;
begin
  Result := Path(ALine, ACharacter, [TAtlasCrumbPart.DeclarationBlocks]);
end;

function CurrentKeyword(ALine: Integer): string;
var
  mPlace: TAtlasDeclarationBlockPlace;
begin
  mPlace := TAtlasDeclarationBlockFinder.At(Nodes, Lines, ALine);
  // Einmal vorbereitete Blöcke geben dieselbe Stelle.
  Assert.AreEqual(mPlace.Current,
    TAtlasDeclarationBlockFinder.Locate(TAtlasDeclarationBlockFinder.Prepare(Nodes, Lines), ALine).Current);
  if mPlace.Current < 0 then
  begin
    Exit('-');
  end;
  Result := mPlace.Blocks[mPlace.Current].Keyword;
end;

{ TAtlasDeclarationBlocksTests }

procedure TAtlasDeclarationBlocksTests.BlocksOfBothSections;
var
  mBlock: TAtlasDeclarationBlock;
  mText: string;
begin
  mText := '';
  for mBlock in TAtlasDeclarationBlockFinder.BlocksOf(Nodes, Lines) do
  begin
    if mText <> '' then
    begin
      mText := mText + ',';
    end;
    mText := mText + mBlock.Section + ':' + mBlock.Keyword + '@' + IntToStr(mBlock.Line) + '-' +
      IntToStr(mBlock.EndLine);
  end;
  // Unterblöcke in TKunde, Wörter in Kommentar und String und die lokale var zählen nicht.
  Assert.AreEqual('interface:type@4-10,interface:const@10-14,interface:resourcestring@14-16,' +
    'interface:var@17-19,interface:threadvar@19-21,implementation:const@22-24,implementation:label@29-31', mText);
end;

procedure TAtlasDeclarationBlocksTests.BlockAtCaret;
begin
  Assert.AreEqual('type', CurrentKeyword(4));
  Assert.AreEqual('type', CurrentKeyword(8), 'im Typ');
  Assert.AreEqual('const', CurrentKeyword(12), 'Kommentarzeile');
  Assert.AreEqual('resourcestring', CurrentKeyword(15));
  Assert.AreEqual('-', CurrentKeyword(16), 'Routinendeklaration');
  Assert.AreEqual('threadvar', CurrentKeyword(20));
  Assert.AreEqual('-', CurrentKeyword(26), 'lokale var');
  Assert.AreEqual('-', CurrentKeyword(3), 'uses');
  Assert.AreEqual('-', CurrentKeyword(32), 'initialization');
end;

procedure TAtlasDeclarationBlocksTests.MembersOfABlock;
var
  mList: TAtlasOutlineNodes;
  mPlace: TAtlasDeclarationBlockPlace;
  mItem: Integer;
  mText: string;
begin
  mList := Nodes;
  mPlace := TAtlasDeclarationBlockFinder.At(mList, Lines, 11);
  mText := '';
  for mItem in TAtlasDeclarationBlockFinder.MembersOf(mList, mPlace, mPlace.Current) do
  begin
    mText := mText + mList[mItem].Name + ';';
  end;
  Assert.AreEqual('cRabatt;cText;', mText);
  Assert.AreEqual(0, Integer(Length(TAtlasDeclarationBlockFinder.MembersOf(mList, mPlace, 99))));
end;

procedure TAtlasDeclarationBlocksTests.PathShowsSectionAndBlock;
var
  mCrumbs: TAtlasCrumbs;
begin
  mCrumbs := TAtlasBreadcrumbs.Path(Nodes, Lines,
    TAtlasCrumbRequest.Create(15, 4, 'uKunden', True, [TAtlasCrumbPart.DeclarationBlocks]));
  Assert.AreEqual('uKunden › interface › resourcestring › sKundeFehlt', TAtlasCrumbMenu.PathOf(mCrumbs));
  // Teil: Sprungziele interface und implementation.
  Assert.AreEqual('kw', mCrumbs[1].Badge.Code);
  Assert.AreEqual(2, Integer(Length(mCrumbs[1].Places)));
  Assert.AreEqual(0, mCrumbs[1].Current);
  Assert.AreEqual(21, mCrumbs[1].Places[1].Line);
  // Block: alle Blöcke der Unit, gruppiert nach Teil.
  Assert.AreEqual(7, Integer(Length(mCrumbs[2].Places)));
  Assert.AreEqual(2, mCrumbs[2].Current);
  Assert.AreEqual('implementation', mCrumbs[2].Places[5].Group);
  Assert.AreEqual(22, mCrumbs[2].Places[5].Line);
  Assert.AreEqual(1, Integer(Length(mCrumbs[2].Children)));
  Assert.IsTrue(TAtlasBreadcrumbs.HasMenu(mCrumbs[2]));
  // Im Typ wie bisher hinter dem Block.
  Assert.AreEqual('interface › type › TKunde › FName', Path(8, 9));
  Assert.AreEqual('implementation › const › cIntern', Path(23, 4));
  // Leerzeile im Block: der Block ist das letzte Glied.
  Assert.AreEqual('implementation › label', Path(29, 0));
end;

procedure TAtlasDeclarationBlocksTests.NoBlockInRoutinesAndWithoutSetting;
begin
  Assert.AreEqual('Lade', Path(27, 0), 'Rumpf');
  Assert.AreEqual('Lade › mWert', Path(26, 2), 'lokale var');
  Assert.AreEqual('uses', Path(3, 2));
  Assert.AreEqual('cRabatt', Path(11, 4, []));
  Assert.AreEqual('TKunde › private › FName', Path(8, 9, [TAtlasCrumbPart.Visibility, TAtlasCrumbPart.MemberBlocks,
    TAtlasCrumbPart.VisibilityMark]));
end;

procedure TAtlasDeclarationBlocksTests.ParametersAndRecordsDoNotEndABlock;
const
  cVars = 'unit U;'#13#10'interface'#13#10'var'#13#10'  gProc: procedure(const A: string; var B: Integer);'#13#10 +
    '  gRec: record'#13#10'    X: Integer;'#13#10'  end;'#13#10'  gLast: Integer;'#13#10'implementation'#13#10'end.';
var
  mBlocks: TAtlasDeclarationBlocks;
begin
  mBlocks := TAtlasDeclarationBlockFinder.BlocksOf(TOutlineTest.NodesOf(cVars), cVars.Split([#13#10]));
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Assert.AreEqual('var', mBlocks[0].Keyword);
  Assert.AreEqual(8, mBlocks[0].EndLine);
end;

procedure TAtlasDeclarationBlocksTests.MultiLineStringsAreNoBlocks;
const
  cText = 'unit U;'#13#10'interface'#13#10'const'#13#10'  cSql = '#39#39#39#13#10'    type it'#39's'#13#10 +
    '    var'#13#10'    '#39#39#39';'#13#10'  cLast = 1;'#13#10'implementation'#13#10'end.';
var
  mBlocks: TAtlasDeclarationBlocks;
begin
  mBlocks := TAtlasDeclarationBlockFinder.BlocksOf(TOutlineTest.NodesOf(cText), cText.Split([#13#10]));
  Assert.AreEqual(1, Integer(Length(mBlocks)));
  Assert.AreEqual(8, mBlocks[0].EndLine);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeclarationBlocksTests);

end.
