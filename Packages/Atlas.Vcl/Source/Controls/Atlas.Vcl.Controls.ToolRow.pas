unit Atlas.Vcl.Controls.ToolRow;

// Umbrechende Kopfleiste über einer Liste oder einem Diagramm: links Auswahlfelder (Reihe, Lauf, Thread,
// Kästchen), rechts Knöpfe. Mit alLeft/alRight in einem TPanel überlappen beide Gruppen, sobald das Andockfenster
// schmaler ist als die Summe der Breiten; die Knöpfe rutschen dann unter die Auswahl oder aus dem Bild. Zuerst im
// Speicherfenster (#858) als TAtlasMemoryBar/TAtlasMemoryBarLayout gelöst, hier allgemein:
// - TAtlasToolRowLayout.Arrange rechnet (rein, getestet): Passt alles in eine Zeile, stehen die linken Elemente von
//   links (das erste darf bis AMinFirst schrumpfen) und die rechten rechtsbündig. Sonst fließen die linken von links
//   in Zeilen, die rechten beginnen eine neue Zeile und brechen ebenso um. Nichts überlappt; Breite <= 0 heißt
//   verborgen (leeres Rechteck).
// - TAtlasToolRow ordnet in AlignControls nach dieser Rechnung an und passt die eigene Höhe an die Zeilenzahl an;
//   das läuft bei Größen- und Sichtbarkeitswechsel (auch über „Leiste anpassen“). Breiten, Zeilenhöhe und Abstand
//   in 96 dpi, skaliert mit CurrentPPI. Width statt ClientWidth: ClientWidth legt das Fenster an.

interface

uses
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls;

type
  TAtlasToolRowLayout = record
    Rects: TArray<TRect>;
    /// <summary>Höhe der Leiste: Zeilen mal ARowHeight.</summary>
    Height: Integer;
    /// <summary>Ordnet AWidths an: die ersten ALeftCount links, die übrigen rechts (siehe Kopfkommentar).</summary>
    class function Arrange(AWidth: Integer; const AWidths: TArray<Integer>; ALeftCount, AMinFirst, ARowHeight,
      AGap: Integer): TAtlasToolRowLayout; static;
  end;

  TAtlasToolRow = class(TPanel)
  public const
    /// <summary>Vorgaben in 96 dpi: Zeilenhöhe, Abstand, Mindestbreite des ersten linken Elements.</summary>
    cRowHeight = 32;
    cGap = 3;
    cMinFirst = 100;
  private
    FItems: TArray<TControl>;
    FWidths: TArray<Integer>;
    FLeftCount: Integer;
    FRowHeight: Integer;
    FGap: Integer;
    FMinFirst: Integer;
    FArranging: Boolean;
  protected
    procedure AlignControls(AControl: TControl; var ARect: TRect); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Elemente der Leiste: ALeft links, ARight rechts (in dieser Reihenfolge); Breiten je Element in
    /// 96 dpi, 0 = aktuelle Breite des Elements. Die Elemente müssen schon Parent = Leiste haben.</summary>
    procedure SetItems(const ALeft, ARight: TArray<TControl>; const AWidths: TArray<Integer>);
    /// <summary>Zeilenhöhe in 96 dpi.</summary>
    property RowHeight: Integer read FRowHeight write FRowHeight;
    /// <summary>Abstand in 96 dpi.</summary>
    property Gap: Integer read FGap write FGap;
    /// <summary>Mindestbreite des ersten linken Elements in 96 dpi.</summary>
    property MinFirst: Integer read FMinFirst write FMinFirst;
  end;

implementation

uses
  Winapi.Windows,
  System.Math;

{ TAtlasToolRowLayout }

class function TAtlasToolRowLayout.Arrange(AWidth: Integer; const AWidths: TArray<Integer>; ALeftCount, AMinFirst,
  ARowHeight, AGap: Integer): TAtlasToolRowLayout;
var
  mIndex, mRight, mLeftRest, mLeftMin, mRow, mX, mWidth, mControlHeight, mLeftCount: Integer;
  mHasFirst, mHasLeft, mOneRow: Boolean;
