unit Platform.Server.Tests;

// Tests für die Plattformdienste des Servers (#1109): Ersetzendes Umbenennen,
// kanonische Pfade und eigene Prozessnummer.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TServerPlatformTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MoveReplacingOverwritesTarget;
    [Test]
    procedure CanonicalizePathKeepsExistingFile;
    [Test]
    procedure CurrentProcessIdIsRunning;
    /// <summary>HTTP über 127.0.0.1 (#2429): freier Port, Anfrage über einen echten Socket, Antwort zurück.</summary>
    [Test]
    procedure HttpLoopbackRoundTrip;
    /// <summary>Belegter Port: EHttpListenError.</summary>
    [Test]
    procedure HttpLoopbackPortInUse;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Platform.Server,
  Atlas.Common.Http.Messages,
  Atlas.Common.Http.Server,
  Atlas.Tests.TempFolder;

{ TServerPlatformTests }

procedure TServerPlatformTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasPlatform-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TServerPlatformTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TServerPlatformTests.MoveReplacingOverwritesTarget;
var
  mSource, mTarget: string;
begin
  mSource := TPath.Combine(FFolder, 'neu.txt');
  mTarget := TPath.Combine(FFolder, 'alt.txt');
  TFile.WriteAllText(mSource, 'neu');
  TFile.WriteAllText(mTarget, 'alt');
  Assert.IsTrue(TServerPlatform.MoveReplacing(mSource, mTarget), 'ersetzt');
  Assert.IsFalse(TFile.Exists(mSource), 'Quelle weg');
  Assert.AreEqual('neu', TFile.ReadAllText(mTarget, TEncoding.UTF8));
  Assert.IsFalse(TServerPlatform.MoveReplacing(mSource, mTarget), 'fehlende Quelle');
end;

procedure TServerPlatformTests.CanonicalizePathKeepsExistingFile;
var
  mFileName, mCanonical: string;
begin
  mFileName := TPath.Combine(FFolder, 'Unit1.pas');
  TFile.WriteAllText(mFileName, 'unit Unit1;');
  mCanonical := TServerPlatform.CanonicalizePath(mFileName);
  Assert.IsTrue(TFile.Exists(mCanonical), mCanonical);
  Assert.AreEqual(mCanonical, TServerPlatform.CanonicalizePath(mCanonical), 'stabil');
  Assert.AreEqual('Unit1.pas', ExtractFileName(mCanonical));
end;

procedure TServerPlatformTests.CurrentProcessIdIsRunning;
begin
  Assert.IsTrue(TServerPlatform.CurrentProcessId > 0);
  Assert.IsTrue(TProcessInstances.Running(TServerPlatform.CurrentProcessId));
end;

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

procedure TServerPlatformTests.HttpLoopbackRoundTrip;
var
  mServer: THttpServer;
  mClient: IHttpConnection;
  mAnswer: string;
begin
  mServer := THttpServer.Create(THttpLoopback.Open(0), Hello);
  try
    Assert.IsTrue(mServer.Port > 0, 'freier Port');
    mClient := THttpLoopback.Connect(mServer.Port);
    mClient.Send(TEncoding.ASCII.GetBytes('GET /?name=%C3%84 HTTP/1.1'#13#10'Host: 127.0.0.1'#13#10#13#10));
    mAnswer := ReadAll(mClient);
    mClient := nil;
  finally
    mServer.Free;
  end;
  Assert.IsTrue(mAnswer.StartsWith('HTTP/1.1 200 OK'#13#10), mAnswer);
  Assert.IsTrue(mAnswer.EndsWith(#13#10#13#10'Hallo Ä'), mAnswer);
end;

procedure TServerPlatformTests.HttpLoopbackPortInUse;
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
  TDUnitX.RegisterTestFixture(TServerPlatformTests);

end.
