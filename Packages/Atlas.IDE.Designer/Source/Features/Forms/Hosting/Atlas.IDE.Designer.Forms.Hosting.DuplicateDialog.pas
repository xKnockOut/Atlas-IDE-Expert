/// <summary>Dialog „In Reihe duplizieren“ (#736), reine VCL.</summary>
/// <remarks>
///   Richtung:  [Nach unten  v]    Abstand (px): [8 ]    Anzahl: [3 ]
///   Namensliste, ergibt die Anzahl (z. B. Fax, Mobil, Privat):
///   [Fax, Mobil, Privat                         ]
///   [x] Ereignis-Handler teilen   [ ] DataField aus der Liste setzen
///   [ ] Nachfolgende Steuerelemente verschieben
///   Kopien: lblFax, edtFax; lblMobil, edtMobil …
///                                          [Anlegen] [Abbrechen]
/// Jede Änderung meldet OnChange mit den aktuellen Optionen; der Aufrufer
/// zeichnet damit die Vorschau im Designer und gibt die Zeile „Kopien: …“
/// samt Überlauf über SetPreview zurück. Enter legt an, Esc verwirft.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.DuplicateDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Designer.Forms.Contract.DuplicateRow,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.IDE.Designer.Forms.Hosting.Dialog;

type
  TAtlasDuplicateOptions = record
    Direction: TAtlasDuplicateDirection;
    Gap: Integer;
    Count: Integer;
    List: string;
    ShareEvents: Boolean;
    DataFields: Boolean;
    Push: Boolean;
  end;

  TAtlasDuplicateDialog = class(TAtlasDesignerDialog)
  public const
    cDialogWidth = 480;
    cMaxCount = 99;
  private
    FLogic: TAtlasDesignerLogic;
    FDirection: TComboBox;
    FGap: TEdit;
    FCount: TEdit;
    FList: TEdit;
    FShare: TCheckBox;
    FDataFields: TCheckBox;
    FPush: TCheckBox;
    FPreview: TLabel;
    FBad: TLabel;
    FOk: TButton;
    FCancel: TButton;
    FLoading: Boolean;
    FOnChange: TProc<TAtlasDuplicateOptions>;
    /// <summary>Eingabefeld der Breite AWidth unter AParent; ANumbers: nur Ziffern.</summary>
    function AddEdit(AParent: TWinControl; AWidth: Integer; ANumbers: Boolean): TEdit;
    /// <summary>Kästchen mit ACaption unter AParent.</summary>
    function AddCheck(AParent: TWinControl; const ACaption: string): TCheckBox;
    /// <summary>Legt die Knöpfe des Dialogs an.</summary>
    procedure AddButtons;
    /// <summary>Eingabe geändert: Felder freischalten und Vorschau aktualisieren.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Setzt die Felder aus AOptions.</summary>
    procedure Load(const AOptions: TAtlasDuplicateOptions);
  public
    /// <summary>Dialog mit den Vorgaben AOptions.</summary>
    constructor CreateDialog(AOwner: TComponent; const AOptions: TAtlasDuplicateOptions; ALogic: TAtlasDesignerLogic);
    /// <summary>Eingaben als Optionen.</summary>
    function Options: TAtlasDuplicateOptions;
    /// <summary>Zeile unter den Optionen; ABad zeigt den Hinweis auf rote Umrisse.</summary>
    procedure SetPreview(const AText: string; ABad: Boolean);
    /// <summary>Modal zeigen; True nach „Anlegen“ mit den gewählten Optionen.</summary>
    class function Execute(ALogic: TAtlasDesignerLogic; var AOptions: TAtlasDuplicateOptions;
      const AOnChange: TProc<TAtlasDuplicateOptions, TAtlasDuplicateDialog>): Boolean; static;
    /// <summary>Wird bei jeder Änderung der Eingaben mit den Optionen gerufen.</summary>
    property OnChange: TProc<TAtlasDuplicateOptions> read FOnChange write FOnChange;
    /// <summary>Auswahl der Richtung.</summary>
    property DirectionBox: TComboBox read FDirection;
    /// <summary>Eingabe des Abstands.</summary>
    property GapEdit: TEdit read FGap;
    /// <summary>Eingabe der Anzahl.</summary>
    property CountEdit: TEdit read FCount;
    /// <summary>Eingabe der Liste.</summary>
    property ListEdit: TEdit read FList;
    /// <summary>Kästchen „Ereignis-Handler teilen“.</summary>
    property ShareCheck: TCheckBox read FShare;
    /// <summary>Kästchen „DataField aus der Liste setzen“.</summary>
    property DataFieldCheck: TCheckBox read FDataFields;
    /// <summary>Kästchen „Nachfolgende Steuerelemente verschieben“.</summary>
    property PushCheck: TCheckBox read FPush;
    /// <summary>Vorschau der Namen.</summary>
    property PreviewLabel: TLabel read FPreview;
    /// <summary>Hinweis auf Kopien außerhalb des Parents.</summary>
    property BadLabel: TLabel read FBad;
  end;

