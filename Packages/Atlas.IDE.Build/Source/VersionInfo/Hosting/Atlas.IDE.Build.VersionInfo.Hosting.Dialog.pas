unit Atlas.IDE.Build.VersionInfo.Hosting.Dialog;

// Modaler Dialog „Versionsinfo“ (#790), reine VCL, im Code gebaut:
// - Eine Tabelle: eine Zeile je Versionsoption und je Eintrag von VerInfo_Keys, eine Spalte je Basis, Konfiguration und
//   Plattform. Geerbte Werte stehen grau, Zellen, die von der Basis abweichen, fett in der Warnfarbe.
// - Bearbeiten in der Zelle (Doppelklick, F2, Enter); „Für alle setzen“ schreibt den Wert der Zelle in die Basis und
//   nimmt die Abweichungen der Zeile zurück, „Abweichung entfernen“ macht die Zelle wieder geerbt.
// - Der Dialog rechnet nichts selbst: Prüfung und Pläne kommen aus TAtlasVersionInfoLogic, geschrieben wird über
//   OnWrite in die Projektoptionen der IDE. Danach zeigt er den Stand nach den Schreibaufträgen.

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.VersionInfo.Contract,
  Atlas.IDE.Build.VersionInfo.Hosting.Texts,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Schreibt die Änderungen in die Projektoptionen der IDE; False, wenn das nicht gelang.</summary>
  TAtlasVersionInfoWrite = reference to function(const AWrites: TArray<TAtlasVersionWrite>): Boolean;

  /// <summary>Eingabefeld über einer Zelle: Enter und Esc gehören ihm und schließen nicht den Dialog.</summary>
  TAtlasVersionCellEdit = class(TEdit)
  private
    procedure CMWantSpecialKey(var AMessage: TMessage); message CM_WANTSPECIALKEY;
  end;

  TAtlasVersionInfoDialog = class(TAtlasDialog)
  private
    FSnapshot: TAtlasVersionSnapshot;
    FTable: TAtlasVersionTable;
    FLogic: TAtlasVersionInfoLogic;
    FOnWrite: TAtlasVersionInfoWrite;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FSetForAll: TButton;
    FRemove: TButton;
    FEdit: TAtlasVersionCellEdit;
    /// <summary>Zelle mit dem Fokus (Zeile der Tabelle, Spalte der Tabelle ohne die Eintragsspalte); -1 ohne.</summary>
    FCellRow: Integer;
    FCellColumn: Integer;
    FEditing: Boolean;
    FHoverRow: Integer;
    FHoverColumn: Integer;
    procedure FillColumns;
    procedure FillRows;
    procedure ShowSummary;
    procedure UpdateButtons;
    procedure Rebuild;
    procedure CloseEdit(ARefocus: Boolean);
    procedure ApplyWrites(const AWrites: TArray<TAtlasVersionWrite>; AText: TAtlasVersionInfoTextId);
    function CellAt(AX, AY: Integer; out ARow, AColumn: Integer): Boolean;
    function CellSite(AColumn: Integer): TAtlasVersionSite;
    function RowRefOf(ARow: Integer): TAtlasVersionRowRef;
    procedure ListMouseDown(Sender: TObject; AButton: TMouseButton; Shift: TShiftState; AX, AY: Integer);
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListDblClick(Sender: TObject);
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure EditExit(Sender: TObject);
    procedure SetForAllClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
  public
    constructor CreateDialog(AOwner: TComponent; const AProjectName: string; const ASnapshot: TAtlasVersionSnapshot;
      const ALogic: TAtlasVersionInfoLogic);
    /// <summary>Beschriftung der Zeile: Name der Versionsoption oder der Schlüssel.</summary>
    function RowLabel(ARow: Integer): string;
    /// <summary>Beschriftung der Spalte (Index der Tabelle): „Basis“, „Release / Win32“.</summary>
    function ColumnCaption(AColumn: Integer): string;
    /// <summary>Text der Zelle: der wirksame Wert; leer, wenn ihn keine Ebene setzt.</summary>
    function CellText(ARow, AColumn: Integer): string;
    /// <summary>Text über der Zelle: Zeile und Spalte, eigener oder geerbter Wert, Abweichung.</summary>
    function CellHint(ARow, AColumn: Integer): string;
    /// <summary>Zelle wählen (Zeile und Spalte der Tabelle).</summary>
    procedure SelectCell(ARow, AColumn: Integer);
    /// <summary>Eingabe in die gewählte Zelle wie durch Tippen und Enter; die Prüfung meldet ein Problem, ohne zu
    /// schreiben.</summary>
    function EditCell(const AValue: string): TAtlasVersionProblem;
    /// <summary>Wert der gewählten Zelle in die Basis schreiben und die Abweichungen der Zeile entfernen.</summary>
    procedure SetForAllCell;
    /// <summary>Die gewählte Zelle erbt wieder.</summary>
    procedure RemoveDeviation;
    /// <summary>Kann „Für alle setzen“ jetzt wirken (Zelle gewählt, Wert gesetzt, Schreiber vorhanden)?</summary>
    function CanSetForAll: Boolean;
    /// <summary>Kann „Abweichung entfernen“ jetzt wirken (die gewählte Zelle trägt einen eigenen Wert)?</summary>
    function CanRemove: Boolean;
    /// <summary>Eingabefeld in der Zelle zeigen (Doppelklick, F2, Enter).</summary>
    procedure BeginEdit;
    /// <summary>Eingabefeld ohne Übernehmen schließen.</summary>
    procedure CancelEdit;
    /// <summary>Text des Eingabefelds übernehmen wie Enter.</summary>
    procedure CommitEdit;
    property Snapshot: TAtlasVersionSnapshot read FSnapshot;
    property Table: TAtlasVersionTable read FTable;
    property Editing: Boolean read FEditing;
    property CellEditBox: TAtlasVersionCellEdit read FEdit;
    property OnWrite: TAtlasVersionInfoWrite read FOnWrite write FOnWrite;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 960;
  cListHeight = 420;
  cNoteHeight = 20;
  cEntryColumnWidth = 210;
  cValueColumnWidth = 150;
  /// <summary>Spalten vor den Werten: der Eintrag.</summary>
  cFixedColumns = 1;
  cNoSelection = -1;

