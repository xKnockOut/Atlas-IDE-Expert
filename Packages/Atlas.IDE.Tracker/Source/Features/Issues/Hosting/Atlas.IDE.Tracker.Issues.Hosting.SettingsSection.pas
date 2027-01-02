/// <summary>Abschnitt „Issue-Tracker“ im Optionsdialog: fügt Tabellen und Teile der Oberfläche zusammen.</summary>
/// <remarks>
/// Abschnitt „Issue-Tracker“ des Moduls Tracker im Optionsdialog (#1455), auf
/// Grundlage von TAtlasOptionsSection. Die Seite von Base baut ihn über
/// IAtlasSettingsSectionHost in den Bereich „issues“. Der Abschnitt fügt nur
/// die Teile zusammen:
/// - IAtlasTrackerSettingsTables (Contract): Zeilen der Tabellen und ihre Regeln.
/// - Teile der Oberfläche: Verbindungen (#1260), Projekte (#1261), Abfragen
///   (#1262), Allgemein, Zustand im Tracker (#1266), Textbausteine (#1278).
/// - TAtlasTrackerSettingsHooks: Netz, Anmeldespeicher und Projekt der IDE;
///   sie setzt Atlas.IDE.Tracker.Shell.SettingsProvider. Ohne Haken: keine Prüfung, kein
///   Token.
/// Close gibt Teile, Steuerelemente und Haken frei; danach erreicht den
/// Abschnitt nichts mehr (Regel 3).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsSection;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsConnections,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsProjects,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsQueries,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsSnippets,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsWorkflow,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsGeneral,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts;

type
  TAtlasTrackerSettingsSection = class(TAtlasOptionsSection)
  public const
    cAreaId = 'issues';
    cEnabledKey = 'issues.enabled';
  private
    FEnabled: TCheckBox;
    FRows: TAtlasTrackerSettingsRows;
    FHooks: TAtlasTrackerSettingsHooks;
    FTables: IAtlasTrackerSettingsTables;
    FConnections: TAtlasTrackerConnectionsPart;
    FProjects: TAtlasTrackerProjectsPart;
    FQueries: TAtlasTrackerQueriesPart;
    FSnippets: TAtlasTrackerSnippetsPart;
    FWorkflow: TAtlasTrackerWorkflowPart;
    FGeneral: TAtlasTrackerGeneralPart;
    /// <summary>Ist der Abschnitt offen und sein Host noch da?</summary>
    function Active: Boolean;
    /// <summary>Verbindungen geändert: Projekte neu zeigen.</summary>
    procedure ConnectionsChanged;
    /// <summary>Projekte geändert: Abfragen neu zeigen.</summary>
    procedure ProjectsChanged;
  protected
    procedure BuildRows; override;
  public
    /// <summary>Abschnitt über den Tabellen ATables mit den Umrechnungen ATexts und den Regeln APlan; Haken setzt, wer
    /// ihn anlegt.</summary>
    constructor Create(const ATables: IAtlasTrackerSettingsTables; const ATexts: IAtlasTrackerSettingsTexts;
      const APlan: IAtlasTrackerSettingsPlan); reintroduce; overload;
    destructor Destroy; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure WindowReady; override;
    function Show(const AKey, AArgument: string): Boolean; override;
    procedure Close; override;
    /// <summary>Anbieter der Auswahl (Namen und Beschriftungen); auch vor Build.</summary>
    procedure SetTrackerProviders(const ANames, ACaptions: TArray<string>);
    /// <summary>Prüfung einer Verbindung ist fertig (Zustand über Hooks.OnState).</summary>
    procedure TrackerCheckDone(const AConnection: TAtlasTrackerConnection);
    /// <summary>Werte vom Tracker der Verbindung AConnection sind da (#1266): AError '' = geladen, sonst der
    /// Grund.</summary>
    procedure TrackerValuesDone(const AConnection: string; const AValues: TAtlasTrackerValueSet;
      const AError: string);
    /// <summary>„zuordnen …“ aus „Meine Issues“ (#1261): Zeile für AMatch anlegen bzw. wählen und zeigen.</summary>
    procedure AssignTrackerProject(const AMatch: string);
    /// <summary>Schalter des Moduls (issues.enabled); früher in Base (#1456).</summary>
    property Enabled: TCheckBox read FEnabled;
    /// <summary>Haken zur IDE.</summary>
    property Hooks: TAtlasTrackerSettingsHooks read FHooks;
    /// <summary>Zeilen und Regeln der Tabellen.</summary>
    property Tables: IAtlasTrackerSettingsTables read FTables;
    /// <summary>Teil Verbindungen.</summary>
    property Connections: TAtlasTrackerConnectionsPart read FConnections;
    /// <summary>Teil Projekte.</summary>
    property Projects: TAtlasTrackerProjectsPart read FProjects;
    /// <summary>Teil Abfragen.</summary>
    property Queries: TAtlasTrackerQueriesPart read FQueries;
    /// <summary>Teil Textbausteine.</summary>
    property Snippets: TAtlasTrackerSnippetsPart read FSnippets;
    /// <summary>Teil Zustand im Tracker.</summary>
    property Workflow: TAtlasTrackerWorkflowPart read FWorkflow;
    /// <summary>Teil mit den übrigen Schaltern.</summary>
    property General: TAtlasTrackerGeneralPart read FGeneral;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

