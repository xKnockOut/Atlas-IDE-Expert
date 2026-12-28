unit Atlas.Plugin.Lsp.StallConnection.Tests;

// Störfall „Server antwortet nicht“ (#4013): Empfangenes kommt verspätet und in der alten Reihenfolge an; beim
// Schließen wartet niemand.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.Contract;

type
  [TestFixture]
  TAtlasStallConnectionTests = class
  private
    /// <summary>So viele Anfragen beantwortet die Quelle noch mit „zurückhalten“.</summary>
    FStalls: Integer;
    /// <summary>Hält die nächsten ACalls Anfragen auf; -1 = immer.</summary>
    procedure StallFor(ACalls: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PassesThroughWithoutFault;
    [Test]
    procedure WaitsUntilTheFaultIsOver;
    /// <summary>Beim Beenden der IDE schließt Atlas die Verbindung; der wartende Lese-Thread kehrt zurück.</summary>
    [Test]
    procedure ClosingEndsTheWait;
    [Test]
    procedure CloseReachesTheClient;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.Contract.Faults,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Lsp.StallConnection;

type
  /// <summary>Clientseite, die zählt.</summary>
  TFakeConnection = class(TInterfacedObject, IAtlasLspConnection)
  public
    Received: Integer;
    ExitCode: Integer;
    Closed: Boolean;
    procedure Receive(const ABytes: TBytes; ACount: Integer);
    procedure CloseWith(const AInfo: TLspCloseInfo);
    procedure Close;
    function IsClosed: Boolean;
  end;

{ TFakeConnection }

procedure TFakeConnection.Receive(const ABytes: TBytes; ACount: Integer);
begin
  Inc(Received, ACount);
end;

procedure TFakeConnection.CloseWith(const AInfo: TLspCloseInfo);
begin
  Closed := True;
  ExitCode := Integer(AInfo.ExitCode);
end;

procedure TFakeConnection.Close;
begin
  Closed := True;
end;

function TFakeConnection.IsClosed: Boolean;
begin
  Result := Closed;
end;

{ TAtlasStallConnectionTests }

procedure TAtlasStallConnectionTests.Setup;
begin
  FStalls := 0;
end;

procedure TAtlasStallConnectionTests.TearDown;
begin
  TAtlasFaultPoints.Use(nil);
end;

procedure TAtlasStallConnectionTests.StallFor(ACalls: Integer);
begin
  FStalls := ACalls;
  TAtlasFaultPoints.Use(
    function(AKind: TAtlasFaultKind; const AName: string; out AFault: TAtlasFault): Boolean
    begin
      AFault.Kind := AKind;
      AFault.Ms := 1;
      Result := (AKind = TAtlasFaultKind.ServerStall) and (FStalls <> 0);
      if FStalls > 0 then
      begin
        Dec(FStalls);
      end;
    end);
end;

procedure TAtlasStallConnectionTests.PassesThroughWithoutFault;
var
  mFake: TFakeConnection;
  mConnection: IAtlasLspConnection;
begin
  mFake := TFakeConnection.Create;
  mConnection := TAtlasStallConnection.Create(mFake);
  mConnection.Receive(TBytes.Create(1, 2, 3), 3);
  Assert.AreEqual(3, mFake.Received);
end;

procedure TAtlasStallConnectionTests.WaitsUntilTheFaultIsOver;
var
  mFake: TFakeConnection;
  mConnection: IAtlasLspConnection;
begin
  StallFor(4);
  mFake := TFakeConnection.Create;
  mConnection := TAtlasStallConnection.Create(mFake);
  mConnection.Receive(TBytes.Create(1, 2, 3), 3);
  Assert.AreEqual(0, FStalls, 'gewartet, bis die Störung vorbei war');
  Assert.AreEqual(3, mFake.Received, 'danach weitergereicht');
end;

procedure TAtlasStallConnectionTests.ClosingEndsTheWait;
var
  mFake: TFakeConnection;
  mConnection: IAtlasLspConnection;
  mReader: TThread;
begin
  StallFor(-1);
  mFake := TFakeConnection.Create;
  mConnection := TAtlasStallConnection.Create(mFake);
  mReader := TThread.CreateAnonymousThread(
    procedure
    begin
      mConnection.Receive(TBytes.Create(1), 1);
    end);
  mReader.FreeOnTerminate := False;
  try
    mReader.Start;
    mConnection.Close;
    mReader.WaitFor;
    Assert.IsTrue(mConnection.IsClosed);
  finally
    mReader.Free;
  end;
end;

procedure TAtlasStallConnectionTests.CloseReachesTheClient;
var
  mFake: TFakeConnection;
  mConnection: IAtlasLspConnection;
  mInfo: TLspCloseInfo;
begin
  mFake := TFakeConnection.Create;
  mConnection := TAtlasStallConnection.Create(mFake);
  Assert.IsFalse(mConnection.IsClosed);
  mInfo := Default(TLspCloseInfo);
  mInfo.ExitCode := 7;
  mConnection.CloseWith(mInfo);
  Assert.IsTrue(mConnection.IsClosed);
  Assert.AreEqual(7, mFake.ExitCode);
end;

end.
