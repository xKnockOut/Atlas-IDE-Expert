/// <summary>Zeile der Optionsseite mit gemessener, umbrechender Beschriftung links und Eingabefeld ab einer festen
/// Spalte.</summary>
/// <remarks>
/// Zeile der Optionsseite mit Beschriftung links und Eingabefeld ab einer festen Spalte (Zahl, Auswahl, Taste).
/// Vorher stand das Feld immer an der Spalte, die Beschriftung wurde weder gemessen noch umbrochen: War sie länger
/// als die Spalte, lag das Feld darüber (#3554). Jetzt misst die Zeile die Beschriftung; passt sie nicht vor die
/// Spalte, bricht sie innerhalb der Spalte um und die Zeile wird so hoch wie nötig. Die Felder setzt die Seite
/// selbst an die Spalte (Column); die Zeile fasst sie nicht an.
/// Die Höhe hängt nur von Text, Schrift und Spalte ab, nicht von der Breite der Zeile: Sie ändert sich beim Aufbau,
/// bei neuer Schrift und beim Skalieren, nie mitten im Ausrichten der Seite (die VCL verwürfe die
/// Nachforderung).</remarks>
unit Atlas.Vcl.Options.CaptionRow;

interface

uses
  System.Classes,
  Winapi.Messages,
  Vcl.Controls,
  Atlas.Vcl.Controls.WrapLabel;

type
  TAtlasSettingsCaptionRow = class(TWinControl)
  public const
    /// <summary>Höhe einer einzeiligen Zeile in Pixeln (bei 96 dpi).</summary>
    cRowHeight = 26;
    /// <summary>Oberkante der Beschriftung: auf Höhe des Textes im Feld; derselbe Rand unter einer umbrochenen.
    /// </summary>
    cCaptionTop = 5;
    /// <summary>Mindestabstand zwischen Beschriftung und Spalte der Felder.</summary>
    cCaptionGap = 8;
  private
    FCaption: TAtlasWrapLabel;
    // In Pixeln der aktuellen Skalierung; ChangeScale rechnet sie mit um.
    FColumn: Integer;
    FGap: Integer;
    FMinHeight: Integer;
    FCaptionTop: Integer;
    FWrapped: Boolean;
    FArranging: Boolean;
    /// <summary>Neue Schrift: erst an die Beschriftung weiterreichen, dann Beschriftung und Feld neu
    /// anordnen.</summary>
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
  protected
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Beschriftung ACaption; Felder beginnen bei AColumn (logische Pixel, 96 dpi). Erst nach dem
    /// Einhängen (Parent) aufrufen: skaliert wird nach der Auflösung der Zeile.</summary>
    procedure SetCaption(const ACaption: string; AColumn: Integer);
    /// <summary>Beschriftung messen, bei Bedarf in der Spalte umbrechen, Höhe setzen.</summary>
    procedure Arrange;
    /// <summary>Umbrechende Beschriftung links in der Zeile; gehört der Zeile.</summary>
    property CaptionLabel: TAtlasWrapLabel read FCaption;
    /// <summary>Linke Kante der Felder in Pixeln.</summary>
    property Column: Integer read FColumn;
    /// <summary>Beschriftung passte nicht vor die Spalte und ist umbrochen.</summary>
    property Wrapped: Boolean read FWrapped;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.Vcl.Forms.Dialog;

{ TAtlasSettingsCaptionRow }

constructor TAtlasSettingsCaptionRow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Zeichnet nichts selbst: Der Hintergrund des Reiters scheint durch.
  ControlStyle := ControlStyle + [csAcceptsControls, csParentBackground] - [csOpaque];
  ParentBackground := True;
  ParentColor := True;
  FCaption := TAtlasWrapLabel.Create(Self);
  FCaption.Parent := Self;
end;

procedure TAtlasSettingsCaptionRow.SetCaption(const ACaption: string; AColumn: Integer);
begin
  FColumn := ScaleValue(AColumn);
  FGap := ScaleValue(cCaptionGap);
  FMinHeight := ScaleValue(cRowHeight);
  FCaptionTop := ScaleValue(cCaptionTop);
  // Erst die Breite, dann der Text: Die Höhe entsteht gleich bei der richtigen Breite.
  FCaption.Width := Max(1, FColumn - FGap);
  FCaption.Caption := ACaption;
  Arrange;
end;

procedure TAtlasSettingsCaptionRow.Arrange;
begin
  if FArranging or (FCaption = nil) or (FColumn <= 0) then
  begin
    Exit;
  end;
  FArranging := True;
  try
    FCaption.Left := 0;
    FCaption.Top := FCaptionTop;
    // Die Beschriftung hat immer die Breite bis zur Spalte: Ein kurzer Text bleibt einzeilig, ein langer bricht
    // um, und TAtlasWrapLabel rechnet die Höhe dazu.
    FCaption.Width := Max(1, FColumn - FGap);
    FWrapped := TAtlasDialog.TextWidth(FCaption.Font, FCaption.Caption) > FCaption.Width;
    Height := Max(FMinHeight, FCaption.Top + FCaption.Height + FCaptionTop);
  finally
    FArranging := False;
  end;
end;

procedure TAtlasSettingsCaptionRow.CMFontChanged(var Message: TMessage);
begin
  // inherited reicht die Schrift zuerst an die Beschriftung weiter (ParentFont).
  inherited;
  Arrange;
end;

procedure TAtlasSettingsCaptionRow.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited ChangeScale(M, D, isDpiChange);
  FColumn := MulDiv(FColumn, M, D);
  FGap := MulDiv(FGap, M, D);
  FMinHeight := MulDiv(FMinHeight, M, D);
  FCaptionTop := MulDiv(FCaptionTop, M, D);
  Arrange;
end;

end.
