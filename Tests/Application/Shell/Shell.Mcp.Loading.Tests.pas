unit Shell.Mcp.Loading.Tests;

// Werkzeugaufrufe, solange die Projektgruppe lädt (#3099): kurzes oder geduldiges Warten, Meldung als Fehler des
// Werkzeugs.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpLoadGateTests = class
  public
    /// <summary>Die Suchen nach dem Verursacher warten geduldig, bis der Client abbricht; geladen warten alle nicht
    /// mehr.</summary>
    [Test]
    procedure PatientToolsWaitUntilCancelled;
    /// <summary>tools/call endet mit dem Grund aus OnToolReady als Fehler, ohne das Werkzeug auszuführen.</summary>
    [Test]
    procedure CallToolStopsWhenNotReady;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.PendingRequests,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Core.BackgroundLoading,
  Mcp.Contract.Errors,
  Mcp.Internals.Server,
  Shell.Mcp.Loading;

/// <summary>Laden, das bis zur Freigabe von AGate wartet.</summary>
function BlockingLoad(AGate: TEvent): TProc;
begin
  Result :=
    procedure
    begin
      AGate.WaitFor(10000);
    end;
end;

/// <summary>Token einer Anfrage, deren Client nicht mehr da ist.</summary>
function OrphanedToken: IJsonRpcCancellationToken;
var
  mSource: TJsonRpcCancellation;
begin
  mSource := TJsonRpcCancellation.Create;
  Result := mSource;
  mSource.Orphan;
end;

function NewLogger: ILogger;
begin
  Result := TLogger.Create;
end;

{ TMcpLoadGateTests }

procedure TMcpLoadGateTests.PatientToolsWaitUntilCancelled;
var
  mGate: TEvent;
  mLoading: TCoreBackgroundLoading;
  mGone: IJsonRpcCancellationToken;
begin
  mGone := OrphanedToken;
  mGate := TEvent.Create(nil, True, False, '');
  try
    mLoading := TCoreBackgroundLoading.Create(BlockingLoad(mGate), nil, NewLogger());
    try
      mLoading.Start;
      Assert.WillRaise(
        procedure
        begin
          TMcpLoadGate.EnsureFor(mLoading, 'find_breaking_change', True, mGone);
        end, EJsonRpcRequestCancelled);
      Assert.WillRaise(
        procedure
        begin
          TMcpLoadGate.EnsureFor(mLoading, 'suche', True, nil, 50);
        end, EMcpToolError, 'wird noch geladen');
      mGate.SetEvent;
      Assert.IsTrue(mLoading.WaitLoaded(5000));
      TMcpLoadGate.EnsureFor(mLoading, 'find_breaking_commit', True, mGone);
      TMcpLoadGate.EnsureFor(mLoading, 'suche', False, nil);
    finally
      mGate.SetEvent;
      mLoading.Free;
    end;
  finally
    mGate.Free;
  end;
end;

procedure TMcpLoadGateTests.CallToolStopsWhenNotReady;
var
  mServer: TMcpServer;
  mParams: TJSONObject;
  mResult: TJSONObject;
  mCalls: Integer;
  mReason: string;
begin
  mCalls := 0;
  mReason := 'noch leer';
  mServer := TMcpServer.Create('Atlas', '1');
  mParams := TJSONObject.ParseJSONValue('{"name":"suche","arguments":{}}') as TJSONObject;
  try
    mServer.AddTool('suche', 'Suche', '{"type":"object"}',
      function(const AArguments: TJSONObject): string
      begin
        Inc(mCalls);
        Result := 'ok';
      end);
    mServer.OnToolReady :=
      function(AName: string): string
      begin
        Result := mReason;
      end;
    mResult := mServer.CallTool(mParams);
    try
      Assert.IsTrue(mResult.GetValue<Boolean>('isError'));
      Assert.IsTrue(Pos('noch leer', mResult.ToJSON) > 0);
      Assert.AreEqual(0, mCalls, 'Werkzeug nicht ausgeführt');
    finally
      mResult.Free;
    end;
    mReason := '';
    mResult := mServer.CallTool(mParams);
    try
      Assert.IsFalse(mResult.GetValue<Boolean>('isError'));
      Assert.AreEqual(1, mCalls);
    finally
      mResult.Free;
    end;
  finally
    mParams.Free;
    mServer.Free;
    mReason := '';
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpLoadGateTests);

end.
