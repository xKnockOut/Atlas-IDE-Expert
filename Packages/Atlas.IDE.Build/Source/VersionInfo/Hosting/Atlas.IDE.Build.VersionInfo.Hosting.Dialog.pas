/// <summary>Modaler Dialog „Versionsinfo“, reine VCL, im Code gebaut.</summary>
/// <remarks>
/// Modaler Dialog „Versionsinfo“ (#790), reine VCL, im Code gebaut:
/// - Eine Tabelle: eine Zeile je Versionsoption und je Eintrag von VerInfo_Keys, eine Spalte je Basis, Konfiguration
///   und Plattform. Geerbte Werte stehen grau, Zellen, die von der Basis abweichen, fett in der Warnfarbe.
/// - Bearbeiten in der Zelle (Doppelklick, F2, Enter); „Für alle setzen“ schreibt den Wert der Zelle in die Basis und
///   nimmt die Abweichungen der Zeile zurück, „Abweichung entfernen“ macht die Zelle wieder geerbt.
/// - Der Dialog rechnet nichts selbst: Prüfung und Pläne kommen aus TAtlasVersionInfoLogic, geschrieben wird über
///   OnWrite in die Projektoptionen der IDE. Danach zeigt er den Stand nach den Schreibaufträgen.
/// - Eine Zelle wählen zeichnet nur die alte und die neue Zeile neu, Überfahren nur den Hinweis darunter; gefüllt
///   wird die Liste nur nach dem Schreiben (#3883, sonst flackerte die Tabelle bei jedem Klick).</remarks>
unit Atlas.IDE.Build.VersionInfo.Hosting.Dialog;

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

  /// <summary>Übernimmt den Text des Eingabefelds; True schließt das Feld, False lässt es offen.</summary>
  TAtlasVersionEditCommit = reference to function(const AText: string): Boolean;

  /// <summary>Eingabefeld über einer Zelle: Enter und Esc gehören ihm und schließen nicht den Dialog.</summary>
  TAtlasVersionCellEdit = class(TEdit)
  private
    /// <summary>Lässt Esc und Enter beim Eingabefeld ankommen, statt den Dialog zu schließen.</summary>
    procedure CMWantSpecialKey(var AMessage: TMessage); message CM_WANTSPECIALKEY;
  end;

  /// <summary>Bearbeiten in der Zelle: Das Feld liegt über der Zelle, Enter übernimmt über OnCommit, Esc und das
  /// Verlassen des Felds verwerfen.</summary>
  TAtlasVersionCellEditor = class(TComponent)
  private
    FList: TAtlasListView;
    FBox: TAtlasVersionCellEdit;
    FEditing: Boolean;
    FOnCommit: TAtlasVersionEditCommit;
    /// <summary>Enter übernimmt, Esc verwirft die Eingabe.</summary>
    procedure BoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Fokus verlassen: Eingabe ausblenden.</summary>
    procedure BoxExit(Sender: TObject);
    /// <summary>Blendet die Eingabe aus; mit ARefocus bekommt die Liste den Fokus zurück.</summary>
    procedure Hide(ARefocus: Boolean);
  public
    /// <summary>Eingabefeld über der Liste AList; AOnCommit prüft und übernimmt den Text.</summary>
    constructor Create(AOwner: TComponent; AList: TAtlasListView; const AOnCommit: TAtlasVersionEditCommit);
      reintroduce;
    /// <summary>Feld über die Zelle (Zeile der Liste, Spalte der Liste) legen und mit AText füllen; False, wenn es
    /// die Zelle nicht gibt.</summary>
    function Open(ARow, AColumn: Integer; const AText: string): Boolean;
    /// <summary>Feld ohne Übernehmen schließen.</summary>
    procedure Cancel;
    /// <summary>Text des Felds übernehmen wie Enter.</summary>
    procedure Commit;
    /// <summary>Läuft gerade eine Eingabe?</summary>
    property Editing: Boolean read FEditing;
    /// <summary>Eingabefeld in der Zelle.</summary>
    property Box: TAtlasVersionCellEdit read FBox;
  end;

  /// <summary>Zelle mit dem Fokus und die Zelle unter der Maus (Zeile und Spalte der Tabelle); -1 ohne.</summary>
  TAtlasVersionCursor = record
    Row: Integer;
    Column: Integer;
    HoverRow: Integer;
    HoverColumn: Integer;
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
    FEditor: TAtlasVersionCellEditor;
    FCursor: TAtlasVersionCursor;
    /// <summary>Legt die Spalten an: Eintrag und je Ebene eine.</summary>
    procedure FillColumns;
    /// <summary>Füllt die Zeilen aus der Tabelle.</summary>
    procedure FillRows;
    /// <summary>Zeigt die Zahl der Zeilen und der abweichenden Zeilen.</summary>
    procedure ShowSummary;
    /// <summary>Schaltet „Für alle setzen“ und „Abweichung entfernen“ nach der gewählten Zelle frei.</summary>
    procedure UpdateButtons;
    /// <summary>Schreibt AWrites über OnWrite, übernimmt sie in den Stand und meldet AText; ohne Aufträge nur einen
    /// Hinweis.</summary>
    procedure ApplyWrites(const AWrites: TArray<TAtlasVersionWrite>; AText: TAtlasVersionInfoTextId);
    /// <summary>Zelle unter dem Punkt AX, AY in ARow und AColumn; False außerhalb.</summary>
    function CellAt(AX, AY: Integer; out ARow, AColumn: Integer): Boolean;
    /// <summary>Übernimmt den Text der Eingabe in die gewählte Zelle; False bei einem Fehler.</summary>
    function CommitText(const AText: string): Boolean;
    /// <summary>Wählt die Zelle unter der Maus.</summary>
    procedure ListMouseDown(Sender: TObject; AButton: TMouseButton; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Zeigt den Hinweis der Zelle unter der Maus.</summary>
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; AX, AY: Integer);
    /// <summary>Tastatur: F2 und Enter bearbeiten, Pfeiltasten wechseln die Zelle.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Doppelklick bearbeitet die gewählte Zelle.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Zeichnet die Zellen: geerbt grau, abweichend fett in der Warnfarbe, die gewählte in den Farben der
    /// Auswahl.</summary>
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    /// <summary>Setzt den Wert der gewählten Zelle für alle Ebenen.</summary>
    procedure SetForAllClick(Sender: TObject);
    /// <summary>Entfernt die Abweichung der gewählten Zelle.</summary>
    procedure RemoveClick(Sender: TObject);
  public
    /// <summary>Dialog zum Stand ASnapshot des Projekts AProjectName mit der Logik ALogic.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProjectName: string; const ASnapshot: TAtlasVersionSnapshot;
      const ALogic: TAtlasVersionInfoLogic);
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
    /// <summary>Angezeigte Tabelle.</summary>
    property Table: TAtlasVersionTable read FTable;
    /// <summary>Eingabe in der Zelle.</summary>
    property Editor: TAtlasVersionCellEditor read FEditor;
    /// <summary>Liste der Tabelle.</summary>
    property List: TAtlasListView read FList;
    /// <summary>Schreibt Aufträge in die Projektoptionen; False bei einem Fehler.</summary>
    property OnWrite: TAtlasVersionInfoWrite read FOnWrite write FOnWrite;
  end;

