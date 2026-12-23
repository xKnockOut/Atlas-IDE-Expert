unit Atlas.Common.Index.GroupDefines.Tests;

// Tests der Defines einer Unit, die mehrere Projekte einer Gruppe mit verschiedenen Defines enthalten (#3983):
// Der Index liefert unabhängig von der Reihenfolge der Aufbauten denselben Symbolsatz.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Tests;

type
  [TestFixture]
  TIndexGroupDefinesTests = class
  private
    FFiles: TMemoryIndexFileSystem;
    FFileSystem: IIndexFileSystem;
    FIndex: ISymbolIndex;
    /// <summary>Baut AFiles mit ADefines in den gemeinsamen Index wie ein Projekt der Gruppe; liefert die Zahl
    /// neu gelesener Units.</summary>
    function ParsedWith(const AFiles, ADefines: TArray<string>): Integer;
    /// <summary>Baut AFiles erst mit AFirst, dann mit ASecond in einen neuen Index und liefert Defines-Schlüssel
    /// und Symbole von AFileName.</summary>
    function AfterBuilds(const AFiles, AFirst, ASecond: TArray<string>; const AFileName: string): string;
    /// <summary>Baut wie ein Projekt mit ADefines über den Dienst: App.pas als Projektdatei, Shared.pas im
    /// Suchpfad, Suchpfad-Cache ASearchCache. Liefert die Zahl neu gelesener Units.</summary>
    function ServiceParsed(const ADefines: TArray<string>; const ASearchCache: string): Integer;
    /// <summary>Wie ServiceParsed ohne Suchpfad-Cache: App.pas und AFiles sind Projektdateien und gehören in den
    /// Projekt-Cache; AReady läuft nach der Projektstufe (nil = nichts).</summary>
    function ProjectParsed(const ADefines, AFiles: TArray<string>; const AReady: TProc): Integer;
    /// <summary>Defines-Schlüssel und Symbole von Shared.pas im Index, z. B. "WIN32:Nur32".</summary>
    function SharedText: string;
    /// <summary>Baut wie ein Projekt der Gruppe mit ADefines: AFiles als Projektdateien, ASearchFiles im
    /// Suchpfad; uses von Shared führen auf C:\G\Shared.pas.</summary>
    procedure BuildInGroup(const AFiles, ASearchFiles, ADefines: TArray<string>);
    /// <summary>Wie SharedText mit der Art vorne, z. B. "project WIN64:Nur64".</summary>
    function SharedRank: string;
    /// <summary>Zwei Projekte der Gruppe in neuem Index: eines mit WIN64 hat C:\G\Shared.pas im Suchpfad, eines
    /// mit WIN32 erreicht sie über uses. AUsesFirst: das zweite zuerst. ANested: das andere baut, während das
    /// erste Shared.pas liest (paralleler Aufbau ohne Scheduler). Liefert SharedRank.</summary>
    function RankAfterGroup(AUsesFirst, ANested: Boolean): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Eine Unit in zwei Projekten mit WIN32 und WIN64: Beide Reihenfolgen liefern die Fassung mit dem
    /// kleineren Defines-Schlüssel (WIN32).</summary>
    [Test]
    procedure ProjectUnitKeepsSmallestDefinesInEitherOrder;
    /// <summary>Dasselbe für eine Unit, die beide Projekte nur über uses erreichen.</summary>
    [Test]
    procedure ReachedUnitKeepsSmallestDefinesInEitherOrder;
    /// <summary>Gleiche Defines lesen nichts neu; kleinere lesen die Projektdateien neu, größere nicht.</summary>
    [Test]
    procedure RereadsOnlyForSmallerDefines;
    /// <summary>Zwei Projekte mit WIN64 und WIN32 teilen einen Suchpfad-Cache: Das zweite übernimmt die Fassung
    /// des ersten nicht unter seinem Schlüssel, sondern liest sie mit seinen Defines; gleiche Defines nehmen sie
    /// aus dem Cache.</summary>
    [Test]
    procedure SearchCacheKeepsDefinesOfWriter;
    /// <summary>Steht im gemeinsamen Index die Fassung eines anderen Projekts (WIN32), schreibt ein Projekt mit
    /// WIN64 sie nicht in seinen Cache; liegt dort eine Fassung anderer Defines, ersetzt es sie.</summary>
    [Test]
    procedure WritesOnlyUnitsOfOwnDefines;
    /// <summary>Der Projekt-Cache behält den eigenen Eintrag, wenn im gemeinsamen Index die Fassung eines anderen
    /// Projekts steht: Der nächste Start liest nichts neu.</summary>
    [Test]
    procedure ProjectCacheKeepsOwnVersion;
    /// <summary>Dasselbe, wenn das andere Projekt beim ersten Aufbau zwischen Projektstufe und Ende dazukommt.
    /// </summary>
    [Test]
    procedure ProjectCacheKeepsVersionOfThisBuild;
    /// <summary>Einen veralteten Eintrag und den einer entfernten Datei behält er nicht.</summary>
    [Test]
    procedure ProjectCacheDropsOutdatedVersion;
    /// <summary>Eine Unit ist in einem Projekt Projekt-Unit (Suchpfad, WIN64), ein anderes (WIN32) erreicht sie
    /// nur über uses: In beiden Reihenfolgen gilt die Fassung als Projekt-Unit, trotz größerem Schlüssel.</summary>
    [Test]
    procedure ProjectUnitOutranksReachedUnitInEitherOrder;
    /// <summary>Dasselbe, wenn das andere Projekt die Unit liest, während das erste sie liest (wie parallele
    /// Aufbauten in --check): Die zuletzt eingetragene Fassung verdrängt die Projekt-Unit nicht.</summary>
    [Test]
    procedure ProjectUnitOutranksReachedUnitWhileParsing;
  end;

