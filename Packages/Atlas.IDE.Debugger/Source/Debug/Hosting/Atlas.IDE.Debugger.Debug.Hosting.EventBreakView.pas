/// <summary>Dialog und Leiste von „Beim nächsten Ereignis anhalten“.</summary>
/// <remarks>
/// Beim nächsten Ereignis anhalten (#856), Fensterteil (nur VCL):
/// - TAtlasEventBreakDialog: Wahl der Ereignisarten, häufige Ereignisse und
///   Formulare (alle, die gerade sichtbaren, eines), darunter die Zahl der
///   Handler und Haltestellen zur aktuellen Wahl.
/// - TAtlasEventBreakBar: Leiste nach dem Halt (TAtlasStopBar)
///     Angehalten: btnSpeichern.OnClick → TfrmKunde.btnSpeichernClick
///     Weiter beobachten   Schließen
/// Der Dialog erbt von TAtlasDialog (IDE-Thema, Dialogschrift, Knopfleiste);
/// Zeilen in logischen Pixeln, Breiten nach dem Text.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.EventBreakView;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Contract.EventBreak,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Debugger.Debug.Hosting.StopBar;

type
  /// <summary>Text unter der Wahl („12 Handler an 9 Stellen“) zur aktuellen Wahl.</summary>
  TAtlasEventBreakCount = reference to function(const AChoice: TAtlasEventChoice): string;

  TAtlasEventBreakDialog = class(TAtlasDialog)
  private
    FCategories: array[TAtlasEventCategory] of TCheckBox;
    FFrequent: TCheckBox;
    FAll: TRadioButton;
    FVisible: TRadioButton;
    FOne: TRadioButton;
    FForm: TComboBox;
    FCount: TAtlasNoteLabel;
    FOk: TButton;
    FCancel: TButton;
    FForms: TArray<string>;
    FChoice: TAtlasEventChoice;
    FCountText: TAtlasEventBreakCount;
    FPrepared: Boolean;
    /// <summary>Neues Kontrollkästchen in AParent.</summary>
    function AddCheck(AParent: TWinControl; const ACaption: string): TCheckBox;
    /// <summary>Neue Optionsschaltfläche, eingerückt.</summary>
    function AddRadio(AParent: TWinControl; const ACaption: string): TRadioButton;
    /// <summary>Wahl geändert: Formularwahl anpassen und Zahlen neu zeigen.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Schließt mit OK, wenn mindestens eine Art gewählt ist.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>Schließt ohne Übernahme.</summary>
    procedure CancelClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Legt den Dialog mit der Wahl AChoice, den Formularen AForms und dem Zähltext ACount an.</summary>
    constructor CreateDialog(AOwner: TComponent; const AChoice: TAtlasEventChoice; const AForms: TArray<string>;
      const AExcluded: string; const ACount: TAtlasEventBreakCount);
    /// <summary>Füllt die Formularliste und setzt die Wahl in die Controls (braucht ein Fenster); einmal.</summary>
    procedure Prepare;
    /// <summary>Wahl aus den Controls.</summary>
    function Choice: TAtlasEventChoice;
    /// <summary>Zeigt den Dialog modal; True mit der Wahl in AChoice.</summary>
    class function Execute(var AChoice: TAtlasEventChoice; const AForms: TArray<string>; const AExcluded: string;
      const ACount: TAtlasEventBreakCount): Boolean; static;
    /// <summary>Kontrollkästchen der Art ACategory.</summary>
    function CategoryCheck(ACategory: TAtlasEventCategory): TCheckBox;
    /// <summary>Häufige Ereignisse einbeziehen.</summary>
    property FrequentCheck: TCheckBox read FFrequent;
    /// <summary>Alle Formulare.</summary>
    property AllRadio: TRadioButton read FAll;
    /// <summary>Nur sichtbare Formulare.</summary>
    property VisibleRadio: TRadioButton read FVisible;
    /// <summary>Nur ein Formular.</summary>
    property OneRadio: TRadioButton read FOne;
    /// <summary>Auswahl des Formulars.</summary>
    property FormCombo: TComboBox read FForm;
    /// <summary>Zahl der Handler und Haltestellen.</summary>
    property CountLabel: TAtlasNoteLabel read FCount;
    /// <summary>OK-Knopf.</summary>
    property OkButton: TButton read FOk;
  end;

  TAtlasEventBreakBar = class(TAtlasStopBar)
  private const
    cContinue = 0;
    cClose = 1;
  private
    FText: string;
    FOnContinue: TProc;
    FOnClose: TProc;
    /// <summary>Verweis AIndex angeklickt: weiter beobachten oder schließen.</summary>
    procedure LinkClicked(AIndex: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt „Angehalten: ACaption“ unter APoint (Bildschirm).</summary>
    procedure ShowFor(const ACaption: string; const APoint: TPoint);
    /// <summary>Wie ein Klick auf „Weiter beobachten“ bzw. „Schließen“.</summary>
    procedure KeepWatching;
    /// <summary>Schließt die Leiste wie der Verweis „Schließen“.</summary>
    procedure CloseBar;
    /// <summary>Fläche des Verweises „Weiter beobachten“.</summary>
    function ContinueRect: TRect;
    /// <summary>Fläche des Verweises „Schließen“.</summary>
    function CloseRect: TRect;
    /// <summary>Text der Leiste.</summary>
    property Text: string read FText;
    /// <summary>Weiter beobachten.</summary>
    property OnContinue: TProc read FOnContinue write FOnContinue;
    /// <summary>Leiste schließen.</summary>
    property OnClose: TProc read FOnClose write FOnClose;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Debugger.Debug.Hosting.EventBreakTexts,
  Atlas.Vcl.Popup.Accessibility;

const
  cDialogGap = 8;
  cDialogWidth = 440;
  /// <summary>Höhe einer Zeile mit Kästchen oder Knopf, der Zeile mit Auswahlfeld und der Zahl darunter, logische
  /// Pixel.</summary>
  cLineHeight = 22;
  cComboRowHeight = 28;
  cCountHeight = 36;
  /// <summary>Platz für den Kreis eines Optionsfelds vor seinem Text und Abstand zum Auswahlfeld, logische Pixel.
  /// </summary>
  cRadioMark = 24;
  cComboGap = 4;
  /// <summary>Gruppe der Kategorien: Platz für die Überschrift oben, Abstand des Kästchens „häufig“ und Rand unten,
  /// logische Pixel.</summary>
  cGroupTop = 20;
  cFrequentGap = 4;
  cGroupBottom = 30;

function CategoryText(ACategory: TAtlasEventCategory): string;
begin
  case ACategory of
    TAtlasEventCategory.Mouse:
      Result := TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakMouse);
    TAtlasEventCategory.Keyboard:
      Result := TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakKeyboard);
    TAtlasEventCategory.Timer:
      Result := TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakTimer);
    TAtlasEventCategory.Window:
      Result := TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakWindow);
    TAtlasEventCategory.Database:
      Result := TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakDatabase);
    TAtlasEventCategory.Actions:
      Result := TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakActions);
  else
    Result := TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakOther);
  end;
