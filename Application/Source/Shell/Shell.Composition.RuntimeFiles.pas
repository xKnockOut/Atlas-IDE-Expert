/// <summary>Komposition der Laufzeitdateien: was Core.RuntimeFiles von außen braucht.</summary>
/// <remarks>
/// Komposition der Laufzeitdateien (#573): setzt zusammen, was Core.RuntimeFiles von außen braucht, aber nicht selbst
/// erzeugt (docs/Architektur.md, „Importregeln“): die Host-Teile der Stückliste (Delphi-Installation, Dateizugriff) und
/// die Suchordner des Rechners (System, PATH). Meldet den Befehl atlas.server.runtimeFiles an; die Einstellungen kommen
/// vom Arbeitsbereich zur Projektdatei.</remarks>
unit Shell.Composition.RuntimeFiles;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Core.RuntimeFiles,
  Core.Workspace.Registry,
  Atlas.Common.Documents.Contract;

type
  TShellRuntimeFiles = class
  public
    /// <summary>Host-Teile für die Laufzeitdateien: Stückliste und Suche.</summary>
    class function Host(const AEncodings: IFolderEncodings): TCoreRuntimeFilesHost; static;
    /// <summary>Einstellungen des Arbeitsbereichs zu AProject; ohne Arbeitsbereich die Vorgaben.</summary>
    class function SettingsOf(AWorkspaces: TCoreWorkspaceRegistry; const AProject: string): TServerSettings;
      static;
    /// <summary>Befehl zum Anmelden; ins Log nur Zahlen, keine Pfade.</summary>
    class function NewFeature(AWorkspaces: TCoreWorkspaceRegistry; const ALogger: ILogger): IServerCommandFeature;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Atlas.Common.RuntimeFiles.Contract,
  Adapters.Lsp.RuntimeFiles,
  Core.RuntimeFiles.Environment,
  Core.Workspace,
  Lsp.Contract,
  Lsp.Adapters.RuntimeFiles,
  Shell.Composition.Platform,
  Adapters.JsonRpc.CommandLog;

{$SCOPEDENUMS ON}

type
  TRuntimeFilesHostText = (Done);

const
  cTexts: array[TRuntimeFilesHostText] of TAtlasText = (
    (De: 'Laufzeitdateien ermittelt: %d ms'; En: 'Runtime files determined: %d ms'));

{$SCOPEDENUMS OFF}

function SearchFunc: TFunc<string, TRuntimeSearch>;
begin
  Result :=
    function(APlatform: string): TRuntimeSearch
    begin
      Result := TRuntimeFilesEnvironment.Search(APlatform);
    end;
end;

/// <summary>Protokollzeile: nur eine Zahl, keine Pfade, keine Dateinamen.</summary>
function DoneLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := cTexts[TRuntimeFilesHostText.Done].Fmt([AElapsedMs]);
end;

{ TShellRuntimeFiles }

class function TShellRuntimeFiles.SettingsOf(AWorkspaces: TCoreWorkspaceRegistry;
  const AProject: string): TServerSettings;
var
  mWorkspace: TCoreWorkspace;
begin
  Result := Default(TServerSettings);
  System.TMonitor.Enter(AWorkspaces.Lock);
  try
    mWorkspace := AWorkspaces.Pick(TDocumentUris.PathOrSelf(AProject));
    if mWorkspace <> nil then
    begin
      Result := mWorkspace.Configuration.Settings;
    end;
  finally
    System.TMonitor.Exit(AWorkspaces.Lock);
  end;
end;

/// <summary>Adapter des Befehls; in eigener Routine, damit der Rahmen der Methodenreferenzen nicht den Adapter
/// selbst festhält (Leck).</summary>
function FilesOf(AWorkspaces: TCoreWorkspaceRegistry): ILspRuntimeFiles;
begin
  Result := TLspRuntimeFilesAdapter.New(
    function(const AProject: string): TServerSettings
    begin
      Result := TShellRuntimeFiles.SettingsOf(AWorkspaces, AProject);
    end,
    function: TCoreRuntimeFilesHost
    begin
      Result := TShellRuntimeFiles.Host(AWorkspaces.Encodings);
    end);
end;

class function TShellRuntimeFiles.Host(const AEncodings: IFolderEncodings): TCoreRuntimeFilesHost;
begin
  Result := Default(TCoreRuntimeFilesHost);
  Result.Sbom := TShellPlatformAdapters.SbomHost(AEncodings);
  Result.Search := SearchFunc();
end;

class function TShellRuntimeFiles.NewFeature(AWorkspaces: TCoreWorkspaceRegistry;
  const ALogger: ILogger): IServerCommandFeature;
begin
  Result := TLoggedServerFeature.Create(TLspRuntimeFiles.Create(FilesOf(AWorkspaces)), TLspRuntimeFiles.cCommand,
    ALogger, DoneLine);
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.RuntimeFiles', cTexts);

end.
