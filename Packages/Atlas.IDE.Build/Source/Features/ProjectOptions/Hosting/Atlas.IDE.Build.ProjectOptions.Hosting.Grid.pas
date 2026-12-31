/// <summary>Tabelle des Dialogs „Projektoptionen“: Zeilen je Option, Spalten je Konfiguration und Plattform, Hover,
/// Bearbeiten und Kontextmenü.</summary>
/// <remarks>
/// Tabelle des Dialogs „Projektoptionen“ (#525, #3875), aus dem Dialog ausgelagert: füllt die Liste (eine Zeile je
/// Option, eine Spalte je Konfiguration und Plattform), zeichnet Abweichungen und ungespeicherte Zellen, zeigt Wert
/// und Herkunft über einer Zelle und bietet mit Sitzung Bearbeiten (F2, Doppelklick) und das Kontextmenü mit den
/// Aktionen des Kerns (IAtlasProjectOptionsEditing). Nach jedem Schreibschritt meldet sie sich über AOnChanged, damit
/// der Dialog seine Knöpfe nachzieht.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.Grid;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Die Tabelle hat neu gefüllt oder geschrieben; der Dialog zieht seine Knöpfe nach.</summary>
  TAtlasProjectOptionsGridChanged = procedure of object;

  TAtlasProjectOptionsGrid = class
  private type
    /// <summary>Zelle: Zeile der Anzeige, Spalte der Tabelle.</summary>
    TCell = record
      Row: Integer;
      Column: Integer;
    end;
  private
    /// <summary>Letzte Antwort des Servers; FView ist sie mit den Werten der Sitzung überlagert.</summary>
    FServerView: TAtlasProjectOptionsView;
    FView: TAtlasProjectOptionsView;
    /// <summary>Bearbeiten der Zellen; nur mit Sitzung benutzt.</summary>
    FEditing: IAtlasProjectOptionsEditing;
    /// <summary>Bearbeitungssitzung des Service; nil = nur lesen.</summary>
    FSession: IAtlasProjectOptionsSession;
    FShown: TAtlasProjectOptionRows;
    FOnChanged: TAtlasProjectOptionsGridChanged;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FMenu: TPopupMenu;
    /// <summary>Zelle unter der Maus.</summary>
    FHover: TCell;
    /// <summary>Zuletzt angeklickte Zelle für F2, Doppelklick und Menü; nach einem Klick neben die Zeilen ohne Zeile.
    /// </summary>
    FCell: TCell;
    FOnlyDifferences: Boolean;
    FQuery: string;
    /// <summary>Zeigt, wie viele Optionen gezeigt sind, insgesamt da sind und abweichen.</summary>
    procedure ShowSummary;
    /// <summary>Zeile in FView zur Zeile der Anzeige; -1 ohne.</summary>
    function ViewRow(ARow: Integer): Integer;
    /// <summary>Zelle der Anzeige gültig? ACell ist dann der Index in den Zellen der Zeile.</summary>
    function ValidCell(ARow, AColumn: Integer; out ACell: Integer): Boolean;
    /// <summary>Zeigt Wert und Herkunft der Zelle unter der Maus.</summary>
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Zeichnet abweichende und ungespeicherte Zellen hervorgehoben.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    /// <summary>Tastatur: Die markierte Zeile wird die aktuelle, die Spalte bleibt die zuletzt angeklickte.</summary>
    procedure TakeSelectedRow;
    /// <summary>Merkt die Zelle unter der Maus als aktuelle Zelle. Liegt dort keine, gibt es keine aktuelle Zeile; die
    /// Spalte bleibt für die Tastatur.</summary>
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Doppelklick bearbeitet die aktuelle Zelle.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Merkt die Zelle unter dem Kontextmenü; ohne Aktionen erscheint kein Menü.</summary>
    procedure ListContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    /// <summary>F2 bearbeitet die aktuelle Zelle der gewählten Zeile.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Füllt das Kontextmenü mit den Aktionen der aktuellen Zelle.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Führt die gewählte Aktion des Kontextmenüs aus.</summary>
    procedure MenuClick(Sender: TObject);
  public
    /// <summary>ASession nil: nur lesen, AEditing darf dann auch nil sein. AOnChanged darf nil sein.</summary>
    constructor Create(const AView: TAtlasProjectOptionsView; const AEditing: IAtlasProjectOptionsEditing;
      const ASession: IAtlasProjectOptionsSession; AOnChanged: TAtlasProjectOptionsGridChanged);
    /// <summary>Hängt die Ereignisse von Liste und Menü ab; die Steuerelemente gehören dem Dialog.</summary>
    destructor Destroy; override;
    /// <summary>Liste und Hinweiszeile des Dialogs anbinden; das Kontextmenü gehört AOwner.</summary>
    procedure Attach(AOwner: TComponent; AList: TAtlasListView; ANote: TAtlasNoteLabel);
    /// <summary>Legt die Spalten an: Gruppe, Option und je Konfiguration und Plattform eine.</summary>
    procedure FillColumns;
    /// <summary>Füllt die Zeilen nach „nur Abweichungen“ und Suchtext.</summary>
    procedure FillRows;
    /// <summary>Filter setzen (nur Abweichungen, Suchtext) und die Zeilen neu füllen.</summary>
    procedure SetFilter(AOnlyDifferences: Boolean; const AQuery: string);
    /// <summary>Neue Antwort des Servers zeigen (Spalten und Zeilen).</summary>
    procedure ShowServerView(const AView: TAtlasProjectOptionsView);
    /// <summary>Sitzung erneut über die Antwort des Servers legen und die Zeilen neu füllen.</summary>
    procedure Refresh;
    /// <summary>Sitzung zurücknehmen (Modul meldet sich ab); danach nur lesen.</summary>
    procedure DetachSession;
    /// <summary>Text von Wert und Herkunft der Zelle (Zeile der Anzeige, Spalte der Tabelle).</summary>
    function CellHint(ARow, AColumn: Integer): string;
    /// <summary>Zelle im Eingabedialog bearbeiten (F2, Doppelklick); ohne Sitzung oder Ebene nichts.</summary>
    procedure EditCell(ARow, AColumn: Integer);
    /// <summary>Angebotene Aktionen der Zelle (Kontextmenü); leer ohne Sitzung.</summary>
    function MenuActions(ARow, AColumn: Integer): TArray<TAtlasProjectOptionAction>;
    /// <summary>Aktion ausführen; AValue nur für Bearbeiten (wird normalisiert). Danach zeigt die Tabelle die Werte
    /// aus der IDE.</summary>
    procedure RunAction(ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction; const AValue: string);
    /// <summary>Die ganze Tabelle der Serverantwort.</summary>
    property View: TAtlasProjectOptionsView read FView;
    /// <summary>Die gezeigten Zeilen nach dem Filter.</summary>
    property Shown: TAtlasProjectOptionRows read FShown;
  end;

