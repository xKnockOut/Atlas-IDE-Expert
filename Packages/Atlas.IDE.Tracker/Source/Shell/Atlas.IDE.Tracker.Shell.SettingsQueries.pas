/// <summary>Tabelle Abfragen der Seite Issue-Tracker: benannte Abfragen, Dialog „Bearbeiten …“ und Schalter.</summary>
/// <remarks>
/// Tabelle Abfragen der Seite Issue-Tracker (#1262): benannte
/// Abfragen mit Verbindung und Tracker-Projekt, „Bearbeiten …“ öffnet den
/// Dialog mit Vorlagen und „Testen“ (#1263, Atlas.IDE.Tracker.Issues.Hosting.QueryDialog).
/// Das Feld „Abfrage“ hilft hier wie dort beim Tippen (#2438).
/// Darunter die Schalter der Klappliste und von „Issue anlegen …“ (#1268).
/// Die Zeilen und alle Prüfungen hält TAtlasTrackerQueryTable.</remarks>
unit Atlas.IDE.Tracker.Shell.SettingsQueries;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Tracker.Shell.SettingsRows,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog;

type
  /// <summary>Steuerelemente der Tabelle Abfragen und der Schalter darunter.</summary>
  TAtlasTrackerQueriesView = record
    List: TListView;
    Name: TEdit;
    Text: TEdit;
    Connection: TAtlasChoiceBox;
    Project: TEdit;
    Note: TLabel;
    Add: TButton;
    Remove: TButton;
    Edit: TButton;
    Picker: TCheckBox;
    /// <summary>Gespeicherte Suchen aus YouTrack (#2439).</summary>
    SavedQueries: TCheckBox;
    /// <summary>Trefferzahl hinter jeder Abfrage (#2440).</summary>
    CountsQueries: TCheckBox;
    /// <summary>Vorschläge und Fehler beim Tippen (#2438).</summary>
    QueryAssist: TCheckBox;
    /// <summary>Klappliste „Tracker-Projekt“ (#1927), „Alle“ (#1928) mit Zeilen je Gruppe.</summary>
    ProjectPicker: TCheckBox;
    AllProjects: TCheckBox;
    AllProjectsPerGroup: TEdit;
    /// <summary>„Alle zusammen“ (#2645): eine Liste über alle Quellen.</summary>
    AllTogether: TCheckBox;
    /// <summary>„Vorschlagen …“ bei den Arbeitskopien (#1929); wirkt, sobald die Seite neu öffnet.</summary>
    SuggestPaths: TCheckBox;
    CreateIssue: TCheckBox;
    CreateIncludeCode: TCheckBox;
    /// <summary>GitHub-Issue-Vorlagen im Dialog (#2137).</summary>
    CreateTemplates: TCheckBox;
    TemplateFields: TEdit;
    /// <summary>„Issue anlegen …“ aus Exceptions und Absturzberichten (#2643).</summary>
    CreateFromCrash: TCheckBox;
    /// <summary>Hinweise zu einem Fehlerbericht im Dialog (#2646).</summary>
    CreateBugCheck: TCheckBox;
    /// <summary>Ähnliche Issues im Dialog (#3805).</summary>
    CreateDuplicates: TCheckBox;
  end;

  TAtlasTrackerQueriesPart = class(TAtlasTrackerSettingsPart)
  private
    FView: TAtlasTrackerQueriesView;
    FAnchor: TWinControl;
    /// <summary>Zeilen und Prüfungen der Abfragen.</summary>
    function Table: IAtlasTrackerQueryTable;
    /// <summary>Hilfe beim Tippen; nil ohne Haken oder ausgeschaltet.</summary>
    function Assist: IAtlasQueryAssist;
    /// <summary>Was der Dialog „Abfrage bearbeiten“ von außen braucht.</summary>
    function DialogServices: TAtlasQueryDialogServices;
    /// <summary>Tracker der gewählten Abfrage; False ohne Verbindung.</summary>
    function TargetOfRow(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Feld „Abfrage“ mit Hilfe beim Tippen anlegen (noch ohne Zeile).</summary>
    function NewQueryEdit: TAtlasQueryEdit;
    /// <summary>Überschrift und Liste der Abfragen anlegen.</summary>
    procedure BuildList;
    /// <summary>Felder der gewählten Abfrage anlegen.</summary>
    procedure BuildFields;
    /// <summary>Knöpfe Hinzufügen, Entfernen und Bearbeiten anlegen.</summary>
    procedure BuildButtons;
    /// <summary>Schalter der Klappliste und von „Issue anlegen …“ anlegen.</summary>
    procedure BuildSwitches;
    /// <summary>Hinweis zur Abfrage AQuery (etwa leer).</summary>
    function NoteText(const AQuery: TAtlasTrackerQuery): string;
    /// <summary>Liste der Abfragen aus der Tabelle füllen.</summary>
    procedure FillList;
    /// <summary>Felder aus der gewählten Zeile füllen.</summary>
    procedure FillFields;
    /// <summary>Hinweis und Zelle der gewählten Zeile nachziehen.</summary>
    procedure RowChanged;
    /// <summary>Wie RowChanged, wenn die Abfrage jetzt zu einem anderen Tracker oder Projekt gehört: Was zum Text
    /// gemeldet war, gilt nicht mehr.</summary>
    procedure TrackerChanged;
    /// <summary>Gewählte Zeile der Liste übernehmen.</summary>
    procedure SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Neuen Namen in die gewählte Abfrage übernehmen.</summary>
    procedure NameChange(Sender: TObject);
    /// <summary>Neuen Abfragetext übernehmen.</summary>
    procedure TextChange(Sender: TObject);
    /// <summary>Neue Verbindung übernehmen.</summary>
    procedure ConnectionChange(Sender: TObject);
    /// <summary>Neues Tracker-Projekt übernehmen.</summary>
    procedure ProjectChange(Sender: TObject);
    /// <summary>Neue Abfrage ohne Text anlegen.</summary>
    procedure AddClick(Sender: TObject);
    /// <summary>Gewählte Abfrage entfernen.</summary>
    procedure RemoveClick(Sender: TObject);
    /// <summary>Gewählte Abfrage im Dialog „Abfrage bearbeiten“ ändern.</summary>
    procedure EditClick(Sender: TObject);
  public
    /// <summary>Liste, Felder, Knöpfe und Schalter anlegen.</summary>
    procedure Build;
    /// <summary>Auswahl der Verbindungen, Tabelle und Felder neu.</summary>
    procedure Refresh;
    /// <summary>Steuerelemente des Teils.</summary>
    property View: TAtlasTrackerQueriesView read FView;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Shell.Texts,
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Providers.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTexts;

const
  cNameColumn = 130;
  cQueryColumn = 230;
  cConnectionColumn = 100;
  cProjectColumn = 100;
  cQueriesRow = 96;
  cAddWidth = 110;
  cEditWidth = 110;
  cQuerySubItem = 0;
  cConnectionSubItem = 1;
  cProjectSubItem = 2;

type
  TRows = TAtlasTrackerSettingsRows;

/// <summary>Bestimmt den Tracker, bei dem zu einer Abfrage gefragt wird.</summary>
function Plan: IAtlasTrackerSettingsPlan;
begin
  Result := TAtlasTrackerSettingsPlan.Create;
end;

{ TAtlasTrackerQueriesPart }

function TAtlasTrackerQueriesPart.Table: IAtlasTrackerQueryTable;
begin
  Result := FTables.Queries;
end;

function TAtlasTrackerQueriesPart.Assist: IAtlasQueryAssist;
begin
  Result := nil;
  if Assigned(FHooks.OnQueryAssist) then
  begin
    Result := FHooks.OnQueryAssist();
  end;
end;

function TAtlasTrackerQueriesPart.DialogServices: TAtlasQueryDialogServices;
begin
  Result := Default(TAtlasQueryDialogServices);
  Result.OnTest := FHooks.OnQueryTest;
  Result.Assist := Assist;
  Result.Texts := TAtlasTrackerSettingsTexts.Create;
  Result.Plan := Plan;
end;

function TAtlasTrackerQueriesPart.TargetOfRow(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := Plan.QueryTarget(FTables.Connections.Rows, Table.SelectedRow, ATarget);
end;

function TAtlasTrackerQueriesPart.NewQueryEdit: TAtlasQueryEdit;
begin
  Result := TAtlasQueryEdit.Create(FRows.Owner);
  Result.OnChange := TextChange;
  Result.OnTarget := TargetOfRow;
end;

procedure TAtlasTrackerQueriesPart.BuildList;
begin
  FRows.AddTitle(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueries));
  FAnchor := FRows.AddKeyedPanel(cQueriesRow, TAtlasTrackerSettingsKeys.cQueriesKey);
  // Wie die Verbindungen: die Zeilen erst mit Fenster (Refresh, auch aus WindowReady).
  FView.List := FRows.AddList(FAnchor, SelectItem);
  FRows.AddColumn(FView.List, TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Name), cNameColumn);
  FRows.AddColumn(FView.List, TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Query), cQueryColumn);
  FRows.AddColumn(FView.List, TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectConnection),
    cConnectionColumn);
  FRows.AddColumn(FView.List, TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectProject),
    cProjectColumn);
