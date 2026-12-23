/// <summary>Kleine Schilder im Fenster „Atlas-Issue“ (#2457) ohne Fenster: Umbruch auf die Breite, Farben und
/// Reihenfolge der Tasten.</summary>
/// <remarks>
/// Gemeinsam für die Abzeichen im Kopf (TAtlasIssueBadgeBar) und die Reaktionen unter einem Kommentar
/// (TAtlasIssueReactionBar), ohne VCL und damit ohne Fenster prüfbar. Gezeichnet und bedient wird in
/// Atlas.IDE.Tracker.Issues.Hosting.ChipBar. Alle Maße in Gerätepixeln.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.ChipLook;

interface

uses
  System.Types,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette;

type
  /// <summary>Ein Schild.</summary>
  TAtlasIssueChip = record
    /// <summary>Gezeichneter Text.</summary>
    Text: string;
    /// <summary>Tooltip; '' = keiner.</summary>
    Hint: string;
    /// <summary>Hervorgehoben: die eigene Stimme bzw. Reaktion.</summary>
    Active: Boolean;
    /// <summary>Klick, Enter und Leertaste lösen etwas aus.</summary>
    Clickable: Boolean;
  end;

  /// <summary>Farben eines Schilds.</summary>
  TAtlasIssueChipColors = record
    /// <summary>Füllung.</summary>
    Fill: TAtlasColor;
    /// <summary>Rand.</summary>
    Border: TAtlasColor;
    /// <summary>Schrift.</summary>
    Text: TAtlasColor;
  end;

  /// <summary>Ordnet Schilder nebeneinander an und bricht auf die Breite um.</summary>
  TAtlasIssueChipFlow = class
  public
    /// <summary>Flächen der Schilder mit den Breiten AWidths und der Höhe AHeight in einer Fläche der Breite ARoom,
    /// AGap Abstand. Ein breiteres Schild wird so breit wie die Fläche; ohne Breite steht jedes in seiner Zeile.
    /// </summary>
    class function Rects(const AWidths: TArray<Integer>; ARoom, AHeight, AGap: Integer): TArray<TRect>; static;
    /// <summary>Schild unter APoint; -1 ohne.</summary>
    class function IndexAt(const ARects: TArray<TRect>; const APoint: TPoint): Integer; static;
  end;

  /// <summary>Farben und Tastenreihenfolge der Schilder.</summary>
  TAtlasIssueChipLook = class
  public
    /// <summary>Farben auf der Fläche AColors.Surface; AActive: Rand und Schrift im Akzent, Füllung mit einem Hauch
    /// davon. Die Schrift rückt so weit zur normalen, bis sie lesbar ist (4,5 : 1).</summary>
    class function ColorsOf(AActive: Boolean; const AColors: TAtlasColors): TAtlasIssueChipColors; static;
    /// <summary>Nächstes anklickbares Schild ab AFrom in Richtung AStep (1 oder -1); AFrom, wenn keins mehr kommt.
    /// </summary>
    class function Next(const AChips: TArray<TAtlasIssueChip>; AFrom, AStep: Integer): Integer; static;
    /// <summary>AIndex, wenn das Schild anklickbar ist, sonst das nächste dahinter, sonst das letzte davor; -1, wenn
    /// keins anklickbar ist.</summary>
    class function Nearest(const AChips: TArray<TAtlasIssueChip>; AIndex: Integer): Integer; static;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Anteil des Akzents über der Fläche bei einem hervorgehobenen Schild.</summary>
  cActiveFill = 0.12;
  /// <summary>Kontrast, ab dem kleine Schrift lesbar ist (WCAG AA).</summary>
  cReadableContrast = 4.5;
  /// <summary>Schrittweite, in der die Schrift vom Akzent zur normalen Schrift gemischt wird.</summary>
  cTextStep = 0.1;

{ TAtlasIssueChipFlow }

class function TAtlasIssueChipFlow.Rects(const AWidths: TArray<Integer>; ARoom, AHeight,
  AGap: Integer): TArray<TRect>;
var
  mIndex, mLeft, mTop, mWidth: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AWidths));
  mLeft := 0;
  mTop := 0;
  for mIndex := 0 to High(AWidths) do
  begin
    mWidth := AWidths[mIndex];
    if ARoom > 0 then
    begin
      mWidth := Min(mWidth, ARoom);
    end;
    if (mLeft > 0) and (mLeft + mWidth > ARoom) then
    begin
      mLeft := 0;
      Inc(mTop, AHeight + AGap);
    end;
    Result[mIndex] := TRect.Create(mLeft, mTop, mLeft + mWidth, mTop + AHeight);
    Inc(mLeft, mWidth + AGap);
  end;
end;

class function TAtlasIssueChipFlow.IndexAt(const ARects: TArray<TRect>; const APoint: TPoint): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ARects) do
  begin
    if ARects[mIndex].Contains(APoint) then
    begin
      Result := mIndex;
      Break;
    end;
  end;
end;

{ TAtlasIssueChipLook }

class function TAtlasIssueChipLook.ColorsOf(AActive: Boolean; const AColors: TAtlasColors): TAtlasIssueChipColors;
var
  mShare: Double;
begin
  if not AActive then
  begin
    Result.Fill := AColors.Gutter;
    Result.Border := AColors.Line;
    Result.Text := AColors.Text;
    Exit;
  end;
  Result.Fill := TAtlasColorMath.Mix(AColors.Accent, AColors.Surface, cActiveFill);
  Result.Border := AColors.Accent;
  Result.Text := AColors.Accent;
  mShare := 1;
  while (mShare > cTextStep) and (TAtlasColorMath.Contrast(Result.Text, Result.Fill) < cReadableContrast) do
  begin
    mShare := mShare - cTextStep;
    Result.Text := TAtlasColorMath.Mix(AColors.Accent, AColors.Text, mShare);
  end;
end;

class function TAtlasIssueChipLook.Next(const AChips: TArray<TAtlasIssueChip>; AFrom, AStep: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := AFrom;
  mIndex := AFrom + AStep;
  while (mIndex >= 0) and (mIndex <= High(AChips)) do
  begin
    if AChips[mIndex].Clickable then
    begin
      Result := mIndex;
      Break;
    end;
    Inc(mIndex, AStep);
  end;
end;

class function TAtlasIssueChipLook.Nearest(const AChips: TArray<TAtlasIssueChip>; AIndex: Integer): Integer;
var
  mFrom: Integer;
begin
  mFrom := EnsureRange(AIndex, 0, Integer(Length(AChips)));
  // Ab dem Schild davor sucht Next auch das Schild selbst ab.
  Result := Next(AChips, mFrom - 1, 1);
  if Result = mFrom - 1 then
  begin
    Result := Next(AChips, mFrom, -1);
    if Result = mFrom then
    begin
      Result := -1;
    end;
  end;
end;

end.
