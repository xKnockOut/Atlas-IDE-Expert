unit Atlas.IDE.Build.ProjectOptions.Hosting.Dialog;

// Modaler Dialog „Projektoptionen“ (#525), reine VCL, im Code gebaut:
// - Oben das Projekt, optional ein zweites zum Vergleichen (Projekte der Gruppe), „nur Abweichungen“, die Spalte
//   „Basis“ und ein Suchfeld.
// - Eine Tabelle: eine Zeile je Option (Gruppe, Name), eine Spalte je Konfiguration und Plattform; abweichende Zellen
//   stehen fett in der Warnfarbe. Über einer Zelle erscheinen Wert und Herkunft (Hover und Hinweiszeile).
// - Bearbeiten (#3875) mit Sitzung: Doppelklick oder F2 öffnet den Eingabedialog der Zelle, das Kontextmenü bietet
//   die Aktionen des Kerns (TAtlasProjectOptionActions). Geschrieben wird über den Schreibvertrag in die IDE;
//   ungespeicherte Zellen stehen kursiv, „Speichern“ speichert die Projekte, „Verwerfen“ stellt die Originalwerte
//   wieder her. Ohne Sitzung oder ohne Schreibvertrag bleibt das Fenster nur lesend.
// Die Tabelle holt der Server (atlas.server.projectOptions); beim Wechsel des Projekts oder der Basisspalte ruft der
// Dialog OnLoad, die Antwort kommt über ShowView.

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Hosting.Edit,
  Atlas.IDE.Build.ProjectOptions.Hosting.Actions,
  // TAtlasOptionValueKind steht im interface (CellKind): Unit hier, nicht im implementation-Teil (E2003).
  Atlas.IDE.Build.ProjectOptions.Hosting.Values,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Tabelle für diese Projekte neu holen; die Antwort kommt über ShowView.</summary>
  TAtlasProjectOptionsLoad = reference to procedure(const AProjects: TArray<string>; AWithBase: Boolean);

  TAtlasProjectOptionsDialog = class(TAtlasDialog)
  private
    FProjects: TArray<string>;
    /// <summary>Letzte Antwort des Servers; FView ist sie mit den Werten der Sitzung überlagert.</summary>
    FServerView: TAtlasProjectOptionsView;
    FView: TAtlasProjectOptionsView;
    /// <summary>Bearbeitungssitzung des Service; nil = nur lesen. Gehört nicht dem Dialog.</summary>
    FSession: TAtlasProjectOptionsSession;
    FShown: TAtlasProjectOptionRows;
    FOnLoad: TAtlasProjectOptionsLoad;
    FProjectBox: TComboBox;
    FCompareBox: TComboBox;
    FOnlyDifferences: TCheckBox;
    FWithBase: TCheckBox;
    FSearch: TEdit;
    FList: TAtlasListView;
    FNote: TAtlasNoteLabel;
    FHoverRow: Integer;
    FHoverColumn: Integer;
    /// <summary>Zuletzt angeklickte Zelle (Zeile der Anzeige, Spalte der Tabelle) für F2, Doppelklick und Menü.
    /// </summary>
    FCellRow: Integer;
    FCellColumn: Integer;
    FMenu: TPopupMenu;
    FSaveButton: TButton;
    FDiscardButton: TButton;
    procedure BuildTop(ARow: TWinControl);
    procedure BuildFilter(ARow: TWinControl);
    function NewLabel(AParent: TWinControl; const ACaption: string; ALeft: Integer): TLabel;
    function NewBox(AParent: TWinControl; ALeft, AWidth: Integer): TComboBox;
    procedure FillBoxes;
    procedure FillColumns;
    procedure FillRows;
    procedure ShowSummary;
    procedure Reload;
    procedure SelectionChanged(Sender: TObject);
    procedure FilterChanged(Sender: TObject);
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    function CellAt(AX, AY: Integer; out ARow, AColumn: Integer): Boolean;
    /// <summary>Zeile in FView zur Zeile der Anzeige; -1 ohne.</summary>
    function ViewRow(ARow: Integer): Integer;
    /// <summary>Zelle der Anzeige gültig? ACell ist dann der Index in den Zellen der Zeile.</summary>
    function ValidCell(ARow, AColumn: Integer; out ACell: Integer): Boolean;
    /// <summary>Werteart einer Zelle (Zeile und Zelle in FView); Pfadlisten gelten als Liste.</summary>
    function CellKind(AViewRow, ACell: Integer): TAtlasOptionValueKind;
    procedure RefreshView;
    procedure UpdateButtons;
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; AX, AY: Integer);
    procedure ListDblClick(Sender: TObject);
    procedure ListContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure MenuPopup(Sender: TObject);
    procedure MenuClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure DiscardClick(Sender: TObject);
    function ActionText(AAction: TAtlasProjectOptionAction): string;
  public
    /// <summary>ASession nil: nur lesen.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProjects: TArray<string>;
      const AView: TAtlasProjectOptionsView; ASession: TAtlasProjectOptionsSession = nil);
    /// <summary>Antwort des Servers zur letzten Auswahl zeigen.</summary>
    procedure ShowView(const AView: TAtlasProjectOptionsView);
    /// <summary>Fehler beim Holen; die alte Tabelle bleibt stehen.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Projekt AProjectIndex (Reihenfolge der Projekte des Dialogs) zum Vergleichen wählen wie im Feld
    /// „Vergleichen mit“; holt die Tabelle neu.</summary>
    procedure SelectCompare(AProjectIndex: Integer);
    /// <summary>Filter setzen wie durch Eingabe im Dialog: nur Abweichungen und Suchtext.</summary>
    procedure SetFilter(AOnlyDifferences: Boolean; const AQuery: string);
    /// <summary>Gewählte Projekte: das erste, dazu das zum Vergleichen, wenn es ein anderes ist.</summary>
    function SelectedProjects: TArray<string>;
    /// <summary>Text von Wert und Herkunft der Zelle (Zeile der Anzeige, Spalte der Tabelle).</summary>
    function CellHint(ARow, AColumn: Integer): string;
    /// <summary>Zelle im Eingabedialog bearbeiten (F2, Doppelklick); ohne Sitzung oder Ebene nichts.</summary>
    procedure EditCell(ARow, AColumn: Integer);
    /// <summary>Angebotene Aktionen der Zelle (Kontextmenü); leer ohne Sitzung.</summary>
    function MenuActions(ARow, AColumn: Integer): TArray<TAtlasProjectOptionAction>;
    /// <summary>Aktion ausführen; AValue nur für Bearbeiten (wird normalisiert). Danach zeigt die Tabelle die Werte
    /// aus der IDE.</summary>
    procedure RunAction(ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction; const AValue: string);
    /// <summary>Speichern bzw. Verwerfen wie mit den Knöpfen.</summary>
    procedure SavePending;
    procedure DiscardPending;
    /// <summary>Sitzung zurücknehmen (Modul meldet sich ab); danach nur lesen.</summary>
    procedure DetachSession;
    property SaveButton: TButton read FSaveButton;
    property DiscardButton: TButton read FDiscardButton;
    property View: TAtlasProjectOptionsView read FView;
    property Shown: TAtlasProjectOptionRows read FShown;
    property OnLoad: TAtlasProjectOptionsLoad read FOnLoad write FOnLoad;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Build.ProjectOptions.Hosting.CellEditor,
  System.UITypes,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 960;
  cTopHeight = 26;
  cListHeight = 420;
  cNoteHeight = 20;
  cGap = 8;
  cBoxWidth = 260;
  cSearchWidth = 200;
  /// <summary>Rand rechts neben dem Text eines Kontrollkästchens (Kästchen und Abstand), logische Pixel.</summary>
  cCheckBoxPadding = 32;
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