end;

/// <summary>Gruppe der Ereignisarten mit „häufige ausnehmen“ (AExcluded) oben in ADialog.</summary>
function CreateCategories(ADialog: TAtlasEventBreakDialog; const AExcluded: string): TGroupBox;
var
  mCategory: TAtlasEventCategory;
  mTop: Integer;
begin
  Result := TGroupBox.Create(ADialog);
  Result.Parent := ADialog;
  Result.Caption := TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakCategories);
  Result.SetBounds(ADialog.ScaleValue(cDialogGap), ADialog.ScaleValue(cDialogGap),
    ADialog.ClientWidth - 2 * ADialog.ScaleValue(cDialogGap), 0);
  mTop := ADialog.ScaleValue(cGroupTop);
  for mCategory := Low(TAtlasEventCategory) to High(TAtlasEventCategory) do
  begin
    ADialog.FCategories[mCategory] := ADialog.AddCheck(Result, CategoryText(mCategory));
    ADialog.FCategories[mCategory].Top := mTop;
    Inc(mTop, ADialog.ScaleValue(cLineHeight));
  end;
  ADialog.FFrequent := ADialog.AddCheck(Result, TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakFrequent,
    [AExcluded]));
  ADialog.FFrequent.Top := mTop + ADialog.ScaleValue(cFrequentGap);
  Result.Height := ADialog.FFrequent.Top + ADialog.ScaleValue(cGroupBottom);
end;

/// <summary>„Ein Formular“ links, das Auswahlfeld füllt den Rest der Zeile.</summary>
procedure CreateFormRow(ADialog: TAtlasEventBreakDialog);
var
  mRow: TPanel;
