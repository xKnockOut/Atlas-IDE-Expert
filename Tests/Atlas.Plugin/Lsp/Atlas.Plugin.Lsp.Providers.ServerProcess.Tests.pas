unit Atlas.Plugin.Lsp.Providers.ServerProcess.Tests;

// Tests des Serverprozesses (Start, Ende, Handles).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Providers.ServerProcess;

type
  [TestFixture]
  TLspServerProcessTests = class
  public
    /// <summary>Seit #3603 wartet nach dem Freigeben ein eigener Thread auf das Ende des Servers; vor der
    /// Leckmessung beenden lassen.</summary>
    [TearDown]
    procedure TearDown;
    // Startet den echten Server neben dem Testprogramm.
    [Test]
    procedure HoverAndDefinitionAgainstServer;
    [Test]
    procedure PullsDiagnosticsAgainstServer;
    [Test]
    procedure CompilerMessagesReachPulledDiagnostics;
    /// <summary>Die Vervollständigung (#408) fragt den echten Server und liefert die Felder der Klasse.</summary>
    [Test]
    procedure CompletionAgainstServer;
    /// <summary>Scheitert der Start, bleiben keine Handles offen.</summary>
    [Test]
    procedure StartFailureLeavesNoHandles;
    /// <summary>Endet der Prozess, kennt der Client Exit-Code und Zeilen auf stderr; stderr steht in
    /// server-stderr.log.</summary>
    [Test]
    procedure EndReportsExitCodeAndStderr;
    /// <summary>Kill beendet einen laufenden Server mit dem gewünschten Exit-Code; die Clientseite erfährt es wie bei
    /// einem Absturz, und ein zweiter Aufruf trifft nichts mehr (#4013).</summary>
    [Test]
    procedure KillLooksLikeACrash;
    /// <summary>Endet der Server nach dem Ende der Eingabe nicht gleich, wartet Free nicht auf ihn: Ein Neustart
    /// des Servers hielt die IDE bis zu 2 s an. Der Wartethread beendet ihn und endet selbst.</summary>
    [Test]
    procedure StopDoesNotWaitForTheServer;
    /// <summary>Verarbeitet der Lese-Thread gerade eine Nachricht und kommt nicht zurück, wartet Free nur die
    /// Frist cStopReaderMs; der Lese-Thread läuft ohne den Serverprozess zu Ende.</summary>
    [Test]
    procedure StopDoesNotWaitForStuckReceiver;
    /// <summary>Ein Server mit CleanUpMs darf nach dem Ende der Eingabe aufräumen: Er wird nicht nach 2 s beendet, und
    /// beim Schließen der IDE läuft er ohne Aufsicht weiter.</summary>
    [Test]
    [TestCase('ImBetrieb', 'False')]
    [TestCase('BeimSchliessen', 'True')]
    procedure CleaningServerIsNotKilled(AClosing: Boolean);
  end;

/// <summary>Startet AExeName mit AArguments wie die IDE; AClient ist der Client der Verbindung und lebt so lange wie
/// der Prozess. Löst bei Fehlern EOSError aus.</summary>
function StartLspServer(const AExeName, AArguments: string; out AClient: TLspClient): TLspServerProcess;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Providers.Server,
  Atlas.IDE.Editor.Completion.TestSupport,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Crashes,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Problems.Contract,
  Atlas.Tests.Wait;

type
  /// <summary>Clientseite, deren Receive hängt, bis Release gesetzt ist (ein Empfänger, der auf den Hauptthread
  /// wartet).</summary>
  TStuckConnection = class(TInterfacedObject, IAtlasLspConnection)
  private
    FEntered: TEvent;
    FRelease: TEvent;
    FClosed: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Receive(const ABytes: TBytes; ACount: Integer);
    procedure CloseWith(const AInfo: TLspCloseInfo);
    procedure Close;
    function IsClosed: Boolean;
    /// <summary>Gesetzt, sobald der Lese-Thread in Receive steht.</summary>
    property Entered: TEvent read FEntered;
    property Release: TEvent read FRelease;
  end;