{ TAtlasVersionCellEdit }

procedure TAtlasVersionCellEdit.CMWantSpecialKey(var AMessage: TMessage);
begin
  if (AMessage.WParam = VK_ESCAPE) or (AMessage.WParam = VK_RETURN) then
  begin
    AMessage.Result := 1;
  end
  else
  begin
    inherited;
  end;
end;

{ TAtlasVersionInfoDialog }

constructor TAtlasVersionInfoDialog.CreateDialog(AOwner: TComponent; const AProjectName: string;
  const ASnapshot: TAtlasVersionSnapshot; const ALogic: TAtlasVersionInfoLogic);
var
  mList: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FSnapshot := ASnapshot;
  FLogic := ALogic;
  FCellRow := cNoSelection;
  FCellColumn := cNoSelection;
  FHoverRow := cNoSelection;
  FHoverColumn := cNoSelection;
  inherited CreateDialog(AOwner, TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Title, [AProjectName]),
    cDialogWidth);
  mList := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := mList;
  FList.OnMouseDown := ListMouseDown;
  FList.OnMouseMove := ListMouseMove;
  FList.OnKeyDown := ListKeyDown;
  FList.OnDblClick := ListDblClick;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FEdit := TAtlasVersionCellEdit.Create(Self);
  FEdit.Visible := False;
  FEdit.Parent := FList;
  FEdit.OnKeyDown := EditKeyDown;
  FEdit.OnExit := EditExit;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mButtons := AddButtonRow;
  FSetForAll := mButtons.AddButton(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.SetForAll));
  FRemove := mButtons.AddButton(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.RemoveDeviation));
  mButtons.AddButton(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.Close), TAtlasButtonKind.Cancel);
  FSetForAll.OnClick := SetForAllClick;
  FRemove.OnClick := RemoveClick;
  FitHeight;
  // Größer ziehen: Die Tabelle nimmt die Höhe auf.
  AllowResize(mList);
  Rebuild;
  ActiveControl := FList;
