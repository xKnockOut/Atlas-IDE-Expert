/// <summary>Vergleicht Zellen beim Sortieren einer Liste per Spaltenkopf: Zahlen, Zahlen mit Einheit und Größen nach
/// Wert, Text ohne Groß-/Kleinschreibung (#3878).</summary>
/// <remarks>
/// Vergleich der Zellen beim Sortieren einer Liste per Spaltenkopf (#3878),
/// aus TAtlasListView gelöst: Zahlen im Text zählen als Zahlen („9 %“ vor
/// „15 %“), Zahlen mit Einheit („1,7 MB“, „454 KB“, „12 ms“) als Werte, Größen
/// in Bytes; Zahlen stehen vor Text, damit der Vergleich transitiv bleibt.
/// SortedOrder ordnet die Zeilen einer Datenquelle (virtuelle Listen) stabil.</remarks>
unit Atlas.Vcl.Controls.ListView.Sort;

interface

uses
  Vcl.ComCtrls;

type
  /// <summary>Text der Zelle AColumn in Zeile ARow einer Datenquelle (für SortedOrder).</summary>
  TAtlasCellText = reference to function(ARow, AColumn: Integer): string;

  /// <summary>Vergleich und Reihenfolge der Zeilen beim Sortieren einer Liste.</summary>
  TAtlasListSort = class
  private
    /// <summary>Position hinter der Ziffernfolge ab AFrom.</summary>
    class function DigitsEnd(const AText: string; AFrom: Integer): Integer; static;
    /// <summary>Ziffernfolgen als Zahlen vergleichen (führende Nullen zählen nicht, ohne Überlauf).
    /// </summary>
    class function CompareDigits(const ALeft, ARight: string): Integer; static;
    /// <summary>Einheit am Ende einer Zahl als Faktor (Bytes, Sekunden, Prozent); False für unbekannte.</summary>
    class function UnitFactor(const AUnit: string; out AFactor: Double): Boolean; static;
  public
    /// <summary>Text der Zelle AColumn (0: Caption) von AItem; '' außerhalb.</summary>
    class function CellText(AItem: TListItem; AColumn: Integer): string; static;
    /// <summary>Vergleich wie im Explorer: Ziffernfolgen als Zahlen, sonst ohne Groß-/Kleinschreibung.</summary>
    class function CompareNatural(const ALeft, ARight: string): Integer; static;
    /// <summary>Zahl mit optionaler Einheit („1,7 MB“, „-3“, „12 ms“, „9 %“) als Wert in der Grundeinheit.
    /// </summary>
    class function TryParseQuantity(const AText: string; out AValue: Double): Boolean; static;
    /// <summary>Zellen vergleichen: beide Zahlen (mit Einheit) nach Wert, sonst CompareNatural.</summary>
    class function CompareCellTexts(const ALeft, ARight: string): Integer; static;
    /// <summary>Reihenfolge der Zeilen 0..ACount-1 einer Datenquelle nach Spalte AColumn wie beim Klick auf den
    /// Spaltenkopf; Gleichstand behält die bisherige Reihenfolge (für OnSortRequest virtueller Listen).</summary>
    class function SortedOrder(ACount: Integer; const ACell: TAtlasCellText; AColumn: Integer;
      ADescending: Boolean): TArray<Integer>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults;

class function TAtlasListSort.CellText(AItem: TListItem; AColumn: Integer): string;
begin
  Result := '';
  if AColumn = 0 then
  begin
    Result := AItem.Caption;
  end
  else if (AColumn > 0) and (AColumn <= AItem.SubItems.Count) then
  begin
    Result := AItem.SubItems[AColumn - 1];
  end;
end;


class function TAtlasListSort.DigitsEnd(const AText: string; AFrom: Integer): Integer;
begin
  Result := AFrom;
  while (Result <= Length(AText)) and CharInSet(AText[Result], ['0'..'9']) do
  begin
    Inc(Result);
  end;
end;

class function TAtlasListSort.CompareDigits(const ALeft, ARight: string): Integer;
var
  mLeft, mRight: string;
begin
  // Die längere Ziffernfolge ist die größere Zahl.
  mLeft := ALeft.TrimLeft(['0']);
  mRight := ARight.TrimLeft(['0']);
  Result := CompareValue(Length(mLeft), Length(mRight));
  if Result = 0 then
  begin
    Result := CompareStr(mLeft, mRight);
  end;
end;

class function TAtlasListSort.CompareNatural(const ALeft, ARight: string): Integer;
var
  mLeft, mRight, mLeftEnd, mRightEnd: Integer;
begin
  Result := 0;
  mLeft := 1;
  mRight := 1;
  while (Result = 0) and (mLeft <= Length(ALeft)) and (mRight <= Length(ARight)) do
  begin
    mLeftEnd := DigitsEnd(ALeft, mLeft);
    mRightEnd := DigitsEnd(ARight, mRight);
    if (mLeftEnd > mLeft) and (mRightEnd > mRight) then
    begin
      Result := CompareDigits(Copy(ALeft, mLeft, mLeftEnd - mLeft), Copy(ARight, mRight, mRightEnd - mRight));
      mLeft := mLeftEnd;
      mRight := mRightEnd;
    end
    else
    begin
      Result := AnsiCompareText(ALeft[mLeft], ARight[mRight]);
      Inc(mLeft);
      Inc(mRight);
    end;
  end;
  if Result = 0 then
  begin
    Result := CompareValue(Length(ALeft) - mLeft, Length(ARight) - mRight);
  end;
end;

