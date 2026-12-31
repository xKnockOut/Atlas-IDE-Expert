unit Atlas.IDE.Debugger.Debug.Internals.ConsoleProcess.Tests;

// Konsolenprogramm mit Pipes (#581): Ausgabe und Exit-Code, Eingabe, Umgebung, angehaltener Start (auch
// Freigabe vor dem Fortsetzen, #4571), Fehlschlag.
// Gestartet wird die Eingabeaufforderung von Windows.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConsoleProcessTests = class
  public
    /// <summary>Beide Ausgaben kommen getrennt an, danach der Exit-Code.</summary>
    [Test]
    procedure ReadsOutputErrorAndExitCode;
    /// <summary>Eine gesendete Zeile kommt beim Programm an; nach CloseInput endet es und nimmt nichts mehr.</summary>
    [Test]
    procedure SendsInputUntilClosed;
    /// <summary>Zusätzliche Variablen der Startoptionen stehen in der Umgebung.</summary>
    [Test]
    procedure PassesEnvironment;
    /// <summary>Mit Suspended läuft das Programm erst nach ResumeMain.</summary>
    [Test]
    procedure SuspendedStartWaitsForResume;
    /// <summary>Freigabe vor ResumeMain (Einstellung aus, Entladen): Das Programm läuft trotzdem weiter und endet.
    /// </summary>
    [Test]
    procedure ReleaseResumesSuspendedProgram;
    /// <summary>Terminate beendet das Programm.</summary>
    [Test]
    procedure TerminateEndsTheProgram;
    /// <summary>Eine fehlende EXE meldet den Windows-Fehler.</summary>
    [Test]
    procedure MissingExeReportsError;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Debugger.Debug.Contract.Console,
  Atlas.IDE.Debugger.Debug.Internals.ConsoleProcess;

const
  /// <summary>Längste Wartezeit auf das Ende eines Programms.</summary>
  cEndTimeoutMs = 20000;
  /// <summary>So lange muss ein angehaltenes Programm still bleiben.</summary>
  cSuspendedMs = 150;
  cPollMs = 10;

type
  /// <summary>Alles, was ein Programm bis zu seinem Ende geschrieben hat.</summary>
  TRunResult = record
    Output: string;
    Error: string;
    ExitCode: Cardinal;
  end;

/// <summary>Programm AName aus dem Systemordner.</summary>
function SystemExe(const AName: string): string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('SystemRoot')) + 'System32\' + AName;
end;

/// <summary>Neues Programm mit der Codepage von Windows für die Eingabe.</summary>
function NewProcess: IAtlasConsoleProcess;
begin
  Result := TAtlasConsoleProcess.Create(Integer(GetACP));
end;

/// <summary>Eingabeaufforderung mit AArguments.</summary>
function Shell(const AArguments: string): TAtlasConsoleStart;
begin
  Result := Default(TAtlasConsoleStart);
  Result.Exe := SystemExe('cmd.exe');
  Result.Arguments := AArguments;
end;

/// <summary>Sammelt die Ausgabe von AProcess bis zu seinem Ende.</summary>
function WaitForEnd(const AProcess: IAtlasConsoleProcess): TRunResult;
var
  mWatch: TStopwatch;
  mChunk: TAtlasConsoleChunk;
  mEnded: Boolean;
begin
  Result := Default(TRunResult);
  mWatch := TStopwatch.StartNew;
  repeat
    for mChunk in AProcess.TakeChunks do
    begin
      if mChunk.Stream = TAtlasConsoleStream.Error then
      begin
        Result.Error := Result.Error + TEncoding.ANSI.GetString(mChunk.Data);
      end
      else
      begin
        Result.Output := Result.Output + TEncoding.ANSI.GetString(mChunk.Data);
      end;
    end;
    mEnded := AProcess.Ended(Result.ExitCode);
    if not mEnded then
    begin
      Sleep(cPollMs);
    end;
  until mEnded or (mWatch.ElapsedMilliseconds > cEndTimeoutMs);
  Assert.IsTrue(mEnded, 'Programm endet nicht');
end;

{ TAtlasConsoleProcessTests }

procedure TAtlasConsoleProcessTests.ReadsOutputErrorAndExitCode;
var
  mProcess: IAtlasConsoleProcess;
  mResult: TRunResult;
  mError: Cardinal;
begin
  mProcess := NewProcess;
  Assert.IsTrue(mProcess.Start(Shell('/c (echo Hallo) & (echo Fehler 1>&2) & exit 3'), mError));
  Assert.IsTrue(mProcess.Pid <> 0);
  mResult := WaitForEnd(mProcess);
  Assert.AreEqual('Hallo', Trim(mResult.Output));
  Assert.AreEqual('Fehler', Trim(mResult.Error));
  Assert.AreEqual(Int64(3), Int64(mResult.ExitCode));
  Assert.IsFalse(mProcess.Alive);
