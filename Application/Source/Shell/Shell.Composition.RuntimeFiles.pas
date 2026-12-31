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
  Core.RuntimeFiles,
  Lsp.Adapters.Commands,
  Shell.Composition.Workspaces;

type
  TShellRuntimeFiles = class
  public
    /// <summary>Host-Teile für die Laufzeitdateien: Stückliste und Suche.</summary>
    class function Host: TCoreRuntimeFilesHost; static;
    /// <summary>Einstellungen des Arbeitsbereichs zu AProject; ohne Arbeitsbereich die Vorgaben.</summary>
    class function SettingsOf(AWorkspaces: TShellWorkspaceRegistry; const AProject: string): TServerSettings;
      static;
    /// <summary>Meldet den Befehl an; ins Log nur Zahlen, keine Pfade.</summary>
    class procedure Attach(ACommands: TLspCommands; AWorkspaces: TShellWorkspaceRegistry; const ALogger: ILogger);
      static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts,
  Atlas.Common.RuntimeFiles.Contract,
  Adapters.Lsp.RuntimeFiles,
  Adapters.RuntimeFiles.Environment,
  Core.Workspace,
  Lsp.Contract,
  Lsp.RuntimeFiles,
  Shell.Composition.Platform;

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

{ TShellRuntimeFiles }

class function TShellRuntimeFiles.SettingsOf(AWorkspaces: TShellWorkspaceRegistry;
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
function FilesOf(AWorkspaces: TShellWorkspaceRegistry): ILspRuntimeFiles;
begin
  Result := TLspRuntimeFilesAdapter.New(
    function(const AProject: string): TServerSettings
    begin
      Result := TShellRuntimeFiles.SettingsOf(AWorkspaces, AProject);
    end,
    function: TCoreRuntimeFilesHost
    begin
      Result := TShellRuntimeFiles.Host;
    end);
end;

class function TShellRuntimeFiles.Host: TCoreRuntimeFilesHost;
begin
  Result := Default(TCoreRuntimeFilesHost);
  Result.Sbom := TShellPlatformAdapters.SbomHost;
  Result.Search := SearchFunc();
end;

class procedure TShellRuntimeFiles.Attach(ACommands: TLspCommands; AWorkspaces: TShellWorkspaceRegistry;
  const ALogger: ILogger);
var
  mFiles: ILspRuntimeFiles;
  mLogger: ILogger;
begin
  mLogger := ALogger;
  // Erst in eine Interface-Variable: direkt an den Aufruf übergeben würde nie freigegeben.
  mFiles := FilesOf(AWorkspaces);
  ACommands.Register(TLspRuntimeFiles.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    var
      mWatch: TStopwatch;
    begin
      mWatch := TStopwatch.StartNew;
      Result := TLspRuntimeFiles.Execute(mFiles, AArguments);
      // Nur eine Zahl ins Log: keine Pfade, keine Dateinamen.
      mLogger.Info(cTexts[TRuntimeFilesHostText.Done].Fmt([mWatch.ElapsedMilliseconds]));
    end);
end;

end.
