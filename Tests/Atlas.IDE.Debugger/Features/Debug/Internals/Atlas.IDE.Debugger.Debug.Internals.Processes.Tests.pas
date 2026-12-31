unit Atlas.IDE.Debugger.Debug.Internals.Processes.Tests;

// Laufende Prozesse (#2171): Pfad, Startzeit und Befehlszeile eines gestarteten Programms, eigener Prozess.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugProcessesTests = class
  public
    /// <summary>Der eigene Prozess hat einen Pfad, eine unbekannte Kennung keinen.</summary>
    [Test]
    procedure PathOfOwnProcess;
    /// <summary>Named findet ein gestartetes Programm; Startzeit und Befehlszeile nur auf Wunsch.</summary>
    [Test]
    procedure NamedFindsStartedProgram;
    /// <summary>Den eigenen Prozess lässt Named aus.</summary>
    [Test]
    procedure NamedLeavesOutOwnProcess;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Reattach,
  Atlas.IDE.Debugger.Debug.Internals.LaunchPrograms,
  Atlas.IDE.Debugger.Debug.Internals.Processes;

/// <summary>Programm AName aus dem Systemordner.</summary>
function SystemExe(const AName: string): string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('SystemRoot')) + 'System32\' + AName;
end;

/// <summary>Startet ein Programm, das einige Sekunden läuft; der Aufrufer beendet es.</summary>
function StartPing: Cardinal;
begin
  Result := TAtlasLaunchPrograms.Start(SystemExe('ping.exe'), '-n 30 127.0.0.1', '', '');
  Assert.IsTrue(Result <> 0, 'ping.exe startet nicht');
end;

/// <summary>Prozess APid unter denen mit dem Namen AName.</summary>
function Find(const AName: string; APid: Cardinal; ADetails: Boolean; out AProcess: TAtlasReattachProcess): Boolean;
var
  mProcess: TAtlasReattachProcess;
begin
  AProcess := Default(TAtlasReattachProcess);
  for mProcess in TAtlasDebugProcesses.Named(AName, ADetails) do
  begin
    if mProcess.Pid = APid then
    begin
      AProcess := mProcess;
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasDebugProcessesTests }

procedure TAtlasDebugProcessesTests.PathOfOwnProcess;
begin
  Assert.IsTrue(SameText(ExtractFileName(ParamStr(0)),
    ExtractFileName(TAtlasDebugProcesses.PathOf(GetCurrentProcessId))));
  Assert.AreEqual('', TAtlasDebugProcesses.PathOf(0));
end;

procedure TAtlasDebugProcessesTests.NamedFindsStartedProgram;
var
  mPid: Cardinal;
  mProcess: TAtlasReattachProcess;
begin
  mPid := StartPing;
  try
    Assert.IsTrue(Find('PING.exe', mPid, True, mProcess));
    Assert.IsTrue(SameText('ping.exe', ExtractFileName(mProcess.Path)));
    Assert.IsTrue(mProcess.CommandLine.Contains('127.0.0.1'));
    Assert.IsTrue(Abs(Now - mProcess.StartedAt) < 1);
    Assert.IsTrue(Find('PING.exe', mPid, False, mProcess));
    Assert.IsTrue(mProcess.Path <> '');
    Assert.AreEqual('', mProcess.CommandLine);
    Assert.IsTrue(mProcess.StartedAt = 0);
  finally
    TAtlasLaunchPrograms.Kill(mPid);
  end;
end;

procedure TAtlasDebugProcessesTests.NamedLeavesOutOwnProcess;
var
  mProcess: TAtlasReattachProcess;
begin
  Assert.IsFalse(Find(ExtractFileName(ParamStr(0)), GetCurrentProcessId, False, mProcess));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugProcessesTests);

end.
