/// <summary>Rechnung für das Fenster mit der zerlegten Bedingung: Lage, Bildlauf und gekürzte Breiten.</summary>
/// <remarks>
/// Fenster zur Bedingung am Halt (#3927), ohne VCL und Open Tools API. Es steht direkt unter der letzten Zeile der
/// Bedingung, linksbündig zu ihr. Reicht der Platz bis zum Rand des Bildschirms nicht, steht es über der ersten Zeile;
/// passt es auch dort nicht, rollen die Zeilen auf der Seite mit mehr Platz. Alle Maße sind Pixel des Bildschirms.
/// Wo die Bedingung steht, sagt TAtlasConditionLines: Es merkt sich beim Zeichnen die Zeilen der Bedingung. Sie gelten
/// nur, solange die oberste Zeile des Editors dieselbe ist; nach dem Bildlauf zeichnet die IDE jede Zeile neu.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPlan;

interface

uses
  System.Types,
  System.Generics.Collections;

type
  /// <summary>Platz und Wunschgröße des Fensters.</summary>
  TAtlasConditionRoom = record
    /// <summary>Arbeitsbereich des Bildschirms.</summary>
    Area: TRect;
    /// <summary>Zeilen der Bedingung; links beginnt sie.</summary>
    Condition: TRect;
    /// <summary>Abstand zur Bedingung.</summary>
    Gap: Integer;
    /// <summary>Breite, in der jede Zeile ganz steht.</summary>
    Width: Integer;
    /// <summary>Höhe der Kopfzeile samt Rahmen.</summary>
    Frame: Integer;
    /// <summary>Höhe einer Zeile.</summary>
    RowHeight: Integer;
    /// <summary>Zahl der Zeilen unter der Kopfzeile.</summary>
    Rows: Integer;
  end;

  /// <summary>Lage des Fensters.</summary>
  TAtlasConditionPlace = record
    /// <summary>Rechteck auf dem Bildschirm.</summary>
    Bounds: TRect;
    /// <summary>So viele Zeilen sind auf einmal zu sehen; der Rest per Bildlauf.</summary>
    Rows: Integer;
  end;

  /// <summary>Gezeichnete Zeile der Bedingung (Koordinaten des Editors).</summary>
  TAtlasConditionLine = record
    /// <summary>Fenster des Editors.</summary>
    Wnd: THandle;
    /// <summary>Zeile im Puffer (ab 0).</summary>
    Line: Integer;
    /// <summary>Oberste Zeile des Editors beim Zeichnen.</summary>
    TopRow: Integer;
    /// <summary>Linke Kante der Spalte, in der die Bedingung beginnt.</summary>
    Left: Integer;
    /// <summary>Oberkante der Zeile.</summary>
    Top: Integer;
    /// <summary>Unterkante der Zeile.</summary>
    Bottom: Integer;
    /// <summary>Steht die Zeile an derselben Stelle wie AOther?</summary>
    function SameAs(const AOther: TAtlasConditionLine): Boolean;
  end;

  /// <summary>Gezeichnete Zeilen der Bedingung je Editor und Editorzeile.</summary>
  TAtlasConditionLines = class
  private
    /// <summary>Schlüssel aus KeyOf.</summary>
    FItems: TDictionary<Int64, TAtlasConditionLine>;
    /// <summary>Schlüssel der Editorzeile AEditorLine im Fenster AWnd.</summary>
    class function KeyOf(AWnd: THandle; AEditorLine: Integer): Int64; static;
  public
    /// <summary>Ohne Zeilen.</summary>
    constructor Create;
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Merkt ALine als Editorzeile AEditorLine; False, wenn sie dort schon so stand.</summary>
    function Put(AEditorLine: Integer; const ALine: TAtlasConditionLine): Boolean;
    /// <summary>In der Editorzeile AEditorLine von AWnd steht keine Zeile der Bedingung (mehr); False, wenn dort auch
    /// vorher keine stand.</summary>
    function Remove(AWnd: THandle; AEditorLine: Integer): Boolean;
    /// <summary>Vergisst alle Zeilen.</summary>
    procedure Clear;
    /// <summary>Fläche der sichtbaren Zeilen bis zur letzten Zeile ALastLine in AWnd mit der obersten Zeile ATopRow;
    /// AHeight ist die Höhe des Editors. False, wenn die letzte Zeile nicht zu sehen ist.</summary>
    function Area(AWnd: THandle; ATopRow, ALastLine, AHeight: Integer; out AArea: TRect): Boolean;
  end;

  /// <summary>Rechnet für das Fenster mit der zerlegten Bedingung.</summary>
  TAtlasConditionPlan = class
  public
    /// <summary>Lage des Fensters zu ARoom.</summary>
    class function Place(const ARoom: TAtlasConditionRoom): TAtlasConditionPlace; static;
    /// <summary>Oberste Zeile nach einem Bildlauf um ADelta ab ATop, bei ACount Zeilen, von denen AShown Platz
    /// haben.</summary>
    class function Scrolled(ATop, ADelta, ACount, AShown: Integer): Integer; static;
    /// <summary>Kürzt AWidths, bis sie zusammen in AMax passen: der Reihe nach die in AOrder genannten Teile, keinen
    /// unter AMin. Reicht das nicht, bleibt der Rest zu breit.</summary>
    class function Fit(const AWidths: TArray<Integer>; AMax: Integer; const AOrder: TArray<Integer>;
      AMin: Integer): TArray<Integer>; static;
  end;

