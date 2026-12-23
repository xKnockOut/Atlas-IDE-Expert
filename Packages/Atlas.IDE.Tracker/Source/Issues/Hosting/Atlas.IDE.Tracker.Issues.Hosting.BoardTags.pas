/// <summary>Tags als Chips unten in den Karten des Boards: Höhe der Zeile, Lage, Zeichnen und Treffer der Maus (#3803).
/// </summary>
/// <remarks>
/// Hat eine gezeigte Karte Tags, sind alle Karten um eine Zeile höher (HeightFor), damit die Spalten gleichmäßig
/// bleiben. Die Lage der Chips rechnet Places für Zeichnen und Treffer gleich. Was nicht mehr in die Breite passt,
/// entfällt ganz; die Namen aller Tags nennt dann der Hinweis der Karte. Maße sind logische Pixel und folgen der
/// Auflösung; nur die Ränder links und rechts nehmen die des Titels, damit beide untereinander stehen.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardTags;

interface

uses
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout,
  Atlas.IDE.Tracker.Issues.Contract.Board;

type
  /// <summary>Zeile mit Chips in einer Karte.</summary>
  TAtlasBoardTagRow = class
  public
    /// <summary>issues.tags an?</summary>
    class function Active: Boolean; static;
    /// <summary>Höhe der Zeile samt Abstand zum Titel bei der Zeilenhöhe ALineHeight der Schrift; 0, wenn keine der
    /// Karten AVisible Tags hat.</summary>
    class function HeightFor(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>; ALineHeight,
      APixelsPerInch: Integer): Integer; static;
    /// <summary>Lage der Chips von ACard in der Fläche ABounds der Karte, je Tag eine; leer, was nicht passt. Misst
    /// mit der Schrift von ACanvas.</summary>
    class function Places(ACanvas: TCanvas; const ACard: TAtlasBoardCard; const ABounds: TRect;
      APixelsPerInch: Integer): TArray<TRect>; static;
    /// <summary>Chips von ACard in ihre Fläche ABounds zeichnen.</summary>
    class procedure Paint(ACanvas: TCanvas; const ACard: TAtlasBoardCard; const ABounds: TRect;
      const AColors: TAtlasColors; APixelsPerInch: Integer); static;
  end;

  /// <summary>Was auf dem Board unter der Maus liegt.</summary>
  TAtlasBoardTagSpot = record
    /// <summary>Name des Tags; '' außerhalb eines Chips.</summary>
    Name: string;
    /// <summary>Hinweis zur Stelle; '' ohne.</summary>
    Hint: string;
    /// <summary>Stelle APoint auf dem Board ASnapshot mit der Anordnung ALayout, die Zeilen mit Tags hat.</summary>
    class function At(ACanvas: TCanvas; const ASnapshot: TAtlasBoardSnapshot; const ALayout: TAtlasBoardLayout;
      const APoint: TPoint; APixelsPerInch: Integer): TAtlasBoardTagSpot; static;
    /// <summary>Hinweis und Mauszeiger von AControl für diese Stelle.</summary>
    procedure ShowOn(AControl: TControl);
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Vcl.Forms,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.BoardCards,
  Atlas.IDE.Tracker.Issues.Hosting.TagChips,
  Atlas.IDE.Tracker.Issues.Hosting.TagTexts;

const
  // Maße in logischen Pixeln (96 dpi).
  /// <summary>Abstand zwischen zwei Chips.</summary>
  cChipGap = 4;
  /// <summary>Um so viel ist die Zeile höher als ein Chip.</summary>
  cRowGap = 4;
  /// <summary>Abstand der Chips zum unteren Rand der Karte.</summary>
  cRowBottom = 6;
  /// <summary>Text zum Messen der Zeilenhöhe.</summary>
  cSample = 'Ag';
  /// <summary>Trennt die Namen im Hinweis.</summary>
  cNameSeparator = ', ';

/// <summary>AValue logische Pixel bei APixelsPerInch.</summary>
function Scaled(AValue, APixelsPerInch: Integer): Integer;
begin
  Result := MulDiv(AValue, APixelsPerInch, USER_DEFAULT_SCREEN_DPI);
end;

/// <summary>Höhe eines Chips bei der Zeilenhöhe ALineHeight der Schrift.</summary>
function ChipHeight(ALineHeight, APixelsPerInch: Integer): Integer;
begin
  Result := ALineHeight + Scaled(TAtlasTagChip.cExtraHeight, APixelsPerInch);
end;

{ TAtlasBoardTagRow }

class function TAtlasBoardTagRow.Active: Boolean;
begin
  Result := TAtlasSettings.CurrentRef.IssuesTags;
end;

class function TAtlasBoardTagRow.HeightFor(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>;
  ALineHeight, APixelsPerInch: Integer): Integer;
