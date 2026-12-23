/// <summary>Hinweisleiste im Editorfenster: eine Zeile Text links, Knöpfe rechts.</summary>
/// <remarks>
/// Gezeichnet wie die übrigen Editorleisten (TAtlasEditorBar: Höhe nach DPI, Klick beim Loslassen, Tooltips). Inhalt,
/// Lage, Treffer und Tooltips kommen aus Atlas.Plugin.Editor.NoticeBar; die Leiste misst und zeichnet nur und meldet
/// Klicks mit dem Schlüssel des Inhalts. Genutzt über erzeugten Dateien (#3855) und für Merge-Risiken (#3637).
/// </remarks>
unit Atlas.Vcl.Controls.NoticeBar;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Plugin.Editor.NoticeBar,
  Atlas.Vcl.Controls.EditorBar;

type
  /// <summary>Klick auf Knopf AButton (Index im Inhalt) des Hinweises mit dem Schlüssel AKey.</summary>
  TAtlasNoticeClick = reference to procedure(const AKey: string; AButton: Integer);

  /// <summary>Leiste mit einem Hinweis; ohne Inhalt leer.</summary>
  TAtlasNoticeBar = class(TAtlasEditorBar)
  private
    FView: TAtlasNoticeView;
    FPlaces: TAtlasNoticeLayout;
    FOnButton: TAtlasNoticeClick;
    /// <summary>Teile nach Inhalt und Größe anordnen; ohne Fenster (Text messen) später.</summary>
    procedure PlaceParts;
  protected
    /// <inheritdoc/>
    function PartAt(AX, AY: Integer): Integer; override;
    /// <inheritdoc/>
    function PartHint(APart: Integer): string; override;
    /// <inheritdoc/>
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); override;
    /// <inheritdoc/>
    procedure Paint; override;
    /// <inheritdoc/>
    procedure Resize; override;
  public
    /// <summary>Inhalt AView zeigen; bei gleichem Inhalt geschieht nichts.</summary>
    procedure SetView(const AView: TAtlasNoticeView);
    /// <summary>Fläche des Knopfs AIndex (Client); leer, wenn es ihn nicht gibt.</summary>
    function ButtonRect(AIndex: Integer): TRect;
    /// <summary>Wie ein Klick auf den Punkt (Client): meldet OnButton, wenn dort ein Knopf ist.</summary>
    procedure ClickAt(AX, AY: Integer);
    /// <summary>Angezeigter Inhalt.</summary>
    property View: TAtlasNoticeView read FView;
    /// <summary>Klick auf einen Knopf.</summary>
    property OnButton: TAtlasNoticeClick read FOnButton write FOnButton;
  end;

implementation

uses
  Vcl.Graphics;

const
  /// <summary>Rand, Abstand und Einzug bei 96 DPI (TAtlasNoticeMetrics).</summary>
  cPadding = 8;
  cSpacing = 6;
  cInset = 3;

{ TAtlasNoticeBar }

procedure TAtlasNoticeBar.PlaceParts;
var
  mMetrics: TAtlasNoticeMetrics;
begin
  if HandleAllocated then
  begin
    mMetrics.Width := ClientWidth;
    mMetrics.Height := ClientHeight;
    mMetrics.Pad := Scale(cPadding);
    mMetrics.Gap := Scale(cSpacing);
    mMetrics.Inset := Scale(cInset);
    Canvas.Font := Font;
    FPlaces := TAtlasNoticeLayout.Place(FView, mMetrics,
      function(AText: string): Integer
      begin
        Result := Canvas.TextWidth(AText);
      end);
  end;
end;

procedure TAtlasNoticeBar.SetView(const AView: TAtlasNoticeView);
begin
  if not FView.Same(AView) then
  begin
    FView := AView;
    PlaceParts;
    // Auch unter der ruhenden Maus gilt der Tooltip des neuen Inhalts.
    Hint := PartHint(Hot);
    Invalidate;
  end;
end;

function TAtlasNoticeBar.ButtonRect(AIndex: Integer): TRect;
begin
  Result := TRect.Empty;
  if (AIndex >= 0) and (AIndex <= High(FPlaces.Buttons)) then
  begin
    Result := FPlaces.Buttons[AIndex];
  end;
end;

procedure TAtlasNoticeBar.ClickAt(AX, AY: Integer);
begin
  PartClicked(PartAt(AX, AY), [], AX, AY);
end;

procedure TAtlasNoticeBar.Resize;
begin
  inherited Resize;
  PlaceParts;
end;

function TAtlasNoticeBar.PartAt(AX, AY: Integer): Integer;
begin
  Result := FPlaces.PartAt(AX, AY);
end;

function TAtlasNoticeBar.PartHint(APart: Integer): string;
begin
  Result := TAtlasNoticeLayout.HintOf(FView, APart);
end;

procedure TAtlasNoticeBar.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  if (APart <> cPartNone) and Assigned(FOnButton) then
  begin
    FOnButton(FView.Key, APart);
  end;
end;

procedure TAtlasNoticeBar.Paint;
var
  mIndex: Integer;
  mRect: TRect;
  mText: string;
begin
  // Schrift und Auflösung können sich seit dem letzten Anordnen geändert haben.
  PlaceParts;
  PaintChrome(True);
  Canvas.Font := Font;
  for mIndex := 0 to High(FPlaces.Buttons) do
  begin
    PaintButtonFace(FPlaces.Buttons[mIndex], FView.Buttons[mIndex].Caption, mIndex, True);
  end;
  mRect := FPlaces.Text;
  if not mRect.IsEmpty then
  begin
    mText := FPlaces.ShownText;
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := TColor(Colors.Accent);
    if FView.Warning then
    begin
      Canvas.Font.Color := TColor(Colors.Warn);
    end;
    Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix]);
  end;
end;

end.
