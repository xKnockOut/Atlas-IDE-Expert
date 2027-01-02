/// <summary>Tabelle Projekte der Seite Issue-Tracker: Zuordnung Delphi-Projekt zu Tracker-Projekt (#1261).</summary>
/// <remarks>
/// Zeilen aus der .atlas sind schreibgeschützt, von ihr überdeckte persönliche Zeilen grau. „Hinzufügen …“ fragt nach
/// Projektdatei oder Ordner (Haken OnBrowse, sonst die Dialoge von Windows). Die Zeilen und alle Prüfungen hält
/// TAtlasTrackerProjectTable. Spalte und Feld „Arbeitskopien“ (#1926) liefert TAtlasTrackerPathsPart. „Kommentare für“
/// (#2436) nennt die Gruppe, die neue Kommentare in YouTrack sieht. Das „Versionsfeld“ gilt für YouTrack; leer sucht
/// Atlas es selbst. Bei GitHub sieht jeder alle Kommentare und sind Versionen die Meilensteine: Beide Felder sind dort
/// gesperrt.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsProjects;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.IDE.Tracker.Issues.Hosting.ValueBox,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsPaths,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows,
  Atlas.IDE.Tracker.Issues.Contract.Projects,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables;

type
  /// <summary>Steuerelemente der Tabelle Projekte.</summary>
  TAtlasTrackerProjectsView = record
    List: TListView;
    Match: TEdit;
    Connection: TAtlasChoiceBox;
    Project: TEdit;
    /// <summary>Gruppe, die neue Kommentare sieht (#2436); leer = alle.</summary>
    Comments: TEdit;
    VersionField: TAtlasValueBox;
    Note: TLabel;
    AddCurrent: TButton;
    Add: TButton;
    Remove: TButton;
    AddMenu: TPopupMenu;
  end;

  TAtlasTrackerProjectsPart = class(TAtlasTrackerSettingsPart)
  private
    FView: TAtlasTrackerProjectsView;
    FAnchor: TWinControl;
    FOnChanged: TAtlasTrackerTableChanged;
    FPaths: TAtlasTrackerPathsPart;
    /// <summary>Zeilen und Prüfungen der Projekte.</summary>
    function Table: IAtlasTrackerProjectTable;
    /// <summary>Neue Arbeitskopien APaths in die gewählte Zeile und ihre Zelle übernehmen.</summary>
    procedure PathsChanged(APaths: TArray<string>);
    /// <summary>Überschrift und Liste der Projekte anlegen.</summary>
    procedure BuildList;
    /// <summary>Felder der gewählten Zeile anlegen.</summary>
    procedure BuildFields;
    /// <summary>Knöpfe und das Menü von „Hinzufügen …“ anlegen.</summary>
    procedure BuildButtons;
    /// <summary>Herkunft der Zuordnung AMapping als Text (persönlich, überdeckt, Team).</summary>
    function SourceText(const AMapping: TAtlasTrackerProjectMapping): string;
    /// <summary>Hinweis zur Zuordnung AMapping (etwa schreibgeschützt).</summary>
    function NoteText(const AMapping: TAtlasTrackerProjectMapping): string;
    /// <summary>Liste der Projekte aus der Tabelle füllen.</summary>
    procedure FillList;
    /// <summary>Felder aus der gewählten Zeile füllen.</summary>
    procedure FillFields;
    /// <summary>Hat die Liste ein Fenster und eine Zeile zur gewählten Zuordnung?</summary>
    function ItemReady: Boolean;
    /// <summary>Projektdatei bzw. Ordner (AFolder) wählen; über OnBrowse, sonst mit dem Dialog von Windows.</summary>
    function Browse(AFolder: Boolean; out APath: string): Boolean;
    /// <summary>Gewählte Zeile der Liste übernehmen.</summary>
    procedure SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Von der .atlas überdeckte persönliche Zeilen grau zeichnen.</summary>
    procedure DrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
    /// <summary>Neues Muster in die gewählte Zeile übernehmen.</summary>
    procedure MatchChange(Sender: TObject);
    /// <summary>Neue Verbindung in die gewählte Zeile übernehmen.</summary>
    procedure ConnectionChange(Sender: TObject);
    /// <summary>Neues Tracker-Projekt in die gewählte Zeile übernehmen.</summary>
    procedure ProjectChange(Sender: TObject);
    /// <summary>Neue Gruppe für Kommentare in die gewählte Zeile übernehmen (#2436).</summary>
    procedure CommentsChange(Sender: TObject);
    /// <summary>Neues Versionsfeld in die gewählte Zeile übernehmen.</summary>
    procedure VersionFieldChange(Sender: TObject);
    /// <summary>„Kommentare für“ und Versionsfeld freigeben, wenn die Zeile änderbar ist und ihr Anbieter sie kennt
    /// (nicht GitHub); eine fehlende Verbindung sperrt nicht.</summary>
    procedure AllowYouTrackFields;
    /// <summary>Versionsfelder anbieten, die zur Verbindung der gewählten Zeile geladen sind.</summary>
    procedure OfferVersionFields;
    /// <summary>Zeile für das aktuelle Projekt anlegen; ohne Projekt mit Hinweis.</summary>
    procedure AddCurrentClick(Sender: TObject);
    /// <summary>Menü von „Hinzufügen …“ unter dem Knopf aufklappen.</summary>
    procedure AddClick(Sender: TObject);
    /// <summary>Zeile für eine gewählte Projektdatei anlegen.</summary>
    procedure AddFileClick(Sender: TObject);
    /// <summary>Zeile für einen gewählten Ordner anlegen.</summary>
    procedure AddFolderClick(Sender: TObject);
    /// <summary>Gewählte Zeile entfernen.</summary>
    procedure RemoveClick(Sender: TObject);
  public
    /// <summary>Teil über Zeilen, Haken und Tabellen; AOnChanged meldet jede Änderung der Projekte.</summary>
    constructor Create(ARows: TAtlasTrackerSettingsRows; AHooks: TAtlasTrackerSettingsHooks;
      const ATables: IAtlasTrackerSettingsTables; AOnChanged: TAtlasTrackerTableChanged);
    destructor Destroy; override;
    /// <summary>Liste, Felder und Knöpfe anlegen.</summary>
    procedure Build;
    /// <summary>Kontext der IDE holen, Auswahl der Verbindungen, Tabelle und Felder neu; meldet OnChanged.
    /// </summary>
    procedure Refresh;
    /// <summary>Zeile für AMatch anlegen bzw. wählen und das Feld Tracker-Projekt zeigen.</summary>
    procedure AddMatch(const AMatch: string);
    /// <summary>Werte der Verbindung AConnection: Versionsfelder als Vorschläge für die Zeilen mit ihr; der
    /// eingegebene Text bleibt.</summary>
    procedure ValuesLoaded(const AConnection: string; const AValues: TAtlasTrackerValueSet);
    /// <summary>Steuerelemente des Teils.</summary>
    property View: TAtlasTrackerProjectsView read FView;
    /// <summary>Feld „Arbeitskopien“ (#1926); nil vor Build.</summary>
    property Paths: TAtlasTrackerPathsPart read FPaths;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  System.SysUtils,
  Vcl.Graphics,
  Vcl.Dialogs,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsTexts,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cMatchColumn = 230;
  cConnectionColumn = 100;
  cProjectColumn = 100;
  cPathsColumn = 150;
  cSourceColumn = 150;
  cAddCurrentWidth = 180;
  cAddWidth = 110;
  cConnectionSubItem = 0;
  cProjectSubItem = 1;
  cPathsSubItem = 2;
  cSourceSubItem = 3;

