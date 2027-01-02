unit Atlas.WinBase.Process.Job.Tests;

// Tests des Windows-Jobs für Kindprozesse (#3857): Terminate und das Freigeben beenden die aufgenommenen Prozesse; ohne
// „beim Schließen beenden“ und nach KeepOnClose tut das nur Terminate.

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework,
  Atlas.WinBase.Process.Job;

type
  [TestFixture]
  TAtlasProcessJobTests = class
  private
    /// <summary>Startet ping (rund 30 s) angehalten, nimmt es in AJob auf und lässt es laufen; Handle des Prozesses.
    /// </summary>
    function StartIn(AJob: TAtlasProcessJob): THandle;
  public
    /// <summary>Terminate beendet die Prozesse des Jobs mit dem genannten Exit-Code.</summary>
    [Test]
    procedure TerminateEndsProcesses;
    /// <summary>Das Freigeben schließt den Job und beendet, was noch läuft.</summary>
    [Test]
    procedure FreeEndsProcesses;
    /// <summary>Ohne „beim Schließen beenden“ überlebt der Prozess das Freigeben des Jobs.</summary>
    [Test]
    procedure FreeKeepsProcessesWhenAsked;
    /// <summary>Terminate wirkt auch ohne „beim Schließen beenden“.</summary>
    [Test]
    procedure TerminateWorksWithoutKillOnClose;
    /// <summary>Nach KeepOnClose überlebt der Prozess das Freigeben auch in einem Job mit „beim Schließen beenden“.
    /// </summary>
    [Test]
    procedure KeepOnCloseLiftsTheLimit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.WinBase.Process;

const
  cExitCode = 7;
  cWaitMs = 5000;
  cStillRunningMs = 300;

function TAtlasProcessJobTests.StartIn(AJob: TAtlasProcessJob): THandle;
var
  mLaunch: TAtlasProcessLaunch;
  mInfo: TProcessInformation;
begin
  mLaunch := TAtlasProcessLaunch.Create('', TPath.Combine(GetEnvironmentVariable('SystemRoot'),
    'System32\PING.EXE') + ' -n 30 127.0.0.1', '', 0, 0, 0);
  mLaunch.Flags := CREATE_SUSPENDED or CREATE_NO_WINDOW;
  Assert.IsTrue(TAtlasProcessLauncher.Launch(mLaunch, mInfo), 'Start');
  Assert.IsTrue(AJob.Assign(mInfo.hProcess), 'Assign');
  ResumeThread(mInfo.hThread);
  CloseHandle(mInfo.hThread);
  Result := mInfo.hProcess;
end;

procedure TAtlasProcessJobTests.TerminateEndsProcesses;
var
  mJob: TAtlasProcessJob;
  mProcess: THandle;
  mCode: DWORD;
begin
  mJob := TAtlasProcessJob.Create;
  try
    mProcess := StartIn(mJob);
    try
      mJob.Terminate(cExitCode);
      Assert.IsTrue(WaitForSingleObject(mProcess, cWaitMs) = WAIT_OBJECT_0, 'beendet');
      Assert.IsTrue(GetExitCodeProcess(mProcess, mCode), 'Exit-Code');
      Assert.AreEqual(cExitCode, Integer(mCode));
    finally
      CloseHandle(mProcess);
    end;
  finally
    mJob.Free;
  end;
end;

procedure TAtlasProcessJobTests.FreeEndsProcesses;
var
  mJob: TAtlasProcessJob;
  mProcess: THandle;
begin
  mJob := TAtlasProcessJob.Create;
  try
    mProcess := StartIn(mJob);
  finally
    mJob.Free;
  end;
  try
    Assert.IsTrue(WaitForSingleObject(mProcess, cWaitMs) = WAIT_OBJECT_0, 'beendet');
  finally
    CloseHandle(mProcess);
  end;
end;

procedure TAtlasProcessJobTests.FreeKeepsProcessesWhenAsked;
var
  mJob: TAtlasProcessJob;
  mProcess: THandle;
begin
  mJob := TAtlasProcessJob.Create(False);
  try
    mProcess := StartIn(mJob);
  finally
    mJob.Free;
  end;
  try
    Assert.IsTrue(WaitForSingleObject(mProcess, cStillRunningMs) = WAIT_TIMEOUT, 'läuft weiter');
  finally
    TerminateProcess(mProcess, cExitCode);
    CloseHandle(mProcess);
  end;
end;

procedure TAtlasProcessJobTests.TerminateWorksWithoutKillOnClose;
var
  mJob: TAtlasProcessJob;
  mProcess: THandle;
begin
  mJob := TAtlasProcessJob.Create(False);
  try
    mProcess := StartIn(mJob);
    try
      Assert.IsTrue(mJob.Terminate(cExitCode), 'Terminate');
      Assert.IsTrue(WaitForSingleObject(mProcess, cWaitMs) = WAIT_OBJECT_0, 'beendet');
    finally
      CloseHandle(mProcess);
    end;
  finally
    mJob.Free;
  end;
end;

procedure TAtlasProcessJobTests.KeepOnCloseLiftsTheLimit;
var
  mJob: TAtlasProcessJob;
  mProcess: THandle;
begin
  mJob := TAtlasProcessJob.Create(True);
  try
    mProcess := StartIn(mJob);
    Assert.IsTrue(mJob.KeepOnClose, 'KeepOnClose');
  finally
    mJob.Free;
  end;
  try
    Assert.IsTrue(WaitForSingleObject(mProcess, cStillRunningMs) = WAIT_TIMEOUT, 'läuft weiter');
  finally
    TerminateProcess(mProcess, cExitCode);
    CloseHandle(mProcess);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProcessJobTests);

end.
