/// <summary>Dialoge „Schriften und Farben“ (#741), reine VCL.</summary>
/// <remarks>Übersicht mit zwei Seiten:
///   Schriften (3) | Farben (2)
///   Schrift            Selbst gesetzt  Geerbt  Hinweis
///   Segoe UI 9         1               2       Schrift des Formulars
///   Tahoma 8           14              0
///   MS Sans Serif 8    1               0       Ausreißer   (fett)
///                                              [Ersetzen …] [Schließen]
/// Ein Klick auf eine Zeile meldet die Komponenten (Auswahl im Designer),
/// „Ersetzen …“ schließt mit der Zeile. Ersetzen-Dialog: Ziel aus den anderen
/// Einträgen oder „Andere …“ (Schrift- bzw. Farbwahl), Häkchen für Name,
/// Größe, Stil und Farbe, „Nur markierte Komponenten“.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.FontsDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.IDE.Designer.Forms.Contract.FontsColors,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.IDE.Designer.Forms.Hosting.Dialog;

type
  TAtlasFontsAction = (Close, ReplaceFont, ReplaceColor);

  /// <summary>Wo der Dialog steht: Reiter (auch Vorgabe beim Öffnen) und gewählte Zeile (-1 ohne).</summary>
  TAtlasFontsPlace = record
    Tab: Integer;
    Row: Integer;
  end;

  TAtlasFontsDialog = class(TAtlasDesignerDialog)
  public const
    cDialogWidth = 560;
    cListHeight = 300;
  private
    FLogic: TAtlasDesignerLogic;
    FFontRows: TArray<TAtlasFontRow>;
    FColorRows: TArray<TAtlasColorRow>;
    FPages: TPageControl;
    FFonts: TListView;
    FColors: TListView;
    FOnSelect: TProc<TArray<string>>;
    FAction: TAtlasFontsAction;
    /// <summary>Seite ACaption mit einer Liste mit den Spalten AColumns.</summary>
    function AddList(const ACaption: string; const AColumns: array of string): TListView;
    /// <summary>Legt die Knöpfe an.</summary>
    procedure AddButtons;
    /// <summary>Füllt die Listen mit den Zeilen.</summary>
    procedure Fill;
    /// <summary>Klick in eine Liste: markiert die Komponenten der Zeile.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Zeichnet Zeilen, die vom Formular abweichen, hervorgehoben.</summary>
    procedure ListDrawItem(Sender: TCustomListView; AItem: TListItem; AState: TCustomDrawState;
      var ADefaultDraw: Boolean);
    /// <summary>Zeichnet in der Spalte Farbe ein Farbfeld.</summary>
    procedure ColorDrawSubItem(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer;
      AState: TCustomDrawState; var ADefaultDraw: Boolean);
    /// <summary>Ersetzen der gewählten Schrift bzw. Farbe.</summary>
    procedure ReplaceClick(Sender: TObject);
  public
    /// <summary>Dialog für das Formular AForm mit den Zeilen der Schriften und Farben.</summary>
    constructor CreateDialog(AOwner: TComponent; const AForm: string; const AFontRows: TArray<TAtlasFontRow>;
      const AColorRows: TArray<TAtlasColorRow>; const AOnSelect: TProc<TArray<string>>; ALogic: TAtlasDesignerLogic);
    /// <summary>Namen der Stile in Bitreihenfolge (fett, kursiv, unterstrichen, durchgestrichen).</summary>
    class function StyleNames: TArray<string>; static;
    /// <summary>Schrift als Schlüssel: Name, Größe, Stil als Bitmaske, Farbe als Text.</summary>
    class function KeyOf(AFont: TFont): TAtlasFontKey; static;
    /// <summary>Modal zeigen; ATab: Seite beim Öffnen und danach, ARow: Zeile für „Ersetzen“.</summary>
    class function Execute(ALogic: TAtlasDesignerLogic; const AForm: string; const AFontRows: TArray<TAtlasFontRow>;
      const AColorRows: TArray<TAtlasColorRow>; const AOnSelect: TProc<TArray<string>>;
      var APlace: TAtlasFontsPlace): TAtlasFontsAction; static;
    /// <summary>Zeile der Daten für „Ersetzen“ (#3878): gewählte Schrift bzw. bei AColor Farbe, nicht die
    /// Anzeigeposition der sortierten Liste; -1 ohne Auswahl.</summary>
    function ChosenRow(AColor: Boolean): Integer;
    /// <summary>Liste der Schriften.</summary>
    property Fonts: TListView read FFonts;
    /// <summary>Liste der Farben.</summary>
    property Colors: TListView read FColors;
  end;

  TAtlasFontReplace = record
    Font: TAtlasFontKey;
    Color: string;
    Parts: TAtlasFontParts;
    OnlySelected: Boolean;
  end;

  TAtlasFontReplaceDialog = class(TAtlasDesignerDialog)
  private
    FLogic: TAtlasDesignerLogic;
    FIsFont: Boolean;
    FFontTargets: TArray<TAtlasFontKey>;
    FColorTargets: TArray<string>;
    FTarget: TComboBox;
    FParts: array [TAtlasFontPart] of TCheckBox;
    FOnlySelected: TCheckBox;
    /// <summary>Auswahl des Ziels mit ATargets.</summary>
    procedure AddTarget(const ATargets: TArray<string>);
    /// <summary>Kästchen der Teile und „nur Auswahl“; AHasSelection schaltet es frei.</summary>
    procedure AddOptions(AHasSelection: Boolean);
    /// <summary>Legt die Knöpfe an.</summary>
    procedure AddButtons;
    /// <summary>„Andere …“: Schrift- bzw. Farbdialog.</summary>
    procedure OtherClick(Sender: TObject);
    /// <summary>Gewählte Ersetzung.</summary>
    function Choice: TAtlasFontReplace;
  public
    /// <summary>Dialog mit dem Titel ATitle; AIsFont: Schrift, sonst Farbe.</summary>
    constructor CreateDialog(AOwner: TComponent; const ATitle: string; AIsFont, AHasSelection: Boolean;
      const ATargets: TArray<string>; ALogic: TAtlasDesignerLogic);
    /// <summary>Fragt das Ziel für die Schrift AFrom aus ATargets; False bei Abbruch.</summary>
    class function ExecuteFont(ALogic: TAtlasDesignerLogic; const AFrom: TAtlasFontKey;
      const ATargets: TArray<TAtlasFontKey>; AHasSelection: Boolean; out AReplace: TAtlasFontReplace): Boolean; static;
    /// <summary>Fragt das Ziel für die Farbe AFrom aus ATargets; False bei Abbruch.</summary>
    class function ExecuteColor(ALogic: TAtlasDesignerLogic; const AFrom: string; const ATargets: TArray<string>;
      AHasSelection: Boolean; out AReplace: TAtlasFontReplace): Boolean; static;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.Vcl.Theme.Service,
  System.Types,
  System.UITypes,
  Vcl.Dialogs,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

