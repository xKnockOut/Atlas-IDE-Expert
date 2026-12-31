/// <summary>Stelle eines Szenarios im Text der Datei finden (Zeile und Spalte oder hinter dem n-ten Vorkommen eines
/// Textes).</summary>
/// <remarks>
/// Stelle eines Szenarios im Text der Datei finden (#3638): „Zeile und Spalte“ oder „hinter Text“ (der Cursor steht
/// direkt hinter dem n-ten Vorkommen eines Textes). Das Ergebnis zählt ab 0 wie die Open Tools API und der Server
/// (Zeile, Zeichenindex in der Zeile). Zeilenwechsel sind #13#10, #10 und #13. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.Places;

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasScenarioPlaces = class
  public
    /// <summary>Stelle APlace im Text AText als Zeile und Zeichenindex (beide ab 0). False ohne Stelle (None) und
    /// wenn sie nicht im Text liegt (Zeile oder Spalte hinter dem Ende, Text nicht oft genug vorhanden); ALine und
    /// ACharacter sind dann 0.</summary>
    class function Resolve(const APlace: TAtlasScenarioPlace; const AText: string; out ALine, ACharacter: Integer):
      Boolean; static;
    /// <summary>Zeile (ab 1) von Text hinter dem Vorkommen AOccurrence (ab 1) von AFind in AText; 0, wenn es
    /// nicht vorkommt. Für die Anzeige „Datei:Zeile“, ohne die Datei zu öffnen.</summary>
    class function LineOfText(const AText, AFind: string; AOccurrence: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Länge des Zeilenwechsels an der Stelle AIndex (ab 1) von AText; 0, wenn dort keiner beginnt.</summary>
function BreakLengthAt(const AText: string; AIndex: Integer): Integer;
begin
  Result := 0;
  if AText[AIndex] = #13 then
  begin
    Result := 1;
    if (AIndex < Length(AText)) and (AText[AIndex + 1] = #10) then
    begin
      Result := 2;
    end;
  end
  else if AText[AIndex] = #10 then
  begin
    Result := 1;
  end;
end;

/// <summary>Zeile und Zeichenindex (ab 0) des Zeichens an der Stelle AOffset (ab 0, höchstens Länge) von AText.
/// </summary>
procedure PositionOf(const AText: string; AOffset: Integer; out ALine, ACharacter: Integer);
var
  mIndex, mBreak, mLineStart: Integer;
begin
  ALine := 0;
  mLineStart := 0;
  mIndex := 1;
  while mIndex <= AOffset do
  begin
    mBreak := BreakLengthAt(AText, mIndex);
    if mBreak > 0 then
    begin
      Inc(ALine);
      Inc(mIndex, mBreak);
      mLineStart := mIndex - 1;
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
  ACharacter := AOffset - mLineStart;
end;

/// <summary>Stelle (ab 1) des Vorkommens AOccurrence (ab 1) von AFind in AText; 0 ohne.</summary>
function FindOccurrence(const AText, AFind: string; AOccurrence: Integer): Integer;
var
  mCount, mFrom: Integer;
begin
  Result := 0;
  if AFind = '' then
  begin
    Exit;
  end;
  mFrom := 1;
  for mCount := 1 to AOccurrence do
  begin
    Result := Pos(AFind, AText, mFrom);
    if Result = 0 then
    begin
      Exit;
    end;
    mFrom := Result + 1;
  end;
end;

/// <summary>Anfang (ab 1) der Zeile ALine (ab 0) von AText und ihre Länge ohne Zeilenwechsel; False, wenn der Text
/// weniger Zeilen hat.</summary>
function LineBounds(const AText: string; ALine: Integer; out AStart, ALength: Integer): Boolean;
var
  mIndex, mBreak, mLine: Integer;
begin
  AStart := 1;
  mLine := 0;
  mIndex := 1;
  while (mLine < ALine) and (mIndex <= Length(AText)) do
  begin
    mBreak := BreakLengthAt(AText, mIndex);
    if mBreak > 0 then
    begin
      Inc(mLine);
      Inc(mIndex, mBreak);
      AStart := mIndex;
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
  Result := mLine = ALine;
  mIndex := AStart;
  while (mIndex <= Length(AText)) and (BreakLengthAt(AText, mIndex) = 0) do
  begin
    Inc(mIndex);
  end;
  ALength := mIndex - AStart;
end;

{ TAtlasScenarioPlaces }

class function TAtlasScenarioPlaces.Resolve(const APlace: TAtlasScenarioPlace; const AText: string;
  out ALine, ACharacter: Integer): Boolean;
var
  mStart, mLength, mFound: Integer;
begin
  Result := False;
  ALine := 0;
  ACharacter := 0;
  case APlace.Kind of
    TAtlasScenarioPlaceKind.None:
      Exit;
    TAtlasScenarioPlaceKind.Position:
      begin
        if (APlace.Line < 1) or (APlace.Column < 1) or not LineBounds(AText, APlace.Line - 1, mStart, mLength) or
          (APlace.Column - 1 > mLength) then
        begin
          Exit;
        end;
        ALine := APlace.Line - 1;
        ACharacter := APlace.Column - 1;
        Result := True;
      end;
    TAtlasScenarioPlaceKind.AfterText:
      begin
        mFound := FindOccurrence(AText, APlace.Text, APlace.Occurrence);
        if mFound = 0 then
        begin
          Exit;
        end;
        PositionOf(AText, mFound - 1 + Length(APlace.Text), ALine, ACharacter);
        Result := True;
      end;
  end;
end;

class function TAtlasScenarioPlaces.LineOfText(const AText, AFind: string; AOccurrence: Integer): Integer;
var
  mFound, mLine, mCharacter: Integer;
begin
  Result := 0;
  mFound := FindOccurrence(AText, AFind, AOccurrence);
  if mFound > 0 then
  begin
    PositionOf(AText, mFound - 1 + Length(AFind), mLine, mCharacter);
    Result := mLine + 1;
  end;
end;

end.
