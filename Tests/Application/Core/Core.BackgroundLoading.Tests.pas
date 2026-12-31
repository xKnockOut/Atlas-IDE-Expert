unit Core.BackgroundLoading.Tests;

// Laden der Projektgruppe im Hintergrund (#3099): Werkzeugaufrufe warten oder melden „wird noch geladen“, der Name
// des Clients geht erst nach dem Laden an die Gruppe, ein Fehler beim Laden beendet das Warten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreBackgroundLoadingTests = class
  public
    [Test]
    procedure EnsureReportsStillLoading;
    /// <summary>Geduldige Aufrufe warten, bis geladen ist, bis zum Zeitlimit oder bis zum Abbruch.
    /// </summary>
    [Test]
    procedure PatientCallsWaitUntilCancelled;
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
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.PendingRequests,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Core.BackgroundLoading;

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

{ TCoreBackgroundLoadingTests }

procedure TCoreBackgroundLoadingTests.EnsureReportsStillLoading;
var
  mProbe: TLoadProbe;
  mLoading: TCoreBackgroundLoading;
begin
  mProbe := TLoadProbe.Create;
  try
    mLoading := TCoreBackgroundLoading.Create(BlockingLoad(mProbe), RecordClient(mProbe), NewLogger());
    try
      mLoading.Start;
      Assert.IsFalse(mLoading.WaitLoaded(50), 'lädt noch');
      Assert.WillRaise(
        procedure
        begin
          mLoading.Ensure(50);
        end, ECoreStillLoading);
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

procedure TCoreBackgroundLoadingTests.PatientCallsWaitUntilCancelled;
var
  mProbe: TLoadProbe;
  mLoading: TCoreBackgroundLoading;
  mToken, mGone: IJsonRpcCancellationToken;
begin
  mToken := TCancelledToken.Create;
  mGone := OrphanedToken;
  mProbe := TLoadProbe.Create;
  try
    mLoading := TCoreBackgroundLoading.Create(BlockingLoad(mProbe), RecordClient(mProbe), NewLogger());
    try
      mLoading.Start;
      Assert.WillRaise(
        procedure
        begin
          mLoading.EnsurePatiently(mToken, 5000);
        end, EJsonRpcRequestCancelled);
      Assert.WillRaise(
        procedure
        begin
          mLoading.EnsurePatiently(mGone, 5000);
        end, EJsonRpcRequestCancelled, 'Client weg');
      Assert.WillRaise(
        procedure
        begin
          mLoading.EnsurePatiently(nil, 50);
        end, ECoreStillLoading);
      mProbe.Gate.SetEvent;
      mLoading.EnsurePatiently(nil, 5000);
      Assert.IsTrue(mLoading.WaitLoaded(0));
      mLoading.EnsurePatiently(mToken, 5000);
    finally
      mProbe.Gate.SetEvent;
      mLoading.Free;
    end;
  finally
    mProbe.Free;
  end;
end;

procedure TCoreBackgroundLoadingTests.ClientWaitsForLoad;
var
  mProbe: TLoadProbe;
  mLoading: TCoreBackgroundLoading;
begin
  mProbe := TLoadProbe.Create;
  try
    mLoading := TCoreBackgroundLoading.Create(BlockingLoad(mProbe), RecordClient(mProbe), NewLogger());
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

procedure TCoreBackgroundLoadingTests.FailingLoadEndsWaiting;
var
  mProbe: TLoadProbe;
  mLoading: TCoreBackgroundLoading;
begin
  mProbe := TLoadProbe.Create;
  try
    mLoading := TCoreBackgroundLoading.Create(FailingLoad(), RecordClient(mProbe), NewLogger());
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

procedure TCoreBackgroundLoadingTests.StartTwiceLoadsOnce;
var
  mProbe: TLoadProbe;
  mLoading: TCoreBackgroundLoading;
begin
  mProbe := TLoadProbe.Create;
  try
    mProbe.Gate.SetEvent;
    mLoading := TCoreBackgroundLoading.Create(BlockingLoad(mProbe), RecordClient(mProbe), NewLogger());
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

function Ready(AReady: Boolean): TCoreReadyCheck;
begin
  Result :=
    function(out AReason: string): Boolean
    begin
      AReason := 'Index wird aufgebaut';
      Result := AReady;
    end;
end;

procedure TCoreBackgroundLoadingTests.WaitIndexReportsEmptyIndex;
var
  mText: string;
begin
  mText := TCoreBackgroundLoading.WaitIndex(Units(0), Ready(False), 50);
  Assert.IsTrue(Pos('Index wird aufgebaut', mText) > 0, mText);
  Assert.AreEqual('', TCoreBackgroundLoading.WaitIndex(Units(3), Ready(False), 50), 'mit Units');
  Assert.AreEqual('', TCoreBackgroundLoading.WaitIndex(Units(0), Ready(True), 50), 'fertig, aber leer');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreBackgroundLoadingTests);

end.
