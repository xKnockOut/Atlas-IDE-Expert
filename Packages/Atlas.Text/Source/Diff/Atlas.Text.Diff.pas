/// <summary>Zeilenvergleich zweier Texte mit lesbarer Ausgabe der geänderten Blöcke (Server und Plugin).</summary>
/// <remarks>
/// Zeilenvergleich (gemeinsam für Server und Plugin): gleicher Anfang
/// und gleiches Ende, geänderte Blöcke über die längste gemeinsame Teilfolge
/// (weit auseinanderliegende Änderungen großer Texte stückweise zwischen
/// Zeilen, die auf beiden Seiten nur einmal vorkommen) und eine lesbare
/// Ausgabe „Zeile n:“ bzw. „ab Zeile n:“ mit "- " alt und "+ " neu. Wer die Zeilen wie trennt, entscheidet der Aufrufer
/// (TTextLines.SplitLines oder SplitKeepingBreaks). Unified liefert dieselben
/// Blöcke als vereinigten Diff wie "diff -u" (#1358).</remarks>
unit Atlas.Text.Diff;

interface

uses
  Atlas.Text.Diff.Contract;

type
  /// <summary>Geänderter Zeilenblock, auch für Aufrufer, die nur diese Unit einbinden.</summary>
  TTextLineHunk = Atlas.Text.Diff.Contract.TTextLineHunk;

  /// <summary>Überschriften der Blöcke von ChangedLines in der Sprache des Aufrufers; %d ist die Zeilennummer
  /// ab 1.</summary>
  TTextDiffLabels = record
    /// <summary>Eine geänderte Zeile bei gleicher Zeilenzahl, etwa „Zeile %d:“.</summary>
    Line: string;
    /// <summary>Beginn des geänderten Blocks, etwa „ab Zeile %d:“.</summary>
    FromLine: string;
  end;

  TTextDiff = class
  public const
    /// <summary>Größte Fläche (Zeilen alt × neu) für den genauen Vergleich der Mitte bzw. eines Stücks davon.
    /// </summary>
    cMaxCells = 4000000;
  public
    /// <summary>Anzahl gleicher Zeilen am Anfang und (ohne Überlappung mit dem Anfang) am Ende.</summary>
    class procedure CommonPrefixSuffix(const AOld, ANew: TArray<string>; out APrefix, ASuffix: Integer); overload;
      static;
    /// <summary>Wie oben für die durch LF getrennten Zeilen von AOld und ANew, ohne die Texte in Zeilen zu
    /// zerlegen (große Units: bei jeder Änderung). AOldCount und ANewCount: Zeilen, also LF + 1.</summary>
    class procedure CommonPrefixSuffix(const AOld, ANew: string; out APrefix, ASuffix, AOldCount,
      ANewCount: Integer); overload; static;
    /// <summary>Geänderte Blöcke von AOld nach ANew, aufsteigend, dazwischen je mindestens eine gleiche Zeile (LCS der
    /// Mitte). Ist die Mitte größer als cMaxCells, teilen Zeilen sie auf, die auf beiden Seiten genau einmal vorkommen,
    /// und jedes Stück wird für sich verglichen; ein Stück über der Grenze ohne solche Zeilen vergleicht
    /// TTextLinearDiff.</summary>
    class function Hunks(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>; static;
    /// <summary>Bei gleicher Zeilenzahl je geänderte Zeile ALabels.Line, "- alt", "+ neu"; sonst
    /// ALabels.FromLine und der geänderte Block. Höchstens AMaxLines Einträge, dann "…". Leer, wenn gleich.
    /// </summary>
    class function ChangedLines(const AOld, ANew: TArray<string>; const ALabels: TTextDiffLabels;
      AMaxLines: Integer): TArray<string>; overload; static;
    /// <summary>Wie oben, ohne Begrenzung.</summary>
    class function ChangedLines(const AOld, ANew: TArray<string>; const ALabels: TTextDiffLabels): TArray<string>;
      overload; static;
    /// <summary>Vereinigter Diff (#1358): "--- AOldName", "+++ ANewName" und je Block "@@ -a,b +c,d @@" mit
    /// AContext Zeilen Umgebung; Blöcke, deren Umgebung sich berührt, werden zusammengefasst. Leer, wenn gleich.
    /// </summary>
    class function Unified(const AOldName, ANewName: string; const AOld, ANew: TArray<string>;
      AContext: Integer): TArray<string>; static;
    /// <summary>Kopf "@@ -a,b +c,d @@" eines Blocks wie in Unified: Starts 0-basiert, ausgegeben ab 1; ein leerer
    /// Bereich nennt die Zeile davor (#898).</summary>
    class function HunkHeader(AOldStart, AOldCount, ANewStart, ANewCount: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Text.Diff.Linear;

const
  /// <summary>Platz, um den die Ergebniszeilen mindestens wachsen.</summary>
  cLineGrowth = 8;

/// <summary>Beide Texte ganz.</summary>
function WholeRange(const AOld, ANew: TArray<string>): TTextLineHunk;
begin
  Result.OldStart := 0;
  Result.OldCount := Length(AOld);
  Result.NewStart := 0;
  Result.NewCount := Length(ANew);
end;

/// <summary>Lässt in ARange gleiche Zeilen am Anfang und danach am Ende weg.</summary>
procedure TrimRange(const AOld, ANew: TArray<string>; var ARange: TTextLineHunk);
begin
  while (ARange.OldCount > 0) and (ARange.NewCount > 0) and (AOld[ARange.OldStart] = ANew[ARange.NewStart]) do
  begin
    Inc(ARange.OldStart);
    Inc(ARange.NewStart);
    Dec(ARange.OldCount);
    Dec(ARange.NewCount);
  end;
  while (ARange.OldCount > 0) and (ARange.NewCount > 0) and
    (AOld[ARange.OldStart + ARange.OldCount - 1] = ANew[ARange.NewStart + ARange.NewCount - 1]) do
  begin
    Dec(ARange.OldCount);
    Dec(ARange.NewCount);
  end;
end;

{ TTextDiff }

class procedure TTextDiff.CommonPrefixSuffix(const AOld, ANew: TArray<string>; out APrefix, ASuffix: Integer);
var
  mRange: TTextLineHunk;
begin
  mRange := WholeRange(AOld, ANew);
  TrimRange(AOld, ANew, mRange);
  APrefix := mRange.OldStart;
  ASuffix := Length(AOld) - APrefix - mRange.OldCount;
end;

/// <summary>Anzahl LF in AText[AFrom..ATo] (1-basiert, einschließlich).</summary>
function CountLineFeeds(const AText: string; AFrom, ATo: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := AFrom to ATo do
  begin
    if AText[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Endet bei AIndex (1-basiert, letztes Zeichen davor) eine Zeile: Textende oder LF dahinter?</summary>
function LineEndsAfter(const AText: string; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= Length(AText)) or (AText[AIndex + 1] = #10);
end;

/// <summary>Beginnt bei AIndex (1-basiert) eine Zeile: Textanfang oder LF davor?</summary>
function LineStartsAt(const AText: string; AIndex: Integer): Boolean;
begin
  Result := (AIndex <= 1) or (AText[AIndex - 1] = #10);
end;

class procedure TTextDiff.CommonPrefixSuffix(const AOld, ANew: string; out APrefix, ASuffix, AOldCount,
  ANewCount: Integer);
var
  mSame, mTail, mLimit: Integer;
begin
  AOldCount := CountLineFeeds(AOld, 1, Length(AOld)) + 1;
  ANewCount := CountLineFeeds(ANew, 1, Length(ANew)) + 1;
  // Gleiche Zeichen am Anfang: Jedes LF darin schließt eine gleiche Zeile; die angefangene ist gleich, wenn
  // sie in beiden Texten hier endet.
  mLimit := Min(Length(AOld), Length(ANew));
  mSame := 0;
  while (mSame < mLimit) and (AOld[mSame + 1] = ANew[mSame + 1]) do
  begin
    Inc(mSame);
  end;
  APrefix := CountLineFeeds(AOld, 1, mSame);
  if LineEndsAfter(AOld, mSame) and LineEndsAfter(ANew, mSame) then
  begin
    Inc(APrefix);
  end;
  APrefix := Min(APrefix, Min(AOldCount, ANewCount));
  // Gleiche Zeichen am Ende entsprechend, ohne Überlappung mit dem Anfang in Zeilen.
  mTail := 0;
  while (mTail < mLimit) and (AOld[Length(AOld) - mTail] = ANew[Length(ANew) - mTail]) do
  begin
    Inc(mTail);
  end;
  ASuffix := CountLineFeeds(AOld, Length(AOld) - mTail + 1, Length(AOld));
  if LineStartsAt(AOld, Length(AOld) - mTail + 1) and LineStartsAt(ANew, Length(ANew) - mTail + 1) then
  begin
    Inc(ASuffix);
  end;
  ASuffix := Min(ASuffix, Min(AOldCount - APrefix, ANewCount - APrefix));
end;

type
  /// <summary>Schritt auf dem Weg durch ein Stück: gleiche Zeile, Zeile nur alt, Zeile nur neu.</summary>
  TDiffStep = (Same, OldOnly, NewOnly);

  /// <summary>Längste gemeinsame Teilfolge eines Stücks (ohne gleichen Anfang und gleiches Ende).</summary>
  TDiffTable = record
    OldLines, NewLines: TArray<string>;
    Range: TTextLineHunk;
    /// <summary>Von hinten: Table[Row * (NewCount + 1) + Column] für die Zeilen ab Row und Column im Stück.</summary>
    Table: TArray<Integer>;
    procedure Build;
    function Cell(ARow, AColumn: Integer): Integer;
    function Step(ARow, AColumn: Integer): TDiffStep;
  end;

  /// <summary>Zeile, die in einem Stück auf beiden Seiten genau einmal vorkommt.</summary>
  TLineAnchor = record
    OldLine, NewLine: Integer;
  end;

  /// <summary>Wie oft und wo eine Zeile in einem Stück vorkommt.</summary>
  TLineUse = record
    OldCount, NewCount: Integer;
    /// <summary>Letzte Stelle im neuen Text.</summary>
    NewLine: Integer;
  end;

  /// <summary>Vergleicht zwei Zeilenfolgen Stück für Stück und sammelt die geänderten Blöcke, aufsteigend.</summary>
  TLineComparison = record
    OldLines, NewLines: TArray<string>;
    /// <summary>Gesammelte Blöcke; gültig sind die ersten Count.</summary>
    Hunks: TArray<TTextLineHunk>;
    Count: Integer;
    /// <summary>Hängt AHunk an.</summary>
    procedure Add(const AHunk: TTextLineHunk);
    /// <summary>Zeilen, die in ARange auf beiden Seiten genau einmal vorkommen, nach der alten Zeile.</summary>
    function UniqueLines(const ARange: TTextLineHunk): TArray<TLineAnchor>;
    /// <summary>Vergleicht ARange; zu groß für den genauen Vergleich, zwischen den Ankern.</summary>
    procedure Compare(const ARange: TTextLineHunk);
    /// <summary>Vergleicht ARange über die längste gemeinsame Teilfolge.</summary>
    procedure CompareExactly(const ARange: TTextLineHunk);
    /// <summary>Vergleicht ARange, zu groß für den genauen Vergleich und ohne Anker, mit TTextLinearDiff.</summary>
    procedure CompareLinear(const ARange: TTextLineHunk);
    /// <summary>Vergleicht die Stücke von ARange vor, zwischen und hinter den Ankern AAnchors.</summary>
    procedure CompareBetween(const ARange: TTextLineHunk; const AAnchors: TArray<TLineAnchor>);
  end;

{ TDiffTable }

procedure TDiffTable.Build;
var
  mRow, mColumn: Integer;
begin
  Table := nil;
  SetLength(Table, (Range.OldCount + 1) * (Range.NewCount + 1));
  for mRow := Range.OldCount - 1 downto 0 do
  begin
    for mColumn := Range.NewCount - 1 downto 0 do
    begin
      if OldLines[Range.OldStart + mRow] = NewLines[Range.NewStart + mColumn] then
      begin
        Table[mRow * (Range.NewCount + 1) + mColumn] := Cell(mRow + 1, mColumn + 1) + 1;
      end
      else
      begin
        Table[mRow * (Range.NewCount + 1) + mColumn] := Max(Cell(mRow + 1, mColumn), Cell(mRow, mColumn + 1));
      end;
    end;
  end;
end;

function TDiffTable.Cell(ARow, AColumn: Integer): Integer;
begin
  Result := Table[ARow * (Range.NewCount + 1) + AColumn];
end;

function TDiffTable.Step(ARow, AColumn: Integer): TDiffStep;
begin
  if (ARow < Range.OldCount) and (AColumn < Range.NewCount) and
    (OldLines[Range.OldStart + ARow] = NewLines[Range.NewStart + AColumn]) then
  begin
    Result := TDiffStep.Same;
  end
  else if (AColumn = Range.NewCount) or
    ((ARow < Range.OldCount) and (Cell(ARow + 1, AColumn) >= Cell(ARow, AColumn + 1))) then
  begin
    Result := TDiffStep.OldOnly;
  end
  else
  begin
    Result := TDiffStep.NewOnly;
  end;
end;

/// <summary>Längste Folge aus AAnchors (nach OldLine aufsteigend), in der auch NewLine aufsteigt.</summary>
function LongestRising(const AAnchors: TArray<TLineAnchor>): TArray<TLineAnchor>;
var
  mEnds, mPrevious: TArray<Integer>;
  mIndex, mLength, mLow, mHigh, mMiddle: Integer;
begin
  // mEnds[N]: Anker mit der kleinsten NewLine, an dem eine Folge aus N + 1 Ankern endet.
  mEnds := nil;
  mPrevious := nil;
  SetLength(mEnds, Length(AAnchors));
  SetLength(mPrevious, Length(AAnchors));
  mLength := 0;
  for mIndex := 0 to High(AAnchors) do
  begin
    mLow := 0;
    mHigh := mLength;
    while mLow < mHigh do
    begin
      mMiddle := (mLow + mHigh) div 2;
      if AAnchors[mEnds[mMiddle]].NewLine < AAnchors[mIndex].NewLine then
      begin
        mLow := mMiddle + 1;
      end
      else
      begin
        mHigh := mMiddle;
      end;
    end;
    mPrevious[mIndex] := -1;
    if mLow > 0 then
    begin
      mPrevious[mIndex] := mEnds[mLow - 1];
    end;
    mEnds[mLow] := mIndex;
    mLength := Max(mLength, mLow + 1);
  end;
  Result := nil;
  SetLength(Result, mLength);
  if mLength > 0 then
  begin
    mIndex := mEnds[mLength - 1];
    for mLow := mLength - 1 downto 0 do
    begin
      Result[mLow] := AAnchors[mIndex];
      mIndex := mPrevious[mIndex];
    end;
  end;
end;

/// <summary>Ist ARange zu groß für den genauen Vergleich?</summary>
function TooLarge(const ARange: TTextLineHunk): Boolean;
begin
  Result := Int64(ARange.OldCount + 1) * (ARange.NewCount + 1) > TTextDiff.cMaxCells;
end;

{ TLineComparison }

procedure TLineComparison.Add(const AHunk: TTextLineHunk);
begin
  if Count = Length(Hunks) then
  begin
    SetLength(Hunks, Count * 2 + cLineGrowth);
  end;
  Hunks[Count] := AHunk;
  Inc(Count);
end;

function TLineComparison.UniqueLines(const ARange: TTextLineHunk): TArray<TLineAnchor>;
var
  mUses: TDictionary<string, TLineUse>;
  mUse: TLineUse;
  mLine, mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Min(ARange.OldCount, ARange.NewCount));
  mCount := 0;
  mUses := TDictionary<string, TLineUse>.Create(ARange.OldCount);
  try
    for mLine := ARange.OldStart to ARange.OldStart + ARange.OldCount - 1 do
    begin
      if not mUses.TryGetValue(OldLines[mLine], mUse) then
      begin
        mUse := Default(TLineUse);
      end;
      Inc(mUse.OldCount);
      mUses.AddOrSetValue(OldLines[mLine], mUse);
    end;
    for mLine := ARange.NewStart to ARange.NewStart + ARange.NewCount - 1 do
    begin
      if mUses.TryGetValue(NewLines[mLine], mUse) then
      begin
        Inc(mUse.NewCount);
        mUse.NewLine := mLine;
        mUses.AddOrSetValue(NewLines[mLine], mUse);
      end;
    end;
    for mLine := ARange.OldStart to ARange.OldStart + ARange.OldCount - 1 do
    begin
      if mUses.TryGetValue(OldLines[mLine], mUse) and (mUse.OldCount = 1) and (mUse.NewCount = 1) then
      begin
        Result[mCount].OldLine := mLine;
        Result[mCount].NewLine := mUse.NewLine;
        Inc(mCount);
      end;
    end;
  finally
    mUses.Free;
  end;
  SetLength(Result, mCount);
end;

procedure TLineComparison.Compare(const ARange: TTextLineHunk);
var
  mRange: TTextLineHunk;
  mAnchors: TArray<TLineAnchor>;
begin
  mRange := ARange;
  TrimRange(OldLines, NewLines, mRange);
  if (mRange.OldCount > 0) and (mRange.NewCount > 0) and not TooLarge(mRange) then
  begin
    CompareExactly(mRange);
  end
  else if (mRange.OldCount > 0) and (mRange.NewCount > 0) then
  begin
    mAnchors := LongestRising(UniqueLines(mRange));
    if mAnchors = nil then
    begin
      CompareLinear(mRange);
    end
    else
    begin
      CompareBetween(mRange, mAnchors);
    end;
  end
  else if (mRange.OldCount > 0) or (mRange.NewCount > 0) then
  begin
    // Nur auf einer Seite etwas: ein Block.
    Add(mRange);
  end;
end;

procedure TLineComparison.CompareLinear(const ARange: TTextLineHunk);
var
  mHunk, mMoved: TTextLineHunk;
begin
  for mHunk in TTextLinearDiff.Hunks(Copy(OldLines, ARange.OldStart, ARange.OldCount),
    Copy(NewLines, ARange.NewStart, ARange.NewCount)) do
  begin
    mMoved := mHunk;
    Inc(mMoved.OldStart, ARange.OldStart);
    Inc(mMoved.NewStart, ARange.NewStart);
    Add(mMoved);
  end;
end;

procedure TLineComparison.CompareBetween(const ARange: TTextLineHunk; const AAnchors: TArray<TLineAnchor>);
var
  mAnchor: TLineAnchor;
  mPart: TTextLineHunk;
begin
  mPart := ARange;
  for mAnchor in AAnchors do
  begin
    mPart.OldCount := mAnchor.OldLine - mPart.OldStart;
    mPart.NewCount := mAnchor.NewLine - mPart.NewStart;
    Compare(mPart);
    mPart.OldStart := mAnchor.OldLine + 1;
    mPart.NewStart := mAnchor.NewLine + 1;
  end;
  mPart.OldCount := ARange.OldStart + ARange.OldCount - mPart.OldStart;
  mPart.NewCount := ARange.NewStart + ARange.NewCount - mPart.NewStart;
  Compare(mPart);
end;

procedure TLineComparison.CompareExactly(const ARange: TTextLineHunk);
var
  mTable: TDiffTable;
  mHunk: TTextLineHunk;
  mRow, mColumn: Integer;
  mStep: TDiffStep;
begin
  mTable := Default(TDiffTable);
  mTable.OldLines := OldLines;
  mTable.NewLines := NewLines;
  mTable.Range := ARange;
  mTable.Build;
  mRow := 0;
  mColumn := 0;
  while (mRow < ARange.OldCount) or (mColumn < ARange.NewCount) do
  begin
    mHunk.OldStart := ARange.OldStart + mRow;
    mHunk.NewStart := ARange.NewStart + mColumn;
    // Alles bis zur nächsten gleichen Zeile ist ein Block.
    repeat
      mStep := TDiffStep.Same;
      if (mRow < ARange.OldCount) or (mColumn < ARange.NewCount) then
      begin
        mStep := mTable.Step(mRow, mColumn);
      end;
      if mStep = TDiffStep.OldOnly then
      begin
        Inc(mRow);
      end
      else if mStep = TDiffStep.NewOnly then
      begin
        Inc(mColumn);
      end;
    until mStep = TDiffStep.Same;
    mHunk.OldCount := ARange.OldStart + mRow - mHunk.OldStart;
    mHunk.NewCount := ARange.NewStart + mColumn - mHunk.NewStart;
    if (mHunk.OldCount > 0) or (mHunk.NewCount > 0) then
    begin
      Add(mHunk);
    end;
    // Die gleiche Zeile; am Ende steht keine mehr.
    Inc(mRow);
    Inc(mColumn);
  end;
end;

{ TTextDiff }

class function TTextDiff.Hunks(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>;
var
  mComparison: TLineComparison;
begin
  mComparison := Default(TLineComparison);
  mComparison.OldLines := AOld;
  mComparison.NewLines := ANew;
  mComparison.Compare(WholeRange(AOld, ANew));
  SetLength(mComparison.Hunks, mComparison.Count);
  Result := mComparison.Hunks;
end;

class function TTextDiff.ChangedLines(const AOld, ANew: TArray<string>; const ALabels: TTextDiffLabels;
  AMaxLines: Integer): TArray<string>;
var
  mPrefix, mSuffix, mIndex, mCount: Integer;
  mFull: Boolean;

  procedure Add(const AText: string);
  begin
    if mFull then
    begin
      Exit;
    end;
    if (AMaxLines >= 0) and (mCount >= AMaxLines) then
    begin
      // Begrenzung erreicht: einmal "…", danach nichts mehr.
      mFull := True;
      if mCount = Length(Result) then
      begin
        SetLength(Result, mCount * 2 + 1);
      end;
      Result[mCount] := '…';
      Inc(mCount);
      Exit;
    end;
    if mCount = Length(Result) then
    begin
      SetLength(Result, mCount * 2 + cLineGrowth);
    end;
    Result[mCount] := AText;
    Inc(mCount);
  end;

begin
  Result := nil;
  mCount := 0;
  mFull := False;
  CommonPrefixSuffix(AOld, ANew, mPrefix, mSuffix);
  if (mPrefix = Length(AOld)) and (mPrefix = Length(ANew)) then
  begin
    Exit;
  end;
  if Length(AOld) = Length(ANew) then
  begin
    // Gleiche Zeilenzahl (z. B. Umbenennen): nur die geänderten Zeilen.
    for mIndex := mPrefix to High(AOld) - mSuffix do
    begin
      if AOld[mIndex] <> ANew[mIndex] then
      begin
        Add(Format(ALabels.Line, [mIndex + 1]));
        Add('- ' + AOld[mIndex]);
        Add('+ ' + ANew[mIndex]);
      end;
    end;
  end
  else
  begin
    Add(Format(ALabels.FromLine, [mPrefix + 1]));
    for mIndex := mPrefix to High(AOld) - mSuffix do
    begin
      Add('- ' + AOld[mIndex]);
    end;
    for mIndex := mPrefix to High(ANew) - mSuffix do
    begin
      Add('+ ' + ANew[mIndex]);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TTextDiff.ChangedLines(const AOld, ANew: TArray<string>;
  const ALabels: TTextDiffLabels): TArray<string>;
begin
  Result := ChangedLines(AOld, ANew, ALabels, -1);
end;

/// <summary>Bereich im Kopf eines Blocks: Start ab 1 und Anzahl; ein leerer Bereich nennt die Zeile davor.</summary>
function UnifiedRange(AStart, ACount: Integer): string;
begin
  if ACount = 0 then
  begin
    Result := Format('%d,0', [AStart]);
  end
  else if ACount = 1 then
  begin
    Result := IntToStr(AStart + 1);
  end
  else
  begin
    Result := Format('%d,%d', [AStart + 1, ACount]);
  end;
end;

// Hängt ALines[AFrom..ATo - 1] mit Kennzeichen AMark an; Ergebnis ist die Zahl der Zeilen.
function AppendLines(var ABlock: TArray<string>; const AMark: string; const ALines: TArray<string>;
  AFrom, ATo: Integer): Integer;
var
  mLine: Integer;
begin
  for mLine := AFrom to ATo - 1 do
  begin
    ABlock := ABlock + [AMark + ALines[mLine]];
  end;
  Result := Max(ATo - AFrom, 0);
end;

// Letzter Block des Abschnitts ab AFirst: Folgeblöcke, deren Umgebung an die des vorigen stößt, gehören dazu.
function SectionEnd(const AHunks: TArray<TTextLineHunk>; AFirst, AContext: Integer): Integer;
begin
  Result := AFirst;
  while (Result < High(AHunks)) and
    (AHunks[Result + 1].OldStart - (AHunks[Result].OldStart + AHunks[Result].OldCount) <= 2 * AContext) do
  begin
    Inc(Result);
  end;
end;

class function TTextDiff.HunkHeader(AOldStart, AOldCount, ANewStart, ANewCount: Integer): string;
begin
  Result := Format('@@ -%s +%s @@', [UnifiedRange(AOldStart, AOldCount), UnifiedRange(ANewStart, ANewCount)]);
end;

class function TTextDiff.Unified(const AOldName, ANewName: string; const AOld, ANew: TArray<string>;
  AContext: Integer): TArray<string>;
var
  mHunks: TArray<TTextLineHunk>;
  mFirst, mLast, mIndex, mOldStart, mOldStop, mNewStart, mOldLine, mNewLine, mContext, mCount: Integer;
  mBlock: TArray<string>;
begin
  Result := nil;
  mHunks := Hunks(AOld, ANew);
  if Length(mHunks) = 0 then
  begin
    Exit;
  end;
  mContext := Max(AContext, 0);
  Result := ['--- ' + AOldName, '+++ ' + ANewName];
  mFirst := 0;
  while mFirst <= High(mHunks) do
  begin
    mLast := SectionEnd(mHunks, mFirst, mContext);
    mOldStart := Max(mHunks[mFirst].OldStart - mContext, 0);
    mNewStart := mHunks[mFirst].NewStart - (mHunks[mFirst].OldStart - mOldStart);
    mOldStop := Min(mHunks[mLast].OldStart + mHunks[mLast].OldCount + mContext, Length(AOld));
    mBlock := nil;
    mOldLine := mOldStart;
    mNewLine := mNewStart;
    for mIndex := mFirst to mLast do
    begin
      mCount := AppendLines(mBlock, ' ', AOld, mOldLine, mHunks[mIndex].OldStart);
      Inc(mOldLine, mCount);
      Inc(mNewLine, mCount);
      Inc(mOldLine, AppendLines(mBlock, '-', AOld, mOldLine, mHunks[mIndex].OldStart + mHunks[mIndex].OldCount));
      Inc(mNewLine, AppendLines(mBlock, '+', ANew, mNewLine, mHunks[mIndex].NewStart + mHunks[mIndex].NewCount));
    end;
    mCount := AppendLines(mBlock, ' ', AOld, mOldLine, mOldStop);
    Inc(mNewLine, mCount);
    Result := Result + [HunkHeader(mOldStart, mOldStop - mOldStart, mNewStart, mNewLine - mNewStart)] + mBlock;
    mFirst := mLast + 1;
  end;
end;

end.