type
  TRows = TAtlasTrackerSettingsRows;

{ TAtlasTrackerProjectsPart }

constructor TAtlasTrackerProjectsPart.Create(ARows: TAtlasTrackerSettingsRows; AHooks: TAtlasTrackerSettingsHooks;
  const ATables: IAtlasTrackerSettingsTables; AOnChanged: TAtlasTrackerTableChanged);
begin
  inherited Create(ARows, AHooks, ATables);
  FOnChanged := AOnChanged;
end;

destructor TAtlasTrackerProjectsPart.Destroy;
begin
  FreeAndNil(FPaths);
  inherited Destroy;
end;

function TAtlasTrackerProjectsPart.Table: IAtlasTrackerProjectTable;
begin
  Result := FTables.Projects;
end;

procedure TAtlasTrackerProjectsPart.PathsChanged(APaths: TArray<string>);
begin
  Table.SetPaths(APaths);
  if ItemReady then
  begin
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, cPathsSubItem + 1,
      TAtlasTrackerPathsPart.Caption(Table.SelectedRow));
  end;
end;

procedure TAtlasTrackerProjectsPart.BuildList;
begin
  FRows.AddTitle(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjects));
  FAnchor := FRows.AddKeyedPanel(TRows.cListRow, TAtlasTrackerSettingsKeys.cProjectsKey);
  // Wie die Verbindungen: die Zeilen erst mit Fenster (Refresh, auch aus WindowReady).
  FView.List := FRows.AddList(FAnchor, SelectItem);
  FView.List.OnCustomDrawItem := DrawItem;
  FRows.AddColumn(FView.List, TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectMatch), cMatchColumn);
  FRows.AddColumn(FView.List, TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectConnection),
    cConnectionColumn);
  FRows.AddColumn(FView.List, TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectProject),
    cProjectColumn);
  FRows.AddColumn(FView.List, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesPaths), cPathsColumn);
  FRows.AddColumn(FView.List, TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectSource), cSourceColumn);
