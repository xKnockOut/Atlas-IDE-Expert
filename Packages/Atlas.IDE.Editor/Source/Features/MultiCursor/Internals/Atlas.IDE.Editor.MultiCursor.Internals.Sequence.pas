/// <summary>Fortlaufende Werte an allen Einfügemarken (#2559): ab einem Startwert mit Schritt, in wählbarem
/// Format.</summary>
/// <remarks>
/// Je Marke ein Wert in Textreihenfolge (auf Wunsch umgekehrt), ohne Open Tools API. Formate:
/// - 0, 00, 000 …: dezimal, mit führenden Nullen auf so viele Stellen;
/// - $0, $00 …: hexadezimal (nur Werte ab 0);
/// - A bzw. a: Buchstaben, 0 = A, 25 = Z, 26 = AA (nur Werte ab 0);
/// - ein Muster mit # (cProfile#, Item##): jede Folge von # wird der dezimale Wert mit so vielen Stellen.
/// Ein Überlauf über Int64 wird abgelehnt statt umgebrochen. Eingefügt wird wie beim Einfügen aus der
/// Zwischenablage: eine Zeile je Marke (PasteText).</remarks>
unit Atlas.IDE.Editor.MultiCursor.Internals.Sequence;

interface

type
  TAtlasCaretSequence = record
  public
    /// <summary>Text des Werts AValue im Format AFormat; False bei unbekanntem Format oder einem Wert, den das
    /// Format nicht kennt (negativ bei $ und Buchstaben).</summary>
    class function FormatValue(AValue: Int64; const AFormat: string; out AText: string): Boolean; static;
    /// <summary>ACount Werte ab AStart mit Schritt AStep im Format AFormat, mit AReverse vom letzten zum ersten;
    /// False bei Überlauf, unbekanntem Format oder ACount unter 1.</summary>
    class function Texts(ACount: Integer; AStart, AStep: Int64; const AFormat: string; AReverse: Boolean;
      out ATexts: TArray<string>): Boolean; static;
    /// <summary>ATexts als Text zum Einfügen: je Marke eine Zeile.</summary>
    class function PasteText(const ATexts: TArray<string>): string; static;
    /// <summary>Startwert und Schritt aus den Eingaben AStartText und AStepText (ganze Zahlen, auch $hex, Leerraum
    /// außen egal); False, wenn eine ungültig ist.</summary>
    class function Numbers(const AStartText, AStepText: string; out AStart, AStep: Int64): Boolean; static;
    /// <summary>Startwert aus dem markierten Text (ganze Zahl, auch $hex); bei mehreren Marken zählt die erste Zeile,
    /// also die Markierung der ersten Marke. False sonst.</summary>
    class function StartOf(const AText: string; out AStart: Int64): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  cLetters = 26;

/// <summary>ADigits links mit Nullen auf AWidth Stellen.</summary>
function Padded(const ADigits: string; AWidth: Integer): string;
begin
  Result := ADigits;
  if Length(Result) < AWidth then
  begin
    Result := StringOfChar('0', AWidth - Length(Result)) + Result;
  end;
end;

/// <summary>Dezimal mit AWidth Stellen, das Minus davor.</summary>
function Decimal(AValue: Int64; AWidth: Integer): string;
var
  mDigits: string;
begin
  mDigits := IntToStr(AValue);
  if AValue < 0 then
  begin
    Result := '-' + Padded(Copy(mDigits, 2, MaxInt), AWidth);
  end
  else
  begin
    Result := Padded(mDigits, AWidth);
  end;
end;

/// <summary>0 = A, 25 = Z, 26 = AA (bijektiv zur Basis 26).</summary>
function Letters(AValue: Int64; AFirst: Char): string;
var
  mRest: Int64;
begin
  Result := '';
  mRest := AValue;
  repeat
    Result := Char(Ord(AFirst) + mRest mod cLetters) + Result;
    mRest := mRest div cLetters - 1;
  until mRest < 0;
end;

