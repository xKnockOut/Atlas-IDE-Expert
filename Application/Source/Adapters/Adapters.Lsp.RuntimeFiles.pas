/// <summary>Adapter zwischen Core und Lsp: atlas.server.runtimeFiles ermittelt die Laufzeitdateien über
/// Core.RuntimeFiles.</summary>
/// <remarks>
/// Host-Adapter zwischen Core und Lsp: atlas.server.runtimeFiles (#573) fragt ILspRuntimeFiles; die Laufzeitdateien
/// ermittelt Core.RuntimeFiles mit den Einstellungen des Arbeitsbereichs, zu dem das Projekt gehört. Erzeugt nur in
/// Shell.Composition.*; kennt nur Lsp.Contract und Core.</remarks>
unit Adapters.Lsp.RuntimeFiles;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Core.RuntimeFiles,
  Lsp.Contract;

type
  /// <summary>Einstellungen des Arbeitsbereichs zur Projektdatei AProject.</summary>
  TLspRuntimeFilesSettings = reference to function(const AProject: string): TServerSettings;

  TLspRuntimeFilesAdapter = class(TInterfacedObject, ILspRuntimeFiles)
  private
    FSettings: TLspRuntimeFilesSettings;
    FHost: TFunc<TCoreRuntimeFilesHost>;
  public
    /// <summary>Adapter mit den Einstellungen ASettings; AHost liefert je Anfrage den Zugang zum Host.</summary>
    constructor Create(const ASettings: TLspRuntimeFilesSettings; const AHost: TFunc<TCoreRuntimeFilesHost>);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const ASettings: TLspRuntimeFilesSettings;
      const AHost: TFunc<TCoreRuntimeFilesHost>): ILspRuntimeFiles; static;
    /// <inheritdoc/>
    function Run(const ARequest: TLspRuntimeFilesRequest; out AJson, AError: string): Boolean;
  end;

implementation

constructor TLspRuntimeFilesAdapter.Create(const ASettings: TLspRuntimeFilesSettings;
  const AHost: TFunc<TCoreRuntimeFilesHost>);
begin
  inherited Create;
  FSettings := ASettings;
  FHost := AHost;
end;

class function TLspRuntimeFilesAdapter.New(const ASettings: TLspRuntimeFilesSettings;
  const AHost: TFunc<TCoreRuntimeFilesHost>): ILspRuntimeFiles;
begin
  Result := TLspRuntimeFilesAdapter.Create(ASettings, AHost);
end;

function TLspRuntimeFilesAdapter.Run(const ARequest: TLspRuntimeFilesRequest; out AJson, AError: string): Boolean;
var
  mRequest: TCoreRuntimeFilesRequest;
  mEntries: TArray<TCoreRuntimeFilesEntry>;
begin
  AJson := '';
  mRequest := Default(TCoreRuntimeFilesRequest);
  mRequest.Target := ARequest.Project;
  mRequest.Config := ARequest.Config;
  mRequest.Platform := ARequest.Platform;
  Result := TCoreRuntimeFiles.Run(mRequest, FSettings(ARequest.Project), FHost(), mEntries, AError);
  if Result then
  begin
    AJson := TCoreRuntimeFiles.ToJson(mEntries);
  end;
end;

end.
