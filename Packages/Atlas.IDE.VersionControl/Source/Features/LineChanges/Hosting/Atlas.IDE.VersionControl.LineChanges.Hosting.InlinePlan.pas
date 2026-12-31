/// <summary>Rechnung des Inline-Diffs: alte Zeilen wie im Editor, Lage des Fensters, Kopfzeile und Bildlauf.</summary>
/// <remarks>
/// Inline-Diff der Änderungsmarken (#898), ohne VCL und Open Tools API. Der alte Stand steht in einem Fenster direkt
/// über dem Block, ohne den Text zu verschieben; passt er dort nicht hin, darunter. Was am Dateiende gelöscht wurde,
/// steht wenn möglich darunter. Alle Maße sind Pixel des Editorfensters.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.InlinePlan;

interface

uses
  System.Types,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Words;

type
  /// <summary>Zeile des alten Stands, wie der Editor sie zeigen würde.</summary>
  TAtlasInlineLine = record
    /// <summary>Text mit aufgelösten Tabs.</summary>
    Text: string;
    /// <summary>Geänderte Stellen in Text: X erstes Zeichen (0-basiert), Y hinter dem letzten.</summary>
    Marks: TArray<TPoint>;
  end;

  /// <summary>Platz für das Fenster des Inline-Diffs.</summary>
  TAtlasInlineRoom = record
    /// <summary>Codefläche des Editors ohne die Rinne.</summary>
    Area: TRect;
    /// <summary>Oberkante der ersten sichtbaren Zeile des Blocks.</summary>
    BlockTop: Integer;
    /// <summary>Unterkante der letzten sichtbaren Zeile des Blocks.</summary>
    BlockBottom: Integer;
    /// <summary>Am Dateiende gelöscht: Die alten Zeilen gehören hinter die letzte Zeile.</summary>
    AtEnd: Boolean;
    /// <summary>Höhe einer Editorzeile.</summary>
    RowHeight: Integer;
    /// <summary>Höhe der Kopfzeile samt Rahmen.</summary>
    HeaderHeight: Integer;
    /// <summary>Breite, die die Befehle der Kopfzeile mindestens brauchen.</summary>
    HeaderWidth: Integer;
    /// <summary>Zahl der alten Zeilen; 0 bei einem neuen Block.</summary>
    Rows: Integer;
  end;

  /// <summary>Lage des Fensters.</summary>
  TAtlasInlinePlace = record
    Bounds: TRect;
    /// <summary>So viele alte Zeilen sind auf einmal zu sehen; der Rest per Bildlauf.</summary>
    Rows: Integer;
  end;

  /// <summary>Rechnet für das Fenster des Inline-Diffs.</summary>
  TAtlasInlineDiffPlan = class
  public const
    /// <summary>So viele alte Zeilen zeigt das Fenster höchstens auf einmal.</summary>
    cMaxRows = 25;
  public
    /// <summary>Alte Zeilen AOld mit den geänderten Stellen AMarks, Tabs auf ATabWidth aufgelöst.</summary>
    class function Lines(const AOld: TArray<string>; const AMarks: TAtlasWordRanges;
      ATabWidth: Integer): TArray<TAtlasInlineLine>; static;
    /// <summary>Stellen aus AMarks in der Zeile AText, der Zeile ALine des Blocks, gezählt in Text mit aufgelösten
    /// Tabs: X erstes Zeichen (0-basiert), Y hinter dem letzten.</summary>
    class function Spans(const AText: string; const AMarks: TAtlasWordRanges;
      ALine, ATabWidth: Integer): TArray<TPoint>; static;
    /// <summary>Lage in ARoom: bündig über dem Block (mit AtEnd darunter), ohne Platz auf der anderen Seite, sonst
    /// gekürzt auf der Seite mit mehr Platz.</summary>
    class function Place(const ARoom: TAtlasInlineRoom): TAtlasInlinePlace; static;
    /// <summary>Erste sichtbare Zeile nach dem Bildlauf um ADelta ab ATop bei ACount Zeilen, davon AVisible
    /// sichtbar.</summary>
    class function Scrolled(ATop, ADelta, ACount, AVisible: Integer): Integer; static;
    /// <summary>Kopfzeile der Breite AWidth aus Teilen der Breiten AParts: Titel und Vergleichsbasis links, die Befehle
    /// (ab Teil 2) rechts, AGap am Rand und dazwischen. Je Teil X links, Y rechts; wird es eng, gibt die Basis nach.
    /// </summary>
    class function Header(const AParts: TArray<Integer>; AWidth, AGap: Integer): TArray<TPoint>; static;
    /// <summary>Kleinste Breite der Kopfzeile, in der Titel und Befehle ganz stehen, die Basis entfällt.</summary>
    class function HeaderWidth(const AParts: TArray<Integer>; AGap: Integer): Integer; static;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Columns;

