/// <summary>Eigene Kacheln im Optionsdialog: Schalter, Liste mit Häkchen und die Knöpfe darunter.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807), Teil des Abschnitts „Willkommensseite“.
///   [x] Eigene Kacheln auf der Willkommensseite zeigen
///   Hinweis
///   Anzeigen | Titel | Art | Quelle | Aktualisierung | Gespeichert bei
///   [Neu ▾] [Bearbeiten …] [Kopieren] [Entfernen] [Hoch] [Runter]
///   Was „Neu ▾“ anbietet, sonst was die Liste gerade einschränkt
/// - Stand und Regeln liegen in IAtlasOwnTileTable; hier nur Anzeige und Klicks.
/// - Doppelklick und F2 ändern die gewählte Kachel, Entf entfernt sie. Eine neue steht erst nach „OK“ im Dialog in
///   der Liste.
/// - Die Knöpfe stehen direkt in der Zeile der Seite: Ein Panel zeichnet dort im IDE-Thema einen eigenen
///   Hintergrund. Reicht die Breite nicht, brechen sie um (ArrangeButtons) und die Zeile wächst.
/// - Die .atlas und den Dialog reicht der Anbieter als OnReadTeam und OnEdit herein.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.SettingsSection.OwnTiles;

{$SCOPEDENUMS ON}

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Contract.SettingsPage,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Controls.ListView;