end;

procedure TAtlasTrackerProjectsPart.BuildFields;
begin
  FView.Match := FRows.NewEdit(MatchChange);
  FRows.Attach(FRows.AddLabelled(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectMatch), FView.Match,
    TRows.cWideWidth), FAnchor);
  FView.Connection := TAtlasChoiceBox.Create(FRows.Owner);
  FView.Connection.OnChange := ConnectionChange;
  FRows.Attach(FRows.AddLabelled(TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectConnection),
    FView.Connection, TRows.cFieldWidth), FAnchor);
  FView.Project := FRows.NewEdit(ProjectChange);
  FRows.Attach(FRows.AddLabelled(TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectProject),
    FView.Project, TRows.cFieldWidth), FAnchor);
  FView.Comments := FRows.NewEdit(CommentsChange);
  FView.Comments.TextHint := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectCommentsHint);
  FRows.Attach(FRows.AddLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectComments),
    FView.Comments, TRows.cFieldWidth), FAnchor);
  FView.VersionField := TAtlasValueBox.Create(FRows.Owner);
  FView.VersionField.TextHint := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectVersionFieldAuto);
  FView.VersionField.OnChange := VersionFieldChange;
  FRows.Attach(FRows.AddLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectVersionField),
    FView.VersionField, TRows.cFieldWidth), FAnchor);
  // Arbeitskopien (#1926).
  FreeAndNil(FPaths);
  FPaths := TAtlasTrackerPathsPart.Create(FRows, FHooks, FAnchor,
    function(out APath: string): Boolean
    begin
      Result := Browse(True, APath);
    end,
    PathsChanged);
  FPaths.Build;
  // Grund, warum eine Zeile nicht greift (Verbindung fehlt, von .atlas überdeckt …).
  FView.Note := FRows.AddNote(FAnchor);
end;

