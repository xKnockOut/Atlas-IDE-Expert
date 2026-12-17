/// <summary>Dialog „Platz einfügen“ bzw. „Platz entfernen“, reine VCL.</summary>
/// <remarks>
/// Dialog „Platz einfügen“ bzw. „Platz entfernen“ (#740), reine VCL:
///   (o) Zeilen: an der Oberkante der Auswahl
///   ( ) Spalten: an der linken Kante der Auswahl
///   Betrag (px): [30 ]
///   [x] Am Raster des Designers einrasten
///                                       [OK] [Abbrechen]
/// Enter bestätigt, Esc verwirft. Den Betrag begrenzt und rechnet
/// TAtlasInsertSpace in der IDE-Schicht.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.SpaceDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Designer.Forms.Contract.InsertSpace,
  Atlas.IDE.Designer.Forms.Hosting.Dialog;

type
  TAtlasSpaceOptions = record
    Axis: TAtlasSpaceAxis;
    Amount: Integer;
    Snap: Boolean;
  end;

  TAtlasSpaceDialog = class(TAtlasDesignerDialog)
  public const
    cDialogWidth = 360;
    cMaxAmount = 2000;
  private
    FRows: TRadioButton;
    FColumns: TRadioButton;
    FAmount: TEdit;
    FSnap: TCheckBox;
    /// <summary>Auswahlknopf ACaption unter AParent bei ATop.</summary>
    function AddRadio(AParent: TWinControl; const ACaption: string; ATop: Integer): TRadioButton;
    /// <summary>Legt die Knöpfe an.</summary>
    procedure AddButtons;
  public
    /// <summary>ARemove: Titel „Platz entfernen“.</summary>
    constructor CreateDialog(AOwner: TComponent; ARemove: Boolean; const AOptions: TAtlasSpaceOptions);
    /// <summary>Eingaben als Optionen.</summary>
    function Options: TAtlasSpaceOptions;
    /// <summary>Modal zeigen; True nach OK mit den gewählten Optionen.</summary>
    class function Execute(ARemove: Boolean; var AOptions: TAtlasSpaceOptions): Boolean; static;
    /// <summary>Knopf „Zeilen“.</summary>
    property RowsRadio: TRadioButton read FRows;
    /// <summary>Knopf „Spalten“.</summary>
    property ColumnsRadio: TRadioButton read FColumns;
    /// <summary>Eingabe des Betrags.</summary>
    property AmountEdit: TEdit read FAmount;
    /// <summary>Kästchen für das Einrasten am Raster.</summary>
    property SnapCheck: TCheckBox read FSnap;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Designer.Forms.Hosting.Texts;

const
  cNumberWidth = 56;
  cRadioHeight = 22;

{ TAtlasSpaceDialog }

constructor TAtlasSpaceDialog.CreateDialog(AOwner: TComponent; ARemove: Boolean; const AOptions: TAtlasSpaceOptions);
var
  mRow: TFlowPanel;
  mGroup: TPanel;
begin
  inherited CreateDialog(AOwner, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceInsertTitle),
    cDialogWidth);
  if ARemove then
  begin
    Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceRemoveTitle);
  end;
  Canvas.Font := Font;

  // Beide Optionen in einem Container, damit sie sich gegenseitig ausschließen.
  mGroup := TPanel.Create(Self);
  mGroup.Parent := Self;
  mGroup.Align := alTop;
  mGroup.BevelOuter := bvNone;
  mGroup.AlignWithMargins := True;
  mGroup.Margins.SetBounds(Gap, Gap, Gap, 0);
  mGroup.Height := ScaleValue(cRadioHeight * 2);
  FRows := AddRadio(mGroup, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceRows), 0);
  FColumns := AddRadio(mGroup, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceColumns),
    ScaleValue(cRadioHeight));
  mRow := AddFlowRow;
  AddFlowLabel(mRow, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceAmount));
  FAmount := TEdit.Create(Self);
  FAmount.Parent := mRow;
  FAmount.Width := ScaleValue(cNumberWidth);
  FAmount.NumbersOnly := True;
  mRow := AddFlowRow;
  FSnap := TCheckBox.Create(Self);
  FSnap.Parent := mRow;
  FSnap.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceSnap);
  FSnap.Width := CheckWidth(FSnap.Caption);
  AddButtons;

  FRows.Checked := AOptions.Axis = TAtlasSpaceAxis.Rows;
  FColumns.Checked := AOptions.Axis = TAtlasSpaceAxis.Columns;
  FAmount.Text := IntToStr(AOptions.Amount);
  FSnap.Checked := AOptions.Snap;
  ActiveControl := FAmount;
end;

function TAtlasSpaceDialog.AddRadio(AParent: TWinControl; const ACaption: string; ATop: Integer): TRadioButton;
begin
  Result := TRadioButton.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.SetBounds(0, ATop, CheckWidth(ACaption), ScaleValue(cRadioHeight - 2));
end;

procedure TAtlasSpaceDialog.AddButtons;
var
  mButtons: TFlowPanel;
  mButton: TButton;
begin
  mButtons := AddFlowRow;
  mButtons.Margins.SetBounds(Gap, Gap, Gap, Gap);
  mButton := TButton.Create(Self);
  mButton.Parent := mButtons;
  mButton.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerSpaceOk);
  mButton.Default := True;
  mButton.ModalResult := mrOk;
  mButton.AlignWithMargins := True;
  mButton.Margins.SetBounds(0, 0, Gap, 0);
  mButton := TButton.Create(Self);
  mButton.Parent := mButtons;
  mButton.Caption := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerDuplicateCancel);
  mButton.Cancel := True;
  mButton.ModalResult := mrCancel;
  ClientHeight := mButtons.Top + mButtons.Height + Gap;
end;

function TAtlasSpaceDialog.Options: TAtlasSpaceOptions;
begin
  Result.Axis := TAtlasSpaceAxis.Rows;
  if FColumns.Checked then
  begin
    Result.Axis := TAtlasSpaceAxis.Columns;
  end;
  Result.Amount := EnsureRange(StrToIntDef(FAmount.Text, 0), 0, cMaxAmount);
  Result.Snap := FSnap.Checked;
end;

class function TAtlasSpaceDialog.Execute(ARemove: Boolean; var AOptions: TAtlasSpaceOptions): Boolean;
var
  mDialog: TAtlasSpaceDialog;
begin
  mDialog := TAtlasSpaceDialog.CreateDialog(nil, ARemove, AOptions);
  try
    Result := mDialog.ShowModal = mrOk;
    AOptions := mDialog.Options;
  finally
    mDialog.Free;
  end;
end;

end.