implementation

uses
  System.Math,
  Vcl.Graphics,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Forms.Dialog;

const
  cNumberWidth = 48;
  /// <summary>Breite der Auswahl der Richtung, logische Pixel.</summary>
  cDirectionWidth = 110;
  /// <summary>Größter Abstand zwischen den Kopien in Pixeln.</summary>
  cMaxGap = 1000;

{ TAtlasDuplicateDialog }

constructor TAtlasDuplicateDialog.CreateDialog(AOwner: TComponent; const AOptions: TAtlasDuplicateOptions;
  ALogic: TAtlasDesignerLogic);
var
  mRow: TFlowPanel;
begin
  inherited CreateDialog(AOwner, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateTitle), cDialogWidth);
  FLogic := ALogic;
  Canvas.Font := Font;

  mRow := AddFlowRow;
  AddFlowLabel(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateDirection));
  FDirection := TComboBox.Create(Self);
  FDirection.Parent := mRow;
  FDirection.Style := csDropDownList;
  FDirection.Width := ScaleValue(cDirectionWidth);
  FDirection.AlignWithMargins := True;
  FDirection.Margins.SetBounds(0, 0, Gap * 2, 0);
  FDirection.Items.Add(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateDown));
  FDirection.Items.Add(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateRight));
  AddFlowLabel(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateGap));
  FGap := AddEdit(mRow, cNumberWidth, True);
  FGap.Margins.Right := Gap * 2;
  AddFlowLabel(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateCount));
  FCount := AddEdit(mRow, cNumberWidth, True);

  mRow := AddFlowRow;
  AddFlowLabel(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateList));
  mRow := AddFlowRow;
  FList := AddEdit(mRow, cDialogWidth - cGap * 2, False);

  mRow := AddFlowRow;
  FShare := AddCheck(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateShare));
  FDataFields := AddCheck(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateDataField));
  mRow := AddFlowRow;
  FPush := AddCheck(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicatePush));

  mRow := AddFlowRow;
  FPreview := AddFlowLabel(mRow, '');
  mRow := AddFlowRow;
  FBad := AddFlowLabel(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateBad));
  FBad.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  // Mit seFont übergeht der Stil Font.Color.
  FBad.StyleElements := FBad.StyleElements - [seFont];
  FBad.Visible := False;

  AddButtons;
  Load(AOptions);
  ActiveControl := FList;
end;

function TAtlasDuplicateDialog.AddEdit(AParent: TWinControl; AWidth: Integer; ANumbers: Boolean): TEdit;
begin
  Result := TEdit.Create(Self);
  Result.Parent := AParent;
  Result.Width := ScaleValue(AWidth);
  Result.NumbersOnly := ANumbers;
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(0, 0, 0, 0);
  Result.OnChange := Changed;
end;