implementation

uses
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Cache,
  Atlas.Common.Index.Service,
  Atlas.Common.Index.Builder;

const
  cShared = 'unit Shared;'#10'interface'#10'uses Common;'#10 +
    '{$IFDEF WIN32}procedure Nur32;{$ENDIF}'#10'{$IFDEF WIN64}procedure Nur64;{$ENDIF}'#10 +
    'implementation'#10'end.';

/// <summary>Units unter C:\Lib.</summary>
function ResolveLib(const AUnitName: string): string;
begin
  Result := 'C:\Lib\' + AUnitName + '.pas';
end;

/// <summary>uses von Shared führen auf die Projektdatei C:\G\Shared.pas, andere Units liegen unter C:\Lib.</summary>
function ResolveGroup(const AUnitName: string): string;
begin
  if SameText(AUnitName, 'Shared') then
  begin
    Exit('C:\G\Shared.pas');
  end;
  Result := ResolveLib(AUnitName);
end;

/// <summary>Defines-Schlüssel und Symbolnamen einer Unit, z. B. "WIN32:Nur32".</summary>
function UnitText(const AUnit: TUnitIndex): string;
var
  mSymbol: TIndexSymbol;
begin
  Result := AUnit.DefinesKey + ':';
  for mSymbol in AUnit.Symbols do
  begin
    Result := Result + mSymbol.Name + ' ';
  end;
  Result := Trim(Result);
end;

/// <summary>Defines-Schlüssel der Einträge von Shared.pas in der Cache-Datei AFileName, z. B. "WIN64"; '' ohne
/// Eintrag oder ohne Datei.</summary>
function SharedKeysIn(const AFileSystem: IIndexFileSystem; const AFileName: string): string;
var
  mData: TBytes;
  mEntry: TIndexCacheEntry;
begin
  Result := '';
  if not AFileSystem.ReadBytes(AFileName, mData) then
  begin
    Exit;
  end;
  for mEntry in TIndexCache.ReadEntries(mData) do
  begin
    if SameText(mEntry.Header.UnitName, 'Shared') then
    begin
      Result := Result + mEntry.Header.DefinesKey;
    end;
  end;
end;

