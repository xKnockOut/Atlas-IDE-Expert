unit Shell.Mcp.Loading.Tests;

// Laden der Projektgruppe im Hintergrund (#3099): Werkzeugaufrufe warten oder melden „wird noch geladen“, der Name
// des Clients geht erst nach dem Laden an die Gruppe, ein Fehler beim Laden beendet das Warten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpLoadingTests = class
  public
    [Test]
    procedure EnsureReportsStillLoading;
    /// <summary>Die Suchen nach dem Verursacher warten, bis geladen ist, bis zum Zeitlimit oder bis zum Abbruch.
    /// </summary>
    [Test]
    procedure PatientToolsWaitUntilCancelled;
    [Test]
    procedure ClientWaitsForLoad;
    [Test]
    procedure FailingLoadEndsWaiting;
    [Test]
    procedure StartTwiceLoadsOnce;
    /// <summary>Leerer Index (lesender Prozess wartet auf den Cache des IDE-Servers): Meldung mit Grund; mit Units oder
    /// fertigem Index sofort ''.</summary>
    [Test]
    procedure WaitIndexReportsEmptyIndex;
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
  Mcp.Progress,
  Mcp.Server,
  Shell.Mcp.Loading;

type
  /// <summary>Token einer schon abgebrochenen Anfrage.</summary>
  TCancelledToken = class(TInterfacedObject, IJsonRpcCancellationToken)
  public
    /// <inheritdoc/>
    function IsCancellationRequested: Boolean;
    /// <inheritdoc/>
    procedure ThrowIfCancellationRequested;
  end;

  /// <summary>Was die Testläufe sehen: Zahl der Ladevorgänge und die an die Gruppe gegebenen Clients.</summary>
  TLoadProbe = class
  public
    Gate: TEvent;
    Loads: Integer;
    Clients: string;
    constructor Create;
    destructor Destroy; override;
  end;

function TCancelledToken.IsCancellationRequested: Boolean;
begin
  Result := True;
end;

procedure TCancelledToken.ThrowIfCancellationRequested;
begin
  raise EJsonRpcRequestCancelled.Create;
end;

constructor TLoadProbe.Create;
begin
  inherited Create;
  Gate := TEvent.Create(nil, True, False, '');
end;

destructor TLoadProbe.Destroy;
begin
  Gate.Free;
  inherited;
end;

/// <summary>Laden, das bis zur Freigabe von AProbe.Gate wartet; in eigener Routine, damit die anonyme Methode nur
/// AProbe einfängt.</summary>
function BlockingLoad(AProbe: TLoadProbe): TProc;
begin
  Result :=
    procedure
    begin
      // Nur dieser Thread schreibt; gelesen wird nach Finish.
      Inc(AProbe.Loads);
      AProbe.Gate.WaitFor(10000);
    end;
end;

function FailingLoad: TProc;
begin
  Result :=
    procedure
    begin
      raise EInvalidOpException.Create('Projekt kaputt');
    end;
end;

function RecordClient(AProbe: TLoadProbe): TProc<string>;
begin
  Result :=
    procedure(AClient: string)
    begin
      AProbe.Clients := AProbe.Clients + AClient + ';';
    end;
end;

function NewLogger: ILogger;
begin
  Result := TLogger.Create;
end;

{ TMcpLoadingTests }

procedure TMcpLoadingTests.EnsureReportsStillLoading;
var
  mProbe: TLoadProbe;
  mLoading: TMcpLoading;
begin
  mProbe := TLoadProbe.Create;
  try
    mLoading := TMcpLoading.Create(BlockingLoad(mProbe), RecordClient(mProbe), NewLogger());
    try
      mLoading.Start;
      Assert.IsFalse(mLoading.WaitLoaded(50), 'lädt noch');
      Assert.WillRaise(
        procedure
        begin
          mLoading.Ensure(50);
        end, EMcpToolError);
      mProbe.Gate.SetEvent;
      Assert.IsTrue(mLoading.WaitLoaded(5000), 'nach der Freigabe fertig');
      mLoading.Ensure(0);
    finally
      mProbe.Gate.SetEvent;
      mLoading.Free;
    end;
  finally
    mProbe.Free;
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

/// <summary>ALoading.EnsureFor für das Werkzeug AName in einem Aufruf, dessen Client Fortschritt hören will.</summary>
procedure EnsureWithProgress(ALoading: TMcpLoading; const AName: string; const AToken: IJsonRpcCancellationToken);
var
  mParams: TJSONValue;
begin
  mParams := TJSONObject.ParseJSONValue('{"_meta":{"progressToken":1}}');
  try
    TMcpProgress.During(mParams,
      procedure
      begin
        ALoading.EnsureFor(AName, AToken);
      end);
  finally
    mParams.Free;
  end;
end;

