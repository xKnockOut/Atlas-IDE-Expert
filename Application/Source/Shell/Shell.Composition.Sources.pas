/// <summary>Reicht die Datenquellen der Übersichten und Analysen an die Features weiter.</summary>
/// <remarks>
/// Host-Rolle Shell: gibt die Quellen aus Core.Workspace.Sources in den Funktionstypen heraus, die Lsp und die Abfragen
/// erwarten: Metriken (#66), Architektur (#1118), Hotspots (#1354), Code-Abfragen (#1351), Unit-Beziehungen (#593),
/// Weg zwischen Symbolen (#1117) und Begründungen (#1123).</remarks>
unit Shell.Composition.Sources;

interface

uses
  Atlas.Common.Query.Requests,
  Atlas.Common.Query.Service,
  Lsp.Adapters.Architecture,
  Lsp.Adapters.Hotspots,
  Lsp.Adapters.Hover,
  Lsp.Adapters.SymbolPath,
  Lsp.Contract.Metrics,
  Lsp.Contract.Projects,
  Core.Workspace.Sources,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Datenquellen der Übersichten und Analysen je Datei bzw. Projekt.</summary>
  TShellSources = class
  private
    FSources: TCoreWorkspaceSources;
  public
    /// <summary>Quellen mit den Diensten AServices; die Versionsverwaltung der Hotspots setzt die Shell.</summary>
    constructor Create(const AServices: TCoreSourcesServices; const AEncodings: IFileEncodings);
    destructor Destroy; override;
    /// <summary>Quelle der Metriken als Funktion.</summary>
    function MetricsSource: TLspMetricsSourceFunc;
    /// <summary>Quelle der Architektur als Funktion.</summary>
    function ArchitectureSource: TLspArchitectureSourceFunc;
    /// <summary>Quelle der Code-Abfragen als Funktion.</summary>
    function QuerySource: TQuerySourceFunc;
    /// <summary>Einstellungen der Code-Abfragen als Funktion.</summary>
    function QuerySettings: TQueryRequestSettingsFunc;
    /// <summary>Quelle der Hotspots als Funktion.</summary>
    function HotspotSource: TLspHotspotSourceFunc;
    /// <summary>Optionen der Unit-Beziehungen als Funktion.</summary>
    function UnitRelationsOptions: TLspUnitRelationsOptionsFunc;
    /// <summary>Quelle für den Weg zwischen Symbolen als Funktion.</summary>
    function SymbolPathSource: TLspSymbolPathSourceFunc;
    /// <summary>Optionen der Begründungen im Hover als Funktion.</summary>
    function RationaleOptions: THoverRationaleProvider;
  end;

implementation

uses
  System.SysUtils,
  Adapters.VersionControl.Hotspots,
  Atlas.Common.Architecture.Contract,
  Atlas.Common.Architecture.Service,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Hotspots.Contract,
  Atlas.Common.Hotspots.Service,
  Atlas.Common.Semantics.Rationale,
  Shell.Composition.Platform;

{ TShellSources }

constructor TShellSources.Create(const AServices: TCoreSourcesServices; const AEncodings: IFileEncodings);
var
  mServices: TCoreSourcesServices;
begin
  inherited Create;
  mServices := AServices;
  mServices.HotspotVcs :=
    procedure(const ARoot: string; const ASettings: TServerSettings; out AVcs: IHotspotVcs; out AError: string)
    begin
      THotspotVcsTool.Detect(TShellPlatformAdapters.VcsAccess(AEncodings), ARoot, ASettings, AVcs, AError);
    end;
  FSources := TCoreWorkspaceSources.Create(mServices);
end;

destructor TShellSources.Destroy;
begin
  FreeAndNil(FSources);
  inherited Destroy;
end;

function TShellSources.MetricsSource: TLspMetricsSourceFunc;
begin
  Result :=
    function(const AFileName: string; AProject: Boolean; out ASource: TLspMetricsSource): Boolean
    var
      mSource: TCoreProjectSource;
    begin
      Result := FSources.MetricsSourceFor(AFileName, AProject, mSource);
      ASource := Default(TLspMetricsSource);
      ASource.Settings := mSource.Settings;
      ASource.Root := mSource.Root;
      ASource.Title := mSource.Title;
      ASource.Files := mSource.Files;
    end;
end;

function TShellSources.ArchitectureSource: TLspArchitectureSourceFunc;
begin
  Result :=
    function(const AFileName, AScope: string; out ARequest: TArchitectureRequest;
      out ASettings: TServerSettings): Boolean
    begin
      Result := FSources.ArchitectureSourceFor(AFileName, AScope, ARequest, ASettings);
    end;
end;

function TShellSources.QuerySource: TQuerySourceFunc;
begin
  Result := FSources.QuerySource();
end;

function TShellSources.QuerySettings: TQueryRequestSettingsFunc;
begin
  Result := FSources.QuerySettings();
end;

function TShellSources.HotspotSource: TLspHotspotSourceFunc;
begin
  Result :=
    function(const AFileName: string; out ARequest: THotspotRequest; out ASettings: TServerSettings;
      out AVcs: IHotspotVcs; out AError: string): Boolean
    begin
      Result := FSources.HotspotSourceFor(AFileName, ARequest, ASettings, AVcs, AError);
    end;
end;

function TShellSources.UnitRelationsOptions: TLspUnitRelationsOptionsFunc;
begin
  Result :=
    function(const AFileName: string): TUsesGraphOptions
    begin
      Result := FSources.UnitRelationsOptionsFor(AFileName);
    end;
end;

function TShellSources.SymbolPathSource: TLspSymbolPathSourceFunc;
begin
  Result :=
    function(const AFileName: string; out ASettings: TServerSettings; out ANamespaces: TArray<string>): Boolean
    begin
      Result := FSources.SymbolPathSourceFor(AFileName, ASettings, ANamespaces);
    end;
end;

function TShellSources.RationaleOptions: THoverRationaleProvider;
begin
  Result :=
    function(const AUri: string): TRationaleOptions
    begin
      Result := FSources.RationaleOptionsFor(AUri);
    end;
end;

end.