class function TAtlasListSort.UnitFactor(const AUnit: string; out AFactor: Double): Boolean;
const
  cUnits: array[0..14] of string = ('', '%', 'B', 'BYTES', 'KB', 'KIB', 'MB', 'MIB', 'GB', 'GIB', 'TB', 'TIB',
    'MS', 'S', 'µS');
  cFactors: array[0..14] of Double = (1, 1, 1, 1, 1024.0, 1024.0, 1048576.0, 1048576.0, 1073741824.0,
    1073741824.0, 1099511627776.0, 1099511627776.0, 0.001, 1, 0.000001);
var
  mIndex: Integer;
begin
  AFactor := 1;
  for mIndex := Low(cUnits) to High(cUnits) do
  begin
    if SameText(AUnit, cUnits[mIndex]) then
    begin
      AFactor := cFactors[mIndex];
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Zahl mit Punkt und Komma in die Schreibweise mit Punkt als Dezimaltrenner; '' bei unklarer Form.
/// Kommen beide Zeichen vor, ist das letzte der Dezimaltrenner, das andere trennt Tausender. Kommt ein Zeichen
/// mehrfach vor, trennt es Tausender; einmal allein ist es der Dezimaltrenner.</summary>
function NormalizeNumber(const ANumber: string): string;
var
  mDecimal, mThousands: Char;
  mLastDot, mLastComma: Integer;
begin
  mLastDot := ANumber.LastIndexOf('.');
  mLastComma := ANumber.LastIndexOf(',');
  mDecimal := #0;
  mThousands := #0;
  if (mLastDot >= 0) and (mLastComma >= 0) then
  begin
    mDecimal := '.';
    mThousands := ',';
    if mLastComma > mLastDot then
    begin
      mDecimal := ',';
      mThousands := '.';
    end;
  end
  else if mLastDot >= 0 then
  begin
    mDecimal := '.';
    if ANumber.IndexOf('.') <> mLastDot then
    begin
      mDecimal := #0;
      mThousands := '.';
    end;
  end
  else if mLastComma >= 0 then
  begin
    mDecimal := ',';
    if ANumber.IndexOf(',') <> mLastComma then
    begin
      mDecimal := #0;
      mThousands := ',';
    end;
  end;
  Result := ANumber;
  if mThousands <> #0 then
  begin
    Result := Result.Replace(mThousands, '');
  end;
  if (mDecimal <> #0) and (Result.IndexOf(mDecimal) <> Result.LastIndexOf(mDecimal)) then
  begin
    Exit('');
  end;
  if mDecimal <> #0 then
  begin
    Result := Result.Replace(mDecimal, '.');
  end;
end;

class function TAtlasListSort.TryParseQuantity(const AText: string; out AValue: Double): Boolean;
var
  mText, mNumber: string;
  mPos, mStart: Integer;
  mFactor: Double;
  mSettings: TFormatSettings;
begin
  AValue := 0;
  Result := False;
  mText := AText.Trim;
  mPos := 1;
  if (mPos <= Length(mText)) and CharInSet(mText[mPos], ['-', '+']) then
  begin
    Inc(mPos);
  end;
  mStart := mPos;
  // Ziffern mit Punkt und Komma (#3878): Tausendertrenner in beiden Schreibweisen („1.234,5“, „1,234.5“).
  while (mPos <= Length(mText)) and CharInSet(mText[mPos], ['0'..'9', ',', '.']) do
  begin
    Inc(mPos);
  end;
  // Mindestens eine Ziffer, die Zahl endet nicht auf dem Trennzeichen.
  if (mPos = mStart) or not CharInSet(mText[mPos - 1], ['0'..'9']) or not CharInSet(mText[mStart], ['0'..'9']) then
  begin
    Exit;
  end;
  if not UnitFactor(Copy(mText, mPos, MaxInt).Trim, mFactor) then
  begin
    Exit;
  end;
  mNumber := NormalizeNumber(Copy(mText, 1, mPos - 1));
  if mNumber = '' then
  begin
    Exit;
  end;
  mSettings := TFormatSettings.Invariant;
  Result := TryStrToFloat(mNumber, AValue, mSettings);
  if Result then
  begin
    AValue := AValue * mFactor;
  end;
end;

class function TAtlasListSort.CompareCellTexts(const ALeft, ARight: string): Integer;
var
  mLeft, mRight: Double;
  mLeftNumber, mRightNumber: Boolean;
begin
  mLeftNumber := TryParseQuantity(ALeft, mLeft);
  mRightNumber := TryParseQuantity(ARight, mRight);
  // Zahlen immer vor Text, damit der Vergleich transitiv bleibt (#3878).
  if mLeftNumber <> mRightNumber then
  begin
    Result := 1;
    if mLeftNumber then
    begin
      Result := -1;
    end;
    Exit;
  end;
  if mLeftNumber then
  begin
    Result := CompareValue(mLeft, mRight);
    if Result <> 0 then
    begin
      Exit;
    end;
  end;
  Result := CompareNatural(ALeft, ARight);
end;

class function TAtlasListSort.SortedOrder(ACount: Integer; const ACell: TAtlasCellText; AColumn: Integer;
  ADescending: Boolean): TArray<Integer>;
var
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Max(0, ACount));
  SetLength(mKeys, Max(0, ACount));
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := mIndex;
    mKeys[mIndex] := ACell(mIndex, AColumn);
  end;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := CompareCellTexts(mKeys[ALeft], mKeys[ARight]);
      if ADescending then
      begin
        Result := -Result;
      end;
      if Result = 0 then
      begin
        // TArray.Sort ist nicht stabil.
        Result := CompareValue(ALeft, ARight);
      end;
    end));
end;

end.
