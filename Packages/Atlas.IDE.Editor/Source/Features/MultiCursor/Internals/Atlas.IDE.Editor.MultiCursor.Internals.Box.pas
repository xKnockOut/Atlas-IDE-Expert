/// <summary>Rahmen mit Alt+Ziehen bzw. Alt+Umschalt+Pfeilen: aus dem Rahmen werden Marken, je Zeile eine.</summary>
/// <remarks>
/// Rahmen mit Alt+Ziehen bzw. Alt+Umschalt+Pfeilen (#2290), ohne Open Tools API: Aus dem Rahmen werden Marken, je
/// überstrichener Zeile eine, von oben nach unten ([0] = Hauptmarke). Anker an der Startspalte, Marke an der
/// Stopspalte, also an der Maus; ein Rahmen der Breite 0 setzt Marken ohne Markierung. Spalten sind
/// Anzeigespalten (Atlas.IDE.Editor.MultiCursor.Internals.Columns). Zeilen, die die linke Kante nicht erreichen,
/// bekommen eine Marke am Zeilenende oder keine (TAtlasBoxShortLines).</remarks>
unit Atlas.IDE.Editor.MultiCursor.Internals.Box;

interface

uses
  Atlas.IDE.Editor.MultiCursor.Contract;

type
  TAtlasCaretBoxes = record
  public
    /// <summary>Marken zum Rahmen ABox; ALines sind die Zeilen ABox.TopLine bis ABox.BottomLine (fehlende zählen
    /// als leer). Leer, wenn jede Zeile übersprungen wird.</summary>
    class function Carets(const ALines: TArray<string>; const ABox: TAtlasCaretBox; ATabWidth: Integer;
      AShortLines: TAtlasBoxShortLines): TAtlasCarets; static;
    /// <summary>Stop von ABox um eine Zeile bzw. Spalte verschoben (Left, Right, Up, Down; andere Bewegungen
    /// ändern nichts), Zeilen in 0 bis ALineCount - 1, Spalten ab 0.</summary>
    class function Moved(const ABox: TAtlasCaretBox; AMove: TAtlasCaretMove; ALineCount: Integer): TAtlasCaretBox;
      static;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Editor.MultiCursor.Internals.Columns;

/// <summary>Marke der Zeile ALine (Text AText) im Rahmen; False, wenn die Zeile übersprungen wird.</summary>
function LineCaret(const AText: string; ALine: Integer; const ABox: TAtlasCaretBox; ATabWidth: Integer;
  AShortLines: TAtlasBoxShortLines; out ACaret: TAtlasCaret): Boolean;
begin
  if TAtlasCaretColumns.Width(AText, ATabWidth) < Min(ABox.StartColumn, ABox.StopColumn) then
  begin
    ACaret := TAtlasCaret.At(ALine, Length(AText));
    Result := AShortLines = TAtlasBoxShortLines.LineEnd;
    Exit;
  end;
  ACaret := TAtlasCaret.Range(ALine, TAtlasCaretColumns.CharacterAt(AText, ABox.StartColumn, ATabWidth), ALine,
    TAtlasCaretColumns.CharacterAt(AText, ABox.StopColumn, ATabWidth));
  Result := True;
end;

{ TAtlasCaretBoxes }

class function TAtlasCaretBoxes.Carets(const ALines: TArray<string>; const ABox: TAtlasCaretBox;
  ATabWidth: Integer; AShortLines: TAtlasBoxShortLines): TAtlasCarets;
var
  mIndex, mCount: Integer;
  mText: string;
  mCaret: TAtlasCaret;
begin
  Result := nil;
  SetLength(Result, ABox.BottomLine - ABox.TopLine + 1);
  mCount := 0;
  for mIndex := 0 to High(Result) do
  begin
    mText := '';
    if mIndex < Length(ALines) then
    begin
      mText := ALines[mIndex];
    end;
    if LineCaret(mText, ABox.TopLine + mIndex, ABox, ATabWidth, AShortLines, mCaret) then
    begin
      Result[mCount] := mCaret;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasCaretBoxes.Moved(const ABox: TAtlasCaretBox; AMove: TAtlasCaretMove;
  ALineCount: Integer): TAtlasCaretBox;
begin
  Result := ABox;
  case AMove of
    TAtlasCaretMove.Left:
      Result.StopColumn := Max(0, ABox.StopColumn - 1);
    TAtlasCaretMove.Right:
      Result.StopColumn := ABox.StopColumn + 1;
    TAtlasCaretMove.Up:
      Result.StopLine := Max(0, ABox.StopLine - 1);
    TAtlasCaretMove.Down:
      Result.StopLine := Max(0, Min(ALineCount - 1, ABox.StopLine + 1));
  else
    // Pos1, Ende und Wortsprünge ändern den Rahmen nicht.
  end;
end;

end.
