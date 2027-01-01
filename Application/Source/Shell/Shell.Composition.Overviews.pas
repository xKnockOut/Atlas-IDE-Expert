/// <summary>Übersichten des Servers: Architektur, Code-Abfragen, Hotspots, Unit-Beziehungen und weitere.</summary>
/// <remarks>
/// Host-Rolle Shell: Übersichten des Servers. Architektur (#1118), Code-Abfragen (#1351), Hotspots (#1354),
/// Unit-Beziehungen (#593), Weg zwischen Symbolen (#1117), Wertdarstellungen (#854), Ereignisbehandlungen,
/// Aufrufstellen von Datenzugriffen (#870) und Rekursionssymbole (#623). Die Komposition reicht Index, Quelltext,
/// Defines und die Datenquellen der
/// Arbeitsbereiche als Dienste herein.</remarks>
unit Shell.Composition.Overviews;

interface

uses
  Atlas.Common.Pascal.Contract,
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
  Lsp.Adapters.Architecture,
  Atlas.Common.Query.Requests,
  Lsp.Adapters.Hotspots,
  Atlas.Common.Projects.BuildSnapshots,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.SymbolPath,
  Lsp.Contract.Metrics,
  Lsp.Contract.Projects,
  Lsp.Contract.Diagnostics;

type
  /// <summary>Was die Übersichten von der Komposition brauchen.</summary>
  TShellOverviewServices = record
    Index: ISymbolIndex;
    ReadText: TMetricsReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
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
    /// <summary>Architekturübersicht (#1118): Dienst mit Zwischenspeicher je Index-Generation.</summary>
    FArchitectureService: TArchitectureService;
    /// <summary>Anfragen und Befehle der Berichte: Architektur und Hotspots.</summary>
    FReportRequests: TArray<IJsonRpcFeature>;
    FReportCommands: TArray<IServerCommandFeature>;
    /// <summary>Anfragen und Befehle zu Units: Beziehungen, Weg zwischen Symbolen, Fingerabdruck, Rekursion, geerbte
    /// Mitglieder und die Suchen des Debuggers (#854, #870).</summary>
    FUnitRequests: TArray<IJsonRpcFeature>;
    FUnitCommands: TArray<IServerCommandFeature>;
    /// <summary>Code-Abfragen (#1351): Dienst mit Zwischenspeicher je Index-Stand für atlas/query, das Fenster
    /// „Atlas-Abfrage“ und die Regeln query:&lt;name&gt;.</summary>
    FQueries: ICodeQueries;
    FQuery: TQueryRequests;
    /// <summary>Hotspots (#1354): Dienst mit Zwischenspeicher je Stand der Versionsverwaltung und
    /// Index-Generation.</summary>
    FHotspotService: THotspotService;
    /// <summary>Unit-Beziehungen (#593): eigener Uses-Graph mit Bibliotheks-Units.</summary>
    FUnitRelationsGraph: TUsesGraphService;
    /// <summary>Fingerabdruck eines Builds (#569): Vergleich des Stands mit dem des letzten erfolgreichen Builds.</summary>
    FBuildFingerprint: ILspBuildFingerprint;
    /// <summary>Quelltext über den Dienst; als eigene Methode an alle Leser mit ihren eigenen Typen.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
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
    /// <summary>Legt die Suchen an, die der Debugger braucht, und hängt sie an FUnitCommands.</summary>
    procedure AddDebugViews;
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
  Atlas.Common.Architecture.Contract,
  Atlas.Common.Projects.Contract,
  Lsp.Adapters.UnitRelations,
  Lsp.Adapters.InterfaceChange,
  Lsp.Adapters.GroupAffected,
  Lsp.Adapters.BuildSnapshots,
  Lsp.Adapters.DebugDisplay,
  Lsp.Adapters.EventHandlers,
  Lsp.Adapters.DataAccessSites,
  Lsp.Adapters.Recursion,
  Lsp.Adapters.InheritedMembers,
  Lsp.Providers.BuildFingerprint;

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
  // Features vor ihren Diensten.
  FReportRequests := nil;
  FReportCommands := nil;
  FUnitRequests := nil;
  FUnitCommands := nil;
  FBuildFingerprint := nil;
  FreeAndNil(FArchitectureService);
  FreeAndNil(FQuery);
  FQueries := nil;
  FreeAndNil(FHotspotService);
  FreeAndNil(FUnitRelationsGraph);
  inherited Destroy;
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
var
  mArchitecture: TLspArchitecture;
  mHotspots: TLspHotspots;
begin
  // Architekturübersicht (#1118): Fundstellen der uses-Einträge mit den Defines des Projekts der Datei.
  FArchitectureService := TArchitectureService.Create(FServices.Index, ReadText, FServices.DefinesOf);
  mArchitecture := TLspArchitecture.Create(FArchitectureService, FServices.ArchitectureSourceFor);
  // Code-Abfragen (#1351): ein Dienst für Fenster, Befehl und die Regeln query:<name>.
  FQueries := TCodeQueryService.Create(FServices.QuerySource);
  FQuery := TQueryRequests.Create(FQueries, FServices.QuerySettingsFor);
  // Hotspots (#1354): Komplexität aus geöffneten Dokumenten bzw. der Platte.
  FHotspotService := THotspotService.Create(FServices.Index, ReadText);
  mHotspots := TLspHotspots.Create(FHotspotService, FServices.HotspotSourceFor);
  FReportRequests := TArray<IJsonRpcFeature>.Create(mArchitecture, mHotspots);
  FReportCommands := TArray<IServerCommandFeature>.Create(mArchitecture, mHotspots);
