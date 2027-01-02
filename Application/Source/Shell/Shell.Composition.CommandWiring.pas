/// <summary>Verdrahtung von workspace/executeCommand mit den Status- und Server-Diensten.</summary>
/// <remarks>
/// Verdrahtung von workspace/executeCommand: Teilwurzel Befehle mit Status- und Server-Diensten, die nur
/// die Teile der Komposition kennen. Closures fragen die Teile erst beim Aufruf, weil IDE, Mitschnitt und
/// Anonymisierer später entstehen.</remarks>
unit Shell.Composition.CommandWiring;

interface

uses
  Core.StatusReports.Services,
  Shell.Composition.ServerCommands,
  Shell.Composition.Parts;

type
  /// <summary>Legt die Teilwurzel Befehle in den Teilen an.</summary>
  TShellCommandWiring = class abstract
  private
    /// <summary>Teil von Commands: Status-Dienste, die nur die Komposition kennt.</summary>
    class procedure Status(AParts: TShellParts; var AServices: TCoreStatusServices); static;
    /// <summary>Teil von Commands: Server-Befehle, die nur die Komposition kennt.</summary>
    class procedure Server(AParts: TShellParts; var AServices: TShellServerCommandServices); static;
  public
    /// <summary>workspace/executeCommand: alle Befehle des Servers.</summary>
    class procedure Commands(AParts: TShellParts); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Diagnostics.Anonymizer,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.ServerStatus.Report,
  Core.GitCall,
  Shell.Linter,
  Shell.Composition.CommandArea,
  Atlas.Common.Semantics.Contract,
  Lsp.Contract.Diagnostics;

const
  /// <summary>Zeitlimit für den Git-Zustand einer Datei in der Vorschau der Unit-Suche.</summary>
  cFileStateTimeoutMs = 10 * 1000;

{ TShellCommandWiring }

class procedure TShellCommandWiring.Status(AParts: TShellParts; var AServices: TCoreStatusServices);
begin
  AServices.Index := AParts.Index;
  AServices.Documents := AParts.Documents;
  AServices.Encodings := AParts.Encodings;
  AServices.Statistics := AParts.Protocol.Statistics;
  AServices.ActiveProject :=
    function: string
    begin
      Result := AParts.IdeArea.Ide.Project.ActiveProject;
    end;
  // Protokoll, Mitschnitt und Anonymisierung setzt CreateForStdio erst nach dem Anlegen.
  AServices.RecentLog :=
    function: TArray<string>
    begin
      Result := nil;
      if AParts.Channel.RecentLog <> nil then
      begin
        Result := AParts.Channel.RecentLog.Lines;
      end;
    end;
  AServices.TraceLines :=
    function(AMinutes: Integer; out ALines: TArray<string>): Boolean
    begin
      ALines := nil;
      Result := AParts.Channel.Tracing <> nil;
      if Result then
      begin
        ALines := AParts.Channel.Tracing.RecentLines(AMinutes, Now);
      end;
    end;
  AServices.Anonymizer :=
    function: ILogAnonymizer
    begin
      Result := AParts.Channel.Anonymizer;
    end;
  AServices.CompilerStatus :=
    procedure(var AStatus: TServerStatus)
    begin
      AParts.Compile.StatusOf(AStatus);
    end;
  AServices.CheckStatus :=
    procedure(var AStatus: TServerStatus)
    var
      mQueue: TWorkspaceCheckQueue;
    begin
      if (AParts.DiagnosticsArea <> nil) and (AParts.DiagnosticsArea.Pull <> nil) then
      begin
        AStatus.CheckRun := AParts.DiagnosticsArea.Pull.Check.Profile(TCheckRunProfile.cTop);
        mQueue := AParts.DiagnosticsArea.Pull.Check.Queue;
        AStatus.Queue.CheckWaiting := mQueue.Waiting;
        AStatus.Queue.CheckRunning := mQueue.Running;
        AStatus.Queue.OldestWaitMs := mQueue.OldestWaitMs;
      end;
    end;
end;

class procedure TShellCommandWiring.Server(AParts: TShellParts; var AServices: TShellServerCommandServices);
begin
  AServices.Core.Compile :=
    function(const AFileName: string; out AChoice: TCompilerBackendChoice): Boolean
    begin
      Result := AParts.Compile.Start(AFileName, True, AChoice);
    end;
  AServices.Core.ActiveProject :=
    function: string
    begin
      Result := AParts.IdeArea.Ide.Project.ActiveProject;
    end;
  AServices.Core.SetProject :=
    procedure(const AScope, AProject: string)
    begin
      AParts.IdeArea.Selection.SetProject(AScope, AProject);
    end;
  AServices.Core.RetryCrashCase :=
    function(const AUri: string): Integer
    begin
      Result := AParts.Protocol.CrashCases.Retry(AUri);
    end;
  AServices.Core.Recheck :=
    procedure
    begin
      AParts.DiagnosticsArea.Recheck;
    end;
  AServices.Core.ForgetLibraryNames :=
    procedure
    begin
      AParts.CodeArea.ForgetLibraryNames;
    end;
end;

class procedure TShellCommandWiring.Commands(AParts: TShellParts);
var
  mServices: TShellCommandAreaServices;
begin
  mServices := Default(TShellCommandAreaServices);
  mServices.Logger := AParts.Channel.Logger;
  mServices.Dispatcher := AParts.Protocol.Dispatcher;
  Status(AParts, mServices.Status);
  Server(AParts, mServices.Server);
  mServices.Editor.Documents := AParts.Documents;
  mServices.Editor.Index := AParts.Index;
  mServices.ResourceStringWrite := AParts.EditingArea.Slash.ResourceStringWrite;
  mServices.UnitSearch.Index := AParts.Index;
  mServices.UnitSearch.UsesContextFor :=
    function(const AUri: string; out AContext: TUsesContext): Boolean
    begin
      Result := AParts.UsesContextFor(AUri, AContext);
    end;
  mServices.UnitSearch.Git :=
    function(const AFolder: string; const AArgs: TArray<string>): TToolResult
    begin
      // Erst beim Aufruf: vcs.git.path kann sich bis dahin ändern.
      Result := TLinterShell.GitCall(cFileStateTimeoutMs)(AFolder, AArgs);
    end;
  mServices.RuntimeReport.Results := AParts.RuntimeReports;
  mServices.RuntimeReport.Publish :=
    procedure(const AFiles: TArray<string>)
    begin
      AParts.DiagnosticsArea.Syntax.RefreshFiles(AFiles);
    end;
  AParts.CommandArea := TShellCommandArea.Create(AParts.Core, AParts.CodeArea, AParts.AnalysisArea,
    AParts.EditingArea.Editing, mServices);
end;

end.