implementation

uses
  System.UITypes,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.ProjectOptions.Hosting.CellEditor,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cGroupColumnWidth = 110;
  cOptionColumnWidth = 220;
  cValueColumnWidth = 180;
  /// <summary>Spalten vor den Werten: Gruppe und Option.</summary>
  cFixedColumns = 2;
  cNoSelection = -1;

  cGroupTexts: array[TAtlasProjectOptionGroup] of TAtlasProjectOptionsTextId = (
    TAtlasProjectOptionsTextId.GroupCompiler, TAtlasProjectOptionsTextId.GroupLinker,
    TAtlasProjectOptionsTextId.GroupSearchPaths, TAtlasProjectOptionsTextId.GroupDefines,
    TAtlasProjectOptionsTextId.GroupOutput, TAtlasProjectOptionsTextId.GroupVersionInfo,
    TAtlasProjectOptionsTextId.GroupOther);

/// <summary>Werteart einer Zeile mit dem Wert der Zelle; Pfadlisten gelten als Liste.</summary>
function CellKind(const AEditing: IAtlasProjectOptionsEditing; const ARow: TAtlasProjectOptionRow;
  ACell: Integer): TAtlasOptionValueKind;
begin
  Result := AEditing.KindOf(ARow.Name, ARow.IsList, ARow.Cells[ACell].Value);
  // Pfadlisten (Suchpfade) bekommen die Listeneingabe: ein Eintrag je Zeile.
  if (Result = TAtlasOptionValueKind.Path) and ARow.IsList then
  begin
    Result := TAtlasOptionValueKind.List;
  end;
