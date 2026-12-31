unit Atlas.Tests.McpToolBench;

// Testhilfe: Werkzeuge des MCP-Servers aufrufen. TMcpToolCalls ruft ein Werkzeug eines Servers auf und liest den
// Antworttext; TMcpToolBench richtet dazu einen leeren Server mit Arbeitsbereich ohne Projekt und einer
// nachgestellten IDE ein, an dem die Testunit nur die Werkzeuge anmeldet, die sie prüft.

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Tests.IdePluginFake,
  Atlas.Tests.McpWorkspace,
  Mcp.Contract.Process,
  Mcp.Contract.Workspace,
  Mcp.Internals.Server,
  Mcp.Internals.Tools.Context;

type
  /// <summary>Aufruf eines Werkzeugs mit Argumenten als JSON.</summary>
  TMcpToolCalls = class
  public
    /// <summary>Text der Antwort von AName; AIsError aus isError.</summary>
    class function Call(AServer: TMcpServer; const AName, AArguments: string; out AIsError: Boolean): string; static;
    /// <summary>Text der Antwort; der Aufruf muss gelingen.</summary>
    class function Text(AServer: TMcpServer; const AName, AArguments: string): string; static;
    /// <summary>Text der Antwort; der Aufruf muss als Fehler enden.</summary>
    class function Error(AServer: TMcpServer; const AName, AArguments: string): string; static;
  end;

  /// <summary>Leerer MCP-Server mit den Einstellungen des Tests und einer IDE, die erst mit Publish läuft.</summary>
  TMcpToolBench = class
  public const
    /// <summary>Arbeitsordner des Servers; es gibt ihn nicht auf der Platte.</summary>
    cRoot = 'C:\P';
  private
    FServer: TMcpServer;
    FWorkspace: TFakeMcpWorkspace;
    /// <summary>Hält FWorkspace am Leben.</summary>
    FWorkspaceRef: IMcpWorkspace;
    FPlugin: TIdePluginFake;
    /// <summary>Hält FPlugin am Leben.</summary>
    FHost: IMcpProcessHost;
  public
    constructor Create(const ASettings: TServerSettings);
    destructor Destroy; override;
    /// <summary>Kontext mit Server, Arbeitsbereich, Arbeitsordner und Prozess-Host; den Rest setzt der Test.</summary>
    function NewContext: TMcpToolContext;
    /// <summary>Text der Antwort; der Aufruf muss gelingen.</summary>
    function Text(const AName, AArguments: string): string;
    /// <summary>Text der Antwort; der Aufruf muss als Fehler enden.</summary>
    function Error(const AName, AArguments: string): string;
    property Server: TMcpServer read FServer;
    property Workspace: TFakeMcpWorkspace read FWorkspace;
    property Plugin: TIdePluginFake read FPlugin;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Text.Json;

{ TMcpToolCalls }

class function TMcpToolCalls.Call(AServer: TMcpServer; const AName, AArguments: string;
  out AIsError: Boolean): string;
var
  mParams, mCalled: TJSONObject;
begin
  mParams := TJsonRead.ParseObject('{"name":' + TJsonText.Quote(AName) + ',"arguments":' + AArguments + '}');
  try
    mCalled := AServer.CallTool(mParams);
    try
      AIsError := mCalled.GetValue<Boolean>('isError', False);
      Result := mCalled.GetValue<TJSONArray>('content').Items[0].GetValue<string>('text');
    finally
      mCalled.Free;
    end;
  finally
    mParams.Free;
  end;
end;

class function TMcpToolCalls.Text(AServer: TMcpServer; const AName, AArguments: string): string;
var
  mIsError: Boolean;
begin
  Result := Call(AServer, AName, AArguments, mIsError);
  Assert.IsFalse(mIsError, AName + ': ' + Result);
end;

class function TMcpToolCalls.Error(AServer: TMcpServer; const AName, AArguments: string): string;
var
  mIsError: Boolean;
begin
  Result := Call(AServer, AName, AArguments, mIsError);
  Assert.IsTrue(mIsError, AName + ' ohne Fehler: ' + Result);
end;

{ TMcpToolBench }

constructor TMcpToolBench.Create(const ASettings: TServerSettings);
begin
  inherited Create;
  FServer := TMcpServer.Create('Atlas', '0');
  FWorkspace := TFakeMcpWorkspace.Create(ASettings);
  FWorkspaceRef := FWorkspace;
  FPlugin := TIdePluginFake.Create;
  FHost := FPlugin;
end;

destructor TMcpToolBench.Destroy;
begin
  FServer.Free;
  inherited;
end;

function TMcpToolBench.NewContext: TMcpToolContext;
begin
  Result := Default(TMcpToolContext);
  Result.Server := FServer;
  Result.Workspace := FWorkspaceRef;
  Result.Root := cRoot;
  Result.Adapters.Process := FHost;
end;

function TMcpToolBench.Text(const AName, AArguments: string): string;
begin
  Result := TMcpToolCalls.Text(FServer, AName, AArguments);
end;

function TMcpToolBench.Error(const AName, AArguments: string): string;
begin
  Result := TMcpToolCalls.Error(FServer, AName, AArguments);
end;

end.
