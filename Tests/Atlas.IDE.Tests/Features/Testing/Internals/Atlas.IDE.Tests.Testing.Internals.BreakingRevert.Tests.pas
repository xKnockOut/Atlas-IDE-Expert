/// <summary>Tests von Testing.Internals.BreakingRevert: verursachende Blöcke zurücknehmen (#4003).</summary>
unit Atlas.IDE.Tests.Testing.Internals.BreakingRevert.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult;

type
  /// <summary>Tests von TAtlasBreakingRevert.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBreakingRevertTests = class
  private
    /// <summary>Jetziger Text jeder Datei.</summary>
    FText: string;
    /// <summary>Ist die Datei seit der Suche unverändert?</summary>
    FUntouched: Boolean;
    /// <summary>Text nach dem Zurücknehmen von ABlocks; „veraltet: Datei“, wenn es nicht geht.</summary>
    function Reverted(const ABlocks: TArray<TAtlasBreakingBlock>): string;
    /// <summary>Block ab Zeile ALine; Zeilen in AOld und ANew mit | getrennt, '' = keine.</summary>
    function Block(ALine: Integer; const AOld, ANew: string): TAtlasBreakingBlock;
  public
    /// <summary>Drei Zeilen mit CRLF am Ende; unverändert.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Leert den Text.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Geändert, eingefügt, entfernt: Danach steht der alte Text da, auch am Ende der Datei.</summary>
    [Test]
    [TestCase('Geaendert', 'a|x|c|;2;b;x;a|b|c|', ';')]
    [TestCase('Eingefuegt', 'a|x|y|b|;2;;x|y;a|b|', ';')]
    [TestCase('Entfernt', 'a|c|;2;b;;a|b|c|', ';')]
    [TestCase('ErsteZeile', 'x|b|;1;a;x;a|b|', ';')]
    [TestCase('AmEndeEntfernt', 'a|;2;b|c;;a|b|c|', ';')]
    [TestCase('LetzteOhneUmbruch', 'a|x;2;b;x;a|b', ';')]
    [TestCase('AmEndeEingefuegt', 'a|x;2;;x;a', ';')]
    [TestCase('NachDemEnde', 'a;2;b;;a|b', ';')]
    [TestCase('Alles', 'x;1;a|b;x;a|b', ';')]
    procedure RestoresOldLines(const AText: string; ALine: Integer; const AOld, ANew, AExpected: string);
    /// <summary>Zwei Blöcke einer Datei und einer anderen: je Datei ein Eintrag mit vollem Pfad.</summary>
    [Test]
    procedure GroupsBlocksPerFile;
    /// <summary>Steht dort inzwischen etwas anderes, bleibt alles, wie es ist.</summary>
    [Test]
    procedure RefusesChangedLines;
    /// <summary>Hat sich die Datei seit der Suche geändert, kann an der Stelle eine gleich lautende fremde Zeile
    /// stehen: Dann bleibt alles, wie es ist.</summary>
    [Test]
    procedure NeedsUntouchedFile;
    /// <summary>Ganze Dateien nimmt Atlas nicht zurück.</summary>
    [Test]
    procedure RefusesWholeFile;
    /// <summary>Ohne Blöcke gibt es nichts zu tun.</summary>
    [Test]
    procedure WithoutBlocksNoEdit;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Tests.Testing.Internals.BreakingRevert;

const
  cRoot = 'C:\Projekt';

procedure TAtlasBreakingRevertTests.Setup;
begin
  FText := 'a'#13#10'x'#13#10'c'#13#10;
  FUntouched := True;
end;

procedure TAtlasBreakingRevertTests.TearDown;
begin
  FText := '';
end;

function TAtlasBreakingRevertTests.Block(ALine: Integer; const AOld, ANew: string): TAtlasBreakingBlock;
begin
  Result := Default(TAtlasBreakingBlock);
  Result.FileName := 'Src/A.pas';
  Result.Line := ALine;
  if AOld <> '' then
  begin
    Result.OldLines := AOld.Split(['|']);
  end;
  if ANew <> '' then
  begin
    Result.NewLines := ANew.Split(['|']);
  end;