end;

procedure TAtlasConsoleProcessTests.SendsInputUntilClosed;
var
  mProcess: IAtlasConsoleProcess;
  mStart: TAtlasConsoleStart;
  mError: Cardinal;
begin
  mProcess := NewProcess;
  mStart := Default(TAtlasConsoleStart);
  mStart.Exe := SystemExe('sort.exe');
  Assert.IsTrue(mProcess.Start(mStart, mError));
  Assert.IsTrue(mProcess.Send('Zwei'));
  Assert.IsTrue(mProcess.Send('Eins'));
  mProcess.CloseInput;
  Assert.IsFalse(mProcess.Send('Drei'), 'Eingabe geschlossen');
  Assert.AreEqual('Eins'#13#10'Zwei', Trim(WaitForEnd(mProcess).Output));
end;

procedure TAtlasConsoleProcessTests.PassesEnvironment;
var
  mProcess: IAtlasConsoleProcess;
  mStart: TAtlasConsoleStart;
  mError: Cardinal;
begin
  mProcess := NewProcess;
  mStart := Shell('/c echo %ATLAS_PROBE%');
  mStart.Environment := 'ATLAS_PROBE=42';
  Assert.IsTrue(mProcess.Start(mStart, mError));
  Assert.AreEqual('42', Trim(WaitForEnd(mProcess).Output));
end;

procedure TAtlasConsoleProcessTests.SuspendedStartWaitsForResume;
var
  mProcess: IAtlasConsoleProcess;
  mStart: TAtlasConsoleStart;
  mError, mCode: Cardinal;
begin
  mProcess := NewProcess;
  mStart := Shell('/c echo Hallo');
  mStart.Suspended := True;
  Assert.IsTrue(mProcess.Start(mStart, mError));
  Sleep(cSuspendedMs);
  Assert.IsTrue(mProcess.Alive);
  Assert.IsFalse(mProcess.Ended(mCode));
  Assert.AreEqual(Integer(0), Integer(Length(mProcess.TakeChunks)));
  Assert.IsTrue(mProcess.ResumeMain);
  Assert.IsFalse(mProcess.ResumeMain, 'nur einmal');
  Assert.AreEqual('Hallo', Trim(WaitForEnd(mProcess).Output));
end;

procedure TAtlasConsoleProcessTests.ReleaseResumesSuspendedProgram;
var
  mProcess: IAtlasConsoleProcess;
  mStart: TAtlasConsoleStart;
  mError: Cardinal;
  mHandle: THandle;
  mWait: DWORD;
begin
  mProcess := NewProcess;
  mStart := Shell('/c exit 0');
  mStart.Suspended := True;
  Assert.IsTrue(mProcess.Start(mStart, mError));
  mHandle := OpenProcess(SYNCHRONIZE or PROCESS_TERMINATE, False, mProcess.Pid);
  Assert.IsTrue(mHandle <> 0);
  try
    mProcess := nil;
    mWait := WaitForSingleObject(mHandle, cEndTimeoutMs);
    if mWait <> WAIT_OBJECT_0 then
    begin
      // Angehalten zurückgelassen: nicht über den Test hinaus stehen lassen.
      TerminateProcess(mHandle, 1);
    end;
    Assert.AreEqual(Int64(WAIT_OBJECT_0), Int64(mWait), 'Programm bleibt angehalten');
  finally
    CloseHandle(mHandle);
  end;
end;

procedure TAtlasConsoleProcessTests.TerminateEndsTheProgram;
var
  mProcess: IAtlasConsoleProcess;
  mStart: TAtlasConsoleStart;
  mError: Cardinal;
begin
  mProcess := NewProcess;
  Assert.IsFalse(mProcess.Terminate, 'noch nicht gestartet');
  mStart := Default(TAtlasConsoleStart);
  mStart.Exe := SystemExe('sort.exe');
  Assert.IsTrue(mProcess.Start(mStart, mError));
  Assert.IsTrue(mProcess.Terminate);
  Assert.AreEqual(Int64(1), Int64(WaitForEnd(mProcess).ExitCode));
end;

procedure TAtlasConsoleProcessTests.MissingExeReportsError;
var
  mProcess: IAtlasConsoleProcess;
  mStart: TAtlasConsoleStart;
  mError: Cardinal;
begin
  mProcess := NewProcess;
  mStart := Default(TAtlasConsoleStart);
  mStart.Exe := SystemExe('atlas-gibt-es-nicht.exe');
  Assert.IsFalse(mProcess.Start(mStart, mError));
  Assert.IsTrue(mError <> 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConsoleProcessTests);

end.