end;

function ActionText(AAction: TAtlasProjectOptionAction): string;
begin
  case AAction of
    TAtlasProjectOptionAction.MoveToBase:
      Result := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuMoveToBase);
    TAtlasProjectOptionAction.CopyToAll:
      Result := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuCopyToAll);
    TAtlasProjectOptionAction.ResetToInherited:
      Result := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuReset);
    TAtlasProjectOptionAction.TakeFromOther:
      Result := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuTakeFromOther);
  else
    Result := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.MenuEdit);
  end;
end;

/// <summary>Zelle der Liste unter dem Punkt (Zeile, Spalte mit den festen Spalten).</summary>
function CellAt(AList: TAtlasListView; AX, AY: Integer; out ARow, AColumn: Integer): Boolean;
var
  mInfo: TLVHitTestInfo;
begin
  mInfo := Default(TLVHitTestInfo);
  mInfo.pt := Point(AX, AY);
  ARow := cNoSelection;
  AColumn := cNoSelection;
  Result := (AList <> nil) and AList.HandleAllocated and (ListView_SubItemHitTest(AList.Handle, @mInfo) >= 0);
  if Result then
  begin
    // Zeile der Daten, auch wenn die Liste umsortiert ist (#3878).
    ARow := mInfo.iItem;
    if (ARow >= 0) and (ARow < AList.Items.Count) then
    begin
      ARow := AList.RowOf(AList.Items[ARow]);
    end;
    AColumn := mInfo.iSubItem;
  end;
end;

{ TAtlasProjectOptionsGrid }

constructor TAtlasProjectOptionsGrid.Create(const AView: TAtlasProjectOptionsView;
  const AEditing: IAtlasProjectOptionsEditing; const ASession: IAtlasProjectOptionsSession;
  AOnChanged: TAtlasProjectOptionsGridChanged);
begin
  inherited Create;
  FEditing := AEditing;
  FSession := ASession;
  FOnChanged := AOnChanged;
  FServerView := AView;
  FView := AView;
  if FSession <> nil then
  begin
    FView := FSession.Overlay(AView);
  end;
  FHover.Row := cNoSelection;
  FHover.Column := cNoSelection;
  FCell.Row := cNoSelection;
  FCell.Column := cFixedColumns;
end;

destructor TAtlasProjectOptionsGrid.Destroy;
begin
  if FList <> nil then
  begin
    FList.OnMouseMove := nil;
    FList.OnCustomDrawSubItem := nil;
    FList.OnMouseDown := nil;
    FList.OnDblClick := nil;
    FList.OnContextPopup := nil;
    FList.OnKeyDown := nil;
    FList.PopupMenu := nil;
  end;
  if FMenu <> nil then
  begin
    FMenu.OnPopup := nil;
  end;
  inherited Destroy;
end;

procedure TAtlasProjectOptionsGrid.Attach(AOwner: TComponent; AList: TAtlasListView; ANote: TAtlasNoteLabel);
begin
  FList := AList;
  FNote := ANote;
  FList.OnMouseMove := ListMouseMove;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FList.OnMouseDown := ListMouseDown;
  FList.OnDblClick := ListDblClick;
  FList.OnContextPopup := ListContextPopup;
  FList.OnKeyDown := ListKeyDown;
  FMenu := TPopupMenu.Create(AOwner);
  FMenu.AutoPopup := True;
  FMenu.OnPopup := MenuPopup;
  FList.PopupMenu := FMenu;
