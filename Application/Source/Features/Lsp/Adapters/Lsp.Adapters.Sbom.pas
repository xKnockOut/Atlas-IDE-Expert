/// <summary>Befehle zur Stückliste eines Projekts: atlas.server.sbom (#3617) für den Release-Build und
/// atlas.server.sbomComponents (#3618) für das Fenster „Atlas Components“.</summary>
unit Lsp.Adapters.Sbom;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Projects,
  Lsp.Contract.Sbom,
  Lsp.Internals.SbomComponents;

type
  /// <summary>Meldet beide Befehle an und hält die Rechnung im Hintergrund.</summary>
  TLspSbom = class(TInterfacedObject, IServerCommandFeature)
  private
    FRunner: TLspSbomRunner;
    FReadText: TLspProjectTextReader;
    /// <summary>Hintergrundrechnung: Die uses-Hülle großer Projektgruppen braucht länger als das Zeitlimit einer
    /// Anfrage, der Client fragt nach "pending" wieder.</summary>
    FJobs: TLspSbomJobs;
    /// <summary>Stückliste, mit "background": true im Hintergrund, sonst sofort (Build-Pipeline); der Aufrufer
    /// übernimmt das Ergebnis.</summary>
    function ExecuteSbom(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Komponenten im Hintergrund, ohne eine Datei zu schreiben; der Aufrufer übernimmt das
    /// Ergebnis.</summary>
    function ExecuteComponents(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>ARunner bildet die Stückliste, AReadText liest das Programm (.dpr) für die Fundstellen.</summary>
    constructor Create(const ARunner: TLspSbomRunner; const AReadText: TLspProjectTextReader);
    /// <summary>Wartet auf eine laufende Rechnung.</summary>
    destructor Destroy; override;
    /// <summary>Meldet beide Befehle nebenläufig an.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

implementation

uses
  Lsp.Internals.ProjectSbom;

{ TLspSbom }

constructor TLspSbom.Create(const ARunner: TLspSbomRunner; const AReadText: TLspProjectTextReader);
begin
  inherited Create;
  FRunner := ARunner;
  FReadText := AReadText;
  FJobs := TLspSbomJobs.Create(nil);
end;

destructor TLspSbom.Destroy;
begin
  FJobs.Free;
  inherited Destroy;
end;

function TLspSbom.ExecuteSbom(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FJobs.Sbom(AArguments, FRunner, FReadText);
end;

function TLspSbom.ExecuteComponents(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FJobs.Components(AArguments, FRunner, FReadText);
end;

procedure TLspSbom.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(TLspProjectSbom.cCommand, ExecuteSbom);
  ARegistrar.RegisterConcurrent(TLspSbomComponents.cCommand, ExecuteComponents);
end;

end.