const
  /// <summary>Teile der Kopfzeile: Titel, Vergleichsbasis, dann die Befehle.</summary>
  cTitlePart = 0;
  cBasePart = 1;
  cFirstCommand = 2;

{ TAtlasInlineDiffPlan }

class function TAtlasInlineDiffPlan.Spans(const AText: string; const AMarks: TAtlasWordRanges;
  ALine, ATabWidth: Integer): TArray<TPoint>;
var
  mMarks: TAtlasWordRanges;
  mIndex: Integer;
begin
  mMarks := TAtlasWordDiff.OnLine(AMarks, ALine);
  Result := nil;
  SetLength(Result, Length(mMarks));
  for mIndex := 0 to High(mMarks) do
  begin
    Result[mIndex] := Point(TTextColumns.DisplayColumn(AText, mMarks[mIndex].Start, ATabWidth) - 1,
      TTextColumns.DisplayColumn(AText, mMarks[mIndex].Stop, ATabWidth) - 1);
  end;
end;

class function TAtlasInlineDiffPlan.Lines(const AOld: TArray<string>; const AMarks: TAtlasWordRanges;
  ATabWidth: Integer): TArray<TAtlasInlineLine>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AOld));
  for mIndex := 0 to High(AOld) do
  begin
    Result[mIndex].Text := TTextColumns.DisplayLine(AOld[mIndex], ATabWidth);
    Result[mIndex].Marks := Spans(AOld[mIndex], AMarks, mIndex, ATabWidth);
  end;
end;

class function TAtlasInlineDiffPlan.Place(const ARoom: TAtlasInlineRoom): TAtlasInlinePlace;
var
  mAbove, mBelow, mHeight, mTop: Integer;
  mUnder: Boolean;
begin
  mAbove := ARoom.BlockTop - ARoom.Area.Top;
  mBelow := ARoom.Area.Bottom - ARoom.BlockBottom;
  Result.Rows := Min(ARoom.Rows, cMaxRows);
  mHeight := ARoom.HeaderHeight + Result.Rows * ARoom.RowHeight;
  mUnder := (mHeight <= mBelow) and (ARoom.AtEnd or (mHeight > mAbove));
  if (mHeight > mAbove) and (mHeight > mBelow) and (Result.Rows > 0) then
  begin
    mUnder := mBelow > mAbove;
    Result.Rows := EnsureRange((Max(mAbove, mBelow) - ARoom.HeaderHeight) div ARoom.RowHeight, 1, Result.Rows);
    mHeight := ARoom.HeaderHeight + Result.Rows * ARoom.RowHeight;
  end;
  mTop := ARoom.BlockTop - mHeight;
  if mUnder then
  begin
    mTop := ARoom.BlockBottom;
  end;
  // Ohne Platz auf beiden Seiten lieber über dem Block als außerhalb des Editors.
  mTop := Max(ARoom.Area.Top, Min(mTop, ARoom.Area.Bottom - mHeight));
  Result.Bounds := TRect.Create(ARoom.Area.Left, mTop,
    Max(ARoom.Area.Right, ARoom.Area.Left + ARoom.HeaderWidth), mTop + mHeight);
end;

class function TAtlasInlineDiffPlan.Scrolled(ATop, ADelta, ACount, AVisible: Integer): Integer;
begin
  Result := EnsureRange(ATop + ADelta, 0, Max(0, ACount - AVisible));
end;

class function TAtlasInlineDiffPlan.Header(const AParts: TArray<Integer>; AWidth, AGap: Integer): TArray<TPoint>;
var
  mIndex, mRight: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AParts));
  Result[cTitlePart] := Point(AGap, AGap + AParts[cTitlePart]);
  mRight := AWidth - AGap;
  for mIndex := High(AParts) downto cFirstCommand do
  begin
    Result[mIndex] := Point(mRight - AParts[mIndex], mRight);
    mRight := Result[mIndex].X - AGap;
  end;
  // Was zwischen Titel und Befehlen bleibt; ohne Platz leer.
  Result[cBasePart] := Point(Result[cTitlePart].Y, Result[cTitlePart].Y);
  if mRight > Result[cTitlePart].Y + AGap then
  begin
    Result[cBasePart].X := Result[cTitlePart].Y + AGap;
    Result[cBasePart].Y := Min(mRight, Result[cBasePart].X + AParts[cBasePart]);
  end;
end;

class function TAtlasInlineDiffPlan.HeaderWidth(const AParts: TArray<Integer>; AGap: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 2 * AGap + AParts[cTitlePart];
  for mIndex := cFirstCommand to High(AParts) do
  begin
    Result := Result + AGap + AParts[mIndex];
  end;
end;

end.
