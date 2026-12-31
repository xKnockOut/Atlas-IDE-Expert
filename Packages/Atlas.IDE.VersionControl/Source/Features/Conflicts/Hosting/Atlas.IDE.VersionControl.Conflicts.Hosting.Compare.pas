/// <summary>Fenster „Merge-Konflikt vergleichen“: eigene und andere Fassung nebeneinander, dazwischen die
/// Basis.</summary>
/// <remarks>
/// Fenster „Merge-Konflikt vergleichen“ (#1892): die Fassungen eines Blocks in Festbreitenschrift nebeneinander,
/// links die eigene, rechts die andere, bei Dreiwege-Marken dazwischen die Basis; die Zeilen ordnet
/// IAtlasConflictPlan.Rows einander zu. Abweichende Zeilen sind grün (eigene) bzw. blau (andere) hinterlegt wie im
/// Editor, eine Lücke steht für eine Zeile, die es auf dieser Seite nicht gibt. Die Knöpfe übernehmen eine Fassung
/// oder beide; Esc schließt ohne Änderung. Das Auflösen macht der Aufrufer. Farben aus der Palette (helles und
/// dunkles Thema), Größen in logischen Pixeln. Reine VCL.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Compare;

interface

uses
  System.Classes,
  System.Types,
  System.UITypes,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.TestSeam,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Zeichnet die Zeilen eines Vergleichs in zwei oder drei Spalten; Größe nach Inhalt (in einer
  /// TScrollBox).</summary>
  TAtlasConflictCompareView = class(TGraphicControl)
  private
    /// <summary>Gezeigte Zeilen.</summary>
    FRows: TArray<TAtlasConflictRow>;
    /// <summary>Seiten von links nach rechts.</summary>
    FParts: TArray<TAtlasConflictPart>;
    /// <summary>Breite einer Spalte in Gerätepixeln.</summary>
    FColumn: Integer;
    /// <summary>Höhe einer Zeile in Gerätepixeln.</summary>
    FRowHeight: Integer;
    /// <summary>Zelle ACell der Seite APart in ARect zeichnen.</summary>
    procedure PaintCell(const ARect: TRect; const ACell: TAtlasConflictCell; APart: TAtlasConflictPart);
  protected
    /// <inheritdoc/>
    procedure Paint; override;
  public
    /// <inheritdoc/>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeilen übernehmen und die Größe danach setzen (misst ohne Fenster); die Spalten füllen zusammen
    /// mindestens AMinWidth Gerätepixel.</summary>
    procedure ShowRows(const ARows: TArray<TAtlasConflictRow>; const AParts: TArray<TAtlasConflictPart>;
      AMinWidth: Integer);
    /// <summary>Breite einer Spalte in Gerätepixeln.</summary>
    property ColumnWidth: Integer read FColumn;
    /// <summary>Höhe einer Zeile in Gerätepixeln.</summary>
    property RowHeight: Integer read FRowHeight;
  end;

  /// <summary>Bildlauffeld, das waagerechtes Rollen meldet, damit die Spaltenköpfe mitgehen.</summary>
  TAtlasConflictScrollBox = class(TScrollBox)
  private
    /// <summary>Empfänger des waagerechten Rollens.</summary>
    FOnScrolled: TNotifyEvent;
    /// <summary>Waagerechte Bildlaufleiste bewegt.</summary>
    procedure WMHScroll(var AMessage: TWMHScroll); message WM_HSCROLL;
  public
    /// <summary>Nach jedem waagerechten Rollen.</summary>
    property OnScrolled: TNotifyEvent read FOnScrolled write FOnScrolled;
  end;

  /// <summary>Dialog mit den Fassungen eines Blocks nebeneinander und den Knöpfen zum Übernehmen.</summary>
  TAtlasConflictCompareDialog = class(TAtlasDialog)
  public const
    /// <summary>Breite des Dialogs (logische Pixel).</summary>
    cDialogWidth = 960;
    /// <summary>Höhe der Ansicht (logische Pixel).</summary>
    cViewHeight = 360;
    /// <summary>ModalResult der drei Knöpfe zum Übernehmen.</summary>
    cTakeMine = 101;
    /// <summary>ModalResult von „Andere“.</summary>
    cTakeTheirs = 102;
    /// <summary>ModalResult von „Beide“.</summary>
    cTakeBoth = 103;
  private
    /// <summary>Ansicht der Spalten.</summary>
    FView: TAtlasConflictCompareView;
    /// <summary>Bildlauffeld um die Ansicht.</summary>
    FScroll: TAtlasConflictScrollBox;
    /// <summary>Zusammenfassung über den Spalten.</summary>
    FSummary: TLabel;
    /// <summary>Spaltenköpfe von links nach rechts.</summary>
    FHeads: TArray<TLabel>;
    /// <summary>Spaltenköpfe über ihre Spalten setzen, auch nach waagerechtem Rollen.</summary>
    procedure PlaceHeads(Sender: TObject);
    /// <summary>Knöpfe zum Übernehmen und Schließen.</summary>
    procedure AddButtons;
  protected
    /// <inheritdoc/>
    procedure ThemeChanged; override;
  public
    /// <summary>Vergleich des Blocks ABlock der Datei AFileName mit den Zeilen ARows.</summary>
    constructor CreateDialog(AOwner: TComponent; const AFileName: string; const ABlock: TConflictBlock;
      const ARows: TArray<TAtlasConflictRow>); overload;
    /// <summary>Modal zeigen; True mit AButton, wenn eine Fassung übernommen werden soll.</summary>
    class function Execute(const AFileName: string; const ABlock: TConflictBlock;
      const ARows: TArray<TAtlasConflictRow>; out AButton: TAtlasConflictButton): Boolean; static;
    /// <summary>Wahl zum ModalResult des Fensters; False beim Schließen.</summary>
    class function ButtonOf(AModalResult: TModalResult; out AButton: TAtlasConflictButton): Boolean; static;
    /// <summary>Ansicht der Spalten (für Tests).</summary>
    [TestSeam]
    property View: TAtlasConflictCompareView read FView;
    /// <summary>Zusammenfassung über den Spalten (für Tests).</summary>
    [TestSeam]
    property SummaryLabel: TLabel read FSummary;
    /// <summary>Spaltenköpfe (für Tests).</summary>
    [TestSeam]
    property Heads: TArray<TLabel> read FHeads;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Columns,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Captions,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Texts;

const
  /// <summary>Mindestbreite einer Spalte in Zeichen.</summary>
  cMinColumnChars = 20;
  /// <summary>Abstand des Texts zum Rand seiner Zelle (logische Pixel).</summary>
  cTextGap = 4;
  /// <summary>Breite eines Tabulators in Zeichen.</summary>
  cTabWidth = 2;
  /// <summary>Höhe der Spaltenköpfe (logische Pixel).</summary>
  cHeaderHeight = 22;
  /// <summary>Breite, die Ränder und Bildlaufleiste der Ansicht im Dialog brauchen (logische Pixel).</summary>
  cViewFrame = 40;

/// <summary>Zelle der Seite APart in ARow.</summary>
function CellOf(const ARow: TAtlasConflictRow; APart: TAtlasConflictPart): TAtlasConflictCell;
begin
  case APart of
    TAtlasConflictPart.Mine:
      Result := ARow.Mine;
    TAtlasConflictPart.Theirs:
      Result := ARow.Theirs;
  else
    Result := ARow.Base;
  end;
end;

{ TAtlasConflictCompareView }

constructor TAtlasConflictCompareView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Font.Name := 'Consolas';
  Font.Size := 10;
end;

procedure TAtlasConflictCompareView.ShowRows(const ARows: TArray<TAtlasConflictRow>;
  const AParts: TArray<TAtlasConflictPart>; AMinWidth: Integer);
var
  mBitmap: Vcl.Graphics.TBitmap;
  mRow: TAtlasConflictRow;
  mPart: TAtlasConflictPart;
  mWidest: Integer;
begin
  FRows := ARows;
  FParts := AParts;
  // Messen über eine Bitmap: Das Steuerelement hat noch kein Fenster seines Formulars.
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    mBitmap.Canvas.Font := Font;
    FRowHeight := mBitmap.Canvas.TextHeight('Ag') + 2;
    mWidest := mBitmap.Canvas.TextWidth('W') * cMinColumnChars;
    for mRow in FRows do
    begin
      for mPart in FParts do
      begin
        mWidest := Max(mWidest, mBitmap.Canvas.TextWidth(TTextColumns.DisplayLine(CellOf(mRow, mPart).Text,
          cTabWidth)));
      end;
    end;
  finally
    mBitmap.Free;
  end;
  FColumn := Max(mWidest + 2 * ScaleValue(cTextGap), AMinWidth div Max(1, Integer(Length(FParts))));
  SetBounds(0, 0, FColumn * Integer(Length(FParts)), Max(1, Integer(Length(FRows))) * FRowHeight);
  Invalidate;
end;

procedure TAtlasConflictCompareView.Paint;
var
  mClip: TRect;
  mRow, mPart, mTop: Integer;
begin
  if FRowHeight <= 0 then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  mClip := Canvas.ClipRect;
  // Nur die sichtbaren Zeilen: Ein Block kann eine ganze Datei umfassen.
  for mRow := Max(0, mClip.Top div FRowHeight) to Min(High(FRows), mClip.Bottom div FRowHeight) do
  begin
    mTop := mRow * FRowHeight;
    for mPart := 0 to High(FParts) do
    begin
      PaintCell(TRect.Create(mPart * FColumn, mTop, (mPart + 1) * FColumn, mTop + FRowHeight),
        CellOf(FRows[mRow], FParts[mPart]), FParts[mPart]);
    end;
  end;
  Canvas.Pen.Color := TColor(TAtlasUiTheme.Colors.Line);
  for mPart := 1 to High(FParts) do
  begin
    Canvas.MoveTo(mPart * FColumn - 1, mClip.Top);
    Canvas.LineTo(mPart * FColumn - 1, mClip.Bottom);
  end;
end;

procedure TAtlasConflictCompareView.PaintCell(const ARect: TRect; const ACell: TAtlasConflictCell;
  APart: TAtlasConflictPart);
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasUiTheme.Colors;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TColor(mColors.Surface);
  if not ACell.Has then
  begin
    Canvas.Brush.Color := TColor(mColors.Gutter);
  end
  else if ACell.Changed and (APart = TAtlasConflictPart.Mine) then
  begin
    Canvas.Brush.Color := TColor(mColors.AddSoft);
  end
  else if ACell.Changed and (APart = TAtlasConflictPart.Theirs) then
  begin
    Canvas.Brush.Color := TColor(mColors.AccentSoft);
  end;
  Canvas.FillRect(ARect);
  if ACell.Has then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := TColor(mColors.Text);
    Canvas.TextOut(ARect.Left + ScaleValue(cTextGap), ARect.Top + 1, TTextColumns.DisplayLine(ACell.Text, cTabWidth));
  end;
end;

{ TAtlasConflictScrollBox }

procedure TAtlasConflictScrollBox.WMHScroll(var AMessage: TWMHScroll);
begin
  inherited;
  if Assigned(FOnScrolled) then
  begin
    FOnScrolled(Self);
  end;
end;

{ TAtlasConflictCompareDialog }

constructor TAtlasConflictCompareDialog.CreateDialog(AOwner: TComponent; const AFileName: string;
  const ABlock: TConflictBlock; const ARows: TArray<TAtlasConflictRow>);
var
  mParts: TArray<TAtlasConflictPart>;
  mHeader, mRow: TWinControl;
  mIndex: Integer;
begin
  inherited CreateDialog(AOwner, TAtlasConflictTexts.Fmt(TAtlasConflictTextId.CompareTitle,
    [ExtractFileName(AFileName)]), cDialogWidth);
  mParts := TArray<TAtlasConflictPart>.Create(TAtlasConflictPart.Mine, TAtlasConflictPart.Theirs);
  if ABlock.BaseLine >= 0 then
  begin
    mParts := TArray<TAtlasConflictPart>.Create(TAtlasConflictPart.Mine, TAtlasConflictPart.Base,
      TAtlasConflictPart.Theirs);
  end;
  FSummary := AddLabel(AddRow(cHeaderHeight), TAtlasConflictCaptions.Summary(ARows));
  mHeader := AddRow(cHeaderHeight);
  mRow := AddRow(cViewHeight);
  FScroll := TAtlasConflictScrollBox.Create(Self);
  FScroll.Parent := mRow;
  FScroll.Align := alClient;
  FScroll.HorzScrollBar.Tracking := True;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.OnScrolled := PlaceHeads;
  FView := TAtlasConflictCompareView.Create(Self);
  FView.Parent := FScroll;
  FView.ShowRows(ARows, mParts, ScaleValue(cDialogWidth - cViewFrame));
  SetLength(FHeads, Length(mParts));
  for mIndex := 0 to High(mParts) do
  begin
    FHeads[mIndex] := AddLabel(mHeader, TAtlasConflictCaptions.Side(mParts[mIndex], ABlock));
  end;
  PlaceHeads(FScroll);
  AddButtons;
  FitHeight;
  AllowResize(mRow);
end;

procedure TAtlasConflictCompareDialog.PlaceHeads(Sender: TObject);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FHeads) do
  begin
    FHeads[mIndex].Left := mIndex * FView.ColumnWidth + ScaleValue(cTextGap) - FScroll.HorzScrollBar.Position;
  end;