const
  cColumnWidth = 110;
  cWideColumn = 180;
  cComboWidth = 260;
  /// <summary>Spalte der Farbe in der Liste der Farben; das Muster steht in der Spalte davor.</summary>
  cColorColumn = 1;
  /// <summary>Abstand des Farbmusters zum Rand der Zelle.</summary>
  cSwatchInsetX = 4;
  cSwatchInsetY = 3;
  /// <summary>Abstand zwischen Beschriftung und Auswahlliste darunter.</summary>
  cLabelGap = 4;
  /// <summary>Teile einer Schrift (Name, Größe, Stil, Farbe), je eine Spalte.</summary>
  cPartCount = Ord(High(TAtlasFontPart)) + 1;

function UiText(AId: TAtlasDesignerTextId): string;
begin
  Result := TAtlasDesignerStrings.Text(AId);
end;

{ TAtlasFontsDialog }

constructor TAtlasFontsDialog.CreateDialog(AOwner: TComponent; const AForm: string;
  const AFontRows: TArray<TAtlasFontRow>; const AColorRows: TArray<TAtlasColorRow>;
  const AOnSelect: TProc<TArray<string>>; ALogic: TAtlasDesignerLogic);
begin
  inherited CreateDesignerDialog(AOwner, TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerFontsTitle, [AForm]),
    cDialogWidth, bsSizeToolWin);
  FLogic := ALogic;
  FFontRows := AFontRows;
  FColorRows := AColorRows;
  FOnSelect := AOnSelect;
  ClientHeight := ScaleValue(cListHeight);
  AddButtons;
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.Align := alClient;
  FPages.AlignWithMargins := True;
  FPages.Margins.SetBounds(Gap, Gap, Gap, 0);
  FFonts := AddList(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerFontsFontsTab, [Length(AFontRows)]),
    [UiText(TAtlasDesignerTextId.DesignerFontsFont), UiText(TAtlasDesignerTextId.DesignerFontsOwn),
    UiText(TAtlasDesignerTextId.DesignerFontsInherit), UiText(TAtlasDesignerTextId.DesignerFontsNote)]);
  FColors := AddList(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerFontsColorsTab, [Length(AColorRows)]),
    [UiText(TAtlasDesignerTextId.DesignerFontsSample), UiText(TAtlasDesignerTextId.DesignerFontsColor),
    UiText(TAtlasDesignerTextId.DesignerFontsCount), UiText(TAtlasDesignerTextId.DesignerFontsNote)]);
  FColors.OnCustomDrawSubItem := ColorDrawSubItem;
  Fill;