end;

procedure TAtlasTrackerQueriesPart.BuildFields;
begin
  FView.Name := FRows.NewEdit(NameChange);
  FRows.Attach(FRows.AddLabelled(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Name), FView.Name,
    TRows.cFieldWidth), FAnchor);
  FView.Text := NewQueryEdit;
  FRows.Attach(FRows.AddLabelled(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Query), FView.Text,
    TRows.cWideWidth), FAnchor);
  FView.Connection := TAtlasChoiceBox.Create(FRows.Owner);
  FView.Connection.OnChange := ConnectionChange;
  FRows.Attach(FRows.AddLabelled(TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectConnection),
    FView.Connection, TRows.cFieldWidth), FAnchor);
  FView.Project := FRows.NewEdit(ProjectChange);
  FRows.Attach(FRows.AddLabelled(TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectProject),
    FView.Project, TRows.cFieldWidth), FAnchor);
  // Grund, warum eine Zeile nicht gespeichert wird (Name doppelt, Abfrage fehlt), bzw. die Vorgabe ohne Zeilen;
  // in der Farbe des Textes, weil „keine Zeilen“ kein Fehler ist.
  FView.Note := FRows.AddNote(FAnchor);
  FView.Note.ParentFont := True;
end;

procedure TAtlasTrackerQueriesPart.BuildButtons;
var
  mPanel: TWinControl;
  mLeft: Integer;
