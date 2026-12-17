/// <summary>Dialog „Eigenschaften aufnehmen“ des Format-Pinsels, reine VCL.</summary>
/// <remarks>
/// Dialog „Eigenschaften aufnehmen“ des Format-Pinsels (#726), reine VCL:
/// eine Liste mit Häkchen, je Gruppe eine Überschrift, verschachtelte
/// Eigenschaften eingerückt unter ihrem Knoten („Font“); ein Häkchen am
/// Knoten setzt oder löscht alle Kinder.
///   Schrift
///     [x] Font
///       [x] Font.Name
///   Größe
///     [x] Width
///                                       [OK] [Abbrechen]
/// Enter bestätigt, Esc verwirft. Zeilen und Vorauswahl kommen aus
/// TAtlasPropertyPainter.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.PaintDialog;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.CheckLst,
  Atlas.IDE.Designer.Forms.Contract.PropertyPainter,
  Atlas.IDE.Designer.Forms.Hosting.Dialog;

type
  TAtlasPaintDialog = class(TAtlasDesignerDialog)
  public const
    cDialogWidth = 360;
    cListHeight = 360;
  private
    FRows: TArray<TAtlasPaintRow>;
    FList: TCheckListBox;
    /// <summary>Häkchen an einem Knoten setzt es für alle darunter.</summary>
    procedure ListClickCheck(Sender: TObject);
    /// <summary>Legt die Knöpfe an.</summary>
    procedure AddButtons;
  public
    /// <summary>Dialog für die Quelle ASource mit den Zeilen ARows.</summary>
    constructor CreateDialog(AOwner: TComponent; const ASource: string; const ARows: TArray<TAtlasPaintRow>;
      const AChecked: TArray<Boolean>);
    /// <summary>Häkchen je Zeile; Überschriften zählen nicht.</summary>
    function Checked: TArray<Boolean>;
    /// <summary>Modal zeigen; True nach OK, AChecked dann mit den Häkchen.</summary>
    class function Execute(const ASource: string; const ARows: TArray<TAtlasPaintRow>;
      var AChecked: TArray<Boolean>): Boolean; static;
    /// <summary>Liste der Eigenschaften.</summary>
    property List: TCheckListBox read FList;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Hosting.Texts;

const
  cIndent = '    ';

function GroupCaption(AGroup: TAtlasPaintGroup): string;
const
  cIds: array [TAtlasPaintGroup] of TAtlasDesignerTextId = (TAtlasDesignerTextId.PaintGroupFont,
    TAtlasDesignerTextId.PaintGroupColors, TAtlasDesignerTextId.PaintGroupSize, TAtlasDesignerTextId.PaintGroupPosition,
    TAtlasDesignerTextId.PaintGroupLayout, TAtlasDesignerTextId.PaintGroupText, TAtlasDesignerTextId.PaintGroupBehavior,
    TAtlasDesignerTextId.PaintGroupEvents, TAtlasDesignerTextId.PaintGroupOther);
begin
  Result := TAtlasDesignerStrings.Text(cIds[AGroup]);
end;

/// <summary>Text einer Zeile: Überschrift der Gruppe, sonst der Pfad, Kinder eines Knotens tiefer eingerückt.</summary>
function RowCaption(const ARow: TAtlasPaintRow): string;
begin
  case ARow.Kind of
    TAtlasPaintRowKind.Header:
      Result := GroupCaption(ARow.Group);
    TAtlasPaintRowKind.Node:
      Result := cIndent + ARow.Path;
  else
    Result := cIndent + ARow.Path;
    if ARow.Parent >= 0 then
    begin
      Result := cIndent + Result;
    end;
  end;
end;

{ TAtlasPaintDialog }

constructor TAtlasPaintDialog.CreateDialog(AOwner: TComponent; const ASource: string;
  const ARows: TArray<TAtlasPaintRow>; const AChecked: TArray<Boolean>);
var
  mIndex: Integer;
  mCaption: string;
begin
  inherited CreateDesignerDialog(AOwner, TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerPaintTitle, [ASource]),
    cDialogWidth, bsDialog);
  FRows := ARows;
  FList := TCheckListBox.Create(Self);
  FList.Parent := Self;
  FList.Align := alTop;
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(Gap, Gap, Gap, 0);
  FList.Height := ScaleValue(cListHeight);
  FList.OnClickCheck := ListClickCheck;
  FList.Items.BeginUpdate;
  try
    for mIndex := 0 to High(ARows) do
    begin
      mCaption := RowCaption(ARows[mIndex]);
      FList.Items.Add(mCaption);
      FList.Header[mIndex] := ARows[mIndex].Kind = TAtlasPaintRowKind.Header;
      FList.Checked[mIndex] := (mIndex <= High(AChecked)) and AChecked[mIndex];
    end;
  finally
    FList.Items.EndUpdate;
  end;
  AddButtons;
  ActiveControl := FList;
end;

procedure TAtlasPaintDialog.ListClickCheck(Sender: TObject);
var
  mIndex, mChild: Integer;
begin
  mIndex := FList.ItemIndex;
  if (mIndex < 0) or (mIndex > High(FRows)) or (FRows[mIndex].Kind <> TAtlasPaintRowKind.Node) then
  begin
    Exit;
  end;
  for mChild := 0 to High(FRows) do
  begin
    if FRows[mChild].Parent = mIndex then
    begin
      FList.Checked[mChild] := FList.Checked[mIndex];
    end;
  end;
end;

procedure TAtlasPaintDialog.AddButtons;
var
  mButtons: TFlowPanel;
  mButton: TButton;
begin
  mButtons := TFlowPanel.Create(Self);
  mButtons.Parent := Self;
  mButtons.Align := alTop;
  mButtons.AutoSize := True;
  mButtons.BevelOuter := bvNone;
  mButtons.AlignWithMargins := True;
  mButtons.Margins.SetBounds(Gap, Gap, Gap, Gap);
  mButtons.Top := FList.Top + FList.Height + 1;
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

function TAtlasPaintDialog.Checked: TArray<Boolean>;
var
  mIndex: Integer;
begin
  SetLength(Result, FList.Count);
  for mIndex := 0 to FList.Count - 1 do
  begin
    Result[mIndex] := FList.Checked[mIndex] and not FList.Header[mIndex];
  end;
end;

class function TAtlasPaintDialog.Execute(const ASource: string; const ARows: TArray<TAtlasPaintRow>;
  var AChecked: TArray<Boolean>): Boolean;
var
  mDialog: TAtlasPaintDialog;
begin
  mDialog := TAtlasPaintDialog.CreateDialog(nil, ASource, ARows, AChecked);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AChecked := mDialog.Checked;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
