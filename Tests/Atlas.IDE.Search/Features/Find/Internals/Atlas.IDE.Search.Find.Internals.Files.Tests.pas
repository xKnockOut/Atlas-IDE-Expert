unit Atlas.IDE.Search.Find.Internals.Files.Tests;

// Tests für die Atlas-Suche über mehrere Dateien (#893): Quellen (einmal,
// nur Quelltexte, Puffer vor Platte, aktive Datei zuerst), Lauf mit Abbruch
// und übersprungenen Dateien, Laden von der Platte, F3 über Dateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchFilesTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SourcesAreUniqueSourceFilesWithBuffersFirst;
    [Test]
    procedure SourcesFilterByMask;
    [Test]
    procedure SourcesCountMaskSkipped;
    [Test]
    procedure TakesFollowsExtensionAndMasks;
    [Test]
    procedure ExcludeOnlyKeepsExtensions;
    [Test]
    procedure FilesKeyContainsMasks;
    [Test]
    procedure RunReportsFilesWithHitsAndSkipsBinaryAndUnreadable;
    [Test]
    procedure RunStopsWhenCancelled;
    [Test]
    procedure DiskLoaderReadsEncodedFiles;
    [Test]
    procedure NextLocationWalksAcrossFiles;
    [Test]
    procedure NextLocationStartsOutsideTheResults;
    [Test]
    procedure SpansFilesOnlyForTheFileScopes;
    [Test]
    procedure HistoryScopesStayInTheUnit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  Atlas.IDE.Search.Find.Internals.Matching,
  Atlas.IDE.Search.Find.Internals.Scopes,
  Atlas.IDE.Search.Find.Internals.FileMasks,
  Atlas.IDE.Search.Find.Internals.Files,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Search.Find.Contract;

function Query(const AText: string): TAtlasSearchQuery;
begin
  Result := Default(TAtlasSearchQuery);
  Result.Text := AText;
  Result.Options := TAtlasSearchOptions.Create(False, False, False);
end;

function Names(const ASources: TArray<TAtlasSearchSource>): string;
var
  mSource: TAtlasSearchSource;
begin
  Result := '';
  for mSource in ASources do
  begin
    if Result <> '' then
    begin
      Result := Result + ' ';
    end;
    Result := Result + ExtractFileName(mSource.FileName);
    if mSource.HasText then
    begin
      Result := Result + '*';
    end;
  end;
end;

{ TAtlasSearchFilesTests }

procedure TAtlasSearchFilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSearchFiles' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasSearchFilesTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasSearchFilesTests.SourcesAreUniqueSourceFilesWithBuffersFirst;
var
  mSources: TArray<TAtlasSearchSource>;
begin
  mSources := TAtlasFileSearch.Sources(TArray<string>.Create('C:\P\A.pas', 'C:\P\B.pas', 'c:\p\a.PAS',
    'C:\P\Projekt.dproj', 'C:\P\Bild.png', 'C:\P\Form.dfm', 'C:\P\Main.dpr', 'C:\P\X.inc'),
    TArray<TAtlasSearchSource>.Create(TAtlasSearchSource.FromBuffer('C:\P\b.pas', 'ungespeichert')), 'C:\P\Main.dpr');
  Assert.AreEqual('Main.dpr A.pas B.pas* Form.dfm X.inc', Names(mSources));
  Assert.AreEqual('ungespeichert', mSources[2].Text, 'Puffer der IDE vor der Platte');
  // Die aktive Datei steht nur vorn, wenn sie zum Bereich gehört.
  mSources := TAtlasFileSearch.Sources(TArray<string>.Create('C:\P\A.pas'), nil, 'C:\Q\Fremd.pas');
  Assert.AreEqual('A.pas', Names(mSources));
end;

procedure TAtlasSearchFilesTests.RunReportsFilesWithHitsAndSkipsBinaryAndUnreadable;
var
  mSources: TArray<TAtlasSearchSource>;
  mFound: TArray<string>;
  mSummary: TAtlasFileSearchSummary;
  mLoad: TAtlasSearchLoader;
  mReport: TProc<TAtlasFileHits>;
