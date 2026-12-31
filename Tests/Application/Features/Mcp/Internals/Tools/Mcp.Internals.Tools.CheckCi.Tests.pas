unit Mcp.Internals.Tools.CheckCi.Tests;

// Tests für check_ci und get_generated_files am Server: Argumente kommen beim Adapter an, ein gescheiterter Lauf wird
// Werkzeugfehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpToolBench;

type
  [TestFixture]
  TMcpToolsCheckCiTests = class
  private
    FBench: TMcpToolBench;
    /// <summary>Meldet die Werkzeuge mit einem Adapter an, der die Anfrage als Text liefert; AFails: als Fehler.
    /// </summary>
    procedure Prepare(AFails: Boolean);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsReachAdapter;
    [Test]
    procedure FailedRunIsToolError;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.CheckCi,
  Mcp.Internals.Tools.CheckCi,
  Mcp.Internals.Tools.Context;

type
  /// <summary>CI-Prüfungen, die nur die Anfrage wiedergeben.</summary>
  TEchoCheckCi = class(TInterfacedObject, IMcpCheckCi)
  private
    FFails: Boolean;
    /// <summary>AWhat und die Felder der Anfrage, mit Strich getrennt.</summary>
    function Echo(const AWhat: string; const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
  public
    constructor Create(AFails: Boolean);
    function Run(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
    function GeneratedFiles(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
  end;

constructor TEchoCheckCi.Create(AFails: Boolean);
begin
  inherited Create;
  FFails := AFails;
end;

function TEchoCheckCi.Echo(const AWhat: string; const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
begin
  AFailed := FFails;
  Result := string.Join('|', TArray<string>.Create(AWhat, AQuery.Root, AQuery.Since,
    string.Join('+', AQuery.Packages), BoolToStr(AQuery.Json, True)));
end;

function TEchoCheckCi.Run(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
begin
  Result := Echo('Lauf', AQuery, AFailed);
end;

function TEchoCheckCi.GeneratedFiles(const AQuery: TMcpCheckCiQuery; out AFailed: Boolean): string;
begin
  Result := Echo('Dateien', AQuery, AFailed);
end;

{ TMcpToolsCheckCiTests }

procedure TMcpToolsCheckCiTests.Prepare(AFails: Boolean);
var
  mContext: TMcpToolContext;
begin
  FBench := TMcpToolBench.Create(TServerSettings.Default);
  mContext := FBench.NewContext;
  mContext.Adapters.CheckCi := TEchoCheckCi.Create(AFails);
  RegisterCheckCiTool(mContext);
end;

procedure TMcpToolsCheckCiTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TMcpToolsCheckCiTests.ArgumentsReachAdapter;
begin
  Prepare(False);
  Assert.AreEqual('Lauf|C:\P|v2.5.0|Atlas.IDE.Base+Atlas.IDE.Git|True', FBench.Text('check_ci',
    '{"since":"v2.5.0","packages":["Atlas.IDE.Base"," Atlas.IDE.Git "],"format":"JSON"}'));
  Assert.AreEqual('Lauf|C:\P|||False', FBench.Text('check_ci', '{}'));
  Assert.AreEqual('Dateien|C:\P|HEAD||False', FBench.Text('get_generated_files', '{"since":"HEAD"}'));
end;

procedure TMcpToolsCheckCiTests.FailedRunIsToolError;
begin
  Prepare(True);
  Assert.StartsWith('Lauf', FBench.Error('check_ci', '{}'));
  Assert.StartsWith('Dateien', FBench.Error('get_generated_files', '{}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsCheckCiTests);

end.
