unit Core.DocServe.Site.Tests;

// Tests der Adressen des Doku-Servers (#2429): Übersicht, Unit, Typ, Mitglied, Suche, 404 und Neuaufbau des Modells
// nach Dateiänderungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Core.DocBrowser.Projects,
  Core.DocServe.Site;

type
  [TestFixture]
  TDocServeSiteTests = class
  private
    FIndex: ISymbolIndex;
    FChanged: Boolean;
    FBuilds: Integer;
    FProjects: TArray<TDocTreeProject>;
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
    /// <summary>Mit Projekten: Baum nach Projekten, "p" öffnet eines; Projektwechsel baut nur den Baum neu.</summary>
    [Test]
    procedure GroupsByProjects;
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
  cUnit = '/// <summary>Lagerverwaltung.</summary>'#10'unit Lager;'#10'interface'#10'type'#10'  /// <summary>Ein Lagerplatz.</summary>'#10 +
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
  mSource.Projects :=
    function: TArray<TDocTreeProject>
    begin
      Result := FProjects;
    end;
  FProjects := nil;
  FSite := TDocServeSite.Create(mSource);
end;

procedure TDocServeSiteTests.TearDown;
begin
  FreeAndNil(FSite);
  FIndex := nil;
  FProjects := nil;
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
  // Doku der Unit aus dem ///-Block über unit (#4023).
  Assert.IsTrue(mHtml.Contains('Lagerverwaltung.'), mHtml);
  mHtml := Get('/doc/Lager/TPlatz', mStatus);
  Assert.AreEqual(200, mStatus);
  Assert.IsTrue(mHtml.Contains('Ein Lagerplatz.'), mHtml);
  mHtml := Get('/doc/lager/TPlatz/Raeume', mStatus);
  Assert.AreEqual(200, mStatus);
  Assert.IsTrue(mHtml.Contains('Räumt den Platz.'), mHtml);
end;

function Project(const AName: string): TDocTreeProject;
begin
  Result := Default(TDocTreeProject);
  Result.FileName := 'C:\P\' + AName + '.dproj';
  Result.Name := AName;
  Result.Files := [cFile];
end;

procedure TDocServeSiteTests.GroupsByProjects;
var
  mStatus: Integer;
  mHtml: string;
begin
  FProjects := [Project('A')];
  mHtml := Get('/doc/Lager', mStatus);
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Lager">Lager</a>'), 'ein Projekt: flach: ' + mHtml);
  Assert.IsFalse(mHtml.Contains('class="projects"'), mHtml);
  FProjects := [Project('A'), Project('B')];
  mHtml := Get('/doc/Lager', mStatus);
  Assert.AreEqual(1, FBuilds, 'Projektwechsel baut das Doku-Modell nicht neu');
  Assert.IsTrue(mHtml.Contains('▾ A</a>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<a href="/?p=B">▸ B</a>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Lager?p=A">Lager</a>'), mHtml);
  mHtml := Get('/doc/Lager?p=B', mStatus);
  Assert.IsTrue(mHtml.Contains('▾ B</a>'), mHtml);
  Assert.IsTrue(mHtml.Contains('<a href="/doc/Lager?p=B">Lager</a>'), mHtml);
  mHtml := Get('/', mStatus);
  Assert.IsTrue(mHtml.Contains('<a href="/?p=A">A</a>'), mHtml);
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
