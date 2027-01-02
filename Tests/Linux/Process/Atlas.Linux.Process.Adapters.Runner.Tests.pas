unit Atlas.Linux.Process.Adapters.Runner.Tests;

// Tests für TProcessRunner unter Linux (#3990): stdout und stderr kommen gemeinsam zeilenweise als UTF-8, auch die
// letzte Zeile ohne Zeilenende; der Exit-Code kommt zurück, das Arbeitsverzeichnis gilt, ein fehlendes Programm ist
// EProcessError, und Cancel beendet einen laufenden Prozess. Die Tests laufen im FPC-Lauf
// (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework,
  Atlas.Common.Process.Contract;

type
  [TestFixture]
  TLinuxProcessRunnerTests = class
  private
    /// <summary>Führt AScript mit /bin/sh -c aus; die Zeilen mit '|' verbunden.</summary>
    function Shell(const AScript, AWorkingDir: string; out ALines: string): Integer;
    /// <summary>Führt AScript mit /bin/sh -c und WholeTree aus und gibt jede Zeile an AOnLine. Der Lauf muss enden,
    /// lange bevor ein zurückgelassener Enkelprozess (sleep 20) es tut.</summary>
    function ShellTree(const AScript: string; const AOnLine: TProcessLineEvent): Integer;
  public
    /// <summary>stderr steht in derselben Folge wie stdout; der Exit-Code des Skripts kommt zurück.</summary>
    [Test]
    procedure MergesStdErrAndReturnsExitCode;
    /// <summary>Ein fehlgeschlagener Lauf (Exit-Code 1) ist kein Erfolg.</summary>
    [Test]
    procedure FailureIsNotZero;
    /// <summary>Durch ein Signal beendet: 128 + Signalnummer wie in der Shell.</summary>
    [Test]
    procedure SignalGivesShellCode;
    /// <summary>Auch die letzte Zeile ohne Zeilenende kommt an.</summary>
    [Test]
    procedure EmitsLastLineWithoutBreak;
    [Test]
    procedure DecodesUtf8;
    [Test]
    procedure UsesWorkingDir;
    /// <summary>Ein Programm, das es nicht gibt, ist EProcessError mit seinem Namen.</summary>
    [Test]
    procedure MissingProgramRaises;
    /// <summary>Cancel aus einem anderen Thread beendet den laufenden Prozess; Run meldet EProcessCancelled.</summary>
    [Test]
    procedure CancelStopsRunningChild;
    /// <summary>WholeTree: Cancel beendet auch, was der Prozess gestartet hat; sonst hielte es die Pipe offen und liefe
    /// weiter.</summary>
    [Test]
    procedure CancelStopsWholeTree;
    /// <summary>WholeTree: Stürzt der Prozess selbst ab, endet auch, was er gestartet hat.</summary>
    [Test]
    procedure CrashStopsWholeTree;
    /// <summary>WholeTree: Der Lauf endet mit dem Prozess, auch wenn ein Enkel die Ausgabe offen hält; Zeilen und
    /// Exit-Code sind die des Prozesses, und der Enkel endet.</summary>
    [Test]
    procedure WholeTreeEndsWithProcess;
    /// <summary>WholeTree: Ein Enkel in eigener Sitzung (setsid) gehört nicht mehr zur Prozessgruppe und hält den Lauf
    /// trotzdem nicht auf.</summary>
    [Test]
    procedure DetachedGrandchildDoesNotDelay;
    /// <summary>WholeTree: Ein Enkel, der ununterbrochen schreibt, hält den Lauf nicht auf.</summary>
    [Test]
    procedure WritingGrandchildDoesNotDelay;
    /// <summary>WholeTree: Was der Prozess vor seinem Ende geschrieben hat, kommt vollständig an, auch wenn es beim
    /// Ende noch ungelesen in der Pipe steht.</summary>
    [Test]
    procedure WholeTreeKeepsAllOutput;
    /// <summary>WholeTree: Schließt der Prozess seine Ausgabe vorzeitig, gilt trotzdem erst sein Ende.</summary>
    [Test]
    procedure ClosedOutputWaitsForExitCode;
    /// <summary>Ohne WholeTree liest der Lauf wie bisher bis zum Ende der Ausgabe, auch die eines Enkels.</summary>
    [Test]
    procedure WithoutTreeReadsToEnd;
    /// <summary>Ohne WholeTree: Ein Enkel, der seine Ausgabe umleitet, hält den Lauf nicht auf (#4330).</summary>
    [Test]
    procedure RedirectedGrandchildDoesNotDelay;
    /// <summary>Der Prozess erbt nur stdin, stdout und stderr (#4330).</summary>
    [Test]
    procedure InheritsOnlyStandardStreams;
    /// <summary>LowPriority gilt auch für alles, was der Prozess startet.</summary>
    [Test]
    procedure LowPriorityIsInherited;
    /// <summary>Nach Cancel startet Run keinen Prozess mehr, sondern meldet sofort EProcessCancelled, auch beim
    /// zweiten Aufruf und für ein Programm, das es nicht gibt (kein Startfehler).</summary>
    [Test]
    procedure RunAfterCancelStartsNothing;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Linux.Documents.PathCanonicalizer,
  Atlas.Linux.Process.Adapters.Runner;