/// <summary>Projekt-Cache eines Projekts mit ADefines.</summary>
function ProjectCacheOf(const ADefines: TArray<string>): string;
begin
  Result := 'C:\Cache3983\' + String.Join('', ADefines) + '.idx';
end;

{ TIndexGroupDefinesTests }

procedure TIndexGroupDefinesTests.Setup;
begin
  FFiles := TMemoryIndexFileSystem.Create;
  FFileSystem := FFiles;
  FFiles.Put('C:\G\Shared.pas', cShared, 1);
  FFiles.Put('C:\G\App.pas', 'unit App;'#10'interface'#10'uses Shared;'#10'implementation'#10'end.', 1);
  FFiles.Put('C:\Lib\Shared.pas', cShared, 1);
  FFiles.Put('C:\Lib\Common.pas', 'unit Common;'#10'interface'#10'implementation'#10'end.', 1);
end;

procedure TIndexGroupDefinesTests.TearDown;
begin
  FIndex := nil;
  FFileSystem := nil;
end;

function TIndexGroupDefinesTests.ParsedWith(const AFiles, ADefines: TArray<string>): Integer;
var
  mBuilder: TIndexBuilder;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ADefines, ResolveLib);
  try
    Result := mBuilder.Build(AFiles, nil, nil, nil, nil, nil).Parsed;
  finally
    mBuilder.Free;
  end;
end;

function TIndexGroupDefinesTests.AfterBuilds(const AFiles, AFirst, ASecond: TArray<string>;
  const AFileName: string): string;
var
  mUnit: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  ParsedWith(AFiles, AFirst);
  ParsedWith(AFiles, ASecond);
  Assert.IsTrue(FIndex.FindFile(AFileName, mUnit), AFileName);
  Result := UnitText(mUnit);
end;

function TIndexGroupDefinesTests.ServiceParsed(const ADefines: TArray<string>; const ASearchCache: string): Integer;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mParsed: Integer;
begin
  mParsed := -1;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        mParsed := AResult.Parsed;
      end;
    mRequest := Default(TIndexRequest);
    mRequest.Files := ['C:\G\App.pas'];
    mRequest.SearchFiles := ['C:\G\Shared.pas'];
    mRequest.Defines := ADefines;
    mRequest.CacheFile := ProjectCacheOf(ADefines);
    mRequest.SearchCacheFile := ASearchCache;
    mRequest.LibraryCacheFile := 'C:\Cache3983\Bibliothek' + String.Join('', ADefines) + '.idx';
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Result := mParsed;
end;

function TIndexGroupDefinesTests.ProjectParsed(const ADefines, AFiles: TArray<string>;
  const AReady: TProc): Integer;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mParsed: Integer;
begin
  mParsed := -1;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        mParsed := AResult.Parsed;
      end;
    mService.OnProjectReady :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        if Assigned(AReady) then
        begin
          AReady();
        end;
      end;
    mRequest := Default(TIndexRequest);
    mRequest.Files := TArray<string>.Create('C:\G\App.pas') + AFiles;
    mRequest.Defines := ADefines;
    mRequest.CacheFile := ProjectCacheOf(ADefines);
    mRequest.LibraryCacheFile := 'C:\Cache3983\Bibliothek' + String.Join('', ADefines) + '.idx';
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Result := mParsed;
end;

function TIndexGroupDefinesTests.SharedText: string;
var
  mUnit: TUnitIndex;
begin
  Assert.IsTrue(FIndex.FindFile('C:\G\Shared.pas', mUnit), 'Shared.pas im Index');
  Result := UnitText(mUnit);
end;

procedure TIndexGroupDefinesTests.ProjectUnitKeepsSmallestDefinesInEitherOrder;
begin
  Assert.AreEqual('WIN32:Nur32', AfterBuilds(['C:\G\Shared.pas'], ['WIN32'], ['WIN64'], 'C:\G\Shared.pas'));
  Assert.AreEqual('WIN32:Nur32', AfterBuilds(['C:\G\Shared.pas'], ['WIN64'], ['WIN32'], 'C:\G\Shared.pas'));
end;

procedure TIndexGroupDefinesTests.ReachedUnitKeepsSmallestDefinesInEitherOrder;
begin
  Assert.AreEqual('WIN32:Nur32', AfterBuilds(['C:\G\App.pas'], ['WIN32'], ['WIN64'], 'C:\Lib\Shared.pas'));
  Assert.AreEqual('WIN32:Nur32', AfterBuilds(['C:\G\App.pas'], ['WIN64'], ['WIN32'], 'C:\Lib\Shared.pas'));
end;

procedure TIndexGroupDefinesTests.RereadsOnlyForSmallerDefines;
begin
  FIndex := TSymbolIndex.Create;
  ParsedWith(['C:\G\Shared.pas'], ['WIN64']);
  Assert.AreEqual(0, ParsedWith(['C:\G\Shared.pas'], ['WIN64']), 'gleiche Defines');
  Assert.AreEqual(0, ParsedWith(['C:\G\Shared.pas'], ['WIN64', 'DEBUG']), 'größerer Schlüssel: Fassung bleibt');
  Assert.AreEqual(2, ParsedWith(['C:\G\Shared.pas'], ['WIN32']), 'kleinerer Schlüssel: Unit und erreichte Unit neu');
end;

procedure TIndexGroupDefinesTests.SearchCacheKeepsDefinesOfWriter;
const
  cSearch = 'C:\Cache3983\Suche1.idx';
begin
  FIndex := TSymbolIndex.Create;
  Assert.AreEqual(2, ServiceParsed(['WIN64'], cSearch), 'erster Aufbau liest App und Shared');
  FIndex := TSymbolIndex.Create;
  Assert.AreEqual(0, ServiceParsed(['WIN64'], cSearch), 'gleiche Defines: Shared aus dem Suchpfad-Cache');
  Assert.AreEqual('WIN64:Nur64', SharedText);
  FIndex := TSymbolIndex.Create;
  Assert.AreEqual(2, ServiceParsed(['WIN32'], cSearch), 'andere Defines: App und Shared neu');
  Assert.AreEqual('WIN32:Nur32', SharedText);
end;

procedure TIndexGroupDefinesTests.WritesOnlyUnitsOfOwnDefines;
const
  cSearch32 = 'C:\Cache3983\Suche32.idx';
  cSearch64 = 'C:\Cache3983\Suche64.idx';
begin
  // Gemeinsamer Index wie in einer Gruppe: WIN32 verdrängt die Fassung von WIN64 (#3983, Supersedes).
  FIndex := TSymbolIndex.Create;
  ServiceParsed(['WIN32'], cSearch32);
  ServiceParsed(['WIN64'], cSearch64);
  Assert.AreEqual('WIN32:Nur32', SharedText);
  Assert.AreEqual('', SharedKeysIn(FFileSystem, cSearch64), 'Fassung von WIN32 nicht im Cache von WIN64');
  // Ein Projekt mit WIN64 allein ersetzt im Cache die Fassung anderer Defines durch seine.
  FIndex := TSymbolIndex.Create;
  ServiceParsed(['WIN64'], cSearch32);
  Assert.AreEqual('WIN64', SharedKeysIn(FFileSystem, cSearch32), 'eigene Fassung ersetzt die fremde');
end;

procedure TIndexGroupDefinesTests.ProjectCacheKeepsOwnVersion;
begin
  FIndex := TSymbolIndex.Create;
  Assert.AreEqual(2, ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil), 'erster Aufbau');
  ProjectParsed(['WIN32'], ['C:\G\Shared.pas'], nil);
  Assert.AreEqual('WIN32:Nur32', SharedText);
  Assert.AreEqual(0, ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil), 'gleicher Prozess');
  Assert.AreEqual('WIN64', SharedKeysIn(FFileSystem, ProjectCacheOf(['WIN64'])));
  FIndex := TSymbolIndex.Create;
  Assert.AreEqual(0, ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil), 'nächster Start');
  Assert.AreEqual('WIN64:Nur64', SharedText);