{ TAtlasProjectOptionsDialog }

constructor TAtlasProjectOptionsDialog.CreateDialog(AOwner: TComponent; const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView; ASession: TAtlasProjectOptionsSession);
var
  mTop, mFilter, mList: TPanel;
  mButtons: TAtlasButtonRow;
begin
  FProjects := Copy(AProjects);
  FSession := ASession;
  FServerView := AView;
  FView := AView;
  if FSession <> nil then
  begin
    FView := FSession.Overlay(AView);
  end;
  FHoverRow := cNoSelection;
  FHoverColumn := cNoSelection;
  FCellRow := cNoSelection;
  FCellColumn := cFixedColumns;
  inherited CreateDialog(AOwner, TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.Title,
    [TAtlasProjectOptionsView.ProjectName(FProjects[0])]), cDialogWidth);
  mTop := AddRow(cTopHeight);
  BuildTop(mTop);
  mFilter := AddRow(cTopHeight);
  BuildFilter(mFilter);
  mList := AddRow(cListHeight);
  FList := TAtlasListView.Create(Self);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Align := alClient;
  FList.Parent := mList;
  FList.OnMouseMove := ListMouseMove;
  FList.OnCustomDrawSubItem := ListCustomDrawSubItem;
  FList.OnMouseDown := ListMouseDown;
  FList.OnDblClick := ListDblClick;
  FList.OnContextPopup := ListContextPopup;
  FList.OnKeyDown := ListKeyDown;
  FMenu := TPopupMenu.Create(Self);
  FMenu.AutoPopup := True;
  FMenu.OnPopup := MenuPopup;
  FList.PopupMenu := FMenu;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  mButtons := AddButtonRow;
  FSaveButton := mButtons.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Save));
  FSaveButton.OnClick := SaveClick;
  FDiscardButton := mButtons.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Discard));
  FDiscardButton.OnClick := DiscardClick;
  // Schließen fragt nicht: Ungespeicherte Änderungen bleiben in der IDE (Projekt geändert).
  mButtons.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Close), TAtlasButtonKind.Cancel);
  UpdateButtons;
  FitHeight;
  // Größer ziehen: Die Tabelle nimmt die Höhe auf.
  AllowResize(mList);
  FillBoxes;
  FillColumns;
  FillRows;
  ActiveControl := FList;
