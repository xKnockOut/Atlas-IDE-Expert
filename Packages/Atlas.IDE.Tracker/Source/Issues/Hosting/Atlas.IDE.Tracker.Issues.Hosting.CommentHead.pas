/// <summary>Kopf über einem Kommentar im Fenster „Atlas-Issue“ (#2455): Bild bzw. Initialen, dahinter Name und Zeit.
/// </summary>
/// <remarks>
/// Kopf über einem Kommentar (#2455), reine VCL ohne Open Tools API:
///   (AB) Anna Berger · vor 3 Tg.
/// - Der Text steht fett in einer Zeile, gedämpft bzw. beim hervorgehobenen Kommentar (#1271) in der Akzentfarbe, und
///   wird mit „…“ gekürzt.
/// - Den Kreis zeichnet TAtlasAvatarPainter. Bei ausgeschalteten Bildern (issues.avatars) fehlt er samt seinem Platz.
/// - Trifft ein Bild ein, zeichnet der Kopf nur neu; schaltet jemand die Bilder um, folgt auch die Höhe.
/// Was im Text und im Tooltip steht, bestimmt der Aufrufer.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.CommentHead;

interface

uses
  Winapi.Messages,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Kopf eines Kommentars.</summary>
  TAtlasIssueCommentHead = class(TCustomControl)
  public const
    /// <summary>Durchmesser des Kreises bei 96 dpi.</summary>
    cMarkSize = 20;
  private
    /// <summary>Person links.</summary>
    FUser: TAtlasTrackerUser;
    /// <summary>Text neben der Person.</summary>
    FText: string;
    /// <summary>Farben; Surface ist die Fläche unter dem Kopf.</summary>
    FColors: TAtlasColors;
    /// <summary>Hervorgehobener Kommentar.</summary>
    FMarked: Boolean;
    /// <summary>Schrift des Texts auf ACanvas setzen.</summary>
    procedure ApplyFont(ACanvas: TCanvas);
    /// <summary>Höhe aus Schrift und Kreis setzen.</summary>
    procedure Fit;
    /// <summary>Andere Schrift, andere Höhe.</summary>
    procedure CMFontChanged(var AMessage: TMessage); message CM_FONTCHANGED;
  protected
    /// <inheritdoc/>
    procedure CreateWnd; override;
    /// <inheritdoc/>
    procedure Resize; override;
    /// <inheritdoc/>
    procedure Paint; override;
  public
    /// <summary>Leerer Kopf; AOwner gibt ihn frei.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Person AUser, Text AText und Tooltip AHint zeigen, auf der Fläche AColors.Surface. AMarked: in der
    /// Akzentfarbe statt gedämpft.</summary>
    procedure SetHead(const AUser: TAtlasTrackerUser; const AText, AHint: string; const AColors: TAtlasColors;
      AMarked: Boolean);
    /// <summary>Kopf auf ACanvas zeichnen.</summary>
    procedure DrawHead(ACanvas: TCanvas);
    /// <summary>Quadrat des Kreises; leer bei ausgeschalteten Bildern.</summary>
    function MarkArea: TRect;
    /// <summary>Platz für den Text.</summary>
    function TextArea: TRect;
    /// <summary>Person links.</summary>
    property User: TAtlasTrackerUser read FUser;
    /// <summary>Text neben der Person.</summary>
    property Text: string read FText;
    /// <summary>Text für Vorleseprogramme; gezeichnet wird aus Text.</summary>
    property Caption;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars;

const
  /// <summary>Abstand zwischen Kreis und Text bei 96 dpi.</summary>
  cMarkGap = 6;

{ TAtlasIssueCommentHead }

constructor TAtlasIssueCommentHead.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque] - [csAcceptsControls];
  FColors := TAtlasColors.Light;
  DoubleBuffered := True;
  ShowHint := True;
  Height := ScaleValue(cMarkSize);
  TAtlasAvatarPainter.Listen(Self,
    procedure
    begin
      // Die Höhe ändert sich nur, wenn jemand die Bilder ein- oder ausgeschaltet hat.
      Fit;
      Invalidate;
    end);
end;

procedure TAtlasIssueCommentHead.CreateWnd;
begin
  inherited CreateWnd;
  Fit;
end;

procedure TAtlasIssueCommentHead.Resize;
begin
  inherited Resize;
  Fit;
end;

procedure TAtlasIssueCommentHead.CMFontChanged(var AMessage: TMessage);
begin
  inherited;
  Fit;
  Invalidate;
end;

procedure TAtlasIssueCommentHead.SetHead(const AUser: TAtlasTrackerUser; const AText, AHint: string;
  const AColors: TAtlasColors; AMarked: Boolean);
begin
  FUser := AUser;
  FText := AText;
  FColors := AColors;
  FMarked := AMarked;
  Caption := AText;
  Hint := AHint;
  Fit;
  Invalidate;
end;

procedure TAtlasIssueCommentHead.ApplyFont(ACanvas: TCanvas);
begin
  ACanvas.Font := Font;
  ACanvas.Font.Style := [TFontStyle.fsBold];
  ACanvas.Font.Color := TColor(FColors.Muted);
  if FMarked then
  begin
    ACanvas.Font.Color := TColor(FColors.Accent);
  end;
end;

procedure TAtlasIssueCommentHead.Fit;
var
  mHeight: Integer;
begin
  // Ohne Fenster lässt sich die Schrift nicht messen; dann steht die Höhe erst mit CreateWnd fest.
  if not HandleAllocated then
  begin
    Exit;
  end;
  ApplyFont(Canvas);
  mHeight := Canvas.TextHeight('Wg');
  if TAtlasAvatarPainter.Enabled then
  begin
    mHeight := Max(mHeight, ScaleValue(cMarkSize));
  end;
  if Height <> mHeight then
  begin
    Height := mHeight;
  end;
end;

function TAtlasIssueCommentHead.MarkArea: TRect;
var
  mSize, mTop: Integer;
begin
  Result := TRect.Empty;
  if TAtlasAvatarPainter.Enabled then
  begin
    mSize := ScaleValue(cMarkSize);
    mTop := (Height - mSize) div 2;
    Result := TRect.Create(0, mTop, mSize, mTop + mSize);
  end;
end;

function TAtlasIssueCommentHead.TextArea: TRect;
begin
  Result := TRect.Create(0, 0, Width, Height);
  if TAtlasAvatarPainter.Enabled then
  begin
    Result.Left := MarkArea.Right + ScaleValue(cMarkGap);
  end;
end;

procedure TAtlasIssueCommentHead.DrawHead(ACanvas: TCanvas);
var
  mArea: TRect;
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := TColor(FColors.Surface);
  ACanvas.FillRect(TRect.Create(0, 0, Width, Height));
  if TAtlasAvatarPainter.Enabled then
  begin
    TAtlasAvatarPainter.Paint(ACanvas, MarkArea, FUser, FColors);
  end;
  ApplyFont(ACanvas);
  mArea := TextArea;
  ACanvas.Brush.Style := bsClear;
  DrawText(ACanvas.Handle, PChar(FText), Length(FText), mArea, DT_LEFT or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX or DT_END_ELLIPSIS);
end;

procedure TAtlasIssueCommentHead.Paint;
begin
  DrawHead(Canvas);
end;

end.
