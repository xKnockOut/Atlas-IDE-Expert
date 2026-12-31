/// <summary>Tags der Zeilen von „Meine Issues“: farbige Chips zeichnen, ihre Stellen und Treffer (#3803).</summary>
/// <remarks>
/// Eigener Teil neben TAtlasTrackerIssuesPainter: Er zeichnet die Chips in die zweite Zeile eines Issues, merkt sich
/// ihre Stellen und findet das Tag unter der Maus. Farben und Form kommen aus
/// Atlas.IDE.Tracker.Issues.Hosting.TagChips, wie im Fenster „Atlas-Issue“.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Tags;

interface

uses
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Clicks;

type
  /// <summary>Tag-Chips aller Zeilen.</summary>
  TAtlasIssuesTagChips = record
  public const
    /// <summary>Abstand hinter einem Chip, logische Pixel.</summary>
    cGap = 4;
  private
    /// <summary>Je Zeile die Fläche jedes Tags; leer, wenn sein Chip nicht passt.</summary>
    FPlaces: TArray<TArray<TRect>>;
  public
    /// <summary>Tags, die die Zeile AIssue zeigt: alle, ohne issues.tags keine.</summary>
    class function Shown(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TArray<TAtlasIssueTag>;
      static;
    /// <summary>Klick auf das Tag AHit in AView: ASource zeigt nur noch Issues mit diesem Tag aus dem Tracker der
    /// Zeile; nichts, wenn es das Tag dort nicht gibt.</summary>
    class procedure Filter(const ASource: IAtlasIssuesSource; const AView: TAtlasIssuesView;
      const AHit: TAtlasIssuesHit); static;
    /// <summary>Stellen für ACount Zeilen leeren.</summary>
    procedure Reset(ACount: Integer);
    /// <summary>ATags der Zeile ARow nebeneinander in AArea zeichnen und ihre Stellen merken; ein Chip, der nicht
    /// passt, entfällt. AOwner liefert Auflösung und Farben. Zurück kommt die linke Kante hinter den Chips.</summary>
    function Paint(AOwner: TControl; ACanvas: TCanvas; ARow: Integer; const AArea: TRect;
      const ATags: TArray<TAtlasIssueTag>): Integer;
    /// <summary>Fläche des Tags ATag der Zeile ARow; leer ohne.</summary>
    function PlaceOf(ARow, ATag: Integer): TRect;
    /// <summary>Treffer in der Zeile ARow an APoint: ein Tag, sonst die Zeile.</summary>
    function HitAt(ARow: Integer; const APoint: TPoint): TAtlasIssuesHit;
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.TagChips;

{ TAtlasIssuesTagChips }

class function TAtlasIssuesTagChips.Shown(const AView: TAtlasIssuesView;
  const AIssue: TAtlasTrackerIssue): TArray<TAtlasIssueTag>;
begin
  Result := nil;
  if AView.Options.Tags then
  begin
    Result := AIssue.Tags;
  end;
end;

class procedure TAtlasIssuesTagChips.Filter(const ASource: IAtlasIssuesSource; const AView: TAtlasIssuesView;
  const AHit: TAtlasIssuesHit);
var
  mTag: TAtlasIssueTag;
begin
  if AHit.TagIn(AView, mTag) then
  begin
    ASource.Tools.FilterTag(AView.TargetOf(AHit.Index), mTag);
  end;
end;

procedure TAtlasIssuesTagChips.Reset(ACount: Integer);
begin
  FPlaces := nil;
  SetLength(FPlaces, ACount);
end;

function TAtlasIssuesTagChips.Paint(AOwner: TControl; ACanvas: TCanvas; ARow: Integer; const AArea: TRect;
  const ATags: TArray<TAtlasIssueTag>): Integer;
var
  mColors, mWindow: TAtlasTagChipColors;
  mIndex, mPadding, mWidth: Integer;
  mPlace: TRect;
begin
  Result := AArea.Left;
  FPlaces[ARow] := nil;
  SetLength(FPlaces[ARow], Length(ATags));
  mPadding := AOwner.ScaleValue(TAtlasTagChip.cPadding);
  mWindow.Back := TAtlasColor(TAtlasUiTheme.SystemColor(AOwner, clBtnFace));
  mWindow.Text := TAtlasColor(TAtlasUiTheme.SystemColor(AOwner, clWindowText));
  for mIndex := 0 to High(ATags) do
  begin
    mWidth := ACanvas.TextWidth(ATags[mIndex].Name) + 2 * mPadding;
    if Result + mWidth <= AArea.Right then
    begin
      mPlace := Rect(Result, AArea.Top, Result + mWidth, AArea.Bottom);
      FPlaces[ARow][mIndex] := mPlace;
      mColors := TAtlasTagChipColors.ForTag(ATags[mIndex], mWindow);
      TAtlasTagChip.Fill(ACanvas, mPlace, mColors);
      Inc(mPlace.Left, mPadding);
      TAtlasTagChip.DrawName(ACanvas, mPlace, ATags[mIndex].Name, mColors.Text);
      Result := mPlace.Right + AOwner.ScaleValue(cGap);
    end;
  end;
  // Die übrigen Teile der Zeile schreiben ohne Hintergrund.
  ACanvas.Brush.Style := bsClear;
end;

function TAtlasIssuesTagChips.PlaceOf(ARow, ATag: Integer): TRect;
begin
  Result := TRect.Empty;
  if (ARow >= 0) and (ARow <= High(FPlaces)) and (ATag >= 0) and (ATag <= High(FPlaces[ARow])) then
  begin
    Result := FPlaces[ARow][ATag];
  end;
end;

function TAtlasIssuesTagChips.HitAt(ARow: Integer; const APoint: TPoint): TAtlasIssuesHit;
var
  mIndex: Integer;
begin
  Result := TAtlasIssuesHit.Create(TAtlasIssuesHitKind.Row, ARow);
  if (ARow < 0) or (ARow > High(FPlaces)) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FPlaces[ARow]) do
  begin
    if FPlaces[ARow][mIndex].Contains(APoint) then
    begin
      Result := TAtlasIssuesHit.OfTag(ARow, mIndex);
    end;
  end;
end;

end.