type
  /// <summary>Knopf unter der Liste, in ihrer Reihenfolge.</summary>
  TAtlasOwnTileButton = (New, Edit, Copy, Remove, Up, Down);
  /// <summary>Die Knöpfe unter der Liste.</summary>
  TAtlasOwnTileButtons = array[TAtlasOwnTileButton] of TButton;

  /// <summary>Zeilen der eigenen Kacheln im Abschnitt; die Methoden wie in IAtlasSettingsSection.</summary>
  TAtlasWelcomeSettingsOwnTiles = class
  public const
    /// <summary>Schalter: eigene Kacheln überhaupt zeigen.</summary>
    cEnabledKey = 'welcomePage.widgets.enabled';
    /// <summary>Persönliche Kacheln.</summary>
    cItemsKey = 'welcomePage.widgets.items';
    /// <summary>Ausgeblendete Kacheln der .atlas.</summary>
    cHiddenKey = 'welcomePage.widgets.hidden';
  private
    FTable: IAtlasOwnTileTable;
    FHost: IAtlasSettingsSectionHost;
    FList: TAtlasListView;
    FButtonRow: TWinControl;
    FButtons: TAtlasOwnTileButtons;
    FMenu: TPopupMenu;
    FNote: TLabel;
    /// <summary>Beim Füllen meldet die Liste weder Auswahl noch Häkchen.</summary>
    FFilling: Boolean;
    /// <summary>Ist in der Liste eine Zeile gewählt? Ein Klick ins Leere hebt die Auswahl auf.</summary>
    FPicked: Boolean;
    FOnReadTeam: TFunc<string>;
    FOnEdit: TAtlasOwnTileEdit;
    /// <summary>Liste mit Häkchen und Spalten in ARow.</summary>
    procedure BuildList(AOwner: TComponent; ARow: TWinControl);
    /// <summary>Knöpfe in FButtonRow und das Menü von „Neu ▾“.</summary>
    procedure BuildButtons(AOwner: TComponent);
    /// <summary>Knöpfe nebeneinander, ohne Platz in der nächsten Reihe; die Zeile bekommt die Höhe dazu. Läuft bei
    /// jeder neuen Breite der Zeile.</summary>
    procedure ArrangeButtons(Sender: TObject);
    /// <summary>Zeilen aus FTable zeigen, sobald die Liste ein Fenster haben darf; Knöpfe und Hinweis dazu.
    /// </summary>
    procedure ShowRows;
    /// <summary>Knöpfe und Hinweis nach Auswahl und Tabelle.</summary>
    procedure UpdateState;
    /// <summary>FTable hat sich geändert: Liste neu und der Seite melden.</summary>
    procedure TableChanged;
    /// <summary>Klick auf einen Knopf; Tag ist sein TAtlasOwnTileButton.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Art im Menü von „Neu ▾“ gewählt; Tag ist die Art.</summary>
    procedure MenuClick(Sender: TObject);
    /// <summary>„Bearbeiten …“, Doppelklick und F2: gewählte persönliche Kachel im Dialog ändern.</summary>
    procedure EditClick(Sender: TObject);
    /// <summary>F2 ändert, Entf entfernt.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Andere Zeile gewählt.</summary>
    procedure ListSelect(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Häkchen umgeschaltet.</summary>
    procedure ListChecked(Sender: TObject; AItem: TListItem);
  public
    /// <summary>Zeigt ATable, das keine andere Optionsseite benutzt; Zeilen legt Build an.</summary>
    constructor Create(const ATable: IAtlasOwnTileTable);
    destructor Destroy; override;
    /// <summary>Zeilen über AHost; AOwner besitzt Liste, Knöpfe und Menü.</summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost; AOwner: TComponent);
    /// <summary>Liest persönliche und ausgeblendete Kacheln aus AValues, dazu die der .atlas.</summary>
    procedure Load(const AValues: IAtlasSettingsValues);
    /// <summary>Schreibt persönliche und ausgeblendete Kacheln nach AValues.</summary>
    procedure Save(const AValues: IAtlasSettingsValues);
    /// <summary>Die Seite hat ein Fenster: Liste füllen.</summary>
    procedure WindowReady;
    /// <summary>Löst die Verweise auf die Steuerelemente; freigeben tut sie der Abschnitt.</summary>
    procedure Close;
    /// <summary>Neue Kachel der Art AKind im Dialog anlegen; nach „OK“ steht sie gewählt in der Liste.</summary>
    procedure NewTile(AKind: TAtlasOwnTileKind);
    /// <summary>Ist die Kachel mit der Kennung AId auf der Seite eingeblendet? True auch für unbekannte.</summary>
    function IsTileOn(const AId: string): Boolean;
    /// <summary>Kachel AId ein- oder ausblenden, z. B. beim Wechsel des Layouts; die Liste zeigt es gleich.</summary>
    procedure SwitchTile(const AId: string; AOn: Boolean);
    /// <summary>Liste der Kacheln; nil vor Build und nach Close.</summary>
    property List: TAtlasListView read FList;
    /// <summary>Knöpfe unter der Liste.</summary>
    property Buttons: TAtlasOwnTileButtons read FButtons;
    /// <summary>Hinweis unter den Knöpfen.</summary>
    property NoteLabel: TLabel read FNote;
    /// <summary>Kacheln der .atlas als JSON-Text; ohne Haken keine.</summary>
    property OnReadTeam: TFunc<string> read FOnReadTeam write FOnReadTeam;
    /// <summary>Dialog „Kachel bearbeiten“; ohne Haken passiert nichts.</summary>
    property OnEdit: TAtlasOwnTileEdit read FOnEdit write FOnEdit;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Vcl.Graphics,
  Atlas.Vcl.Options.RowButton,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Theme.Service;

type
  /// <summary>Zugriff auf das geschützte OnResize der Zeile.</summary>
  TRowAccess = class(TWinControl);

const
  /// <summary>Hinweis mit bis zu zwei Zeilen.</summary>
  cHintHeight = 32;
  cListHeight = 150;
  /// <summary>Knöpfe: Textbreite und Rand, mindestens cMinButton; Abstand und Luft unter der letzten Reihe.</summary>
  cButtonPadding = 32;
  cMinButton = 75;
  cButtonGap = 6;
  cRowBottom = 4;
  cShowColumn = 65;
  cTitleColumn = 130;
  cTypeColumn = 70;
  cSourceColumn = 120;
  cRefreshColumn = 95;
  cSavedInColumn = 95;
  /// <summary>Spalte „Quelle“ füllt den Rest.</summary>
  cFillColumn = 3;
  /// <summary>Beschriftungen in der Reihenfolge der Knöpfe.</summary>
  cButtonTexts: array[TAtlasOwnTileButton] of TAtlasOwnTileEditTextId = (TAtlasOwnTileEditTextId.ButtonNew,
    TAtlasOwnTileEditTextId.ButtonEdit, TAtlasOwnTileEditTextId.ButtonCopy, TAtlasOwnTileEditTextId.ButtonRemove,
    TAtlasOwnTileEditTextId.ButtonUp, TAtlasOwnTileEditTextId.ButtonDown);

/// <summary>Hinweis unter den Knöpfen zu ANote; ohne Einschränkung, was „Neu ▾“ anbietet.</summary>
function NoteText(ANote: TAtlasOwnTileNote): string;
begin
  case ANote of
    TAtlasOwnTileNote.Unreadable:
      Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.NoteUnreadable);
    TAtlasOwnTileNote.TooManyShown:
      Result := TAtlasOwnTileEditTexts.TooManyShown;
    TAtlasOwnTileNote.Full:
      Result := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.NoteFull, [TAtlasOwnTiles.cMaxTiles]);
    TAtlasOwnTileNote.Team:
      Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.NoteTeam);
  else
    Result := TAtlasOwnTileEditTexts.KindsLine;
  end;
