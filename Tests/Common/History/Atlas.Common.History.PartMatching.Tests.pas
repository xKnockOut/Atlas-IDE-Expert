unit Atlas.Common.History.PartMatching.Tests;

// Zuordnung der Teile zweier Stände (#2055): Schlüssel, eindeutiger Name, ähnlicher Rumpf, Reihenfolge.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPartMatchingTests = class
  public
    [Test]
    procedure KeysMatchFirst;
    /// <summary>Gleicher Name mit anderer Signatur: nur, wenn er auf beiden Seiten einmal übrig ist.</summary>
    [Test]
    procedure UniqueNameMatchesAfterKeys;
    [Test]
    procedure AmbiguousNameStaysOpen;
    /// <summary>Fast gleicher Rumpf unter neuem Namen, nur innerhalb derselben Gruppe.</summary>
    [Test]
    procedure SimilarBodyMatchesWithinGroup;
    /// <summary>Aus der Reihe sind nur die Teile außerhalb der längsten gemeinsamen Folge.</summary>
    [Test]
    procedure MovedOutOfLongestRun;
    /// <summary>Teile ohne Gegenstück verschieben die anderen nicht.</summary>
    [Test]
    procedure UnmatchedDoNotMoveOthers;
    [Test]
    procedure EmptySides;
    /// <summary>Gleich gebaute Teile behalten ihre Reihenfolge, statt über Kreuz zu gehen.</summary>
    [Test]
    procedure EqualBodiesKeepOrder;
    /// <summary>Das ähnlichste Paar geht vor, auch wenn ein früheres Teil dasselbe Gegenstück schwächer trifft.
    /// </summary>
    [Test]
    procedure BestPairComesFirst;
    /// <summary>Ein kurzer Teil findet über seinen Kurznamen und den Text dahinter in die andere Klasse.</summary>
    [Test]
    procedure ShortPartMatchesByNameAndTail;
    /// <summary>Umbenannte Klasse mit vielen gleich gebauten Methoden.</summary>
    [Test]
    [Category('Benchmark')]
    procedure RenamedClassWith400MethodsIsFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.History.PartMatching;

const
  /// <summary>Rumpf mit genug Anweisungen für einen Vergleich; %s ist der Name.</summary>
  cBody = 'procedure %s; begin A := B; if A > 0 then begin C(A); D(B, A); end; E := A + B; end;';

/// <summary>Teile aus „Schlüssel“ oder „Schlüssel=Name“; mit „!“ davor hat der Teil einen Rumpf zum Vergleichen.
/// </summary>
function Parts(const AItems: array of string): TArray<TMatchPart>;
var
  mIndex, mEqual: Integer;
  mItem: string;