function TAtlasDuplicateDialog.AddCheck(AParent: TWinControl; const ACaption: string): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Width := CheckWidth(ACaption);
  Result.AlignWithMargins := True;
  Result.Margins.SetBounds(0, 0, Gap * 2, 0);
  Result.OnClick := Changed;
end;

procedure TAtlasDuplicateDialog.AddButtons;
var
  mButtons: TFlowPanel;

  function AddButton(const ACaption: string): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := mButtons;
    Result.Caption := ACaption;
    Result.Width := Canvas.TextWidth(ACaption) + ScaleValue(TAtlasButtonRow.cButtonPadding);
    Result.AlignWithMargins := True;
    Result.Margins.SetBounds(0, 0, Gap, 0);
  end;

begin
  mButtons := AddFlowRow;
  mButtons.Margins.SetBounds(Gap, Gap, Gap, Gap);
  FOk := AddButton(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateOk));
  FOk.Default := True;
  FOk.ModalResult := mrOk;
  FCancel := AddButton(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateCancel));
  FCancel.Cancel := True;
  FCancel.ModalResult := mrCancel;
  ClientHeight := mButtons.Top + mButtons.Height + Gap;
end;

procedure TAtlasDuplicateDialog.Changed(Sender: TObject);
begin
  if FLoading then
  begin
    Exit;
  end;
  // Mit Liste ergibt sie die Anzahl; DataField gibt es nur mit Liste.
  FCount.Enabled := Length(FLogic.Tool.DuplicateRow.ParseList(FList.Text)) = 0;
  FDataFields.Enabled := not FCount.Enabled;
  if Assigned(FOnChange) then
  begin
    FOnChange(Options);
  end;
end;

procedure TAtlasDuplicateDialog.Load(const AOptions: TAtlasDuplicateOptions);
begin
  FLoading := True;
  try
    FDirection.ItemIndex := Ord(AOptions.Direction);
    FDirection.OnChange := Changed;
    FGap.Text := IntToStr(AOptions.Gap);
    FCount.Text := IntToStr(AOptions.Count);
    FList.Text := AOptions.List;
    FShare.Checked := AOptions.ShareEvents;
    FDataFields.Checked := AOptions.DataFields;
    FPush.Checked := AOptions.Push;
  finally
    FLoading := False;
  end;
end;

function TAtlasDuplicateDialog.Options: TAtlasDuplicateOptions;
begin
  Result.Direction := TAtlasDuplicateDirection.Down;
  if FDirection.ItemIndex = 1 then
  begin
    Result.Direction := TAtlasDuplicateDirection.Right;
  end;
  Result.Gap := EnsureRange(StrToIntDef(FGap.Text, 0), 0, cMaxGap);
  Result.Count := EnsureRange(StrToIntDef(FCount.Text, 1), 1, cMaxCount);
  Result.List := Trim(FList.Text);
  Result.ShareEvents := FShare.Checked;
  Result.DataFields := FDataFields.Checked;
  Result.Push := FPush.Checked;
end;

procedure TAtlasDuplicateDialog.SetPreview(const AText: string; ABad: Boolean);
begin
  FPreview.Caption := TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerDuplicatePreview, [AText]);
  FBad.Visible := ABad;
end;

class function TAtlasDuplicateDialog.Execute(ALogic: TAtlasDesignerLogic; var AOptions: TAtlasDuplicateOptions;
  const AOnChange: TProc<TAtlasDuplicateOptions, TAtlasDuplicateDialog>): Boolean;
var
  mDialog: TAtlasDuplicateDialog;
begin
  mDialog := TAtlasDuplicateDialog.CreateDialog(nil, AOptions, ALogic);
  try
    mDialog.OnChange :=
      procedure(AChanged: TAtlasDuplicateOptions)
      begin
        AOnChange(AChanged, mDialog);
      end;
    mDialog.Changed(nil);
    Result := mDialog.ShowModal = mrOk;
    AOptions := mDialog.Options;
  finally
    mDialog.Free;
  end;
end;

end.
