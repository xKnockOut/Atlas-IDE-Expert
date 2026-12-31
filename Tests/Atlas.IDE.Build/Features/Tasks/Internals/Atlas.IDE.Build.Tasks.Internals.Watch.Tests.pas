unit Atlas.IDE.Build.Tasks.Internals.Watch.Tests;

// Tests für die Beobachtung des Prozesses einer Projektaufgabe (#4557) mit gefälschtem Prozess und gefälschter Uhr:
// Abbruch und Zeitlimit wirken auch bei endloser Ausgabe, und der Rest nach dem Ende ist begrenzt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskWatchTests = class
  public
    /// <summary>Ein Prozess, der ohne Pause schreibt, lässt sich abbrechen.</summary>
    [Test]
    procedure EndlessOutputCanBeCancelled;
    /// <summary>Ein Prozess, der ohne Pause schreibt, endet mit dem Zeitlimit.</summary>
    [Test]
    procedure EndlessOutputRunsIntoTheTimeout;
    /// <summary>Schreibt ein Kindprozess nach dem Ende endlos weiter, endet der Lauf trotzdem.</summary>
    [Test]
    procedure EndlessRestAfterTheEndIsBounded;
    /// <summary>Dasselbe nach einem Abbruch, wenn sich ein Kindprozess nicht beenden ließ.</summary>
    [Test]
    procedure EndlessRestAfterStopIsBounded;
    /// <summary>Was beim Ende noch in der Pipe liegt, geht nicht verloren.</summary>
    [Test]
    procedure RestAfterTheEndIsRead;
    /// <summary>Liegt Ausgabe an, wartet der Lauf nicht; ohne Ausgabe wartet er im Takt.</summary>
    [Test]
    procedure WaitsOnlyWithoutOutput;
    /// <summary>Ohne Zeitlimit läuft der Prozess, bis er selbst endet.</summary>
    [Test]
    procedure WithoutTimeoutRunsUntilTheEnd;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Internals.Watch;

const
  /// <summary>So viele Blöcke gelten im Test als endlos; danach bricht die Fälschung ab.</summary>
  cEndless = 5000;
  cNever = MaxInt;

type
  /// <summary>Gefälschter Prozess: jeder Block und jede Frage nach dem Ende kostet 1 ms.</summary>
  TFakeWatch = class(TAtlasTaskWatch)
  protected
    function ReadBlock: Boolean; override;
    function Ended(AWaitMs: Cardinal): Boolean; override;
    function Cancelled: Boolean; override;
    procedure Stop; override;
    function TickMs: UInt64; override;
  public
    /// <summary>Blöcke, die noch anliegen.</summary>
    Pending: Integer;
    /// <summary>Der Prozess endet bei dieser Zeit und dieser Abbruch kommt bei dieser Zeit (ms).</summary>
    EndsAt: Integer;
    CancelAt: Integer;
    Clock: Integer;
    Blocks: Integer;
    Stops: Integer;
    /// <summary>Wartezeiten der Fragen nach dem Ende, durch Komma getrennt.</summary>
    Waits: string;
    constructor Create(APending, AEndsAt: Integer);
  end;

constructor TFakeWatch.Create(APending, AEndsAt: Integer);
begin
  inherited Create;
  Pending := APending;
  EndsAt := AEndsAt;
  CancelAt := cNever;
end;

function TFakeWatch.ReadBlock: Boolean;
begin
  Result := Pending > 0;
  if not Result then
  begin
    Exit;
  end;
  Dec(Pending);
  Inc(Blocks);
  Inc(Clock);
  if Blocks >= cEndless then
  begin
    raise Exception.Create('Der Lauf liest endlos');
  end;
end;

function TFakeWatch.Ended(AWaitMs: Cardinal): Boolean;
begin
  Waits := Waits + IntToStr(AWaitMs) + ',';
  Inc(Clock);
  Result := Clock >= EndsAt;
end;

function TFakeWatch.Cancelled: Boolean;
begin
  Result := Clock >= CancelAt;
end;

procedure TFakeWatch.Stop;
begin
  Inc(Stops);
end;

function TFakeWatch.TickMs: UInt64;
begin
  Result := UInt64(Clock);
end;

{ TAtlasTaskWatchTests }

procedure TAtlasTaskWatchTests.EndlessOutputCanBeCancelled;
var
  mWatch: TFakeWatch;
begin
  mWatch := TFakeWatch.Create(cNever, cNever);
  try
    mWatch.CancelAt := 100;
    Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.Cancelled, mWatch.Run(0));
    Assert.AreEqual(1, mWatch.Stops, 'beendet');
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTaskWatchTests.EndlessOutputRunsIntoTheTimeout;
var
  mWatch: TFakeWatch;
begin
  mWatch := TFakeWatch.Create(cNever, cNever);
  try
    Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.TimedOut, mWatch.Run(1));
    Assert.AreEqual(1, mWatch.Stops, 'beendet');
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTaskWatchTests.EndlessRestAfterTheEndIsBounded;
var
  mWatch: TFakeWatch;
begin
  mWatch := TFakeWatch.Create(cNever, 2);
  try
    Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.Finished, mWatch.Run(0));
    Assert.AreEqual(1 + TAtlasTaskWatch.cRestBlocks, mWatch.Blocks);
    Assert.AreEqual(0, mWatch.Stops, 'der Prozess endete selbst');
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTaskWatchTests.EndlessRestAfterStopIsBounded;
var
  mWatch: TFakeWatch;
begin
  mWatch := TFakeWatch.Create(cNever, cNever);
  try
    mWatch.CancelAt := 2;
    Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.Cancelled, mWatch.Run(0));
    Assert.AreEqual(1 + TAtlasTaskWatch.cRestBlocks, mWatch.Blocks);
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTaskWatchTests.RestAfterTheEndIsRead;
var
  mWatch: TFakeWatch;
begin
  mWatch := TFakeWatch.Create(3, 1);
  try
    Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.Finished, mWatch.Run(1));
    Assert.AreEqual(3, mWatch.Blocks);
    Assert.AreEqual(0, mWatch.Pending);
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTaskWatchTests.WaitsOnlyWithoutOutput;
var
  mWatch: TFakeWatch;
begin
  mWatch := TFakeWatch.Create(2, 6);
  try
    mWatch.Run(0);
    Assert.AreEqual('0,0,10,10,', mWatch.Waits);
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasTaskWatchTests.WithoutTimeoutRunsUntilTheEnd;
var
  mWatch: TFakeWatch;
begin
  mWatch := TFakeWatch.Create(0, cEndless);
  try
    Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.Finished, mWatch.Run(0));
    Assert.AreEqual(0, mWatch.Stops);
  finally
    mWatch.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskWatchTests);

end.