function OnlyChar(const AText: string; AChar: Char): Boolean;
var
  mChar: Char;
begin
  Result := AText <> '';
  for mChar in AText do
  begin
    Result := Result and (mChar = AChar);
  end;
end;

/// <summary>Jede Folge von # in APattern durch AValue mit so vielen Stellen ersetzen.</summary>
function FillPattern(const APattern: string; AValue: Int64): string;
var
  mIndex, mRun: Integer;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(APattern) do
  begin
    mRun := 0;
    while (mIndex + mRun <= Length(APattern)) and (APattern[mIndex + mRun] = '#') do
    begin
      Inc(mRun);
    end;
    if mRun > 0 then
    begin
      Result := Result + Decimal(AValue, mRun);
      Inc(mIndex, mRun);
    end
    else
    begin
      Result := Result + APattern[mIndex];
      Inc(mIndex);
    end;
  end;
end;

/// <summary>AValue + AStep in AValue; False bei Überlauf.</summary>
function Advance(var AValue: Int64; AStep: Int64): Boolean;
begin
  Result := not (((AStep > 0) and (AValue > High(Int64) - AStep)) or ((AStep < 0) and (AValue < Low(Int64) - AStep)));
  if Result then
  begin
    AValue := AValue + AStep;
  end;
end;

{ TAtlasCaretSequence }

class function TAtlasCaretSequence.FormatValue(AValue: Int64; const AFormat: string; out AText: string): Boolean;
begin
  AText := '';
  Result := True;
  if Pos('#', AFormat) > 0 then
  begin
    AText := FillPattern(AFormat, AValue);
  end
  else if OnlyChar(AFormat, '0') then
  begin
    AText := Decimal(AValue, Length(AFormat));
  end
  else if StartsStr('$', AFormat) and OnlyChar(Copy(AFormat, 2, MaxInt), '0') and (AValue >= 0) then
  begin
    AText := '$' + Padded(IntToHex(AValue, 1), Length(AFormat) - 1);
  end
  else if ((AFormat = 'A') or (AFormat = 'a')) and (AValue >= 0) then
  begin
    AText := Letters(AValue, AFormat[1]);
  end
  else
  begin
    Result := False;
  end;
end;

class function TAtlasCaretSequence.Texts(ACount: Integer; AStart, AStep: Int64; const AFormat: string;
  AReverse: Boolean; out ATexts: TArray<string>): Boolean;
var
  mIndex, mSlot: Integer;
  mValue: Int64;
begin
  ATexts := nil;
  Result := ACount > 0;
  if not Result then
  begin
    Exit;
  end;
  SetLength(ATexts, ACount);
  mValue := AStart;
  for mIndex := 0 to ACount - 1 do
  begin
    mSlot := mIndex;
    if AReverse then
    begin
      mSlot := ACount - 1 - mIndex;
    end;
    Result := ((mIndex = 0) or Advance(mValue, AStep)) and FormatValue(mValue, AFormat, ATexts[mSlot]);
    if not Result then
    begin
      ATexts := nil;
      Exit;
    end;
  end;
end;

class function TAtlasCaretSequence.PasteText(const ATexts: TArray<string>): string;
begin
  Result := string.Join(#13#10, ATexts);
end;

class function TAtlasCaretSequence.Numbers(const AStartText, AStepText: string; out AStart, AStep: Int64): Boolean;
begin
  AStep := 0;
  Result := TryStrToInt64(Trim(AStartText), AStart) and TryStrToInt64(Trim(AStepText), AStep);
end;

class function TAtlasCaretSequence.StartOf(const AText: string; out AStart: Int64): Boolean;
var
  mBreak: Integer;
  mFirst: string;
begin
  mFirst := AText;
  mBreak := mFirst.IndexOfAny([#13, #10]);
  if mBreak >= 0 then
  begin
    mFirst := mFirst.Substring(0, mBreak);
  end;
  Result := TryStrToInt64(Trim(mFirst), AStart);
  if not Result then
  begin
    AStart := 0;
  end;
end;

end.
