unit Atlas.IDE.Welcome.Core.IdleQueue.Tests;

// Arbeit der Willkommensseite, die auf den Leerlauf der IDE wartet: einmal je Name, in Reihenfolge, nie nach Clear.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Welcome.Core.IdleQueue;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeIdleQueueTests = class
  private
    FQueue: TAtlasWelcomeIdleQueue;
    FTrace: string;
    /// <summary>Auftrag, der AText an FTrace hängt.</summary>
    function Trace(const AText: string): TProc;
    /// <summary>Auftrag, der AText an FTrace hängt und sich unter demselben Namen wieder einreiht.</summary>
    function TraceAgain(const AText: string): TProc;
    /// <summary>Auftrag, der scheitert.</summary>
    function Failing: TProc;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WaitsForIdle;
    [Test]
    procedure RunsInOrder;
    [Test]
    procedure SameNameRunsOnce;
    [Test]
    procedure NewWorkWaitsForNextIdle;
    [Test]
    procedure FailureKeepsTheRest;
    [Test]
    procedure ClearDropsEverything;
  end;

implementation

{ TAtlasWelcomeIdleQueueTests }

procedure TAtlasWelcomeIdleQueueTests.Setup;
begin
  FQueue := TAtlasWelcomeIdleQueue.Create;
  FTrace := '';
end;

procedure TAtlasWelcomeIdleQueueTests.TearDown;
begin
  FreeAndNil(FQueue);
  FTrace := '';
end;

function TAtlasWelcomeIdleQueueTests.Trace(const AText: string): TProc;
var
  mText: string;
begin
  mText := AText;
  Result :=
    procedure
    begin
      FTrace := FTrace + mText;
    end;
end;

function TAtlasWelcomeIdleQueueTests.TraceAgain(const AText: string): TProc;
var
  mText: string;
begin
  mText := AText;
  Result :=
    procedure
    begin
      FTrace := FTrace + mText;
      FQueue.Put(mText, Trace(mText));
    end;
end;

function TAtlasWelcomeIdleQueueTests.Failing: TProc;
begin
  Result :=
    procedure
    begin
      raise EInvalidOpException.Create('boom');
    end;
end;

procedure TAtlasWelcomeIdleQueueTests.WaitsForIdle;
begin
  FQueue.Put('sync', Trace('s'));
  Assert.AreEqual('', FTrace, 'vor dem Leerlauf');
  FQueue.Idle;
  Assert.AreEqual('s', FTrace, 'im Leerlauf');
  FQueue.Idle;
  Assert.AreEqual('s', FTrace, 'nur einmal');
end;

procedure TAtlasWelcomeIdleQueueTests.RunsInOrder;
begin
  FQueue.Put('sync', Trace('s'));
  FQueue.Put('start', Trace('w'));
  FQueue.Idle;
  Assert.AreEqual('sw', FTrace);
end;

procedure TAtlasWelcomeIdleQueueTests.SameNameRunsOnce;
begin
  FQueue.Put('sync', Trace('a'));
  FQueue.Put('sync', Trace('b'));
  FQueue.Idle;
  Assert.AreEqual('b', FTrace);
end;

procedure TAtlasWelcomeIdleQueueTests.NewWorkWaitsForNextIdle;
begin
  FQueue.Put('s', TraceAgain('s'));
  FQueue.Idle;
  Assert.AreEqual('s', FTrace, 'erster Leerlauf');
  FQueue.Idle;
  Assert.AreEqual('ss', FTrace, 'zweiter Leerlauf');
end;

procedure TAtlasWelcomeIdleQueueTests.FailureKeepsTheRest;
begin
  FQueue.Put('sync', Failing());
  FQueue.Put('start', Trace('w'));
  Assert.WillRaise(
    procedure
    begin
      FQueue.Idle;
    end, EInvalidOpException);
  FQueue.Idle;
  Assert.AreEqual('w', FTrace);
end;

procedure TAtlasWelcomeIdleQueueTests.ClearDropsEverything;
begin
  FQueue.Put('sync', Trace('s'));
  FQueue.Clear;
  FQueue.Idle;
  Assert.AreEqual('', FTrace);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeIdleQueueTests);

end.
