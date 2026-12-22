/// <summary>Rechnung für das Fenster mit der zerlegten Bedingung: Lage, Bildlauf und gekürzte Breiten.</summary>
/// <remarks>
/// Fenster zur Bedingung am Halt (#3927), ohne VCL und Open Tools API. Es steht direkt unter der letzten Zeile der
/// Bedingung, linksbündig zu ihr. Reicht der Platz bis zum Rand des Bildschirms nicht, steht es über der ersten Zeile;
/// passt es auch dort nicht, rollen die Zeilen auf der Seite mit mehr Platz. Alle Maße sind Pixel des Bildschirms.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownPlan;

interface

uses
  System.Types;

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