begin
  Result := nil;
  SetLength(Result, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    mItem := AItems[mIndex];
    Result[mIndex] := Default(TMatchPart);
    if mItem.StartsWith('!') then
    begin
      mItem := mItem.Substring(1);
      Result[mIndex].Body := Format(cBody, [mItem]);
    end;
    mEqual := mItem.IndexOf('=');
    if mEqual >= 0 then
    begin
      Result[mIndex].Name := mItem.Substring(mEqual + 1);
      mItem := mItem.Substring(0, mEqual);
    end;
    Result[mIndex].Key := mItem;
  end;
end;

/// <summary>Je neuem Teil der Index des alten, „~“ bei Ähnlichkeit, „-“ ohne Gegenstück.</summary>
function Matched(const AOld, ANew: TArray<TMatchPart>): string;
var
  mMatch: TPartMatch;
begin
  Result := '';
  for mMatch in TPartMatching.Match(AOld, ANew) do
  begin
    if mMatch.Old < 0 then
    begin
      Result := Result + '-';
    end
    else
    begin
      Result := Result + IntToStr(mMatch.Old);
    end;
    if mMatch.Similarity > 0 then
    begin
      Result := Result + '~';
    end;
    Result := Result + ' ';
  end;
  Result := Result.TrimRight;
end;

/// <summary>Bewegung je Teil: „.“ blieb, „v“ nach unten, „^“ nach oben.</summary>
function Moves(const AOldIndexes: TArray<Integer>): string;
const
  cSigns: array[TPartMove] of Char = ('.', '^', 'v');
var
  mMove: TPartMove;
begin
  Result := '';
  for mMove in TPartMatching.Moves(AOldIndexes) do
  begin
    Result := Result + cSigns[mMove];
  end;
end;

{ TPartMatchingTests }

procedure TPartMatchingTests.KeysMatchFirst;
begin
  Assert.AreEqual('1 - 0', Matched(Parts(['a', 'b', 'c']), Parts(['b', 'x', 'a'])));
end;

procedure TPartMatchingTests.UniqueNameMatchesAfterKeys;
begin
  Assert.AreEqual('1 0', Matched(Parts(['f(a)=f', 'f(b)=f']), Parts(['f(b)=f', 'f(a,c)=f'])));
end;

procedure TPartMatchingTests.AmbiguousNameStaysOpen;
begin
  Assert.AreEqual('-', Matched(Parts(['f(a)=f', 'f(b)=f']), Parts(['f(c)=f'])));
  Assert.AreEqual('- -', Matched(Parts(['f(a)=f']), Parts(['f(c)=f', 'f(d)=f'])));
end;

procedure TPartMatchingTests.SimilarBodyMatchesWithinGroup;
var
  mOld, mNew: TArray<TMatchPart>;
begin
  mOld := Parts(['!Alt', 'b']);
  mNew := Parts(['b', '!Neu', 'c']);
  Assert.AreEqual('1 0~ -', Matched(mOld, mNew));
  mNew[1].Group := 1;
  Assert.AreEqual('1 - -', Matched(mOld, mNew));
end;

procedure TPartMatchingTests.MovedOutOfLongestRun;
begin
  Assert.AreEqual('....', Moves([0, 1, 2, 3]));
  Assert.AreEqual('...v', Moves([1, 2, 3, 0]));
  Assert.AreEqual('^...', Moves([3, 0, 1, 2]));
end;

procedure TPartMatchingTests.UnmatchedDoNotMoveOthers;
begin
  Assert.AreEqual('.....', Moves([-1, 0, -1, 5, -1]));
end;

procedure TPartMatchingTests.EmptySides;
begin
  Assert.AreEqual('', Matched(nil, nil));
  Assert.AreEqual('-', Matched(nil, Parts(['a'])));
  Assert.AreEqual('', Moves(nil));
end;

procedure TPartMatchingTests.EqualBodiesKeepOrder;
begin
  Assert.AreEqual('0~ 1~ 2~', Matched(Parts(['!A.Eins', '!A.Zwei', '!A.Drei']),
    Parts(['!B.Eins', '!B.Zwei', '!B.Drei'])));
end;

procedure TPartMatchingTests.BestPairComesFirst;
var
  mOld, mNew: TArray<TMatchPart>;
begin
  mOld := Parts(['!Alt']);
  mNew := Parts(['!Neu', '!Kopie']);
  mNew[0].Body := mNew[0].Body.Replace('D(B, A);', 'D(B);');
  Assert.AreEqual('- 0~', Matched(mOld, mNew));
end;

procedure TPartMatchingTests.ShortPartMatchesByNameAndTail;
var
  mOld, mNew: TArray<TMatchPart>;
begin
  mOld := Parts(['a.wert', 'a.menge']);
  mOld[0].ShortName := 'wert';
  mOld[0].Tail := ': Integer;';
  mOld[1].ShortName := 'menge';
  mOld[1].Tail := ': Integer;';
  mNew := Parts(['b.menge', 'b.wert']);
  mNew[0].ShortName := 'menge';
  mNew[0].Tail := ': Integer;';
  mNew[1].ShortName := 'wert';
  mNew[1].Tail := ': Int64;';
  Assert.AreEqual('1~ -', Matched(mOld, mNew));
end;

procedure TPartMatchingTests.RenamedClassWith400MethodsIsFast;
const
  cCount = 400;
var
  mOld, mNew: TArray<TMatchPart>;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  SetLength(mOld, cCount);
  SetLength(mNew, cCount);
  for mIndex := 0 to cCount - 1 do
  begin
    mOld[mIndex] := Default(TMatchPart);
    mOld[mIndex].Key := 'alt.' + IntToStr(mIndex);
    // Jeder Rumpf ist etwas anders gebaut, damit auch der paarweise Vergleich drankommt.
    mOld[mIndex].Body := Format(cBody, ['X']).Replace('E := A',
      string.Join(' ', ['if A > 1 then', StringOfChar(Char('('), mIndex mod 7), 'E := A']));
    mNew[mIndex] := mOld[mIndex];
    mNew[mIndex].Key := 'neu.' + IntToStr(mIndex);
    mNew[mIndex].Body := mOld[mIndex].Body.Replace('D(B, A);', 'D(B);');
  end;
  mWatch := TStopwatch.StartNew;
  TPartMatching.Match(mOld, mNew);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 1000, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

initialization
  TDUnitX.RegisterTestFixture(TPartMatchingTests);

end.
