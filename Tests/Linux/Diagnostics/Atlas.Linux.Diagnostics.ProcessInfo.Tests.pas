unit Atlas.Linux.Diagnostics.ProcessInfo.Tests;

// Tests für TProcessInfo unter Linux (#3990): Threads und belegter Speicher aus /proc/self/status, Rechenzeit des
// Threads und die Namen für den Filter des Diagnoselogs. Die Tests laufen im FPC-Lauf (Tools/Linux/FpcTests.txt);
// unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxProcessInfoTests = class
  public
    /// <summary>Ein weiterer Thread zählt mit, solange er läuft.</summary>
    [Test]
    procedure ThreadCountSeesNewThread;
    /// <summary>VmRSS steht in kB; das Ergebnis ist in Byte.</summary>
    [Test]
    procedure ResidentBytesInBytes;
    /// <summary>Rechnen kostet Rechenzeit des Threads, Warten kaum.</summary>
    [Test]
    procedure ThreadCpuMsGrowsWithWork;
    /// <summary>Rechnername und Benutzer sind dabei, jeder Name nur einmal, keiner leer.</summary>
    [Test]
    procedure IdentityNamesHoldHostAndUser;
    /// <summary>Lässt sich /proc/self/status nicht öffnen (kein freier Deskriptor), sind Threads und Speicher -1.
    /// </summary>
    [Test]
    procedure UnreadableStatusGivesMinusOne;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  System.StrUtils,
  Atlas.Linux.Diagnostics.ProcessInfo,
  Atlas.Linux.Tests.Descriptors;

/// <summary>Erste Zeile von AFileName; /proc-Dateien melden die Größe 0, TFile.ReadAllText läse nichts.</summary>
function FirstLine(const AFileName: string): string;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.LoadFromFile(AFileName);
    Result := Trim(mLines[0]);
  finally
    mLines.Free;
  end;
end;

{ TLinuxProcessInfoTests }

procedure TLinuxProcessInfoTests.ThreadCountSeesNewThread;
var
  mBefore, mDuring: Integer;
  mRelease, mStarted: TEvent;
  mThread: TThread;
begin
  mBefore := TProcessInfo.ThreadCount;
  mRelease := TEvent.Create(nil, True, False, '');
  mStarted := TEvent.Create(nil, True, False, '');
  try
    mThread := TThread.CreateAnonymousThread(
      procedure
      begin
        mStarted.SetEvent;
        mRelease.WaitFor(10000);
      end);
    mThread.FreeOnTerminate := False;
    mThread.Start;
    try
      Assert.AreEqual<TWaitResult>(wrSignaled, mStarted.WaitFor(5000));
      mDuring := TProcessInfo.ThreadCount;
    finally
      mRelease.SetEvent;
      mThread.WaitFor;
      mThread.Free;
    end;
  finally
    mStarted.Free;
    mRelease.Free;
  end;
  Assert.IsTrue(mBefore >= 1, IntToStr(mBefore));
  Assert.IsTrue(mDuring > mBefore, Format('%d -> %d', [mBefore, mDuring]));
end;

procedure TLinuxProcessInfoTests.ResidentBytesInBytes;
var
  mBytes: Int64;
begin
  mBytes := TProcessInfo.ResidentBytes;
  // Ein laufendes Testprogramm belegt sicher mehr als ein MB.
  Assert.IsTrue(mBytes > 1024 * 1024, IntToStr(mBytes));
  Assert.AreEqual(Int64(0), mBytes mod 1024);
end;

procedure TLinuxProcessInfoTests.ThreadCpuMsGrowsWithWork;
const
  /// <summary>Verlangte Rechenzeit; so viel darf Warten nicht kosten.</summary>
  cWorkMs = 50;
  /// <summary>Längste Wanduhrzeit dafür, auf einem stark geteilten Rechner.</summary>
  cLimitMs = 10000;
var
  mBefore, mAfter: Int64;
  mWatch: TStopwatch;
  mSum: Double;
begin
  mBefore := TProcessInfo.ThreadCpuMs;
  Assert.IsTrue(mBefore >= 0, IntToStr(mBefore));
  mSum := 0;
  mWatch := TStopwatch.StartNew;
  repeat
    mSum := mSum + Sqrt(mWatch.ElapsedTicks);
    mAfter := TProcessInfo.ThreadCpuMs;
  until (mAfter - mBefore >= cWorkMs) or (mWatch.ElapsedMilliseconds >= cLimitMs);
  Assert.IsTrue(mSum > 0);
  Assert.IsTrue(mAfter - mBefore >= cWorkMs, Format('rechnen: %d -> %d', [mBefore, mAfter]));
  mBefore := TProcessInfo.ThreadCpuMs;
  TThread.Sleep(2 * cWorkMs);
  mAfter := TProcessInfo.ThreadCpuMs;
  Assert.IsTrue(mAfter - mBefore < cWorkMs, Format('warten: %d -> %d', [mBefore, mAfter]));
end;

procedure TLinuxProcessInfoTests.IdentityNamesHoldHostAndUser;
var
  mNames: TArray<string>;
  mHost: string;
  mIndex: Integer;
begin
  mNames := TProcessInfo.IdentityNames;
  mHost := FirstLine('/proc/sys/kernel/hostname');
  Assert.AreNotEqual('', mHost);
  Assert.IsTrue(IndexStr(mHost, mNames) >= 0, mHost);
  if GetEnvironmentVariable('USER') <> '' then
  begin
    Assert.IsTrue(IndexStr(GetEnvironmentVariable('USER'), mNames) >= 0);
  end;
  for mIndex := 0 to High(mNames) do
  begin
    Assert.AreNotEqual('', mNames[mIndex]);
    Assert.AreEqual(mIndex, IndexStr(mNames[mIndex], mNames), mNames[mIndex]);
  end;
end;

procedure TLinuxProcessInfoTests.UnreadableStatusGivesMinusOne;
var
  mNoFds: TNoFreeDescriptors;
  mThreads: Integer;
  mResident: Int64;
begin
  mNoFds := TNoFreeDescriptors.Take;
  try
    mThreads := TProcessInfo.ThreadCount;
    mResident := TProcessInfo.ResidentBytes;
  finally
    mNoFds.Restore;
  end;
  Assert.AreEqual(-1, mThreads);
  Assert.AreEqual(Int64(-1), mResident);
  Assert.IsTrue(TProcessInfo.ThreadCount > 0, 'Danach wieder lesbar');
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxProcessInfoTests);
{$ENDIF}

end.
