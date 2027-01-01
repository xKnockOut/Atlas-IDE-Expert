/// <summary>Compile-Host der Komposition: Editionen je Installation, Fortschritt und Auftrag zum Projekt einer
/// Datei.</summary>
/// <remarks>
/// Baut den Compile-Host der Komposition: Editionen je Installation (#261), Fortschritt und den Auftrag zum
/// Projekt einer Datei.</remarks>
unit Shell.Composition.CompileSetup;

interface

uses
  Atlas.Common.Logging.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Compiler.Contract,
  Core.Compiler,
  Core.CompileHost,
  Core.Workspace.Registry;

type
  TShellCompileWorkspacesFunc = reference to function: TCoreWorkspaceRegistry;

  /// <summary>Was der Compile-Host von der Komposition braucht.</summary>
  TShellCompileSetupServices = record
    Logger: ILogger;
    Transport: IJsonRpcTransport;
    Process: ICompilerProcess;
    /// <summary>Fragt erst beim Auftrag: Die Arbeitsbereiche entstehen nach dem Compile-Host.</summary>
    Workspaces: TShellCompileWorkspacesFunc;
    /// <summary>Meldungen der Dateien neu veröffentlichen.</summary>
    Publish: TCoreCompilePublish;
  end;

  /// <summary>Legt den Compile-Host an.</summary>
  TShellCompileSetup = class
  public
    /// <summary>Neuer Compile-Host mit den Diensten AServices.</summary>
    class function NewHost(const AServices: TShellCompileSetupServices): TCoreCompileHost; static;
    /// <summary>Auftrag für das Projekt zu AFileName ('' = einziger Ordner); False ohne Projekt oder Installation
    /// (Grund in AError).</summary>
    class function JobFor(AWorkspaces: TCoreWorkspaceRegistry; const AFileName: string; out AJob: TCoreCompileJob;
      out AError: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.WorkDoneProgress,
  Core.Workspace,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TCompileSetupText = (NoFolder);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCompileSetupText] of TAtlasText = (
    (De: 'Kein Ordner mit Projekt geöffnet'; En: 'No folder with a project open'));

{ TShellCompileSetup }

class function TShellCompileSetup.NewHost(const AServices: TShellCompileSetupServices): TCoreCompileHost;
var
  mServices: TCoreCompileServices;
  mLogger: ILogger;
  mWorkspaces: TShellCompileWorkspacesFunc;
begin
  mLogger := AServices.Logger;
  mWorkspaces := AServices.Workspaces;
  mServices := Default(TCoreCompileServices);
  // Starter Edition ohne dcc (#261): Ausgabe je Installation erkennen und merken.
  mServices.Editions := TCoreCompilerEditions.Create(AServices.Process, mLogger, TCoreCompilerEditions.DefaultFile);
  mServices.Logger := mLogger;
  mServices.Transport := AServices.Transport;
  mServices.Process := AServices.Process;
  mServices.Progress := TWorkDoneProgress.Create(AServices.Transport, 'atlas-compile');
  mServices.JobFor :=
    function(const AFileName: string; out AJob: TCoreCompileJob; out AError: string): Boolean
    begin
      Result := JobFor(mWorkspaces(), AFileName, AJob, AError);
    end;
  mServices.Publish := AServices.Publish;
  Result := TCoreCompileHost.Create(mServices);
end;

class function TShellCompileSetup.JobFor(AWorkspaces: TCoreWorkspaceRegistry; const AFileName: string;
  out AJob: TCoreCompileJob; out AError: string): Boolean;
var
  mWorkspace: TCoreWorkspace;
begin
  AJob := Default(TCoreCompileJob);
  AError := '';
  System.TMonitor.Enter(AWorkspaces.Lock);
  try
    mWorkspace := nil;
    if AFileName <> '' then
    begin
      mWorkspace := AWorkspaces.WorkspaceOf(AFileName);
    end;
    mWorkspace := TCoreWorkspaces.Choose(mWorkspace, AWorkspaces.Items);
    if mWorkspace = nil then
    begin
      AError := cTexts[TCompileSetupText.NoFolder].Text;
    end
    else if mWorkspace.CompileJob(AJob, AError) then
    begin
      AError := '';
    end;
  finally
    System.TMonitor.Exit(AWorkspaces.Lock);
  end;
  Result := AError = '';
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.CompileSetup', cTexts);

end.