end;

procedure TIndexGroupDefinesTests.ProjectCacheKeepsVersionOfThisBuild;
begin
  FIndex := TSymbolIndex.Create;
  ProjectParsed(['WIN64'], ['C:\G\Shared.pas'],
    procedure
    begin
      BuildInGroup(['C:\G\Shared.pas'], nil, ['WIN32']);
    end);
  Assert.AreEqual('WIN32:Nur32', SharedText);
  FIndex := TSymbolIndex.Create;
  Assert.AreEqual(0, ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil), 'nächster Start');
end;

procedure TIndexGroupDefinesTests.ProjectCacheDropsOutdatedVersion;
begin
  FIndex := TSymbolIndex.Create;
  ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil);
  FFiles.Put('C:\G\Shared.pas', cShared + #10, 2);
  ProjectParsed(['WIN32'], ['C:\G\Shared.pas'], nil);
  ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil);
  Assert.AreEqual('', SharedKeysIn(FFileSystem, ProjectCacheOf(['WIN64'])), 'Datei geändert');
  FIndex := TSymbolIndex.Create;
  ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil);
  Assert.AreEqual('WIN64', SharedKeysIn(FFileSystem, ProjectCacheOf(['WIN64'])));
  ProjectParsed(['WIN32'], ['C:\G\Shared.pas'], nil);
  ProjectParsed(['WIN64'], nil, nil);
  Assert.AreEqual('', SharedKeysIn(FFileSystem, ProjectCacheOf(['WIN64'])), 'nicht mehr im Projekt');