begin
  mSources := TArray<TAtlasSearchSource>.Create(TAtlasSearchSource.FromBuffer('A.pas', 'foo foo'),
    TAtlasSearchSource.FromDisk('B.pas'), TAtlasSearchSource.FromDisk('Fehlt.pas'),
    TAtlasSearchSource.FromDisk('Binaer.dfm'), TAtlasSearchSource.FromDisk('Leer.pas'));
  mLoad :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AFileName <> 'Fehlt.pas';
      AText := '';
      if AFileName = 'B.pas' then
      begin
        AText := 'x' + #13#10 + 'Foo';
      end;
      if AFileName = 'Binaer.dfm' then
      begin
        AText := 'TPF0'#0'foo';
      end;
      if AFileName = 'Leer.pas' then
      begin
        AText := 'nichts';
      end;
    end;
  mFound := nil;
  mReport :=
    procedure(AHits: TAtlasFileHits)
    begin
      mFound := mFound + [Format('%s:%d', [AHits.FileName, Length(AHits.Hits)])];
    end;
  mSummary := TAtlasFileSearch.Run(mSources, Query('foo'), mLoad, nil, mReport, nil);
  Assert.AreEqual('A.pas:2 B.pas:1', string.Join(' ', mFound));
  Assert.AreEqual(3, mSummary.Files);
  Assert.AreEqual(2, mSummary.FilesWithHits);
  Assert.AreEqual(3, mSummary.Hits);
  Assert.AreEqual(2, mSummary.Skipped, 'fehlende und binäre Datei');
  Assert.IsFalse(mSummary.Cancelled);
end;

procedure TAtlasSearchFilesTests.RunStopsWhenCancelled;
var
  mSources: TArray<TAtlasSearchSource>;
  mCount: Integer;
  mSummary: TAtlasFileSearchSummary;
  mCancelled: TFunc<Boolean>;
  mReport: TProc<TAtlasFileHits>;
begin
  mSources := TArray<TAtlasSearchSource>.Create(TAtlasSearchSource.FromBuffer('A.pas', 'foo'),
    TAtlasSearchSource.FromBuffer('B.pas', 'foo'), TAtlasSearchSource.FromBuffer('C.pas', 'foo'));
  mCount := 0;
  mCancelled :=
    function: Boolean
    begin
      Result := mCount >= 1;
    end;
  mReport :=
    procedure(AHits: TAtlasFileHits)
    begin
      Inc(mCount);
    end;
  mSummary := TAtlasFileSearch.Run(mSources, Query('foo'), nil, mCancelled, mReport, nil);
  Assert.AreEqual(1, mCount);
  Assert.IsTrue(mSummary.Cancelled);
end;

procedure TAtlasSearchFilesTests.DiskLoaderReadsEncodedFiles;
var
  mFileName, mText: string;
  mLoad: TAtlasSearchLoader;
begin
  mFileName := TPath.Combine(FFolder, 'Umlaut.pas');
  TFile.WriteAllText(mFileName, 'Größe := 1;', TEncoding.UTF8);
  mLoad := TAtlasFileSearch.DiskLoader();
  Assert.IsTrue(mLoad(mFileName, mText));
  Assert.AreEqual('Größe := 1;', mText);
  Assert.IsFalse(mLoad(TPath.Combine(FFolder, 'Fehlt.pas'), mText));
end;

