/// <summary>Kopfleiste über einer Liste oder einem Diagramm, die links Auswahlfelder und rechts Knöpfe trägt und bei
/// schmalem Fenster umbricht statt zu überlappen.</summary>
/// <remarks>
/// Umbrechende Kopfleiste über einer Liste oder einem Diagramm: links Auswahlfelder (Reihe, Lauf, Thread,
/// Kästchen), rechts Knöpfe. Mit alLeft/alRight in einem TPanel überlappen beide Gruppen, sobald das Andockfenster
/// schmaler ist als die Summe der Breiten; die Knöpfe rutschen dann unter die Auswahl oder aus dem Bild. Zuerst im
/// Speicherfenster (#858) als TAtlasMemoryBar/TAtlasMemoryBarLayout gelöst, hier allgemein:
/// - TAtlasToolRowLayout.Arrange rechnet (rein, getestet): Passt alles in eine Zeile, stehen die linken Elemente von
///   links (das erste darf bis AMinFirst schrumpfen) und die rechten rechtsbündig. Sonst fließen die linken von links
///   in Zeilen, die rechten beginnen eine neue Zeile und brechen ebenso um. Nichts überlappt; Breite &lt;= 0 heißt
///   verborgen (leeres Rechteck).
/// - TAtlasToolRow ordnet in AlignControls nach dieser Rechnung an und passt die eigene Höhe an die Zeilenzahl an;
///   das läuft bei Größen- und Sichtbarkeitswechsel (auch über „Leiste anpassen“). Breiten, Zeilenhöhe und Abstand
///   in 96 dpi, skaliert mit CurrentPPI. Width statt ClientWidth: ClientWidth legt das Fenster an.</remarks>
unit Atlas.Vcl.Controls.ToolRow;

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

type
  /// <summary>Rechnung zu TAtlasToolRowLayout.Arrange: Eingaben, laufende Zeile und Stelle.</summary>
  TToolRowPlan = record
    Widths: TArray<Integer>;
    LeftCount: Integer;
    Width: Integer;
    MinFirst: Integer;
    RowHeight: Integer;
    Gap: Integer;
    ControlHeight: Integer;
    Row: Integer;
    X: Integer;
    /// <summary>Sichtbare Elemente AFrom..ATo samt Abstand dahinter.</summary>
    function GroupWidth(AFrom, ATo: Integer): Integer;
    function HasFirst: Boolean;
    function FitsOneRow(ALeftRest, ARight: Integer): Boolean;
    procedure Place(var ALayout: TAtlasToolRowLayout; AIndex, AWidth: Integer);
    procedure PlaceOneRow(var ALayout: TAtlasToolRowLayout; ALeftRest, ARight: Integer);
    /// <summary>AFrom..ATo von links in Zeilen, je höchstens so breit wie die Leiste.</summary>
    procedure Flow(var ALayout: TAtlasToolRowLayout; AFrom, ATo: Integer);
  end;

{ TToolRowPlan }