end;

function FontLine(ALogic: TAtlasDesignerLogic; const AFont: TAtlasFontKey): string;
begin
  Result := ALogic.Model.FontsColors.FontText(AFont, TAtlasFontsDialog.StyleNames);
  if not SameText(AFont.Color, 'clWindowText') then
  begin
    Result := Result + ', ' + AFont.Color;
  end;
end;

{ TAtlasFontsDialog }

function TAtlasFontsDialog.AddList(const ACaption: string; const AColumns: array of string): TListView;
var
  mSheet: TTabSheet;
  mIndex: Integer;
  mColumn: TListColumn;
begin
  mSheet := TTabSheet.Create(Self);
  mSheet.PageControl := FPages;
  mSheet.Caption := ACaption;
  Result := TAtlasListView.Create(Self);
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung über TAtlasListRows.RowIndexOf.
  TAtlasListView.MakeSortable(Result);
  Result.Parent := mSheet;
  Result.Align := alClient;
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  for mIndex := 0 to High(AColumns) do
  begin
    mColumn := Result.Columns.Add;
    mColumn.Caption := AColumns[mIndex];
    mColumn.Width := ScaleValue(cColumnWidth);
    if mIndex = 0 then
    begin
      mColumn.Width := ScaleValue(cWideColumn);
    end;
  end;
  Result.OnClick := ListClick;
  Result.OnCustomDrawItem := ListDrawItem;
end;

procedure TAtlasFontsDialog.AddButtons;
var
  mButtons: TFlowPanel;
  mButton: TButton;
begin
  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alBottom;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.FlowStyle := fsRightLeftTopBottom;
  mButtons.AlignWithMargins := True;
  mButtons.Margins.SetBounds(Gap, Gap, Gap, Gap);
  mButton := TButton.Create(Self);
  mButton.Parent := mButtons;
  mButton.Caption := UiText(TAtlasDesignerTextId.DesignerFontsClose);
  mButton.Cancel := True;
  mButton.ModalResult := mrCancel;
  mButton := TButton.Create(Self);
  mButton.Parent := mButtons;
  mButton.Caption := UiText(TAtlasDesignerTextId.DesignerFontsReplace);
  mButton.AlignWithMargins := True;
  mButton.Margins.SetBounds(0, 0, Gap, 0);
  mButton.OnClick := ReplaceClick;