end;

procedure TAtlasVersionInfoDialog.Rebuild;
begin
  FTable := FLogic.Table(FSnapshot);
  FillColumns;
  FillRows;
  FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.Hint), TAtlasSignalKind.Info);
  UpdateButtons;
end;

function TAtlasVersionInfoDialog.ColumnCaption(AColumn: Integer): string;
var
  mSite: TAtlasVersionSite;
begin
  Result := '';
  if (AColumn < 0) or (AColumn > High(FTable.Columns)) then
  begin
    Exit;
  end;
  mSite := FTable.Columns[AColumn].Site;
  Result := mSite.Config;
  if mSite.IsBase then
  begin
    Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.ColumnBase);
  end;
  if mSite.Platform <> '' then
  begin
    Result := Result + ' / ' + mSite.Platform;
  end;
end;

function TAtlasVersionInfoDialog.RowLabel(ARow: Integer): string;
var
  mName: string;
begin
  Result := '';
  if (ARow < 0) or (ARow > High(FTable.Rows)) then
  begin
    Exit;
  end;
  mName := FTable.Rows[ARow].Name;
  Result := mName;
  if SameText(mName, cVerInfoMajor) then
  begin
    Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.RowMajor);
  end
  else if SameText(mName, cVerInfoMinor) then
  begin
    Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.RowMinor);
  end
  else if SameText(mName, cVerInfoRelease) then
  begin
    Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.RowRelease);
  end
  else if SameText(mName, cVerInfoBuild) then
  begin
    Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.RowBuild);
  end
  else if SameText(mName, cVerInfoInclude) then
  begin
    Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.RowInclude);
  end
  else if SameText(mName, cVerInfoAutoGen) then
  begin
    Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.RowAutoGen);
  end
  else if SameText(mName, cVerInfoLocale) then
  begin
    Result := TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.RowLocale);
  end;
end;

function TAtlasVersionInfoDialog.CellText(ARow, AColumn: Integer): string;
begin
  Result := '';
  if (ARow >= 0) and (ARow <= High(FTable.Rows)) and (AColumn >= 0) and (AColumn <= High(FTable.Rows[ARow].Cells))
    and FTable.Rows[ARow].Cells[AColumn].Present then
  begin
    Result := FTable.Rows[ARow].Cells[AColumn].Value;
  end;
end;

procedure TAtlasVersionInfoDialog.FillColumns;
var
  mIndex: Integer;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.ColumnEntry), cEntryColumnWidth);
    for mIndex := 0 to High(FTable.Columns) do
    begin
      FList.AddColumn(ColumnCaption(mIndex), cValueColumnWidth);
    end;
  finally
    FList.Columns.EndUpdate;
  end;
end;

procedure TAtlasVersionInfoDialog.FillRows;
var
  mRow, mColumn: Integer;
  mItem: TListItem;
begin
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mRow := 0 to High(FTable.Rows) do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := RowLabel(mRow);
      for mColumn := 0 to High(FTable.Columns) do
      begin
        mItem.SubItems.Add(CellText(mRow, mColumn));
      end;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if (FCellRow > High(FTable.Rows)) or (FCellColumn > High(FTable.Columns)) then
  begin
    FCellRow := cNoSelection;
    FCellColumn := cNoSelection;
  end;
  if (FCellRow >= 0) and (FCellRow < FList.Items.Count) then
  begin
    FList.Selected := FList.Items[FCellRow];
  end;
  FHoverRow := cNoSelection;
  FHoverColumn := cNoSelection;
end;

procedure TAtlasVersionInfoDialog.ShowSummary;
var
  mDiffers, mIndex: Integer;
begin
  mDiffers := 0;
  for mIndex := 0 to High(FTable.Rows) do
  begin
    if FTable.Rows[mIndex].Differs then
    begin
      Inc(mDiffers);
    end;
  end;
  FNote.ShowNote(TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Summary, [Length(FTable.Rows), mDiffers]),
    TAtlasSignalKind.Info);