procedure TMcpLoadingTests.PatientToolsWaitUntilCancelled;
var
  mProbe: TLoadProbe;
  mLoading: TMcpLoading;
  mToken, mGone: IJsonRpcCancellationToken;
begin
  mToken := TCancelledToken.Create;
  mGone := OrphanedToken;
  mProbe := TLoadProbe.Create;
  try
    mLoading := TMcpLoading.Create(BlockingLoad(mProbe), RecordClient(mProbe), NewLogger());
    try
      mLoading.Start;
      Assert.WillRaise(
        procedure
        begin
          EnsureWithProgress(mLoading, 'find_breaking_change', mToken);
        end, EJsonRpcRequestCancelled);
      Assert.WillRaise(
        procedure
        begin
          EnsureWithProgress(mLoading, 'find_breaking_change', mGone);
        end, EJsonRpcRequestCancelled, 'Client weg');
      Assert.WillRaise(
        procedure
        begin
          mLoading.EnsurePatiently(nil, 50);
        end, EMcpToolError);
      mProbe.Gate.SetEvent;
      mLoading.EnsurePatiently(nil, 5000);
      Assert.IsTrue(mLoading.WaitLoaded(0));
      EnsureWithProgress(mLoading, 'find_breaking_commit', mToken);
      mLoading.EnsureFor('suche', nil);
    finally
      mProbe.Gate.SetEvent;
      mLoading.Free;
    end;
  finally
    mProbe.Free;
  end;
end;

procedure TMcpLoadingTests.ClientWaitsForLoad;
var
  mProbe: TLoadProbe;
  mLoading: TMcpLoading;
begin
  mProbe := TLoadProbe.Create;
  try
    mLoading := TMcpLoading.Create(BlockingLoad(mProbe), RecordClient(mProbe), NewLogger());
    try
      mLoading.Start;
      mLoading.SetClient('Claude Code');
      Assert.AreEqual('', mProbe.Clients, 'erst nach dem Laden');
      mProbe.Gate.SetEvent;
      Assert.IsTrue(mLoading.WaitLoaded(5000));
      Assert.AreEqual('Claude Code;', mProbe.Clients);
      // Nach dem Laden sofort.
      mLoading.SetClient('Zweiter');
      Assert.AreEqual('Claude Code;Zweiter;', mProbe.Clients);
    finally
      mProbe.Gate.SetEvent;
      mLoading.Free;
    end;
  finally
    mProbe.Clients := '';
    mProbe.Free;
  end;
end;

procedure TMcpLoadingTests.FailingLoadEndsWaiting;
var
  mProbe: TLoadProbe;
  mLoading: TMcpLoading;
begin
  mProbe := TLoadProbe.Create;
  try
    mLoading := TMcpLoading.Create(FailingLoad(), RecordClient(mProbe), NewLogger());
    try
      mLoading.SetClient('Claude Code');
      mLoading.Start;
      Assert.IsTrue(mLoading.WaitLoaded(5000), 'ein Fehler beendet das Warten');
      mLoading.Ensure(0);
      Assert.AreEqual('Claude Code;', mProbe.Clients, 'der Client kommt trotzdem an');
    finally
      mLoading.Free;
    end;
  finally
    mProbe.Clients := '';
    mProbe.Free;
  end;
end;

procedure TMcpLoadingTests.StartTwiceLoadsOnce;
var
  mProbe: TLoadProbe;
  mLoading: TMcpLoading;
begin
  mProbe := TLoadProbe.Create;
  try
    mProbe.Gate.SetEvent;
    mLoading := TMcpLoading.Create(BlockingLoad(mProbe), RecordClient(mProbe), NewLogger());
    try
      mLoading.Start;
      mLoading.Start;
      Assert.IsTrue(mLoading.WaitLoaded(5000));
      mLoading.Finish;
      Assert.AreEqual(1, mProbe.Loads);
    finally
      mLoading.Free;
    end;
  finally
    mProbe.Free;
  end;
end;

function Units(ACount: Integer): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := ACount > 0;
    end;
end;

function Ready(AReady: Boolean): TMcpReadyCheck;
begin
  Result :=
    function(out AReason: string): Boolean
    begin
      AReason := 'Index wird aufgebaut';
      Result := AReady;
    end;
end;

procedure TMcpLoadingTests.WaitIndexReportsEmptyIndex;
var
  mText: string;
begin
  mText := TMcpLoading.WaitIndex(Units(0), Ready(False), 50);
  Assert.IsTrue(Pos('Index wird aufgebaut', mText) > 0, mText);
  Assert.AreEqual('', TMcpLoading.WaitIndex(Units(3), Ready(False), 50), 'mit Units');
  Assert.AreEqual('', TMcpLoading.WaitIndex(Units(0), Ready(True), 50), 'fertig, aber leer');
end;

procedure TMcpLoadingTests.CallToolStopsWhenNotReady;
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
  TDUnitX.RegisterTestFixture(TMcpLoadingTests);

end.
