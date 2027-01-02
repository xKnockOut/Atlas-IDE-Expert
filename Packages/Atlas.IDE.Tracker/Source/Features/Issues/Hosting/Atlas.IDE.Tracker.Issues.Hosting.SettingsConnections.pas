/// <summary>Tabelle Verbindungen der Seite Issue-Tracker: Name, Anbieter, Adresse, Token, Zustand und Knöpfe.</summary>
/// <remarks>
/// Tabelle Verbindungen der Seite Issue-Tracker (#1260): Name,
/// Anbieter, Adresse und Zustand des Tokens, darunter die gewählte Zeile mit
/// Zustand und Zuständigkeit je Verbindung (#1266) und die Knöpfe. Die Zeilen
/// und alle Prüfungen hält TAtlasTrackerConnectionTable; hier steht nur, was
/// die Oberfläche zeigt. Nach jeder Änderung der Verbindungen meldet OnChanged,
/// damit Projekte und Abfragen ihre Auswahl neu aufbauen.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsConnections;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Tracker.Issues.Hosting.ValueBox,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables;

type
  /// <summary>Steuerelemente der Tabelle Verbindungen.</summary>
  TAtlasTrackerConnectionsView = record
    List: TListView;
    Name: TEdit;
    Provider: TAtlasChoiceBox;
    Url: TEdit;
    Note: TLabel;
    StateField: TAtlasValueBox;
    AssigneeField: TAtlasValueBox;
    StartState: TAtlasValueBox;
    EndStates: TEdit;
    EndFields: TEdit;
    /// <summary>Prüfzustände der Verbindung (#2126).</summary>
    ReviewStates: TEdit;
    /// <summary>Zeilen von Zustandsfeld und Benutzerfeld: nur bei Anbietern mit Feldern sichtbar.</summary>
    StateRow: TWinControl;
    AssigneeRow: TWinControl;
    Add: TButton;
    Remove: TButton;
    Token: TButton;
    Check: TButton;
  end;

  TAtlasTrackerConnectionsPart = class(TAtlasTrackerSettingsPart)
  private
    FView: TAtlasTrackerConnectionsView;
    /// <summary>Zeile mit der Tabelle; an ihr hängen Felder und Knöpfe darunter.</summary>
    FAnchor: TWinControl;
    /// <summary>Meldet jede Änderung der Verbindungen an Projekte und Abfragen.</summary>
    FOnChanged: TAtlasTrackerTableChanged;
    /// <summary>Zeilen und Prüfungen der Verbindungen.</summary>
    function Table: IAtlasTrackerConnectionTable;
    /// <summary>Überschrift und Liste der Verbindungen anlegen.</summary>
    procedure BuildList;
    /// <summary>Felder der gewählten Verbindung (Name, Anbieter, Adresse) anlegen.</summary>
    procedure BuildFields;
    /// <summary>Felder je Verbindung anlegen: Zustands- und Benutzerfeld, Zustände beim Beginnen und Beenden, Felder,
    /// Prüfzustände.</summary>
    procedure BuildWorkflow;
    /// <summary>Knöpfe Hinzufügen, Entfernen, Token und Prüfen anlegen.</summary>
    procedure BuildButtons;
    /// <summary>Zustand des Tokens der Verbindung AConnection als Text (wird geprüft, hinterlegt, fehlt).</summary>
    function StateText(const AConnection: TAtlasTrackerConnection): string;
    /// <summary>Text zum Stand des Tokens AStatus.</summary>
    class function TokenText(const AStatus: TAtlasTrackerTokenStatus): string; static;
    /// <summary>Name der Verbindung in der Liste; Verbindungen aus der Teamdatei mit Hinweis.</summary>
    class function RowCaption(const AConnection: TAtlasTrackerConnection): string; static;
    /// <summary>Liste der Verbindungen aus der Tabelle füllen.</summary>
    procedure FillList;
    /// <summary>Felder aus der gewählten Zeile füllen.</summary>
    procedure FillFields;
    /// <summary>Werte der Verbindung AConnection in die Felder setzen.</summary>
    procedure ShowValues(const AConnection: TAtlasTrackerConnection);
    /// <summary>Vorschläge anbieten, die zur gewählten Verbindung geladen sind.</summary>
    procedure OfferValues;
    /// <summary>Felder nach der gewählten Zeile freigeben bzw. sperren.</summary>
    procedure AllowFields;
    /// <summary>Zeilen Zustands- und Benutzerfeld nur zeigen, wenn der Anbieter der gewählten Zeile Felder
    /// nutzt.</summary>
    procedure ShowFields;
    /// <summary>Hat die Liste ein Fenster und eine Zeile zur gewählten Verbindung?</summary>
    function ItemReady: Boolean;
    /// <summary>Gewählte Zeile der Liste übernehmen.</summary>
    procedure SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Neuen Namen in die gewählte Verbindung übernehmen.</summary>
    procedure NameChange(Sender: TObject);
    /// <summary>Neuen Anbieter in die gewählte Verbindung übernehmen.</summary>
    procedure ProviderChange(Sender: TObject);
    /// <summary>Neue Adresse übernehmen; ungültige Adressen werden mit Grund abgewiesen.</summary>
    procedure UrlChange(Sender: TObject);
    /// <summary>Felder zu Zustand, Zuständigkeit, Zuständen und Prüfzuständen in die gewählte Verbindung
    /// übernehmen.</summary>
    procedure WorkflowChange(Sender: TObject);
    /// <summary>Neue Verbindung ohne Adresse anlegen.</summary>
    procedure AddClick(Sender: TObject);
    /// <summary>Gewählte Verbindung entfernen.</summary>
    procedure RemoveClick(Sender: TObject);
    /// <summary>Token der gewählten Verbindung über den Haken OnToken hinterlegen.</summary>
    procedure TokenClick(Sender: TObject);
    /// <summary>Verbindung der gewählten Zeile über den Haken OnCheck prüfen.</summary>
    procedure CheckClick(Sender: TObject);
  public
    /// <summary>Teil über Zeilen, Haken und Tabellen; AOnChanged meldet jede Änderung der Verbindungen.</summary>
    constructor Create(ARows: TAtlasTrackerSettingsRows; AHooks: TAtlasTrackerSettingsHooks;
      const ATables: IAtlasTrackerSettingsTables; AOnChanged: TAtlasTrackerTableChanged);
    /// <summary>Liste, Felder, Klapplisten und Knöpfe anlegen.</summary>
    procedure Build;
    /// <summary>Verbindungen aus der .atlas holen, Tabelle und Felder neu; meldet OnChanged.</summary>
    procedure Refresh;
    /// <summary>Anbieter der Auswahl haben sich geändert.</summary>
    procedure ProvidersChanged;
    /// <summary>Werte der Verbindung AConnection: Vorschläge für Zustandsfeld, Benutzerfeld und Startzustand
    /// (#1266), solange sie gewählt ist.</summary>
    procedure ValuesLoaded(const AConnection: string; const AValues: TAtlasTrackerValueSet);
    /// <summary>Steuerelemente des Teils.</summary>
    property View: TAtlasTrackerConnectionsView read FView;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsTexts,
  Atlas.Text.Lists;