end;

function TAtlasProjectOptionsDialog.NewLabel(AParent: TWinControl; const ACaption: string; ALeft: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := AParent;
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
  Result.Left := ALeft;
  Result.Top := ScaleValue(cRowLabelTop);
end;

function TAtlasProjectOptionsDialog.NewBox(AParent: TWinControl; ALeft, AWidth: Integer): TComboBox;
begin
  Result := TComboBox.Create(Self);
  Result.Parent := AParent;
  Result.Style := csDropDownList;
  Result.Left := ALeft;
  Result.Top := 0;
  Result.Width := ScaleValue(AWidth);
  Result.OnChange := SelectionChanged;
end;

procedure TAtlasProjectOptionsDialog.BuildTop(ARow: TWinControl);
var
  mLabel: TLabel;
begin
  mLabel := NewLabel(ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ProjectLabel), 0);
  FProjectBox := NewBox(ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), cBoxWidth);
  mLabel := NewLabel(ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.CompareWith),
    FProjectBox.Left + FProjectBox.Width + ScaleValue(cGap * 2));
  FCompareBox := NewBox(ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), cBoxWidth);
end;

procedure TAtlasProjectOptionsDialog.BuildFilter(ARow: TWinControl);
var
  mLabel: TLabel;
begin
  FOnlyDifferences := TCheckBox.Create(Self);
  FOnlyDifferences.Parent := ARow;
  FOnlyDifferences.Caption := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.OnlyDifferences);
  FOnlyDifferences.Left := 0;
  FOnlyDifferences.Width := TextWidth(Font, FOnlyDifferences.Caption) + ScaleValue(cCheckBoxPadding);
  FOnlyDifferences.OnClick := FilterChanged;
  FWithBase := TCheckBox.Create(Self);
  FWithBase.Parent := ARow;
  FWithBase.Caption := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.WithBase);
  FWithBase.Left := FOnlyDifferences.Left + FOnlyDifferences.Width + ScaleValue(cGap);
  FWithBase.Width := TextWidth(Font, FWithBase.Caption) + ScaleValue(cCheckBoxPadding);
  FWithBase.OnClick := SelectionChanged;
  mLabel := NewLabel(ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.SearchLabel),
    FWithBase.Left + FWithBase.Width + ScaleValue(cGap * 2));
  FSearch := TEdit.Create(Self);
  FSearch.Parent := ARow;
  FSearch.Left := mLabel.Left + mLabel.Width + ScaleValue(cGap);
  FSearch.Width := ScaleValue(cSearchWidth);
  FSearch.OnChange := FilterChanged;
end;

procedure TAtlasProjectOptionsDialog.FillBoxes;
var
  mNames: TArray<string>;
  mProject: string;