{ TLinuxProcessRunnerTests }

function TLinuxProcessRunnerTests.Shell(const AScript, AWorkingDir: string; out ALines: string): Integer;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mLines: string;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := '/bin/sh';
  mRequest.Arguments := ['-c', AScript];
  mRequest.WorkingDir := AWorkingDir;
  mLines := '';
  Result := mRunner.Run(mRequest,
    procedure(const ALine: string)
    begin
      mLines := mLines + ALine + '|';
    end);
  ALines := mLines;
end;

function TLinuxProcessRunnerTests.ShellTree(const AScript: string; const AOnLine: TProcessLineEvent): Integer;
const
  cLimitMs = 10000;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mWatch: TStopwatch;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := '/bin/sh';
  mRequest.Arguments := ['-c', AScript];
  mRequest.WholeTree := True;
  mWatch := TStopwatch.StartNew;
  Result := mRunner.Run(mRequest, AOnLine);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, 'Dauer in ms: ' + IntToStr(mWatch.ElapsedMilliseconds));
end;

procedure TLinuxProcessRunnerTests.MergesStdErrAndReturnsExitCode;
var
  mLines: string;
begin
  Assert.AreEqual(7, Shell('echo vorn; echo mitte >&2; echo hinten; exit 7', '', mLines));
  Assert.AreEqual('vorn|mitte|hinten|', mLines);
end;

procedure TLinuxProcessRunnerTests.FailureIsNotZero;
var
  mLines: string;
begin
  Assert.AreEqual(1, Shell('exit 1', '', mLines));
  Assert.AreEqual(0, Shell('exit 0', '', mLines));
end;

procedure TLinuxProcessRunnerTests.SignalGivesShellCode;
var
  mLines: string;
begin
  // SIGKILL ist 9.
  Assert.AreEqual(128 + 9, Shell('kill -9 $$', '', mLines));
end;

procedure TLinuxProcessRunnerTests.EmitsLastLineWithoutBreak;
var
  mLines: string;
begin
  Assert.AreEqual(0, Shell('printf "a\nb"', '', mLines));
  Assert.AreEqual('a|b|', mLines);
end;

procedure TLinuxProcessRunnerTests.DecodesUtf8;
var
  mLines: string;
begin
  Assert.AreEqual(0, Shell('printf "M\303\244rz\n"', '', mLines));
  Assert.AreEqual('M' + #$00E4 + 'rz|', mLines);
end;

procedure TLinuxProcessRunnerTests.UsesWorkingDir;
var
  mFolder, mLines: string;
begin
  mFolder := TLinuxPathCanonicalizer.Canonicalize(ExcludeTrailingPathDelimiter(TPath.GetTempPath));
  Assert.AreEqual(0, Shell('pwd -P', mFolder, mLines));
  Assert.AreEqual(mFolder + '|', mLines);
end;

procedure TLinuxProcessRunnerTests.MissingProgramRaises;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mRaised: string;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := '/atlas-3990/gibt-es-nicht';
  mRaised := '';
  try
    mRunner.Run(mRequest, nil);
  except
    on E: EProcessError do
      mRaised := E.ClassName + ': ' + E.Message;
  end;
  Assert.IsTrue(mRaised.StartsWith(EProcessError.ClassName + ':'), mRaised);
  Assert.IsTrue(mRaised.Contains('gibt-es-nicht'), mRaised);
end;

/// <summary>Führt ARequest aus und bricht nach 200 ms aus einem anderen Thread ab; Dauer in Millisekunden. Run muss
/// EProcessCancelled melden.</summary>
function RunCancelled(const ARequest: TProcessRequest): Int64;
var
  mRunner: IProcessRunner;
  mStopper: TThread;
  mWatch: TStopwatch;
  mCancelled: Boolean;
begin
  mRunner := TProcessRunner.Create;
  mStopper := TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep(200);
      mRunner.Cancel;
    end);
  mStopper.FreeOnTerminate := False;
  mCancelled := False;
  mWatch := TStopwatch.StartNew;
  mStopper.Start;
  try
    try
      mRunner.Run(ARequest, nil);
    except
      on EProcessCancelled do
        mCancelled := True;
    end;
  finally
    mStopper.WaitFor;
    mStopper.Free;
  end;
  Result := mWatch.ElapsedMilliseconds;
  Assert.IsTrue(mCancelled);
