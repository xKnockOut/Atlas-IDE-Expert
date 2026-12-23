unit Shell.Composition.StatusPage.Tests;

// Tests der Statusseite im Server (#1902): --status-port in der Kommandozeile, Seite über einen echten Socket an
// 127.0.0.1, Port 0 schaltet aus, belegter Port gibt genau eine klare Meldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TShellStatusPageTests = class
  public
    /// <summary>--status-port allein ist der Modus status-page; mit --mcp läuft der MCP-Server samt Seite.</summary>
    [Test]
    procedure CommandLineReadsStatusPort;
    /// <summary>--status-port: 1 bis 65535, sonst nicht lesbar.</summary>
    [Test]
    procedure ParsesPort;
    /// <summary>Ungültiger Text in --status-port: False und eine Meldung mit dem Text.</summary>
    [Test]
    procedure BadPortTextReports;
    /// <summary>Nach --status-port ändert server.statusPort nichts; die Adresse wird gemeldet.</summary>
    [Test]
    procedure CommandLinePortWinsOverSetting;
    /// <summary>Port 0 lässt die Seite aus.</summary>
    [Test]
    procedure ZeroIsOff;
    /// <summary>Seite und JSON über HTTP; danach schaltet 0 sie wieder aus.</summary>
    [Test]
    procedure ServesPageUntilSwitchedOff;
    /// <summary>Belegter Port: False und eine Meldung mit dem Port, bei erneutem Versuch keine zweite.</summary>
    [Test]
    procedure PortInUseReportsOnce;
    /// <summary>Wird der Port aus server.statusPort frei, weil sein Server endet, übernimmt ihn ein anderer.</summary>
    [Test]
    procedure FreedPortIsTakenOver;
    /// <summary>Eine geänderte Einstellung wartet nicht mehr auf den alten Port.</summary>
    [Test]
    procedure ChangedSettingStopsWaiting;
    /// <summary>Das Warten geschieht von selbst im Takt AWaitMs, auch ohne neue Einstellungen.</summary>
    [Test]
    procedure WaitingPageOpensByItself;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Http.Contract,
  Atlas.Common.Diagnostics.StatusFile,
  Atlas.Common.Monitor.StatusPage,
  Core.CommandLine,
  Shell.Composition.Platform,
  Shell.Composition.StatusPage;

/// <summary>Seite mit einem festen Server (pid 4711).</summary>
function NewPage: TShellStatusPage;
begin
  Result := TShellStatusPage.Create(TShellPlatformAdapters.HttpListeners(),
    function: TArray<TServerStatusEntry>
    var
      mEntry: TServerStatusEntry;
    begin
      mEntry := Default(TServerStatusEntry);
      mEntry.Pid := 4711;
      mEntry.Written := Now;
      mEntry.Started := Now;
      Result := [mEntry];
    end);
end;

/// <summary>Ein Port, der eben noch frei war.</summary>
function FreePort: Integer;
var
  mListener: IHttpListener;
begin
  mListener := THttpLoopback.Open(0);
  Result := mListener.Port;
end;

/// <summary>Antwort auf GET APath an APort samt Statuszeile.</summary>
function Fetch(APort: Integer; const APath: string): string;
var
  mConnection: IHttpConnection;
  mData, mAll: TBytes;