implementation

uses
  System.Types,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.ListView.Rows,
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

{ TAtlasVersionCellEditor }

constructor TAtlasVersionCellEditor.Create(AOwner: TComponent; AList: TAtlasListView;
  const AOnCommit: TAtlasVersionEditCommit);
begin
  inherited Create(AOwner);
  FList := AList;
  FOnCommit := AOnCommit;
  FBox := TAtlasVersionCellEdit.Create(Self);
  FBox.Visible := False;
  FBox.Parent := FList;
  FBox.OnKeyDown := BoxKeyDown;
  FBox.OnExit := BoxExit;
end;

function TAtlasVersionCellEditor.Open(ARow, AColumn: Integer; const AText: string): Boolean;
var
  mRect: TRect;
begin
  FList.HandleNeeded;
  mRect := Default(TRect);
  Result := ListView_GetSubItemRect(FList.Handle, ARow, AColumn, LVIR_BOUNDS, @mRect);
  if Result then
  begin
    FBox.BoundsRect := mRect;
    FBox.Text := AText;
    FBox.Visible := True;
    FEditing := True;
    if FList.Showing and FBox.CanFocus then
    begin
      FBox.SetFocus;
      FBox.SelectAll;
    end;
  end;
end;

procedure TAtlasVersionCellEditor.Hide(ARefocus: Boolean);
begin
  if not FEditing then
  begin
    Exit;
  end;
  // Zuerst das Kennzeichen: Das Verstecken löst OnExit aus, das wieder hierher führt.
  FEditing := False;
  FBox.Visible := False;
  if ARefocus and FList.Showing and FList.CanFocus then
  begin
    FList.SetFocus;
  end;