constructor TStuckConnection.Create;
begin
  inherited Create;
  FEntered := TEvent.Create(nil, True, False, '');
  FRelease := TEvent.Create(nil, True, False, '');
end;

destructor TStuckConnection.Destroy;
begin
  FEntered.Free;
  FRelease.Free;
  inherited;
end;

procedure TStuckConnection.Receive(const ABytes: TBytes; ACount: Integer);
begin
  FEntered.SetEvent;
  FRelease.WaitFor(INFINITE);
end;

procedure TStuckConnection.CloseWith(const AInfo: TLspCloseInfo);
begin
  FClosed := True;
end;

procedure TStuckConnection.Close;
begin
  FClosed := True;
end;

function TStuckConnection.IsClosed: Boolean;
begin
  Result := FClosed;
end;

/// <summary>Zahl der offenen Handles des Prozesses (eigene Deklaration, unabhängig von der Delphi-Version).</summary>
function ProcessHandleCount(AHProcess: THandle; var APdwHandleCount: DWORD): BOOL; stdcall;
  external kernel32 name 'GetProcessHandleCount';
const
  cCompilerMessagesUnitText =
    'unit ProbeCompiler;'#13#10 +
    'interface'#13#10 +
    'implementation'#13#10 +
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  Gibtsnicht.Create;'#13#10 +
    'end;'#13#10 +
    'end.';

function StartLspServer(const AExeName, AArguments: string; out AClient: TLspClient): TLspServerProcess;
var
  mClient: TLspClient;
begin
  mClient := nil;
  Result := TLspServerProcess.Create(AExeName, AArguments,
    function(const ASend: TLspSendProc): IAtlasLspConnection
    begin
      Result := TLspClientConnection.Open(ASend, mClient);
    end);
  AClient := mClient;
end;

{ TLspServerProcessTests }

procedure TLspServerProcessTests.TearDown;
begin
  TAtlasOverdueThreads.Settle(HInstance, 10000);
end;

procedure TLspServerProcessTests.HoverAndDefinitionAgainstServer;
const
  cUnitText =
    'unit Probe;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TFoo = class'#13#10 +
    '    FWert: Integer;'#13#10 +
    '    procedure Setze;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TFoo.Setze;'#13#10 +
    'begin'#13#10 +
    '  FWert := 1;'#13#10 +
    'end;'#13#10 +
    'end.';
var
  mServerExe, mFileName: string;
  mServer: TLspServerProcess;
  mClient: TLspClient;
  mSession: TLspSession;
  mLocation: TLspLocation;
begin
  mServerExe := TPath.Combine(ExtractFilePath(ParamStr(0)), 'AtlasServer.exe');
  if not FileExists(mServerExe) then
  begin
    // Server nicht neben dem Testprogramm gebaut
    Exit;
  end;
  mFileName := TPath.Combine(TPath.GetTempPath, 'AtlasPluginProbe.pas');
  mServer := StartLspServer(mServerExe, '', mClient);
  try
    mSession := TLspSession.Create(mClient, 5000);
    try
      mSession.Initialize;
      Assert.IsTrue(mServer.Running);
      Assert.AreEqual('FWert: Integer;', mSession.Hover(mFileName, cUnitText, 10, 3, 0));
      Assert.IsTrue(mSession.Definition(mFileName, cUnitText, 10, 3, mLocation));
      Assert.AreEqual(4, mLocation.Line);
      Assert.IsTrue(SameText(mFileName, mLocation.FileName), mLocation.FileName);
    finally
      mSession.Free;
    end;
  finally
    mServer.Free;
  end;