function TToolRowPlan.GroupWidth(AFrom, ATo: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := AFrom to ATo do
  begin
    if Widths[mIndex] > 0 then
    begin
      Inc(Result, Widths[mIndex] + Gap);
    end;
  end;
end;

function TToolRowPlan.HasFirst: Boolean;
begin
  Result := (LeftCount > 0) and (Widths[0] > 0);
end;

function TToolRowPlan.FitsOneRow(ALeftRest, ARight: Integer): Boolean;
var
  mLeftMin: Integer;
begin
  if not HasFirst and (ALeftRest = 0) then
  begin
    Exit(Gap + ARight <= Width);
  end;
  mLeftMin := ALeftRest;
  if HasFirst then
  begin
    Inc(mLeftMin, Min(MinFirst, Widths[0]));
  end
  else
  begin
    // Ohne erstes Element zählt der Abstand vor dem ersten sichtbaren nicht doppelt.
    Dec(mLeftMin, Gap);
  end;
  Result := Gap + mLeftMin + ARight + Gap <= Width;
end;

procedure TToolRowPlan.Place(var ALayout: TAtlasToolRowLayout; AIndex, AWidth: Integer);
begin
  ALayout.Rects[AIndex] := TRect.Create(X, Row * RowHeight + Gap, X + AWidth, Row * RowHeight + Gap +
    ControlHeight);
  Inc(X, AWidth + Gap);
end;

procedure TToolRowPlan.PlaceOneRow(var ALayout: TAtlasToolRowLayout; ALeftRest, ARight: Integer);
var
  mIndex: Integer;
begin
  if HasFirst then
  begin
    // Das erste schrumpft auf den Platz, den die übrigen lassen.
    Place(ALayout, 0, Max(Min(Widths[0], Width - 2 * Gap - ARight - ALeftRest), 1));
  end;
  for mIndex := 1 to LeftCount - 1 do
  begin
    if Widths[mIndex] > 0 then
    begin
      Place(ALayout, mIndex, Widths[mIndex]);
    end;
  end;
  // Rechte rechtsbündig in Zeile 0, in der gegebenen Reihenfolge.
  X := Max(Width - ARight, Gap);
  for mIndex := LeftCount to High(Widths) do
  begin
    if Widths[mIndex] > 0 then
    begin
      Place(ALayout, mIndex, Widths[mIndex]);
    end;
  end;
  ALayout.Height := RowHeight;
end;

procedure TToolRowPlan.Flow(var ALayout: TAtlasToolRowLayout; AFrom, ATo: Integer);
var
  mIndex, mWidth: Integer;
begin
  for mIndex := AFrom to ATo do
  begin
    if Widths[mIndex] <= 0 then
    begin
      Continue;
    end;
    // Höchstens so breit wie die Leiste (auch Elemente, die allein nicht passen).
    mWidth := Max(Min(Widths[mIndex], Width - 2 * Gap), 1);
    if (X > Gap) and (X + mWidth > Width - Gap) then
    begin
      Inc(Row);
      X := Gap;
    end;
    Place(ALayout, mIndex, mWidth);
  end;
end;

{ TAtlasToolRowLayout }

class function TAtlasToolRowLayout.Arrange(AWidth: Integer; const AWidths: TArray<Integer>; ALeftCount, AMinFirst,
  ARowHeight, AGap: Integer): TAtlasToolRowLayout;
var
  mPlan: TToolRowPlan;
  mIndex, mLeftRest, mRight: Integer;
begin
  Result := Default(TAtlasToolRowLayout);
  Result.Rects := nil;
  SetLength(Result.Rects, Length(AWidths));
  for mIndex := 0 to High(Result.Rects) do
  begin
    Result.Rects[mIndex] := TRect.Empty;
  end;
  mPlan := Default(TToolRowPlan);
  mPlan.Widths := AWidths;
  mPlan.LeftCount := Max(0, Min(ALeftCount, Length(AWidths)));
  mPlan.Width := AWidth;
  mPlan.MinFirst := AMinFirst;
  mPlan.RowHeight := ARowHeight;
  mPlan.Gap := AGap;
  mPlan.ControlHeight := Max(ARowHeight - 2 * AGap, 1);
  mPlan.X := AGap;
  // Weitere linke Elemente samt Abstand, rechte samt Abstand.
  mLeftRest := mPlan.GroupWidth(1, mPlan.LeftCount - 1);
  mRight := mPlan.GroupWidth(mPlan.LeftCount, High(AWidths));
  if mPlan.FitsOneRow(mLeftRest, mRight) then
  begin
    mPlan.PlaceOneRow(Result, mLeftRest, mRight);
    Exit;
  end;
  // Umbruch: linke von links, die rechten beginnen eine neue Zeile.
  mPlan.Flow(Result, 0, mPlan.LeftCount - 1);
  if mPlan.HasFirst or (mLeftRest > 0) then
  begin
    Inc(mPlan.Row);
    mPlan.X := AGap;
  end;
  mPlan.Flow(Result, mPlan.LeftCount, High(AWidths));
  if (mPlan.X = AGap) and (mPlan.Row > 0) then
  begin
    // Kein Element in der letzten Zeile.
    Dec(mPlan.Row);
  end;
  Result.Height := (mPlan.Row + 1) * ARowHeight;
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
