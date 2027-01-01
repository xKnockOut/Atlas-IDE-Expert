/// <summary>Dialoge der Haltepunkt-Sätze zum Speichern, Wechseln, Hinzufügen und Löschen.</summary>
/// <remarks>
/// Dialoge der Haltepunkt-Sätze (#586), nur VCL:
///   Speichern                              Wechseln/Hinzufügen/Löschen
///   Name des Satzes (vorhandener …):      ┌──────────────────────────────────┐
///   [Import                         ▾]    │ Import (12 Haltepunkte, Branch …)│
///   [x] An Branch feature/import koppeln  │ Speichern (3 Haltepunkte)        │
///              [Speichern] [Abbrechen]    └──────────────────────────────────┘
///                                                     [Wechseln] [Abbrechen]
/// Liste und Auswahlfeld füllt erst DoShow (brauchen ein Fenster).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointSetsView;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Debugger.Debug.Hosting.Logic;

type
  {$SCOPEDENUMS ON}
  TAtlasBreakpointSetMode = (Save, Switch, Add, Delete);
  {$SCOPEDENUMS OFF}

  /// <summary>Wahl im Dialog der Haltepunktsätze.</summary>
  TAtlasBreakpointSetChoice = record
    /// <summary>Name des Satzes.</summary>
    Name: string;
    /// <summary>Gekoppelter Branch; leer ohne Kopplung.</summary>
    Branch: string;
  end;

  TAtlasBreakpointSetDialog = class(TAtlasDialog)
  private
    FDebug: TAtlasDebugLogic;
    FMode: TAtlasBreakpointSetMode;
    FSets: TAtlasBreakpointSetList;
    FBranch: string;
    FSelected: string;
    FName: TComboBox;
    FCouple: TCheckBox;
    FList: TListBox;
    FOk: TButton;
    FFilled: Boolean;
    /// <summary>Legt Namensfeld und Kopplung an den Branch zum Speichern an.</summary>
    procedure CreateSaveRows;
    /// <summary>Legt die Liste der Sätze an.</summary>
    procedure CreateList;
    /// <summary>Legt die Knöpfe an.</summary>
    procedure CreateButtons;
    /// <summary>Doppelklick wählt den Satz wie „OK“.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Schließt mit OK, wenn ein Name gewählt ist.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>Titel je nach Art des Dialogs.</summary>
    function TitleText: string;
    /// <summary>Beschriftung des OK-Knopfs je nach Art des Dialogs.</summary>
    function OkText: string;
  protected
    procedure DoShow; override;
  public
    /// <summary>Legt den Dialog der Art AMode für die Sätze ASets an, mit Branch ABranch und vorgewähltem Satz
    /// ASelected.</summary>
    constructor CreateDialog(ADebug: TAtlasDebugLogic; AOwner: TComponent; AMode: TAtlasBreakpointSetMode;
      const ASets: TAtlasBreakpointSetList; const ABranch, ASelected: string);
    /// <summary>Liste bzw. Auswahlfeld füllen; braucht ein Fenster (DoShow, Tests nach HandleNeeded). Einmal.
    /// </summary>
    procedure Fill;
    /// <summary>Gewählter bzw. eingegebener Name; '' ohne Wahl.</summary>
    function ChosenName: string;
    /// <summary>Speichern: Branch zum Koppeln ('' ohne).</summary>
    function ChosenBranch: string;
    /// <summary>Text eines Satzes in der Liste.</summary>
    class function ItemText(const ASet: TAtlasBreakpointSet): string; static;
    /// <summary>Zeigt den Dialog modal; False bei Abbrechen.</summary>
    class function Execute(ADebug: TAtlasDebugLogic; AMode: TAtlasBreakpointSetMode;
      const ASets: TAtlasBreakpointSetList;
      const ABranch, ASelected: string; out AChoice: TAtlasBreakpointSetChoice): Boolean; static;
    /// <summary>Name des Satzes beim Speichern.</summary>
    property NameBox: TComboBox read FName;
    /// <summary>Kopplung an den Branch.</summary>
    property CoupleCheck: TCheckBox read FCouple;
    /// <summary>Liste der Sätze.</summary>
    property SetList: TListBox read FList;
    /// <summary>OK-Knopf.</summary>
    property OkButton: TButton read FOk;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsTexts;

const
  cDialogWidth = 460;
  cRowHeight = 24;
  cListHeight = 180;

{ TAtlasBreakpointSetDialog }

constructor TAtlasBreakpointSetDialog.CreateDialog(ADebug: TAtlasDebugLogic; AOwner: TComponent;
  AMode: TAtlasBreakpointSetMode;
  const ASets: TAtlasBreakpointSetList; const ABranch, ASelected: string);
begin
  FDebug := ADebug;
  // Titel hängt vom Modus ab: vor dem geerbten Konstruktor setzen.
  FMode := AMode;
  inherited CreateDialog(AOwner, TitleText, cDialogWidth);
  FSets := ASets;
  FBranch := ABranch;
  FSelected := ASelected;
  if FMode = TAtlasBreakpointSetMode.Save then
  begin
    CreateSaveRows;
  end
  else
  begin
    CreateList;
  end;
  CreateButtons;
  FitHeight;
  if FList <> nil then
  begin
    AllowResize(FList);
    ActiveControl := FList;
  end
  else
  begin
    ActiveControl := FName;
  end;
end;

procedure TAtlasBreakpointSetDialog.DoShow;
begin
  inherited;
  Fill;
end;

procedure TAtlasBreakpointSetDialog.CreateSaveRows;
var
  mRow: TPanel;
  mLabel: TLabel;
