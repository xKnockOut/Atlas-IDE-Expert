/// <summary>Übersichten des Servers: Architektur, Code-Abfragen, Hotspots, Unit-Beziehungen und weitere.</summary>
/// <remarks>
/// Internals-Rolle Shell: Übersichten des Servers. Architektur (#1118), Code-Abfragen (#1351), Hotspots (#1354),
/// Unit-Beziehungen (#593), Weg zwischen Symbolen (#1117), Wertdarstellungen (#854), Ereignisbehandlungen,
/// Aufrufstellen von Datenzugriffen (#870) und Rekursionssymbole (#623). Die Komposition reicht Index, Quelltext,
/// Defines und die Datenquellen der
/// Arbeitsbereiche als Dienste herein.</remarks>
unit Shell.Composition.Overviews;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Index.Contract,
  Atlas.Common.Metrics.Collector,
  Atlas.Common.Architecture.UsesLocator,
  Atlas.Common.Architecture.Service,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Query.Contract,
  Atlas.Common.Query.Service,
  Atlas.Common.Hotspots.Service,
  Lsp.Adapters.Commands,
  Lsp.Metrics,
  Lsp.SyntaxDiagnostics,
  Lsp.Architecture,
  Atlas.Common.Query.Requests,
  Lsp.Hotspots,
  Lsp.UnitRelations,
  Lsp.InterfaceChange,
  Lsp.BuildFingerprint,
  Lsp.GroupAffected,
  Lsp.BuildSnapshots,
  Atlas.Common.Projects.BuildSnapshots,
  Lsp.SymbolPath,
  Lsp.DebugDisplay,
  Lsp.EventHandlers,
  Lsp.DataAccessSites,
  Lsp.Recursion,
  Lsp.InheritedMembers;