procedure TAtlasTrackerProjectsPart.BuildButtons;

  procedure AddMenuItem(const ACaption: string; AClick: TNotifyEvent);
  var
    mItem: TMenuItem;
  begin
    mItem := TMenuItem.Create(FRows.Owner);
    mItem.Caption := ACaption;
    mItem.OnClick := AClick;
    FView.AddMenu.Items.Add(mItem);
  end;

var
  mPanel: TWinControl;
  mLeft: Integer;
begin
  mPanel := FRows.AddPanel(TRows.cButtonRow);
  mLeft := 0;
  FView.AddCurrent := FRows.AddButton(mPanel, mLeft, cAddCurrentWidth,
    TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectAddCurrent), AddCurrentClick);
  Inc(mLeft, cAddCurrentWidth + TRows.cButtonGap);
  FView.Add := FRows.AddButton(mPanel, mLeft, cAddWidth, TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectAdd),
    AddClick);
  Inc(mLeft, cAddWidth + TRows.cButtonGap);
  FView.Remove := FRows.AddButton(mPanel, mLeft, TRows.cButtonWidth,
    TAtlasStrings.Text(TAtlasTextId.SettingsIssuesConnectionRemove), RemoveClick);
  FRows.Attach(mPanel, FAnchor);
  // „Hinzufügen …“: Projektdatei oder Ordner.
  FView.AddMenu := TPopupMenu.Create(FRows.Owner);
  AddMenuItem(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectAddFile), AddFileClick);
  AddMenuItem(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectAddFolder), AddFolderClick);
  FRows.AddHint(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectsHint), FAnchor);
end;

function TAtlasTrackerProjectsPart.SourceText(const AMapping: TAtlasTrackerProjectMapping): string;
const
  cTexts: array[TAtlasTrackerProjectSource] of TAtlasTextId = (TAtlasTextId.SettingsIssuesProjectPersonal,
    TAtlasTextId.SettingsIssuesProjectCovered, TAtlasTextId.SettingsIssuesProjectTeam);
begin
  Result := TAtlasStrings.Text(cTexts[Table.SourceOf(AMapping)]);
end;

function TAtlasTrackerProjectsPart.NoteText(const AMapping: TAtlasTrackerProjectMapping): string;
begin
  case Table.NoteOf(AMapping) of
    TAtlasTrackerProjectNote.ReadOnly:
      Result := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectReadOnly);
    TAtlasTrackerProjectNote.NoConnection:
      Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectNoConnection);
    TAtlasTrackerProjectNote.ConnectionMissing:
      Result := TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.SettingsIssuesProjectConnectionMissing,
        [AMapping.Connection]);
    TAtlasTrackerProjectNote.Covered:
      Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectCoveredHint);
  else
    Result := '';
  end;
end;

procedure TAtlasTrackerProjectsPart.FillList;
var
  mRow: TAtlasTrackerProjectMapping;
  mItem: TListItem;
begin
  FFilling := True;
  FView.List.Items.BeginUpdate;
  try
    FView.List.Items.Clear;
    for mRow in Table.Rows do
    begin
      mItem := FView.List.Items.Add;
      mItem.Caption := mRow.Match;
      mItem.SubItems.Add(mRow.Connection);
      mItem.SubItems.Add(mRow.Project);
      mItem.SubItems.Add(TAtlasTrackerPathsPart.Caption(mRow));
      mItem.SubItems.Add(SourceText(mRow));
    end;
    if Table.Selected >= 0 then
    begin
      TAtlasListRows.SelectRowIn(FView.List, Table.Selected);
    end;
  finally
    FView.List.Items.EndUpdate;
    FFilling := False;
  end;
  TAtlasListView.ResortList(FView.List);
end;

procedure TAtlasTrackerProjectsPart.FillFields;
var
  mRow: TAtlasTrackerProjectMapping;
  mEditable: Boolean;