end;

procedure TAtlasConflictCompareDialog.AddButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  mButtons.AddButton(TAtlasConflictTexts.Text(TAtlasConflictTextId.TakeMine)).ModalResult := cTakeMine;
  mButtons.AddButton(TAtlasConflictTexts.Text(TAtlasConflictTextId.TakeTheirs)).ModalResult := cTakeTheirs;
  mButtons.AddButton(TAtlasConflictTexts.Text(TAtlasConflictTextId.TakeBoth)).ModalResult := cTakeBoth;
  ActiveControl := mButtons.AddButton(TAtlasConflictTexts.Text(TAtlasConflictTextId.CompareClose),
    TAtlasButtonKind.Cancel);
end;

procedure TAtlasConflictCompareDialog.ThemeChanged;
begin
  inherited;
  // Das Fenster entsteht schon im geerbten Konstruktor, die Ansicht erst danach.
  if FView <> nil then
  begin
    FView.Invalidate;
  end;
end;

class function TAtlasConflictCompareDialog.Execute(const AFileName: string; const ABlock: TConflictBlock;
  const ARows: TArray<TAtlasConflictRow>; out AButton: TAtlasConflictButton): Boolean;
var
  mDialog: TAtlasConflictCompareDialog;
begin
  mDialog := TAtlasConflictCompareDialog.CreateDialog(nil, AFileName, ABlock, ARows);
  try
    Result := ButtonOf(mDialog.ShowModal, AButton);
  finally
    mDialog.Free;
  end;
end;

class function TAtlasConflictCompareDialog.ButtonOf(AModalResult: TModalResult;
  out AButton: TAtlasConflictButton): Boolean;
begin
  Result := True;
  AButton := TAtlasConflictButton.Compare;
  case AModalResult of
    cTakeMine:
      AButton := TAtlasConflictButton.Mine;
    cTakeTheirs:
      AButton := TAtlasConflictButton.Theirs;
    cTakeBoth:
      AButton := TAtlasConflictButton.Both;
  else
    Result := False;
  end;
end;

end.