end;

procedure TIndexGroupDefinesTests.BuildInGroup(const AFiles, ASearchFiles, ADefines: TArray<string>);
var
  mBuilder: TIndexBuilder;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ADefines, ResolveGroup);
  try
    mBuilder.Build(AFiles, ASearchFiles, nil, nil, nil, nil);
  finally
    mBuilder.Free;
  end;
end;

function TIndexGroupDefinesTests.SharedRank: string;
var
  mUnit: TUnitIndex;
begin
  Assert.IsTrue(FIndex.FindFile('C:\G\Shared.pas', mUnit), 'Shared.pas im Index');
  if mUnit.Library_ then
  begin
    Result := 'library ' + UnitText(mUnit);
  end
  else
  begin
    Result := 'project ' + UnitText(mUnit);
  end;
end;

function TIndexGroupDefinesTests.RankAfterGroup(AUsesFirst, ANested: Boolean): string;
var
  mFirst, mSecond, mSwap: TProc;
  mArmed: Boolean;
begin
  FIndex := TSymbolIndex.Create;
  mFirst :=
    procedure
    begin
      BuildInGroup(nil, ['C:\G\Shared.pas'], ['WIN64']);
    end;
  mSecond :=
    procedure
    begin
      BuildInGroup(['C:\G\App.pas'], nil, ['WIN32']);
    end;
  if AUsesFirst then
  begin
    mSwap := mFirst;
    mFirst := mSecond;
    mSecond := mSwap;
  end;
  mArmed := ANested;
  FFiles.BeforeReadText :=
    procedure(AFileName: string)
    begin
      if mArmed and SameText(AFileName, 'C:\G\Shared.pas') then
      begin
        mArmed := False;
        mSecond();
      end;
    end;
  mFirst();
  if not ANested then
  begin
    mSecond();
  end;
  FFiles.BeforeReadText := nil;
  Result := SharedRank;
end;

procedure TIndexGroupDefinesTests.ProjectUnitOutranksReachedUnitInEitherOrder;
begin
  Assert.AreEqual('project WIN64:Nur64', RankAfterGroup(False, False), 'Projekt zuerst');
  Assert.AreEqual('project WIN64:Nur64', RankAfterGroup(True, False), 'uses zuerst');
end;

procedure TIndexGroupDefinesTests.ProjectUnitOutranksReachedUnitWhileParsing;
begin
  Assert.AreEqual('project WIN64:Nur64', RankAfterGroup(False, True), 'Projekt zuerst');
  Assert.AreEqual('project WIN64:Nur64', RankAfterGroup(True, True), 'uses zuerst');
end;

end.
