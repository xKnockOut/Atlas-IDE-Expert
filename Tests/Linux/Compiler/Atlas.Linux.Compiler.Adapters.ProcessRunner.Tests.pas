unit Atlas.Linux.Compiler.Adapters.ProcessRunner.Tests;

// Tests für TProcessRunner unter Linux (#3990): stdout und stderr kommen gemeinsam zeilenweise als UTF-8, auch die
// letzte Zeile ohne Zeilenende; der Exit-Code kommt zurück, das Arbeitsverzeichnis gilt, ein fehlendes Programm ist
// ECompilerError, und Cancel beendet einen laufenden Prozess. Die Tests laufen im FPC-Lauf
// (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxProcessRunnerTests = class
  private
    /// <summary>Führt AScript mit /bin/sh -c aus; die Zeilen mit '|' verbunden.</summary>
    function Shell(const AScript, AWorkingDir: string; out ALines: string): Integer;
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
    /// <summary>Ein Programm, das es nicht gibt, ist ECompilerError mit seinem Namen.</summary>
    [Test]
    procedure MissingProgramRaises;
    /// <summary>Cancel aus einem anderen Thread beendet den laufenden Prozess; Run meldet ECompilerCancelled.</summary>
    [Test]
    procedure CancelStopsRunningChild;
    /// <summary>WholeTree: Cancel beendet auch, was der Prozess gestartet hat; sonst hielte es die Pipe offen und liefe
    /// weiter.</summary>
    [Test]
    procedure CancelStopsWholeTree;
    /// <summary>Nach Cancel startet Run keinen Prozess mehr, sondern meldet sofort ECompilerCancelled, auch beim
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
  Atlas.Common.Compiler.Contract,
  Atlas.Linux.Documents.PathCanonicalizer,
  Atlas.Linux.Compiler.Adapters.ProcessRunner;

{ TLinuxProcessRunnerTests }

function TLinuxProcessRunnerTests.Shell(const AScript, AWorkingDir: string; out ALines: string): Integer;
var
  mRunner: ICompilerProcess;
  mRequest: TCompilerRequest;
  mLines: string;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TCompilerRequest);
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
  mRunner: ICompilerProcess;
  mRequest: TCompilerRequest;
  mRaised: string;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TCompilerRequest);
  mRequest.Executable := '/atlas-3990/gibt-es-nicht';
  mRaised := '';
  try
    mRunner.Run(mRequest, nil);
  except
    on E: ECompilerError do
      mRaised := E.ClassName + ': ' + E.Message;
  end;
  Assert.IsTrue(mRaised.StartsWith(ECompilerError.ClassName + ':'), mRaised);
  Assert.IsTrue(mRaised.Contains('gibt-es-nicht'), mRaised);
end;

/// <summary>Führt ARequest aus und bricht nach 200 ms aus einem anderen Thread ab; Dauer in Millisekunden. Run muss
/// ECompilerCancelled melden.</summary>
function RunCancelled(const ARequest: TCompilerRequest): Int64;
var
  mRunner: ICompilerProcess;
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
      on ECompilerCancelled do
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
  mRequest: TCompilerRequest;
  mElapsed: Int64;
begin
  mRequest := Default(TCompilerRequest);
  // Direkt, nicht über sh: Ein Enkel hielte die Pipe offen, und das Lesen endete erst mit ihm.
  mRequest.Executable := '/bin/sleep';
  mRequest.Arguments := ['30'];
  mElapsed := RunCancelled(mRequest);
  Assert.IsTrue(mElapsed < 10000, IntToStr(mElapsed));
end;

procedure TLinuxProcessRunnerTests.CancelStopsWholeTree;
var
  mRequest: TCompilerRequest;
  mElapsed: Int64;
begin
  mRequest := Default(TCompilerRequest);
  mRequest.Executable := '/bin/sh';
  // Zwei Enkel, einer im Hintergrund: Run kehrt erst zurück, wenn beide die Pipe geschlossen haben.
  mRequest.Arguments := ['-c', 'sleep 30 & sleep 30; echo weiter'];
  mRequest.WholeTree := True;
  mElapsed := RunCancelled(mRequest);
  Assert.IsTrue(mElapsed < 10000, IntToStr(mElapsed));
end;

procedure TLinuxProcessRunnerTests.RunAfterCancelStartsNothing;
var
  mRunner: ICompilerProcess;
  mRequest: TCompilerRequest;
  mMarker, mRaised: string;
  mAttempt: Integer;
begin
  mMarker := TPath.Combine(TPath.GetTempPath, 'atlas-runner-' + TGUID.NewGuid.ToString + '.txt');
  mRunner := TProcessRunner.Create;
  mRunner.Cancel;
  mRequest := Default(TCompilerRequest);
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
      on E: ECompilerCancelled do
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
