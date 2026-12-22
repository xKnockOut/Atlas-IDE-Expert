/// <summary>Leiste der Merge-Risiken im Editorfenster: links die Warnung, rechts Anzeigen, Trotzdem zusammenführen und
/// ✕.</summary>
/// <remarks>
/// Leiste der Merge-Risiken (#3637) im Editorfenster: links die Warnung in Warnfarbe, rechts die Knöpfe, die es zum
/// Stand gibt. Passt die Warnung nicht neben die Knöpfe, steht dort die kurze Fassung, gekürzt mit „…“; der Hinweis
/// zeigt immer den vollen Text. Gezeichnet wie die übrigen Editorleisten (TAtlasEditorBar: Höhe nach DPI, Klick beim
/// Loslassen, kein Fokus). Stand und Klicks setzt Atlas.IDE.VersionControl.MergeRisks.Hosting.Bar.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Vcl.Controls.EditorBar,
  Atlas.IDE.VersionControl.MergeRisks.Contract;

type
  /// <summary>Gezeichnete Leiste für ein Editorfenster.</summary>
  TAtlasMergeRisksBarView = class(TAtlasEditorBar)
  private
    /// <summary>Gezeigter Stand.</summary>
    FView: TAtlasMergeRiskBarView;
    /// <summary>Flächen der Knöpfe (Client); leer = gibt es nicht.</summary>
    FRects: array[TAtlasMergeRiskButton] of TRect;
    /// <summary>Empfänger der Klicks (OnButton).</summary>
    FOnButton: TProc<TAtlasMergeRiskButton>;
    /// <summary>Stellt die sichtbaren Knöpfe von rechts nach links; ohne Fenster holen Resize und Paint das nach.
    /// </summary>
    procedure Arrange;
    /// <summary>Fläche für die Warnung: bis zum ersten Knopf.</summary>
    function TextRect: TRect;
  protected
    /// <inheritdoc/>
    function PartAt(AX, AY: Integer): Integer; override;
    /// <inheritdoc/>
    function PartHint(APart: Integer): string; override;
    /// <inheritdoc/>
    function PartEnabled(APart: Integer): Boolean; override;
    /// <inheritdoc/>
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); override;
    /// <summary>Zeichnet Fläche, Warnung und Knöpfe.</summary>
    procedure Paint; override;
    /// <summary>Ordnet die Knöpfe zur neuen Breite.</summary>
    procedure Resize; override;
  public
    /// <summary>Gibt es den Knopf zum Stand AView?</summary>
    class function Offers(const AView: TAtlasMergeRiskBarView; AButton: TAtlasMergeRiskButton): Boolean; static;
    /// <summary>Zeigt den Stand AView.</summary>
    procedure SetView(const AView: TAtlasMergeRiskBarView);
    /// <summary>Fläche eines Knopfs (Client); leer, wenn es ihn nicht gibt oder die Leiste kein Fenster hat.</summary>
    function ButtonRect(AButton: TAtlasMergeRiskButton): TRect;
    /// <summary>Warnung, die neben die Knöpfe passt: der volle oder der kurze Text.</summary>
    function FittingText: string;
    /// <summary>Wie ein Klick am Punkt (Client).</summary>
    procedure ClickAt(AX, AY: Integer);
    /// <summary>Klick auf einen Knopf.</summary>
    property OnButton: TProc<TAtlasMergeRiskButton> read FOnButton write FOnButton;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Captions;

const
  /// <summary>Rand links und rechts, auch im Knopf neben dem Text.</summary>
  cEdge = 8;
  /// <summary>Abstand zwischen Knöpfen und zur Warnung.</summary>
  cSpacing = 6;
  /// <summary>Abstand der Knöpfe zum oberen und unteren Rand.</summary>
  cButtonInset = 3;

{ TAtlasMergeRisksBarView }

class function TAtlasMergeRisksBarView.Offers(const AView: TAtlasMergeRiskBarView;
  AButton: TAtlasMergeRiskButton): Boolean;
begin
  Result := (AButton = TAtlasMergeRiskButton.Close) or
    ((AButton = TAtlasMergeRiskButton.Show) and AView.CanShow) or
    ((AButton = TAtlasMergeRiskButton.Merge) and AView.CanMerge);