end;

procedure TAtlasFontsDialog.Fill;
var
  mRow: TAtlasFontRow;
  mColor: TAtlasColorRow;
  mItem: TListItem;
begin
  FFonts.Items.BeginUpdate;
  try
    for mRow in FFontRows do
    begin
      mItem := FFonts.Items.Add;
      mItem.Caption := FontLine(FLogic, mRow.Font);
      mItem.SubItems.Add(IntToStr(Length(mRow.Own)));
      mItem.SubItems.Add(IntToStr(Length(mRow.Inherits)));
      if mRow.IsFormFont then
      begin
        mItem.SubItems.Add(UiText(TAtlasDesignerTextId.DesignerFontsFormFont));
      end
      else if mRow.Outlier then
      begin
        mItem.SubItems.Add(UiText(TAtlasDesignerTextId.DesignerFontsOutlier));
      end;
    end;
  finally
    FFonts.Items.EndUpdate;
  end;
  TAtlasListView.ResortList(FFonts);
  FColors.Items.BeginUpdate;
  try
    for mColor in FColorRows do
    begin
      mItem := FColors.Items.Add;
      mItem.Caption := '';
      mItem.SubItems.Add(mColor.Color);
      mItem.SubItems.Add(IntToStr(Length(mColor.Components)));
      if mColor.Outlier then
      begin
        mItem.SubItems.Add(UiText(TAtlasDesignerTextId.DesignerFontsOutlier));
      end;
    end;
  finally
    FColors.Items.EndUpdate;
  end;
  TAtlasListView.ResortList(FColors);
end;

procedure TAtlasFontsDialog.ListClick(Sender: TObject);
var
  mList: TListView;
  mIndex: Integer;
begin
  mList := TListView(Sender);
  if (mList.Selected = nil) or not Assigned(FOnSelect) then
  begin
    Exit;
  end;
  mIndex := TAtlasListRows.RowIndexOf(mList.Selected);
  if (mList = FFonts) and (mIndex <= High(FFontRows)) then
  begin
    FOnSelect(FFontRows[mIndex].Own + FFontRows[mIndex].Inherits);
  end
  else if (mList = FColors) and (mIndex <= High(FColorRows)) then
  begin
    FOnSelect(FColorRows[mIndex].Components);
  end;
end;

procedure TAtlasFontsDialog.ListDrawItem(Sender: TCustomListView; AItem: TListItem; AState: TCustomDrawState;
  var ADefaultDraw: Boolean);
var
  mOutlier: Boolean;
  mRow: Integer;
begin
  // Fläche und Schrift über den Stil: Systemfarben auf der Canvas wären im dunklen IDE-Thema hell.
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, AItem.Selected, False);
  mRow := TAtlasListRows.RowIndexOf(AItem);
  mOutlier := ((Sender = FFonts) and (mRow <= High(FFontRows)) and FFontRows[mRow].Outlier) or
    ((Sender = FColors) and (mRow <= High(FColorRows)) and FColorRows[mRow].Outlier);
  if mOutlier then
  begin
    Sender.Canvas.Font.Style := [fsBold];
  end;
  ADefaultDraw := True;
end;

procedure TAtlasFontsDialog.ColorDrawSubItem(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer;
  AState: TCustomDrawState; var ADefaultDraw: Boolean);
var
  mRect: TRect;
  mColor: TColor;
begin
  ADefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, AItem.Selected, False);
  if (ASubItem <> cColorColumn) or (TAtlasListRows.RowIndexOf(AItem) > High(FColorRows)) then
  begin
    Exit;
  end;
  // Muster in der ersten Spalte, neben dem Namen gezeichnet.
  mRect := AItem.DisplayRect(drBounds);
  mRect.Right := mRect.Left + Sender.Column[0].Width;
  mRect.Inflate(-cSwatchInsetX, -cSwatchInsetY);
  mColor := StringToColor(FColorRows[TAtlasListRows.RowIndexOf(AItem)].Color);
  Sender.Canvas.Brush.Color := mColor;
  Sender.Canvas.Pen.Color := clGray;
  Sender.Canvas.Rectangle(mRect);
  Sender.Canvas.Brush.Style := bsClear;
