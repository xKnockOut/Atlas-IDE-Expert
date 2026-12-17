/// <summary>Dialog der verwaisten Haltepunkte, die nach einer Änderung keinen eindeutigen Ort mehr haben.</summary>
/// <remarks>
/// Haltepunkte wandern mit dem Code (#841), Fensterteil (nur VCL):
///   Verwaiste Haltepunkte
///   Diese Haltepunkte ließen sich nach der Änderung nicht eindeutig …
///   ┌────────────────────────────────────────────────────────────────┐
///   │ Kunden.pas:42  Schreibe;  (Vorschlag: Zeile 40)                │
///   └────────────────────────────────────────────────────────────────┘
///   [Vorschlag übernehmen] [Löschen] [Schließen]
/// Übernehmen und Löschen wirken auf den gewählten Eintrag über AAction; gelingt
/// es, verschwindet er aus der Liste. Zeilen zeigt der Dialog ab 1.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointAnchorsView;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointAnchors,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Vorschlag übernehmen (ADelete False) bzw. Haltepunkt löschen; True, wenn es gelang.</summary>
  TAtlasOrphanAction = reference to function(const AOrphan: TAtlasAnchorOrphan; ADelete: Boolean): Boolean;

  TAtlasBreakpointOrphanDialog = class(TAtlasDialog)
  private
    FOrphans: TAtlasAnchorOrphans;
    FAction: TAtlasOrphanAction;
    FList: TListBox;
    FApply: TButton;
    FDelete: TButton;
    /// <summary>Legt die Zeile mit dem Hinweis an.</summary>
    procedure CreateHint;
    /// <summary>Legt die Liste der Verwaisten an.</summary>
    procedure CreateList;
    /// <summary>Legt die Knöpfe „Übernehmen“, „Löschen“ und „Schließen“ an.</summary>
    procedure CreateButtons;
    /// <summary>Übernimmt den vorgeschlagenen Ort des gewählten Haltepunkts.</summary>
    procedure ApplyClick(Sender: TObject);
    /// <summary>Löscht den gewählten Haltepunkt.</summary>
    procedure DeleteClick(Sender: TObject);
    /// <summary>Auswahl in der Liste geändert: Knöpfe anpassen.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Gibt „Übernehmen“ und „Löschen“ nur frei, wenn ein Eintrag gewählt ist.</summary>
    procedure UpdateButtons;
  protected
    procedure DoShow; override;
  public
    /// <summary>Legt den Dialog für die Verwaisten AOrphans an; AAction führt die Wahl aus.</summary>
    constructor CreateDialog(AOwner: TComponent; const AOrphans: TAtlasAnchorOrphans;
      const AAction: TAtlasOrphanAction);
    /// <summary>Liste füllen; braucht ein Fenster (DoShow, Tests nach HandleNeeded).</summary>
    procedure Fill;
    /// <summary>Gewählten Eintrag übernehmen bzw. löschen (wie die Knöpfe).</summary>
    procedure Act(ADelete: Boolean);
    /// <summary>Text eines Eintrags: „Kunden.pas:42  Schreibe;  (Vorschlag: Zeile 40)“.</summary>
    class function ItemText(const AOrphan: TAtlasAnchorOrphan): string; static;
    /// <summary>Zeigt den Dialog modal; Ergebnis: die noch verwaisten Haltepunkte.</summary>
    class function Execute(const AOrphans: TAtlasAnchorOrphans; const AAction: TAtlasOrphanAction):
      TAtlasAnchorOrphans; static;
    /// <summary>Verwaiste Haltepunkte, die der Dialog zeigt.</summary>
    property Orphans: TAtlasAnchorOrphans read FOrphans;
    /// <summary>Liste der Verwaisten.</summary>
    property OrphanList: TListBox read FList;
    /// <summary>Knopf „Übernehmen“.</summary>
    property ApplyButton: TButton read FApply;
    /// <summary>Knopf „Löschen“.</summary>
    property DeleteButton: TButton read FDelete;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts;

const
  cDialogWidth = 620;
  cHintHeight = 36;
  cListHeight = 200;

{ TAtlasBreakpointOrphanDialog }

constructor TAtlasBreakpointOrphanDialog.CreateDialog(AOwner: TComponent; const AOrphans: TAtlasAnchorOrphans;
  const AAction: TAtlasOrphanAction);
