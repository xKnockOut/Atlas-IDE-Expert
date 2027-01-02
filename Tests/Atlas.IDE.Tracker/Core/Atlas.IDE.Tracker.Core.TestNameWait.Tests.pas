unit Atlas.IDE.Tracker.Core.TestNameWait.Tests;

// Aktionen der Kachel „Testergebnisse“ warten auf die Namen aller Tests, ohne den Hauptthread anzuhalten (#4348).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Core.TestNameWait;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTestNameWaitTests = class
  private
    FReady: Boolean;
    FLog: string;
    FWait: TAtlasTestNameWait;
    /// <summary>Gestellte Testliste: bereit, sobald FReady gilt.</summary>
    function Read(out ANames: TArray<string>): Boolean;
    /// <summary>Schreibt AName und die erhaltenen Namen mit.</summary>
    function Logging(const AName: string): TAtlasTestNamesThen;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadyNamesRunAtOnce;
    [Test]
    procedure WaitsInOrderUntilRead;
    [Test]
    procedure GivesUpWithoutNames;
    [Test]
    procedure CancelDropsWaitingActions;
    [Test]
    procedure ActionMayAskAgain;
  end;

implementation

uses
  System.SysUtils;

const
  cLimit = 3;

{ TAtlasTestNameWaitTests }

function TAtlasTestNameWaitTests.Read(out ANames: TArray<string>): Boolean;
begin
  ANames := nil;
  Result := FReady;
  if Result then
  begin
    ANames := TArray<string>.Create('U.T.M');
  end;
end;

function TAtlasTestNameWaitTests.Logging(const AName: string): TAtlasTestNamesThen;
begin
  Result :=
    procedure(const ANames: TArray<string>)
    begin
      FLog := FLog + AName + '(' + string.Join(',', ANames) + ')';
    end;
end;

procedure TAtlasTestNameWaitTests.Setup;
begin
  FReady := False;
  FLog := '';
  FWait := TAtlasTestNameWait.Create(Read, cLimit);
end;

procedure TAtlasTestNameWaitTests.TearDown;
begin
  FWait.Free;
  FWait := nil;
  FLog := '';
end;

procedure TAtlasTestNameWaitTests.ReadyNamesRunAtOnce;
begin
  FReady := True;
  Assert.IsTrue(FWait.Run(Logging('a')));
  Assert.AreEqual('a(U.T.M)', FLog);
  Assert.IsTrue(FWait.Tick, 'nichts mehr offen');
  Assert.AreEqual('a(U.T.M)', FLog);
end;

procedure TAtlasTestNameWaitTests.WaitsInOrderUntilRead;
begin
  Assert.IsFalse(FWait.Run(Logging('a')));
  Assert.IsFalse(FWait.Tick);
  Assert.AreEqual('', FLog, 'noch nichts gelesen');
  FReady := True;
  Assert.IsTrue(FWait.Run(Logging('b')));
  Assert.AreEqual('a(U.T.M)b(U.T.M)', FLog);
end;

procedure TAtlasTestNameWaitTests.GivesUpWithoutNames;
begin
  Assert.IsFalse(FWait.Run(Logging('a')));
  Assert.IsFalse(FWait.Tick);
  Assert.IsFalse(FWait.Tick);
  Assert.IsTrue(FWait.Tick, 'nach cLimit Takten');
  Assert.AreEqual('a()', FLog, 'mit den kurzen Namen');
  Assert.IsFalse(FWait.Run(Logging('b')));
  Assert.IsFalse(FWait.Tick, 'zählt neu');
end;

procedure TAtlasTestNameWaitTests.CancelDropsWaitingActions;
begin
  FWait.Run(Logging('a'));
  FWait.Cancel;
  FReady := True;
  Assert.IsTrue(FWait.Tick);
  Assert.AreEqual('', FLog);
end;

procedure TAtlasTestNameWaitTests.ActionMayAskAgain;
begin
  FReady := True;
  FWait.Run(
    procedure(const ANames: TArray<string>)
    begin
      FLog := FLog + 'a';
      FWait.Run(Logging('b'));
    end);
  Assert.AreEqual('ab(U.T.M)', FLog, 'jede Aktion genau einmal');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestNameWaitTests);

end.