end;

procedure TAtlasFontsDialog.ReplaceClick(Sender: TObject);
begin
  if (FPages.ActivePageIndex = 0) and (FFonts.Selected <> nil) then
  begin
    FAction := TAtlasFontsAction.ReplaceFont;
    ModalResult := mrOk;
  end
  else if (FPages.ActivePageIndex = 1) and (FColors.Selected <> nil) then
  begin
    FAction := TAtlasFontsAction.ReplaceColor;
    ModalResult := mrOk;
  end;
end;

class function TAtlasFontsDialog.StyleNames: TArray<string>;
begin
  Result := UiText(TAtlasDesignerTextId.DesignerFontsStyles).Split([',']);
end;

class function TAtlasFontsDialog.KeyOf(AFont: TFont): TAtlasFontKey;
var
  mStyle: Integer;
  mFontStyle: TFontStyle;
begin
  // Ein Bit je Stil in der Reihenfolge von TFontStyle (fett, kursiv, unterstrichen, durchgestrichen).
  mStyle := 0;
  for mFontStyle in AFont.Style do
  begin
    mStyle := mStyle or (1 shl Ord(mFontStyle));
  end;
  Result := TAtlasFontKey.Create(AFont.Name, AFont.Size, mStyle, ColorToString(AFont.Color));
end;

function TAtlasFontsDialog.ChosenRow(AColor: Boolean): Integer;
var
  mList: TListView;
begin
  mList := FFonts;
  if AColor then
  begin
    mList := FColors;
  end;
  Result := -1;
  if (mList <> nil) and (mList.Selected <> nil) then
  begin
    Result := TAtlasListRows.RowIndexOf(mList.Selected);
  end;
end;

class function TAtlasFontsDialog.Execute(ALogic: TAtlasDesignerLogic; const AForm: string;
  const AFontRows: TArray<TAtlasFontRow>; const AColorRows: TArray<TAtlasColorRow>;
  const AOnSelect: TProc<TArray<string>>; var APlace: TAtlasFontsPlace): TAtlasFontsAction;
var
  mDialog: TAtlasFontsDialog;
begin
  APlace.Row := -1;
  mDialog := TAtlasFontsDialog.CreateDialog(nil, AForm, AFontRows, AColorRows, AOnSelect, ALogic);
  try
    mDialog.FPages.ActivePageIndex := APlace.Tab;
    Result := TAtlasFontsAction.Close;
    if mDialog.ShowModal = mrOk then
    begin
      Result := mDialog.FAction;
      APlace.Tab := mDialog.FPages.ActivePageIndex;
      APlace.Row := mDialog.ChosenRow(Result = TAtlasFontsAction.ReplaceColor);
    end;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasFontReplaceDialog }

constructor TAtlasFontReplaceDialog.CreateDialog(AOwner: TComponent; const ATitle: string; AIsFont,
  AHasSelection: Boolean; const ATargets: TArray<string>; ALogic: TAtlasDesignerLogic);
begin
  inherited CreateDesignerDialog(AOwner, ATitle, cComboWidth, bsDialog);
  FLogic := ALogic;
  FIsFont := AIsFont;
  ClientWidth := ScaleValue(cComboWidth) + 2 * Gap;
  AddTarget(ATargets);
  AddOptions(AHasSelection);
  AddButtons;
  ActiveControl := FTarget;
end;

procedure TAtlasFontReplaceDialog.AddTarget(const ATargets: TArray<string>);
var
  mLabel: TLabel;
  mButton: TButton;
  mText: string;