begin
  mRow := Table.SelectedRow;
  FFilling := True;
  try
    FView.Match.Text := mRow.Match;
    FView.Project.Text := mRow.Project;
    FView.Comments.Text := mRow.CommentVisibility;
    FView.Connection.Choice := Table.ChoiceOf(mRow.Connection);
    FView.VersionField.Value := mRow.VersionField;
  finally
    FFilling := False;
  end;
  FView.Note.Caption := NoteText(mRow);
  if not Table.HasSelection and (Length(Table.Choices) > 0) then
  begin
    FView.Note.Caption := '';
  end;
  mEditable := Table.Editable;
  FRows.Allow(FView.Match, mEditable);
  FRows.Allow(FView.Connection, mEditable and (Length(Table.Choices) > 0));
  FRows.Allow(FView.Project, mEditable);
  AllowYouTrackFields;
  OfferVersionFields;
  FRows.Allow(FView.Remove, mEditable);
  FRows.Allow(FView.AddCurrent, Table.Context.ProjectFile <> '');
  if FPaths <> nil then
  begin
    FPaths.Show(mRow, mEditable and not mRow.ReadOnly);
  end;
end;

function TAtlasTrackerProjectsPart.ItemReady: Boolean;
begin
  Result := FRows.ListReady(FView.List) and (Table.Selected < FView.List.Items.Count);
end;

function TAtlasTrackerProjectsPart.Browse(AFolder: Boolean; out APath: string): Boolean;
var
  mFolder: TFileOpenDialog;
  mFile: TOpenDialog;
begin
  APath := '';
  if Assigned(FHooks.OnBrowse) then
  begin
    Exit(FHooks.OnBrowse(AFolder, APath));
  end;
  if AFolder then
  begin
    mFolder := TFileOpenDialog.Create(nil);
    try
      mFolder.Options := mFolder.Options + [fdoPickFolders, fdoPathMustExist];
      Result := mFolder.Execute;
      APath := mFolder.FileName;
    finally
      mFolder.Free;
    end;
    Exit;
  end;
  mFile := TOpenDialog.Create(nil);
  try
    mFile.Filter := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectFileFilter);
    mFile.Options := mFile.Options + [ofFileMustExist];
    Result := mFile.Execute;
    APath := mFile.FileName;
  finally
    mFile.Free;
  end;
end;

procedure TAtlasTrackerProjectsPart.SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  TakeSelection(Item, Selected, Table, FillFields);
end;

procedure TAtlasTrackerProjectsPart.DrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  mRows: TArray<TAtlasTrackerProjectMapping>;
begin
  // Von der .atlas überdeckte persönliche Zeile grau.
  mRows := Table.Rows;
  if (Item <> nil) and (TAtlasListRows.RowIndexOf(Item) <= High(mRows)) and
    Table.Covered(mRows[TAtlasListRows.RowIndexOf(Item)]) then
  begin
    // Farben aus dem Stil, sonst zeichnet die Zeile weiß bzw. schwarz (clWindow, clWindowText ohne Stil).
    TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Item.Selected, True);
  end;
  DefaultDraw := True;
end;

procedure TAtlasTrackerProjectsPart.MatchChange(Sender: TObject);
var
  mMatch: string;
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  mMatch := Trim(FView.Match.Text);
  // Ein Pfad hat höchstens eine persönliche Zeile.
  if not Table.SetMatch(mMatch) then
  begin
    FView.Note.Caption := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectMatchTaken);
    Exit;
  end;
  FView.Note.Caption := NoteText(Table.SelectedRow);
  if ItemReady then
  begin
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, 0, mMatch);
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, cSourceSubItem + 1, SourceText(Table.SelectedRow));
  end;
end;

procedure TAtlasTrackerProjectsPart.ConnectionChange(Sender: TObject);
begin
  if FFilling or not Table.SetConnection(FView.Connection.Choice) then
  begin
    Exit;
  end;
  FView.Note.Caption := NoteText(Table.SelectedRow);
  AllowYouTrackFields;
  OfferVersionFields;
  if ItemReady then
  begin
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, cConnectionSubItem + 1, Table.SelectedRow.Connection);
  end;