{ TAtlasTrackerSettingsSection }

constructor TAtlasTrackerSettingsSection.Create(const ATables: IAtlasTrackerSettingsTables;
  const ATexts: IAtlasTrackerSettingsTexts; const APlan: IAtlasTrackerSettingsPlan);
begin
  inherited Create;
  FHooks := TAtlasTrackerSettingsHooks.Create(ATexts, APlan);
  FTables := ATables;
  FTables.Snippets.English := TAtlasWorkflowStrings.English;
end;

destructor TAtlasTrackerSettingsSection.Destroy;
begin
  Close;
  FTables := nil;
  inherited Destroy;
end;

function TAtlasTrackerSettingsSection.Active: Boolean;
begin
  Result := not Closed and (FRows <> nil) and FRows.Active;
end;

procedure TAtlasTrackerSettingsSection.ConnectionsChanged;
begin
  FProjects.Refresh;
end;

procedure TAtlasTrackerSettingsSection.ProjectsChanged;
begin
  FQueries.Refresh;
end;

function TAtlasTrackerSettingsSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasTrackerSettingsSection.BuildRows;
begin
  FreeAndNil(FRows);
  FRows := TAtlasTrackerSettingsRows.Create(Host);
  FEnabled := ModuleSwitch(cEnabledKey);
  FreeAndNil(FConnections);
  FConnections := TAtlasTrackerConnectionsPart.Create(FRows, FHooks, FTables, ConnectionsChanged);
  FreeAndNil(FProjects);
  FProjects := TAtlasTrackerProjectsPart.Create(FRows, FHooks, FTables, ProjectsChanged);
  FreeAndNil(FQueries);
  FQueries := TAtlasTrackerQueriesPart.Create(FRows, FHooks, FTables);
  FreeAndNil(FGeneral);
  FGeneral := TAtlasTrackerGeneralPart.Create(FRows);
  FreeAndNil(FWorkflow);
  FWorkflow := TAtlasTrackerWorkflowPart.Create(FRows, FHooks, FTables);
  FreeAndNil(FSnippets);
  FSnippets := TAtlasTrackerSnippetsPart.Create(FRows, FTables);
  // Reihenfolge der Seite: Tabellen (Verbindungen, Projekte, Abfragen), Allgemein, Zustand, Zeit, Textbausteine, Rest.
  FConnections.Build;
  FProjects.Build;
  FQueries.Build;
  FGeneral.BuildStart;
  FWorkflow.Build;
  FGeneral.BuildTime;
  FSnippets.Build;
  FGeneral.BuildMore;
end;