var
  mCard: Integer;
begin
  Result := 0;
  for mCard in AVisible do
  begin
    if ASnapshot.Cards[mCard].Tags <> nil then
    begin
      Exit(ChipHeight(ALineHeight, APixelsPerInch) + Scaled(cRowGap, APixelsPerInch));
    end;
  end;
end;

class function TAtlasBoardTagRow.Places(ACanvas: TCanvas; const ACard: TAtlasBoardCard; const ABounds: TRect;
  APixelsPerInch: Integer): TArray<TRect>;
var
  mIndex, mLeft, mTop, mBottom, mWidth: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ACard.Tags));
  ACanvas.Font.Style := [];
  mBottom := ABounds.Bottom - Scaled(cRowBottom, APixelsPerInch);
  mTop := mBottom - ChipHeight(ACanvas.TextHeight(cSample), APixelsPerInch);
  mLeft := ABounds.Left + TAtlasBoardCards.cTextLeft;
  for mIndex := 0 to High(Result) do
  begin
    mWidth := ACanvas.TextWidth(ACard.Tags[mIndex].Name) + 2 * Scaled(TAtlasTagChip.cPadding, APixelsPerInch);
    if mLeft + mWidth <= ABounds.Right - TAtlasBoardCards.cTextRight then
    begin
      Result[mIndex] := TRect.Create(mLeft, mTop, mLeft + mWidth, mBottom);
      Inc(mLeft, mWidth + Scaled(cChipGap, APixelsPerInch));
    end;
  end;
end;

class procedure TAtlasBoardTagRow.Paint(ACanvas: TCanvas; const ACard: TAtlasBoardCard; const ABounds: TRect;
  const AColors: TAtlasColors; APixelsPerInch: Integer);
var
  mPlaces: TArray<TRect>;
  mWindow, mColors: TAtlasTagChipColors;
  mIndex: Integer;
begin
  mWindow.Back := AColors.Gutter;
  mWindow.Text := AColors.Text;
  mPlaces := Places(ACanvas, ACard, ABounds, APixelsPerInch);
  for mIndex := 0 to High(mPlaces) do
  begin
    if not mPlaces[mIndex].IsEmpty then
    begin
      mColors := TAtlasTagChipColors.ForTag(ACard.Tags[mIndex], mWindow);
      TAtlasTagChip.Fill(ACanvas, mPlaces[mIndex], mColors);
      Inc(mPlaces[mIndex].Left, Scaled(TAtlasTagChip.cPadding, APixelsPerInch));
      TAtlasTagChip.DrawName(ACanvas, mPlaces[mIndex], ACard.Tags[mIndex].Name, mColors.Text);
    end;
  end;
end;

{ TAtlasBoardTagSpot }

class function TAtlasBoardTagSpot.At(ACanvas: TCanvas; const ASnapshot: TAtlasBoardSnapshot;
  const ALayout: TAtlasBoardLayout; const APoint: TPoint; APixelsPerInch: Integer): TAtlasBoardTagSpot;
var
  mPlace: TAtlasBoardPlace;
  mTags: TArray<TAtlasIssueTag>;
  mChips: TArray<TRect>;
  mIndex: Integer;
  mMissing: Boolean;
begin
  Result.Name := '';
  Result.Hint := '';
  if not ALayout.PlaceOf(ALayout.CardAt(APoint), mPlace) then
  begin
    Exit;
  end;
  mTags := ASnapshot.Cards[mPlace.Card].Tags;
  mChips := TAtlasBoardTagRow.Places(ACanvas, ASnapshot.Cards[mPlace.Card], mPlace.Bounds, APixelsPerInch);
  mMissing := False;
  for mIndex := 0 to High(mChips) do
  begin
    mMissing := mMissing or mChips[mIndex].IsEmpty;
    if mChips[mIndex].Contains(APoint) then
    begin
      Result.Name := mTags[mIndex].Name;
    end;
  end;
  if Result.Name <> '' then
  begin
    Result.Hint := TAtlasTagStrings.Fmt(TAtlasTagTextId.FilterHint, [Result.Name]);
  end
  else if mMissing then
  begin
    Result.Hint := TAtlasTagStrings.Fmt(TAtlasTagTextId.CardHint,
      [string.Join(cNameSeparator, TAtlasIssueTag.Names(mTags))]);
  end;
end;

procedure TAtlasBoardTagSpot.ShowOn(AControl: TControl);
var
  mCursor: TCursor;
begin
  mCursor := crDefault;
  if Name <> '' then
  begin
    mCursor := crHandPoint;
  end;
  AControl.Cursor := mCursor;
  if AControl.Hint <> Hint then
  begin
    AControl.Hint := Hint;
    Application.CancelHint;
  end;
end;

end.
