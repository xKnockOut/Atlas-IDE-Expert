unit Atlas.Windows.Process.Adapters.Runner.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Windows.Process.Adapters.Runner;

type
  [TestFixture]
  TProcessRunnerTests = class
  public
    [Test]
    procedure ReadsOutputLinesAndExitCode;
    /// <summary>Cancel beendet einen laufenden Prozess sofort.</summary>
    [Test]
    procedure CancelEndsRunningProcess;
    /// <summary>WholeTree: Cancel beendet auch, was der Prozess gestartet hat; sonst hielte es die Pipe offen und liefe
    /// weiter.</summary>
    [Test]
    procedure CancelEndsWholeTree;
    /// <summary>WholeTree: Der Lauf endet mit dem Prozess, auch wenn ein Kind die Ausgabe offen hält; der Exit-Code ist
    /// der des Prozesses.</summary>
    [Test]
    procedure WholeTreeEndsWithProcess;
    /// <summary>WholeTree: Was der Prozess geschrieben hat, kommt vollständig an, auch wenn ein Kind zurückbleibt.
    /// </summary>
    [Test]
    procedure WholeTreeKeepsAllOutput;
    /// <summary>WholeTree: Eine Ausnahme aus AOnLine beendet den Lauf sofort, ohne auf den Prozess zu warten.</summary>
    [Test]
    procedure ExceptionInLineEventEndsRun;
    /// <summary>LowPriority startet den Prozess mit der Priorität „niedriger als normal“.</summary>
    [Test]
    procedure LowPriorityRunsBelowNormal;
    /// <summary>Utf8Output liest UTF-8, sonst gilt der ANSI-Zeichensatz des Systems.</summary>
    [Test]
    procedure ReadsUtf8WhenAsked;
    /// <summary>ConsoleOutput (#4321) liest UTF-8 und sonst die OEM-Codepage.</summary>
    [Test]
    procedure ReadsConsoleCodePageWhenAsked;
    [Test]
    procedure RunAfterCancelRaises;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Process.Contract;

{ TProcessRunnerTests }

procedure TProcessRunnerTests.ReadsOutputLinesAndExitCode;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mLines: TList<string>;
  mCode: Integer;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := GetEnvironmentVariable('ComSpec');
  mRequest.Arguments := ['/c', 'echo eins&echo zwei&exit 3'];
  mLines := TList<string>.Create;
  try
    mCode := mRunner.Run(mRequest,
      procedure(const ALine: string)
      begin
        mLines.Add(ALine);
      end);
    Assert.AreEqual(3, mCode);
    Assert.AreEqual(2, Integer(mLines.Count));
    Assert.AreEqual('eins', mLines[0]);
    Assert.AreEqual('zwei', mLines[1]);
  finally
    mLines.Free;
  end;
end;

/// <summary>Führt ARequest aus und bricht nach 300 ms aus einem anderen Thread ab; Run muss gleich danach
/// EProcessCancelled melden.</summary>
procedure CheckCancelEnds(const ARequest: TProcessRequest);
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mCanceller: TThread;
  mWatch: TStopwatch;
begin
  mRunner := TProcessRunner.Create;
  mRequest := ARequest;
  mCanceller := TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep(300);
      mRunner.Cancel;
    end);
  mCanceller.FreeOnTerminate := False;
  try
    mWatch := TStopwatch.StartNew;
    mCanceller.Start;
    Assert.WillRaise(
      procedure
      begin
        mRunner.Run(mRequest, nil);
      end, EProcessCancelled);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 5000, IntToStr(mWatch.ElapsedMilliseconds));
  finally
    mCanceller.WaitFor;
    mCanceller.Free;
  end;
end;

procedure TProcessRunnerTests.CancelEndsRunningProcess;
var
  mRequest: TProcessRequest;
begin
  mRequest := Default(TProcessRequest);
  // Direkt starten, nicht über cmd /c: Sonst erbte ping das Schreibende der Pipe, und ReadFile
  // bliebe bis zum Ende von ping blockiert.
  mRequest.Executable := TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\PING.EXE');
  mRequest.Arguments := ['-n', '30', '127.0.0.1'];
  CheckCancelEnds(mRequest);
end;

procedure TProcessRunnerTests.CancelEndsWholeTree;
var
  mRequest: TProcessRequest;
begin
  mRequest := Default(TProcessRequest);
  mRequest.Executable := GetEnvironmentVariable('ComSpec');
  mRequest.Arguments := ['/c', 'ping -n 30 127.0.0.1'];
  mRequest.WholeTree := True;
  CheckCancelEnds(mRequest);
end;

/// <summary>Lauf von AScript über cmd /c mit WholeTree; jede Zeile geht an AOnLine. Er muss enden, lange bevor ein
/// zurückgelassenes ping (rund 30 s) es tut.</summary>
function RunTree(const AScript: string; const AOnLine: TProcessLineEvent): Integer;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mWatch: TStopwatch;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := GetEnvironmentVariable('ComSpec');
  mRequest.Arguments := ['/c', AScript];
  mRequest.WholeTree := True;
  mWatch := TStopwatch.StartNew;
  Result := mRunner.Run(mRequest, AOnLine);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 15000, IntToStr(mWatch.ElapsedMilliseconds));
