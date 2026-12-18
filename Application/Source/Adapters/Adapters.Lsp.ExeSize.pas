/// <summary>Adapter zwischen Core und Lsp: atlas.server.exeSize ermittelt die Größen über Core.ExeSize.</summary>
/// <remarks>
/// Host-Adapter zwischen Core und Lsp: atlas.server.exeSize (#559) fragt ILspExeSize; die Größen ermittelt
/// Core.ExeSize mit den Einstellungen des Arbeitsbereichs, zu dem das Projekt gehört. Erzeugt nur in
/// Shell.Composition.*; kennt nur Lsp.Contract und Core.</remarks>
unit Adapters.Lsp.ExeSize;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Core.Sbom,
  Lsp.Contract;

type
  /// <summary>Einstellungen des Arbeitsbereichs zur Projektdatei AProject.</summary>
  TLspExeSizeSettings = reference to function(const AProject: string): TServerSettings;

  TLspExeSizeAdapter = class(TInterfacedObject, ILspExeSize)
  private
    FSettings: TLspExeSizeSettings;
    FHost: TFunc<TCoreSbomHost>;
  public
    /// <summary>Adapter mit den Einstellungen ASettings; AHost liefert je Anfrage den Zugang zum Host.</summary>
    constructor Create(const ASettings: TLspExeSizeSettings; const AHost: TFunc<TCoreSbomHost>);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const ASettings: TLspExeSizeSettings; const AHost: TFunc<TCoreSbomHost>): ILspExeSize;
      static;
    /// <inheritdoc/>
    function Run(const ARequest: TLspExeSizeRequest; out AJson, AError: string): Boolean;
  end;

implementation

uses
  Core.ExeSize;

constructor TLspExeSizeAdapter.Create(const ASettings: TLspExeSizeSettings; const AHost: TFunc<TCoreSbomHost>);
begin
  inherited Create;
  FSettings := ASettings;
  FHost := AHost;
end;

class function TLspExeSizeAdapter.New(const ASettings: TLspExeSizeSettings;
  const AHost: TFunc<TCoreSbomHost>): ILspExeSize;
begin
  Result := TLspExeSizeAdapter.Create(ASettings, AHost);
end;

function TLspExeSizeAdapter.Run(const ARequest: TLspExeSizeRequest; out AJson, AError: string): Boolean;
var
  mRequest: TCoreExeSizeRequest;
  mEntries: TArray<TCoreExeSizeEntry>;
begin
  AJson := '';
  mRequest := Default(TCoreExeSizeRequest);
  mRequest.Target := ARequest.Project;
  mRequest.Config := ARequest.Config;
  mRequest.Platform := ARequest.Platform;
  mRequest.Threshold := ARequest.Threshold;
  Result := TCoreExeSize.Run(mRequest, FSettings(ARequest.Project), FHost(), mEntries, AError);
  if Result then
  begin
    AJson := TCoreExeSize.ToJson(mEntries);
  end;
end;

end.