begin
  inherited CreateDialog(AOwner, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsTitle),
    cDialogWidth);
  FOrphans := AOrphans;
  FAction := AAction;
  CreateHint;
  CreateList;
  CreateButtons;
  FitHeight;
  AllowResize(FList);
  ActiveControl := FList;
end;

procedure TAtlasBreakpointOrphanDialog.DoShow;
begin
  inherited;
  // Die Liste braucht ein Fenster: erst hier füllen.
  Fill;
end;

procedure TAtlasBreakpointOrphanDialog.CreateHint;
var
  mRow: TPanel;
  mLabel: TLabel;
begin
  mRow := AddRow(cHintHeight);
  mLabel := AddLabel(mRow, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsHint));
  mLabel.ShowAccelChar := False;
  // Feste Breite aus der Zeile: kein Schrumpfen auf die längste Zeile.
  mLabel.AutoSize := False;
  mLabel.Align := alClient;
  mLabel.WordWrap := True; // window-ok: feste Größe (AutoSize aus, alClient)
end;

procedure TAtlasBreakpointOrphanDialog.CreateList;
begin
  FList := AddList(cListHeight, 0);
  FList.OnClick := ListClick;
end;

procedure TAtlasBreakpointOrphanDialog.CreateButtons;
var
  mButtons: TAtlasButtonRow;
  mClose: TButton;
begin
  mButtons := AddButtonRow;
  FApply := mButtons.AddButton(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsApply),
    TAtlasButtonKind.Default);
  FApply.OnClick := ApplyClick;
  FDelete := mButtons.AddButton(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsDelete));
  FDelete.OnClick := DeleteClick;
  mClose := mButtons.AddButton(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointAnchorsClose),
    TAtlasButtonKind.Cancel);
  mClose.ModalResult := mrCancel;
end;

procedure TAtlasBreakpointOrphanDialog.ApplyClick(Sender: TObject);
begin
  Act(False);
end;

procedure TAtlasBreakpointOrphanDialog.DeleteClick(Sender: TObject);
begin
  Act(True);
end;

procedure TAtlasBreakpointOrphanDialog.ListClick(Sender: TObject);
begin
  UpdateButtons;
end;

procedure TAtlasBreakpointOrphanDialog.UpdateButtons;
var
  mChosen: Boolean;
begin
  mChosen := (FList.ItemIndex >= 0) and (FList.ItemIndex <= High(FOrphans));
  FApply.Enabled := mChosen;
  FDelete.Enabled := mChosen;
end;

procedure TAtlasBreakpointOrphanDialog.Fill;
var
  mOrphan: TAtlasAnchorOrphan;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mOrphan in FOrphans do
    begin
      FList.Items.Add(ItemText(mOrphan));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FList.Items.Count > 0 then
  begin
    FList.ItemIndex := 0;
  end;
  UpdateButtons;
end;

procedure TAtlasBreakpointOrphanDialog.Act(ADelete: Boolean);
var
  mIndex: Integer;
begin
  mIndex := FList.ItemIndex;
  if (mIndex < 0) or (mIndex > High(FOrphans)) or not Assigned(FAction) then
  begin
    Exit;
  end;
  if not FAction(FOrphans[mIndex], ADelete) then
  begin
    Exit;
  end;
  System.Delete(FOrphans, mIndex, 1);
  FList.Items.Delete(mIndex);
  if FList.Items.Count > 0 then
  begin
    FList.ItemIndex := Min(mIndex, FList.Items.Count - 1);
  end;
  UpdateButtons;
end;

class function TAtlasBreakpointOrphanDialog.ItemText(const AOrphan: TAtlasAnchorOrphan): string;
begin
  Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointAnchorsItem,
    [ExtractFileName(AOrphan.Item.FileName.Replace('/', PathDelim)), AOrphan.Item.Line + 1,
    AOrphan.Item.Anchor.Anchor.Text, AOrphan.Suggestion + 1]);
end;

class function TAtlasBreakpointOrphanDialog.Execute(const AOrphans: TAtlasAnchorOrphans;
  const AAction: TAtlasOrphanAction): TAtlasAnchorOrphans;
var
  mDialog: TAtlasBreakpointOrphanDialog;
begin
  mDialog := TAtlasBreakpointOrphanDialog.CreateDialog(nil, AOrphans, AAction);
  try
    mDialog.ShowModal;
    Result := mDialog.Orphans;
  finally
    mDialog.Free;
  end;
end;

end.
