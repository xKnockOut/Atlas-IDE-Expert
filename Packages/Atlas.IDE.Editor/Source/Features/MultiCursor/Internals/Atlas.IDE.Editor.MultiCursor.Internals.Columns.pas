/// <summary>Anzeigespalten der Mehrfachmarken: Zeichenindex und Spalte einer Zeile ineinander umrechnen.</summary>
/// <remarks>
/// Anzeigespalten der Mehrfachmarken (#589, #2290), ohne Open Tools API: Zeichenindex und Spalte (beide 0-basiert)
/// einer Zeile ineinander umrechnen; ein Tab springt zur nächsten Tabulatorposition. Gebraucht für ↑/↓, Strg+Alt+↑/↓
/// (Atlas.IDE.Editor.MultiCursor.Internals.Carets) und den Rahmen
/// (Atlas.IDE.Editor.MultiCursor.Internals.Box).</remarks>
unit Atlas.IDE.Editor.MultiCursor.Internals.Columns;

interface

type
  TAtlasCaretColumns = record
  public
    /// <summary>Anzeigespalte (0-basiert, Tabs aufgelöst) vor dem Zeichen ACharacter.</summary>
    class function Display(const ALine: string; ACharacter, ATabWidth: Integer): Integer; static;
    /// <summary>Zeichenindex zur Anzeigespalte AColumn, höchstens das Zeilenende; eine Spalte mitten in einem Tab
    /// ergibt das Zeichen hinter dem Tab.</summary>
    class function CharacterAt(const ALine: string; AColumn, ATabWidth: Integer): Integer; static;
    /// <summary>Breite der Zeile in Anzeigespalten.</summary>
    class function Width(const ALine: string; ATabWidth: Integer): Integer; static;
  end;

implementation

uses
  System.Math;

function TabSize(ATabWidth: Integer): Integer;
begin
  Result := Max(1, ATabWidth);
end;

/// <summary>Spalte hinter dem Zeichen AChar, das an Spalte AColumn steht.</summary>
function NextColumn(AChar: Char; AColumn, ATabWidth: Integer): Integer;
begin
  if AChar = #9 then
  begin
    Result := (AColumn div TabSize(ATabWidth) + 1) * TabSize(ATabWidth);
  end
  else
  begin
    Result := AColumn + 1;
  end;
end;

{ TAtlasCaretColumns }

class function TAtlasCaretColumns.Display(const ALine: string; ACharacter, ATabWidth: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 1 to Min(ACharacter, Length(ALine)) do
  begin
    Result := NextColumn(ALine[mIndex], Result, ATabWidth);
  end;
end;

class function TAtlasCaretColumns.CharacterAt(const ALine: string; AColumn, ATabWidth: Integer): Integer;
var
  mColumn: Integer;
begin
  Result := 0;
  mColumn := 0;
  while (Result < Length(ALine)) and (mColumn < AColumn) do
  begin
    mColumn := NextColumn(ALine[Result + 1], mColumn, ATabWidth);
    Inc(Result);
  end;
end;

class function TAtlasCaretColumns.Width(const ALine: string; ATabWidth: Integer): Integer;
begin
  Result := Display(ALine, Length(ALine), ATabWidth);
end;

end.
