unit Shell.Composition.Platform.Tests;

// Tests für die plattformabhängigen Adapter der Shell (#1109): der Prozessläufer für git und svn
// (unter Windows TAtlasVcsProcessRunner, unter Linux Adapters.VersionControl.LinuxRunner):
// Hauptthread abgelehnt, fehlendes Programm, Zeitlimit, stdout gelesen. HTTP über 127.0.0.1 (#2429) mit den Sockets der
// Plattform (Atlas.Windows.Http.Adapters.Listener bzw. Atlas.Linux.Http.Adapters.Listener).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TShellPlatformAdaptersTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure VcsRunnerRefusesMainThreadAndHonoursTimeout;
    /// <summary>Eine große Eingabe kommt vollständig beim Prozess an, während er schon ausgibt; ohne Eingabe bleibt sie
    /// leer.</summary>
    [Test]
    procedure VcsRunnerPassesInput;
{$IFDEF LINUX}
    /// <summary>Ein normal beendeter Lauf liefert seinen Exit-Code, auch 1 bis 127 (#4033).</summary>
    [Test]
    procedure VcsRunnerReturnsExitCode;
    /// <summary>Zeitablauf und Abbruch beenden den Prozess per SIGKILL: Exit-Code 128 + 9, nicht 0
    /// (#4033).</summary>
    [Test]
    procedure VcsRunnerStoppedRunGivesSignalCode;
    /// <summary>Mehr Ausgabe als erlaubt beendet den Prozess gleich und ist vom Fehler von git unterscheidbar.
    /// </summary>
    [Test]
    procedure VcsRunnerStopsAtOutputLimit;
    /// <summary>Große Ausgabe kommt so schnell an, wie der Prozess sie schreibt, statt eine Pipe je Wartezeit.
    /// </summary>
    [Test]
    procedure VcsRunnerReadsLargeOutputQuickly;
    /// <summary>Der Prozess erbt nur stdin, stdout und stderr, auch mit einer Eingabe aus einer Datei (#4330).</summary>
    [Test]
    procedure VcsRunnerInheritsOnlyStandardStreams;
{$ENDIF}
    /// <summary>Freier Port, Anfrage über einen echten Socket, Antwort zurück.</summary>
    [Test]
    procedure HttpLoopbackRoundTrip;
    /// <summary>Belegter Port: EHttpListenError.</summary>
    [Test]
    procedure HttpLoopbackPortInUse;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Common.Http.Contract,
  Atlas.Common.Http.Messages,
  Atlas.Common.Http.Server,
  Shell.Composition.Platform,
  Atlas.Tests.TempFolder;

type
  /// <summary>Programm und Argumente für einen kurzen und einen langen Lauf mit Ausgabe auf stdout.</summary>
  TProbe = record
    Executable: string;
    Quick: TArray<string>;
    Slow: TArray<string>;
  end;

function Probe: TProbe;
begin
{$IFDEF MSWINDOWS}
  Result.Executable := TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\PING.EXE');
  Result.Quick := TArray<string>.Create('-n', '1', '127.0.0.1');
  Result.Slow := TArray<string>.Create('-n', '30', '127.0.0.1');
{$ELSE}
  Result.Executable := '/bin/sh';
  Result.Quick := TArray<string>.Create('-c', 'echo atlas');
  Result.Slow := TArray<string>.Create('-c', 'sleep 30');
{$ENDIF}
end;

{ TShellPlatformAdaptersTests }

procedure TShellPlatformAdaptersTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasPlatform-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TShellPlatformAdaptersTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TShellPlatformAdaptersTests.VcsRunnerRefusesMainThreadAndHonoursTimeout;
var
  mRunner: IAtlasVcsRunner;
  mCommand: TProbe;
  mAnswer: TAtlasVcsRunResult;
  mStarted: UInt64;