begin
  mPanel := FRows.AddPanel(TRows.cButtonRow);
  mLeft := 0;
  FView.Add := FRows.AddButton(mPanel, mLeft, cAddWidth, TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectAdd),
    AddClick);
  Inc(mLeft, cAddWidth + TRows.cButtonGap);
  FView.Remove := FRows.AddButton(mPanel, mLeft, TRows.cButtonWidth,
    TAtlasStrings.Text(TAtlasTextId.SettingsIssuesConnectionRemove), RemoveClick);
  Inc(mLeft, TRows.cButtonWidth + TRows.cButtonGap);
  // Dialog mit Vorlagen und „Testen“ (#1263); auch Doppelklick auf eine Zeile.
  FView.Edit := FRows.AddButton(mPanel, mLeft, cEditWidth,
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryEdit), EditClick);
  FView.List.OnDblClick := EditClick;
  FRows.Attach(mPanel, FAnchor);
  FRows.AddHint(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueriesHint), FAnchor);
end;

procedure TAtlasTrackerQueriesPart.BuildSwitches;
begin
  FView.Picker := FRows.AddCheck('issues.queryPicker',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryPicker));
  FView.SavedQueries := FRows.AddCheck('issues.savedQueries',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSavedQueries));
  FView.CountsQueries := FRows.AddCheck('issues.counts.queries',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesCountsQueries));
  FView.QueryAssist := FRows.AddCheck('issues.queryAssist',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryAssist));
  // Tracker-Projekt frei wählen (#1927) und alle zusammen (#1928).
  FView.ProjectPicker := FRows.AddCheck('issues.projectPicker',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesProjectPicker));
  FView.AllProjects := FRows.AddCheck('issues.allProjects',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesAllProjects));
  FView.AllProjectsPerGroup := FRows.AddNumber('issues.allProjects.perGroup',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesAllProjectsPerGroup));
  FView.AllTogether := FRows.AddCheck('issues.allTogether',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesAllTogether));
  FView.SuggestPaths := FRows.AddCheck('issues.suggestPaths',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSuggestPaths));
  // „Issue anlegen …“ im Editor und bei Befunden (#1268).
  FView.CreateIssue := FRows.AddCheck('issues.create',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesCreate));
  FView.CreateIncludeCode := FRows.AddCheck('issues.create.includeCode',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesCreateIncludeCode));
  // Issue-Vorlagen von GitHub und ihre Vorbelegung (#2137).
  FView.CreateTemplates := FRows.AddCheck('issues.create.templates',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesCreateTemplates));
  FView.TemplateFields := FRows.AddText('issues.github.templateFields',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesGitHubTemplateFields));
  // Fehler-Issue aus Exceptions, Absturz- und Leckberichten (#2643).
  FView.CreateFromCrash := FRows.AddCheck('issues.create.fromCrash',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesCreateFromCrash));
  FView.CreateBugCheck := FRows.AddCheck('issues.create.bugCheck',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesCreateBugCheck));
  FView.CreateDuplicates := FRows.AddCheck('issues.create.duplicates',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesCreateDuplicates));