end;

procedure TAtlasProjectOptionsGrid.FillColumns;
var
  mIndex: Integer;
begin
  FList.HandleNeeded;
  FList.Columns.BeginUpdate;
  try
    FList.Columns.Clear;
    FList.AddColumn(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ColumnGroup), cGroupColumnWidth);
    FList.AddColumn(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ColumnOption), cOptionColumnWidth);
    for mIndex := 0 to High(FView.Columns) do
    begin
      FList.AddColumn(FView.ColumnCaption(mIndex), cValueColumnWidth);
    end;
  finally
    FList.Columns.EndUpdate;
  end;
end;

procedure TAtlasProjectOptionsGrid.FillRows;
var
  mIndex: Integer;
  mItem: TListItem;
  mCell: TAtlasProjectOptionCell;
begin
  FShown := FView.Select(FOnlyDifferences, FQuery);
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FShown) do
    begin
      mItem := FList.Items.Add;
      mItem.Caption := TAtlasProjectOptionsStrings.Text(cGroupTexts[FShown[mIndex].Group]);
      mItem.SubItems.Add(FShown[mIndex].Name);
      for mCell in FShown[mIndex].Cells do
      begin
        // Ungespeichert ohne sichtbaren Wert (zurückgesetzt, nirgends mehr gesetzt, oder ''): Die Markierung
        // braucht Text.
        if mCell.Pending and (mCell.Text = '') then
        begin
          mItem.SubItems.Add(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.PendingNoValue));
        end
        else
        begin
          mItem.SubItems.Add(mCell.Text);
        end;
      end;
    end;
  finally
    FList.Items.EndUpdate;
    FList.Resort;
  end;
  FHover.Row := cNoSelection;
  FHover.Column := cNoSelection;
  ShowSummary;
end;

procedure TAtlasProjectOptionsGrid.SetFilter(AOnlyDifferences: Boolean; const AQuery: string);
begin
  FOnlyDifferences := AOnlyDifferences;
  FQuery := AQuery;
  FillRows;
end;

procedure TAtlasProjectOptionsGrid.ShowSummary;
begin
  FNote.ShowNote(TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.Summary,
    [Length(FShown), Length(FView.Rows), Length(FView.Deviations)]), TAtlasSignalKind.Info);
end;

procedure TAtlasProjectOptionsGrid.ShowServerView(const AView: TAtlasProjectOptionsView);
begin
  FServerView := AView;
  FillColumns;
  Refresh;
end;

procedure TAtlasProjectOptionsGrid.Refresh;
begin
  // Der Server liefert bis zum Speichern den Plattenstand; die Sitzung legt die Werte aus der IDE darüber.
  FView := FServerView;
  if FSession <> nil then
  begin
    FView := FSession.Overlay(FServerView);
  end;
  FillRows;
  if Assigned(FOnChanged) then
  begin
    FOnChanged;
  end;
end;

procedure TAtlasProjectOptionsGrid.DetachSession;
begin
  FSession := nil;
  Refresh;
end;

function TAtlasProjectOptionsGrid.ViewRow(ARow: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := cNoSelection;
  if (ARow < 0) or (ARow > High(FShown)) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FView.Rows) do
  begin
    if FView.Rows[mIndex].Name = FShown[ARow].Name then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasProjectOptionsGrid.ValidCell(ARow, AColumn: Integer; out ACell: Integer): Boolean;
begin
  ACell := AColumn - cFixedColumns;
  Result := (ARow >= 0) and (ARow <= High(FShown)) and (ACell >= 0) and (ACell <= High(FView.Columns));
end;

function TAtlasProjectOptionsGrid.MenuActions(ARow, AColumn: Integer): TArray<TAtlasProjectOptionAction>;
var
  mCell: Integer;