begin
  mLabel := TLabel.Create(Self);
  mLabel.Parent := Self;
  mLabel.SetBounds(Gap, Gap, ScaleValue(cComboWidth), mLabel.Height);
  mLabel.Caption := UiText(TAtlasDesignerTextId.DesignerFontsTarget);
  FTarget := TComboBox.Create(Self);
  FTarget.Parent := Self;
  FTarget.Style := csDropDownList;
  FTarget.SetBounds(Gap, mLabel.Top + mLabel.Height + ScaleValue(cLabelGap),
    ScaleValue(cComboWidth - cColumnWidth) - Gap, FTarget.Height);
  FTarget.Items.BeginUpdate;
  try
    for mText in ATargets do
    begin
      FTarget.Items.Add(mText);
    end;
  finally
    FTarget.Items.EndUpdate;
  end;
  FTarget.ItemIndex := 0;
  mButton := TButton.Create(Self);
  mButton.Parent := Self;
  mButton.Caption := UiText(TAtlasDesignerTextId.DesignerFontsOther);
  mButton.SetBounds(FTarget.Left + FTarget.Width + Gap, FTarget.Top, ScaleValue(cColumnWidth), FTarget.Height);
  mButton.OnClick := OtherClick;
end;

procedure TAtlasFontReplaceDialog.AddOptions(AHasSelection: Boolean);
const
  cIds: array [TAtlasFontPart] of TAtlasDesignerTextId = (TAtlasDesignerTextId.DesignerFontsPartName,
    TAtlasDesignerTextId.DesignerFontsPartSize, TAtlasDesignerTextId.DesignerFontsPartStyle,
    TAtlasDesignerTextId.DesignerFontsColor);
var
  mPart: TAtlasFontPart;
  mTop: Integer;
begin
  mTop := FTarget.Top + FTarget.Height + Gap;
  for mPart := Low(TAtlasFontPart) to High(TAtlasFontPart) do
  begin
    FParts[mPart] := TCheckBox.Create(Self);
    FParts[mPart].Parent := Self;
    FParts[mPart].Caption := UiText(cIds[mPart]);
    FParts[mPart].Checked := True;
    FParts[mPart].Visible := FIsFont;
    FParts[mPart].SetBounds(Gap + Ord(mPart) * ScaleValue(cComboWidth div cPartCount), mTop,
      ScaleValue(cComboWidth div cPartCount), FParts[mPart].Height);
  end;
  if FIsFont then
  begin
    mTop := mTop + FParts[TAtlasFontPart.Name].Height + Gap;
  end;
  FOnlySelected := TCheckBox.Create(Self);
  FOnlySelected.Parent := Self;
  FOnlySelected.Caption := UiText(TAtlasDesignerTextId.DesignerFontsOnlySelected);
  FOnlySelected.Enabled := AHasSelection;
  FOnlySelected.SetBounds(Gap, mTop, ScaleValue(cComboWidth), FOnlySelected.Height);
end;

procedure TAtlasFontReplaceDialog.AddButtons;
var
  mButton: TButton;
begin
  mButton := TButton.Create(Self);
  mButton.Parent := Self;
  mButton.Caption := 'OK';
  mButton.Default := True;
  mButton.ModalResult := mrOk;
  mButton.SetBounds(ClientWidth - Gap - 2 * ScaleValue(cColumnWidth div 2) - Gap,
    FOnlySelected.Top + FOnlySelected.Height + Gap, ScaleValue(cColumnWidth div 2), mButton.Height);
  ClientHeight := mButton.Top + mButton.Height + Gap;
  mButton := TButton.Create(Self);
  mButton.Parent := Self;
  mButton.Caption := UiText(TAtlasDesignerTextId.DesignerDuplicateCancel);
  mButton.Cancel := True;
  mButton.ModalResult := mrCancel;
  mButton.SetBounds(ClientWidth - Gap - ScaleValue(cColumnWidth div 2), ClientHeight - Gap - mButton.Height,
    ScaleValue(cColumnWidth div 2), mButton.Height);
end;

procedure TAtlasFontReplaceDialog.OtherClick(Sender: TObject);
var
  mFontDialog: TFontDialog;
  mColorDialog: TColorDialog;