end;

/// <summary>Spalten der Kachel ATile hinter dem Häkchen in AItem eintragen.</summary>
procedure FillItem(AItem: TListItem; const ATile: TAtlasOwnTile);
begin
  AItem.SubItems.Add(ATile.Title);
  AItem.SubItems.Add(TAtlasOwnTileEditTexts.Kind(ATile.Kind));
  AItem.SubItems.Add(TAtlasOwnTileEditTexts.Source(ATile));
  AItem.SubItems.Add(TAtlasOwnTileEditTexts.Refresh(ATile));
  AItem.SubItems.Add(TAtlasOwnTileEditTexts.SavedIn(ATile.Source));
end;

{ TAtlasWelcomeSettingsOwnTiles }

constructor TAtlasWelcomeSettingsOwnTiles.Create(const ATable: IAtlasOwnTileTable);
begin
  inherited Create;
  FTable := ATable;
end;

destructor TAtlasWelcomeSettingsOwnTiles.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TAtlasWelcomeSettingsOwnTiles.Build(const AHost: IAtlasSettingsSectionHost; AOwner: TComponent);
var
  mSwitch: TComponent;
  mHint: TLabel;
begin
  FHost := AHost;
  mSwitch := AHost.AddModuleSwitch(cEnabledKey);
  mHint := AHost.AddHint(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.SectionHint), cHintHeight) as TLabel;
  TAtlasUiTheme.UseFontColor(mHint, clGrayText);
  AHost.Attach(mHint.Parent, mSwitch);
  BuildList(AOwner, AHost.AddRow(cListHeight, TArray<string>.Create(cItemsKey, cHiddenKey)) as TWinControl);
  FButtonRow := AHost.AddRow(TAtlasSettingsRowButton.cRowHeight, nil) as TWinControl;
  AHost.Attach(FButtonRow, mSwitch);
  BuildButtons(AOwner);
  FNote := AHost.AddHint('', cHintHeight) as TLabel;
  TAtlasUiTheme.UseFontColor(FNote, clGrayText);
  AHost.Attach(FNote.Parent, mSwitch);
  UpdateState;
end;

procedure TAtlasWelcomeSettingsOwnTiles.BuildList(AOwner: TComponent; ARow: TWinControl);
begin
  FList := TAtlasListView.Create(AOwner);
  FList.Parent := ARow;
  FList.Align := alClient;
  FList.ViewStyle := vsReport;
  FList.Checkboxes := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.AddColumn(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ColumnShow), cShowColumn);
  FList.AddColumn(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ColumnTitle), cTitleColumn);
  FList.AddColumn(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ColumnType), cTypeColumn);
  FList.AddColumn(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ColumnSource), cSourceColumn);
  FList.AddColumn(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ColumnRefresh), cRefreshColumn);
  FList.AddColumn(TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.ColumnSavedIn), cSavedInColumn);
  FList.FillColumn(cFillColumn, cSourceColumn);
  FList.OnSelectItem := ListSelect;
  FList.OnItemChecked := ListChecked;
  FList.OnDblClick := EditClick;
  FList.OnKeyDown := ListKeyDown;
end;

procedure TAtlasWelcomeSettingsOwnTiles.BuildButtons(AOwner: TComponent);
var
  mButton: TAtlasOwnTileButton;
  mKind: TAtlasOwnTileKind;
  mNew: TButton;
begin
  for mButton := Low(TAtlasOwnTileButton) to High(TAtlasOwnTileButton) do
  begin
    mNew := TAtlasSettingsRowButton.New(AOwner, FButtonRow, 0, cMinButton,
      TAtlasOwnTileEditTexts.Text(cButtonTexts[mButton]), ButtonClick);
    mNew.Width := Max(mNew.Width,
      TAtlasDialog.TextWidth(mNew.Font, mNew.Caption) + mNew.ScaleValue(cButtonPadding));
    mNew.Tag := Ord(mButton);
    FButtons[mButton] := mNew;
  end;
  FMenu := TPopupMenu.Create(AOwner);
  for mKind := Low(TAtlasOwnTileKind) to High(TAtlasOwnTileKind) do
  begin
    TAtlasMenus.Add(FMenu, TAtlasOwnTileEditTexts.Kind(mKind), Ord(mKind), MenuClick);
  end;
  ArrangeButtons(FButtonRow);
  TRowAccess(FButtonRow).OnResize := ArrangeButtons;
