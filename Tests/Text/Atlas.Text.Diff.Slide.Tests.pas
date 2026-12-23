/// <summary>Tests für Atlas.Text.Diff.Slide: Eingefügte und entfernte Blöcke beginnen wie bei git mit ihrer eigenen
/// ersten Zeile.</summary>
unit Atlas.Text.Diff.Slide.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TTextDiffSlide.</summary>
  [TestFixture]
  TTextDiffSlideTests = class
  public
    /// <summary>Eine neue Methode beginnt mit ihrem Kopf, nicht mit dem end der Methode davor.</summary>
    [Test]
    procedure InsertedMethodStartsWithItsHeading;
    /// <summary>Dasselbe gilt für eine entfernte Methode.</summary>
    [Test]
    procedure RemovedMethodStartsWithItsHeading;
    /// <summary>Mehrere Blöcke wandern jeder für sich.</summary>
    [Test]
    procedure EveryBlockIsMoved;
    /// <summary>Ersetzte Zeilen bleiben, wo sie sind.</summary>
    [Test]
    procedure ReplacedLinesStay;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Diff,
  Atlas.Text.Diff.Slide;

const
  /// <summary>Zwei Methoden, Zeilen durch | getrennt.</summary>
  cOne = 'procedure A;|begin|end;||procedure C;|begin|end;';
  /// <summary>cOne mit einer dritten Methode dazwischen.</summary>
  cTwo = 'procedure A;|begin|end;||procedure B;|begin|end;||procedure C;|begin|end;';

/// <summary>Blöcke von AOld nach ANew, Zeilen durch | getrennt, als „OldStart,OldCount>NewStart,NewCount“ mit einem
/// Leerzeichen dahinter.</summary>
function HunksOf(const AOld, ANew: string): string;
var
  mHunk: TTextLineHunk;
begin
  Result := '';
  for mHunk in TTextDiffSlide.Hunks(AOld.Split(['|']), ANew.Split(['|'])) do
  begin
    Result := Result + Format('%d,%d>%d,%d ', [mHunk.OldStart, mHunk.OldCount, mHunk.NewStart,
      mHunk.NewCount]);
  end;
end;

{ TTextDiffSlideTests }

procedure TTextDiffSlideTests.InsertedMethodStartsWithItsHeading;
begin
  Assert.AreEqual('4,0>4,4 ', HunksOf(cOne, cTwo));
end;

procedure TTextDiffSlideTests.RemovedMethodStartsWithItsHeading;
begin
  Assert.AreEqual('4,4>4,0 ', HunksOf(cTwo, cOne));
end;

procedure TTextDiffSlideTests.EveryBlockIsMoved;
begin
  Assert.AreEqual('4,0>4,4 8,0>12,4 ', HunksOf(cOne + '||procedure E;', cTwo +
    '||procedure D;|begin|end;||procedure E;'));
end;

procedure TTextDiffSlideTests.ReplacedLinesStay;
begin
  Assert.AreEqual('1,1>1,1 ', HunksOf('a|b|c', 'a|x|c'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextDiffSlideTests);

end.