end;

procedure TLinuxProcessRunnerTests.CancelStopsRunningChild;
var
  mRequest: TProcessRequest;
  mElapsed: Int64;
begin
  mRequest := Default(TProcessRequest);
  // Direkt, nicht über sh: Ein Enkel hielte die Pipe offen, und das Lesen endete erst mit ihm.
  mRequest.Executable := '/bin/sleep';
  mRequest.Arguments := ['30'];
  mElapsed := RunCancelled(mRequest);
  Assert.IsTrue(mElapsed < 10000, IntToStr(mElapsed));
end;

procedure TLinuxProcessRunnerTests.CancelStopsWholeTree;
var
  mRequest: TProcessRequest;
  mElapsed: Int64;
begin
  mRequest := Default(TProcessRequest);
  mRequest.Executable := '/bin/sh';
  // Zwei Enkel, einer im Hintergrund: Run kehrt erst zurück, wenn beide die Pipe geschlossen haben.
  mRequest.Arguments := ['-c', 'sleep 30 & sleep 30; echo weiter'];
  mRequest.WholeTree := True;
  mElapsed := RunCancelled(mRequest);
  Assert.IsTrue(mElapsed < 10000, IntToStr(mElapsed));
end;

/// <summary>True, solange der Prozess APid läuft; ein beendeter zählt nicht, weder vor dem Abholen (Zombie) noch in dem
/// kurzen Moment, in dem ihn der Kernel danach entfernt (Zustand X).</summary>
function IsRunning(const APid: string): Boolean;
var
  mStatus: TStringList;
