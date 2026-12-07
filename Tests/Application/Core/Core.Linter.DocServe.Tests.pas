unit Core.Linter.DocServe.Tests;

// Tests von --doc-serve (#2429): Port aus --doc-port, Seiten über einen echten Socket an 127.0.0.1, neue Doku nach dem
// Speichern, Aufruffehler mit Exit-Code 3.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterDocServeTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>--doc-port: leer oder 0 = frei gewählt, sonst 1 bis 65535; sonst nicht lesbar.</summary>
    [Test]
    procedure ParsesPort;
    /// <summary>Übersicht und Unit-Seite über HTTP; nach dem Speichern zeigt die Seite die neue Routine.</summary>
    [Test]
    procedure ServesPagesAndFollowsChanges;
    /// <summary>Kaputter Port: Exit-Code 3, ohne zu warten.</summary>
    [Test]
    procedure BadPortFails;
    /// <summary>Belegter Port: Exit-Code 3, bevor der Index geladen wird.</summary>
    [Test]
    procedure PortInUseFails;
    /// <summary>--doc-serve setzt den Befehl doc-serve.</summary>
    [Test]
    procedure CommandName;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Http.Contract,
  Atlas.Common.Documents.FileEncoding,
  Shell.Composition.Platform,
  Core.CommandLine,
  Core.Linter.DocServe,
  Core.Workspace.Listings,
  Atlas.Tests.TempFolder,
  Shell.Linter;

const
  cBefore = 'unit Garten;'#13#10'interface'#13#10'/// <summary>Gießt die Beete.</summary>'#13#10 +
    'procedure Giesse;'#13#10'implementation'#13#10'procedure Giesse;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  cAfter = 'unit Garten;'#13#10'interface'#13#10'/// <summary>Gießt die Beete.</summary>'#13#10 +
    'procedure Giesse;'#13#10'/// <summary>Jätet Unkraut.</summary>'#13#10'procedure Jaete;'#13#10 +
    'implementation'#13#10'procedure Giesse;'#13#10'begin'#13#10'end;'#13#10'procedure Jaete;'#13#10 +
    'begin'#13#10'end;'#13#10'end.'#13#10;

procedure TLinterDocServeTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasDocServe' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Garten.pas'), cBefore);
end;

procedure TLinterDocServeTests.TearDown;
begin
  TSharedUnitListings.Clear;
  // Die Kodierung des Ordners merkt sich --doc-serve prozessweit (wie jeder Befehl der Kommandozeile).
  TFileEncodingDefaults.RemoveFolder(FFolder);
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function Options(const AFolder, APort: string): TCommandLineOptions;
begin
  Result := TCommandLineOptions.Parse(['--doc-serve', AFolder, '--doc-port', APort, '--index-cache',
    TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]);
end;

/// <summary>Rumpf der Antwort auf GET APath an APort; Statuszeile vorn in AStatus.</summary>
function Fetch(APort: Integer; const APath: string; out AStatus: string): string;
var
  mConnection: IHttpConnection;
  mData, mAll: TBytes;
  mText: string;
begin
  mConnection := THttpLoopback.Connect(APort);
  mConnection.Send(TEncoding.ASCII.GetBytes('GET ' + APath + ' HTTP/1.1'#13#10'Host: 127.0.0.1:' +
    IntToStr(APort) + #13#10#13#10));
  mAll := nil;
  while mConnection.Receive(mData, 10000) do
  begin
    mAll := mAll + mData;
  end;
  mText := TEncoding.UTF8.GetString(mAll);
  AStatus := Copy(mText, 1, Pos(#13#10, mText) - 1);
  Result := Copy(mText, Pos(#13#10#13#10, mText) + 4, MaxInt);
end;

procedure TLinterDocServeTests.ParsesPort;
var
  mPort: Integer;
begin
  Assert.IsTrue(TLinterDocServe.TryParsePort('', mPort));
  Assert.AreEqual(0, mPort);
  Assert.IsTrue(TLinterDocServe.TryParsePort('8080', mPort));
  Assert.AreEqual(8080, mPort);
  Assert.IsFalse(TLinterDocServe.TryParsePort('70000', mPort));
  Assert.IsFalse(TLinterDocServe.TryParsePort('-1', mPort));
  Assert.IsFalse(TLinterDocServe.TryParsePort('acht', mPort));
end;

procedure TLinterDocServeTests.ServesPagesAndFollowsChanges;
var
  mServer: TLinterDocServer;
  mStatus, mHtml, mFile: string;
begin
  Assert.AreEqual(0, TLinterDocServe.Open(Options(FFolder, '0'), TLinterShell.Host, mServer));
  try
    Assert.IsTrue(mServer.Url.StartsWith('http://127.0.0.1:'), mServer.Url);
    mHtml := Fetch(mServer.Port, '/', mStatus);
    Assert.AreEqual('HTTP/1.1 200 OK', mStatus);
    Assert.IsTrue(mHtml.Contains('<a href="/doc/Garten">Garten</a>'), mHtml);
    mFile := TPath.Combine(FFolder, 'Garten.pas');
    TFile.WriteAllText(mFile, cAfter);
    TFile.SetLastWriteTime(mFile, Now + 1 / 24);
    mHtml := Fetch(mServer.Port, '/doc/Garten', mStatus);
    Assert.AreEqual('HTTP/1.1 200 OK', mStatus);
    Assert.IsTrue(mHtml.Contains('Jätet Unkraut.'), mHtml);
  finally
    mServer.Free;
  end;
end;

procedure TLinterDocServeTests.BadPortFails;
begin
  Assert.AreEqual(3, TLinterShell.DocServe(Options(FFolder, 'acht')));
end;

procedure TLinterDocServeTests.PortInUseFails;
var
  mBusy: IHttpListener;
begin
  mBusy := THttpLoopback.Open(0);
  Assert.AreEqual(3, TLinterShell.DocServe(Options(FFolder, IntToStr(mBusy.Port))));
  mBusy := nil;
end;

procedure TLinterDocServeTests.CommandName;
begin
  Assert.AreEqual('doc-serve', Options(FFolder, '').RunCommand);
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterDocServeTests);

end.
