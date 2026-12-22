unit Atlas.Windows.Compiler.Adapters.ProcessRunner.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Windows.Compiler.Adapters.ProcessRunner;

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
    /// <summary>LowPriority startet den Prozess mit der Priorität „niedriger als normal“.</summary>
    [Test]
    procedure LowPriorityRunsBelowNormal;
    /// <summary>Utf8Output liest UTF-8, sonst gilt der ANSI-Zeichensatz des Systems.</summary>
    [Test]
    procedure ReadsUtf8WhenAsked;
    [Test]
    procedure RunAfterCancelRaises;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Compiler.Contract;

{ TProcessRunnerTests }

procedure TProcessRunnerTests.ReadsOutputLinesAndExitCode;
var
  mRunner: ICompilerProcess;
  mRequest: TCompilerRequest;
  mLines: TList<string>;
  mCode: Integer;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TCompilerRequest);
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
/// ECompilerCancelled melden.</summary>
procedure CheckCancelEnds(const ARequest: TCompilerRequest);
var
  mRunner: ICompilerProcess;
  mRequest: TCompilerRequest;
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
      end, ECompilerCancelled);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 5000, IntToStr(mWatch.ElapsedMilliseconds));
  finally
    mCanceller.WaitFor;
    mCanceller.Free;
  end;
end;

procedure TProcessRunnerTests.CancelEndsRunningProcess;
var
  mRequest: TCompilerRequest;
begin
  mRequest := Default(TCompilerRequest);
  // Direkt starten, nicht über cmd /c: Sonst erbte ping das Schreibende der Pipe, und ReadFile
  // bliebe bis zum Ende von ping blockiert.
  mRequest.Executable := TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\PING.EXE');
  mRequest.Arguments := ['-n', '30', '127.0.0.1'];
  CheckCancelEnds(mRequest);
end;

procedure TProcessRunnerTests.CancelEndsWholeTree;
var
  mRequest: TCompilerRequest;
begin
  mRequest := Default(TCompilerRequest);
  mRequest.Executable := GetEnvironmentVariable('ComSpec');
  mRequest.Arguments := ['/c', 'ping -n 30 127.0.0.1'];
  mRequest.WholeTree := True;
  CheckCancelEnds(mRequest);
end;

procedure TProcessRunnerTests.LowPriorityRunsBelowNormal;
var
  mRunner: ICompilerProcess;
  mRequest: TCompilerRequest;
  mText: string;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TCompilerRequest);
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
  mRunner: ICompilerProcess;
  mRequest: TCompilerRequest;
  mFile, mText: string;
begin
  mFile := TPath.GetTempFileName;
  try
    TFile.WriteAllBytes(mFile, TEncoding.UTF8.GetBytes('gr' + #$00FC + 'n'#13#10));
    mRunner := TProcessRunner.Create;
    mRequest := Default(TCompilerRequest);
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

procedure TProcessRunnerTests.RunAfterCancelRaises;
var
  mRunner: ICompilerProcess;
  mRequest: TCompilerRequest;
begin
  mRunner := TProcessRunner.Create;
  mRequest := Default(TCompilerRequest);
  mRequest.Executable := GetEnvironmentVariable('ComSpec');
  mRequest.Arguments := ['/c', 'exit 0'];
  mRunner.Cancel;
  Assert.WillRaise(
    procedure
    begin
      mRunner.Run(mRequest, nil);
    end, ECompilerCancelled);
end;

initialization
  TDUnitX.RegisterTestFixture(TProcessRunnerTests);

end.
