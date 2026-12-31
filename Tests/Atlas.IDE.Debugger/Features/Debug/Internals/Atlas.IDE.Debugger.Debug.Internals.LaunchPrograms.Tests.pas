unit Atlas.IDE.Debugger.Debug.Internals.LaunchPrograms.Tests;

// Programme starten, abfragen und beenden (#867): Lauf eines Programms, Umgebungsblock, Port und Hauptfenster.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasLaunchProgramsTests = class
  public
    /// <summary>Ein gestartetes Programm läuft, bis Kill es beendet.</summary>
    [Test]
    procedure StartedProgramRunsUntilKilled;
    /// <summary>Ohne EXE und ohne Prozess: 0 bzw. False.</summary>
    [Test]
    procedure ReportsFailure;
    /// <summary>Der Block enthält die geerbte Umgebung; eigene Variablen ersetzen gleichnamige.</summary>
    [Test]
    procedure EnvironmentBlockAddsAndReplaces;
    /// <summary>Ein Port nimmt nur an, solange jemand zuhört.</summary>
    [Test]
    procedure PortAcceptsOnlyWithListener;
    /// <summary>Hauptfenster heißt: sichtbar und ohne Besitzer.</summary>
    [Test]
    procedure FindsVisibleMainWindow;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Winsock2,
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Debugger.Debug.Internals.LaunchPrograms;

const
  /// <summary>Längste Wartezeit auf das Ende eines Programms.</summary>
  cEndTimeoutMs = 20000;
  cPollMs = 10;
  /// <summary>Frist eines Verbindungsversuchs.</summary>
  cConnectMs = 500;
  /// <summary>Position außerhalb der Bildschirme.</summary>
  cOffScreen = -20000;
  cWinsockVersion = $0202;

type
  /// <summary>Lauschender Socket auf einem freien Port von 127.0.0.1, bis zur Freigabe.</summary>
  TListener = class
  private
    FSocket: TSocket;
    FPort: Integer;
  public
    /// <summary>Beginnt zu lauschen.</summary>
    constructor Create;
    /// <summary>Schließt den Socket.</summary>
    destructor Destroy; override;
    /// <summary>Gewählter Port.</summary>
    property Port: Integer read FPort;
  end;

{ TListener }

constructor TListener.Create;
var
  mData: TWSAData;
  mName: TSockAddr;
  mAddress: TSockAddrIn absolute mName;
  mSize: Integer;
begin
  inherited Create;
  Assert.AreEqual(Integer(0), Integer(WSAStartup(cWinsockVersion, mData)));
  FSocket := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  mAddress := Default(TSockAddrIn);
  mAddress.sin_family := AF_INET;
  mAddress.sin_addr.S_addr := inet_addr('127.0.0.1');
  mSize := SizeOf(mName);
  Assert.AreEqual(Integer(0), Integer(bind(FSocket, mName, mSize)));
  Assert.AreEqual(Integer(0), Integer(listen(FSocket, 1)));
  Assert.AreEqual(Integer(0), Integer(getsockname(FSocket, mName, mSize)));
  FPort := ntohs(mAddress.sin_port);
end;

destructor TListener.Destroy;
begin
  closesocket(FSocket);
  WSACleanup;
  inherited Destroy;
end;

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

{ TAtlasLaunchProgramsTests }

procedure TAtlasLaunchProgramsTests.StartedProgramRunsUntilKilled;
var
  mPid: Cardinal;
  mWatch: TStopwatch;
begin
  mPid := StartPing;
  Assert.IsTrue(TAtlasLaunchPrograms.Running(mPid));
  Assert.IsTrue(TAtlasLaunchPrograms.Kill(mPid));
  mWatch := TStopwatch.StartNew;
  while TAtlasLaunchPrograms.Running(mPid) and (mWatch.ElapsedMilliseconds < cEndTimeoutMs) do
  begin
    Sleep(cPollMs);
  end;
  Assert.IsFalse(TAtlasLaunchPrograms.Running(mPid));
end;

procedure TAtlasLaunchProgramsTests.ReportsFailure;
begin
  Assert.AreEqual(Int64(0), Int64(TAtlasLaunchPrograms.Start(SystemExe('atlas-gibt-es-nicht.exe'), '', '', '')));
  Assert.IsFalse(TAtlasLaunchPrograms.Running(0));
  Assert.IsFalse(TAtlasLaunchPrograms.Kill(0));
end;

procedure TAtlasLaunchProgramsTests.EnvironmentBlockAddsAndReplaces;
var
  mBlock: string;
begin
  Assert.AreEqual('', TAtlasLaunchPrograms.EnvironmentBlock(''));
  mBlock := TAtlasLaunchPrograms.EnvironmentBlock('ATLAS_PROBE=42;systemroot=X');
  Assert.IsTrue(mBlock.EndsWith(#0#0), 'Ende des Blocks');
  Assert.IsTrue(mBlock.Contains('ATLAS_PROBE=42'#0));
  Assert.IsTrue(mBlock.Contains('systemroot=X'#0));
  Assert.IsFalse(mBlock.Contains('SystemRoot='), 'ersetzt ohne Rücksicht auf die Schreibweise');
end;

procedure TAtlasLaunchProgramsTests.PortAcceptsOnlyWithListener;
var
  mListener: TListener;
  mPort: Integer;
begin
  mListener := TListener.Create;
  try
    mPort := mListener.Port;
    Assert.IsTrue(TAtlasLaunchPrograms.PortAccepts(mPort, cConnectMs));
  finally
    mListener.Free;
  end;
  Assert.IsFalse(TAtlasLaunchPrograms.PortAccepts(mPort, cConnectMs));
end;

procedure TAtlasLaunchProgramsTests.FindsVisibleMainWindow;
var
  mWindow: HWND;
begin
  Assert.IsFalse(TAtlasLaunchPrograms.HasMainWindow(0));
  mWindow := CreateWindowEx(WS_EX_TOOLWINDOW, 'STATIC', 'Atlas', WS_POPUP or WS_VISIBLE, cOffScreen, cOffScreen, 1, 1,
    0, 0, HInstance, nil);
  Assert.IsTrue(mWindow <> 0);
  try
    Assert.IsTrue(TAtlasLaunchPrograms.HasMainWindow(GetCurrentProcessId));
  finally
    DestroyWindow(mWindow);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLaunchProgramsTests);

end.