end;

procedure TAtlasTrackerProjectsPart.ProjectChange(Sender: TObject);
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  Table.SetProject(Trim(FView.Project.Text));
  if ItemReady then
  begin
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, cProjectSubItem + 1, Table.SelectedRow.Project);
  end;
end;

procedure TAtlasTrackerProjectsPart.CommentsChange(Sender: TObject);
begin
  if not FFilling then
  begin
    Table.SetCommentVisibility(FView.Comments.Text);
  end;
end;

procedure TAtlasTrackerProjectsPart.VersionFieldChange(Sender: TObject);
begin
  if not FFilling and Table.Editable then
  begin
    Table.SetVersionField(FView.VersionField.Value);
  end;
end;

procedure TAtlasTrackerProjectsPart.AllowYouTrackFields;
var
  mAllowed: Boolean;
begin
  mAllowed := Table.Editable and FTables.Connections.UsesFields(Table.SelectedRow.Connection);
  FRows.Allow(FView.Comments, mAllowed);
  FRows.Allow(FView.VersionField, mAllowed);
end;

procedure TAtlasTrackerProjectsPart.AddCurrentClick(Sender: TObject);
begin
  Refresh;
  if Table.CurrentMatch = '' then
  begin
    FView.Note.Caption := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectNoProject);
    Exit;
  end;
  // Die geöffnete .groupproj, sonst die aktive .dproj.
  AddMatch(Table.CurrentMatch);
end;

procedure TAtlasTrackerProjectsPart.AddClick(Sender: TObject);
begin
  // Unter dem Knopf aufklappen.
  FView.AddMenu.Popup(FView.Add.ClientOrigin.X, FView.Add.ClientOrigin.Y + FView.Add.Height);
end;

procedure TAtlasTrackerProjectsPart.AddFileClick(Sender: TObject);
var
  mPath: string;
begin
  if Browse(False, mPath) then
  begin
    AddMatch(mPath);
  end;
end;

procedure TAtlasTrackerProjectsPart.AddFolderClick(Sender: TObject);
var
  mPath: string;
begin
  if Browse(True, mPath) then
  begin
    AddMatch(mPath);
  end;
end;

procedure TAtlasTrackerProjectsPart.RemoveClick(Sender: TObject);
begin
  RemoveSelected(Table, Refresh);
end;

procedure TAtlasTrackerProjectsPart.Build;
begin
  BuildList;
  BuildFields;
  BuildButtons;
end;

procedure TAtlasTrackerProjectsPart.Refresh;
begin
  if FView.List = nil then
  begin
    Exit;
  end;
  if Assigned(FHooks.OnContext) then
  begin
    Table.SetContext(FHooks.OnContext());
  end
  else
  begin
    Table.SetContext(TAtlasTrackerProjectContext.Empty);
  end;
  // Auswahl der Verbindung: die persönlichen mit Namen (eine Zeile verweist per Name auf sie).
  FFilling := True;
  try
    FView.Connection.SetChoices(Table.Choices);
  finally
    FFilling := False;
  end;
  if FRows.ListReady(FView.List) then
  begin
    FillList;
  end;
  FillFields;
  FOnChanged;
end;

procedure TAtlasTrackerProjectsPart.AddMatch(const AMatch: string);
begin
  if Table.Add(AMatch) then
  begin
    Refresh;
    TRows.Focus(FView.Project);
  end;
end;

procedure TAtlasTrackerProjectsPart.OfferVersionFields;
begin
  FView.VersionField.SetValues(LoadedOf(Table.SelectedRow.Connection).VersionFields);
end;

procedure TAtlasTrackerProjectsPart.ValuesLoaded(const AConnection: string; const AValues: TAtlasTrackerValueSet);
begin
  KeepLoaded(AConnection, AValues);
  OfferVersionFields;
end;

end.