end;
procedure TLspServerProcessTests.PullsDiagnosticsAgainstServer;
const
  cUnitText =
    'unit ProbeFehler;'#13#10 +
    'interface'#13#10 +
    'implementation'#13#10 +
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  if then'#13#10 +
    'end;'#13#10 +
    'end.';
var
  mServerExe, mFileName: string;
  mServer: TLspServerProcess;
  mClient: TLspClient;
  mSession: TLspSession;
  mReport, mAgain: TLspDiagnosticReport;
begin
  mServerExe := TPath.Combine(ExtractFilePath(ParamStr(0)), 'AtlasServer.exe');
  if not FileExists(mServerExe) then
  begin
    // Server nicht neben dem Testprogramm gebaut
    Exit;
  end;
  mFileName := TPath.Combine(TPath.GetTempPath, 'AtlasPluginProbeFehler.pas');
  mServer := StartLspServer(mServerExe, '', mClient);
  try
    mSession := TLspSession.Create(mClient, 5000);
    try
      mSession.Initialize;
      mSession.Sync(mFileName, cUnitText);
      mReport := mSession.DocumentDiagnostics(mFileName, '', 10000);
      Assert.IsFalse(mReport.Unchanged);
      Assert.IsTrue(Length(mReport.Problems) > 0, 'Syntaxfehler gemeldet');
      Assert.AreEqual<TAtlasProblemSeverity>(TAtlasProblemSeverity.Error, mReport.Problems[0].Severity);
      Assert.AreEqual(5, mReport.Problems[0].StartLine);
      Assert.AreNotEqual('', mReport.ResultId);
      mAgain := mSession.DocumentDiagnostics(mFileName, mReport.ResultId, 10000);
      Assert.IsTrue(mAgain.Unchanged, 'gleiche Version: unverändert');
    finally
      mSession.Free;
    end;
  finally
    mServer.Free;
  end;
end;
{ TLspServerProcessTests }

procedure TLspServerProcessTests.CompilerMessagesReachPulledDiagnostics;
var
  mServerExe, mFileName: string;
  mServer: TLspServerProcess;
  mClient: TLspClient;
  mSession: TLspSession;
  mReport: TLspDiagnosticReport;
  mParams: TJSONObject;
  mWaited: Integer;
  mProblem: TAtlasProblem;
  mFound: Boolean;