begin
  mNames := nil;
  for mProject in FProjects do
  begin
    mNames := mNames + [TAtlasProjectOptionsView.ProjectName(mProject)];
  end;
  FProjectBox.Items.AddStrings(mNames);
  FProjectBox.ItemIndex := 0;
  FCompareBox.Items.Add(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.CompareNone));
  FCompareBox.Items.AddStrings(mNames);
  FCompareBox.ItemIndex := 0;
  // Ein einziges Projekt hat nichts zum Vergleichen.
  FCompareBox.Enabled := Length(FProjects) > 1;
  FProjectBox.Enabled := Length(FProjects) > 1;
end;

function TAtlasProjectOptionsDialog.SelectedProjects: TArray<string>;
begin
  Result := nil;
  if FProjectBox.ItemIndex >= 0 then
  begin
    Result := [FProjects[FProjectBox.ItemIndex]];
  end;
  // Eintrag 0 des zweiten Felds ist „keines“; der Rest folgt den Projekten.
  if (FCompareBox.ItemIndex > 0) and (FCompareBox.ItemIndex - 1 <> FProjectBox.ItemIndex) then
  begin
    Result := Result + [FProjects[FCompareBox.ItemIndex - 1]];
  end;
end;

procedure TAtlasProjectOptionsDialog.FillColumns;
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

procedure TAtlasProjectOptionsDialog.FillRows;
var
  mIndex: Integer;
  mItem: TListItem;
  mCell: TAtlasProjectOptionCell;
begin
  FShown := FView.Select(FOnlyDifferences.Checked, FSearch.Text);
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
  end;
  FHoverRow := cNoSelection;
  FHoverColumn := cNoSelection;
  ShowSummary;
end;

procedure TAtlasProjectOptionsDialog.ShowSummary;
begin
  FNote.ShowNote(TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.Summary,
    [Length(FShown), Length(FView.Rows), Length(FView.Deviations)]), TAtlasSignalKind.Info);
end;

procedure TAtlasProjectOptionsDialog.ShowView(const AView: TAtlasProjectOptionsView);
begin
  FServerView := AView;
  FillColumns;
  RefreshView;
end;

procedure TAtlasProjectOptionsDialog.RefreshView;
begin
  // Der Server liefert bis zum Speichern den Plattenstand; die Sitzung legt die Werte aus der IDE darüber.
  FView := FServerView;
  if FSession <> nil then
  begin
    FView := FSession.Overlay(FServerView);
  end;
  FillRows;
  UpdateButtons;
end;

procedure TAtlasProjectOptionsDialog.UpdateButtons;
var
  mPending: Boolean;
begin
  mPending := (FSession <> nil) and FSession.HasPending;
  FSaveButton.Enabled := mPending;
  FDiscardButton.Enabled := mPending;
end;

procedure TAtlasProjectOptionsDialog.DetachSession;
begin
  FSession := nil;
  RefreshView;
end;

function TAtlasProjectOptionsDialog.ViewRow(ARow: Integer): Integer;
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

function TAtlasProjectOptionsDialog.ValidCell(ARow, AColumn: Integer; out ACell: Integer): Boolean;
begin
  ACell := AColumn - cFixedColumns;
  Result := (ARow >= 0) and (ARow <= High(FShown)) and (ACell >= 0) and (ACell <= High(FView.Columns));
end;

function TAtlasProjectOptionsDialog.MenuActions(ARow, AColumn: Integer): TArray<TAtlasProjectOptionAction>;
var
  mCell: Integer;
begin
  Result := nil;
  // Ohne Sitzung bietet der Kern „Bearbeiten“ an; das Fenster ist dann aber nur lesend.
  if (FSession = nil) or not ValidCell(ARow, AColumn, mCell) or (ViewRow(ARow) < 0) then
  begin
    Exit;
  end;
  Result := TAtlasProjectOptionActions.Available(FView, ViewRow(ARow), mCell, FSession);
end;

function TAtlasProjectOptionsDialog.CellKind(AViewRow, ACell: Integer): TAtlasOptionValueKind;
begin
  Result := TAtlasProjectOptionValues.KindOf(FView.Rows[AViewRow].Name, FView.Rows[AViewRow].IsList,
    FView.Rows[AViewRow].Cells[ACell].Value);
  // Pfadlisten (Suchpfade) bekommen die Listeneingabe: ein Eintrag je Zeile.
  if (Result = TAtlasOptionValueKind.Path) and FView.Rows[AViewRow].IsList then
  begin
    Result := TAtlasOptionValueKind.List;
  end;