const
  cNameColumn = 110;
  cProviderColumn = 80;
  cUrlColumn = 200;
  cTokenColumn = 170;
  cProviderSubItem = 0;
  cUrlSubItem = 1;
  cStateSubItem = 2;
  cTimeFormat = 'hh:nn';

type
  TRows = TAtlasTrackerSettingsRows;

{ TAtlasTrackerConnectionsPart }

constructor TAtlasTrackerConnectionsPart.Create(ARows: TAtlasTrackerSettingsRows; AHooks: TAtlasTrackerSettingsHooks;
  const ATables: IAtlasTrackerSettingsTables; AOnChanged: TAtlasTrackerTableChanged);
begin
  inherited Create(ARows, AHooks, ATables);
  FOnChanged := AOnChanged;
end;

function TAtlasTrackerConnectionsPart.Table: IAtlasTrackerConnectionTable;
begin
  Result := FTables.Connections;
end;

procedure TAtlasTrackerConnectionsPart.BuildList;
begin
  FRows.AddTitle(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnections));
  FAnchor := FRows.AddKeyedPanel(TRows.cListRow, TAtlasTrackerSettingsKeys.cConnectionsKey);
  // Die Zeilen brauchen ein Fenster: Refresh füllt sie (auch aus WindowReady).
  FView.List := FRows.AddList(FAnchor, SelectItem);
  FRows.AddColumn(FView.List, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionName),
    cNameColumn);
  FRows.AddColumn(FView.List, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionProvider),
    cProviderColumn);
  FRows.AddColumn(FView.List, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionUrl),
    cUrlColumn);
  FRows.AddColumn(FView.List, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionToken),
    cTokenColumn);