begin
  Result := Default(TAtlasToolRowLayout);
  Result.Rects := nil;
  SetLength(Result.Rects, Length(AWidths));
  for mIndex := 0 to High(Result.Rects) do
  begin
    Result.Rects[mIndex] := TRect.Empty;
  end;
  mLeftCount := Max(0, Min(ALeftCount, Length(AWidths)));
  mControlHeight := Max(ARowHeight - 2 * AGap, 1);
  mHasFirst := (mLeftCount > 0) and (AWidths[0] > 0);
  mHasLeft := False;
  // Weitere linke Elemente samt Abstand davor, rechte samt Abstand davor.
  mLeftRest := 0;
  for mIndex := 0 to mLeftCount - 1 do
  begin
    if AWidths[mIndex] > 0 then
    begin
      mHasLeft := True;
      if mIndex > 0 then
      begin
        Inc(mLeftRest, AWidths[mIndex] + AGap);
      end;
    end;
  end;
  mRight := 0;
  for mIndex := mLeftCount to High(AWidths) do
  begin
    if AWidths[mIndex] > 0 then
    begin
      Inc(mRight, AWidths[mIndex] + AGap);
    end;
  end;
  if mHasLeft then
  begin
    mLeftMin := mLeftRest;
    if mHasFirst then
    begin
      Inc(mLeftMin, Min(AMinFirst, AWidths[0]));
    end
    else if mLeftMin > 0 then
    begin
      // Ohne erstes Element zählt der Abstand vor dem ersten sichtbaren nicht doppelt.
      Dec(mLeftMin, AGap);
    end;
    mOneRow := AGap + mLeftMin + mRight + AGap <= AWidth;
  end
  else
  begin
    mOneRow := AGap + mRight <= AWidth;
  end;
  mRow := 0;
  mX := AGap;
  if mOneRow then
  begin
    for mIndex := 0 to mLeftCount - 1 do
    begin
      if AWidths[mIndex] <= 0 then
      begin
        Continue;
      end;
      mWidth := AWidths[mIndex];
      if mIndex = 0 then
      begin
        mWidth := Max(Min(mWidth, AWidth - 2 * AGap - mRight - mLeftRest), 1);
      end;
      Result.Rects[mIndex] := TRect.Create(mX, AGap, mX + mWidth, AGap + mControlHeight);
      Inc(mX, mWidth + AGap);
    end;
    // Rechte rechtsbündig in Zeile 0, in der gegebenen Reihenfolge.
    mX := Max(AWidth - mRight, AGap);
    for mIndex := mLeftCount to High(AWidths) do
    begin
      if AWidths[mIndex] > 0 then
      begin
        Result.Rects[mIndex] := TRect.Create(mX, AGap, mX + AWidths[mIndex], AGap + mControlHeight);
        Inc(mX, AWidths[mIndex] + AGap);
      end;
    end;
    Result.Height := ARowHeight;
    Exit;
  end;
  // Umbruch: linke von links, neue Zeile, sobald eines nicht mehr passt; das erste höchstens so breit wie die Leiste.
  for mIndex := 0 to mLeftCount - 1 do
  begin
    if AWidths[mIndex] <= 0 then
    begin
      Continue;
    end;
    // Höchstens so breit wie die Leiste (das erste wie bisher; weitere, die allein nicht passen, ebenso).
    mWidth := Max(Min(AWidths[mIndex], AWidth - 2 * AGap), 1);
    if (mX > AGap) and (mX + mWidth > AWidth - AGap) then
    begin
      Inc(mRow);
      mX := AGap;
    end;
    Result.Rects[mIndex] := TRect.Create(mX, mRow * ARowHeight + AGap, mX + mWidth,
      mRow * ARowHeight + AGap + mControlHeight);
    Inc(mX, mWidth + AGap);
  end;
  if mHasLeft then
  begin
    // Die rechten beginnen eine neue Zeile.
    Inc(mRow);
    mX := AGap;
  end;
  for mIndex := mLeftCount to High(AWidths) do
  begin
    if AWidths[mIndex] <= 0 then
    begin
      Continue;
    end;
    mWidth := Max(Min(AWidths[mIndex], AWidth - 2 * AGap), 1);
    if (mX > AGap) and (mX + mWidth > AWidth - AGap) then
    begin
      Inc(mRow);
      mX := AGap;
    end;
    Result.Rects[mIndex] := TRect.Create(mX, mRow * ARowHeight + AGap, mX + mWidth,
      mRow * ARowHeight + AGap + mControlHeight);
    Inc(mX, mWidth + AGap);
  end;
  if (mX = AGap) and (mRow > 0) then
  begin
    // Kein Element in der letzten Zeile.
    Dec(mRow);
  end;
  Result.Height := (mRow + 1) * ARowHeight;
end;

{ TAtlasToolRow }

constructor TAtlasToolRow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  ParentBackground := True;
  FRowHeight := cRowHeight;
  FGap := cGap;
  FMinFirst := cMinFirst;
  Height := ScaleValue(FRowHeight);
end;

procedure TAtlasToolRow.SetItems(const ALeft, ARight: TArray<TControl>; const AWidths: TArray<Integer>);
var
  mIndex: Integer;
begin
  FItems := nil;
  SetLength(FItems, Length(ALeft) + Length(ARight));
  for mIndex := 0 to High(ALeft) do
  begin
    FItems[mIndex] := ALeft[mIndex];
  end;
  for mIndex := 0 to High(ARight) do
  begin
    FItems[Length(ALeft) + mIndex] := ARight[mIndex];
  end;
  FLeftCount := Length(ALeft);
  FWidths := Copy(AWidths);
  SetLength(FWidths, Length(FItems));
  Realign;
end;

procedure TAtlasToolRow.AlignControls(AControl: TControl; var ARect: TRect);
var
  mWidths: TArray<Integer>;
  mLayout: TAtlasToolRowLayout;
  mIndex: Integer;
begin
  inherited AlignControls(AControl, ARect);
  if FArranging or (Length(FItems) = 0) then
  begin
    Exit;
  end;
  FArranging := True;
  try
    mWidths := nil;
    SetLength(mWidths, Length(FItems));
    for mIndex := 0 to High(FItems) do
    begin
      mWidths[mIndex] := 0;
      if FItems[mIndex].Visible then
      begin
        if FWidths[mIndex] > 0 then
        begin
          mWidths[mIndex] := MulDiv(FWidths[mIndex], CurrentPPI, 96);
        end
        else
        begin
          mWidths[mIndex] := Max(FItems[mIndex].Width, 1);
        end;
      end;
    end;
    mLayout := TAtlasToolRowLayout.Arrange(Width, mWidths, FLeftCount, MulDiv(FMinFirst, CurrentPPI, 96),
      MulDiv(FRowHeight, CurrentPPI, 96), MulDiv(FGap, CurrentPPI, 96));
    for mIndex := 0 to High(FItems) do
    begin
      if mWidths[mIndex] > 0 then
      begin
        FItems[mIndex].BoundsRect := mLayout.Rects[mIndex];
      end;
    end;
    if Height <> mLayout.Height then
    begin
      Height := mLayout.Height;
    end;
  finally
    FArranging := False;
  end;
end;

end.