end;

function TAtlasVersionInfoDialog.CellSite(AColumn: Integer): TAtlasVersionSite;
begin
  Result := Default(TAtlasVersionSite);
  if (AColumn >= 0) and (AColumn <= High(FTable.Columns)) then
  begin
    Result := FTable.Columns[AColumn].Site;
  end;
end;

function TAtlasVersionInfoDialog.RowRefOf(ARow: Integer): TAtlasVersionRowRef;
begin
  Result := Default(TAtlasVersionRowRef);
  if (ARow >= 0) and (ARow <= High(FTable.Rows)) then
  begin
    Result := TAtlasVersionRowRef.Make(FTable.Rows[ARow].Kind, FTable.Rows[ARow].Name);
  end;
end;

function TAtlasVersionInfoDialog.CellHint(ARow, AColumn: Integer): string;
var
  mCell: TAtlasVersionCell;
begin
  Result := '';
  if (ARow < 0) or (ARow > High(FTable.Rows)) or (AColumn < 0) or (AColumn > High(FTable.Rows[ARow].Cells)) then
  begin
    Exit;
  end;
  mCell := FTable.Rows[ARow].Cells[AColumn];
  Result := TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.HoverCell, [RowLabel(ARow), ColumnCaption(AColumn)]);
  if not mCell.Present then
  begin
    Result := Result + sLineBreak + TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.HoverNotSet);
    Exit;
  end;
  if mCell.Own then
  begin
    Result := Result + sLineBreak + TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.HoverOwn, [mCell.Value]);
  end
  else
  begin
    Result := Result + sLineBreak + TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.HoverInherited,
      [mCell.Value]);
  end;
  if mCell.Differs then
  begin
    Result := Result + sLineBreak + TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.HoverDiffers);
  end;
end;

procedure TAtlasVersionInfoDialog.SelectCell(ARow, AColumn: Integer);
begin
  if (ARow < 0) or (ARow > High(FTable.Rows)) or (AColumn < 0) or (AColumn > High(FTable.Columns)) then
  begin
    Exit;
  end;
  CancelEdit;
  FCellRow := ARow;
  FCellColumn := AColumn;
  if ARow < FList.Items.Count then
  begin
    FList.Selected := FList.Items[ARow];
    FList.ItemFocused := FList.Items[ARow];
  end;
  FList.Invalidate;
  UpdateButtons;
end;

function TAtlasVersionInfoDialog.CanSetForAll: Boolean;
begin
  Result := Assigned(FOnWrite) and (FCellRow >= 0) and (FCellColumn >= 0) and
    FTable.Rows[FCellRow].Cells[FCellColumn].Present;
end;

function TAtlasVersionInfoDialog.CanRemove: Boolean;
begin
  Result := Assigned(FOnWrite) and (FCellRow >= 0) and (FCellColumn >= 0) and
    FTable.Rows[FCellRow].Cells[FCellColumn].Own and
    (Length(FLogic.PlanRemove(FSnapshot, CellSite(FCellColumn), RowRefOf(FCellRow))) > 0);
end;

procedure TAtlasVersionInfoDialog.UpdateButtons;
begin
  FSetForAll.Enabled := CanSetForAll;
  FRemove.Enabled := CanRemove;
end;

procedure TAtlasVersionInfoDialog.ApplyWrites(const AWrites: TArray<TAtlasVersionWrite>;
  AText: TAtlasVersionInfoTextId);
begin
  if Length(AWrites) = 0 then
  begin
    FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.NothingChanged), TAtlasSignalKind.Info);
    Exit;
  end;
  if not (Assigned(FOnWrite) and FOnWrite(AWrites)) then
  begin
    FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.WriteFailed), TAtlasSignalKind.Error);
    Exit;
  end;
  FSnapshot := FLogic.Apply(FSnapshot, AWrites);
  FTable := FLogic.Table(FSnapshot);
  FillRows;
  FList.Invalidate;
  FNote.ShowNote(TAtlasVersionInfoStrings.Text(AText), TAtlasSignalKind.Ok);
  UpdateButtons;
