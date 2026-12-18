unit Atlas.Common.Monitor.StatusPage.Tests;

// Tests der Statusseite der Atlas-Server (#1902): Übersicht mit Zahl der Server und Speicher gesamt, Zeile je Server
// mit Art, Ziel, Zustand und Fortschritt, Selbstaktualisierung, Sprache nach --locale, HTML-Maskierung, JSON ohne
// Protokollpfade, veraltete Statusdateien bleiben weg, Antworten für / und /status.json.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMonitorStatusPageTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Zahl der Server, Speicher gesamt, je Server Art, Ziel, Zustand und Fortschritt.</summary>
    [Test]
    procedure HtmlShowsOverviewAndServers;
    /// <summary>Die Seite lädt sich selbst neu.</summary>
    [Test]
    procedure HtmlRefreshesItself;
    /// <summary>Englisch nach --locale en: lang="en" und englische Texte.</summary>
    [Test]
    procedure HtmlFollowsLocale;
    /// <summary>Ziele mit spitzen Klammern erscheinen maskiert.</summary>
    [Test]
    procedure HtmlEscapesTarget;
    /// <summary>Ohne Server ein Hinweis statt einer leeren Tabelle.</summary>
    [Test]
    procedure HtmlWithoutServersSaysSo;
    /// <summary>Fortschritt als „x von y“, sonst die längste laufende Anfrage, sonst leer.</summary>
    [Test]
    procedure ProgressTextNamesProgressOrRequest;
    /// <summary>JSON mit Zahl, Speicher gesamt und Servern; Protokolldatei und Wurzeln stehen nicht darin.</summary>
    [Test]
    procedure JsonHasOverviewWithoutLogFile;
    /// <summary>Dateien, die länger als eine Minute nicht geschrieben wurden, zählen nicht (Prozess beendet).</summary>
    [Test]
    procedure StaleEntriesAreLeftOut;
    /// <summary>/ liefert HTML, /status.json JSON, anderes 404.</summary>
    [Test]
    procedure HandlerServesPageAndJson;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Http.Messages,
  Atlas.Common.Http.Server,
  Atlas.Common.Diagnostics.StatusFile,
  Atlas.Common.Monitor.StatusPage;

const
  cNow: TDateTime = 46324.5;
  cMegabyte = 1024 * 1024;

/// <summary>Bereiter IDE-Server, vor 2 s geschrieben.</summary>
function IdeEntry: TServerStatusEntry;
begin
  Result := Default(TServerStatusEntry);
  Result.Pid := 100;
  Result.Kind := TServerStatusEntry.cKindLsp;
  Result.Written := IncSecond(cNow, -2);
  Result.Started := IncHour(cNow, -1);
  Result.State := TServerStatusEntry.cStateReady;
  Result.Roots := TArray<string>.Create('/home/build/App');
  Result.LogFile := '/home/build/geheim.log';
  Result.Version := '2.6.0';
  Result.MemoryBytes := 300 * cMegabyte;
end;

/// <summary>Kommandozeilenlauf check mit Fortschritt 12 von 40.</summary>
function CheckEntry: TServerStatusEntry;
begin
  Result := IdeEntry;
  Result.Pid := 200;
  Result.Kind := TServerStatusEntry.cKindCli;
  Result.Command := 'check';
  Result.Target := '/home/build/Lib';
  Result.Roots := nil;
  Result.State := TServerStatusEntry.cStateWorking;
  Result.Done := 12;
  Result.Total := 40;
  Result.MemoryBytes := 100 * cMegabyte;
end;

function Request(const APath: string): THttpRequest;
begin
  Result := Default(THttpRequest);
  Result.Method := 'GET';
  Result.Path := APath;
  Result.Host := '127.0.0.1:8080';
end;

procedure TMonitorStatusPageTests.Setup;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMonitorStatusPageTests.TearDown;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMonitorStatusPageTests.HtmlShowsOverviewAndServers;
var
  mHtml: string;
begin
  mHtml := TMonitorStatusPage.Html([IdeEntry, CheckEntry], cNow);
  Assert.Contains(mHtml, 'Server: 2', mHtml);
  Assert.Contains(mHtml, 'Speicher gesamt: 400 MB', mHtml);
  Assert.Contains(mHtml, '<td>IDE-Server</td><td>/home/build/App</td><td>ruht</td>', mHtml);
  Assert.Contains(mHtml, '<td>Kommandozeile: check</td><td>/home/build/Lib</td><td>arbeitet</td>', mHtml);
  Assert.Contains(mHtml, '<td>12 von 40</td>', mHtml);
  Assert.DoesNotContain(mHtml, 'geheim.log', mHtml);
end;

procedure TMonitorStatusPageTests.HtmlRefreshesItself;
begin
  Assert.Contains(TMonitorStatusPage.Html([IdeEntry], cNow), '<meta http-equiv="refresh" content="' +
    IntToStr(TMonitorStatusPage.cRefreshSeconds) + '">');