function Results: TArray<TAtlasFileHits>;
begin
  Result := TArray<TAtlasFileHits>.Create(TAtlasFileSearch.SearchText('A.pas', 'foo' + #13#10 + 'foo', Query('foo')),
    TAtlasFileSearch.SearchText('B.pas', 'nichts', Query('foo')),
    TAtlasFileSearch.SearchText('C.pas', 'x foo', Query('foo')));
end;

procedure TAtlasSearchFilesTests.NextLocationWalksAcrossFiles;
var
  mLocation: TAtlasFileLocation;
begin
  Assert.IsTrue(TAtlasFileSearch.NextLocation(Results, 'a.pas', TAtlasSearchPos.Create(0, 1), False,
    mLocation));
  Assert.AreEqual(0, mLocation.FileIndex);
  Assert.AreEqual(1, mLocation.HitIndex);
  // Hinter dem letzten Treffer von A geht es mit C weiter (B hat keinen).
  Assert.IsTrue(TAtlasFileSearch.NextLocation(Results, 'A.pas', TAtlasSearchPos.Create(1, 3), False,
    mLocation));
  Assert.AreEqual(2, mLocation.FileIndex);
  Assert.AreEqual(0, mLocation.HitIndex);
  Assert.IsFalse(mLocation.Wrapped);
  // Hinter C von vorn.
  Assert.IsTrue(TAtlasFileSearch.NextLocation(Results, 'C.pas', TAtlasSearchPos.Create(0, 5), False,
    mLocation));
  Assert.AreEqual(0, mLocation.FileIndex);
  Assert.AreEqual(0, mLocation.HitIndex);
  Assert.IsTrue(mLocation.Wrapped);
  // Rückwärts vor dem ersten Treffer von C: letzter Treffer von A.
  Assert.IsTrue(TAtlasFileSearch.NextLocation(Results, 'C.pas', TAtlasSearchPos.Create(0, 2), True,
    mLocation));
  Assert.AreEqual(0, mLocation.FileIndex);
  Assert.AreEqual(1, mLocation.HitIndex);
  Assert.IsFalse(mLocation.Wrapped);
  Assert.IsFalse(TAtlasFileSearch.NextLocation(nil, 'A.pas', TAtlasSearchPos.Create(0, 0), False,
    mLocation));
  Assert.AreEqual(3, TAtlasFileSearch.HitCount(Results));
end;

procedure TAtlasSearchFilesTests.NextLocationStartsOutsideTheResults;
var
  mLocation: TAtlasFileLocation;
begin
  Assert.IsTrue(TAtlasFileSearch.NextLocation(Results, 'Fremd.pas', TAtlasSearchPos.Create(9, 9), False,
    mLocation));
  Assert.AreEqual(0, mLocation.FileIndex);
  Assert.AreEqual(0, mLocation.HitIndex);
  Assert.IsTrue(TAtlasFileSearch.NextLocation(Results, 'Fremd.pas', TAtlasSearchPos.Create(9, 9), True,
    mLocation));
  Assert.AreEqual(2, mLocation.FileIndex);
  Assert.AreEqual(0, mLocation.HitIndex);
end;

function Masks(const AText: string): TAtlasFileMasks;
var
  mError: TAtlasFileMaskError;
  mDetail: string;
begin
  Assert.IsTrue(TAtlasFileMasks.Parse(AText, Result, mError, mDetail), 'Maske gültig: ' + AText);
end;

procedure TAtlasSearchFilesTests.SourcesFilterByMask;
var
  mSources: TArray<TAtlasSearchSource>;
  mSkipped: Integer;
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\P\A.pas', 'C:\P\Sub\B.pas', 'C:\P\Form.dfm', 'C:\P\Sub\C.inc');
  mSources := TAtlasFileSearch.Sources(mFiles, nil, '', Masks('*.pas'), 'C:\P', mSkipped);
  Assert.AreEqual('A.pas B.pas', Names(mSources), 'Einschluss nach Dateiname');
  mSources := TAtlasFileSearch.Sources(mFiles, nil, '', Masks('sub\*'), 'C:\P', mSkipped);
  Assert.AreEqual('B.pas C.inc', Names(mSources), 'Pfadmaske relativ zum Basisordner');
  mSources := TAtlasFileSearch.Sources(mFiles, nil, '', Masks('!sub\*'), 'C:\P', mSkipped);
  Assert.AreEqual('A.pas Form.dfm', Names(mSources), 'Ausschluss');
  mSources := TAtlasFileSearch.Sources(mFiles, nil, '', Default(TAtlasFileMasks), 'C:\P', mSkipped);
  Assert.AreEqual('A.pas B.pas Form.dfm C.inc', Names(mSources), 'leere Masken lassen alles durch');
  Assert.AreEqual(0, mSkipped);
  mSources := TAtlasFileSearch.Sources(mFiles, nil, 'C:\P\Form.dfm', Masks('*.pas'), 'C:\P', mSkipped);
  Assert.AreEqual('A.pas B.pas', Names(mSources), 'die aktive Datei steht nicht vorn, wenn die Maske sie ablehnt');
end;

procedure TAtlasSearchFilesTests.TakesFollowsExtensionAndMasks;
begin
  Assert.IsTrue(TAtlasFileSearch.Takes('C:\P\A.pas', Masks('*.pas'), 'C:\P'));
  Assert.IsFalse(TAtlasFileSearch.Takes('C:\P\A.pas', Masks('!a.*'), 'C:\P'), 'Ausschluss');
  Assert.IsFalse(TAtlasFileSearch.Takes('C:\P\A.pas', Masks('*.dfm'), 'C:\P'), 'anderer Einschluss');
  Assert.IsFalse(TAtlasFileSearch.Takes('C:\P\A.exe', Masks('*.exe'), 'C:\P'), 'Endungsliste bleibt Obergrenze');
  Assert.IsFalse(TAtlasFileSearch.Takes('', Default(TAtlasFileMasks), 'C:\P'));
  Assert.IsTrue(TAtlasFileSearch.Takes('C:\P\Sub\A.pas', Masks('sub\*'), 'C:\P'), 'Pfadmaske');
  Assert.IsTrue(TAtlasFileSearch.Takes('C:\P\A.pas', Default(TAtlasFileMasks), 'C:\P'));
end;

procedure TAtlasSearchFilesTests.SourcesCountMaskSkipped;
var
  mSources: TArray<TAtlasSearchSource>;
  mSkipped: Integer;
begin
  mSources := TAtlasFileSearch.Sources(TArray<string>.Create('C:\P\A.pas', 'C:\P\B.dfm', 'c:\p\b.DFM',
    'C:\P\Bild.png', 'C:\P\C.inc'), nil, '', Masks('*.pas'), 'C:\P', mSkipped);
  Assert.AreEqual('A.pas', Names(mSources));
  Assert.AreEqual(2, mSkipped, 'B.dfm (doppelt nur einmal) und C.inc; Bild.png gehört nicht zu den Quelltexten');
end;

procedure TAtlasSearchFilesTests.ExcludeOnlyKeepsExtensions;
var
  mSources: TArray<TAtlasSearchSource>;
  mSkipped: Integer;
begin
  mSources := TAtlasFileSearch.Sources(TArray<string>.Create('C:\P\A.pas', 'C:\P\Notiz.txt', 'C:\P\B.pas'), nil, '',
    Masks('!b.pas'), 'C:\P', mSkipped);
  Assert.AreEqual('A.pas', Names(mSources), 'nur Ausschluss: Endungsliste bleibt Obergrenze');
  mSources := TAtlasFileSearch.Sources(TArray<string>.Create('C:\P\A.pas', 'C:\P\Notiz.txt'), nil, '',
    Masks('*.txt'), 'C:\P', mSkipped);
  Assert.AreEqual('', Names(mSources), '*.txt holt keine Nicht-Quelltexte herein');
  Assert.AreEqual(1, mSkipped);
end;

procedure TAtlasSearchFilesTests.FilesKeyContainsMasks;
var
  mQuery: TAtlasSearchQuery;
  mOther: TAtlasSearchQuery;
begin
  mQuery := Query('foo');
  mOther := mQuery;
  Assert.AreEqual(mQuery.FilesKey, mOther.FilesKey);
  mOther.FileMasks := '*.pas';
  Assert.AreNotEqual(mQuery.FilesKey, mOther.FilesKey, 'andere Masken, anderer Schlüssel');
  mQuery.FileMasks := '*.dfm';
  Assert.AreNotEqual(mQuery.FilesKey, mOther.FilesKey);
end;

procedure TAtlasSearchFilesTests.HistoryScopesStayInTheUnit;
var
  mScope: TAtlasSearchScope;
  mArea: TAtlasSearchArea;
begin
  for mScope := Low(TAtlasSearchScope) to High(TAtlasSearchScope) do
  begin
    Assert.AreEqual(mScope >= TAtlasSearchScope.HistoryUnit, TAtlasSearchScopes.IsHistory(mScope));
  end;
  // Im Editor gilt der Verlauf wie „Unit“: heutige Treffer der ganzen Datei, keine Suche über Dateien.
  Assert.IsFalse(TAtlasSearchScopes.SpansFiles(TAtlasSearchScope.HistoryProject));
  Assert.IsTrue(TAtlasSearchScopes.AreaFor('a'#10'b', TAtlasSearchScope.HistoryUnit, Default(TAtlasSearchPos),
    Default(TAtlasSearchArea), 0, mArea));
  Assert.AreEqual(1, mArea.Stop.Line);
end;

procedure TAtlasSearchFilesTests.SpansFilesOnlyForTheFileScopes;
begin
  Assert.IsFalse(TAtlasSearchScopes.SpansFiles(TAtlasSearchScope.UnitFile));
  Assert.IsFalse(TAtlasSearchScopes.SpansFiles(TAtlasSearchScope.Method));
  Assert.IsFalse(TAtlasSearchScopes.SpansFiles(TAtlasSearchScope.Selection));
  Assert.IsTrue(TAtlasSearchScopes.SpansFiles(TAtlasSearchScope.OpenFiles));
  Assert.IsTrue(TAtlasSearchScopes.SpansFiles(TAtlasSearchScope.Project));
  Assert.IsTrue(TAtlasSearchScopes.SpansFiles(TAtlasSearchScope.ProjectGroup));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSearchFilesTests);

end.