procedure TAtlasTrackerSettingsSection.Load(const AValues: IAtlasSettingsValues);
begin
  if not Active then
  begin
    Exit;
  end;
  // Gebundene Felder hat die Seite schon geladen; hier die eigenen Zeilen.
  FTables.Load(
    function(const AKey: string): string
    begin
      Result := AValues.ReadString(AKey);
    end);
  FWorkflow.Load(AValues);
  FGeneral.Load(AValues);
  FSnippets.Refresh;
  // Baut über ConnectionsChanged auch Projekte und Abfragen.
  FConnections.Refresh;
end;

procedure TAtlasTrackerSettingsSection.Save(const AValues: IAtlasSettingsValues);
begin
  if not Active then
  begin
    Exit;
  end;
  FTables.Save(
    procedure(const AKey, AValue: string)
    begin
      AValues.WriteString(AKey, AValue);
    end);
  FTables.SaveTiles(
    function(const AKey: string): string
    begin
      Result := AValues.ReadString(AKey);
    end,
    procedure(const AKey, AValue: string)
    begin
      AValues.WriteString(AKey, AValue);
    end);
  FWorkflow.Save(AValues);
  FGeneral.Save(AValues);
end;

procedure TAtlasTrackerSettingsSection.WindowReady;
begin
  if Active then
  begin
    FConnections.Refresh;
    FSnippets.Refresh;
  end;
end;

function TAtlasTrackerSettingsSection.Show(const AKey, AArgument: string): Boolean;
begin
  Result := Active and SameText(AKey, TAtlasTrackerSettingsKeys.cProjectsKey);
  if Result and (AArgument <> '') then
  begin
    AssignTrackerProject(AArgument);
  end;
end;

procedure TAtlasTrackerSettingsSection.Close;
begin
  if Closed then
  begin
    Exit;
  end;
  // Zuerst geschlossen: Späte Antworten während des Abbaus verfallen.
  inherited Close;
  // Rückwärts zum Aufbau: Teile, dann die Steuerelemente, zuletzt die Haken zur IDE.
  FreeAndNil(FSnippets);
  FreeAndNil(FWorkflow);
  FreeAndNil(FGeneral);
  FreeAndNil(FQueries);
  FreeAndNil(FProjects);
  FreeAndNil(FConnections);
  FreeAndNil(FRows);
  // Der Schalter gehört der Seite.
  FEnabled := nil;
  FreeAndNil(FHooks);
end;

procedure TAtlasTrackerSettingsSection.SetTrackerProviders(const ANames, ACaptions: TArray<string>);
begin
  if Closed or not FTables.Connections.SetProviders(ANames, ACaptions) then
  begin
    Exit;
  end;
  // Vor Build (aus CreateSection) übernimmt der Aufbau die Auswahl.
  if Active then
  begin
    FConnections.ProvidersChanged;
  end;
end;

procedure TAtlasTrackerSettingsSection.TrackerCheckDone(const AConnection: TAtlasTrackerConnection);
var
  mLanguage: string;
begin
  // Späte Antwort nach dem Schließen: verfällt (Regel 3).
  if not Active then
  begin
    Exit;
  end;
  // Erkannte Sprache der Oberfläche (#1263) an den persönlichen Verbindungen merken; gespeichert mit OK.
  mLanguage := '';
  if Assigned(FHooks.OnState) then
  begin
    mLanguage := FHooks.OnState(AConnection).Language;
  end;
  FTables.Connections.CheckDone(AConnection, mLanguage);
  FConnections.Refresh;
end;

procedure TAtlasTrackerSettingsSection.TrackerValuesDone(const AConnection: string;
  const AValues: TAtlasTrackerValueSet; const AError: string);
begin
  // Späte Antwort nach dem Schließen: verfällt (Regel 3).
  if not Active then
  begin
    Exit;
  end;
  FWorkflow.ValuesDone(AValues, AError);
  if AError = '' then
  begin
    FConnections.ValuesLoaded(AConnection, AValues);
    FProjects.ValuesLoaded(AConnection, AValues);
  end;
end;

procedure TAtlasTrackerSettingsSection.AssignTrackerProject(const AMatch: string);
begin
  if Active then
  begin
    FProjects.AddMatch(AMatch);
    FRows.Reveal(TAtlasTrackerSettingsKeys.cProjectsKey);
  end;
end;

end.