end;

function TAtlasVersionInfoDialog.EditCell(const AValue: string): TAtlasVersionProblem;
var
  mValue: string;
  mRef: TAtlasVersionRowRef;
begin
  Result := TAtlasVersionProblem.None;
  if (FCellRow < 0) or (FCellColumn < 0) then
  begin
    Exit;
  end;
  mValue := AValue;
  mRef := RowRefOf(FCellRow);
  Result := FLogic.Check(mRef, mValue);
  case Result of
    TAtlasVersionProblem.NotNumber:
      FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.ProblemNumber), TAtlasSignalKind.Error);
    TAtlasVersionProblem.NotFlag:
      FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.ProblemFlag), TAtlasSignalKind.Error);
  else
    ApplyWrites(FLogic.PlanEdit(FSnapshot, CellSite(FCellColumn), mRef, mValue), TAtlasVersionInfoTextId.Applied);
  end;
end;

procedure TAtlasVersionInfoDialog.SetForAllCell;
begin
  if not CanSetForAll then
  begin
    Exit;
  end;
  ApplyWrites(FLogic.PlanSetForAll(FSnapshot, RowRefOf(FCellRow), FTable.Rows[FCellRow].Cells[FCellColumn].Value),
    TAtlasVersionInfoTextId.Applied);
end;

procedure TAtlasVersionInfoDialog.RemoveDeviation;
begin
  if (FCellRow < 0) or (FCellColumn < 0) then
  begin
    Exit;
  end;
  if not CanRemove then
  begin
    FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.NothingToRemove), TAtlasSignalKind.Info);
    Exit;
  end;
  ApplyWrites(FLogic.PlanRemove(FSnapshot, CellSite(FCellColumn), RowRefOf(FCellRow)),
    TAtlasVersionInfoTextId.Removed);
end;

procedure TAtlasVersionInfoDialog.SetForAllClick(Sender: TObject);
begin
  SetForAllCell;
end;

procedure TAtlasVersionInfoDialog.RemoveClick(Sender: TObject);
begin
  RemoveDeviation;
end;

procedure TAtlasVersionInfoDialog.BeginEdit;
var
  mRect: TRect;
begin
  if (FCellRow < 0) or (FCellColumn < 0) or not Assigned(FOnWrite) then
  begin
    Exit;
  end;
  FList.HandleNeeded;
  mRect := Default(TRect);
  if not ListView_GetSubItemRect(FList.Handle, FCellRow, FCellColumn + cFixedColumns, LVIR_BOUNDS, @mRect) then
  begin
    Exit;
  end;
  FEdit.BoundsRect := mRect;
  FEdit.Text := CellText(FCellRow, FCellColumn);
  FEdit.Visible := True;
  FEditing := True;
  if Showing and FEdit.CanFocus then
  begin
    FEdit.SetFocus;
    FEdit.SelectAll;
  end;
end;

procedure TAtlasVersionInfoDialog.CloseEdit(ARefocus: Boolean);
begin
  if not FEditing then
  begin
    Exit;
  end;
  // Zuerst das Kennzeichen: Das Verstecken löst OnExit aus, das wieder hierher führt.
  FEditing := False;
  FEdit.Visible := False;
  if ARefocus and Showing and FList.CanFocus then
  begin
    FList.SetFocus;
  end;
end;

procedure TAtlasVersionInfoDialog.CancelEdit;
begin
  CloseEdit(True);
end;

procedure TAtlasVersionInfoDialog.CommitEdit;
var
  mValue: string;
begin
  if not FEditing then
  begin
    Exit;
  end;
  mValue := FEdit.Text;
  // Bei einer falschen Eingabe bleibt das Feld offen: Die Meldung sagt, was fehlt.
  if EditCell(mValue) = TAtlasVersionProblem.None then
  begin
    CancelEdit;
  end;
end;

procedure TAtlasVersionInfoDialog.EditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    CommitEdit;
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    CancelEdit;
  end;
end;