begin
  mCommand := Probe;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(False, nil);
  mAnswer := mRunner.Run(mCommand.Executable, mCommand.Quick, '', 5000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.MainThread, mAnswer.Outcome, 'Hauptthread abgelehnt');
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mAnswer := mRunner.Run(TPath.Combine(FFolder, 'gibt-es-nicht.exe'), nil, '', 5000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.ToolMissing, mAnswer.Outcome, 'fehlendes Programm');
  mStarted := TThread.GetTickCount64;
  mAnswer := mRunner.Run(mCommand.Executable, mCommand.Slow, '', 300);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.TimedOut, mAnswer.Outcome, 'Zeitlimit');
  Assert.IsTrue(TThread.GetTickCount64 - mStarted < 5000, 'Prozess beendet, nicht abgewartet');
  mAnswer := mRunner.Run(mCommand.Executable, mCommand.Quick, FFolder, 10000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mAnswer.Outcome, 'gelaufen');
  Assert.AreEqual(0, mAnswer.ExitCode);
  Assert.IsTrue(Length(mAnswer.Output) > 0, 'stdout gelesen');
end;

/// <summary>Programm, das seine Eingabe Zeile für Zeile ausgibt.</summary>
function Echo: TProbe;
begin
  Result := Default(TProbe);
{$IFDEF MSWINDOWS}
  Result.Executable := TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\findstr.exe');
  Result.Quick := TArray<string>.Create('^');
{$ELSE}
  Result.Executable := '/bin/cat';
{$ENDIF}
end;

procedure TShellPlatformAdaptersTests.VcsRunnerPassesInput;
const
  /// <summary>Mehrere Megabyte: Eine Pipe fasst 64 KB und liefe voll, solange niemand die Ausgabe liest.</summary>
  cLines = 200000;
var
  mRunner: IAtlasVcsInputRunner;
  mCommand: TProbe;
  mLines: TArray<string>;
  mIndex: Integer;
  mAnswer: TAtlasVcsRunResult;