end;

procedure TProcessRunnerTests.WholeTreeEndsWithProcess;
var
  mDone: Boolean;
begin
  mDone := False;
  // start /b: ping erbt die Ausgabe, und cmd wartet nicht darauf.
  Assert.AreEqual(3, RunTree('start /b ping -n 30 127.0.0.1&echo fertig&exit 3',
    procedure(const ALine: string)
    begin
      mDone := mDone or ALine.Contains('fertig');
    end));
  Assert.IsTrue(mDone, 'Die Zeile des Prozesses fehlt');
end;

procedure TProcessRunnerTests.WholeTreeKeepsAllOutput;
const
  cLines = 5000;
var
  mCount: Integer;
begin
  mCount := 0;
  // ping schreibt nach nul und hält die Pipe über stderr offen.
  Assert.AreEqual(5, RunTree('start /b ping -n 30 127.0.0.1 >nul&(for /l %i in (1,1,' + IntToStr(cLines) +
    ') do @echo zeile)&exit 5',
    procedure(const ALine: string)
    begin
      if ALine = 'zeile' then
      begin
        Inc(mCount);
      end;
    end));
  Assert.AreEqual(cLines, mCount);
end;

procedure TProcessRunnerTests.ExceptionInLineEventEndsRun;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  Assert.WillRaise(
    procedure
    begin
      RunTree('echo los&ping -n 30 127.0.0.1',
        procedure(const ALine: string)
        begin
          raise EInvalidOpException.Create('Zeile nicht angenommen');
        end);
    end, EInvalidOpException);
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 15000, IntToStr(mWatch.ElapsedMilliseconds));
end;

procedure TProcessRunnerTests.LowPriorityRunsBelowNormal;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mText: string;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := TPath.Combine(GetEnvironmentVariable('SystemRoot'),
    'System32\WindowsPowerShell\v1.0\powershell.exe');
  mRequest.Arguments := ['-NoProfile', '-Command', '[Diagnostics.Process]::GetCurrentProcess().PriorityClass'];
  mRequest.LowPriority := True;
  mText := '';
  mRunner.Run(mRequest,
    procedure(const ALine: string)
    begin
      mText := mText + ALine;
    end);
  Assert.AreEqual('BelowNormal', Trim(mText));
end;

procedure TProcessRunnerTests.ReadsUtf8WhenAsked;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mFile, mText: string;
begin
  mFile := TPath.GetTempFileName;
  try
    TFile.WriteAllBytes(mFile, TEncoding.UTF8.GetBytes('gr' + #$00FC + 'n'#13#10));
    mRunner := TProcessRunner.Create;
    mRequest := Default(TProcessRequest);
    mRequest.Executable := GetEnvironmentVariable('ComSpec');
    mRequest.Arguments := ['/c', 'type', mFile];
    mRequest.Utf8Output := True;
    mText := '';
    mRunner.Run(mRequest,
      procedure(const ALine: string)
      begin
        mText := mText + ALine;
      end);
    Assert.AreEqual('gr' + #$00FC + 'n', mText);
  finally
    TFile.Delete(mFile);
  end;
end;

procedure TProcessRunnerTests.ReadsConsoleCodePageWhenAsked;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
  mConsole: TEncoding;
  mFile, mText: string;
begin
  mFile := TPath.GetTempFileName;
  mConsole := TEncoding.GetEncoding(Integer(GetOEMCP));
  try
    // Erst in der Codepage der Konsole, dann in UTF-8.
    TFile.WriteAllBytes(mFile, mConsole.GetBytes('gr' + #$00FC + 'n'#13#10) +
      TEncoding.UTF8.GetBytes('gr' + #$00FC + 'n'#13#10));
    mRunner := TProcessRunner.Create;
    mRequest := Default(TProcessRequest);
    mRequest.Executable := GetEnvironmentVariable('ComSpec');
    mRequest.Arguments := ['/c', 'type', mFile];
    mRequest.ConsoleOutput := True;
    mText := '';
    mRunner.Run(mRequest,
      procedure(const ALine: string)
      begin
        mText := mText + ALine + '|';
      end);
    Assert.AreEqual('gr' + #$00FC + 'n|gr' + #$00FC + 'n|', mText);
  finally
    mConsole.Free;
    TFile.Delete(mFile);
  end;
end;

procedure TProcessRunnerTests.RunAfterCancelRaises;
var
  mRunner: IProcessRunner;
  mRequest: TProcessRequest;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TProcessRequest);
  mRequest.Executable := GetEnvironmentVariable('ComSpec');
  mRequest.Arguments := ['/c', 'exit 0'];
  mRunner.Cancel;
  Assert.WillRaise(
    procedure
    begin
      mRunner.Run(mRequest, nil);
    end, EProcessCancelled);
end;

initialization
  TDUnitX.RegisterTestFixture(TProcessRunnerTests);

end.
