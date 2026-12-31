/// <summary>Schreibweise beim Ersetzen erhalten: Der Ersatz übernimmt die Schreibweise des Treffers.</summary>
/// <remarks>
/// Schreibweise beim Ersetzen erhalten (#2285, Schalter „AB“ der Suchleiste), ohne VCL und Open Tools API.
/// Der Ersatz übernimmt die Schreibweise des Treffers:
/// - Treffer ganz groß (mindestens zwei Buchstaben, `PAINTER`) → Ersatz ganz groß (`RENDERER`),
/// - Treffer beginnt groß (`Painter`, auch ein einzelner großer Buchstabe) → Ersatz beginnt groß,
/// - sonst bleibt der Ersatz, wie er getippt wurde.
/// Haben Treffer und Ersatz gleich viele Teile, getrennt durch `-` oder `_`, gilt die Regel je Teil
/// (`PAINTER_margin` mit `renderer_edge` → `RENDERER_edge`). CamelCase innerhalb eines Teils bleibt
/// unberührt, wie in Visual Studio. Buchstaben sind Zeichen mit Groß- und Kleinform (auch Umlaute).</remarks>
unit Atlas.IDE.Search.Find.Internals.PreserveCase;

interface

type
  TAtlasPreserveCase = class
  public
    /// <summary>AReplace in der Schreibweise von AFound.</summary>
    class function Apply(const AFound, AReplace: string): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  cSeparators: array[0..1] of Char = ('-', '_');

{$SCOPEDENUMS ON}
type
  TAtlasCaseShape = (AsTyped, Upper, Capital);
{$SCOPEDENUMS OFF}

function IsCased(AChar: Char): Boolean;
begin
  Result := string(AChar).ToUpper <> string(AChar).ToLower;
end;

function IsUpperChar(AChar: Char): Boolean;
begin
  Result := IsCased(AChar) and (string(AChar).ToUpper = string(AChar));
end;

/// <summary>Schreibweise eines Teils: ganz groß ab zwei Buchstaben, großer Anfang, sonst wie getippt.</summary>
function ShapeOf(const APart: string): TAtlasCaseShape;
var
  mChar: Char;
  mLetters: Integer;
  mFirstUpper, mAllUpper: Boolean;
begin
  mLetters := 0;
  mFirstUpper := False;
  mAllUpper := True;
  for mChar in APart do
  begin
    if not IsCased(mChar) then
    begin
      Continue;
    end;
    if mLetters = 0 then
    begin
      mFirstUpper := IsUpperChar(mChar);
    end;
    Inc(mLetters);
    mAllUpper := mAllUpper and IsUpperChar(mChar);
  end;
  Result := TAtlasCaseShape.AsTyped;
  if (mLetters >= 2) and mAllUpper then
  begin
    Result := TAtlasCaseShape.Upper;
  end
  else if mFirstUpper then
  begin
    Result := TAtlasCaseShape.Capital;
  end;
end;

/// <summary>Ersten Buchstaben groß, Rest wie getippt.</summary>
function Capitalized(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := 1 to Length(Result) do
  begin
    if IsCased(Result[mIndex]) then
    begin
      Result := Copy(Result, 1, mIndex - 1) + string(Result[mIndex]).ToUpper + Copy(Result, mIndex + 1, MaxInt);
      Exit;
    end;
  end;
end;

function ApplyShape(AShape: TAtlasCaseShape; const AText: string): string;
begin
  case AShape of
    TAtlasCaseShape.Upper:
      Result := AText.ToUpper;
    TAtlasCaseShape.Capital:
      Result := Capitalized(AText);
  else
    Result := AText;
  end;
end;

/// <summary>Teile und Trenner: Teile an geraden, Trenner an ungeraden Stellen.</summary>
function Pieces(const AText: string): TArray<string>;
var
  mIndex, mStart, mCount: Integer;

  procedure Add(const APiece: string);
  begin
    SetLength(Result, mCount + 1);
    Result[mCount] := APiece;
    Inc(mCount);
  end;

begin
  Result := nil;
  mCount := 0;
  mStart := 1;
  for mIndex := 1 to Length(AText) do
  begin
    if (AText[mIndex] = cSeparators[0]) or (AText[mIndex] = cSeparators[1]) then
    begin
      Add(Copy(AText, mStart, mIndex - mStart));
      Add(AText[mIndex]);
      mStart := mIndex + 1;
    end;
  end;
  Add(Copy(AText, mStart, MaxInt));
end;

{ TAtlasPreserveCase }

class function TAtlasPreserveCase.Apply(const AFound, AReplace: string): string;
var
  mFound, mReplace: TArray<string>;
  mIndex: Integer;
begin
  mFound := Pieces(AFound);
  mReplace := Pieces(AReplace);
  if (Length(mFound) = 1) or (Length(mFound) <> Length(mReplace)) then
  begin
    Result := ApplyShape(ShapeOf(AFound), AReplace);
    Exit;
  end;
  Result := '';
  for mIndex := 0 to High(mReplace) do
  begin
    if Odd(mIndex) then
    begin
      Result := Result + mReplace[mIndex];
    end
    else
    begin
      Result := Result + ApplyShape(ShapeOf(mFound[mIndex]), mReplace[mIndex]);
    end;
  end;
end;

end.
