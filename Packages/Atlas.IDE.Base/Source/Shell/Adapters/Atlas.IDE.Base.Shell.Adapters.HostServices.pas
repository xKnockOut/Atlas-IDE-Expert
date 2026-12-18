/// <summary>Dienste des Hosts für die Features der Module: Meldungen, Sitzung, Befehle und Statusfeld.</summary>
/// <remarks>
/// IAtlasHostServices (#3093) über TAtlasIdeHost und TAtlasIdeFiles: So erreichen die Features der Module die
/// Dienste des Hosts, ohne Atlas.IDE.Base.Core.Host einzubinden. Antworten des Servers laufen gesichert über
/// TAtlasFeature.Server; die Features sichern ihre Antwort selbst. Erzeugt nur die Kompositionswurzel
/// (Atlas.IDE.Base.Shell.Composition.BaseContracts).</remarks>
unit Atlas.IDE.Base.Shell.Adapters.HostServices;

interface

uses
  System.Types,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.HostServices;

type
  TAtlasIdeHostServices = class(TInterfacedObject, IAtlasHostServices)
  public
    /// <inheritdoc/>
    procedure Message(const AText: string);
    /// <inheritdoc/>
    procedure Warning(const AText: string);
    /// <inheritdoc/>
    procedure Log(const AText: string);
    /// <inheritdoc/>
    function SessionRunning: Boolean;
    /// <inheritdoc/>
    function StartSession: Boolean;
    /// <inheritdoc/>
    function RunCommandAsync(const AScope: IAtlasModuleScope; const ACommand, AArgumentsJson: string;
      ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <inheritdoc/>
    function RunServerCommandAsync(const AScope: IAtlasModuleScope; const ACommand, AArgumentsJson: string;
      ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <inheritdoc/>
    function RunRequestAsync(const AScope: IAtlasModuleScope; const AMethod, AParamsJson: string;
      ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;
    /// <inheritdoc/>
    procedure SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>);
    /// <inheritdoc/>
    function CurrentProjectFile: string;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.Host;

{ TAtlasIdeHostServices }

procedure TAtlasIdeHostServices.Message(const AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

procedure TAtlasIdeHostServices.Warning(const AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

procedure TAtlasIdeHostServices.Log(const AText: string);
begin
  TAtlasIdeHost.Log(AText);
end;

function TAtlasIdeHostServices.SessionRunning: Boolean;
begin
  Result := TAtlasIdeHost.RunningSession <> nil;
end;

function TAtlasIdeHostServices.StartSession: Boolean;
begin
  Result := TAtlasIdeHost.ActiveSession <> nil;
end;

function TAtlasIdeHostServices.RunCommandAsync(const AScope: IAtlasModuleScope; const ACommand,
  AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasIdeHost.RunCommandAsync(AScope, TAtlasFeature.Server, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

function TAtlasIdeHostServices.RunServerCommandAsync(const AScope: IAtlasModuleScope; const ACommand,
  AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Server, ACommand, AArgumentsJson, ATimeoutMs,
    ADone);
end;

function TAtlasIdeHostServices.RunRequestAsync(const AScope: IAtlasModuleScope; const AMethod, AParamsJson: string;
  ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasIdeHost.RunRequestAsync(AScope, TAtlasFeature.Server,
    TAtlasServerRequest.Create(AMethod, AParamsJson, ATimeoutMs, ACancelled), ADone);
end;

procedure TAtlasIdeHostServices.SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>);
begin
  TAtlasIdeHost.SetStatusField(AId, AText, AHint, AOnClick);
end;

function TAtlasIdeHostServices.CurrentProjectFile: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
end;

end.