end;

procedure TAtlasTrackerConnectionsPart.BuildFields;
begin
  FView.Name := FRows.NewEdit(NameChange);
  FRows.Attach(FRows.AddLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionName),
    FView.Name, TRows.cFieldWidth), FAnchor);
  FView.Provider := TAtlasChoiceBox.Create(FRows.Owner);
  FView.Provider.SetChoices(Table.ProviderCaptions);
  FView.Provider.OnChange := ProviderChange;
  FRows.Attach(FRows.AddLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionProvider),
    FView.Provider, TRows.cFieldWidth), FAnchor);
  FView.Url := FRows.NewEdit(UrlChange);
  FRows.Attach(FRows.AddLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionUrl),
    FView.Url, TRows.cWideWidth), FAnchor);
  // Grund, warum eine Eingabe nicht übernommen wird (nur https, Name vergeben …).
  FView.Note := FRows.AddNote(FAnchor);
end;

procedure TAtlasTrackerConnectionsPart.BuildWorkflow;

  function AddBox(AId: TAtlasOptionsTextId; out ARow: TWinControl): TAtlasValueBox;
  begin
    Result := TAtlasValueBox.Create(FRows.Owner);
    Result.OnChange := WorkflowChange;
    ARow := FRows.AddLabelled(TAtlasOptionsStrings.Text(AId), Result, TRows.cFieldWidth);
    FRows.Attach(ARow, FAnchor);
  end;

var
  mRow: TWinControl;
begin
  // Zustand und Zuständigkeit je Verbindung (#1266); leer gilt „Zustand im Tracker“ weiter unten.
  FView.StateField := AddBox(TAtlasOptionsTextId.SettingsIssuesConnectionStateField, FView.StateRow);
  FView.AssigneeField := AddBox(TAtlasOptionsTextId.SettingsIssuesConnectionAssigneeField, FView.AssigneeRow);
  FView.StartState := AddBox(TAtlasOptionsTextId.SettingsIssuesConnectionStartState, mRow);
  FView.EndStates := FRows.NewEdit(WorkflowChange);
  FRows.Attach(FRows.AddLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionEndStates),
    FView.EndStates, TRows.cWideWidth), FAnchor);
  // Felder im Beenden-Dialog (#2123); leer gilt issues.endFields.
  FView.EndFields := FRows.NewEdit(WorkflowChange);
  FRows.Attach(FRows.AddLabelled(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionEndFields),
    FView.EndFields, TRows.cWideWidth), FAnchor);
  FView.ReviewStates := FRows.NewEdit(WorkflowChange);
  FRows.Attach(FRows.AddLabelled(
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionReviewStates), FView.ReviewStates,
    TRows.cWideWidth), FAnchor);
  FRows.AddHint(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionStatesHint), FAnchor);
end;

procedure TAtlasTrackerConnectionsPart.BuildButtons;
var
  mPanel: TWinControl;
  mLeft: Integer;
begin
  mPanel := FRows.AddPanel(TRows.cButtonRow);
  mLeft := 0;
  FView.Add := FRows.AddButton(mPanel, mLeft, TRows.cButtonWidth,
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionAdd), AddClick);
  Inc(mLeft, TRows.cButtonWidth + TRows.cButtonGap);
  FView.Remove := FRows.AddButton(mPanel, mLeft, TRows.cButtonWidth,
    TAtlasStrings.Text(TAtlasTextId.SettingsIssuesConnectionRemove), RemoveClick);
  Inc(mLeft, TRows.cButtonWidth + TRows.cButtonGap);
  FView.Token := FRows.AddButton(mPanel, mLeft, TRows.cWideButtonWidth,
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionEnterToken), TokenClick);
  Inc(mLeft, TRows.cWideButtonWidth + TRows.cButtonGap);
  FView.Check := FRows.AddButton(mPanel, mLeft, TRows.cWideButtonWidth,
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionCheck), CheckClick);
  FRows.Attach(mPanel, FAnchor);
  FRows.AddHint(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionsHint), FAnchor);