begin
  mRow := ADialog.AddRow(cComboRowHeight);
  ADialog.FOne := ADialog.AddRadio(mRow, TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakOneForm));
  ADialog.FOne.Align := alLeft;
  ADialog.FOne.Width := ADialog.FOne.Margins.Left + TAtlasDialog.TextWidth(ADialog.Font, ADialog.FOne.Caption) +
    ADialog.ScaleValue(cRadioMark);
  ADialog.FForm := TComboBox.Create(ADialog);
  ADialog.FForm.Style := csDropDownList;
  ADialog.FForm.AlignWithMargins := True;
  ADialog.FForm.Margins.SetBounds(ADialog.ScaleValue(cComboGap), 0, 0, 0);
  ADialog.FForm.Align := alClient;
  ADialog.FForm.Parent := mRow;
  ADialog.FForm.OnChange := ADialog.Changed;
end;

/// <summary>Knopfleiste mit „OK“ und „Abbrechen“ unten in ADialog.</summary>
procedure CreateButtons(ADialog: TAtlasEventBreakDialog);
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := ADialog.AddButtonRow;
  ADialog.FOk := mButtons.AddButton(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakOk),
    TAtlasButtonKind.Default);
  ADialog.FOk.OnClick := ADialog.OkClick;
  ADialog.FCancel := mButtons.AddButton(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakCancel),
    TAtlasButtonKind.Cancel);
  ADialog.FCancel.OnClick := ADialog.CancelClick;
end;

{ TAtlasEventBreakDialog }

constructor TAtlasEventBreakDialog.CreateDialog(AOwner: TComponent; const AChoice: TAtlasEventChoice;
  const AForms: TArray<string>; const AExcluded: string; const ACount: TAtlasEventBreakCount);
var
  mHeading: TLabel;
begin
  inherited CreateDialog(AOwner, TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakTitle), cDialogWidth);
  FChoice := AChoice;
  FForms := AForms;
  FCountText := ACount;
  BorderIcons := [biSystemMenu];
  CreateCategories(Self, AExcluded);
  mHeading := AddLabel(AddRow(cLineHeight), TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakScope));
  mHeading.Font.Style := [fsBold];
  FAll := AddRadio(AddRow(cLineHeight), TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakAllForms));
  FVisible := AddRadio(AddRow(cLineHeight),
    TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakVisibleForms));
  CreateFormRow(Self);
  FCount := AddNote(cCountHeight);
  FCount.ShowAccelChar := False;
  CreateButtons(Self);
  FitHeight;
end;

procedure TAtlasEventBreakDialog.DoShow;
begin
  Prepare;
  inherited;
end;

function TAtlasEventBreakDialog.AddCheck(AParent: TWinControl; const ACaption: string): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := ScaleValue(cDialogGap);
  Result.Width := AParent.ClientWidth - 2 * ScaleValue(cDialogGap);
  Result.OnClick := Changed;
end;

function TAtlasEventBreakDialog.AddRadio(AParent: TWinControl; const ACaption: string): TRadioButton;
begin
  // Eingerückt unter der Überschrift; füllt die Zeile, damit längere Übersetzungen nicht abgeschnitten werden.
  Result := TRadioButton.Create(Self);
  Result.Caption := ACaption;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(ScaleValue(cDialogGap), 0, 0, 0);
  Result.Align := alClient;
  Result.Parent := AParent;
  Result.OnClick := Changed;
end;

procedure TAtlasEventBreakDialog.Changed(Sender: TObject);
var
  mCurrent: TAtlasEventChoice;
begin
  if not FPrepared then
  begin
    Exit;
  end;
  if (Sender = FForm) and (FForm.ItemIndex >= 0) then
  begin
    FOne.Checked := True;
  end;
  mCurrent := Choice;
  FOk.Enabled := mCurrent.Categories <> [];
  if Assigned(FCountText) then
  begin
    FCount.ShowNote(FCountText(mCurrent), TAtlasSignalKind.Info);
  end
  else
  begin
    FCount.ShowNote('', TAtlasSignalKind.Info);
  end;
end;

procedure TAtlasEventBreakDialog.OkClick(Sender: TObject);
begin
  if Choice.Categories = [] then
  begin
    Exit;
  end;
  ModalResult := mrOk;