end;

procedure TShellOverviews.CreateUnitViews;
var
  mRelations: TLspUnitRelations;
  mPath: TLspSymbolPath;
begin
  // Unit-Beziehungen (#593): Wurzel und Namensräume wie die Architektur; die uses-Analyse der Code-Aktionen
  // entsteht in der Komposition erst später, daher über UsesContextFor.
  // Je Projekt der Gruppe ein eigener Graph (#3075): Reiterwechsel gleichen nur ab.
  FUnitRelationsGraph := TUsesGraphService.Create(FServices.Index, TUsesGraphOptions.Default,
    TUsesGraphService.cProjectCapacity);
  mRelations := TLspUnitRelations.Create(FUnitRelationsGraph, ReadText, FServices.SourceOf, FServices.DefinesOf,
    FServices.UsesContextFor, FServices.UnitRelationsOptionsFor);
  // Weg zwischen Symbolen (#1117): eigener Uses-Graph samt Bibliotheks-Units, Fundstellen wie oben.
  mPath := TLspSymbolPath.Create(FServices.Index, ReadText, FServices.SourceOf, FServices.DefinesOf,
    FServices.EnsureUnit, FServices.SymbolPathSourceFor);
  // Fingerabdruck eines Builds (#569): derselbe Graph je Projekt, die Include-Dateien aus dem Index.
  FBuildFingerprint := TLspBuildFingerprint.Create(FUnitRelationsGraph, FServices.Index, ReadText,
    FServices.UnitRelationsOptionsFor, '', nil);
  FUnitRequests := TArray<IJsonRpcFeature>.Create(mRelations, mPath);
  FUnitCommands := TArray<IServerCommandFeature>.Create(mRelations, mPath, FBuildFingerprint,
    // Kosten der tatsächlichen Änderung beim Speichern (#2636): derselbe Graph je Projekt.
    TLspInterfaceChange.Create(FUnitRelationsGraph, ReadText, FServices.UnitRelationsOptionsFor),
    // Betroffene Projekte der Gruppe (#565): ein Fingerabdruck je Projekt, derselbe Dienst.
    TLspGroupAffected.Create(FingerprintOf, ReadText),
    // Schnappschüsse erfolgreicher Builds (#555): die Dateien des Projekts liefert derselbe Dienst.
    TLspBuildSnapshots.Create(SnapshotFilesOf, ''),
    // Rekursionssymbole im Editorrand (#623), Aufrufe je Methode für die Gliederung (#2580).
    TLspRecursion.Create(ReadText, FServices.SourceOf),
    // Geerbte Mitglieder je Vorfahr (#2581) mit der Namensauflösung wie die Datenzugriffe.
    TLspInheritedMembers.Create(FServices.Index, ReadText, FServices.SourceOf, FServices.EnsureUnit,
      FServices.Namespaces));
  AddDebugViews;
end;

procedure TShellOverviews.AddDebugViews;
var
  mDisplay: TLspDebugDisplay;
  mHandlers: TLspEventHandlers;
begin
  // Wertdarstellungen (#854): Dateien wie die TODO-Übersicht, Typen und Vorfahren aus dem Index.
  mDisplay := TLspDebugDisplay.Create(FServices.MetricsSourceFor, ReadText);
  mDisplay.Index := FServices.Index;
  mHandlers := TLspEventHandlers.Create(FServices.MetricsSourceFor, ReadText, FServices.SourceOf);
  mHandlers.Index := FServices.Index;
  // Datenzugriffe (#870): Typen der Empfänger und ihre Vorfahren über die Namensauflösung.
  FUnitCommands := FUnitCommands + TArray<IServerCommandFeature>.Create(mDisplay, mHandlers,
    TLspDataAccessSites.Create(FServices.MetricsSourceFor, ReadText, FServices.SourceOf, FServices.Index,
      FServices.EnsureUnit,
      FServices.Namespaces));
end;

procedure TShellOverviews.Attach(ADispatcher: TJsonRpcDispatcher);
var
  mFeature: IJsonRpcFeature;
begin
  for mFeature in FReportRequests + FUnitRequests do
  begin
    mFeature.Attach(ADispatcher);
  end;
  FQuery.Attach(ADispatcher);
end;

procedure TShellOverviews.RegisterReportCommands(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
begin
  for mFeature in FReportCommands do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
  ACommands.RegisterConcurrent(TQueryRequests.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FQuery.Execute(AArguments);
    end);
end;

procedure TShellOverviews.RegisterUnitCommands(ACommands: TLspCommands);
var
  mFeature: IServerCommandFeature;
begin
  for mFeature in FUnitCommands do
  begin
    mFeature.RegisterCommands(ACommands);
  end;
end;

end.