end;

function TAtlasTrackerConnectionsPart.StateText(const AConnection: TAtlasTrackerConnection): string;
var
  mStatus: TAtlasTrackerTokenStatus;
begin
  if Table.Checking(AConnection) then
  begin
    Exit(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTokenChecking));
  end;
  mStatus := TAtlasTrackerTokenStatus.Stored(False);
  if Assigned(FHooks.OnState) and (AConnection.Target.Server <> '') then
  begin
    mStatus := FHooks.OnState(AConnection);
  end;
  Result := TokenText(mStatus);
end;

class function TAtlasTrackerConnectionsPart.TokenText(const AStatus: TAtlasTrackerTokenStatus): string;
begin
  case AStatus.State of
    TAtlasTrackerTokenState.Saved:
      Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTokenSaved);
    TAtlasTrackerTokenState.Verified:
      Result := TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.TrackerTokenVerified,
        [FormatDateTime(cTimeFormat, AStatus.CheckedAt, FormatSettings)]);
    TAtlasTrackerTokenState.Rejected:
      Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTokenRejected);
    TAtlasTrackerTokenState.Unreachable:
      Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTokenUnreachable);
    TAtlasTrackerTokenState.Unexpected:
      Result := TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.TrackerTokenUnexpectedStatus, [AStatus.HttpStatus]);
  else
    Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTokenMissing);
  end;
  if (AStatus.State = TAtlasTrackerTokenState.Unexpected) and (AStatus.HttpStatus <= 0) then
  begin
    Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTokenUnexpected);
  end;
end;

class function TAtlasTrackerConnectionsPart.RowCaption(const AConnection: TAtlasTrackerConnection): string;
begin
  Result := AConnection.Name;
  if AConnection.ReadOnly then
  begin
    Result := TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.SettingsIssuesConnectionTeam, [AConnection.Name]);
  end;
end;

procedure TAtlasTrackerConnectionsPart.FillList;
var
  mRow: TAtlasTrackerConnection;
  mItem: TListItem;
begin
  FFilling := True;
  FView.List.Items.BeginUpdate;
  try
    FView.List.Items.Clear;
    for mRow in Table.Rows do
    begin
      mItem := FView.List.Items.Add;
      mItem.Caption := RowCaption(mRow);
      mItem.SubItems.Add(Table.ProviderCaption(mRow.Provider));
      mItem.SubItems.Add(mRow.Url);
      mItem.SubItems.Add(StateText(mRow));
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

procedure TAtlasTrackerConnectionsPart.FillFields;
var
  mRow: TAtlasTrackerConnection;
begin
  mRow := Table.SelectedRow;
  FFilling := True;
  try
    ShowValues(mRow);
  finally
    FFilling := False;
  end;
  FView.Note.Caption := '';
  if Table.HasSelection and not Table.Editable then
  begin
    FView.Note.Caption := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionReadOnly);
  end
  else if Table.Editable and (mRow.Url = '') then
  begin
    FView.Note.Caption := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionUrlEmpty);
  end;
  AllowFields;
  ShowFields;
  OfferValues;
end;

procedure TAtlasTrackerConnectionsPart.OfferValues;
var
  mValues: TAtlasTrackerValueSet;
begin
  mValues := LoadedOf(Table.SelectedRow.Name);
  FView.StateField.SetValues(mValues.StateFields);
  FView.AssigneeField.SetValues(mValues.UserFields);
  FView.StartState.SetValues(mValues.States);
end;

procedure TAtlasTrackerConnectionsPart.ShowValues(const AConnection: TAtlasTrackerConnection);
begin
  FView.Name.Text := AConnection.Name;
  FView.Url.Text := AConnection.Url;
  FView.Provider.Choice := Table.ProviderIndex(AConnection.Provider);
  FView.StateField.Value := AConnection.StateField;
  FView.AssigneeField.Value := AConnection.AssigneeField;
  FView.StartState.Value := AConnection.StartState;
  FView.EndStates.Text := TTextLists.Join(AConnection.EndStates);
  FView.EndFields.Text := TTextLists.Join(AConnection.EndFields);
  FView.ReviewStates.Text := TTextLists.Join(AConnection.ReviewStates);