begin
  mRow := AddRow(cRowHeight);
  mLabel := AddLabel(mRow, TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetName));
  mLabel.ShowAccelChar := False;
  mRow := AddRow(cRowHeight);
  FName := TComboBox.Create(Self);
  FName.Style := csDropDown;
  FName.Align := alClient;
  FName.Parent := mRow;
  if FBranch <> '' then
  begin
    mRow := AddRow(cRowHeight);
    FCouple := TCheckBox.Create(Self);
    FCouple.Caption := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetBranch, [FBranch]);
    FCouple.Align := alClient;
    FCouple.Parent := mRow;
  end;
end;

procedure TAtlasBreakpointSetDialog.CreateList;
begin
  FList := AddList(cListHeight, cRowGap);
  FList.OnDblClick := ListDblClick;
end;

procedure TAtlasBreakpointSetDialog.CreateButtons;
var
  mButtons: TAtlasButtonRow;
  mCancel: TButton;
begin
  mButtons := AddButtonRow;
  FOk := mButtons.AddButton(OkText, TAtlasButtonKind.Default);
  FOk.OnClick := OkClick;
  mCancel := mButtons.AddButton(TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetCancel),
    TAtlasButtonKind.Cancel);
  mCancel.ModalResult := mrCancel;
end;

procedure TAtlasBreakpointSetDialog.ListDblClick(Sender: TObject);
begin
  OkClick(Sender);
end;

procedure TAtlasBreakpointSetDialog.OkClick(Sender: TObject);
begin
  if ChosenName <> '' then
  begin
    ModalResult := mrOk;
  end;
end;

function TAtlasBreakpointSetDialog.TitleText: string;
begin
  case FMode of
    TAtlasBreakpointSetMode.Save:
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetSaveTitle);
    TAtlasBreakpointSetMode.Add:
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetAddTitle);
    TAtlasBreakpointSetMode.Delete:
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetDeleteTitle);
  else
    Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetSwitchTitle);
  end;
end;

function TAtlasBreakpointSetDialog.OkText: string;
begin
  case FMode of
    TAtlasBreakpointSetMode.Save:
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetSave);
    TAtlasBreakpointSetMode.Add:
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetAdd);
    TAtlasBreakpointSetMode.Delete:
      Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetDelete);
  else
    Result := TAtlasBreakpointsStrings.Text(TAtlasBreakpointsTextId.BreakpointSetSwitch);
  end;
end;

procedure TAtlasBreakpointSetDialog.Fill;
var
  mSet: TAtlasBreakpointSet;
  mIndex: Integer;
begin
  if FFilled then
  begin
    Exit;
  end;
  FFilled := True;
  if FName <> nil then
  begin
    FName.Items.BeginUpdate;
    try
      for mSet in FSets do
      begin
        FName.Items.Add(mSet.Name);
      end;
    finally
      FName.Items.EndUpdate;
    end;
    FName.Text := FSelected;
    if (FCouple <> nil) and (FDebug.BreakpointLogic.BreakpointSets.ForBranch(FSets, FBranch) >= 0) then
    begin
      FCouple.Checked := SameText(FSets[FDebug.BreakpointLogic.BreakpointSets.ForBranch(FSets, FBranch)].Name,
        FSelected);
    end;
    Exit;
  end;
  FList.Items.BeginUpdate;
  try
    for mIndex := 0 to High(FSets) do
    begin
      FList.Items.Add(ItemText(FSets[mIndex]));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  for mIndex := 0 to High(FSets) do
  begin
    if SameText(FSets[mIndex].Name, FSelected) then
    begin
      FList.ItemIndex := mIndex;
    end;
  end;
  if (FList.ItemIndex < 0) and (FList.Items.Count > 0) then
  begin
    FList.ItemIndex := 0;
  end;
end;

function TAtlasBreakpointSetDialog.ChosenName: string;
begin
  Result := '';
  if FName <> nil then
  begin
    Result := Trim(FName.Text);
  end
  else if (FList <> nil) and (FList.ItemIndex >= 0) and (FList.ItemIndex <= High(FSets)) then
  begin
    Result := FSets[FList.ItemIndex].Name;
  end;
end;

function TAtlasBreakpointSetDialog.ChosenBranch: string;
begin
  Result := '';
  if (FCouple <> nil) and FCouple.Checked then
  begin
    Result := FBranch;
  end;
end;

class function TAtlasBreakpointSetDialog.ItemText(const ASet: TAtlasBreakpointSet): string;
begin
  if ASet.Branch <> '' then
  begin
    Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetItemBranch,
      [ASet.Name, Length(ASet.Entries), ASet.Branch]);
  end
  else
  begin
    Result := TAtlasBreakpointsStrings.Fmt(TAtlasBreakpointsTextId.BreakpointSetItem, [ASet.Name,
      Length(ASet.Entries)]);
  end;
end;

class function TAtlasBreakpointSetDialog.Execute(ADebug: TAtlasDebugLogic; AMode: TAtlasBreakpointSetMode;
  const ASets: TAtlasBreakpointSetList; const ABranch, ASelected: string;
  out AChoice: TAtlasBreakpointSetChoice): Boolean;
var
  mDialog: TAtlasBreakpointSetDialog;
begin
  AChoice := Default(TAtlasBreakpointSetChoice);
  mDialog := TAtlasBreakpointSetDialog.CreateDialog(ADebug, nil, AMode, ASets, ABranch, ASelected);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AChoice.Name := mDialog.ChosenName;
      AChoice.Branch := mDialog.ChosenBranch;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