type
  /// <summary>Was die Übersichten von der Komposition brauchen.</summary>
  TShellOverviewServices = record
    Index: ISymbolIndex;
    ReadText: TMetricsReadText;
    DefinesOf: TUsesDefinesFunc;
    EnsureUnit: TEnsureUnitFunc;
    MetricsSourceFor: TLspMetricsSourceFunc;
    UsesContextFor: TUsesContextProvider;
    ArchitectureSourceFor: TLspArchitectureSourceFunc;
    QuerySource: TQuerySourceFunc;
    QuerySettingsFor: TQueryRequestSettingsFunc;
    HotspotSourceFor: TLspHotspotSourceFunc;
    UnitRelationsOptionsFor: TLspUnitRelationsOptionsFunc;
    SymbolPathSourceFor: TLspSymbolPathSourceFunc;
    /// <summary>Namensräume des Projekts für die Namensauflösung (#870).</summary>
    Namespaces: TLspDataAccessNamespacesFunc;
  end;

  /// <summary>Dienste, Anfragen und Befehle der Übersichten.</summary>
  TShellOverviews = class
  private
    FServices: TShellOverviewServices;
    /// <summary>Architekturübersicht (#1118): Dienst mit Zwischenspeicher je Index-Generation, Anfrage
    /// atlas/architecture und Befehl atlas.architecture.saveReport.</summary>
    FArchitectureService: TArchitectureService;
    FArchitecture: TLspArchitecture;
    /// <summary>Code-Abfragen (#1351): Dienst mit Zwischenspeicher je Index-Stand für atlas/query, das Fenster
    /// „Atlas-Abfrage“ und die Regeln query:&lt;name&gt;.</summary>
    FQueries: ICodeQueries;
    FQuery: TQueryRequests;
    /// <summary>Hotspots (#1354): Dienst mit Zwischenspeicher je Stand der Versionsverwaltung und Index-Generation,
    /// Anfrage atlas/hotspots und Befehle atlas.hotspots und atlas.hotspots.saveReport.</summary>
    FHotspotService: THotspotService;
    FHotspots: TLspHotspots;
    /// <summary>Unit-Beziehungen (#593): eigener Uses-Graph mit Bibliotheks-Units, Anfrage atlas/unitRelations
    /// und Befehle zum Verschieben und Entfernen von uses-Einträgen.</summary>
    FUnitRelationsGraph: TUsesGraphService;
    FUnitRelations: TLspUnitRelations;
    FInterfaceChange: TLspInterfaceChange;
    /// <summary>Fingerabdruck eines Builds (#569): Vergleich des Stands mit dem des letzten erfolgreichen Builds.</summary>
    FBuildFingerprint: TLspBuildFingerprint;
    FGroupAffected: TLspGroupAffected;
    FBuildSnapshots: TLspBuildSnapshots;
    FSymbolPath: TLspSymbolPath;
    /// <summary>Eigene Wertdarstellungen beim Debuggen (#854): Befehl atlas.server.debugDisplayRules.</summary>
    FDebugDisplay: TLspDebugDisplay;
    FEventHandlers: TLspEventHandlers;
    /// <summary>Anhalten bei SQL oder HTTP (#870): Befehl atlas.server.dataAccessSites.</summary>
    FDataAccessSites: TLspDataAccessSites;
    FRecursion: TLspRecursion;
    /// <summary>Geerbte Mitglieder für die Gliederung (#2581): Befehl atlas.server.inheritedMembers.</summary>
    FInheritedMembers: TLspInheritedMembers;
    /// <summary>Quelltext über den Dienst; als eigene Methode an alle Leser mit ihren eigenen Typen.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Meldet die Befehle für Bau-Schnappschüsse und betroffene Projekte der Gruppe bei ACommands
    /// an.</summary>
    procedure RegisterGroupAffected(ACommands: TLspCommands);
    /// <summary>Dateien des Schnappschusses zu Projekt, Konfiguration und Plattform in AFiles; APending, solange der
    /// Index entsteht.</summary>
    function SnapshotFilesOf(const AProject, AConfig, APlatform: string; out AFiles: TArray<TSnapshotFile>;
      out APending: Boolean): Boolean;
    /// <summary>Fingerabdruck des Projekts mit Konfiguration, Plattform und Compiler als Objekt.</summary>
    function FingerprintOf(const AProject, AConfig, APlatform, ACompiler: string): TJSONObject;
    /// <summary>Legt die Architekturübersicht an.</summary>
    procedure CreateArchitecture;
    /// <summary>Legt die Ansichten der Unit-Beziehungen an.</summary>
    procedure CreateUnitViews;
    /// <summary>Befehle zum Code der Unit: Rekursion, Aufrufe und geerbte Mitglieder (Gliederung).</summary>
    procedure RegisterCodeCommands(ACommands: TLspCommands);
  public
    /// <summary>Übersichten mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellOverviewServices);
    destructor Destroy; override;
    /// <summary>Anfragen atlas/architecture, atlas/query, atlas/hotspots, atlas/unitRelations und
    /// atlas/symbolPath.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Befehle der Architektur, der Abfragen und der Hotspots.</summary>
    procedure RegisterReportCommands(ACommands: TLspCommands);
    /// <summary>Befehle der Unit-Beziehungen, des Wegs zwischen Symbolen, der Wertdarstellungen, der
    /// Ereignisbehandlungen, der Datenzugriffe, der Rekursion und der geerbten Mitglieder.</summary>
    procedure RegisterUnitCommands(ACommands: TLspCommands);
    /// <summary>Gespeicherte Abfragen für die Regeln query:&lt;name&gt; (#1351).</summary>
    property Queries: ICodeQueries read FQueries;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Projects.BuildFingerprint;

{ TShellOverviews }

constructor TShellOverviews.Create(const AServices: TShellOverviewServices);
begin
  inherited Create;
  FServices := AServices;
  CreateArchitecture;
  CreateUnitViews;
end;

destructor TShellOverviews.Destroy;
begin
  FreeAndNil(FSymbolPath);
  FreeAndNil(FArchitecture);
  FreeAndNil(FArchitectureService);
  FreeAndNil(FQuery);
  FQueries := nil;
  FreeAndNil(FHotspots);
  FreeAndNil(FHotspotService);
  FreeAndNil(FBuildFingerprint);
  FreeAndNil(FGroupAffected);
  FreeAndNil(FBuildSnapshots);
  FreeAndNil(FInterfaceChange);
  FreeAndNil(FUnitRelations);
  FreeAndNil(FUnitRelationsGraph);
  FreeAndNil(FDebugDisplay);
  FreeAndNil(FEventHandlers);
  FreeAndNil(FDataAccessSites);
  FreeAndNil(FRecursion);
  FreeAndNil(FInheritedMembers);
  inherited Destroy;
end;

procedure TShellOverviews.RegisterGroupAffected(ACommands: TLspCommands);
begin
  ACommands.RegisterConcurrent(TLspBuildSnapshots.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FBuildSnapshots.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspGroupAffected.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FGroupAffected.Execute(AArguments);
    end);