end;

procedure TAtlasVersionCellEditor.Cancel;
begin
  Hide(True);
end;

procedure TAtlasVersionCellEditor.Commit;
begin
  // Bei einer falschen Eingabe bleibt das Feld offen: Die Meldung des Dialogs sagt, was fehlt.
  if FEditing and Assigned(FOnCommit) and FOnCommit(FBox.Text) then
  begin
    Hide(True);
  end;
end;

procedure TAtlasVersionCellEditor.BoxKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    Commit;
  end
  else if Key = VK_ESCAPE then
  begin
    Key := 0;
    Cancel;
  end;
end;

procedure TAtlasVersionCellEditor.BoxExit(Sender: TObject);
begin
  // Das Feld verlassen verwirft die Eingabe (Zelle bleibt, wie sie war); der Fokus gehört dem, der ihn bekam.
  Hide(False);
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
  FCursor.Row := cNoSelection;
  FCursor.Column := cNoSelection;
  FCursor.HoverRow := cNoSelection;
  FCursor.HoverColumn := cNoSelection;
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
  FEditor := TAtlasVersionCellEditor.Create(Self, FList, CommitText);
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
  FTable := FLogic.Table(FSnapshot);
  FillColumns;
  FillRows;
  FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.Hint), TAtlasSignalKind.Info);
  UpdateButtons;
  ActiveControl := FList;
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
      FList.AddColumn(TAtlasVersionInfoStrings.ColumnCaption(FTable.SiteAt(mIndex)), cValueColumnWidth);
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
      mItem.Caption := TAtlasVersionInfoStrings.RowLabel(FTable.Rows[mRow].Name);
      for mColumn := 0 to High(FTable.Columns) do
      begin
        mItem.SubItems.Add(FTable.CellText(mRow, mColumn));
      end;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if (FCursor.Row > High(FTable.Rows)) or (FCursor.Column > High(FTable.Columns)) then
  begin
    FCursor.Row := cNoSelection;
    FCursor.Column := cNoSelection;
  end;
  if (FCursor.Row >= 0) and (FCursor.Row < FList.Items.Count) then
  begin
    FList.Selected := FList.Items[FCursor.Row];
  end;
  FCursor.HoverRow := cNoSelection;
  FCursor.HoverColumn := cNoSelection;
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

function TAtlasVersionInfoDialog.CellHint(ARow, AColumn: Integer): string;
begin
  Result := '';
  if (ARow >= 0) and (ARow <= High(FTable.Rows)) and (AColumn >= 0) and (AColumn <= High(FTable.Rows[ARow].Cells))
  then
  begin
    Result := TAtlasVersionInfoStrings.CellHint(TAtlasVersionInfoStrings.RowLabel(FTable.Rows[ARow].Name),
      TAtlasVersionInfoStrings.ColumnCaption(FTable.SiteAt(AColumn)), FTable.Rows[ARow].Cells[AColumn]);
  end;
end;

procedure TAtlasVersionInfoDialog.SelectCell(ARow, AColumn: Integer);
var
  mOldRow: Integer;
begin
  if (ARow < 0) or (ARow > High(FTable.Rows)) or (AColumn < 0) or (AColumn > High(FTable.Columns)) then
  begin
    Exit;
  end;
  FEditor.Cancel;
  mOldRow := FCursor.Row;
  FCursor.Row := ARow;
  FCursor.Column := AColumn;
  if ARow < FList.Items.Count then
  begin
    FList.Selected := FList.Items[ARow];
    FList.ItemFocused := FList.Items[ARow];
  end;
  // Gewählt ist eine Zelle: Wechselt nur die Spalte, zeichnet die Liste selbst nichts neu.
  TAtlasListRows.InvalidateRowIn(FList, mOldRow);
  TAtlasListRows.InvalidateRowIn(FList, ARow);
  UpdateButtons;
end;

