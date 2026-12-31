/// <summary>Tabellen der Seite Issue-Tracker im Optionsdialog ohne VCL: Zeilen, Auswahl und Prüfungen beim
/// Bearbeiten.</summary>
/// <remarks>
/// Tabellen der Seite Issue-Tracker im Optionsdialog (#1455), ohne VCL: Zeilen,
/// gewählte Zeile und alles, was beim Bearbeiten geprüft wird. Die Oberfläche
/// (Atlas.IDE.Tracker.Shell.Settings*) zeigt nur, was diese Klassen sagen.
/// - TAtlasTrackerConnectionTable: Verbindungen (#1260), persönliche zuerst,
///   dahinter die aus der .atlas (schreibgeschützt); Anbieter, laufende
///   Prüfungen, Werte für Zustand und Zuständigkeit (#1266).
/// - TAtlasTrackerProjectTable: Zuordnung Delphi-Projekt → Tracker-Projekt
///   (#1261) mit dem Kontext der IDE (aktives Projekt, .groupproj, .atlas).
/// - TAtlasTrackerQueryTable: benannte Abfragen (#1262).
/// - TAtlasTrackerSnippetTable: Textbausteine für Kommentare (#1278).
/// Projekte und Abfragen verweisen per Name auf eine Verbindung; die Namen zur
/// Auswahl gibt TAtlasTrackerConnectionTable.Names, beim Umbenennen zieht
/// RenameConnection die Verweise nach. Gespeichert werden nur vollständige
/// Zeilen (ToJson). TAtlasTrackerSettingsTables hält die vier Tabellen und liest
/// bzw. schreibt sie unter ihren Schlüsseln (issues.connections …). Auch eigene
/// Kacheln der Willkommensseite (#3807, welcomePage.widgets.items) verweisen per
/// Name; sie zeigt eine andere Seite, darum zieht SaveTiles sie erst beim
/// Speichern nach.</remarks>
unit Atlas.IDE.Tracker.Issues.SettingsTables;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Projects,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables;

