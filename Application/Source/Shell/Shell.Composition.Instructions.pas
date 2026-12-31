/// <summary>Anweisungsdateien für KI-Assistenten: Befehl atlas.server.assistantInstructions.</summary>
/// <remarks>
/// Internals-Rolle Shell: Anweisungsdateien für KI-Assistenten (#2615). Befehl atlas.server.assistantInstructions
/// für das Plugin (Stand prüfen bzw. schreiben, Arbeitsbereich zur URI, sonst der einzige) und das Lesen und
/// atomare Schreiben auf der Platte, das auch die Kommandozeile nutzt. Logik in Rules.InstructionFiles.</remarks>
unit Shell.Composition.Instructions;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Configuration.Contract,
  Lsp.Adapters.Commands,
  Rules.InstructionFiles,
  Shell.Composition.Workspaces;

type
  TShellInstructions = class
  public
    /// <summary>Meldet den Befehl an; ins Log nur Zahlen, keine Pfade.</summary>
    class procedure Attach(ACommands: TLspCommands; AWorkspaces: TShellWorkspaceRegistry;
      const ALogger: ILogger); static;
    /// <summary>Stand bzw. Schreiben der Anweisungsdateien unter ARoot mit den eingebauten Regeln, Sprache wie
    /// die Prompts (mcp.promptLanguage).</summary>
    class function Run(const ARoot: string; const ASettings: TServerSettings;
      AWrite: Boolean): TArray<TInstructionsFile>; static;
  end;

implementation

uses
  Mcp.Settings,
  System.JSON,
  System.IOUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Providers.DiskFileSystem,
  Rules.Builtin,
  Core.Workspace;

function ReadInstructions(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  ABytes := nil;
  Result := FileExists(AFileName);
  if Result then
  begin
    ABytes := TFile.ReadAllBytes(AFileName);
  end;
end;

function WriteInstructions(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
var
  mDisk: IIndexFileSystem;
begin
  // Atomar wie die Baseline: Ein Assistent, der die Datei gerade liest, sieht nie einen halben Stand.
  mDisk := TDiskIndexFileSystem.Create;
  Result := mDisk.WriteBytes(AFileName, ABytes, AError);
end;

/// <summary>Ordner der atlas.json und Einstellungen des Arbeitsbereichs zu AUri (sonst des einzigen); False ohne.
/// </summary>
function TryWorkspace(AWorkspaces: TShellWorkspaceRegistry; const AUri: string; out ARoot: string;
  out ASettings: TServerSettings): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  ARoot := '';
  ASettings := Default(TServerSettings);
  System.TMonitor.Enter(AWorkspaces.Lock);
  try
    mWorkspace := AWorkspaces.Pick(TDocumentUris.ToPath(AUri));
    Result := mWorkspace <> nil;
    if Result then
    begin
      ARoot := mWorkspace.Configuration.ConfigRoot;
      ASettings := mWorkspace.Configuration.Settings;
    end;
  finally
    System.TMonitor.Exit(AWorkspaces.Lock);
  end;
end;

{ TShellInstructions }

class function TShellInstructions.Run(const ARoot: string; const ASettings: TServerSettings;
  AWrite: Boolean): TArray<TInstructionsFile>;
var
  mInstructions: TRuleInstructionFiles;
begin
  mInstructions := TRuleInstructionFiles.Create(ReadInstructions, WriteInstructions);
  try
    Result := mInstructions.Run(ARoot, ASettings, BuiltinRules, TMcpSettings.From(ASettings).TextLanguage, AWrite);
  finally
    mInstructions.Free;
  end;
end;

class procedure TShellInstructions.Attach(ACommands: TLspCommands; AWorkspaces: TShellWorkspaceRegistry;
  const ALogger: ILogger);
var
  mLogger: ILogger;
begin
  mLogger := ALogger;
  ACommands.Register(TRuleInstructionFiles.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    var
      mRoot: string;
      mSettings: TServerSettings;
      mFiles: TArray<TInstructionsFile>;
    begin
      if not TryWorkspace(AWorkspaces, TRuleInstructionFiles.UriOf(AArguments), mRoot, mSettings) then
      begin
        Exit(TRuleInstructionFiles.ToJson(nil));
      end;
      mFiles := Run(mRoot, mSettings, TRuleInstructionFiles.WriteRequested(AArguments));
      mLogger.Info(Format('Instructions for AI assistants: %d files, %d stale',
        [Length(mFiles), TRuleInstructionFiles.StaleCount(mFiles)]));
      Result := TRuleInstructionFiles.ToJson(mFiles);
    end);
end;

end.