begin
  Result := nil;
  // Ohne Sitzung bietet der Kern „Bearbeiten“ an; das Fenster ist dann aber nur lesend.
  if (FSession = nil) or not ValidCell(ARow, AColumn, mCell) or (ViewRow(ARow) < 0) then
  begin
    Exit;
  end;
  Result := FEditing.Available(FView, ViewRow(ARow), mCell, FSession);
end;

procedure TAtlasProjectOptionsGrid.RunAction(ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction;
  const AValue: string);
var
  mCell, mRow: Integer;
  mValue: string;
  mColumn: TAtlasProjectOptionColumn;
begin
  if (FSession = nil) or not ValidCell(ARow, AColumn, mCell) then
  begin
    Exit;
  end;
  mRow := ViewRow(ARow);
  if mRow < 0 then
  begin
    Exit;
  end;
  mColumn := FView.Columns[mCell];
  if not FSession.HasSite(mColumn.Site) then
  begin
    FNote.ShowNote(TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.MissingSite,
      [mColumn.Caption, TAtlasProjectOptionsView.ProjectName(mColumn.Project)]), TAtlasSignalKind.Error);
    Exit;
  end;
  mValue := AValue;
  if AAction = TAtlasProjectOptionAction.Edit then
  begin
    mValue := FEditing.Normalize(CellKind(FEditing, FView.Rows[mRow], mCell), AValue, FView.Rows[mRow].Name);
  end;
  if not FEditing.Apply(FSession, FView, mRow, mCell, AAction, mValue) then
  begin
    Refresh;
    FNote.ShowNote(TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.WriteFailed, [FView.Rows[mRow].Name]),
      TAtlasSignalKind.Error);
    Exit;
  end;
  Refresh;
end;

procedure TAtlasProjectOptionsGrid.EditCell(ARow, AColumn: Integer);
var
  mCell, mRow: Integer;
  mKind: TAtlasOptionValueKind;
  mChoices: TArray<string>;
  mName, mResult: string;
begin
  if (FSession = nil) or not FEditing.Offers(MenuActions(ARow, AColumn), TAtlasProjectOptionAction.Edit)
    or not ValidCell(ARow, AColumn, mCell) then
  begin
    Exit;
  end;
  mRow := ViewRow(ARow);
  if mRow < 0 then
  begin
    Exit;
  end;
  mName := FView.Rows[mRow].Name;
  mKind := CellKind(FEditing, FView.Rows[mRow], mCell);
  mChoices := FEditing.Choices(mName);
  if mKind = TAtlasOptionValueKind.YesNo then
  begin
    mChoices := TArray<string>.Create('true', 'false');
  end;
  if TAtlasProjectOptionCellEditor.Edit(FEditing, mKind, mName, FView.Rows[mRow].Cells[mCell].Value, mChoices,
    mResult) then
  begin
    RunAction(ARow, AColumn, TAtlasProjectOptionAction.Edit, mResult);
  end;
end;

procedure TAtlasProjectOptionsGrid.MenuPopup(Sender: TObject);
var
  mAction: TAtlasProjectOptionAction;
  mItem: TMenuItem;
begin
  FMenu.Items.Clear;
  for mAction in MenuActions(FCell.Row, FCell.Column) do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := ActionText(mAction);
    mItem.Tag := Ord(mAction);
    mItem.OnClick := MenuClick;
    FMenu.Items.Add(mItem);
  end;
end;

procedure TAtlasProjectOptionsGrid.MenuClick(Sender: TObject);
var
  mAction: TAtlasProjectOptionAction;
begin
  mAction := TAtlasProjectOptionAction((Sender as TMenuItem).Tag);
  if mAction = TAtlasProjectOptionAction.Edit then
  begin
    EditCell(FCell.Row, FCell.Column);
  end
  else
  begin
    RunAction(FCell.Row, FCell.Column, mAction, '');
  end;
end;

procedure TAtlasProjectOptionsGrid.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  AX, AY: Integer);
var
  mRow, mColumn: Integer;