end;

procedure TAtlasEventBreakDialog.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TAtlasEventBreakDialog.Prepare;
var
  mCategory: TAtlasEventCategory;
  mName: string;
  mIndex: Integer;
begin
  if FPrepared then
  begin
    Exit;
  end;
  FPrepared := True;
  HandleNeeded;
  FForm.Items.BeginUpdate;
  try
    for mName in FForms do
    begin
      FForm.Items.Add(mName);
    end;
  finally
    FForm.Items.EndUpdate;
  end;
  mIndex := FForm.Items.IndexOf(FChoice.Form);
  if (mIndex < 0) and (FForm.Items.Count > 0) then
  begin
    mIndex := 0;
  end;
  FForm.ItemIndex := mIndex;
  for mCategory := Low(TAtlasEventCategory) to High(TAtlasEventCategory) do
  begin
    FCategories[mCategory].Checked := mCategory in FChoice.Categories;
  end;
  FFrequent.Checked := FChoice.Frequent;
  FAll.Checked := FChoice.Scope = TAtlasEventScope.AllForms;
  FVisible.Checked := FChoice.Scope = TAtlasEventScope.VisibleForms;
  FOne.Checked := FChoice.Scope = TAtlasEventScope.OneForm;
  FOne.Enabled := FForm.Items.Count > 0;
  Changed(nil);
end;

function TAtlasEventBreakDialog.Choice: TAtlasEventChoice;
var
  mCategory: TAtlasEventCategory;
begin
  Result := Default(TAtlasEventChoice);
  for mCategory := Low(TAtlasEventCategory) to High(TAtlasEventCategory) do
  begin
    if FCategories[mCategory].Checked then
    begin
      Include(Result.Categories, mCategory);
    end;
  end;
  Result.Frequent := FFrequent.Checked;
  Result.Scope := TAtlasEventScope.AllForms;
  if FVisible.Checked then
  begin
    Result.Scope := TAtlasEventScope.VisibleForms;
  end
  else if FOne.Checked and (FForm.ItemIndex >= 0) then
  begin
    Result.Scope := TAtlasEventScope.OneForm;
    Result.Form := FForm.Items[FForm.ItemIndex];
  end;
end;

class function TAtlasEventBreakDialog.Execute(var AChoice: TAtlasEventChoice; const AForms: TArray<string>;
  const AExcluded: string; const ACount: TAtlasEventBreakCount): Boolean;
var
  mDialog: TAtlasEventBreakDialog;
begin
  mDialog := TAtlasEventBreakDialog.CreateDialog(nil, AChoice, AForms, AExcluded, ACount);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AChoice := mDialog.Choice;
    end;
  finally
    mDialog.Free;
  end;
end;

function TAtlasEventBreakDialog.CategoryCheck(ACategory: TAtlasEventCategory): TCheckBox;
begin
  Result := FCategories[ACategory];
end;

{ TAtlasEventBreakBar }

constructor TAtlasEventBreakBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  SetAccessible(cUiaToolTipControlType, TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakTitle));
  OnLink :=
    procedure(AIndex: Integer)
    begin
      LinkClicked(AIndex);
    end;
end;

procedure TAtlasEventBreakBar.LinkClicked(AIndex: Integer);
begin
  if (AIndex = cContinue) and Assigned(FOnContinue) then
  begin
    FOnContinue();
  end
  else if (AIndex = cClose) and Assigned(FOnClose) then
  begin
    FOnClose();
  end;
end;

procedure TAtlasEventBreakBar.ShowFor(const ACaption: string; const APoint: TPoint);
begin
  FText := ACaption;
  ShowLinks(TAtlasEventBreakStrings.Fmt(TAtlasEventBreakTextId.EventBreakStopped, [ACaption]), '',
    TArray<string>.Create(TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakContinue),
    TAtlasEventBreakStrings.Text(TAtlasEventBreakTextId.EventBreakClose)), APoint);
end;

procedure TAtlasEventBreakBar.KeepWatching;
begin
  Choose(cContinue);
end;

procedure TAtlasEventBreakBar.CloseBar;
begin
  Choose(cClose);
end;

function TAtlasEventBreakBar.ContinueRect: TRect;
begin
  Result := LinkRect(cContinue);
end;

function TAtlasEventBreakBar.CloseRect: TRect;
begin
  Result := LinkRect(cClose);
end;

end.