end;

procedure TAtlasWelcomeSettingsOwnTiles.ArrangeButtons(Sender: TObject);
var
  mButton: TButton;
  mWidth, mLeft, mTop, mBottom: Integer;
begin
  // Ohne Fenster hat die Zeile noch nicht ihre Breite.
  mWidth := MaxInt;
  if FButtonRow.HandleAllocated then
  begin
    mWidth := FButtonRow.Width;
  end;
  mLeft := 0;
  mTop := FButtonRow.ScaleValue(TAtlasSettingsRowButton.cTop);
  mBottom := mTop;
  for mButton in FButtons do
  begin
    if (mLeft > 0) and (mLeft + mButton.Width > mWidth) then
    begin
      mLeft := 0;
      mTop := mBottom + FButtonRow.ScaleValue(cButtonGap);
    end;
    mButton.SetBounds(mLeft, mTop, mButton.Width, mButton.Height);
    mBottom := mTop + mButton.Height;
    mLeft := mLeft + mButton.Width + FButtonRow.ScaleValue(cButtonGap);
  end;
  mBottom := mBottom + FButtonRow.ScaleValue(cRowBottom);
  if FButtonRow.Height <> mBottom then
  begin
    FButtonRow.Height := mBottom;
  end;
end;

procedure TAtlasWelcomeSettingsOwnTiles.Load(const AValues: IAtlasSettingsValues);
var
  mTeam: string;
begin
  if FHost = nil then
  begin
    Exit;
  end;
  mTeam := '';
  if Assigned(FOnReadTeam) then
  begin
    mTeam := FOnReadTeam();
  end;
  FTable.Load(AValues.ReadString(cItemsKey), mTeam, AValues.ReadString(cHiddenKey));
  ShowRows;
end;

procedure TAtlasWelcomeSettingsOwnTiles.Save(const AValues: IAtlasSettingsValues);
begin
  if FHost <> nil then
  begin
    AValues.WriteString(cItemsKey, FTable.PersonalJson);
    AValues.WriteString(cHiddenKey, FTable.Hidden);
  end;
end;

procedure TAtlasWelcomeSettingsOwnTiles.WindowReady;
begin
  if FHost <> nil then
  begin
    ShowRows;
  end;
end;

procedure TAtlasWelcomeSettingsOwnTiles.Close;
begin
  // Die Zeile gehört der Seite und lebt länger als der Abschnitt; die Liste gibt der Besitzer erst nach Close frei
  // (Modulregel 3).
  if FList <> nil then
  begin
    FList.OnSelectItem := nil;
    FList.OnItemChecked := nil;
  end;
  if FButtonRow <> nil then
  begin
    TRowAccess(FButtonRow).OnResize := nil;
  end;
  FHost := nil;
  FList := nil;
  FButtonRow := nil;
  FButtons := Default(TAtlasOwnTileButtons);
  FMenu := nil;
  FNote := nil;
  FOnReadTeam := nil;
  FOnEdit := nil;
end;

procedure TAtlasWelcomeSettingsOwnTiles.ShowRows;
var
  mRows: TArray<TAtlasOwnTile>;
  mIndex: Integer;
  mItem: TListItem;
begin
  mRows := FTable.Rows;
  FPicked := FTable.Selected >= 0;
  if FHost.ListReady(FList) then
  begin
    FFilling := True;
    FList.Items.BeginUpdate;
    try
      FList.Items.Clear;
      for mIndex := 0 to High(mRows) do
      begin
        mItem := FList.Items.Add;
        FillItem(mItem, mRows[mIndex]);
        mItem.Checked := FTable.IsShown(mIndex);
      end;
      FList.SelectDataRow(FTable.Selected);
    finally
      FList.Items.EndUpdate;
      FFilling := False;
    end;
  end;
  UpdateState;
end;

procedure TAtlasWelcomeSettingsOwnTiles.UpdateState;
var
  mEditable: Boolean;
