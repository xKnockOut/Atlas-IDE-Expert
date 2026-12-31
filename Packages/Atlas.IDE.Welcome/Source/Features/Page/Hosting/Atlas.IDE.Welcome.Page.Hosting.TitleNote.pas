/// <summary>Zusatz rechts in der Titelzeile einer Kachel: gedämpfter Text, der dem Titel nachgibt.</summary>
/// <remarks>
/// Zusatz der eigenen Kacheln (#3807), etwa „12 · vor 2 Min.“: Die Fläche füllt den Rest der Titelzeile zwischen dem
/// Griff und den Werkzeugen von „Seite anpassen“ und zeichnet den Text rechtsbündig auf Höhe des Titels. Sie misst
/// erst beim Zeichnen (vorher gibt es kein Fenster) und fängt keine Maus: Rechtsklick und Ziehen erreichen weiter die
/// Titelzeile. Wird es eng, kürzt der Text mit „…“ und entfällt, bevor er den Titel berührt.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.TitleNote;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls;

type
  /// <summary>Fläche mit dem Zusatz in einer Titelzeile; liegt mit alClient neben dem Titel.</summary>
  TAtlasWelcomeTitleNote = class(TGraphicControl)
  private
    FTitle: TLabel;
    FNote: string;
    /// <summary>Setzt den Text und zeichnet neu, wenn er sich ändert.</summary>
    procedure SetNote(const AValue: string);
  protected
    procedure Paint; override;
  public
    /// <summary>Legt die Fläche neben ATitle in dessen Titelzeile.</summary>
    constructor CreateFor(ATitle: TLabel);
    /// <summary>Der Text; '' zeichnet nichts.</summary>
    property Note: string read FNote write SetNote;
  end;

implementation

uses
  System.Types,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Layout,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Abstand zum Titel und zum rechten Rand (logische Pixel bei 96 dpi).</summary>
  cTitleGap = 12;
  cRightGap = 4;

{ TAtlasWelcomeTitleNote }

constructor TAtlasWelcomeTitleNote.CreateFor(ATitle: TLabel);
begin
  inherited Create(ATitle.Owner);
  FTitle := ATitle;
  // Gesperrt findet die Titelzeile die Fläche bei der Maus nicht; gezeichnet wird trotzdem in der gedämpften Farbe.
  Enabled := False;
  Align := alClient;
  Parent := ATitle.Parent;
end;

procedure TAtlasWelcomeTitleNote.SetNote(const AValue: string);
begin
  if FNote <> AValue then
  begin
    FNote := AValue;
    Invalidate;
  end;
end;

procedure TAtlasWelcomeTitleNote.Paint;
var
  mRect: TRect;
  mText: string;
  mRight, mWidth: Integer;
begin
  if FNote = '' then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  Canvas.Font.Color := TAtlasUiTheme.SystemColor(Self, clGrayText);
  Canvas.Brush.Style := bsClear;
  mText := FNote;
  mRight := Width - ScaleValue(cRightGap);
  mWidth := TAtlasOwnTileLayout.NoteWidth(Canvas.TextWidth(mText), mRight, FTitle.Left + FTitle.Width - Left,
    ScaleValue(cTitleGap));
  if mWidth > 0 then
  begin
    mRect := TRect.Create(mRight - mWidth, FTitle.Top - Top, mRight, Height);
    Canvas.TextRect(mRect, mText, [tfSingleLine, tfRight, tfEndEllipsis, tfNoPrefix]);
  end;
end;

end.
