/// <summary>Adapter zwischen Mcp und dem Host: get_sbom bildet die Stückliste wie --sbom.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: get_sbom (#3613) fragt die Stückliste über IMcpSbom, der Host bildet sie wie
/// --sbom (TCoreSbom) mit den Einstellungen des Arbeitsbereichs. Erzeugt nur in Shell.* und in Tests; kennt nur die
/// Mcp-Contracts und den Host.</remarks>
unit Adapters.Mcp.Sbom;

interface

uses
  System.SysUtils,
  Mcp.Contract.Sbom,
  Mcp.Contract.Workspace,
  Core.Sbom;

type
  TMcpSbomAdapter = class(TInterfacedObject, IMcpSbom)
  private
    FWorkspace: IMcpWorkspace;
    FHost: TFunc<TCoreSbomHost>;
  public
    /// <summary>AHost liefert den Host der Stückliste (Delphi-Installation, Dateizugriff).</summary>
    constructor Create(const AWorkspace: IMcpWorkspace; const AHost: TFunc<TCoreSbomHost>);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AWorkspace: IMcpWorkspace; const AHost: TFunc<TCoreSbomHost>): IMcpSbom; static;
    /// <inheritdoc/>
    function Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Localization.RequestTexts,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Root,
  Core.Sbom.Vulnerabilities;

/// <summary>AName ab ARoot; absolute Pfade bleiben, leere auch.</summary>
function UnderRoot(const ARoot, AName: string): string;
begin
  Result := AName;
  if (AName <> '') and not TPath.IsPathRooted(AName) and (ARoot <> '') then
  begin
    Result := TPath.Combine(ARoot, AName);
  end;
end;

function RequestOf(const AQuery: TMcpSbomQuery; out ARequest: TCoreSbomRequest; out AError: string): Boolean;
begin
  ARequest := Default(TCoreSbomRequest);
  AError := '';
  Result := TSbom.TryParseFormat(AQuery.Format, ARequest.Format);
  if not Result then
  begin
    AError := TRequestTexts.Choice('format', ['cyclonedx', 'spdx']);
    Exit;
  end;
  ARequest.Target := UnderRoot(AQuery.Root, AQuery.Project);
  if ARequest.Target = '' then
  begin
    ARequest.Target := AQuery.Root;
  end;
  ARequest.Config := AQuery.Config;
  ARequest.Platform := AQuery.Platform;
  ARequest.MapFile := UnderRoot(AQuery.Root, AQuery.Map);
  ARequest.OutputFile := UnderRoot(AQuery.Root, AQuery.Output);
  ARequest.DryRun := AQuery.DryRun;
end;

/// <summary>Zusammenfassung und JSON je Projekt, durch eine Leerzeile getrennt.</summary>
function TextOf(const AEntries: TArray<TCoreSbomEntry>; AFormat: TSbomFormat): string;
var
  mEntry: TCoreSbomEntry;
begin
  Result := '';
  for mEntry in AEntries do
  begin
    if Result <> '' then
    begin
      Result := Result + #10#10;
    end;
    Result := Result + mEntry.Summary(AFormat) + #10#10 + mEntry.Json(AFormat);
  end;
end;

{ TMcpSbomAdapter }

constructor TMcpSbomAdapter.Create(const AWorkspace: IMcpWorkspace; const AHost: TFunc<TCoreSbomHost>);
begin
  inherited Create;
  FWorkspace := AWorkspace;
  FHost := AHost;
end;

class function TMcpSbomAdapter.New(const AWorkspace: IMcpWorkspace; const AHost: TFunc<TCoreSbomHost>): IMcpSbom;
begin
  Result := TMcpSbomAdapter.Create(AWorkspace, AHost);
end;

function TMcpSbomAdapter.Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
var
  mRequest: TCoreSbomRequest;
  mSettings: TServerSettings;
  mEntries: TArray<TCoreSbomEntry>;
  mHost: TCoreSbomHost;
begin
  AText := '';
  Result := RequestOf(AQuery, mRequest, AError);
  if not Result then
  begin
    Exit;
  end;
  mSettings := FWorkspace.Settings;
  mHost := FHost();
  Result := TCoreSbom.Run(mRequest, mSettings, mHost, mEntries, AError);
  if Result then
  begin
    TCoreSbomVulnerabilities.Apply(mSettings, mHost, mEntries);
    AText := TextOf(mEntries, mRequest.Format);
  end;
end;

end.