begin
  mEditable := FPicked and FTable.Editable;
  FHost.Allow(FButtons[TAtlasOwnTileButton.New], FTable.CanAdd);
  FHost.Allow(FButtons[TAtlasOwnTileButton.Edit], mEditable);
  FHost.Allow(FButtons[TAtlasOwnTileButton.Copy], FPicked and FTable.CanAdd);
  FHost.Allow(FButtons[TAtlasOwnTileButton.Remove], mEditable);
  FHost.Allow(FButtons[TAtlasOwnTileButton.Up], mEditable and FTable.CanMove(-1));
  FHost.Allow(FButtons[TAtlasOwnTileButton.Down], mEditable and FTable.CanMove(1));
  FNote.Caption := NoteText(FTable.Note);
end;

procedure TAtlasWelcomeSettingsOwnTiles.TableChanged;
begin
  ShowRows;
  FHost.Changed;
end;

procedure TAtlasWelcomeSettingsOwnTiles.NewTile(AKind: TAtlasOwnTileKind);
var
  mTile: TAtlasOwnTile;
begin
  mTile := FTable.NewTile(AKind, TAtlasOwnTileEditTexts.NewTitle(AKind));
  if FTable.CanAdd and Assigned(FOnEdit) and FOnEdit(mTile) then
  begin
    FTable.Add(mTile);
    TableChanged;
  end;
end;

function TAtlasWelcomeSettingsOwnTiles.IsTileOn(const AId: string): Boolean;
begin
  Result := FTable.IsTileOn(AId);
end;

procedure TAtlasWelcomeSettingsOwnTiles.SwitchTile(const AId: string; AOn: Boolean);
begin
  if FHost <> nil then
  begin
    FTable.SwitchTile(AId, AOn);
    TableChanged;
  end;
end;

procedure TAtlasWelcomeSettingsOwnTiles.EditClick(Sender: TObject);
var
  mTile: TAtlasOwnTile;
begin
  if not (FPicked and FTable.Editable) then
  begin
    Exit;
  end;
  mTile := FTable.Rows[FTable.Selected];
  if Assigned(FOnEdit) and FOnEdit(mTile) then
  begin
    FTable.Replace(mTile);
    TableChanged;
  end;
end;

procedure TAtlasWelcomeSettingsOwnTiles.ButtonClick(Sender: TObject);
begin
  case TAtlasOwnTileButton((Sender as TButton).Tag) of
    TAtlasOwnTileButton.New:
      TAtlasMenus.PopupBelow(FMenu, FButtons[TAtlasOwnTileButton.New]);
    TAtlasOwnTileButton.Edit:
      EditClick(Sender);
    TAtlasOwnTileButton.Copy:
      begin
        FTable.Duplicate(TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.CopyTitle,
          [FTable.Rows[FTable.Selected].Title]));
        TableChanged;
      end;
    TAtlasOwnTileButton.Remove:
      begin
        FTable.Remove;
        TableChanged;
      end;
    TAtlasOwnTileButton.Up:
      begin
        FTable.MoveBy(-1);
        TableChanged;
      end;
    TAtlasOwnTileButton.Down:
      begin
        FTable.MoveBy(1);
        TableChanged;
      end;
  end;
end;

procedure TAtlasWelcomeSettingsOwnTiles.MenuClick(Sender: TObject);
begin
  NewTile(TAtlasOwnTileKind((Sender as TMenuItem).Tag));
end;

procedure TAtlasWelcomeSettingsOwnTiles.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Shift <> [] then
  begin
    Exit;
  end;
  if Key = VK_F2 then
  begin
    Key := 0;
    EditClick(Sender);
  end
  else if (Key = VK_DELETE) and FPicked and FTable.Editable then
  begin
    Key := 0;
    FTable.Remove;
    TableChanged;
  end;
end;

procedure TAtlasWelcomeSettingsOwnTiles.ListSelect(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if FFilling then
  begin
    Exit;
  end;
  FPicked := ASelected;
  if ASelected then
  begin
    FTable.Selected := AItem.Index;
  end;
  UpdateState;
end;

procedure TAtlasWelcomeSettingsOwnTiles.ListChecked(Sender: TObject; AItem: TListItem);
var
  mShown: Boolean;
begin
  if FFilling then
  begin
    Exit;
  end;
  FTable.Show(AItem.Index, AItem.Checked);
  mShown := FTable.IsShown(AItem.Index);
  if AItem.Checked <> mShown then
  begin
    // In der .atlas abgeschaltet: Das Häkchen geht zurück.
    FFilling := True;
    try
      AItem.Checked := mShown;
    finally
      FFilling := False;
    end;
  end;
  UpdateState;
  FHost.Changed;
end;

end.