end;

procedure TMonitorStatusPageTests.HtmlFollowsLocale;
var
  mHtml: string;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  mHtml := TMonitorStatusPage.Html([IdeEntry], cNow);
  Assert.Contains(mHtml, '<html lang="en">', mHtml);
  Assert.Contains(mHtml, 'Total memory: 300 MB', mHtml);
  Assert.Contains(mHtml, '<td>IDE server</td>', mHtml);
end;

procedure TMonitorStatusPageTests.HtmlEscapesTarget;
var
  mEntry: TServerStatusEntry;
  mHtml: string;
begin
  mEntry := CheckEntry;
  mEntry.Target := '/tmp/<script>a&b';
  mHtml := TMonitorStatusPage.Html([mEntry], cNow);
  Assert.Contains(mHtml, '/tmp/&lt;script&gt;a&amp;b', mHtml);
  Assert.DoesNotContain(mHtml, '<script>', mHtml);
end;

procedure TMonitorStatusPageTests.HtmlWithoutServersSaysSo;
var
  mHtml: string;
begin
  mHtml := TMonitorStatusPage.Html(nil, cNow);
  Assert.Contains(mHtml, 'Keine Atlas-Server', mHtml);
  Assert.DoesNotContain(mHtml, '<table', mHtml);
end;

procedure TMonitorStatusPageTests.ProgressTextNamesProgressOrRequest;
var
  mEntry: TServerStatusEntry;
begin
  Assert.AreEqual('12 von 40', TMonitorStatusPage.ProgressText(CheckEntry));
  mEntry := IdeEntry;
  Assert.AreEqual('', TMonitorStatusPage.ProgressText(mEntry));
  mEntry.Running := 1;
  mEntry.RunningMethod := 'textDocument/hover';
  mEntry.RunningMs := 3500;
  Assert.AreEqual('textDocument/hover seit 3 s', TMonitorStatusPage.ProgressText(mEntry));
end;

procedure TMonitorStatusPageTests.JsonHasOverviewWithoutLogFile;
var
  mJson: string;
  mRoot, mServer: TJSONObject;
begin
  mJson := TMonitorStatusPage.Json([IdeEntry, CheckEntry], cNow);
  Assert.DoesNotContain(mJson, 'geheim.log');
  mRoot := TJsonRead.ParseObject(mJson);
  try
    Assert.IsNotNull(mRoot, mJson);
    Assert.AreEqual(2, TJsonRead.Int(mRoot, 'count'));
    Assert.AreEqual<Int64>(400 * cMegabyte, TJsonRead.Int64Or(mRoot, 'memoryBytes', 0));
    Assert.AreEqual('working', TJsonRead.Text(mRoot, 'health'));
    mServer := TJsonRead.Objects(mRoot, 'servers')[1];
    Assert.AreEqual(200, TJsonRead.Int(mServer, 'pid'));
    Assert.AreEqual('cli', TJsonRead.Text(mServer, 'kind'));
    Assert.AreEqual('check', TJsonRead.Text(mServer, 'command'));
    Assert.AreEqual('/home/build/Lib', TJsonRead.Text(mServer, 'target'));
    Assert.AreEqual(12, TJsonRead.Int(mServer, 'done'));
    Assert.AreEqual(40, TJsonRead.Int(mServer, 'total'));
  finally
    mRoot.Free;
  end;
end;

procedure TMonitorStatusPageTests.StaleEntriesAreLeftOut;
var
  mOld: TServerStatusEntry;
  mCurrent: TArray<TServerStatusEntry>;
begin
  mOld := CheckEntry;
  mOld.Written := IncSecond(cNow, -(TServerStatusFile.cMaxAgeSeconds + 1));
  mCurrent := TMonitorStatusPage.Current([IdeEntry, mOld], cNow);
  Assert.AreEqual(1, Integer(Length(mCurrent)));
  Assert.AreEqual(Cardinal(100), mCurrent[0].Pid);
end;

procedure TMonitorStatusPageTests.HandlerServesPageAndJson;
var
  mHandler: THttpHandler;
  mResponse: THttpResponse;
begin
  mHandler := TMonitorStatusPage.Handler(
    function: TArray<TServerStatusEntry>
    begin
      Result := [IdeEntry];
    end);
  mResponse := mHandler(Request('/'));
  Assert.AreEqual(200, mResponse.Status);
  Assert.StartsWith('text/html', mResponse.ContentType);
  mResponse := mHandler(Request(TMonitorStatusPage.cJsonPath));
  Assert.AreEqual(200, mResponse.Status);
  Assert.StartsWith('application/json', mResponse.ContentType);
  Assert.Contains(TEncoding.UTF8.GetString(mResponse.Body), '"count"');
  Assert.AreEqual(404, mHandler(Request('/nix')).Status);
end;

initialization
  TDUnitX.RegisterTestFixture(TMonitorStatusPageTests);

end.