end;

procedure TAtlasProjectOptionsDialog.RunAction(ARow, AColumn: Integer; AAction: TAtlasProjectOptionAction;
  const AValue: string);
var
  mCell, mRow: Integer;
  mValue: string;
  mSite: TAtlasProjectOptionSite;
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
  mSite := TAtlasProjectOptionsSession.SiteOf(mColumn);
  if not FSession.HasSite(mSite) then
  begin
    FNote.ShowNote(TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.MissingSite,
      [mColumn.Caption, TAtlasProjectOptionsView.ProjectName(mColumn.Project)]), TAtlasSignalKind.Error);
    Exit;
  end;
  mValue := AValue;
  if AAction = TAtlasProjectOptionAction.Edit then
  begin
    mValue := TAtlasProjectOptionValues.Normalize(CellKind(mRow, mCell), AValue, FView.Rows[mRow].Name);
  end;
  if not TAtlasProjectOptionActions.Apply(FSession, FView, mRow, mCell, AAction, mValue) then
  begin
    RefreshView;
    FNote.ShowNote(TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.WriteFailed, [FView.Rows[mRow].Name]),
      TAtlasSignalKind.Error);
    Exit;
  end;
  RefreshView;
end;

procedure TAtlasProjectOptionsDialog.EditCell(ARow, AColumn: Integer);
var
  mCell, mRow: Integer;
  mAction: TAtlasProjectOptionAction;
  mOffered: Boolean;
  mKind: TAtlasOptionValueKind;
  mChoices: TArray<string>;
  mName, mResult: string;
begin
  mOffered := False;
  for mAction in MenuActions(ARow, AColumn) do
  begin
    if mAction = TAtlasProjectOptionAction.Edit then
    begin
      mOffered := True;
    end;
  end;
  if not mOffered or not ValidCell(ARow, AColumn, mCell) then
  begin
    Exit;
  end;
  mRow := ViewRow(ARow);
  if mRow < 0 then
  begin
    Exit;
  end;
  mName := FView.Rows[mRow].Name;
  mKind := CellKind(mRow, mCell);
  mChoices := TAtlasProjectOptionValues.Choices(mName);
  if mKind = TAtlasOptionValueKind.YesNo then
  begin
    mChoices := TArray<string>.Create('true', 'false');
  end;
  if TAtlasProjectOptionCellEditor.Edit(mKind, mName, FView.Rows[mRow].Cells[mCell].Value, mChoices, mResult) then
  begin
    RunAction(ARow, AColumn, TAtlasProjectOptionAction.Edit, mResult);
  end;
end;

procedure TAtlasProjectOptionsDialog.SavePending;
var
  mSaved: Boolean;
begin
  if (FSession = nil) or not FSession.HasPending then
  begin
    Exit;
  end;
  mSaved := FSession.Save;
  RefreshView;
  // Gespeichert liegt der neue Stand auf der Platte: Die Tabelle vom Server neu holen.
  Reload;
  if not mSaved then
  begin
    FNote.ShowNote(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.SaveFailed), TAtlasSignalKind.Error);
  end;
end;

procedure TAtlasProjectOptionsDialog.DiscardPending;
begin
  if (FSession = nil) or not FSession.HasPending then
  begin
    Exit;
  end;
  if not FSession.Discard then
  begin
    RefreshView;
    FNote.ShowNote(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.DiscardFailed),
      TAtlasSignalKind.Error);
    Exit;
  end;
  RefreshView;
end;

procedure TAtlasProjectOptionsDialog.SaveClick(Sender: TObject);
begin
  SavePending;
end;

procedure TAtlasProjectOptionsDialog.DiscardClick(Sender: TObject);
begin
  DiscardPending;
end;

function TAtlasProjectOptionsDialog.ActionText(AAction: TAtlasProjectOptionAction): string;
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

procedure TAtlasProjectOptionsDialog.MenuPopup(Sender: TObject);
var
  mAction: TAtlasProjectOptionAction;
  mItem: TMenuItem;
begin
  FMenu.Items.Clear;
  for mAction in MenuActions(FCellRow, FCellColumn) do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := ActionText(mAction);
    mItem.Tag := Ord(mAction);
    mItem.OnClick := MenuClick;
    FMenu.Items.Add(mItem);
  end;