function TAtlasVersionInfoDialog.CanSetForAll: Boolean;
begin
  Result := Assigned(FOnWrite) and (FCursor.Row >= 0) and (FCursor.Column >= 0) and
    FTable.Rows[FCursor.Row].Cells[FCursor.Column].Present;
end;

function TAtlasVersionInfoDialog.CanRemove: Boolean;
begin
  Result := Assigned(FOnWrite) and (FCursor.Row >= 0) and (FCursor.Column >= 0) and
    FTable.Rows[FCursor.Row].Cells[FCursor.Column].Own and
    (Length(FLogic.PlanRemove(FSnapshot, FTable.SiteAt(FCursor.Column), FTable.RowRefAt(FCursor.Row))) > 0);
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
  if (FCursor.Row < 0) or (FCursor.Column < 0) then
  begin
    Exit;
  end;
  mValue := AValue;
  mRef := FTable.RowRefAt(FCursor.Row);
  Result := FLogic.Check(mRef, mValue);
  case Result of
    TAtlasVersionProblem.NotNumber:
      FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.ProblemNumber), TAtlasSignalKind.Error);
    TAtlasVersionProblem.NotFlag:
      FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.ProblemFlag), TAtlasSignalKind.Error);
  else
    ApplyWrites(FLogic.PlanEdit(FSnapshot, FTable.SiteAt(FCursor.Column), mRef, mValue),
      TAtlasVersionInfoTextId.Applied);
  end;
end;

function TAtlasVersionInfoDialog.CommitText(const AText: string): Boolean;
begin
  Result := EditCell(AText) = TAtlasVersionProblem.None;
end;

procedure TAtlasVersionInfoDialog.SetForAllCell;
begin
  if CanSetForAll then
  begin
    ApplyWrites(FLogic.PlanSetForAll(FSnapshot, FTable.RowRefAt(FCursor.Row),
      FTable.Rows[FCursor.Row].Cells[FCursor.Column].Value), TAtlasVersionInfoTextId.Applied);
  end;
end;

procedure TAtlasVersionInfoDialog.RemoveDeviation;
begin
  if (FCursor.Row < 0) or (FCursor.Column < 0) then
  begin
    Exit;
  end;
  if CanRemove then
  begin
    ApplyWrites(FLogic.PlanRemove(FSnapshot, FTable.SiteAt(FCursor.Column), FTable.RowRefAt(FCursor.Row)),
      TAtlasVersionInfoTextId.Removed);
  end
  else
  begin
    FNote.ShowNote(TAtlasVersionInfoStrings.Text(TAtlasVersionInfoTextId.NothingToRemove), TAtlasSignalKind.Info);
  end;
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
begin
  if (FCursor.Row >= 0) and (FCursor.Column >= 0) and Assigned(FOnWrite) then
  begin
    FEditor.Open(FCursor.Row, FCursor.Column + cFixedColumns, FTable.CellText(FCursor.Row, FCursor.Column));
  end;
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
  if (mRow <> FCursor.HoverRow) or (mColumn <> FCursor.HoverColumn) then
  begin
    FCursor.HoverRow := mRow;
    FCursor.HoverColumn := mColumn;
    // Der Hinweis steht in der Zeile unter der Tabelle; ohne Zelle wieder die Zusammenfassung.
    mHint := CellHint(mRow, mColumn);
    if mHint = '' then
    begin
      ShowSummary;
    end
    else
    begin
      FNote.ShowNote(mHint.Replace(sLineBreak, '  ·  '), TAtlasSignalKind.Info);
    end;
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
        SelectCell(FCursor.Row, FCursor.Column - 1);
      end;
    VK_RIGHT:
      begin
        Key := 0;
        SelectCell(FCursor.Row, FCursor.Column + 1);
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
        if FCursor.Column < 0 then
        begin
          SelectCell(0, 0);
        end
        else
        begin
          SelectCell(FCursor.Row + mStep, FCursor.Column);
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
  mActive := (mRow = FCursor.Row) and (mColumn = FCursor.Column);
  // Gewählt ist nur die Zelle, nicht die ganze Zeile; geerbte und nicht gesetzte Werte grau.
  TAtlasUiTheme.RowColors(Sender.Canvas, FList, mActive, not mCell.Own);
  if mCell.Differs and not mActive then
  begin
    Sender.Canvas.Font.Style := [fsBold];
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
end;

end.