implementation

uses
  System.Math;

{ TAtlasConditionLine }

function TAtlasConditionLine.SameAs(const AOther: TAtlasConditionLine): Boolean;
begin
  Result := (Wnd = AOther.Wnd) and (Line = AOther.Line) and (TopRow = AOther.TopRow) and (Left = AOther.Left) and
    (Top = AOther.Top) and (Bottom = AOther.Bottom);
end;

{ TAtlasConditionLines }

constructor TAtlasConditionLines.Create;
begin
  inherited Create;
  FItems := TDictionary<Int64, TAtlasConditionLine>.Create;
end;

destructor TAtlasConditionLines.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

class function TAtlasConditionLines.KeyOf(AWnd: THandle; AEditorLine: Integer): Int64;
const
  cLineBits = 32;
begin
  // Fensterhandles haben auch unter Win64 nur 32 gültige Bit.
  Result := (Int64(AWnd and High(Cardinal)) shl cLineBits) or Cardinal(AEditorLine);
end;

function TAtlasConditionLines.Put(AEditorLine: Integer; const ALine: TAtlasConditionLine): Boolean;
var
  mOld: TAtlasConditionLine;
begin
  Result := not FItems.TryGetValue(KeyOf(ALine.Wnd, AEditorLine), mOld) or not mOld.SameAs(ALine);
  if Result then
  begin
    FItems.AddOrSetValue(KeyOf(ALine.Wnd, AEditorLine), ALine);
  end;
end;

function TAtlasConditionLines.Remove(AWnd: THandle; AEditorLine: Integer): Boolean;
begin
  Result := FItems.ContainsKey(KeyOf(AWnd, AEditorLine));
  if Result then
  begin
    FItems.Remove(KeyOf(AWnd, AEditorLine));
  end;
end;

procedure TAtlasConditionLines.Clear;
begin
  FItems.Clear;
end;

function TAtlasConditionLines.Area(AWnd: THandle; ATopRow, ALastLine, AHeight: Integer; out AArea: TRect): Boolean;
var
  mLine: TAtlasConditionLine;
  mTop: Integer;
begin
  AArea := Default(TRect);
  Result := False;
  mTop := AHeight;
  for mLine in FItems.Values do
  begin
    if (mLine.Wnd = AWnd) and (mLine.TopRow = ATopRow) then
    begin
      mTop := Min(mTop, mLine.Top);
      if (mLine.Line = ALastLine) and (mLine.Top < AHeight) then
      begin
        AArea.Left := mLine.Left;
        AArea.Bottom := Min(mLine.Bottom, AHeight);
        Result := True;
      end;
    end;
  end;
  AArea.Top := mTop;
  AArea.Right := AArea.Left;
end;

{ TAtlasConditionPlan }

class function TAtlasConditionPlan.Place(const ARoom: TAtlasConditionRoom): TAtlasConditionPlace;
var
  mBelow, mAbove, mHeight, mLeft, mTop, mWidth: Integer;
  mIsBelow: Boolean;
begin
  mBelow := ARoom.Area.Bottom - ARoom.Condition.Bottom - ARoom.Gap;
  mAbove := ARoom.Condition.Top - ARoom.Gap - ARoom.Area.Top;
  Result.Rows := ARoom.Rows;
  mHeight := ARoom.Frame + ARoom.Rows * ARoom.RowHeight;
  mIsBelow := (mHeight <= mBelow) or ((mHeight > mAbove) and (mBelow >= mAbove));
  if mHeight > Max(mBelow, mAbove) then
  begin
    Result.Rows := EnsureRange((Max(mBelow, mAbove) - ARoom.Frame) div Max(1, ARoom.RowHeight), Min(1, ARoom.Rows),
      ARoom.Rows);
    mHeight := ARoom.Frame + Result.Rows * ARoom.RowHeight;
  end;
  mWidth := Min(ARoom.Width, ARoom.Area.Width);
  mLeft := Max(ARoom.Area.Left, Min(ARoom.Condition.Left, ARoom.Area.Right - mWidth));
  mTop := ARoom.Condition.Bottom + ARoom.Gap;
  if not mIsBelow then
  begin
    mTop := ARoom.Condition.Top - ARoom.Gap - mHeight;
  end;
  Result.Bounds := TRect.Create(mLeft, mTop, mLeft + mWidth, mTop + mHeight);
end;

class function TAtlasConditionPlan.Scrolled(ATop, ADelta, ACount, AShown: Integer): Integer;
begin
  Result := EnsureRange(ATop + ADelta, 0, Max(0, ACount - AShown));
end;

class function TAtlasConditionPlan.Fit(const AWidths: TArray<Integer>; AMax: Integer; const AOrder: TArray<Integer>;
  AMin: Integer): TArray<Integer>;
var
  mOver, mPart, mTaken, mWidth: Integer;
begin
  Result := Copy(AWidths);
  mOver := -AMax;
  for mWidth in AWidths do
  begin
    mOver := mOver + mWidth;
  end;
  for mPart in AOrder do
  begin
    mTaken := EnsureRange(mOver, 0, Max(0, Result[mPart] - AMin));
    Result[mPart] := Result[mPart] - mTaken;
    mOver := mOver - mTaken;
  end;
end;

end.