end;

function TShellOverviews.SnapshotFilesOf(const AProject, AConfig, APlatform: string;
  out AFiles: TArray<TSnapshotFile>; out APending: Boolean): Boolean;
var
  mFiles: TArray<TFingerprintFile>;
  mFile: TFingerprintFile;
  mItem: TSnapshotFile;
begin
  AFiles := nil;
  Result := FBuildFingerprint.CurrentFiles(AProject, AConfig, APlatform, mFiles, APending);
  for mFile in mFiles do
  begin
    mItem.Path := mFile.Path;
    mItem.Hash := mFile.Hash;
    AFiles := AFiles + [mItem];
  end;
end;

function TShellOverviews.FingerprintOf(const AProject, AConfig, APlatform, ACompiler: string): TJSONObject;
var
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  // Der Fingerabdruck eines Projekts als Objekt (mode check); der Aufrufer übernimmt es.
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.Create
      .AddPair('project', AProject)
      .AddPair('config', AConfig)
      .AddPair('platform', APlatform)
      .AddPair('compiler', ACompiler));
    mAnswer := FBuildFingerprint.Execute(mArguments);
  finally
    mArguments.Free;
  end;
  Result := mAnswer as TJSONObject;
end;

function TShellOverviews.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FServices.ReadText(AFileName, AText);
end;

procedure TShellOverviews.CreateArchitecture;
begin
  // Architekturübersicht (#1118): Fundstellen der uses-Einträge mit den Defines des Projekts der Datei.
  FArchitectureService := TArchitectureService.Create(FServices.Index, ReadText, FServices.DefinesOf);
  FArchitecture := TLspArchitecture.Create(FArchitectureService, FServices.ArchitectureSourceFor);
  // Code-Abfragen (#1351): ein Dienst für Fenster, Befehl und die Regeln query:<name>.
  FQueries := TCodeQueryService.Create(FServices.QuerySource);
  FQuery := TQueryRequests.Create(FQueries, FServices.QuerySettingsFor);
  // Hotspots (#1354): Komplexität aus geöffneten Dokumenten bzw. der Platte.
  FHotspotService := THotspotService.Create(FServices.Index, ReadText);
  FHotspots := TLspHotspots.Create(FHotspotService, FServices.HotspotSourceFor);
end;

procedure TShellOverviews.CreateUnitViews;
begin
  // Unit-Beziehungen (#593): Wurzel und Namensräume wie die Architektur; die uses-Analyse der Code-Aktionen
  // entsteht in der Komposition erst später, daher über UsesContextFor.
  // Je Projekt der Gruppe ein eigener Graph (#3075): Reiterwechsel gleichen nur ab.
  FUnitRelationsGraph := TUsesGraphService.Create(FServices.Index, TUsesGraphOptions.Default,
    TUsesGraphService.cProjectCapacity);
  FUnitRelations := TLspUnitRelations.Create(FUnitRelationsGraph, ReadText, FServices.DefinesOf,
    FServices.UsesContextFor, FServices.UnitRelationsOptionsFor);
  // Kosten der tatsächlichen Änderung beim Speichern (#2636): derselbe Graph je Projekt.
  FInterfaceChange := TLspInterfaceChange.Create(FUnitRelationsGraph, ReadText, FServices.UnitRelationsOptionsFor);
  // Fingerabdruck eines Builds (#569): derselbe Graph je Projekt, die Include-Dateien aus dem Index.
  FBuildFingerprint := TLspBuildFingerprint.Create(FUnitRelationsGraph, FServices.Index, ReadText,
    FServices.UnitRelationsOptionsFor, '', nil);
  // Betroffene Projekte der Gruppe (#565): ein Fingerabdruck je Projekt, derselbe Dienst.
  FGroupAffected := TLspGroupAffected.Create(FingerprintOf, ReadText);
  // Schnappschüsse erfolgreicher Builds (#555): die Dateien des Projekts liefert derselbe Dienst.
  FBuildSnapshots := TLspBuildSnapshots.Create(SnapshotFilesOf, '');
  // Weg zwischen Symbolen (#1117): eigener Uses-Graph samt Bibliotheks-Units, Fundstellen wie oben.
  FSymbolPath := TLspSymbolPath.Create(FServices.Index, ReadText, FServices.DefinesOf, FServices.EnsureUnit,
    FServices.SymbolPathSourceFor);
  // Wertdarstellungen (#854): Dateien wie die TODO-Übersicht, Typen und Vorfahren aus dem Index.
  FDebugDisplay := TLspDebugDisplay.Create(FServices.MetricsSourceFor, ReadText);
  FDebugDisplay.Index := FServices.Index;
  FEventHandlers := TLspEventHandlers.Create(FServices.MetricsSourceFor, ReadText);
  FEventHandlers.Index := FServices.Index;
  // Datenzugriffe (#870): Typen der Empfänger und ihre Vorfahren über die Namensauflösung.
  FDataAccessSites := TLspDataAccessSites.Create(FServices.MetricsSourceFor, ReadText, FServices.Index,
    FServices.EnsureUnit, FServices.Namespaces);
  // Rekursionssymbole im Editorrand (#623).
  FRecursion := TLspRecursion.Create(ReadText);
  // Geerbte Mitglieder je Vorfahr (#2581) mit der Namensauflösung wie die Datenzugriffe.
  FInheritedMembers := TLspInheritedMembers.Create(FServices.Index, ReadText, FServices.EnsureUnit,
    FServices.Namespaces);