end;

function TAtlasTrackerQueriesPart.NoteText(const AQuery: TAtlasTrackerQuery): string;
begin
  case Table.NoteOf(AQuery) of
    TAtlasTrackerQueryNote.Empty:
      Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryEmpty);
    TAtlasTrackerQueryNote.ConnectionMissing:
      Result := TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.SettingsIssuesProjectConnectionMissing,
        [AQuery.Connection]);
  else
    Result := '';
  end;
end;

procedure TAtlasTrackerQueriesPart.FillList;
var
  mQuery: TAtlasTrackerQuery;
  mItem: TListItem;
begin
  FFilling := True;
  FView.List.Items.BeginUpdate;
  try
    FView.List.Items.Clear;
    for mQuery in Table.Items do
    begin
      mItem := FView.List.Items.Add;
      mItem.Caption := mQuery.Name;
      mItem.SubItems.Add(mQuery.Query);
      mItem.SubItems.Add(mQuery.Connection);
      mItem.SubItems.Add(mQuery.Project);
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

procedure TAtlasTrackerQueriesPart.FillFields;
var
  mQuery: TAtlasTrackerQuery;
  mEditable: Boolean;
begin
  mEditable := Table.Editable;
  mQuery := Table.SelectedRow;
  FFilling := True;
  try
    FView.Name.Text := mQuery.Name;
    FView.Text.Text := mQuery.Query;
    FView.Project.Text := mQuery.Project;
    FView.Connection.Choice := Table.ChoiceOf(mQuery.Connection);
  finally
    FFilling := False;
  end;
  // Je Zeile neu gefragt: Die Einstellung kann sich geändert haben, während die Seite offen ist.
  (FView.Text as TAtlasQueryEdit).Assist := Assist;
  FView.Note.Caption := '';
  if mEditable then
  begin
    FView.Note.Caption := NoteText(mQuery);
  end
  else if Length(Table.Items) = 0 then
  begin
    // Ohne eigene Zeilen gilt die Vorgabe je Anbieter.
    FView.Note.Caption := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueriesNone);
  end;
  FRows.Allow(FView.Name, mEditable);
  FRows.Allow(FView.Text, mEditable);
  FRows.Allow(FView.Connection, mEditable);
  FRows.Allow(FView.Project, mEditable);
  FRows.Allow(FView.Remove, mEditable);
  FRows.Allow(FView.Edit, mEditable);