begin
  if FIsFont then
  begin
    mFontDialog := TFontDialog.Create(nil);
    try
      if mFontDialog.Execute(Handle) then
      begin
        FFontTargets := FFontTargets + [TAtlasFontsDialog.KeyOf(mFontDialog.Font)];
        FTarget.ItemIndex := FTarget.Items.Add(FontLine(FLogic, TAtlasFontsDialog.KeyOf(mFontDialog.Font)));
      end;
    finally
      mFontDialog.Free;
    end;
    Exit;
  end;
  mColorDialog := TColorDialog.Create(nil);
  try
    if mColorDialog.Execute(Handle) then
    begin
      FColorTargets := FColorTargets + [ColorToString(mColorDialog.Color)];
      FTarget.ItemIndex := FTarget.Items.Add(ColorToString(mColorDialog.Color));
    end;
  finally
    mColorDialog.Free;
  end;
end;

function TAtlasFontReplaceDialog.Choice: TAtlasFontReplace;
var
  mPart: TAtlasFontPart;
begin
  Result := Default(TAtlasFontReplace);
  Result.OnlySelected := FOnlySelected.Enabled and FOnlySelected.Checked;
  if FIsFont and (FTarget.ItemIndex >= 0) and (FTarget.ItemIndex <= High(FFontTargets)) then
  begin
    Result.Font := FFontTargets[FTarget.ItemIndex];
    for mPart := Low(TAtlasFontPart) to High(TAtlasFontPart) do
    begin
      if FParts[mPart].Checked then
      begin
        Include(Result.Parts, mPart);
      end;
    end;
  end
  else if not FIsFont and (FTarget.ItemIndex >= 0) and (FTarget.ItemIndex <= High(FColorTargets)) then
  begin
    Result.Color := FColorTargets[FTarget.ItemIndex];
  end;
end;

class function TAtlasFontReplaceDialog.ExecuteFont(ALogic: TAtlasDesignerLogic; const AFrom: TAtlasFontKey;
  const ATargets: TArray<TAtlasFontKey>; AHasSelection: Boolean; out AReplace: TAtlasFontReplace): Boolean;
var
  mDialog: TAtlasFontReplaceDialog;
  mTexts: TArray<string>;
  mFont: TAtlasFontKey;
begin
  mTexts := nil;
  for mFont in ATargets do
  begin
    mTexts := mTexts + [FontLine(ALogic, mFont)];
  end;
  mDialog := TAtlasFontReplaceDialog.CreateDialog(nil, TAtlasDesignerStrings.Fmt(
    TAtlasDesignerTextId.DesignerFontsReplaceTitle, [FontLine(ALogic, AFrom)]), True, AHasSelection, mTexts, ALogic);
  try
    mDialog.FFontTargets := ATargets;
    Result := (mDialog.ShowModal = mrOk) and (mDialog.FTarget.ItemIndex >= 0);
    AReplace := mDialog.Choice;
    Result := Result and (AReplace.Parts <> []);
  finally
    mDialog.Free;
  end;
end;

class function TAtlasFontReplaceDialog.ExecuteColor(ALogic: TAtlasDesignerLogic; const AFrom: string;
  const ATargets: TArray<string>; AHasSelection: Boolean; out AReplace: TAtlasFontReplace): Boolean;
var
  mDialog: TAtlasFontReplaceDialog;
begin
  mDialog := TAtlasFontReplaceDialog.CreateDialog(nil, TAtlasDesignerStrings.Fmt(
    TAtlasDesignerTextId.DesignerFontsReplaceTitle, [AFrom]), False, AHasSelection, ATargets, ALogic);
  try
    mDialog.FColorTargets := ATargets;
    Result := (mDialog.ShowModal = mrOk) and (mDialog.FTarget.ItemIndex >= 0);
    AReplace := mDialog.Choice;
    Result := Result and (AReplace.Color <> '');
  finally
    mDialog.Free;
  end;
end;

end.
