unit Atlas.Common.Process.Runs.Tests;

// Tests für die gemeinsamen Teile der Prozessläufer: laufende Prozesse für Cancel
// verfolgen und die Ausgabe zeilenweise weiterreichen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProcessRunsTests = class
  public
    [Test]
    procedure CancelStopsTrackedProcesses;
    [Test]
    procedure TrackAfterCancelRefuses;
    [Test]
    procedure EmitCompleteKeepsRest;
    [Test]
    procedure EmitDropsCarriageReturn;
    /// <summary>Eine Zeile, die nicht zur Kodierung passt (Meldung der RTL beim Absturz in ANSI), kommt trotzdem an.
    /// </summary>
    [Test]
    procedure EmitKeepsLineOfOtherEncoding;
    /// <summary>Mit Ausweichkodierung (#4321): je Zeile UTF-8, sonst die Codepage der Konsole.</summary>
    [Test]
    procedure FallbackReadsConsoleCodePage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Process.Contract,
  Atlas.Common.Process.Runs;

type
  TStopped = class
  public
    Values: TArray<Integer>;
  end;

function StopInto(const AStopped: TStopped): TProcessStop<Integer>;
begin
  Result :=
    procedure(const AProcess: Integer)
    begin
      AStopped.Values := AStopped.Values + [AProcess];
    end;
end;

type
  TLines = class
  public
    Values: TArray<string>;
  end;

function LinesInto(const ALines: TLines): TProcessLineEvent;
begin
  Result :=
    procedure(const ALine: string)
    begin
      ALines.Values := ALines.Values + [ALine];
    end;
end;

procedure TProcessRunsTests.CancelStopsTrackedProcesses;
var
  mList: TProcessList<Integer>;
  mStopped: TStopped;
begin
  mStopped := TStopped.Create;
  try
    mList := TProcessList<Integer>.Create;
    try
      Assert.IsTrue(mList.Track(1));
      Assert.IsTrue(mList.Track(2));
      Assert.IsTrue(mList.Track(3));
      mList.Untrack(2);
      Assert.IsFalse(mList.WasCancelled);
      mList.Cancel(StopInto(mStopped));
      Assert.IsTrue(mList.WasCancelled);
      Assert.AreEqual(2, Integer(Length(mStopped.Values)));
      Assert.AreEqual(1, mStopped.Values[0]);
      Assert.AreEqual(3, mStopped.Values[1]);
    finally
      mList.Free;
    end;
  finally
    mStopped.Free;
  end;
end;

procedure TProcessRunsTests.TrackAfterCancelRefuses;
var
  mList: TProcessList<Integer>;
  mStopped: TStopped;
begin
  mStopped := TStopped.Create;
  try
    mList := TProcessList<Integer>.Create;
    try
      mList.Cancel(StopInto(mStopped));
      Assert.IsFalse(mList.Track(7));
      mList.Cancel(StopInto(mStopped));
      Assert.AreEqual(0, Integer(Length(mStopped.Values)));
    finally
      mList.Free;
    end;
  finally
    mStopped.Free;
  end;
end;

procedure TProcessRunsTests.EmitCompleteKeepsRest;
var
  mPending: TBytes;
  mLines: TLines;
begin
  mLines := TLines.Create;
  try
    mPending := TEncoding.UTF8.GetBytes('eins'#13#10'zwei'#10'dr');
    TProcessOutputLines.EmitComplete(mPending, TEncoding.UTF8, LinesInto(mLines));
    Assert.AreEqual(2, Integer(Length(mLines.Values)));
    Assert.AreEqual('eins', mLines.Values[0]);
    Assert.AreEqual('zwei', mLines.Values[1]);
    Assert.AreEqual('dr', TEncoding.UTF8.GetString(mPending));
  finally
    mLines.Free;
  end;
end;

procedure TProcessRunsTests.EmitDropsCarriageReturn;
var
  mBytes: TBytes;
  mLines: TLines;
begin
  mLines := TLines.Create;
  try
    mBytes := TEncoding.UTF8.GetBytes('xÄy'#13);
    TProcessOutputLines.Emit(mBytes, 0, Length(mBytes), TEncoding.UTF8, LinesInto(mLines));
    Assert.AreEqual(1, Integer(Length(mLines.Values)));
    Assert.AreEqual('xÄy', mLines.Values[0]);
  finally
    mLines.Free;
  end;
end;

procedure TProcessRunsTests.EmitKeepsLineOfOtherEncoding;
var
  mLines: TLines;
begin
  mLines := TLines.Create;
  try
    // "Für" in ANSI: $FC beginnt in UTF-8 keine gültige Folge.
    TProcessOutputLines.Emit(TBytes.Create($46, $FC, $72), 0, 3, TEncoding.UTF8, LinesInto(mLines));
    Assert.AreEqual(1, Integer(Length(mLines.Values)));
    Assert.IsTrue(mLines.Values[0].StartsWith('F') and mLines.Values[0].EndsWith('r'), mLines.Values[0]);
  finally
    mLines.Free;
  end;
end;

procedure TProcessRunsTests.FallbackReadsConsoleCodePage;
var
  mConsole: TEncoding;
  mPending: TBytes;
  mLines: TLines;
begin
  mConsole := TEncoding.GetEncoding(850);
  mLines := TLines.Create;
  try
    // "für" in Codepage 850 (ü = $81), dann dasselbe in UTF-8 und als Rest ohne Zeilenende wieder in 850.
    mPending := TBytes.Create($66, $81, $72, 13, 10) + TEncoding.UTF8.GetBytes('für'#10) +
      TBytes.Create($67, $72, $6F, $E1);
    TProcessOutputLines.EmitComplete(mPending, TEncoding.UTF8, LinesInto(mLines), mConsole);
    TProcessOutputLines.Emit(mPending, 0, Length(mPending), TEncoding.UTF8, LinesInto(mLines), mConsole);
    Assert.AreEqual('für|für|groß', string.Join('|', mLines.Values));
  finally
    mLines.Free;
    mConsole.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TProcessRunsTests);

end.