end;

procedure TShellOverviews.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FArchitecture.Attach(ADispatcher);
  FQuery.Attach(ADispatcher);
  FHotspots.Attach(ADispatcher);
  FUnitRelations.Attach(ADispatcher);
  FSymbolPath.Attach(ADispatcher);
end;

procedure TShellOverviews.RegisterReportCommands(ACommands: TLspCommands);
begin
  // Lesende Befehle laufen nebenläufig wie die gleichnamigen Anfragen (sonst Stau hinter langen
  // Befehlen); Berichte speichern und uses ändern bleiben in der Reihenfolge der Nachrichten.
  ACommands.RegisterConcurrent(TLspArchitecture.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FArchitecture.Execute(AArguments);
    end);
  ACommands.Register(TLspArchitecture.cSaveCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FArchitecture.SaveReport(AArguments);
    end);
  ACommands.RegisterConcurrent(TQueryRequests.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FQuery.Execute(AArguments);
    end);
  // Hotspots (#1354): nebenläufig; gerechnet wird im Hintergrund, die Antwort kommt sofort (sonst "pending").
  ACommands.RegisterConcurrent(TLspHotspots.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FHotspots.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspHotspots.cSaveCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FHotspots.SaveReport(AArguments);
    end);
end;

procedure TShellOverviews.RegisterUnitCommands(ACommands: TLspCommands);
begin
  // Lesend und threadsicher wie die Anfragen atlas/unitRelations und atlas/symbolPath: nebenläufig.
  ACommands.RegisterConcurrent(TLspUnitRelations.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitRelations.Execute(AArguments);
    end);
  ACommands.Register(TLspUnitRelations.cMoveCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitRelations.Move(AArguments);
    end);
  ACommands.Register(TLspUnitRelations.cRemoveCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitRelations.Remove(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspUnitRelations.cCostCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitRelations.Cost(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspBuildFingerprint.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FBuildFingerprint.Execute(AArguments);
    end);
  RegisterGroupAffected(ACommands);
  ACommands.RegisterConcurrent(TLspInterfaceChange.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FInterfaceChange.Execute(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspUnitRelations.cUseUnitCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitRelations.UseUnitInfo(AArguments);
    end);
  ACommands.RegisterConcurrent(TLspSymbolPath.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FSymbolPath.Execute(AArguments);
    end);
  ACommands.Register(TLspDebugDisplay.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FDebugDisplay.Execute(AArguments);
    end);
  ACommands.Register(TLspEventHandlers.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FEventHandlers.Execute(AArguments);
    end);
  ACommands.Register(TLspDataAccessSites.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FDataAccessSites.Execute(AArguments);
    end);
  RegisterCodeCommands(ACommands);
end;

procedure TShellOverviews.RegisterCodeCommands(ACommands: TLspCommands);
begin
  ACommands.RegisterConcurrent(TLspRecursion.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FRecursion.Execute(AArguments);
    end);
  // Aufrufe je Methode für die Gliederung (#2580).
  ACommands.RegisterConcurrent(TLspRecursion.cUnitCallsCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FRecursion.ExecuteUnitCalls(AArguments);
    end);
  // Geerbte Mitglieder (#2581): löst Namen über den Index auf, daher wie die Datenzugriffe der Reihe nach.
  ACommands.Register(TLspInheritedMembers.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FInheritedMembers.Execute(AArguments);
    end);
end;

end.