end;

/// <summary>Quellen, die für jede Datei AText und AUntouched nennen.</summary>
function SourcesOf(const AText: string; AUntouched: Boolean): TAtlasBreakingSources;
begin
  Result.Text :=
    function(AFileName: string): string
    begin
      Result := AText;
    end;
  Result.Untouched :=
    function(AFileName: string): Boolean
    begin
      Result := AUntouched;
    end;
end;

function TAtlasBreakingRevertTests.Reverted(const ABlocks: TArray<TAtlasBreakingBlock>): string;
var
  mEdit: TLspWorkspaceEdit;
  mOutdated: string;
begin
  if not TAtlasBreakingRevert.TryBuild(cRoot, ABlocks, SourcesOf(FText, FUntouched), mEdit, mOutdated) then
  begin
    Exit('veraltet: ' + mOutdated);
  end;
  Result := TLspEdits.Apply(FText, mEdit.Files[0].Edits);
end;

procedure TAtlasBreakingRevertTests.RestoresOldLines(const AText: string; ALine: Integer; const AOld, ANew,
  AExpected: string);
begin
  FText := AText.Replace('|', #13#10);
  // Eine Datei ohne Umbruch bekommt #10.
  Assert.AreEqual(AExpected, Reverted([Block(ALine, AOld, ANew)]).Replace(#13#10, '|').Replace(#10, '|'));
end;

procedure TAtlasBreakingRevertTests.GroupsBlocksPerFile;
var
  mEdit: TLspWorkspaceEdit;
  mOutdated: string;
  mOther: TAtlasBreakingBlock;
begin
  mOther := Block(2, 'b', 'x');
  mOther.FileName := 'B.pas';
  Assert.IsTrue(TAtlasBreakingRevert.TryBuild(cRoot, [Block(1, '', 'a'), mOther, Block(3, 'd', 'c')],
    SourcesOf(FText, True), mEdit, mOutdated));
  Assert.AreEqual(2, Integer(Length(mEdit.Files)));
  Assert.AreEqual(IncludeTrailingPathDelimiter(cRoot) + 'Src' + PathDelim + 'A.pas', mEdit.Files[0].FileName);
  Assert.AreEqual(2, Integer(Length(mEdit.Files[0].Edits)));
  Assert.AreEqual(1, Integer(Length(mEdit.Files[1].Edits)));
  Assert.AreEqual('x|d|', TLspEdits.Apply(FText, mEdit.Files[0].Edits).Replace(#13#10, '|'));
end;

procedure TAtlasBreakingRevertTests.RefusesChangedLines;
begin
  Assert.AreEqual('veraltet: Src/A.pas', Reverted([Block(2, 'b', 'y')]));
  Assert.AreEqual('veraltet: Src/A.pas', Reverted([Block(4, 'b', '|z')]));
end;

procedure TAtlasBreakingRevertTests.NeedsUntouchedFile;
begin
  FUntouched := False;
  Assert.AreEqual('veraltet: Src/A.pas', Reverted([Block(2, 'b', 'x')]), 'ersetzt');
  Assert.AreEqual('veraltet: Src/A.pas', Reverted([Block(2, 'b', '')]), 'entfernt');
end;

procedure TAtlasBreakingRevertTests.RefusesWholeFile;
var
  mBlock: TAtlasBreakingBlock;
begin
  mBlock := Block(1, '', '');
  mBlock.WholeFile := True;
  Assert.AreEqual('veraltet: Src/A.pas', Reverted([mBlock]));
end;

procedure TAtlasBreakingRevertTests.WithoutBlocksNoEdit;
var
  mEdit: TLspWorkspaceEdit;
  mOutdated: string;
begin
  Assert.IsFalse(TAtlasBreakingRevert.TryBuild(cRoot, nil, SourcesOf(FText, True), mEdit, mOutdated));
  Assert.IsTrue(mEdit.IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakingRevertTests);

end.
