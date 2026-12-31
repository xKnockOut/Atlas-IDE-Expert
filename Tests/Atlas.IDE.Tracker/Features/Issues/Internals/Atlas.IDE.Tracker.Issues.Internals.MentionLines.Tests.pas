/// <summary>Tests der Methoden hinter Permalinks (#2139).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.MentionLines.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.Mentions;

type
  /// <summary>Zeile in einem alten Stand → Methode.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMentionLinesTests = class
  private
    /// <summary>Index mit der Unit Shop.Kasse.</summary>
    FIndex: TAtlasMentionIndex;
    /// <summary>Gelesene Stände „Datei|Commit“.</summary>
    FRead: string;
    /// <summary>Stand von AFileName bei ACommit; „alt“ kennt die Datei nicht.</summary>
    function FileAt(const AFileName, ACommit: string; out AText: string): Boolean;
    /// <summary>Symbol nach dem Nachschlagen einer Nennung der Zeile ALine bei ACommit.</summary>
    function SymbolAt(AKind: TAtlasMentionKind; ALine: Integer; const ACommit: string): string;
  public
    /// <summary>Legt den Index an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Index frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Permalink in einen Rumpf nennt dessen Methode, in der Schreibweise der Marken.</summary>
    [Test]
    procedure PermalinkNamesMethod;
    /// <summary>Außerhalb jeder Methode, ohne Stand und ohne Commit bleibt nur die Unit.</summary>
    [Test]
    procedure OtherwiseOnlyTheUnit;
    /// <summary>Jeder Stand wird einmal gelesen, höchstens cMaxReads verschiedene.</summary>
    [Test]
    procedure ReadsEachRevisionOnce;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.MentionLines;

const
  /// <summary>Alter Stand der Unit: Zeile 4 bis 7 ist TKasse.TPosten.Buchen, Zeile 8 eine Routine.</summary>
  cText = 'unit Shop.Kasse;'#13#10'interface'#13#10'implementation'#13#10'procedure TKasse.TPosten.Buchen;'#13#10 +
    'begin'#13#10'  Runden;'#13#10'end;'#13#10'procedure Runden; begin end;'#13#10'end.';

{ TAtlasMentionLinesTests }

procedure TAtlasMentionLinesTests.Setup;
begin
  FRead := '';
  FIndex := TAtlasMentionIndex.Create;
  FIndex.AddUnit('Shop.Kasse', 'C:/P/Shop.Kasse.pas');
  FIndex.AddUnit('Shop.Lager', '');
end;

procedure TAtlasMentionLinesTests.TearDown;
begin
  FreeAndNil(FIndex);
  FRead := '';
end;

function TAtlasMentionLinesTests.FileAt(const AFileName, ACommit: string; out AText: string): Boolean;
begin
  FRead := FRead + AFileName + '|' + ACommit + ';';
  Result := ACommit <> 'alt';
  AText := '';
  if Result then
  begin
    AText := cText;
  end;
end;

function TAtlasMentionLinesTests.SymbolAt(AKind: TAtlasMentionKind; ALine: Integer; const ACommit: string): string;
var
  mMentions: TArray<TAtlasIssueMention>;
begin
  SetLength(mMentions, 1);
  mMentions[0] := Default(TAtlasIssueMention);
  mMentions[0].UnitName := 'Shop.Kasse';
  mMentions[0].Kind := AKind;
  mMentions[0].Line := ALine;
  mMentions[0].Commit := ACommit;
  TAtlasMentionLines.Resolve(FIndex, FileAt, mMentions);
  Result := mMentions[0].Symbol;
end;

procedure TAtlasMentionLinesTests.PermalinkNamesMethod;
begin
  Assert.AreEqual('TPosten.Buchen', SymbolAt(TAtlasMentionKind.Permalink, 6, 'ab12'));
  Assert.AreEqual('C:/P/Shop.Kasse.pas|ab12;', FRead);
end;

procedure TAtlasMentionLinesTests.OtherwiseOnlyTheUnit;
begin
  Assert.AreEqual('', SymbolAt(TAtlasMentionKind.Permalink, 2, 'ab12'));
  Assert.AreEqual('', SymbolAt(TAtlasMentionKind.Permalink, 8, 'ab12'));
  Assert.AreEqual('', SymbolAt(TAtlasMentionKind.Permalink, 6, 'alt'));
  FRead := '';
  Assert.AreEqual('', SymbolAt(TAtlasMentionKind.FileLine, 6, ''));
  Assert.AreEqual('', FRead);
end;

procedure TAtlasMentionLinesTests.ReadsEachRevisionOnce;
var
  mMentions: TArray<TAtlasIssueMention>;
  mIndex: Integer;
begin
  SetLength(mMentions, 2 * TAtlasMentionLines.cMaxReads + 2);
  for mIndex := 0 to High(mMentions) do
  begin
    mMentions[mIndex] := Default(TAtlasIssueMention);
    mMentions[mIndex].UnitName := 'Shop.Kasse';
    mMentions[mIndex].Kind := TAtlasMentionKind.Permalink;
    mMentions[mIndex].Line := 6;
    mMentions[mIndex].Commit := 'c' + IntToStr(mIndex div 2);
  end;
  TAtlasMentionLines.Resolve(FIndex, FileAt, mMentions);
  Assert.AreEqual(TAtlasMentionLines.cMaxReads, Integer(Length(FRead.Split([';']))) - 1);
  Assert.AreEqual('TPosten.Buchen', mMentions[1].Symbol);
  Assert.AreEqual('', mMentions[High(mMentions)].Symbol);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMentionLinesTests);

end.
