unit Core.DocServe.Site.Tests;

// Tests der Adressen des Doku-Servers (#2429): Übersicht, Unit, Typ, Mitglied, Suche, 404 und Neuaufbau des Modells
// nach Dateiänderungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Core.DocServe.Site;

type
  [TestFixture]
  TDocServeSiteTests = class
  private
    FIndex: ISymbolIndex;
    FChanged: Boolean;
    FBuilds: Integer;
    FSite: TDocServeSite;
    function Get(const APath: string; out AStatus: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>/ zeigt Abdeckung und Units.</summary>
    [Test]
    procedure RootShowsOverview;
    /// <summary>/doc/Unit, /doc/Unit/Typ und /doc/Unit/Typ/Mitglied.</summary>
    [Test]
    procedure DocPathsShowPages;
    /// <summary>/search?q= findet Namen.</summary>
    [Test]
    procedure SearchFindsNames;
    /// <summary>Unbekannte Unit, unbekanntes Symbol, fremder Pfad: 404.</summary>
    [Test]
    procedure UnknownIs404;
    /// <summary>Meldet Refresh eine Änderung, wird das Modell neu gebaut, sonst nicht.</summary>
    [Test]
    procedure RebuildsOnlyAfterChanges;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Http.Messages,
  Atlas.Common.DocBrowser.Model,
  Atlas.Tests.SourceText;

const
  cFile = 'C:\P\Lager.pas';
  cUnit = 'unit Lager;'#10'interface'#10'type'#10'  /// <summary>Ein Lagerplatz.</summary>'#10 +
    '  TPlatz = class'#10'  public'#10'    /// <summary>Räumt den Platz.</summary>'#10'    procedure Raeume;'#10 +
    '  end;'#10'implementation'#10'procedure TPlatz.Raeume;'#10'begin'#10'end;'#10'end.'#10;

procedure TDocServeSiteTests.Setup;
var
  mSource: TDocServeSource;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
  FChanged := False;
  FBuilds := 0;
  mSource := Default(TDocServeSource);
  mSource.Title := 'Lagerprojekt';
  mSource.NewBrowser :=
    function: TDocBrowser
    var
      mInput: TDocBrowserInput;
    begin
      Inc(FBuilds);
      mInput := Default(TDocBrowserInput);
      mInput.Index := FIndex;
      mInput.Files := [cFile];
      mInput.Root := 'C:\P';
      mInput.ReadText := TTestSource.Reader(cFile, cUnit);
      Result := TDocBrowser.Create(mInput);
    end;
  mSource.Refresh :=
    function: Boolean
    begin
      Result := FChanged;
      FChanged := False;
    end;
  FSite := TDocServeSite.Create(mSource);
end;

procedure TDocServeSiteTests.TearDown;
begin
  FreeAndNil(FSite);
  FIndex := nil;
end;

function TDocServeSiteTests.Get(const APath: string; out AStatus: Integer): string;
var
  mRequest: THttpRequest;
  mResponse: THttpResponse;
begin
  Assert.IsTrue(THttpWire.TryParse('GET ' + APath + ' HTTP/1.1'#13#10#13#10, mRequest));
  mResponse := FSite.Handle(mRequest);
  AStatus := mResponse.Status;
  Result := TEncoding.UTF8.GetString(mResponse.Body);
end;

procedure TDocServeSiteTests.RootShowsOverview;
var
  mStatus: Integer;
  mHtml: string;
begin
  mHtml := Get('/', mStatus);
  Assert.AreEqual(200, mStatus);
  Assert.IsTrue(mHtml.Contains('<h1>Lagerprojekt</h1>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Lager">Lager</a>'), mHtml);
end;

procedure TDocServeSiteTests.DocPathsShowPages;
var
  mStatus: Integer;
  mHtml: string;
begin
  mHtml := Get('/doc/Lager', mStatus);
  Assert.AreEqual(200, mStatus);
  Assert.IsTrue(mHtml.Contains('<h1>unit Lager</h1>'), mHtml);
  mHtml := Get('/doc/Lager/TPlatz', mStatus);
  Assert.AreEqual(200, mStatus);
  Assert.IsTrue(mHtml.Contains('Ein Lagerplatz.'), mHtml);
  mHtml := Get('/doc/lager/TPlatz/Raeume', mStatus);
  Assert.AreEqual(200, mStatus);
  Assert.IsTrue(mHtml.Contains('Räumt den Platz.'), mHtml);
end;

procedure TDocServeSiteTests.SearchFindsNames;
var
  mStatus: Integer;
  mHtml: string;
begin
  mHtml := Get('/search?q=Raeu', mStatus);
  Assert.AreEqual(200, mStatus);
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Lager/TPlatz/Raeume">TPlatz.Raeume</a>'), mHtml);
  Assert.IsTrue(mHtml.Contains('value="Raeu"'), mHtml);
end;

procedure TDocServeSiteTests.UnknownIs404;
var
  mStatus: Integer;
begin
  Get('/doc/Fehlt', mStatus);
  Assert.AreEqual(404, mStatus);
  Get('/doc/Lager/TFehlt', mStatus);
  Assert.AreEqual(404, mStatus);
  Get('/etwas', mStatus);
  Assert.AreEqual(404, mStatus);
end;

procedure TDocServeSiteTests.RebuildsOnlyAfterChanges;
var
  mStatus: Integer;
begin
  Get('/', mStatus);
  Get('/doc/Lager', mStatus);
  Assert.AreEqual(1, FBuilds);
  FChanged := True;
  Get('/', mStatus);
  Assert.AreEqual(2, FBuilds);
end;

initialization
  TDUnitX.RegisterTestFixture(TDocServeSiteTests);

end.