end;

procedure TAtlasProjectOptionsDialog.MenuClick(Sender: TObject);
var
  mAction: TAtlasProjectOptionAction;
begin
  mAction := TAtlasProjectOptionAction((Sender as TMenuItem).Tag);
  if mAction = TAtlasProjectOptionAction.Edit then
  begin
    EditCell(FCellRow, FCellColumn);
  end
  else
  begin
    RunAction(FCellRow, FCellColumn, mAction, '');
  end;
end;

procedure TAtlasProjectOptionsDialog.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  AX, AY: Integer);
var
  mRow, mColumn: Integer;
begin
  if CellAt(AX, AY, mRow, mColumn) then
  begin
    FCellRow := mRow;
    FCellColumn := mColumn;
  end;
end;

procedure TAtlasProjectOptionsDialog.ListContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  mRow, mColumn: Integer;
begin
  // Mit der Maus gilt die Zelle unter dem Zeiger; über die Tastatur (MousePos -1, -1) die zuletzt gewählte.
  if (MousePos.X >= 0) and CellAt(MousePos.X, MousePos.Y, mRow, mColumn) then
  begin
    FCellRow := mRow;
    FCellColumn := mColumn;
  end;
  Handled := Length(MenuActions(FCellRow, FCellColumn)) = 0;
end;

procedure TAtlasProjectOptionsDialog.ListDblClick(Sender: TObject);
begin
  EditCell(FCellRow, FCellColumn);
end;

procedure TAtlasProjectOptionsDialog.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_F2) and (Shift = []) then
  begin
    Key := 0;
    // Mit der Tastatur gilt die markierte Zeile und die zuletzt angeklickte Spalte.
    if FList.Selected <> nil then
    begin
      FCellRow := FList.Selected.Index;
    end;
    EditCell(FCellRow, FCellColumn);
  end;
end;

procedure TAtlasProjectOptionsDialog.SelectCompare(AProjectIndex: Integer);
begin
  // Eintrag 0 des Felds ist „keines“; die Projekte folgen.
  FCompareBox.ItemIndex := AProjectIndex + 1;
  Reload;
end;

procedure TAtlasProjectOptionsDialog.SetFilter(AOnlyDifferences: Boolean; const AQuery: string);
begin
  FOnlyDifferences.Checked := AOnlyDifferences;
  FSearch.Text := AQuery;
  FillRows;
end;

procedure TAtlasProjectOptionsDialog.ShowError(const AText: string);
begin
  FNote.ShowNote(AText, TAtlasSignalKind.Error);
end;

procedure TAtlasProjectOptionsDialog.Reload;
begin
  FNote.ShowNote(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Reading), TAtlasSignalKind.Info);
  if Assigned(FOnLoad) then
  begin
    FOnLoad(SelectedProjects, FWithBase.Checked);
  end;
end;

procedure TAtlasProjectOptionsDialog.SelectionChanged(Sender: TObject);
begin
  Reload;
end;

procedure TAtlasProjectOptionsDialog.FilterChanged(Sender: TObject);
begin
  FillRows;
end;

function TAtlasProjectOptionsDialog.CellHint(ARow, AColumn: Integer): string;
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

function TAtlasProjectOptionsDialog.CellAt(AX, AY: Integer; out ARow, AColumn: Integer): Boolean;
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
    AColumn := mInfo.iSubItem;
  end;
end;

procedure TAtlasProjectOptionsDialog.ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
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

procedure TAtlasProjectOptionsDialog.ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem;
  SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mCell: Integer;
  mRow: Integer;
begin
  DefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, Item.Selected, False);
  mRow := Item.Index;
  mCell := SubItem - cFixedColumns;
  if (mRow <= High(FShown)) and (mCell >= 0) and (mCell <= High(FShown[mRow].Cells)) and
    FShown[mRow].Cells[mCell].Differs and not Item.Selected then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
  // Ungespeichert (#3875): kursiv in eigener Farbe, auch zusammen mit einer Abweichung.
  if (mRow <= High(FShown)) and (mCell >= 0) and (mCell <= High(FShown[mRow].Cells)) and
    FShown[mRow].Cells[mCell].Pending and not Item.Selected then
  begin
    Sender.Canvas.Font.Style := Sender.Canvas.Font.Style + [fsItalic];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Info);
  end;
end;

end.