begin
  mServerExe := TPath.Combine(ExtractFilePath(ParamStr(0)), 'AtlasServer.exe');
  if not FileExists(mServerExe) then
  begin
    // Server nicht neben dem Testprogramm gebaut
    Exit;
  end;
  mFileName := TPath.Combine(TPath.GetTempPath, 'AtlasPluginProbeCompiler.pas');
  mServer := StartLspServer(mServerExe, '', mClient);
  try
    mSession := TLspSession.Create(mClient, 5000);
    try
      mSession.Initialize;
      mSession.Sync(mFileName, cCompilerMessagesUnitText);
      mParams := TJSONObject.ParseJSONValue(Format('{"project":"","platform":"Win32","success":false,"background":true,' +
        '"messages":[{"file":"%s","line":6,"column":3,"severity":"error","code":"E2003",' +
        '"text":"Undeklarierter Bezeichner: ''Gibtsnicht''"}]}', [StringReplace(mFileName, '\', '\\', [rfReplaceAll])]))
        as TJSONObject;
      mSession.Notify('atlas/compilerMessages', mParams);
      // Der Server bittet danach um neues Holen.
      mWaited := 0;
      while (mSession.RefreshCount = 0) and (mWaited < 5000) do
      begin
        Sleep(50);
        Inc(mWaited, 50);
      end;
      Assert.AreEqual(1, mSession.RefreshCount, 'workspace/diagnostic/refresh');
      mReport := mSession.DocumentDiagnostics(mFileName, '', 10000);
      mFound := False;
      for mProblem in mReport.Problems do
      begin
        if mProblem.IsCompiler and (mProblem.Code = 'E2003') then
        begin
          mFound := True;
          Assert.AreEqual(5, mProblem.StartLine);
          Assert.AreEqual<TAtlasProblemSeverity>(TAtlasProblemSeverity.Error, mProblem.Severity);
        end;
      end;
      Assert.IsTrue(mFound, 'dcc-Meldung in den Diagnosen der geöffneten Datei');
    finally
      mSession.Free;
    end;
  finally
    mServer.Free;
  end;
end;

const
  cCompletesMembersUnitText =
    'unit Probe;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TFoo = class'#13#10 +
    '    FWert: Integer;'#13#10 +
    '    FWeite: Integer;'#13#10 +
    '    procedure Setze;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TFoo.Setze;'#13#10 +
    'begin'#13#10 +
    '  Self.FWe'#13#10 +
    'end;'#13#10 +
    'end.';

procedure TLspServerProcessTests.CompletionAgainstServer;
var
  mServerExe: string;
  mServer: TLspServerProcess;
  mClient: TLspClient;
  mSession: TLspSession;
  mProvider: TAtlasServerCompletionProvider;
  mProviderRef: IAtlasCompletionProvider;
  mSink: TCollectingSink;
  mSinkRef: IAtlasCompletionSink;
  mQuery: TAtlasContext;
begin
  mServerExe := TPath.Combine(ExtractFilePath(ParamStr(0)), 'AtlasServer.exe');
  if not FileExists(mServerExe) then
  begin
    // Server nicht neben dem Testprogramm gebaut
    Exit;
  end;
  mServer := StartLspServer(mServerExe, '', mClient);
  try
    mSession := TLspSession.Create(mClient, 5000);
    try
      mSession.Initialize;
      mProvider := TAtlasServerCompletionProvider.Create(
        function: TLspSession
        begin
          Result := mSession;
        end, 5000);
      mProviderRef := mProvider;
      mQuery := Default(TAtlasContext);
      mQuery.FileName := TPath.Combine(TPath.GetTempPath, 'AtlasCompletionProbe.pas');
      mQuery.Text := cCompletesMembersUnitText;
      mQuery.Line := 11;
      // Hinter "  Self.FWe".
      mQuery.Character := 10;
      mQuery.Prefix := 'FWe';
      mQuery.Kind := TAtlasContextKind.MemberAccess;
      mSink := TCollectingSink.Create;
      mSinkRef := mSink;
      mProviderRef.Query(mQuery, mSinkRef);
      Assert.IsTrue(mSink.WaitDone(10000), 'Keine Antwort vom Server');
      Assert.Contains(mSink.Names, 'FWeite');
      Assert.Contains(mSink.Names, 'FWert');
      // Vor dem Freigeben der Sitzung auf laufende Anfragen warten.
      mProvider.Shutdown;
      mProviderRef := nil;
    finally
      mSession.Free;
    end;
  finally
    mServer.Free;
  end;
end;

procedure TLspServerProcessTests.StartFailureLeavesNoHandles;
const
  cMissing = 'C:\nicht\vorhanden\AtlasServer.exe';
var
  mBefore, mAfter: DWORD;
  mIndex: Integer;
begin
  // Vorlauf außerhalb der Messung: einmalige Handles der RTL (Ausnahmen, Codepages) vorwegnehmen.
  Assert.WillRaise(
    procedure
    var
      mClient: TLspClient;
    begin
      StartLspServer(cMissing, '', mClient).Free;
    end, EOSError);
  mBefore := 0;
  mAfter := 0;
  Assert.IsTrue(ProcessHandleCount(GetCurrentProcess, mBefore));
  for mIndex := 1 to 10 do
  begin
    Assert.WillRaise(
      procedure
      var
        mClient: TLspClient;
      begin
        StartLspServer(cMissing, '', mClient).Free;
      end, EOSError);
  end;
  Assert.IsTrue(ProcessHandleCount(GetCurrentProcess, mAfter));
  // Je Lauf vier Pipe-Enden und die stderr-Datei; ein Leck zeigte sich als Zuwachs um mindestens zehn.
  Assert.IsTrue(Integer(mAfter) - Integer(mBefore) < 5, Format('Handles vorher %d, nachher %d', [mBefore, mAfter]));
end;

/// <summary>Ist die Verbindung von AClient geschlossen? Eigene Routine, damit die anonyme Methode nur AClient
/// einfängt.</summary>
function ClientClosed(AClient: TLspClient): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := AClient.Closed;
    end;
end;

procedure TLspServerProcessTests.EndReportsExitCodeAndStderr;
var
  mServer: IAtlasLspServer;
  mClient: TLspClient;
  mInfo: TLspCloseInfo;
  mText: string;
begin
  // Ein „Server“, der eine Zeile auf stderr schreibt und mit Code 3 endet.
  mServer := StartLspServer(GetEnvironmentVariable('ComSpec'), '/c echo Testausgabe auf stderr 1>&2 & exit 3',
    mClient);
  Assert.IsTrue(TTestWait.Reached(ClientClosed(mClient), 10000),
    'Verbindung nach dem Ende des Prozesses geschlossen');
  mInfo := mClient.CloseInfo;
  Assert.IsTrue(mInfo.ExitKnown, 'Exit-Code bekannt');
  Assert.AreEqual(Int64(3), Int64(mInfo.ExitCode));
  Assert.AreEqual(1, mInfo.ErrorLines);
  Assert.IsTrue(mInfo.RuntimeMs >= 0);
  mServer := nil;
  mText := TFile.ReadAllText(TAtlasServerExits.StderrFileName(TAtlasGuard.RotatingLog.Folder), TEncoding.UTF8);
  Assert.Contains(mText, 'Serverstart');
  Assert.Contains(mText, 'Testausgabe auf stderr');
end;

procedure TLspServerProcessTests.KillLooksLikeACrash;
const
  cExitCode = $41540001;
var
  mServer: IAtlasLspServer;
  mClient: TLspClient;
  mInfo: TLspCloseInfo;
begin
  // Ein „Server“, der ohne Kill etwa 9 s liefe. Ohne cmd.exe dazwischen: Dessen Kindprozess hielte die Ausgabe offen.
  mServer := StartLspServer(TPath.Combine(TPath.GetDirectoryName(GetEnvironmentVariable('ComSpec')), 'ping.exe'),
    '-n 10 127.0.0.1', mClient);
  Assert.IsTrue(mServer.Running);
  Assert.IsTrue(mServer.Kill(cExitCode));
  Assert.IsTrue(TTestWait.Reached(ClientClosed(mClient), 5000), 'Clientseite hat das Ende bemerkt');
  mInfo := mClient.CloseInfo;
  Assert.IsTrue(mInfo.ExitKnown, 'Exit-Code bekannt');
  Assert.AreEqual(Int64(cExitCode), Int64(mInfo.ExitCode));
  Assert.IsFalse(mServer.Running);
  Assert.IsFalse(mServer.Kill(cExitCode), 'nichts mehr zu beenden');
  mServer := nil;
end;

procedure TLspServerProcessTests.StopDoesNotWaitForTheServer;
const
  cFastMs = 1000;
var
  mServer: TLspServerProcess;
  mClient: TLspClient;
  mStarted: UInt64;
begin
  // Ein „Server“, der seine Eingabe nicht liest und etwa 4 s läuft.
  mServer := StartLspServer(GetEnvironmentVariable('ComSpec'), '/c ping -n 5 127.0.0.1 >nul', mClient);
  mStarted := GetTickCount64;
  mServer.Free;
  Assert.IsTrue(GetTickCount64 - mStarted < cFastMs, Format('Free brauchte %d ms', [GetTickCount64 - mStarted]));
  // Nach der Frist (2 s) beendet der Wartethread den Prozess und endet; Settle gibt ihn frei.
  Assert.IsTrue(TAtlasOverdueThreads.Settle(HInstance, 10000), 'Wartethread beendet');
end;

procedure TLspServerProcessTests.CleaningServerIsNotKilled(AClosing: Boolean);
const
  cCleanUpMs = 20000;
  cDoneMs = 15000;
  cFastMs = 2000;
var
  mServer: TLspServerProcess;
  mClient: TLspClient;
  mFileName: string;
  mStarted, mTook: UInt64;
  mDone: Boolean;
begin
  // Ein „Server“, der etwa 4 s nach dem Start als Letztes eine Datei schreibt.
  mFileName := TPath.Combine(TPath.GetTempPath, 'atlas-cleanup-' + TGUID.NewGuid.ToString + '.txt');
  mServer := StartLspServer(GetEnvironmentVariable('ComSpec'),
    '/c ping -n 5 127.0.0.1 >nul & echo fertig>"' + mFileName + '"', mClient);
  mServer.CleanUpMs := cCleanUpMs;
  if AClosing then
  begin
    TAtlasShutdown.Signal;
  end;
  try
    mStarted := GetTickCount64;
    mServer.Free;
    mTook := GetTickCount64 - mStarted;
  finally
    TAtlasShutdown.Reset;
  end;
  mDone := TTestWait.Reached(
    function: Boolean
    begin
      Result := TFile.Exists(mFileName);
    end, cDoneMs);
  Assert.IsTrue(TAtlasOverdueThreads.Settle(HInstance, 10000), 'Wartethread beendet');
  System.SysUtils.DeleteFile(mFileName);
  Assert.IsTrue(mTook < cFastMs, Format('Free brauchte %d ms', [mTook]));
  Assert.IsTrue(mDone, 'der Server lief zu Ende');
end;

/// <summary>Startet einen „Server“, der eine Zeile ausgibt und dann etwa 4 s läuft, mit AConnection als Clientseite.
/// </summary>
function StartEchoServer(const AConnection: IAtlasLspConnection): TLspServerProcess;
begin
  Result := TLspServerProcess.Create(GetEnvironmentVariable('ComSpec'), '/c echo x& ping -n 5 127.0.0.1 >nul',
    function(const ASend: TLspSendProc): IAtlasLspConnection
    begin
      Result := AConnection;
    end);
end;

procedure TLspServerProcessTests.StopDoesNotWaitForStuckReceiver;
const
  cSlackMs = 1500;
  cEnterMs = 5000;
var
  mConnection: TStuckConnection;
  mKeep: IAtlasLspConnection;
  mServer: TLspServerProcess;
  mStarted, mTook: UInt64;
  mEntered: TWaitResult;
begin
  mConnection := TStuckConnection.Create;
  mKeep := mConnection;
  mServer := StartEchoServer(mKeep);
  try
    // Der Lese-Thread reicht die Zeile an Receive weiter und bleibt dort.
    mEntered := mConnection.Entered.WaitFor(cEnterMs);
  finally
    mStarted := GetTickCount64;
    mServer.Free;
    mTook := GetTickCount64 - mStarted;
  end;
  try
    Assert.AreEqual<TWaitResult>(wrSignaled, mEntered, 'Receive erreicht');
    Assert.IsTrue(mTook < TLspServerProcess.cStopReaderMs + cSlackMs, Format('Free brauchte %d ms', [mTook]));
    Assert.IsTrue(TAtlasOverdueThreads.Pending(HInstance) > 0, 'der Lese-Thread läuft noch');
  finally
    mConnection.Release.SetEvent;
  end;
  Assert.IsTrue(TAtlasOverdueThreads.Settle(HInstance, 10000), 'Lese-Thread und Wartethread beendet');
  mKeep := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspServerProcessTests);

end.