end;

procedure TAtlasMergeRisksBarView.Arrange;
var
  mButton: TAtlasMergeRiskButton;
  mRight: Integer;
begin
  if not HandleAllocated then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  mRight := ClientWidth - Scale(cEdge);
  for mButton := High(TAtlasMergeRiskButton) downto Low(TAtlasMergeRiskButton) do
  begin
    FRects[mButton] := TRect.Empty;
    if Offers(FView, mButton) then
    begin
      FRects[mButton] := TRect.Create(mRight - Canvas.TextWidth(TAtlasMergeRisksCaptions.ButtonText(mButton)) -
        Scale(2 * cEdge), Scale(cButtonInset), mRight, ClientHeight - Scale(cButtonInset));
      mRight := FRects[mButton].Left - Scale(cSpacing);
    end;
  end;
end;

function TAtlasMergeRisksBarView.TextRect: TRect;
var
  mRect: TRect;
begin
  Result := TRect.Create(Scale(cEdge), 0, ClientWidth - Scale(cEdge), ClientHeight);
  for mRect in FRects do
  begin
    if not mRect.IsEmpty and (mRect.Left - Scale(cSpacing) < Result.Right) then
    begin
      Result.Right := mRect.Left - Scale(cSpacing);
    end;
  end;
end;

function TAtlasMergeRisksBarView.FittingText: string;
begin
  Result := FView.Text;
  if HandleAllocated and (Canvas.TextWidth(Result) > TextRect.Width) then
  begin
    Result := FView.ShortText;
  end;
end;

procedure TAtlasMergeRisksBarView.SetView(const AView: TAtlasMergeRiskBarView);
begin
  FView := AView;
  Hint := AView.Text;
  Arrange;
  Invalidate;
end;

function TAtlasMergeRisksBarView.ButtonRect(AButton: TAtlasMergeRiskButton): TRect;
begin
  Result := FRects[AButton];
end;

procedure TAtlasMergeRisksBarView.ClickAt(AX, AY: Integer);
begin
  PartClicked(PartAt(AX, AY), [], AX, AY);
end;

procedure TAtlasMergeRisksBarView.Resize;
begin
  inherited Resize;
  Arrange;
end;

function TAtlasMergeRisksBarView.PartAt(AX, AY: Integer): Integer;
var
  mButton: TAtlasMergeRiskButton;
begin
  Result := cPartNone;
  for mButton := Low(TAtlasMergeRiskButton) to High(TAtlasMergeRiskButton) do
  begin
    // Leere Flächen enthalten keinen Punkt: Knöpfe, die es nicht gibt, fallen heraus.
    if FRects[mButton].Contains(TPoint.Create(AX, AY)) then
    begin
      Result := Ord(mButton);
    end;
  end;
end;

function TAtlasMergeRisksBarView.PartEnabled(APart: Integer): Boolean;
begin
  Result := APart <> cPartNone;
end;

function TAtlasMergeRisksBarView.PartHint(APart: Integer): string;
begin
  Result := FView.Text;
  if PartEnabled(APart) then
  begin
    Result := TAtlasMergeRisksCaptions.ButtonHint(TAtlasMergeRiskButton(APart));
  end;
end;

procedure TAtlasMergeRisksBarView.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  if PartEnabled(APart) and Assigned(FOnButton) then
  begin
    FOnButton(TAtlasMergeRiskButton(APart));
  end;
end;

procedure TAtlasMergeRisksBarView.Paint;
var
  mButton: TAtlasMergeRiskButton;
  mRect: TRect;
  mText: string;
begin
  Arrange;
  PaintChrome(True);
  Canvas.Font := Font;
  for mButton := Low(TAtlasMergeRiskButton) to High(TAtlasMergeRiskButton) do
  begin
    if not FRects[mButton].IsEmpty then
    begin
      PaintButtonFace(FRects[mButton], TAtlasMergeRisksCaptions.ButtonText(mButton), Ord(mButton), True);
    end;
  end;
  mRect := TextRect;
  if mRect.Right > mRect.Left then
  begin
    mText := FittingText;
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := TColor(Colors.Warn);
    Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix]);
  end;
end;

end.