begin
  mCommand := Echo;
  mLines := nil;
  SetLength(mLines, cLines);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := 'HEAD:Quelle/Datei' + mIndex.ToString + '.pas';
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil) as IAtlasVcsInputRunner;
  mAnswer := mRunner.RunWithInput(mCommand.Executable, mCommand.Quick,
    TEncoding.UTF8.GetBytes(string.Join(#13#10, mLines) + #13#10), FFolder, 60000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mAnswer.Outcome);
  Assert.AreEqual(string.Join(#13#10, mLines), TEncoding.UTF8.GetString(mAnswer.Output).TrimRight);
  mAnswer := mRunner.RunWithInput(mCommand.Executable, mCommand.Quick, nil, FFolder, 10000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mAnswer.Outcome);
  Assert.AreEqual(0, Integer(Length(mAnswer.Output)));
end;

{$IFDEF LINUX}
procedure TShellPlatformAdaptersTests.VcsRunnerReturnsExitCode;
var
  mAnswer: TAtlasVcsRunResult;
begin
  mAnswer := TShellPlatformAdapters.CreateVcsRunner(True, nil).Run('/bin/sh', ['-c', 'exit 3'], '', 10000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mAnswer.Outcome);
  Assert.AreEqual(3, mAnswer.ExitCode);
end;

/// <summary>Der Läufer beendet den Prozess mit SIGKILL (9).</summary>
procedure AssertSignalCode(const AAnswer: TAtlasVcsRunResult; AOutcome: TAtlasVcsOutcome);
begin
  Assert.AreEqual<TAtlasVcsOutcome>(AOutcome, AAnswer.Outcome);
  Assert.AreEqual(128 + 9, AAnswer.ExitCode);
end;

procedure TShellPlatformAdaptersTests.VcsRunnerStoppedRunGivesSignalCode;
var
  mStarted: UInt64;
  mRunner: IAtlasVcsRunner;
begin
  // Direkt, nicht über sh: Ein Enkel hielte die Pipe offen.
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  AssertSignalCode(mRunner.Run('/bin/sleep', ['30'], '', 300), TAtlasVcsOutcome.TimedOut);
  mStarted := TThread.GetTickCount64;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True,
    function: Boolean
    begin
      Result := TThread.GetTickCount64 - mStarted > 200;
    end);
  AssertSignalCode(mRunner.Run('/bin/sleep', ['30'], '', 30000), TAtlasVcsOutcome.Cancelled);
end;

procedure TShellPlatformAdaptersTests.VcsRunnerStopsAtOutputLimit;
var
  mAnswer: TAtlasVcsRunResult;
begin
  // Ohne Ende: Nur die Grenze der Ausgabe beendet den Prozess.
  mAnswer := TShellPlatformAdapters.CreateVcsRunner(True, nil).Run('/usr/bin/yes', nil, '', 60000);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed, mAnswer.Outcome);
  Assert.IsTrue(mAnswer.OutputTooLarge);
  Assert.AreEqual(0, Integer(Length(mAnswer.Output)));
end;

procedure TShellPlatformAdaptersTests.VcsRunnerReadsLargeOutputQuickly;
const
  /// <summary>Mit 64 KB je 10 ms wären es über 9 s.</summary>
  cLimitMs = 6000;
var
  mAnswer: TAtlasVcsRunResult;
begin
  mAnswer := TShellPlatformAdapters.CreateVcsRunner(True, nil).Run('/bin/sh',
    ['-c', 'yes atlas | head -c 60000000'], '', cLimitMs);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok, mAnswer.Outcome);
  Assert.AreEqual(60000000, Integer(Length(mAnswer.Output)));
end;

procedure TShellPlatformAdaptersTests.VcsRunnerInheritsOnlyStandardStreams;
const
  // ls läuft als eigener Prozess: Sein Deskriptor für den Ordner steht nicht in der Liste der Shell.
  cListDescriptors = 'ls /proc/$$/fd; exit 0';
var
  mRunner: IAtlasVcsRunner;
  mAnswer: TAtlasVcsRunResult;
begin
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mAnswer := mRunner.Run('/bin/sh', ['-c', cListDescriptors], '', 10000);
  Assert.AreEqual('0'#10'1'#10'2'#10, TEncoding.UTF8.GetString(mAnswer.Output));
  mAnswer := (mRunner as IAtlasVcsInputRunner).RunWithInput('/bin/sh', ['-c', cListDescriptors + '; cat'],
    TEncoding.UTF8.GetBytes('x'), '', 10000);
  Assert.AreEqual('0'#10'1'#10'2'#10, TEncoding.UTF8.GetString(mAnswer.Output));
end;
{$ENDIF}

function Hello(const ARequest: THttpRequest): THttpResponse;
begin
  Result := THttpResponse.Text(200, 'text/plain', 'Hallo ' + ARequest.QueryValue('name'));
end;

/// <summary>Alles, was über AConnection kommt, bis die Gegenseite schließt.</summary>
function ReadAll(const AConnection: IHttpConnection): string;
var
  mData, mAll: TBytes;
begin
  mAll := nil;
  while AConnection.Receive(mData, 5000) do
  begin
    mAll := mAll + mData;
  end;
  Result := TEncoding.UTF8.GetString(mAll);
end;

procedure TShellPlatformAdaptersTests.HttpLoopbackRoundTrip;
var
  mServer: THttpServer;
  mClient: IHttpConnection;
  mAnswer: string;
begin
  mServer := THttpServer.Create(TShellPlatformAdapters.HttpListeners()(0), Hello, nil);
  try
    Assert.IsTrue(mServer.Port > 0, 'freier Port');
    mClient := THttpLoopback.Connect(mServer.Port);
    mClient.Send(TEncoding.ASCII.GetBytes('GET /?name=%C3%84 HTTP/1.1'#13#10'Host: 127.0.0.1:' + IntToStr(mServer.Port) +
      #13#10#13#10));
    mAnswer := ReadAll(mClient);
    mClient := nil;
  finally
    mServer.Free;
  end;
  Assert.IsTrue(mAnswer.StartsWith('HTTP/1.1 200 OK'#13#10), mAnswer);
  Assert.IsTrue(mAnswer.EndsWith(#13#10#13#10'Hallo Ä'), mAnswer);
end;

procedure TShellPlatformAdaptersTests.HttpLoopbackPortInUse;
var
  mFirst: IHttpListener;
  mPort: Integer;
begin
  mFirst := THttpLoopback.Open(0);
  mPort := mFirst.Port;
  Assert.WillRaise(
    procedure
    begin
      THttpLoopback.Open(mPort);
    end, EHttpListenError);
  mFirst := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellPlatformAdaptersTests);

end.