type
  /// <summary>Verbindungen der Seite: persönliche (gespeichert) und die aus der .atlas.</summary>
  TAtlasTrackerConnectionTable = class(TInterfacedObject, IAtlasTrackerConnectionTable)
  private
    FItems: TArray<TAtlasTrackerConnection>;
    FTeam: TArray<TAtlasTrackerConnection>;
    FSelected: Integer;
    FProviderNames: TArray<string>;
    FProviderCaptions: TArray<string>;
    /// <summary>Server (CredentialTarget), deren Prüfung läuft.</summary>
    FChecking: TArray<string>;
    /// <summary>Auswahl auf die letzte Zeile begrenzen.</summary>
    procedure Clamp;
    /// <summary>Liefert Items.</summary>
    function GetItems: TArray<TAtlasTrackerConnection>;
    /// <summary>Liefert Selected.</summary>
    function GetSelected: Integer;
    /// <summary>Liefert ProviderCaptions.</summary>
    function GetProviderCaptions: TArray<string>;
  public
    /// <summary>Leere Tabelle ohne Auswahl.</summary>
    constructor Create;
    /// <inheritdoc/>
    procedure Load(const AJson: string);
    /// <inheritdoc/>
    function ToJson: string;
    /// <inheritdoc/>
    function Rows: TArray<TAtlasTrackerConnection>;
    /// <inheritdoc/>
    procedure SetTeam(const ATeam: TArray<TAtlasTrackerConnection>);
    /// <inheritdoc/>
    function SetProviders(const ANames, ACaptions: TArray<string>): Boolean;
    /// <inheritdoc/>
    function ProviderCaption(const AName: string): string;
    /// <inheritdoc/>
    function ProviderIndex(const AName: string): Integer;
    /// <inheritdoc/>
    procedure Select(AIndex: Integer);
    /// <inheritdoc/>
    function HasSelection: Boolean;
    /// <inheritdoc/>
    function Editable: Boolean;
    /// <inheritdoc/>
    function SelectedRow: TAtlasTrackerConnection;
    /// <inheritdoc/>
    function Names: TArray<string>;
    /// <inheritdoc/>
    function NameTaken(const AName: string): Boolean;
    /// <inheritdoc/>
    function UsesFields(const AName: string): Boolean;
    /// <inheritdoc/>
    function Rename(const AName: string): string;
    /// <inheritdoc/>
    function SetProvider(AChoice: Integer): Boolean;
    /// <inheritdoc/>
    function SetUrl(const AUrl: string): TAtlasTrackerUrlCheck;
    /// <inheritdoc/>
    procedure SetWorkflow(const AStateField, AAssigneeField, AStartState, AEndStates, AEndFields: string);
    /// <inheritdoc/>
    procedure SetReviewStates(const AReviewStates: string);
    /// <inheritdoc/>
    procedure Add(const ABaseName: string);
    /// <inheritdoc/>
    function Remove: TAtlasTrackerConnection;
    /// <inheritdoc/>
    function Checking(const AConnection: TAtlasTrackerConnection): Boolean;
    /// <inheritdoc/>
    function StartCheck(out AConnection: TAtlasTrackerConnection): Boolean;
    /// <inheritdoc/>
    procedure CheckDone(const AConnection: TAtlasTrackerConnection; const ALanguage: string);
    /// <inheritdoc/>
    function ValuesConnection(out AConnection: TAtlasTrackerConnection): Boolean;
    /// <summary>Eigene Verbindungen.</summary>
    property Items: TArray<TAtlasTrackerConnection> read FItems;
    /// <summary>Index der gewählten Zeile.</summary>
    property Selected: Integer read FSelected;
    /// <summary>Anzeigenamen der Anbieter.</summary>
    property ProviderCaptions: TArray<string> read FProviderCaptions;
  end;

  /// <summary>Zuordnung Delphi-Projekt → Tracker-Projekt (#1261).</summary>
  TAtlasTrackerProjectTable = class(TInterfacedObject, IAtlasTrackerProjectTable)
  private
    FItems: TArray<TAtlasTrackerProjectMapping>;
    FContext: TAtlasTrackerProjectContext;
    FChoices: TArray<string>;
    FSelected: Integer;
    /// <summary>Auswahl auf die letzte Zeile begrenzen.</summary>
    procedure Clamp;
    /// <summary>Liefert Items.</summary>
    function GetItems: TArray<TAtlasTrackerProjectMapping>;
    /// <summary>Liefert Context.</summary>
    function GetContext: TAtlasTrackerProjectContext;
    /// <summary>Liefert Choices.</summary>
    function GetChoices: TArray<string>;
    /// <summary>Liefert Selected.</summary>
    function GetSelected: Integer;
  public
    /// <summary>Leere Tabelle ohne Auswahl.</summary>
    constructor Create;
    /// <inheritdoc/>
    procedure Load(const AJson: string);
    /// <inheritdoc/>
    function ToJson: string;
    /// <inheritdoc/>
    function Rows: TArray<TAtlasTrackerProjectMapping>;
    /// <inheritdoc/>
    procedure SetContext(const AContext: TAtlasTrackerProjectContext);
    /// <inheritdoc/>
    procedure SetChoices(const ANames: TArray<string>);
    /// <inheritdoc/>
    procedure Select(AIndex: Integer);
    /// <inheritdoc/>
    function HasSelection: Boolean;
    /// <inheritdoc/>
    function Editable: Boolean;
    /// <inheritdoc/>
    function SelectedRow: TAtlasTrackerProjectMapping;
    /// <inheritdoc/>
    function Covered(const AMapping: TAtlasTrackerProjectMapping): Boolean;
    /// <inheritdoc/>
    function SourceOf(const AMapping: TAtlasTrackerProjectMapping): TAtlasTrackerProjectSource;
    /// <inheritdoc/>
    function NoteOf(const AMapping: TAtlasTrackerProjectMapping): TAtlasTrackerProjectNote;
    /// <inheritdoc/>
    function ChoiceOf(const AConnection: string): Integer;
    /// <inheritdoc/>
    function SetMatch(const AMatch: string): Boolean;
    /// <inheritdoc/>
    function SetConnection(AChoice: Integer): Boolean;
    /// <inheritdoc/>
    procedure SetProject(const AProject: string);
    /// <inheritdoc/>
    procedure SetPaths(const APaths: TArray<string>);
    /// <inheritdoc/>
    procedure SetCommentVisibility(const AGroup: string);
    /// <inheritdoc/>
    procedure SetVersionField(const AField: string);
    /// <inheritdoc/>
    function Add(const AMatch: string): Boolean;
    /// <inheritdoc/>
    procedure Remove;
    /// <inheritdoc/>
    procedure RenameConnection(const AOld, ANew: string);
    /// <inheritdoc/>
    function CurrentMatch: string;
    /// <summary>Eigene Zuordnungen.</summary>
    property Items: TArray<TAtlasTrackerProjectMapping> read FItems;
    /// <summary>Aktueller Projektkontext.</summary>
    property Context: TAtlasTrackerProjectContext read FContext;
    /// <summary>Namen der wählbaren Verbindungen.</summary>
    property Choices: TArray<string> read FChoices;
    /// <summary>Index der gewählten Zeile.</summary>
    property Selected: Integer read FSelected;
  end;

  /// <summary>Benannte Abfragen (#1262). Auswahl der Verbindung: 0 = „(alle)“, dann die Namen.</summary>
  TAtlasTrackerQueryTable = class(TInterfacedObject, IAtlasTrackerQueryTable)
  private
    FItems: TArray<TAtlasTrackerQuery>;
    FChoices: TArray<string>;
    FSelected: Integer;
    /// <summary>Auswahl auf die letzte Zeile begrenzen.</summary>
    procedure Clamp;
    /// <summary>Liefert Items.</summary>
    function GetItems: TArray<TAtlasTrackerQuery>;
    /// <summary>Liefert Choices.</summary>
    function GetChoices: TArray<string>;
    /// <summary>Liefert Selected.</summary>
    function GetSelected: Integer;
  public
    /// <summary>Leere Tabelle ohne Auswahl.</summary>
    constructor Create;
    /// <inheritdoc/>
    procedure Load(const AJson: string);
    /// <inheritdoc/>
    function ToJson: string;
    /// <inheritdoc/>
    procedure SetChoices(const ANames: TArray<string>);
    /// <inheritdoc/>
    procedure Select(AIndex: Integer);
    /// <inheritdoc/>
    function Editable: Boolean;
    /// <inheritdoc/>
    function SelectedRow: TAtlasTrackerQuery;
    /// <inheritdoc/>
    function ChoiceOf(const AConnection: string): Integer;
    /// <inheritdoc/>
    function NoteOf(const AQuery: TAtlasTrackerQuery): TAtlasTrackerQueryNote;
    /// <inheritdoc/>
    function SetName(const AName: string): Boolean;
    /// <inheritdoc/>
    procedure SetQuery(const AQuery: string);
    /// <inheritdoc/>
    function SetConnection(AChoice: Integer): Boolean;
    /// <inheritdoc/>
    procedure SetProject(const AProject: string);
    /// <inheritdoc/>
    procedure Replace(const AQuery: TAtlasTrackerQuery);
    /// <inheritdoc/>
    procedure Add(const ABaseName: string);
    /// <inheritdoc/>
    procedure Remove;
    /// <inheritdoc/>
    function Taken: TArray<string>;
    /// <inheritdoc/>
    procedure RenameConnection(const AOld, ANew: string);
    /// <summary>Abfragen.</summary>
    property Items: TArray<TAtlasTrackerQuery> read FItems;
    /// <summary>Namen der wählbaren Verbindungen.</summary>
    property Choices: TArray<string> read FChoices;
    /// <summary>Index der gewählten Zeile.</summary>
    property Selected: Integer read FSelected;
  end;

  /// <summary>Textbausteine für Kommentare (#1278). English: Sprache der Oberfläche für die Vorgaben (#1458).
  /// </summary>
  TAtlasTrackerSnippetTable = class(TInterfacedObject, IAtlasTrackerSnippetTable)
  private
    FItems: TArray<TAtlasCommentSnippet>;
    FSelected: Integer;
    FEnglish: Boolean;
    /// <summary>Auswahl auf die letzte Zeile begrenzen.</summary>
    procedure Clamp;
    /// <summary>Liefert Items.</summary>
    function GetItems: TArray<TAtlasCommentSnippet>;
    /// <summary>Liefert Selected.</summary>
    function GetSelected: Integer;
    /// <summary>Liefert English.</summary>
    function GetEnglish: Boolean;
    /// <summary>Setzt English.</summary>
    procedure SetEnglish(AValue: Boolean);
  public
    /// <summary>Leere Tabelle ohne Auswahl.</summary>
    constructor Create;
    /// <inheritdoc/>
    procedure Load(const AJson: string);
    /// <inheritdoc/>
    function ToJson: string;
    /// <inheritdoc/>
    procedure Select(AIndex: Integer);
    /// <inheritdoc/>
    function Editable: Boolean;
    /// <inheritdoc/>
    function CanAdd: Boolean;
    /// <inheritdoc/>
    procedure Add(const AName: string);
    /// <inheritdoc/>
    procedure Remove;
    /// <inheritdoc/>
    procedure Defaults;
    /// <inheritdoc/>
    procedure SetName(const AName: string);
    /// <inheritdoc/>
    procedure SetText(const AText: string);
    /// <inheritdoc/>
    function Line(const AText: string): string;
    /// <summary>Bausteine.</summary>
    property Items: TArray<TAtlasCommentSnippet> read FItems;
    /// <summary>Index der gewählten Zeile.</summary>
    property Selected: Integer read FSelected;
    /// <summary>Vorgaben auf Englisch statt Deutsch.</summary>
    property English: Boolean read FEnglish write FEnglish;
  end;
implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  System.Math,
  System.StrUtils,
  Atlas.IDE.Tracker.Issues.Queries,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.CommentEditor,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Tracker.Issues.Connections,
  Atlas.IDE.Tracker.Issues.Projects;

const
  cNoRow = -1;
  cLineBreak = ' ⏎ ';
  /// <summary>Vorgabe der Anbieter, bis die IDE die angemeldeten nennt (SetProviders).</summary>
  cYouTrackCaption = 'YouTrack';
  cGitHubCaption = 'GitHub';

/// <summary>Erste Zeile gewählt, ohne Zeilen keine.</summary>
function FirstRow(ACount: Integer): Integer;
begin
  Result := cNoRow;
  if ACount > 0 then
  begin
    Result := 0;
  end;
end;

{ TAtlasTrackerConnectionTable }

function TAtlasTrackerConnectionTable.GetItems: TArray<TAtlasTrackerConnection>;
begin
  Result := FItems;
end;

function TAtlasTrackerConnectionTable.GetSelected: Integer;
begin
  Result := FSelected;
end;

function TAtlasTrackerConnectionTable.GetProviderCaptions: TArray<string>;
begin
  Result := FProviderCaptions;
end;

constructor TAtlasTrackerConnectionTable.Create;
begin
  inherited Create;
  FSelected := cNoRow;
  FProviderNames := TArray<string>.Create(TAtlasTrackerTarget.cYouTrack, TAtlasTrackerTarget.cGitHub);
  FProviderCaptions := TArray<string>.Create(cYouTrackCaption, cGitHubCaption);
