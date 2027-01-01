unit Shell.Composition.TestSupport;

// Gemeinsame Hilfen der Tests der Zusammensetzung des Servers (Shell.Composition.*.Tests): alle Teile verdrahten,
// Lecksuche ohne Projekte einrichten, Kern und Verteiler im TearDown freigeben.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Lsp.Providers.SyntaxDiagnostics,
  Shell.Composition.Core,
  Shell.Composition.Parts,
  Core.Workspace.Registry,
  Shell.Composition.LeakSetup;

type
  /// <summary>Zählt die Neuprüfungen einer Syntaxprüfung; lebt mindestens so lange wie sie.</summary>
  TRefreshCounter = class
  private
    FCount: Integer;
  public
    /// <summary>Hängt sich an OnRefresh von ASyntax.</summary>
    constructor Create(ASyntax: TLspSyntaxDiagnostics);
    /// <summary>Bisherige Neuprüfungen.</summary>
    function Count: Integer;
    /// <summary>Wartet, bis es ACount Neuprüfungen sind; gebündelte kommen nach cRefreshDelayMs.</summary>
    function Reached(ACount: Integer): Boolean;
  end;

  TShellTest = record
  public
    /// <summary>Verdrahtet alle Teile wie der Start des Servers.</summary>
    class procedure WireAll(AParts: TShellParts); overload; static;
    /// <summary>Wie WireAll, mit dem Dokumentenlager ADocuments statt dem des Servers (nil = das des
    /// Servers).</summary>
    class procedure WireAll(AParts: TShellParts; const ADocuments: IDocumentStore); overload; static;
    /// <summary>
    ///   Dienste der Lecksuche über eine neue Projektverwaltung ARegistry ohne gewähltes oder aktives Projekt und
    ///   ohne lesbare Dateien. Der Test gibt ARegistry frei.
    /// </summary>
    class function LeakServices(out ARegistry: TCoreWorkspaceRegistry): TShellLeakSetupServices; static;
    /// <summary>Gibt Verteiler, Dokumentenlager und Kern samt Arbeitsbereichen frei und leert die Felder.</summary>
    class procedure FreeCore(var ACore: TShellCore; var ADispatcher: TJsonRpcDispatcher;
      var ADocuments: IDocumentStore); static;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Common.Logging.Providers.Logger,
  Shell.Composition.ProtocolWiring,
  Shell.Composition.FeatureWiring,
  Shell.Composition.CoreWiring,
  Shell.Composition.CommandWiring,
  Atlas.Tests.Wait;

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

{ TRefreshCounter }

constructor TRefreshCounter.Create(ASyntax: TLspSyntaxDiagnostics);
begin
  inherited Create;
  ASyntax.OnRefresh :=
    procedure
    begin
      TInterlocked.Increment(FCount);
    end;
end;

function TRefreshCounter.Count: Integer;
begin
  Result := TInterlocked.CompareExchange(FCount, 0, 0);
end;

function TRefreshCounter.Reached(ACount: Integer): Boolean;
begin
  Result := TTestWait.Reached(
    function: Boolean
    begin
      Result := Count = ACount;
    end, TLspSyntaxDiagnostics.cRefreshDelayMs + 3000);
end;

{ TShellTest }

class procedure TShellTest.WireAll(AParts: TShellParts);
begin
  WireAll(AParts, nil);
end;

class procedure TShellTest.WireAll(AParts: TShellParts; const ADocuments: IDocumentStore);
begin
  TShellProtocolWiring.Protocol(AParts);
  TShellProtocolWiring.Documents(AParts);
  if ADocuments <> nil then
  begin
    AParts.Documents := ADocuments;
  end;
  TShellFeatureWiring.Editing(AParts);
  TShellCoreWiring.Workspaces(AParts);
  TShellCoreWiring.Index(AParts);
  TShellFeatureWiring.Code(AParts);
  TShellFeatureWiring.Analysis(AParts);
  TShellCommandWiring.Commands(AParts);
  TShellFeatureWiring.Ide(AParts);
end;

class function TShellTest.LeakServices(out ARegistry: TCoreWorkspaceRegistry): TShellLeakSetupServices;
var
  mRegistry: TCoreWorkspaceRegistryServices;
begin
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  ARegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  Result := Default(TShellLeakSetupServices);
  Result.Logger := mRegistry.Logger;
  Result.Workspaces := ARegistry;
  Result.ReadText := NoText;
end;

class procedure TShellTest.FreeCore(var ACore: TShellCore; var ADispatcher: TJsonRpcDispatcher;
  var ADocuments: IDocumentStore);
begin
  FreeAndNil(ADispatcher);
  ADocuments := nil;
  ACore.FreeWorkspaces;
  FreeAndNil(ACore);
end;

end.