end;

procedure TAtlasTrackerConnectionsPart.AllowFields;
var
  mEditable, mHasUrl: Boolean;
begin
  mEditable := Table.Editable;
  mHasUrl := Table.HasSelection and (Table.SelectedRow.Url <> '');
  FRows.Allow(FView.Name, mEditable);
  FRows.Allow(FView.Provider, mEditable);
  FRows.Allow(FView.Url, mEditable);
  FRows.Allow(FView.StateField, mEditable);
  FRows.Allow(FView.AssigneeField, mEditable);
  FRows.Allow(FView.StartState, mEditable);
  FRows.Allow(FView.EndStates, mEditable);
  FRows.Allow(FView.EndFields, mEditable);
  FRows.Allow(FView.ReviewStates, mEditable);
  FRows.Allow(FView.Remove, mEditable);
  // Token und Prüfung auch für die Verbindung aus der .atlas, nicht ohne gültige Adresse.
  FRows.Allow(FView.Token, mHasUrl and Assigned(FHooks.OnToken));
  FRows.Allow(FView.Check, mHasUrl and Assigned(FHooks.OnCheck));
end;

procedure TAtlasTrackerConnectionsPart.ShowFields;
var
  mShown: Boolean;

  // alTop ordnet eine wieder gezeigte Zeile nach ihrem alten Top ein: knapp über „Beim Beginnen“ stellen, damit
  // die Reihenfolge Zustandsfeld, Benutzerfeld, Beim Beginnen bleibt.
  procedure ShowAbove(ARow: TWinControl);
  begin
    if mShown and not ARow.Visible then
    begin
      ARow.Top := FView.StartState.Parent.Top - 1;
    end;
    ARow.Visible := mShown;
  end;

begin
  mShown := True;
  if Table.HasSelection then
  begin
    mShown := Table.SelectedRow.UsesFields;
  end;
  ShowAbove(FView.StateRow);
  ShowAbove(FView.AssigneeRow);
end;

function TAtlasTrackerConnectionsPart.ItemReady: Boolean;
begin
  Result := FRows.ListReady(FView.List) and (Table.Selected < FView.List.Items.Count);
end;

procedure TAtlasTrackerConnectionsPart.SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  TakeSelection(Item, Selected, Table, FillFields);
end;

procedure TAtlasTrackerConnectionsPart.NameChange(Sender: TObject);
var
  mName, mOld: string;
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  mName := Trim(FView.Name.Text);
  if Table.NameTaken(mName) then
  begin
    FView.Note.Caption := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionNameTaken);
    Exit;
  end;
  FView.Note.Caption := '';
  // Projekte und Abfragen verweisen per Name: umbenennen statt sie ins Leere zeigen zu lassen (#1261, #1262).
  mOld := Table.Rename(mName);
  FTables.ConnectionRenamed(mOld, mName);
  if ItemReady then
  begin
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, 0, mName);
  end;
  FOnChanged;
end;

procedure TAtlasTrackerConnectionsPart.ProviderChange(Sender: TObject);
begin
  if FFilling or not Table.SetProvider(FView.Provider.Choice) then
  begin
    Exit;
  end;
  ShowFields;
  if ItemReady then
  begin
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, cProviderSubItem + 1,
      Table.ProviderCaption(Table.SelectedRow.Provider));
  end;
  // Was ein Projekt einstellen kann, hängt am Anbieter seiner Verbindung.
  FOnChanged;
end;

procedure TAtlasTrackerConnectionsPart.UrlChange(Sender: TObject);
const
  cUrlTexts: array[TAtlasTrackerUrlCheck] of TAtlasOptionsTextId = (TAtlasOptionsTextId.SettingsIssuesConnectionUrl,
    TAtlasOptionsTextId.SettingsIssuesConnectionUrlEmpty, TAtlasOptionsTextId.SettingsIssuesConnectionUrlHttps,
    TAtlasOptionsTextId.SettingsIssuesConnectionUrlUser, TAtlasOptionsTextId.SettingsIssuesConnectionUrlInvalid);