begin
  mStatus := TStringList.Create;
  try
    try
      mStatus.LoadFromFile('/proc/' + APid + '/status');
    except
      on EStreamError do
        Exit(False);
    end;
    // Endet der Prozess zwischen Öffnen und Lesen, bleibt der Text leer: Auch dann läuft er nicht mehr.
    Result := mStatus.Text.Contains('State:') and not mStatus.Text.Contains('State:'#9'Z') and
      not mStatus.Text.Contains('State:'#9'X');
  finally
    mStatus.Free;
  end;
end;

procedure TLinuxProcessRunnerTests.LowPriorityIsInherited;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mLines, mNormal: string;
begin
  // nice ohne Befehl gibt die eigene Priorität aus.
  Assert.AreEqual(0, Shell('nice', '', mNormal));
  mRunner := TProcessRunner.Create;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := '/bin/sh';
  mRequest.Arguments := ['-c', 'nice; exit 0'];
  mRequest.LowPriority := True;
  mLines := '';
  Assert.AreEqual(0, mRunner.Run(mRequest,
    procedure(const ALine: string)
    begin
      mLines := mLines + ALine;
    end));
  Assert.IsTrue(StrToInt(mLines) > StrToInt(mNormal.Replace('|', '')), mLines);
  mRequest.WholeTree := True;
  mLines := '';
  mRunner.Run(mRequest,
    procedure(const ALine: string)
    begin
      mLines := mLines + ALine;
    end);
  Assert.IsTrue(StrToInt(mLines) > StrToInt(mNormal.Replace('|', '')), 'auch mit eigener Gruppe: ' + mLines);
end;

procedure TLinuxProcessRunnerTests.CrashStopsWholeTree;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mPid: string;
  mWatch: TStopwatch;
begin
  mRequest := Default(TProcessRequest);
  mRequest.Executable := '/bin/sh';
  // Der Enkel hält die Pipe nicht offen: Run kehrt mit dem Absturz zurück. SIGKILL ist 9.
  mRequest.Arguments := ['-c', 'sleep 30 >/dev/null 2>&1 & echo $!; kill -9 $$'];
  mRequest.WholeTree := True;
  mPid := '';
  mRunner := TProcessRunner.Create;
  Assert.AreEqual(128 + 9, mRunner.Run(mRequest,
    procedure(const ALine: string)
    begin
      mPid := ALine;
    end));
  Assert.IsTrue(StrToIntDef(mPid, 0) > 0, mPid);
  mWatch := TStopwatch.StartNew;
  while IsRunning(mPid) and (mWatch.ElapsedMilliseconds < 5000) do
  begin
    Sleep(10);
  end;
  Assert.IsFalse(IsRunning(mPid), 'Enkel ' + mPid + ' läuft weiter');
end;

procedure TLinuxProcessRunnerTests.WholeTreeEndsWithProcess;
var
  mLines: string;
  mPid: string;
  mWatch: TStopwatch;
begin
  mLines := '';
  Assert.AreEqual(3, ShellTree('sleep 20 & echo $!; printf "fertig"; exit 3',
    procedure(const ALine: string)
    begin
      mLines := mLines + ALine + '|';
    end));
  mPid := mLines.Substring(0, mLines.IndexOf('|'));
  Assert.AreEqual(mPid + '|fertig|', mLines);
  mWatch := TStopwatch.StartNew;
  while IsRunning(mPid) and (mWatch.ElapsedMilliseconds < 5000) do
  begin
    Sleep(10);
  end;
  Assert.IsFalse(IsRunning(mPid), 'Enkel ' + mPid + ' läuft weiter');
end;

procedure TLinuxProcessRunnerTests.DetachedGrandchildDoesNotDelay;
var
  mLines: string;
begin
  mLines := '';
  // Erst nach der Zeile des Enkels steht fest, dass er seine eigene Sitzung hat.
  Assert.AreEqual(4, ShellTree('setsid sh -c "echo los; exec sleep 20" & sleep 0.5; echo fertig; exit 4',
    procedure(const ALine: string)
    begin
      mLines := mLines + ALine + '|';
    end));
  Assert.AreEqual('los|fertig|', mLines);
end;

procedure TLinuxProcessRunnerTests.WritingGrandchildDoesNotDelay;
var
  mDone: Boolean;
begin
  mDone := False;
  Assert.AreEqual(0, ShellTree('timeout 20 yes & sleep 0.2; echo fertig; exit 0',
    procedure(const ALine: string)
    begin
      mDone := mDone or (ALine = 'fertig');
    end));
  Assert.IsTrue(mDone, 'Die Zeile des Prozesses fehlt');
end;

procedure TLinuxProcessRunnerTests.WholeTreeKeepsAllOutput;
const
  cLines = 100000;
  // Ab hier passt der Rest in die Pipe (64 KB): Der Prozess endet, während der Leser noch wartet.
  cPauseAt = 95000;
var
  mCount: Integer;
  mLast: string;
begin
  mCount := 0;
  mLast := '';
  Assert.AreEqual(5, ShellTree('sleep 20 & seq 1 ' + IntToStr(cLines) + '; exit 5',
    procedure(const ALine: string)
    begin
      Inc(mCount);
      mLast := ALine;
      if mCount = cPauseAt then
      begin
        Sleep(500);
      end;
    end));
  Assert.AreEqual(cLines, mCount);
  Assert.AreEqual(IntToStr(cLines), mLast);
end;

procedure TLinuxProcessRunnerTests.ClosedOutputWaitsForExitCode;
begin
  Assert.AreEqual(6, ShellTree('exec >&- 2>&-; sleep 0.3; exit 6', nil));
end;

procedure TLinuxProcessRunnerTests.WithoutTreeReadsToEnd;
var
  mLines: string;
begin
  Assert.AreEqual(2, Shell('(sleep 0.5; echo spaet) & echo fertig; exit 2', '', mLines));
  Assert.AreEqual('fertig|spaet|', mLines);
end;

procedure TLinuxProcessRunnerTests.RedirectedGrandchildDoesNotDelay;
var
  mLines: string;
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Assert.AreEqual(0, Shell('sleep 20 </dev/null >/dev/null 2>&1 & echo fertig', '', mLines));
  Assert.AreEqual('fertig|', mLines);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 10000, 'Dauer in ms: ' + IntToStr(mWatch.ElapsedMilliseconds));
end;

procedure TLinuxProcessRunnerTests.InheritsOnlyStandardStreams;
var
  mLines: string;
begin
  // ls läuft als eigener Prozess: Sein Deskriptor für den Ordner steht nicht in der Liste der Shell.
  Assert.AreEqual(0, Shell('ls /proc/$$/fd; exit 0', '', mLines));
  Assert.AreEqual('0|1|2|', mLines);
end;

procedure TLinuxProcessRunnerTests.RunAfterCancelStartsNothing;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mMarker, mRaised: string;
  mAttempt: Integer;
begin
  mMarker := TPath.Combine(TPath.GetTempPath, 'atlas-runner-' + TGUID.NewGuid.ToString + '.txt');
  mRunner := TProcessRunner.Create;
  mRunner.Cancel;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := '/bin/sh';
  mRequest.Arguments := ['-c', 'touch "' + mMarker + '"'];
  for mAttempt := 1 to 2 do
  begin
    if mAttempt = 2 then
    begin
      mRequest.Executable := '/gibt-es-nicht/sh';
    end;
    mRaised := '';
    try
      mRunner.Run(mRequest, nil);
    except
      on E: EProcessCancelled do
        mRaised := E.Message;
    end;
    // Die Meldung nennt das Programm.
    Assert.IsTrue(mRaised.StartsWith('sh:'), 'Aufruf ' + IntToStr(mAttempt) + ': ' + mRaised);
  end;
  Assert.IsFalse(FileExists(mMarker), 'Der Prozess darf nicht gestartet sein');
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxProcessRunnerTests);
{$ENDIF}

end.