begin
  mConnection := THttpLoopback.Connect(APort);
  mConnection.Send(TEncoding.ASCII.GetBytes('GET ' + APath + ' HTTP/1.1'#13#10'Host: 127.0.0.1:' +
    IntToStr(APort) + #13#10#13#10));
  mAll := nil;
  while mConnection.Receive(mData, 10000) do
  begin
    mAll := mAll + mData;
  end;
  Result := TEncoding.UTF8.GetString(mAll);
end;

procedure TShellStatusPageTests.CommandLineReadsStatusPort;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--status-port', '8765']);
  Assert.AreEqual('8765', mOptions.StatusPortText);
  Assert.AreEqual('status-page', mOptions.RunCommand);
  Assert.AreEqual('', TCommandLineOptions.Parse(['--status-port', '8765', '--mcp']).RunCommand);
end;

procedure TShellStatusPageTests.ParsesPort;
var
  mPort: Integer;
begin
  Assert.IsTrue(TShellStatusPage.TryParsePort('8080', mPort));
  Assert.AreEqual(8080, mPort);
  Assert.IsFalse(TShellStatusPage.TryParsePort('0', mPort));
  Assert.IsFalse(TShellStatusPage.TryParsePort('70000', mPort));
  Assert.IsFalse(TShellStatusPage.TryParsePort('acht', mPort));
end;

type
  /// <summary>Sammelt die Meldungen eines Melders.</summary>
  TReports = class
  public
    Items: TArray<string>;
    /// <summary>Melder, der in Items sammelt.</summary>
    function Report: TShellStatusPageReport;
  end;

function TReports.Report: TShellStatusPageReport;
begin
  Result :=
    procedure(const AText: string)
    begin
      Items := Items + [AText];
    end;
end;

procedure TShellStatusPageTests.BadPortTextReports;
var
  mPage: TShellStatusPage;
  mReports: TReports;
begin
  mReports := TReports.Create;
  mPage := NewPage;
  try
    Assert.IsTrue(mPage.StartPinned('', mReports.Report()), 'ohne --status-port nichts zu tun');
    Assert.IsFalse(mPage.StartPinned('acht', mReports.Report()));
    Assert.AreEqual(1, Integer(Length(mReports.Items)));
    Assert.Contains(mReports.Items[0], '"acht"', mReports.Items[0]);
    Assert.AreEqual(0, mPage.Port);
  finally
    mPage.Free;
    mReports.Free;
  end;
end;

procedure TShellStatusPageTests.CommandLinePortWinsOverSetting;
var
  mPage: TShellStatusPage;
  mPort: Integer;
  mReports: TReports;
begin
  mReports := TReports.Create;
  mPage := NewPage;
  try
    mPort := FreePort;
    Assert.IsTrue(mPage.StartPinned(IntToStr(mPort), mReports.Report()));
    Assert.AreEqual(1, Integer(Length(mReports.Items)));
    Assert.Contains(mReports.Items[0], mPage.Url, mReports.Items[0]);
    mPage.ApplySetting(0, nil);
    Assert.AreEqual(mPort, mPage.Port);
  finally
    mPage.Free;
    mReports.Free;
  end;
end;

procedure TShellStatusPageTests.ZeroIsOff;
var
  mPage: TShellStatusPage;
begin
  mPage := NewPage;
  try
    Assert.IsTrue(mPage.Apply(0, nil));
    Assert.AreEqual(0, mPage.Port);
    Assert.AreEqual('', mPage.Url);
  finally
    mPage.Free;
  end;
end;

procedure TShellStatusPageTests.ServesPageUntilSwitchedOff;
var
  mPage: TShellStatusPage;
  mPort: Integer;
  mAnswer: string;
begin
  mPage := NewPage;
  try
    mPort := FreePort;
    Assert.IsTrue(mPage.Apply(mPort, nil));
    Assert.AreEqual('http://127.0.0.1:' + IntToStr(mPort) + '/', mPage.Url);
    mAnswer := Fetch(mPort, '/');
    Assert.StartsWith('HTTP/1.1 200 OK', mAnswer, mAnswer);
    Assert.Contains(mAnswer, '4711', mAnswer);
    mAnswer := Fetch(mPort, TMonitorStatusPage.cJsonPath);
    Assert.Contains(mAnswer, '"pid":4711', mAnswer);
    Assert.IsTrue(mPage.Apply(0, nil));
    Assert.AreEqual(0, mPage.Port);
  finally
    mPage.Free;
  end;
end;

procedure TShellStatusPageTests.PortInUseReportsOnce;
var
  mBusy: IHttpListener;
  mPage: TShellStatusPage;
  mReports: TReports;
begin
  mBusy := THttpLoopback.Open(0);
  mReports := TReports.Create;
  mPage := NewPage;
  try
    Assert.IsFalse(mPage.Apply(mBusy.Port, mReports.Report()));
    Assert.IsFalse(mPage.Apply(mBusy.Port, mReports.Report()));
    Assert.AreEqual(1, Integer(Length(mReports.Items)));
    Assert.Contains(mReports.Items[0], IntToStr(mBusy.Port), mReports.Items[0]);
    Assert.AreEqual(0, mPage.Port);
  finally
    mPage.Free;
    mReports.Free;
  end;
end;

procedure TShellStatusPageTests.FreedPortIsTakenOver;
var
  mFirst, mSecond: TShellStatusPage;
  mReports: TReports;
  mPort: Integer;
begin
  mReports := TReports.Create;
  mFirst := NewPage;
  mSecond := NewPage;
  try
    mPort := FreePort;
    mFirst.ApplySetting(mPort, mReports.Report());
    mSecond.ApplySetting(mPort, mReports.Report());
    mSecond.Retry;
    Assert.AreEqual(0, mSecond.Port, 'der erste Server hält den Port');
    Assert.AreEqual(1, Integer(Length(mReports.Items)), 'nur eine Meldung');
    FreeAndNil(mFirst);
    mSecond.Retry;
    Assert.AreEqual(mPort, mSecond.Port, 'frei geworden');
    Assert.StartsWith('HTTP/1.1 200 OK', Fetch(mPort, '/'));
    Assert.AreEqual(1, Integer(Length(mReports.Items)));
  finally
    mSecond.Free;
    mFirst.Free;
    mReports.Free;
  end;
end;

procedure TShellStatusPageTests.ChangedSettingStopsWaiting;
var
  mBusy: IHttpListener;
  mPage: TShellStatusPage;
begin
  mBusy := THttpLoopback.Open(0);
  mPage := NewPage;
  try
    mPage.ApplySetting(mBusy.Port, nil);
    mPage.ApplySetting(0, nil);
    mBusy := nil;
    mPage.Retry;
    Assert.AreEqual(0, mPage.Port);
  finally
    mPage.Free;
  end;
end;

procedure TShellStatusPageTests.WaitingPageOpensByItself;
var
  mBusy: IHttpListener;
  mPage: TShellStatusPage;
  mPort, mRound: Integer;
begin
  mBusy := THttpLoopback.Open(0);
  mPort := mBusy.Port;
  mPage := NewPage;
  try
    mPage.RetryMs := 20;
    mPage.ApplySetting(mPort, nil);
    Assert.AreEqual(0, mPage.Port);
    mBusy := nil;
    mRound := 0;
    while (mPage.Port = 0) and (mRound < 500) do
    begin
      Sleep(20);
      Inc(mRound);
    end;
    Assert.AreEqual(mPort, mPage.Port);
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellStatusPageTests);

end.
