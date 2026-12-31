unit Atlas.IDE.VersionControl.LineChanges.Hosting.Words.Tests;

// Wortvergleich eines geänderten Blocks (#898): Welche Stellen des alten und des neuen Stands sind anders?

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasWordDiffTests = class
  public
    /// <summary>Ein anderes Wort: nur dieses Wort auf beiden Seiten.</summary>
    [Test]
    procedure ChangedWordOnly;
    /// <summary>Eingefügter Text steht nur auf der neuen Seite.</summary>
    [Test]
    procedure InsertedWordsOnlyNew;
    /// <summary>Wörter, die nur Leerraum trennt, sind eine Stelle.</summary>
    [Test]
    procedure NeighboursAreOneRange;
    /// <summary>Eine zusätzliche Zeile verschiebt den Vergleich der übrigen nicht.</summary>
    [Test]
    procedure ExtraLineKeepsTheOthersPaired;
    /// <summary>Nur Einrückung geändert: der Leerraum ist die Stelle.</summary>
    [Test]
    procedure IndentationCounts;
    /// <summary>Kein gemeinsames Wort: keine Stellen, die ganze Zeile ist anders.</summary>
    [Test]
    procedure NothingInCommonGivesNoRanges;
    /// <summary>Hinzugefügt oder gelöscht: nichts zu vergleichen.</summary>
    [Test]
    procedure OneSideEmptyGivesNoRanges;
    /// <summary>Sehr große Blöcke bleiben ohne Hervorhebung, damit das Aufklappen nicht hängt.</summary>
    [Test]
    procedure HugeBlockGivesNoRanges;
    /// <summary>Wenige, aber lange Zeilen: Der Vergleich nimmt dann alles dazwischen als eine Stelle, das wäre
    /// falsch.</summary>
    [Test]
    procedure LongLinesGiveNoRanges;
    /// <summary>Stellen einer Zeile aus der Liste des Blocks.</summary>
    [Test]
    procedure RangesOfOneLine;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Words;

// "Zeile:Text|Zeile:Text" der Stellen ARanges in ALines.
function Shown(const ALines: TArray<string>; const ARanges: TAtlasWordRanges): string;
var
  mRange: TAtlasWordRange;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mRange in ARanges do
  begin
    mParts := mParts + [Format('%d:%s', [mRange.Line, Copy(ALines[mRange.Line], mRange.Start + 1,
      mRange.Stop - mRange.Start)])];
  end;
  Result := string.Join('|', mParts);
end;

procedure Check(const AOld, ANew: TArray<string>; const AOldText, ANewText: string);
var
  mWords: TAtlasWordChanges;
begin
  mWords := TAtlasWordDiff.Compare(AOld, ANew);
  Assert.AreEqual(AOldText, Shown(AOld, mWords.Old), 'alt');
  Assert.AreEqual(ANewText, Shown(ANew, mWords.New), 'neu');
end;

{ TAtlasWordDiffTests }

procedure TAtlasWordDiffTests.ChangedWordOnly;
begin
  Check(['  Result := AValue + 1;'], ['  Result := ACount + 1;'], '0:AValue', '0:ACount');
end;

procedure TAtlasWordDiffTests.InsertedWordsOnlyNew;
begin
  Check(['  if AValue > 0 then'], ['  if (AValue > 0) and Ready then'], '', '0:(|0:) and Ready');
end;

procedure TAtlasWordDiffTests.NeighboursAreOneRange;
begin
  Check(['x := alt eins;'], ['x := neu zwei;'], '0:alt eins', '0:neu zwei');
end;

procedure TAtlasWordDiffTests.ExtraLineKeepsTheOthersPaired;
begin
  Check(['a := 1;', 'b := 2;'], ['a := 1;', 'c := 7;', 'b := 3;'], '1:2', '1:c := 7;|2:3');
end;

procedure TAtlasWordDiffTests.IndentationCounts;
begin
  Check(['  Exit;'], ['    Exit;'], '0:  ', '0:    ');
end;

procedure TAtlasWordDiffTests.NothingInCommonGivesNoRanges;
begin
  Check(['  Alpha;'], ['  Beta;'], '', '');
  Check(['  Alpha Beta;'], ['  Gamma Delta;'], '', '');
end;

procedure TAtlasWordDiffTests.OneSideEmptyGivesNoRanges;
begin
  Check(nil, ['neu'], '', '');
  Check(['alt'], nil, '', '');
end;

procedure TAtlasWordDiffTests.HugeBlockGivesNoRanges;
var
  mOld, mNew: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mOld, TAtlasWordDiff.cMaxLines + 1);
  SetLength(mNew, Length(mOld));
  for mIndex := 0 to High(mOld) do
  begin
    mOld[mIndex] := 'x := alt;';
    mNew[mIndex] := 'x := neu;';
  end;
  Check(mOld, mNew, '', '');
end;

procedure TAtlasWordDiffTests.LongLinesGiveNoRanges;
const
  // Wort und Leerraum: 2 × cWords Token je Seite, mehr als TTextDiff.cMaxCells im Quadrat.
  cWords = 1200;
var
  mOld, mNew: string;
begin
  mOld := 'x ' + DupeString('alt ', cWords) + 'y';
  mNew := 'x ' + DupeString('neu ', cWords) + 'y';
  Check([mOld], [mNew], '', '');
end;

procedure TAtlasWordDiffTests.RangesOfOneLine;
var
  mNew: TArray<string>;
  mWords: TAtlasWordChanges;
begin
  mNew := ['a := 5;', 'b := 6;'];
  mWords := TAtlasWordDiff.Compare(['a := 1;', 'b := 2;'], mNew);
  Assert.AreEqual('1:6', Shown(mNew, TAtlasWordDiff.OnLine(mWords.New, 1)));
  Assert.AreEqual('', Shown(mNew, TAtlasWordDiff.OnLine(mWords.New, 2)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWordDiffTests);

end.
