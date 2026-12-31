/// <summary>Ein Tag als farbiger Chip: Farben und Zeichnen für Fenster, Liste und Karte (#3803).</summary>
/// <remarks>
/// Das Fenster „Atlas-Issue“, „Meine Issues“ und die Karten des Boards zeichnen Tags gleich: rund, in den Farben
/// des Trackers. Nennt der Tracker keine Schriftfarbe (GitHub), gilt Schwarz oder Weiß, je nachdem, was sich besser
/// liest; ohne Hintergrund gelten die Farben des Fensters.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TagChips;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Farben eines Chips.</summary>
  TAtlasTagChipColors = record
    /// <summary>Hintergrund.</summary>
    Back: TAtlasColor;
    /// <summary>Schrift.</summary>
    Text: TAtlasColor;
    /// <summary>Farben von ATag; ohne Hintergrund beide aus AWindow.</summary>
    class function ForTag(const ATag: TAtlasIssueTag; const AWindow: TAtlasTagChipColors): TAtlasTagChipColors; static;
  end;

  /// <summary>Zeichnet Chips.</summary>
  TAtlasTagChip = class
  public const
    /// <summary>Abstand des Textes zum Rand links und rechts, logische Pixel.</summary>
    cPadding = 7;
    /// <summary>Höhe über der Texthöhe, logische Pixel.</summary>
    cExtraHeight = 4;
  public
    /// <summary>Leeren Chip in ARect zeichnen; der Rand hebt ihn auch auf gleichfarbigem Grund ab.</summary>
    class procedure Fill(ACanvas: TCanvas; const ARect: TRect; const AColors: TAtlasTagChipColors); static;
    /// <summary>AText in ARect, gekürzt mit „…“.</summary>
    class procedure DrawName(ACanvas: TCanvas; const ARect: TRect; const AText: string; AColor: TAtlasColor); static;
  end;

implementation

uses
  Winapi.Windows;

const
  /// <summary>Anteil der Schriftfarbe am Rand.</summary>
  cBorderShare = 0.3;
  /// <summary>Schriftfarben für Chips ohne eigene.</summary>
  cBlack: TAtlasColor = $00000000;
  cWhite: TAtlasColor = $00FFFFFF;

{ TAtlasTagChipColors }

class function TAtlasTagChipColors.ForTag(const ATag: TAtlasIssueTag;
  const AWindow: TAtlasTagChipColors): TAtlasTagChipColors;
begin
  Result := AWindow;
  if not TAtlasColorMath.TryFromHex(ATag.Back, Result.Back) then
  begin
    Exit(AWindow);
  end;
  if not TAtlasColorMath.TryFromHex(ATag.Fore, Result.Text) then
  begin
    Result.Text := cBlack;
    if TAtlasColorMath.Contrast(cWhite, Result.Back) > TAtlasColorMath.Contrast(cBlack, Result.Back) then
    begin
      Result.Text := cWhite;
    end;
  end;
end;

{ TAtlasTagChip }

class procedure TAtlasTagChip.Fill(ACanvas: TCanvas; const ARect: TRect; const AColors: TAtlasTagChipColors);
var
  mRound: Integer;
begin
  mRound := ARect.Height;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(AColors.Back);
  ACanvas.Pen.Color := TColor(TAtlasColorMath.Mix(AColors.Text, AColors.Back, cBorderShare));
  ACanvas.RoundRect(ARect.Left, ARect.Top, ARect.Right, ARect.Bottom, mRound, mRound);
end;

class procedure TAtlasTagChip.DrawName(ACanvas: TCanvas; const ARect: TRect; const AText: string;
  AColor: TAtlasColor);
var
  mRect: TRect;
begin
  mRect := ARect;
  ACanvas.Font.Color := TColor(AColor);
  ACanvas.Brush.Style := bsClear;
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), mRect,
    DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  ACanvas.Brush.Style := bsSolid;
end;

end.