var
  mCheck: TAtlasTrackerUrlCheck;
begin
  if FFilling or not Table.Editable then
  begin
    Exit;
  end;
  // Nur gültige Adressen übernehmen: http oder ein Benutzer in der Adresse werden abgewiesen, mit Grund.
  mCheck := Table.SetUrl(FView.Url.Text);
  if mCheck <> TAtlasTrackerUrlCheck.Valid then
  begin
    FView.Note.Caption := TAtlasOptionsStrings.Text(cUrlTexts[mCheck]);
    Exit;
  end;
  FView.Note.Caption := '';
  if ItemReady then
  begin
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, cUrlSubItem + 1, Table.SelectedRow.Url);
    TAtlasListRows.SetRowCell(FView.List, Table.Selected, cStateSubItem + 1, StateText(Table.SelectedRow));
  end;
  FRows.Allow(FView.Token, Assigned(FHooks.OnToken));
  FRows.Allow(FView.Check, Assigned(FHooks.OnCheck));
end;

procedure TAtlasTrackerConnectionsPart.WorkflowChange(Sender: TObject);
begin
  if FFilling then
  begin
    Exit;
  end;
  Table.SetWorkflow(FView.StateField.Value, FView.AssigneeField.Value, FView.StartState.Value,
    FView.EndStates.Text, FView.EndFields.Text);
  Table.SetReviewStates(FView.ReviewStates.Text);
end;

procedure TAtlasTrackerConnectionsPart.AddClick(Sender: TObject);
begin
  // Neue Zeile ohne Adresse: gespeichert wird sie erst mit gültiger Adresse.
  Table.Add(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesConnectionNew));
  Refresh;
  TRows.Focus(FView.Name);
end;

procedure TAtlasTrackerConnectionsPart.RemoveClick(Sender: TObject);
var
  mConnection: TAtlasTrackerConnection;
begin
  if not Table.Editable then
  begin
    Exit;
  end;
  mConnection := Table.SelectedRow;
  // Die Rückfrage zum Token (Anmeldespeicher) stellt die IDE; die Zeile geht in jedem Fall.
  if Assigned(FHooks.OnRemove) and (mConnection.Target.Server <> '') then
  begin
    FHooks.OnRemove(mConnection);
  end;
  Table.Remove;
  Refresh;
end;

procedure TAtlasTrackerConnectionsPart.TokenClick(Sender: TObject);
begin
  if Assigned(FHooks.OnToken) and Table.HasSelection then
  begin
    FHooks.OnToken(Table.SelectedRow);
    Refresh;
  end;
end;

procedure TAtlasTrackerConnectionsPart.CheckClick(Sender: TObject);
var
  mConnection: TAtlasTrackerConnection;
begin
  if Assigned(FHooks.OnCheck) and Table.StartCheck(mConnection) then
  begin
    Refresh;
    FHooks.OnCheck(mConnection);
  end;
end;

procedure TAtlasTrackerConnectionsPart.Build;
begin
  BuildList;
  BuildFields;
  BuildWorkflow;
  BuildButtons;
end;

procedure TAtlasTrackerConnectionsPart.Refresh;
begin
  if FView.List = nil then
  begin
    Exit;
  end;
  if Assigned(FHooks.OnTeam) then
  begin
    Table.SetTeam(FHooks.OnTeam());
  end
  else
  begin
    Table.SetTeam(nil);
  end;
  // Wie die Liste der Favoriten: ohne Fenster folgt das in WindowReady.
  if FRows.ListReady(FView.List) then
  begin
    FillList;
  end;
  FillFields;
  FTables.ShareNames;
  FOnChanged;
end;

procedure TAtlasTrackerConnectionsPart.ProvidersChanged;
begin
  if FView.Provider <> nil then
  begin
    FView.Provider.SetChoices(Table.ProviderCaptions);
  end;
  Refresh;
end;

procedure TAtlasTrackerConnectionsPart.ValuesLoaded(const AConnection: string; const AValues: TAtlasTrackerValueSet);
begin
  KeepLoaded(AConnection, AValues);
  OfferValues;
end;

end.