end;

procedure TAtlasTrackerConnectionTable.Clamp;
begin
  FSelected := Min(FSelected, High(Rows));
end;

procedure TAtlasTrackerConnectionTable.Load(const AJson: string);
begin
  FItems := TAtlasTrackerConnections.Read(AJson);
  FSelected := FirstRow(Length(FItems));
  Clamp;
end;

function TAtlasTrackerConnectionTable.ToJson: string;
var
  mKept: TArray<TAtlasTrackerConnection>;
  mConnection: TAtlasTrackerConnection;
  mComplete: Boolean;
begin
  mKept := nil;
  for mConnection in FItems do
  begin
    mComplete := (mConnection.Name <> '') and (mConnection.Provider <> '') and
      (TAtlasTrackerConnections.CheckUrl(mConnection.Url) = TAtlasTrackerUrlCheck.Valid);
    if mComplete and (TAtlasTrackerConnections.IndexOfName(mKept, mConnection.Name) < 0) then
    begin
      mKept := mKept + [mConnection];
    end;
  end;
  Result := TAtlasTrackerConnections.ToJson(mKept);
end;

function TAtlasTrackerConnectionTable.Rows: TArray<TAtlasTrackerConnection>;
begin
  Result := FItems + FTeam;
end;

procedure TAtlasTrackerConnectionTable.SetTeam(const ATeam: TArray<TAtlasTrackerConnection>);
begin
  FTeam := ATeam;
  Clamp;
end;

function TAtlasTrackerConnectionTable.SetProviders(const ANames, ACaptions: TArray<string>): Boolean;
begin
  Result := (Length(ANames) > 0) and (Length(ANames) = Length(ACaptions));
  if Result then
  begin
    FProviderNames := ANames;
    FProviderCaptions := ACaptions;
  end;
end;

