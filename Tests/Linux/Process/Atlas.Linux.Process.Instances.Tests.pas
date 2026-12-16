unit Atlas.Linux.Process.Instances.Tests;

// Tests für TProcessInstances unter Linux (#3990): Prozesse nach Programmname aus /proc, ohne Rücksicht auf die
// Schreibweise; ohne lesbares /proc/<pid>/exe (beendetes, nicht abgeholtes Kind) zählt /proc/<pid>/comm. Die Tests
// laufen im FPC-Lauf (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxProcessInstancesTests = class
  public
    /// <summary>Der eigene Prozess ist unter seinem Programmnamen dabei, auch in Großbuchstaben.</summary>
    [Test]
    procedure FindsOwnProcess;
    [Test]
    procedure UnknownNameFindsNothing;
    /// <summary>Ein beendetes, noch nicht abgeholtes Kind hat kein exe mehr; es zählt über comm.</summary>
    [Test]
    procedure ZombieFoundByComm;
    /// <summary>Running: der eigene Prozess ja, Nummer 0 und ein abgeholtes Kind nicht.</summary>
    [Test]
    procedure RunningMatchesProcessState;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  BaseUnix,
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Atlas.Linux.Process.Instances;

function Contains(const AIds: TArray<Cardinal>; AId: Cardinal): Boolean;
var
  mId: Cardinal;
begin
  Result := False;
  for mId in AIds do
  begin
    if mId = AId then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Startet /bin/true, das sofort endet; der Aufrufer holt es mit FpWaitPid ab.</summary>
function StartEndingChild: TPid;
var
  mArgs: array[0..1] of PAnsiChar;
begin
  mArgs[0] := '/bin/true';
  mArgs[1] := nil;
  Result := FpFork;
  if Result = 0 then
  begin
    FpExecve(mArgs[0], @mArgs[0], nil);
    FpExit(127);
  end;
end;

/// <summary>True, sobald APid beendet, aber noch nicht abgeholt ist (Zustand Z in /proc/<pid>/stat).</summary>
function WaitForZombie(APid: TPid): Boolean;
var
  mWatch: TStopwatch;
  mLines: TStringList;
  mStat: string;
begin
  mWatch := TStopwatch.StartNew;
  repeat
    // /proc-Dateien melden die Größe 0; TFile.ReadAllText läse nichts.
    mLines := TStringList.Create;
    try
      mLines.LoadFromFile(Format('/proc/%d/stat', [APid]));
      mStat := mLines.Text;
    finally
      mLines.Free;
    end;
    // Feld 3 nach dem Namen in Klammern.
    if Copy(mStat, Pos(') ', mStat) + 2, 1) = 'Z' then
    begin
      Exit(True);
    end;
    Sleep(10);
  until mWatch.ElapsedMilliseconds > 5000;
  Result := False;
end;

{ TLinuxProcessInstancesTests }

procedure TLinuxProcessInstancesTests.FindsOwnProcess;
var
  mName: string;
begin
  mName := ExtractFileName(ParamStr(0));
  Assert.IsTrue(Contains(TProcessInstances.IdsOf(mName), Cardinal(FpGetPid)), mName);
  Assert.IsTrue(Contains(TProcessInstances.IdsOf(UpperCase(mName)), Cardinal(FpGetPid)), UpperCase(mName));
end;

procedure TLinuxProcessInstancesTests.UnknownNameFindsNothing;
begin
  Assert.AreEqual(0, Integer(Length(TProcessInstances.IdsOf('atlas-gibt-es-nicht-3990'))));
end;

procedure TLinuxProcessInstancesTests.ZombieFoundByComm;
var
  mChild: TPid;
  mStatus: cint;
begin
  mChild := StartEndingChild;
  Assert.IsTrue(mChild > 0);
  try
    Assert.IsTrue(WaitForZombie(mChild), IntToStr(mChild));
    Assert.IsTrue(Contains(TProcessInstances.IdsOf('true'), Cardinal(mChild)), IntToStr(mChild));
    Assert.IsTrue(TProcessInstances.Running(Cardinal(mChild)), 'zombie still has a pid');
  finally
    FpWaitPid(mChild, @mStatus, 0);
  end;
end;

procedure TLinuxProcessInstancesTests.RunningMatchesProcessState;
var
  mChild: TPid;
  mStatus: cint;
begin
  Assert.IsTrue(TProcessInstances.Running(Cardinal(FpGetPid)));
  Assert.IsFalse(TProcessInstances.Running(0));
  mChild := StartEndingChild;
  Assert.IsTrue(mChild > 0);
  FpWaitPid(mChild, @mStatus, 0);
  Assert.IsFalse(TProcessInstances.Running(Cardinal(mChild)));
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxProcessInstancesTests);
{$ENDIF}

end.
