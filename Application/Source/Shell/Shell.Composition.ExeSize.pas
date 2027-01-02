/// <summary>Komposition der Größe der exe nach Units: meldet atlas.server.exeSize an.</summary>
/// <remarks>
/// Komposition der Größe der exe nach Units (#559): meldet den Befehl atlas.server.exeSize an. Den Host der
/// Stückliste (Delphi-Installation, Dateizugriff) reicht TShellPlatformAdapters.SbomHost; die Einstellungen kommen vom Arbeitsbereich
/// zur Projektdatei.</remarks>
unit Shell.Composition.ExeSize;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Core.Workspace.Registry;

type
  TShellExeSize = class
  public
    /// <summary>Befehl zum Anmelden; ins Log nur Zahlen, keine Pfade.</summary>
    class function NewFeature(AWorkspaces: TCoreWorkspaceRegistry; const ALogger: ILogger): IServerCommandFeature;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Localization.Texts,
  Adapters.Lsp.ExeSize,
  Core.Sbom,
  Lsp.Contract,
  Lsp.Adapters.ExeSize,
  Shell.Composition.RuntimeFiles,
  Shell.Composition.Platform,
  Adapters.JsonRpc.CommandLog;

{$SCOPEDENUMS ON}

type
  TExeSizeHostText = (Done);

const
  cTexts: array[TExeSizeHostText] of TAtlasText = (
    (De: 'Größe der exe ausgewertet: %d ms'; En: 'Exe size evaluated: %d ms'));

{$SCOPEDENUMS OFF}

/// <summary>Adapter des Befehls; in eigener Routine, damit der Rahmen der Methodenreferenzen nicht den Adapter
/// selbst festhält (Leck).</summary>
function SizesOf(AWorkspaces: TCoreWorkspaceRegistry): ILspExeSize;
begin
  Result := TLspExeSizeAdapter.New(
    function(const AProject: string): TServerSettings
    begin
      Result := TShellRuntimeFiles.SettingsOf(AWorkspaces, AProject);
    end,
    function: TCoreSbomHost
    begin
      Result := TShellPlatformAdapters.SbomHost(AWorkspaces.Encodings);
    end);
end;

/// <summary>Protokollzeile: nur eine Zahl, keine Pfade, keine Unit-Namen.</summary>
function DoneLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := cTexts[TExeSizeHostText.Done].Fmt([AElapsedMs]);
end;

{ TShellExeSize }

class function TShellExeSize.NewFeature(AWorkspaces: TCoreWorkspaceRegistry;
  const ALogger: ILogger): IServerCommandFeature;
begin
  Result := TLoggedServerFeature.Create(TLspExeSize.Create(SizesOf(AWorkspaces)), TLspExeSize.cCommand, ALogger,
    DoneLine);
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.ExeSize', cTexts);

end.