function TAtlasTrackerConnectionTable.ProviderCaption(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := AName;
  mIndex := ProviderIndex(AName);
  if (mIndex >= 0) and (mIndex <= High(FProviderCaptions)) then
  begin
    Result := FProviderCaptions[mIndex];
  end;
end;

function TAtlasTrackerConnectionTable.ProviderIndex(const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := cNoRow;
  for mIndex := 0 to High(FProviderNames) do
  begin
    if SameText(FProviderNames[mIndex], AName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

procedure TAtlasTrackerConnectionTable.Select(AIndex: Integer);
begin
  FSelected := AIndex;
  Clamp;
end;

function TAtlasTrackerConnectionTable.HasSelection: Boolean;
begin
  Result := (FSelected >= 0) and (FSelected <= High(Rows));
end;

function TAtlasTrackerConnectionTable.Editable: Boolean;
begin
  Result := (FSelected >= 0) and (FSelected < Length(FItems));
end;

function TAtlasTrackerConnectionTable.SelectedRow: TAtlasTrackerConnection;
begin
  Result := TAtlasTrackerConnection.Create('', '', '');
  if HasSelection then
  begin
    Result := Rows[FSelected];
  end;
end;

function TAtlasTrackerConnectionTable.Names: TArray<string>;
var
  mConnection: TAtlasTrackerConnection;
begin
  Result := nil;
  for mConnection in FItems do
  begin
    if (mConnection.Name <> '') and not MatchText(mConnection.Name, Result) then
    begin
      Result := Result + [mConnection.Name];
    end;
  end;
end;

function TAtlasTrackerConnectionTable.NameTaken(const AName: string): Boolean;
begin
  Result := TAtlasTrackerConnections.NameTaken(FItems, AName, FSelected);
end;

function TAtlasTrackerConnectionTable.UsesFields(const AName: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := TAtlasTrackerConnections.IndexOfName(FItems, AName);
  Result := (mIndex < 0) or FItems[mIndex].UsesFields;
end;

function TAtlasTrackerConnectionTable.Rename(const AName: string): string;
begin
  Result := '';
  if Editable then
  begin
    Result := FItems[FSelected].Name;
    FItems[FSelected].Name := AName;
  end;
end;

function TAtlasTrackerConnectionTable.SetProvider(AChoice: Integer): Boolean;
begin
  Result := Editable and (AChoice >= 0) and (AChoice <= High(FProviderNames));
  if Result then
  begin
    FItems[FSelected].Provider := FProviderNames[AChoice];
  end;
end;

function TAtlasTrackerConnectionTable.SetUrl(const AUrl: string): TAtlasTrackerUrlCheck;
begin
  Result := TAtlasTrackerConnections.CheckUrl(AUrl);
  if Editable and (Result = TAtlasTrackerUrlCheck.Valid) then
  begin
    FItems[FSelected] := FItems[FSelected].WithUrl(AUrl);
  end;
end;

procedure TAtlasTrackerConnectionTable.SetWorkflow(const AStateField, AAssigneeField, AStartState, AEndStates,
  AEndFields: string);
begin
  if Editable then
  begin
    FItems[FSelected].StateField := AStateField;
    FItems[FSelected].AssigneeField := AAssigneeField;
    FItems[FSelected].StartState := AStartState;
    FItems[FSelected].EndStates := TAtlasTrackerSyncOptions.ParseList(AEndStates);
    FItems[FSelected].EndFields := TAtlasTrackerSyncOptions.ParseList(AEndFields);
  end;
end;

procedure TAtlasTrackerConnectionTable.SetReviewStates(const AReviewStates: string);
begin
  if Editable then
  begin
    FItems[FSelected].ReviewStates := TAtlasTrackerSyncOptions.ParseList(AReviewStates);
  end;
end;

procedure TAtlasTrackerConnectionTable.Add(const ABaseName: string);
begin
  FItems := FItems + [TAtlasTrackerConnection.Create(TAtlasTrackerConnections.FreeName(Rows, ABaseName),
    FProviderNames[0], '')];
  FSelected := High(FItems);
end;

function TAtlasTrackerConnectionTable.Remove: TAtlasTrackerConnection;
begin
  Result := TAtlasTrackerConnection.Create('', '', '');
  if Editable then
  begin
    Result := FItems[FSelected];
    Delete(FItems, FSelected, 1);
    Clamp;
  end;
end;

function TAtlasTrackerConnectionTable.Checking(const AConnection: TAtlasTrackerConnection): Boolean;
begin
  Result := MatchText(AConnection.Target.CredentialTarget, FChecking);
end;

function TAtlasTrackerConnectionTable.StartCheck(out AConnection: TAtlasTrackerConnection): Boolean;
var
  mServer: string;
begin
  AConnection := SelectedRow;
  mServer := AConnection.Target.CredentialTarget;
  Result := HasSelection and (mServer <> '') and not MatchText(mServer, FChecking);
  if Result then
  begin
    FChecking := FChecking + [mServer];
  end;
end;

procedure TAtlasTrackerConnectionTable.CheckDone(const AConnection: TAtlasTrackerConnection;
  const ALanguage: string);
var
  mIndex: Integer;
  mServer: string;
begin
  mServer := AConnection.Target.CredentialTarget;
  for mIndex := High(FChecking) downto 0 do
  begin
    if SameText(FChecking[mIndex], mServer) then
    begin
      Delete(FChecking, mIndex, 1);
    end;
  end;
  if ALanguage = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FItems) do
  begin
    if SameText(FItems[mIndex].Target.CredentialTarget, mServer) then
    begin
      FItems[mIndex].Language := ALanguage;
    end;
  end;
end;

function TAtlasTrackerConnectionTable.ValuesConnection(out AConnection: TAtlasTrackerConnection): Boolean;
var
  mRow: TAtlasTrackerConnection;
begin
  AConnection := SelectedRow;
  Result := HasSelection and (AConnection.Target.Server <> '');
  if Result then
  begin
    Exit;
  end;
  for mRow in Rows do
  begin
    if mRow.Target.Server <> '' then
    begin
      AConnection := mRow;
      Exit(True);
    end;
  end;
  AConnection := TAtlasTrackerConnection.Create('', '', '');
end;

{ TAtlasTrackerProjectTable }

function TAtlasTrackerProjectTable.GetItems: TArray<TAtlasTrackerProjectMapping>;
begin
  Result := FItems;
end;

function TAtlasTrackerProjectTable.GetContext: TAtlasTrackerProjectContext;
begin
  Result := FContext;
end;

function TAtlasTrackerProjectTable.GetChoices: TArray<string>;
begin
  Result := FChoices;
end;

function TAtlasTrackerProjectTable.GetSelected: Integer;
begin
  Result := FSelected;
end;

constructor TAtlasTrackerProjectTable.Create;
begin
  inherited Create;
  FSelected := cNoRow;
  FContext := TAtlasTrackerProjectContext.Empty;
end;

procedure TAtlasTrackerProjectTable.Clamp;
begin
  FSelected := Min(FSelected, High(Rows));
end;

procedure TAtlasTrackerProjectTable.Load(const AJson: string);
begin
  FItems := TAtlasTrackerProjects.Read(AJson);
  FSelected := FirstRow(Length(FItems));
  Clamp;
end;

function TAtlasTrackerProjectTable.ToJson: string;
var
  mKept: TArray<TAtlasTrackerProjectMapping>;
  mMapping: TAtlasTrackerProjectMapping;
begin
  mKept := nil;
  for mMapping in FItems do
  begin
    if (mMapping.Match <> '') and (mMapping.Connection <> '') and
      (TAtlasTrackerProjects.IndexOfMatch(mKept, mMapping.Match) < 0) then
    begin
      mKept := mKept + [mMapping];
    end;
  end;
  Result := TAtlasTrackerProjects.ToJson(mKept);
end;

function TAtlasTrackerProjectTable.Rows: TArray<TAtlasTrackerProjectMapping>;
begin
  Result := FItems + FContext.Team;
end;

procedure TAtlasTrackerProjectTable.SetContext(const AContext: TAtlasTrackerProjectContext);
begin
  FContext := AContext;
  Clamp;
end;

procedure TAtlasTrackerProjectTable.SetChoices(const ANames: TArray<string>);
begin
  FChoices := ANames;
end;

procedure TAtlasTrackerProjectTable.Select(AIndex: Integer);
begin
  FSelected := AIndex;
  Clamp;
end;

function TAtlasTrackerProjectTable.HasSelection: Boolean;
begin
  Result := (FSelected >= 0) and (FSelected <= High(Rows));
end;

function TAtlasTrackerProjectTable.Editable: Boolean;
begin
  Result := (FSelected >= 0) and (FSelected < Length(FItems));
end;

function TAtlasTrackerProjectTable.SelectedRow: TAtlasTrackerProjectMapping;
begin
  Result := TAtlasTrackerProjectMapping.Create('', '', '');
  if HasSelection then
  begin
    Result := Rows[FSelected];
  end;
end;

function TAtlasTrackerProjectTable.Covered(const AMapping: TAtlasTrackerProjectMapping): Boolean;
begin
  Result := TAtlasTrackerProjects.Covered(AMapping, FContext.HasTeam, FContext.ProjectFile, FContext.GroupFile);
end;

function TAtlasTrackerProjectTable.SourceOf(const AMapping: TAtlasTrackerProjectMapping): TAtlasTrackerProjectSource;
begin
  Result := TAtlasTrackerProjectSource.Personal;
  if AMapping.ReadOnly then
  begin
    Result := TAtlasTrackerProjectSource.Team;
  end
  else if Covered(AMapping) then
  begin
    Result := TAtlasTrackerProjectSource.Covered;
  end;
end;

function TAtlasTrackerProjectTable.NoteOf(const AMapping: TAtlasTrackerProjectMapping): TAtlasTrackerProjectNote;
begin
  Result := TAtlasTrackerProjectNote.None;
  if AMapping.ReadOnly then
  begin
    Result := TAtlasTrackerProjectNote.ReadOnly;
  end
  else if Length(FChoices) = 0 then
  begin
    Result := TAtlasTrackerProjectNote.NoConnection;
  end
  else if not MatchText(AMapping.Connection, FChoices) then
  begin
    Result := TAtlasTrackerProjectNote.ConnectionMissing;
  end
  else if Covered(AMapping) then
  begin
    Result := TAtlasTrackerProjectNote.Covered;
  end;
end;

function TAtlasTrackerProjectTable.ChoiceOf(const AConnection: string): Integer;
var
  mIndex: Integer;
begin
  Result := cNoRow;
  for mIndex := 0 to High(FChoices) do
  begin
    if SameText(FChoices[mIndex], AConnection) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasTrackerProjectTable.SetMatch(const AMatch: string): Boolean;
var
  mOther: Integer;
begin
  mOther := TAtlasTrackerProjects.IndexOfMatch(FItems, AMatch);
  Result := Editable and ((AMatch = '') or (mOther < 0) or (mOther = FSelected));
  if Result then
  begin
    FItems[FSelected].Match := AMatch;
  end;
end;

function TAtlasTrackerProjectTable.SetConnection(AChoice: Integer): Boolean;
begin
  Result := Editable and (AChoice >= 0) and (AChoice <= High(FChoices));
  if Result then
  begin
    FItems[FSelected].Connection := FChoices[AChoice];
  end;
end;

procedure TAtlasTrackerProjectTable.SetProject(const AProject: string);
begin
  if Editable then
  begin
    FItems[FSelected].Project := AProject;
  end;
end;

procedure TAtlasTrackerProjectTable.SetPaths(const APaths: TArray<string>);
begin
  if Editable then
  begin
    FItems[FSelected].Paths := Copy(APaths);
  end;
end;

procedure TAtlasTrackerProjectTable.SetCommentVisibility(const AGroup: string);
begin
  if Editable then
  begin
    FItems[FSelected].CommentVisibility := Trim(AGroup);
  end;
end;

procedure TAtlasTrackerProjectTable.SetVersionField(const AField: string);
begin
  if Editable then
  begin
    FItems[FSelected].VersionField := AField;
  end;
end;

function TAtlasTrackerProjectTable.Add(const AMatch: string): Boolean;
var
  mIndex: Integer;
  mConnection: string;
begin
  Result := Trim(AMatch) <> '';
  if not Result then
  begin
    Exit;
  end;
  mIndex := TAtlasTrackerProjects.IndexOfMatch(FItems, AMatch);
  if mIndex < 0 then
  begin
    // Vorbelegt mit der ersten Verbindung; das Tracker-Projekt trägt man selbst ein.
    mConnection := '';
    if Length(FChoices) > 0 then
    begin
      mConnection := FChoices[0];
    end;
    FItems := FItems + [TAtlasTrackerProjectMapping.Create(AMatch, mConnection, '')];
    mIndex := High(FItems);
  end;
  FSelected := mIndex;
end;

procedure TAtlasTrackerProjectTable.Remove;
begin
  if Editable then
  begin
    Delete(FItems, FSelected, 1);
    Clamp;
  end;
end;

procedure TAtlasTrackerProjectTable.RenameConnection(const AOld, ANew: string);
var
  mIndex: Integer;
begin
  if AOld = '' then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FItems) do
  begin
    if SameText(FItems[mIndex].Connection, AOld) then
    begin
      FItems[mIndex].Connection := ANew;
    end;
  end;
end;

function TAtlasTrackerProjectTable.CurrentMatch: string;
begin
  Result := '';
  if FContext.ProjectFile <> '' then
  begin
    Result := TAtlasTrackerProjects.CurrentMatch(FContext.ProjectFile, FContext.GroupFile);
  end;
end;

{ TAtlasTrackerQueryTable }

function TAtlasTrackerQueryTable.GetItems: TArray<TAtlasTrackerQuery>;
begin
  Result := FItems;
end;

function TAtlasTrackerQueryTable.GetChoices: TArray<string>;
begin
  Result := FChoices;
end;

function TAtlasTrackerQueryTable.GetSelected: Integer;
begin
  Result := FSelected;
end;

constructor TAtlasTrackerQueryTable.Create;
begin
  inherited Create;
  FSelected := cNoRow;
end;

procedure TAtlasTrackerQueryTable.Clamp;
begin
  FSelected := Min(FSelected, High(FItems));
end;

procedure TAtlasTrackerQueryTable.Load(const AJson: string);
begin
  FItems := TAtlasTrackerQueries.Read(AJson);
  FSelected := FirstRow(Length(FItems));
end;

function TAtlasTrackerQueryTable.ToJson: string;
var
  mKept: TArray<TAtlasTrackerQuery>;
  mQuery: TAtlasTrackerQuery;
begin
  mKept := nil;
  for mQuery in FItems do
  begin
    if (mQuery.Name <> '') and (mQuery.Query <> '') and (TAtlasTrackerQueries.IndexOfName(mKept, mQuery.Name) < 0) then
    begin
      mKept := mKept + [mQuery];
    end;
  end;
  Result := TAtlasTrackerQueries.ToJson(mKept);
end;

procedure TAtlasTrackerQueryTable.SetChoices(const ANames: TArray<string>);
begin
  FChoices := ANames;
end;

procedure TAtlasTrackerQueryTable.Select(AIndex: Integer);
begin
  FSelected := AIndex;
  Clamp;
end;

function TAtlasTrackerQueryTable.Editable: Boolean;
begin
  Result := (FSelected >= 0) and (FSelected <= High(FItems));
end;

function TAtlasTrackerQueryTable.SelectedRow: TAtlasTrackerQuery;
begin
  Result := TAtlasTrackerQuery.Create('', '', '', '');
  if Editable then
  begin
    Result := FItems[FSelected];
  end;
end;

function TAtlasTrackerQueryTable.ChoiceOf(const AConnection: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if AConnection = '' then
  begin
    Exit;
  end;
  Result := cNoRow;
  for mIndex := 0 to High(FChoices) do
  begin
    if SameText(FChoices[mIndex], AConnection) then
    begin
      Exit(mIndex + 1);
    end;
  end;
end;

function TAtlasTrackerQueryTable.NoteOf(const AQuery: TAtlasTrackerQuery): TAtlasTrackerQueryNote;
begin
  Result := TAtlasTrackerQueryNote.None;
  if AQuery.Query = '' then
  begin
    Result := TAtlasTrackerQueryNote.Empty;
  end
  else if (AQuery.Connection <> '') and (ChoiceOf(AQuery.Connection) < 0) then
  begin
    Result := TAtlasTrackerQueryNote.ConnectionMissing;
  end;
end;

function TAtlasTrackerQueryTable.SetName(const AName: string): Boolean;
var
  mOther: Integer;
begin
  mOther := TAtlasTrackerQueries.IndexOfName(FItems, AName);
  Result := Editable and (AName <> '') and ((mOther < 0) or (mOther = FSelected));
  if Result then
  begin
    FItems[FSelected].Name := AName;
  end;
end;

procedure TAtlasTrackerQueryTable.SetQuery(const AQuery: string);
var
  mRow: TAtlasTrackerQuery;
begin
  if Editable then
  begin
    // Einzeilig wie beim Lesen (TAtlasTrackerQuery.Create).
    mRow := FItems[FSelected];
    FItems[FSelected] := TAtlasTrackerQuery.Create(mRow.Name, AQuery, mRow.Connection, mRow.Project);
  end;
end;

function TAtlasTrackerQueryTable.SetConnection(AChoice: Integer): Boolean;
begin
  Result := Editable and (AChoice >= 0) and (AChoice <= Length(FChoices));
  if not Result then
  begin
    Exit;
  end;
  FItems[FSelected].Connection := '';
  if AChoice > 0 then
  begin
    FItems[FSelected].Connection := FChoices[AChoice - 1];
  end;
end;

procedure TAtlasTrackerQueryTable.SetProject(const AProject: string);
begin
  if Editable then
  begin
    FItems[FSelected].Project := AProject;
  end;
end;

procedure TAtlasTrackerQueryTable.Replace(const AQuery: TAtlasTrackerQuery);
begin
  if Editable then
  begin
    FItems[FSelected] := AQuery;
  end;
end;

procedure TAtlasTrackerQueryTable.Add(const ABaseName: string);
var
  mName: string;
  mNumber: Integer;
begin
  mName := ABaseName;
  mNumber := 1;
  while TAtlasTrackerQueries.IndexOfName(FItems, mName) >= 0 do
  begin
    Inc(mNumber);
    mName := ABaseName + ' ' + IntToStr(mNumber);
  end;
  FItems := FItems + [TAtlasTrackerQuery.Create(mName, '', '', '')];
  FSelected := High(FItems);
end;

procedure TAtlasTrackerQueryTable.Remove;
begin
  if Editable then
  begin
    Delete(FItems, FSelected, 1);
    Clamp;
  end;
end;

function TAtlasTrackerQueryTable.Taken: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(FItems) do
  begin
    if mIndex <> FSelected then
    begin
      Result := Result + [FItems[mIndex].Name];
    end;
  end;
end;

procedure TAtlasTrackerQueryTable.RenameConnection(const AOld, ANew: string);
begin
  TAtlasTrackerQueries.RenameConnection(FItems, AOld, ANew);
end;

{ TAtlasTrackerSnippetTable }

function TAtlasTrackerSnippetTable.GetItems: TArray<TAtlasCommentSnippet>;
begin
  Result := FItems;
end;

function TAtlasTrackerSnippetTable.GetSelected: Integer;
begin
  Result := FSelected;
end;

function TAtlasTrackerSnippetTable.GetEnglish: Boolean;
begin
  Result := FEnglish;
end;

procedure TAtlasTrackerSnippetTable.SetEnglish(AValue: Boolean);
begin
  FEnglish := AValue;
end;

constructor TAtlasTrackerSnippetTable.Create;
begin
  inherited Create;
  FSelected := cNoRow;
end;

procedure TAtlasTrackerSnippetTable.Clamp;
begin
  FSelected := Min(FSelected, High(FItems));
end;

procedure TAtlasTrackerSnippetTable.Load(const AJson: string);
begin
  FItems := TAtlasCommentSnippets.Read(AJson, FEnglish);
  FSelected := FirstRow(Length(FItems));
end;

function TAtlasTrackerSnippetTable.ToJson: string;
begin
  Result := TAtlasCommentSnippets.ToJson(FItems);
end;

procedure TAtlasTrackerSnippetTable.Select(AIndex: Integer);
begin
  FSelected := AIndex;
  Clamp;
end;

function TAtlasTrackerSnippetTable.Editable: Boolean;
begin
  Result := (FSelected >= 0) and (FSelected <= High(FItems));
end;

function TAtlasTrackerSnippetTable.CanAdd: Boolean;
begin
  Result := Length(FItems) < TAtlasCommentSnippets.cMaxSnippets;
end;

procedure TAtlasTrackerSnippetTable.Add(const AName: string);
begin
  if CanAdd then
  begin
    // Ohne Text wird der Baustein nicht gespeichert (TAtlasCommentSnippets.Parse lässt ihn fallen).
    FItems := FItems + [TAtlasCommentSnippet.Create(AName, '')];
    FSelected := High(FItems);
  end;
end;

procedure TAtlasTrackerSnippetTable.Remove;
begin
  if Editable then
  begin
    Delete(FItems, FSelected, 1);
    Clamp;
  end;
end;

procedure TAtlasTrackerSnippetTable.Defaults;
begin
  FItems := TAtlasCommentSnippets.Defaults(FEnglish);
  FSelected := FirstRow(Length(FItems));
end;

procedure TAtlasTrackerSnippetTable.SetName(const AName: string);
begin
  if Editable then
  begin
    FItems[FSelected].Name := AName;
  end;
end;

procedure TAtlasTrackerSnippetTable.SetText(const AText: string);
begin
  if Editable then
  begin
    FItems[FSelected].Text := StringReplace(AText, #13#10, #10, [rfReplaceAll]);
  end;
end;

function TAtlasTrackerSnippetTable.Line(const AText: string): string;
begin
  Result := StringReplace(StringReplace(AText, #13#10, #10, [rfReplaceAll]), #10, cLineBreak, [rfReplaceAll]);
end;

end.