end;

procedure TAtlasTrackerQueriesPart.RowChanged;
var
  mQuery: TAtlasTrackerQuery;
  mItem: TListItem;
begin
  mQuery := Table.SelectedRow;
  FView.Note.Caption := NoteText(mQuery);
  if not FRows.ListReady(FView.List) or (Table.Selected >= FView.List.Items.Count) then
  begin
    Exit;
  end;
  mItem := TAtlasListRows.FindRow(FView.List, Table.Selected);
  if mItem = nil then
  begin
    Exit;
  end;
  mItem.Caption := mQuery.Name;
  mItem.SubItems[cQuerySubItem] := mQuery.Query;
  mItem.SubItems[cConnectionSubItem] := mQuery.Connection;
  mItem.SubItems[cProjectSubItem] := mQuery.Project;
end;

procedure TAtlasTrackerQueriesPart.TrackerChanged;
begin
  (FView.Text as TAtlasQueryEdit).Forget;
  RowChanged;
end;

procedure TAtlasTrackerQueriesPart.SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  TakeSelection(Item, Selected, Table, FillFields);
end;

procedure TAtlasTrackerQueriesPart.NameChange(Sender: TObject);
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  // Die Klappliste unterscheidet die Abfragen am Namen.
  if not Table.SetName(Trim(FView.Name.Text)) then
  begin
    FView.Note.Caption := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.NameTaken);
    Exit;
  end;
  RowChanged;
end;

procedure TAtlasTrackerQueriesPart.TextChange(Sender: TObject);
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  Table.SetQuery(FView.Text.Text);
  RowChanged;
end;

procedure TAtlasTrackerQueriesPart.ConnectionChange(Sender: TObject);
begin
  if FFilling or not Table.SetConnection(FView.Connection.Choice) then
  begin
    Exit;
  end;
  TrackerChanged;
end;

procedure TAtlasTrackerQueriesPart.ProjectChange(Sender: TObject);
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  Table.SetProject(Trim(FView.Project.Text));
  TrackerChanged;
end;

procedure TAtlasTrackerQueriesPart.AddClick(Sender: TObject);
begin
  // Neue Zeile ohne Abfrage: gespeichert wird sie erst mit Abfrage.
  Table.Add(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryNew));
  Refresh;
  TRows.Focus(FView.Text);
end;

procedure TAtlasTrackerQueriesPart.RemoveClick(Sender: TObject);
begin
  RemoveSelected(Table, Refresh);
end;

procedure TAtlasTrackerQueriesPart.EditClick(Sender: TObject);
var
  mQuery: TAtlasTrackerQuery;
  mOk: Boolean;
begin
  if not Table.Editable then
  begin
    Exit;
  end;
  mQuery := Table.SelectedRow;
  if Assigned(FHooks.OnQueryEdit) then
  begin
    mOk := FHooks.OnQueryEdit(mQuery, FTables.Connections.Rows, Table.Taken);
  end
  else
  begin
    mOk := TAtlasTrackerQueryDialog.Execute(mQuery, FTables.Connections.Rows, Table.Taken, DialogServices);
  end;
  if mOk then
  begin
    Table.Replace(mQuery);
    Refresh;
  end;
end;

procedure TAtlasTrackerQueriesPart.Build;
begin
  BuildList;
  BuildFields;
  BuildButtons;
  BuildSwitches;
end;

procedure TAtlasTrackerQueriesPart.Refresh;
begin
  if FView.List = nil then
  begin
    Exit;
  end;
  // Auswahl: „(alle)“, dann die Verbindungen mit Namen (wie bei den Projekten).
  FFilling := True;
  try
    FView.Connection.SetChoices(TArray<string>.Create(
      TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.AnyConnection)) + Table.Choices);
  finally
    FFilling := False;
  end;
  if FRows.ListReady(FView.List) then
  begin
    FillList;
  end;
  FillFields;
end;

end.