begin
  if CellAt(FList, AX, AY, mRow, mColumn) then
  begin
    FCell.Row := mRow;
    FCell.Column := mColumn;
  end
  else
  begin
    FCell.Row := cNoSelection;
  end;
end;

procedure TAtlasProjectOptionsGrid.TakeSelectedRow;
begin
  if FList.Selected <> nil then
  begin
    FCell.Row := FList.SelectedRow;
  end;
end;

procedure TAtlasProjectOptionsGrid.ListContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  // Mit der Maus gilt die Zelle unter dem Zeiger; über die Tastatur (MousePos -1, -1) die markierte Zeile.
  if MousePos.X >= 0 then
  begin
    ListMouseDown(Sender, mbRight, [], MousePos.X, MousePos.Y);
  end
  else
  begin
    TakeSelectedRow;
  end;
  Handled := Length(MenuActions(FCell.Row, FCell.Column)) = 0;
end;

procedure TAtlasProjectOptionsGrid.ListDblClick(Sender: TObject);
begin
  EditCell(FCell.Row, FCell.Column);
end;

procedure TAtlasProjectOptionsGrid.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_F2) and (Shift = []) then
  begin
    Key := 0;
    TakeSelectedRow;
    EditCell(FCell.Row, FCell.Column);
  end;
end;

function TAtlasProjectOptionsGrid.CellHint(ARow, AColumn: Integer): string;
var
  mCell: TAtlasProjectOptionCell;
  mCellIndex: Integer;
  mOnlyHere: string;
begin
  Result := '';
  mCellIndex := AColumn - cFixedColumns;
  if (ARow < 0) or (ARow > High(FShown)) or (mCellIndex < 0) or (mCellIndex > High(FShown[ARow].Cells)) then
  begin
    Exit;
  end;
  mCell := FShown[ARow].Cells[mCellIndex];
  Result := TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.HoverCell,
    [FShown[ARow].Name, FView.ColumnCaption(mCellIndex)]);
  if not mCell.Present then
  begin
    Result := Result + sLineBreak + TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.HoverNotSet);
    if mCell.Pending then
    begin
      Result := Result + sLineBreak + TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.PendingNote);
    end;
    Exit;
  end;
  Result := Result + sLineBreak + mCell.Text;
  if mCell.Origin <> '' then
  begin
    Result := Result + sLineBreak + TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.HoverOrigin,
      [mCell.Origin]);
  end;
  mOnlyHere := mCell.OnlyHereText;
  if mOnlyHere <> '' then
  begin
    Result := Result + sLineBreak + TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.HoverOnlyHere,
      [mOnlyHere]);
  end;
  if mCell.Pending then
  begin
    Result := Result + sLineBreak + TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.PendingNote);
  end;
end;

procedure TAtlasProjectOptionsGrid.ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
var
  mRow, mColumn: Integer;
  mHint: string;
begin
  if not CellAt(FList, AX, AY, mRow, mColumn) then
  begin
    mRow := cNoSelection;
    mColumn := cNoSelection;
  end;
  if (mRow = FHover.Row) and (mColumn = FHover.Column) then
  begin
    Exit;
  end;
  FHover.Row := mRow;
  FHover.Column := mColumn;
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

procedure TAtlasProjectOptionsGrid.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem;
  SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mCell: Integer;
  mRow: Integer;
begin
  DefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, False);
  mRow := FList.RowOf(Item);
  mCell := SubItem - cFixedColumns;
  if Item.Selected or (mRow < 0) or (mRow > High(FShown)) then
  begin
    Exit;
  end;
  if (mCell < 0) or (mCell > High(FShown[mRow].Cells)) then
  begin
    Exit;
  end;
  if FShown[mRow].Cells[mCell].Differs then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
  // Ungespeichert (#3875): kursiv in eigener Farbe, auch zusammen mit einer Abweichung.
  if FShown[mRow].Cells[mCell].Pending then
  begin
    Sender.Canvas.Font.Style := Sender.Canvas.Font.Style + [fsItalic];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Info);
  end;
end;

end.
