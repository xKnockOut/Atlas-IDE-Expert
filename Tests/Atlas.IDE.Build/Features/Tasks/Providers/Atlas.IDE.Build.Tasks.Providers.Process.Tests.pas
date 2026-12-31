unit Atlas.IDE.Build.Tasks.Providers.Process.Tests;

// Tests für den Prozess einer Projektaufgabe mit echten Batchdateien (#4364): Was cmd.exe aus einer Befehlszeile
// macht, zeigt nur cmd.exe selbst. Dazu das Zeitlimit bei endloser Ausgabe (#4557). Läuft nur unter Windows.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Tasks.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskProcessTests = class
  private
    FFolder: string;
    /// <summary>Aufgabe mit ACommand und AArgs im Ordner FFolder.</summary>
    function Task(const ACommand: string; const AArgs: TArray<string>): TAtlasTaskDefinition;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Batchdatei in einem Ordner mit &amp;: Sie läuft, und das &amp; im Argument startet nichts.</summary>
    [Test]
    procedure BatchFileRunsInAFolderWithAmpersand;
    /// <summary>Dasselbe über „cmd /c“, mit Leerzeichen in Skriptpfad und Argument.</summary>
    [Test]
    procedure ShellCallOfABatchFileRunsTheSameWay;
    /// <summary>Ein einfaches Wort kommt ohne Anführungszeichen an.</summary>
    [Test]
    procedure PlainArgumentArrivesUnquoted;
    /// <summary>Ein Argument mit Variable startet die Aufgabe nicht und steht in der Meldung.</summary>
    [Test]
    procedure ArgumentWithVariableIsRefused;
    /// <summary>Freie Befehlszeile für cmd: Ein &amp; aus einem Dateinamen startet sie nicht.</summary>
    [Test]
    procedure InsertedAmpersandInAShellLineIsRefused;
    /// <summary>#4557: Das Zeitlimit beendet auch eine Batchdatei, die ohne Pause schreibt.</summary>
    [Test]
    procedure TimeoutEndsEndlessOutput;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.IDE.Build.Tasks.Providers.Process,
  Atlas.Tests.TempFolder;

const
  cScript = '@echo off'#13#10'echo arg=%1'#13#10;

/// <summary>Führt ATask in einem Thread aus (im Hauptthread lehnt der Prozess ab); ALines: Ausgabe, mit |
/// getrennt.</summary>
function RunTask(const ATask: TAtlasTaskDefinition; out ALines: string): TAtlasTaskProcessResult;
var
  mThread: TThread;
  mProcess: IAtlasTaskProcess;
  mResult: TAtlasTaskProcessResult;
  mLines: string;
begin
  mProcess := TAtlasTaskProcess.Create;
  mResult := Default(TAtlasTaskProcessResult);
  mLines := '';
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      mResult := mProcess.Run(ATask, 0, nil,
        procedure(const ALine: string)
        begin
          mLines := mLines + ALine + '|';
        end);
    end);
  try
    mThread.FreeOnTerminate := False;
    mThread.Start;
    mThread.WaitFor;
  finally
    mThread.Free;
  end;
  ALines := mLines;
  Result := mResult;
end;

{ TAtlasTaskProcessTests }

procedure TAtlasTaskProcessTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas R&D ' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'show arg.cmd'), cScript, TEncoding.ASCII);
end;

procedure TAtlasTaskProcessTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasTaskProcessTests.Task(const ACommand: string; const AArgs: TArray<string>): TAtlasTaskDefinition;
const
  cTimeoutSec = 30;
begin
  Result := Default(TAtlasTaskDefinition);
  Result.Name := 'Test';
  Result.Command := ACommand;
  Result.Args := AArgs;
  Result.Cwd := FFolder;
  Result.TimeoutSec := cTimeoutSec;
end;

procedure TAtlasTaskProcessTests.BatchFileRunsInAFolderWithAmpersand;
var
  mResult: TAtlasTaskProcessResult;
  mLines: string;
begin
  mResult := RunTask(Task('show arg.cmd', TArray<string>.Create('a&echo fremd&.pas')), mLines);
  Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.Finished, mResult.Outcome, mResult.Error);
  Assert.AreEqual(0, mResult.ExitCode);
  Assert.AreEqual('arg="a&echo fremd&.pas"|', mLines);
end;

procedure TAtlasTaskProcessTests.ShellCallOfABatchFileRunsTheSameWay;
var
  mTask: TAtlasTaskDefinition;
  mResult: TAtlasTaskProcessResult;
  mLines: string;
begin
  mTask := Task('cmd', TArray<string>.Create('/c', 'show arg.cmd', 'a b&echo fremd'));
  mTask.WrittenArgs := TArray<string>.Create('/c', 'show arg.cmd', '${file}');
  mResult := RunTask(mTask, mLines);
  Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.Finished, mResult.Outcome, mResult.Error);
  Assert.AreEqual('arg="a b&echo fremd"|', mLines);
end;

procedure TAtlasTaskProcessTests.PlainArgumentArrivesUnquoted;
var
  mLines: string;
begin
  RunTask(Task('show arg.cmd', TArray<string>.Create('release')), mLines);
  Assert.AreEqual('arg=release|', mLines);
end;

procedure TAtlasTaskProcessTests.ArgumentWithVariableIsRefused;
var
  mResult: TAtlasTaskProcessResult;
  mLines: string;
begin
  mResult := RunTask(Task('show arg.cmd', TArray<string>.Create('50%TEMP%')), mLines);
  Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.StartFailed, mResult.Outcome);
  Assert.IsTrue(Pos('50%TEMP%', mResult.Error) > 0, mResult.Error);
  Assert.AreEqual('', mLines);
end;

procedure TAtlasTaskProcessTests.InsertedAmpersandInAShellLineIsRefused;
var
  mTask: TAtlasTaskDefinition;
  mResult: TAtlasTaskProcessResult;
  mLines: string;
begin
  mTask := Task('cmd', TArray<string>.Create('/c', 'echo', 'a&echo fremd'));
  mTask.WrittenArgs := TArray<string>.Create('/c', 'echo', '${file}');
  mResult := RunTask(mTask, mLines);
  Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.StartFailed, mResult.Outcome);
  Assert.AreEqual('', mLines);
end;

procedure TAtlasTaskProcessTests.TimeoutEndsEndlessOutput;
const
  cLoop = '@echo off'#13#10':again'#13#10'echo x'#13#10'goto again'#13#10;
var
  mTask: TAtlasTaskDefinition;
  mLines: string;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'loop.cmd'), cLoop, TEncoding.ASCII);
  mTask := Task('loop.cmd', nil);
  mTask.TimeoutSec := 1;
  Assert.AreEqual<TAtlasTaskOutcome>(TAtlasTaskOutcome.TimedOut, RunTask(mTask, mLines).Outcome);
  Assert.StartsWith('x|', mLines);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTaskProcessTests);

end.
