/// <summary>Teil der Kompositionswurzel, der die Werkzeuge des Servers in einem eigenen Serverprozess anmeldet
/// (IAtlasServerTools, #3932, #4003).</summary>
/// <remarks>
/// Module rufen damit lange Werkzeuge wie find_breaking_commit, ohne die Sitzung des Editors aufzuhalten. Der Prozess
/// ist derselbe AtlasServer, gestartet als MCP-Server; seinen Pfad liest jeder Aufruf neu aus den Einstellungen.
/// Atlas.IDE.Base.Shell.Composition.IdeAdapters ruft ProvideServerTools ab der Unit-Initialisierung und
/// RevokeServerTools nach dem Abbau der Editor-Funktionen.</remarks>
unit Atlas.IDE.Base.Shell.Composition.ServerTools;

interface

/// <summary>IAtlasServerTools in der Registry anmelden; mehrfacher Aufruf schadet nicht.</summary>
procedure ProvideServerTools;
/// <summary>Die Anmeldung zurücknehmen.</summary>
procedure RevokeServerTools;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Providers.ServerProcess,
  Atlas.IDE.Base.Foundation.ServerTools,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Session.ServerTools,
  Atlas.IDE.Base.Adapters.ServerToolClient,
  Atlas.IDE.Base.Shell.Composition.Session;

const
  /// <summary>Zeit für einen Werkzeugserver, nach dem Ende der Eingabe Bau und Test zu beenden und seine Arbeitskopie
  /// zu löschen.</summary>
  cCleanUpMs = 60000;

var
  /// <summary>Anmeldung von IAtlasServerTools bis RevokeServerTools.</summary>
  GServerTools: IAtlasRegistration;

/// <summary>Eigener Serverprozess eines Werkzeugs: Er darf nach dem Ende der Eingabe noch aufräumen, auch beim
/// Schließen der IDE.</summary>
function NewToolServer(AExeName, AArguments: string; AConnect: TAtlasLspConnect): IAtlasLspServer;
var
  mServer: TLspServerProcess;
begin
  mServer := TLspServerProcess.Create(AExeName, AArguments, AConnect);
  Result := mServer;
  mServer.CleanUpMs := cCleanUpMs;
end;

/// <summary>Pfad des Servers nach den Einstellungen; bei jedem Aufruf neu gelesen.</summary>
function ServerPathSource: TFunc<string>;
begin
  Result :=
    function: string
    begin
      Result := ServerPath;
    end;
end;

procedure ProvideServerTools;
begin
  if GServerTools = nil then
  begin
    GServerTools := AtlasModuleRegistry.Provide(IAtlasServerTools,
      TAtlasServerTools.Create(NewToolServer, NewServerToolClient, ServerPathSource()) as IAtlasServerTools);
  end;
end;

procedure RevokeServerTools;
begin
  if GServerTools <> nil then
  begin
    GServerTools.Revoke;
    GServerTools := nil;
  end;
end;

end.