procedure TAtlasVersionInfoDialog.EditExit(Sender: TObject);
begin
  // Das Feld verlassen verwirft die Eingabe (Zelle bleibt, wie sie war); der Fokus gehört dem, der ihn bekam.
  CloseEdit(False);
end;

function TAtlasVersionInfoDialog.CellAt(AX, AY: Integer; out ARow, AColumn: Integer): Boolean;
var
  mInfo: TLVHitTestInfo;
begin
  mInfo := Default(TLVHitTestInfo);
  mInfo.pt := Point(AX, AY);
  ARow := cNoSelection;
  AColumn := cNoSelection;
  Result := FList.HandleAllocated and (ListView_SubItemHitTest(FList.Handle, @mInfo) >= 0);
  if Result then
  begin
    ARow := mInfo.iItem;
    // Spalte 0 ist der Eintrag, keine Zelle der Tabelle.
    AColumn := mInfo.iSubItem - cFixedColumns;
    Result := AColumn >= 0;
  end;
end;

procedure TAtlasVersionInfoDialog.ListMouseDown(Sender: TObject; AButton: TMouseButton; Shift: TShiftState;
  AX, AY: Integer);
var
  mRow, mColumn: Integer;
begin
  if CellAt(AX, AY, mRow, mColumn) then
  begin
    SelectCell(mRow, mColumn);
  end;
end;

procedure TAtlasVersionInfoDialog.ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
var
  mRow, mColumn: Integer;
  mHint: string;
begin
  if not CellAt(AX, AY, mRow, mColumn) then
  begin
    mRow := cNoSelection;
    mColumn := cNoSelection;
  end;
  if (mRow = FHoverRow) and (mColumn = FHoverColumn) then
  begin
    Exit;
  end;
  FHoverRow := mRow;
  FHoverColumn := mColumn;
  mHint := CellHint(mRow, mColumn);
  FList.Hint := mHint;
  FList.ShowHint := mHint <> '';
  Application.CancelHint;
  if mHint = '' then
  begin
    ShowSummary;
  end
  else
  begin
    FNote.ShowNote(mHint.Replace(sLineBreak, '  ·  '), TAtlasSignalKind.Info);
  end;
end;

procedure TAtlasVersionInfoDialog.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  mStep: Integer;
begin
  case Key of
    VK_F2, VK_RETURN:
      begin
        Key := 0;
        BeginEdit;
      end;
    VK_LEFT:
      begin
        Key := 0;
        SelectCell(FCellRow, FCellColumn - 1);
      end;
    VK_RIGHT:
      begin
        Key := 0;
        SelectCell(FCellRow, FCellColumn + 1);
      end;
    VK_UP, VK_DOWN:
      begin
        // Die Zelle folgt in derselben Spalte; ohne Zelle beginnt die Wahl oben links.
        mStep := 1;
        if Key = VK_UP then
        begin
          mStep := -1;
        end;
        Key := 0;
        if FCellColumn < 0 then
        begin
          SelectCell(0, 0);
        end
        else
        begin
          SelectCell(FCellRow + mStep, FCellColumn);
        end;
      end;
  end;
end;

procedure TAtlasVersionInfoDialog.ListDblClick(Sender: TObject);
begin
  BeginEdit;
end;

procedure TAtlasVersionInfoDialog.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mRow, mColumn: Integer;
  mCell: TAtlasVersionCell;
  mActive: Boolean;
begin
  DefaultDraw := True;
  mRow := Item.Index;
  mColumn := SubItem - cFixedColumns;
  if (mColumn < 0) or (mRow > High(FTable.Rows)) or (mColumn > High(FTable.Rows[mRow].Cells)) then
  begin
    // Eintragsspalte: nur die Zeile ist gewählt.
    TAtlasUiTheme.RowColors(Sender.Canvas, FList, False, False);
    Exit;
  end;
  mCell := FTable.Rows[mRow].Cells[mColumn];
  mActive := (mRow = FCellRow) and (mColumn = FCellColumn);
  // Gewählt ist nur die Zelle, nicht die ganze Zeile; geerbte und nicht gesetzte Werte grau.
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, mActive, not mCell.Own);
  if mCell.Differs and not mActive then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
end;

end.
