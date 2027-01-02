unit Mcp.Providers.Service.Tests;

// Der MCP-Dienst am Dispatcher: Er meldet seine Methoden an, zählt die Aufrufe der Sitzung und hängt sie beim
// Abschluss an den Verlauf an; danach und ohne mcp.statistics gibt es keine Statistik.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpServiceProviderTests = class
  public
    /// <summary>tools/list läuft über den Dispatcher.</summary>
    [Test]
    procedure RegistersMethodsAtDispatcher;
    /// <summary>Der Abschluss nennt Aufrufe und Fehler und schreibt den Verlauf; ein zweiter zählt nicht mehr.
    /// </summary>
    [Test]
    procedure FinishWritesSessionOnce;
    /// <summary>Ohne mcp.statistics wird nicht gezählt.</summary>
    [Test]
    procedure WithoutStatisticsNothingIsCounted;
    /// <summary>Der Dienst entsteht vor dem Laden der Einstellungen: mcp.statistics gilt trotzdem (#4339).</summary>
    [Test]
    procedure StatisticsFollowSettingsLoadedLater;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Tests.TempFolder,
  Mcp.Contract.Service,
  Mcp.Internals.StatisticsHistory,
  Mcp.Providers.Service,
  Shell.Mcp.Services;

type
  /// <summary>Dienst über einem leeren Ordner mit eigenem Dispatcher.</summary>
  TServiceBench = class
  private
    FFolder: string;
    FLogger: ILogger;
    FServices: TMcpServices;
    FDispatcher: TJsonRpcDispatcher;
    FService: IMcpService;
  public
    /// <summary>AConfig: Text der atlas.json; '' = keine. ALoadFirst: vor dem Dienst laden; sonst lädt ihn
    /// Load.</summary>
    constructor Create(const AConfig: string; ALoadFirst: Boolean = True);
    destructor Destroy; override;
    /// <summary>Lädt die Gruppe mit AConfig.</summary>
    procedure Load(const AConfig: string);
    /// <summary>Antwort auf die Methode AMethod mit AParams (JSON) als Text.</summary>
    function Answer(const AMethod, AParams: string): string;
    property Folder: string read FFolder;
    property Service: IMcpService read FService;
  end;

{ TServiceBench }

constructor TServiceBench.Create(const AConfig: string; ALoadFirst: Boolean);
begin
  inherited Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-mcpservice-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
  FLogger := TLogger.Create;
  FServices := TMcpServices.Create(FFolder, FLogger);
  FServices.Group.CacheRoot := TPath.Combine(FFolder, 'Cache');
  if ALoadFirst then
  begin
    Load(AConfig);
  end;
  FDispatcher := TJsonRpcDispatcher.Create;
  FService := TMcpServiceProvider.Create(FServices.Host, FDispatcher);
end;

procedure TServiceBench.Load(const AConfig: string);
begin
  FServices.Group.Load(AConfig);
end;

destructor TServiceBench.Destroy;
begin
  FServices.Group.Stop;
  FDispatcher.Free;
  FService := nil;
  FServices.Free;
  FLogger := nil;
  TTestTempFolder.Remove(FFolder);
  inherited Destroy;
end;

function TServiceBench.Answer(const AMethod, AParams: string): string;
var
  mMessage, mResponse: TJSONObject;
begin
  mMessage := TJSONObject.Create;
  try
    mMessage.AddPair('jsonrpc', '2.0');
    mMessage.AddPair('id', TJSONNumber.Create(1));
    mMessage.AddPair('method', AMethod);
    mMessage.AddPair('params', TJSONObject.ParseJSONValue(AParams));
    mResponse := FDispatcher.DispatchMessage(mMessage);
    try
      Result := mResponse.ToJSON;
    finally
      mResponse.Free;
    end;
  finally
    mMessage.Free;
  end;
end;

{ TMcpServiceProviderTests }

procedure TMcpServiceProviderTests.RegistersMethodsAtDispatcher;
var
  mBench: TServiceBench;
begin
  mBench := TServiceBench.Create('');
  try
    Assert.Contains(mBench.Answer('tools/list', '{}'), '"find_symbol"');
  finally
    mBench.Free;
  end;
end;

procedure TMcpServiceProviderTests.FinishWritesSessionOnce;
var
  mBench: TServiceBench;
  mSession: TMcpSessionSummary;
begin
  mBench := TServiceBench.Create('');
  try
    mBench.Answer('tools/call', '{"name":"find_symbol","arguments":{"name":"TNix"}}');
    mBench.Answer('tools/call', '{"name":"find_symbol","arguments":{}}');
    Assert.Contains(mBench.Service.StatisticsJson, 'find_symbol');
    mSession := mBench.Service.FinishStatistics(mBench.Folder, 4711);
    Assert.IsTrue(mSession.Counted, 'gezählt');
    Assert.AreEqual(2, mSession.Calls);
    Assert.AreEqual(1, mSession.Errors, 'der Aufruf ohne name');
    Assert.IsTrue(mSession.Written, 'Verlauf');
    Assert.IsTrue(TFile.Exists(TMcpStatisticsHistory.FileIn(mBench.Folder)));
    Assert.AreEqual('', mBench.Service.StatisticsJson, 'nach dem Abschluss');
    Assert.IsFalse(mBench.Service.FinishStatistics(mBench.Folder, 4711).Counted, 'zweiter Abschluss');
    Assert.Contains(mBench.Answer('tools/list', '{}'), '"find_symbol"', 'der Dienst antwortet weiter');
  finally
    mBench.Free;
  end;
end;

procedure TMcpServiceProviderTests.WithoutStatisticsNothingIsCounted;
var
  mBench: TServiceBench;
begin
  mBench := TServiceBench.Create('{"mcp": {"statistics": false}}');
  try
    mBench.Answer('tools/call', '{"name":"find_symbol","arguments":{"name":"TNix"}}');
    Assert.AreEqual('', mBench.Service.StatisticsJson);
    Assert.IsFalse(mBench.Service.FinishStatistics(mBench.Folder, 4711).Counted);
    Assert.IsFalse(TFile.Exists(TMcpStatisticsHistory.FileIn(mBench.Folder)), 'kein Verlauf');
  finally
    mBench.Free;
  end;
end;

procedure TMcpServiceProviderTests.StatisticsFollowSettingsLoadedLater;
var
  mBench: TServiceBench;
begin
  mBench := TServiceBench.Create('', False);
  try
    mBench.Load('{"mcp": {"statistics": false}}');
    mBench.Answer('tools/call', '{"name":"find_symbol","arguments":{"name":"TNix"}}');
    Assert.AreEqual('', mBench.Service.StatisticsJson);
    Assert.IsFalse(mBench.Service.FinishStatistics(mBench.Folder, 4711).Counted);
    Assert.IsFalse(TFile.Exists(TMcpStatisticsHistory.FileIn(mBench.Folder)), 'kein Verlauf');
  finally
    mBench.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpServiceProviderTests);

end.
