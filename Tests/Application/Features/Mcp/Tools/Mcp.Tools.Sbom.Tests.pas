unit Mcp.Tools.Sbom.Tests;

// Tests für get_sbom am Server: Die Argumente kommen vollständig beim Adapter an, sein Fehler wird Werkzeugfehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpToolBench;

type
  [TestFixture]
  TMcpToolsSbomTests = class
  private
    FBench: TMcpToolBench;
    /// <summary>Meldet get_sbom mit einem Adapter an, der die Anfrage als Text liefert oder mit AError scheitert.
    /// </summary>
    procedure Prepare(const AError: string);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsReachAdapter;
    [Test]
    procedure WithoutArgumentsWritesFile;
    [Test]
    procedure FailureIsToolError;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.Sbom,
  Mcp.Tools.Context,
  Mcp.Tools.Sbom;

type
  /// <summary>Stückliste, die nur die Anfrage wiedergibt.</summary>
  TEchoSbom = class(TInterfacedObject, IMcpSbom)
  private
    FError: string;
  public
    constructor Create(const AError: string);
    function Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
  end;

constructor TEchoSbom.Create(const AError: string);
begin
  inherited Create;
  FError := AError;
end;

function TEchoSbom.Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
begin
  AError := FError;
  AText := string.Join('|', TArray<string>.Create(AQuery.Root, AQuery.Project, AQuery.Config, AQuery.Platform,
    AQuery.Format, AQuery.Output, AQuery.Map, BoolToStr(AQuery.DryRun, True)));
  Result := AError = '';
end;

{ TMcpToolsSbomTests }

procedure TMcpToolsSbomTests.Prepare(const AError: string);
var
  mContext: TMcpToolContext;
begin
  FBench := TMcpToolBench.Create(TServerSettings.Default);
  mContext := FBench.NewContext;
  mContext.Adapters.Sbom := TEchoSbom.Create(AError);
  RegisterSbomTool(mContext);
end;

procedure TMcpToolsSbomTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TMcpToolsSbomTests.ArgumentsReachAdapter;
begin
  Prepare('');
  Assert.AreEqual('C:\P|App.dproj|Debug|Win64|spdx|aus.json|App.map|True', FBench.Text('get_sbom',
    '{"project":"App.dproj","config":"Debug","platform":"Win64","format":"spdx","output":"aus.json",' +
    '"map":"App.map","dryRun":true}'));
end;

procedure TMcpToolsSbomTests.WithoutArgumentsWritesFile;
begin
  Prepare('');
  Assert.AreEqual('C:\P|||||||False', FBench.Text('get_sbom', '{}'));
end;

procedure TMcpToolsSbomTests.FailureIsToolError;
begin
  Prepare('Projekt fehlt');
  Assert.AreEqual('Projekt fehlt', FBench.Error('get_sbom', '{}'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsSbomTests);

end.
