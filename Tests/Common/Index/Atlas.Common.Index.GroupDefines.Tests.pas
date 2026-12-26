unit Atlas.Common.Index.GroupDefines.Tests;

// Tests der Defines einer Unit, die mehrere Projekte einer Gruppe mit verschiedenen Defines enthalten (#3983):
// Der Index liefert unabhängig von der Reihenfolge der Aufbauten denselben Symbolsatz.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Builder,
  Atlas.Common.Index.Service,
  Atlas.Common.Index.Tests;

type
  [TestFixture]
  TIndexGroupDefinesTests = class
  private
    FFiles: TMemoryIndexFileSystem;
    FFileSystem: IIndexFileSystem;
    FIndex: ISymbolIndex;
    // Projekte der Gruppe: Sie bleiben wie im Server angemeldet, damit ihre Defines weiter gelten.
    FBuilders: TObjectList<TIndexBuilder>;
    FServices: TObjectList<TIndexService>;
    /// <summary>Beginnt eine Gruppe ohne Projekte mit leerem Index.</summary>
    procedure NewGroup;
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
    /// <summary>Weitere Projekte der Gruppe: Gleiche Defines lesen nichts neu; kleinere lesen die Projektdateien
    /// neu, größere nicht.</summary>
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

  /// <summary>Zwei Projekte einer Gruppe mit gemeinsamem Index, deren Dienste wie im Server weiterleben: Wessen
  /// Defines gelten für eine Unit nach Umschalten, Dateiänderung und Tippen?</summary>
  [TestFixture]
  TIndexGroupOwnerTests = class
  private
    FFiles: TMemoryIndexFileSystem;
    FFileSystem: IIndexFileSystem;
    FIndex: ISymbolIndex;
    FFirst: TIndexService;
    FSecond: TIndexService;
    /// <summary>Auftrag eines Projekts mit AFiles und ADefines samt eigenem Cache.</summary>
    function RequestOf(const AFiles, ADefines: TArray<string>): TIndexRequest;
    /// <summary>Baut das Projekt von AService mit AFiles und ADefines auf und wartet auf das Ende.</summary>
    procedure Build(AService: TIndexService; const AFiles, ADefines: TArray<string>);
    /// <summary>Das erste Projekt (WIN32) enthält AFirst, das zweite (WIN64) ASecond.</summary>
    procedure BuildGroup(const AFirst, ASecond: TArray<string>);
    /// <summary>Meldet beiden Projekten eine Änderung von C:\G\Shared.pas; ASecondFirst: das zweite zuerst.</summary>
    procedure NotifyShared(ASecondFirst: Boolean);
    /// <summary>Übergibt beiden Projekten AText als ungespeicherten Stand von C:\G\Shared.pas.</summary>
    procedure TypeShared(const AText: string; ASecondFirst: Boolean);
    /// <summary>Defines-Schlüssel und Symbole von AFileName; '' ohne die Unit im Index.</summary>
    function TextOf(const AFileName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Projekt wechselt auf Defines mit größerem Schlüssel und zurück: Es gelten immer seine neuen
    /// Zweige.</summary>
    [Test]
    procedure SwitchedProjectReadsItsUnitsAgain;
    /// <summary>Dasselbe, während ein anderes Projekt ohne die Unit die alten Defines weiter benutzt.</summary>
    [Test]
    procedure SwitchedProjectIgnoresKeysOfForeignProjects;
    /// <summary>Enthält das andere Projekt die Unit auch, gilt weiter dessen Fassung mit kleinerem Schlüssel.</summary>
    [Test]
    procedure SwitchKeepsVersionOfOtherOwner;
    /// <summary>Eine Unit im Suchpfad bleibt nach dem Umschalten Projekt-Unit und wird nur einmal gelesen, auch wenn
    /// sie über uses erreicht wird.</summary>
    [Test]
    procedure SwitchedSearchPathUnitStaysProjectUnit;
    /// <summary>Eine nachgeladene Unit, die nach dem Umschalten kein Aufbau erreicht, fällt aus dem Index und wird
    /// bei Bedarf mit den neuen Defines geladen.</summary>
    [Test]
    procedure SwitchDropsUnitsOfUnusedDefines;
    /// <summary>Unit nur im zweiten Projekt: Eine geänderte Datei liest nur dieses neu, in jeder Reihenfolge.</summary>
    [Test]
    procedure ChangeKeepsDefinesOfTheOnlyProject;
    /// <summary>Dasselbe ohne Änderung, wie nach Öffnen und Schließen im Editor.</summary>
    [Test]
    procedure UnchangedNoticeKeepsDefinesOfTheOnlyProject;
    /// <summary>Dasselbe für ungespeicherten Text, auch beim zweiten Tippen und nach dem Schließen ohne Speichern.
    /// </summary>
    [Test]
    procedure TypedTextKeepsDefinesOfTheOnlyProject;
    /// <summary>Unit in beiden Projekten: Nach Änderung und Tippen gilt der kleinste Schlüssel, in jeder
    /// Reihenfolge.</summary>
    [Test]
    procedure SharedUnitKeepsSmallestDefinesAfterChange;
    /// <summary>Über uses erreichte Unit, die keinem Projekt gehört: Es bleibt bei den Defines, mit denen sie gelesen
    /// wurde, auch nach mehrmaligem Tippen.</summary>
    [Test]
    procedure ReachedUnitKeepsItsDefines;
    /// <summary>Geänderte Include-Datei: Die einbindende Unit liest nur ihr Projekt neu.</summary>
    [Test]
    procedure ChangedIncludeKeepsDefinesOfTheOnlyProject;
    /// <summary>Eine gelöschte Datei fällt aus dem Index, auch wenn nur ein Projekt ohne sie davon erfährt.</summary>
    [Test]
    procedure DeletedFileLeavesIndex;
    /// <summary>Ungespeicherter Text, der während des Aufbaus dazukommt, gelangt nicht in den Cache: Der nächste Start
    /// zeigt den Stand der Datei.</summary>
    [Test]
    procedure TypedTextStaysOutOfCache;
  end;

implementation

uses
  Atlas.Tests.Files,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Cache;

const
  cShared = 'unit Shared;'#10'interface'#10'uses Common;'#10 +
    '{$IFDEF WIN32}procedure Nur32;{$ENDIF}'#10'{$IFDEF WIN64}procedure Nur64;{$ENDIF}'#10 +
    'implementation'#10'end.';
  cSharedFile = 'C:\G\Shared.pas';
  cAppFile = 'C:\G\App.pas';
  /// <summary>Ungespeicherter Stand von Shared.pas mit einer Routine mehr.</summary>
  cTyped = 'unit Shared;'#10'interface'#10'uses Common;'#10 +
    '{$IFDEF WIN32}procedure Nur32;{$ENDIF}'#10'{$IFDEF WIN64}procedure Nur64;{$ENDIF}'#10 +
    'procedure Getippt;'#10'implementation'#10'end.';
  /// <summary>Unit der Bibliothek mit einem Zweig je Plattform.</summary>
  cCommon = 'unit Common;'#10'interface'#10'{$IFDEF WIN32}procedure Common32;{$ENDIF}'#10 +
    '{$IFDEF WIN64}procedure Common64;{$ENDIF}'#10'implementation'#10'end.';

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
  FBuilders := TObjectList<TIndexBuilder>.Create(True);
  FServices := TObjectList<TIndexService>.Create(True);
  FFiles := TMemoryIndexFileSystem.Create;
  FFileSystem := FFiles;
  FFiles.Put('C:\G\Shared.pas', cShared, 1);
  FFiles.Put('C:\G\App.pas', 'unit App;'#10'interface'#10'uses Shared;'#10'implementation'#10'end.', 1);
  FFiles.Put('C:\Lib\Shared.pas', cShared, 1);
  FFiles.Put('C:\Lib\Common.pas', 'unit Common;'#10'interface'#10'implementation'#10'end.', 1);
end;

procedure TIndexGroupDefinesTests.TearDown;
begin
  FreeAndNil(FBuilders);
  FreeAndNil(FServices);
  FIndex := nil;
  FFileSystem := nil;
end;

procedure TIndexGroupDefinesTests.NewGroup;
begin
  FBuilders.Clear;
  FServices.Clear;
  FIndex := TSymbolIndex.Create;
end;

function TIndexGroupDefinesTests.ParsedWith(const AFiles, ADefines: TArray<string>): Integer;
var
  mBuilder: TIndexBuilder;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ADefines, ResolveLib);
  FBuilders.Add(mBuilder);
  Result := mBuilder.Build(AFiles, nil, nil, nil, nil, nil).Parsed;
end;

function TIndexGroupDefinesTests.AfterBuilds(const AFiles, AFirst, ASecond: TArray<string>;
  const AFileName: string): string;
var
  mUnit: TUnitIndex;
begin
  NewGroup;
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
  FServices.Add(mService);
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
  // Der Dienst lebt weiter; seine Rückrufe halten sonst den Rahmen dieser Routine.
  mService.OnFinished := nil;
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
  FServices.Add(mService);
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
  // Der Dienst lebt weiter; seine Rückrufe halten sonst den Rahmen dieser Routine.
  mService.OnFinished := nil;
  mService.OnProjectReady := nil;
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
  NewGroup;
  ParsedWith(['C:\G\Shared.pas'], ['WIN64']);
  Assert.AreEqual(0, ParsedWith(['C:\G\Shared.pas'], ['WIN64']), 'gleiche Defines');
  Assert.AreEqual(0, ParsedWith(['C:\G\Shared.pas'], ['WIN64', 'DEBUG']), 'größerer Schlüssel: Fassung bleibt');
  Assert.AreEqual(2, ParsedWith(['C:\G\Shared.pas'], ['WIN32']), 'kleinerer Schlüssel: Unit und erreichte Unit neu');
end;

procedure TIndexGroupDefinesTests.SearchCacheKeepsDefinesOfWriter;
const
  cSearch = 'C:\Cache3983\Suche1.idx';
begin
  NewGroup;
  Assert.AreEqual(2, ServiceParsed(['WIN64'], cSearch), 'erster Aufbau liest App und Shared');
  NewGroup;
  Assert.AreEqual(0, ServiceParsed(['WIN64'], cSearch), 'gleiche Defines: Shared aus dem Suchpfad-Cache');
  Assert.AreEqual('WIN64:Nur64', SharedText);
  NewGroup;
  Assert.AreEqual(2, ServiceParsed(['WIN32'], cSearch), 'andere Defines: App und Shared neu');
  Assert.AreEqual('WIN32:Nur32', SharedText);
end;

procedure TIndexGroupDefinesTests.WritesOnlyUnitsOfOwnDefines;
const
  cSearch32 = 'C:\Cache3983\Suche32.idx';
  cSearch64 = 'C:\Cache3983\Suche64.idx';
begin
  // Gemeinsamer Index wie in einer Gruppe: WIN32 verdrängt die Fassung von WIN64 (#3983, Supersedes).
  NewGroup;
  ServiceParsed(['WIN32'], cSearch32);
  ServiceParsed(['WIN64'], cSearch64);
  Assert.AreEqual('WIN32:Nur32', SharedText);
  Assert.AreEqual('', SharedKeysIn(FFileSystem, cSearch64), 'Fassung von WIN32 nicht im Cache von WIN64');
  // Ein Projekt mit WIN64 allein ersetzt im Cache die Fassung anderer Defines durch seine.
  NewGroup;
  ServiceParsed(['WIN64'], cSearch32);
  Assert.AreEqual('WIN64', SharedKeysIn(FFileSystem, cSearch32), 'eigene Fassung ersetzt die fremde');
end;

procedure TIndexGroupDefinesTests.ProjectCacheKeepsOwnVersion;
begin
  NewGroup;
  Assert.AreEqual(2, ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil), 'erster Aufbau');
  ProjectParsed(['WIN32'], ['C:\G\Shared.pas'], nil);
  Assert.AreEqual('WIN32:Nur32', SharedText);
  Assert.AreEqual(0, ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil), 'gleicher Prozess');
  Assert.AreEqual('WIN64', SharedKeysIn(FFileSystem, ProjectCacheOf(['WIN64'])));
  NewGroup;
  Assert.AreEqual(0, ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil), 'nächster Start');
  Assert.AreEqual('WIN64:Nur64', SharedText);
end;

procedure TIndexGroupDefinesTests.ProjectCacheKeepsVersionOfThisBuild;
begin
  NewGroup;
  ProjectParsed(['WIN64'], ['C:\G\Shared.pas'],
    procedure
    begin
      BuildInGroup(['C:\G\Shared.pas'], nil, ['WIN32']);
    end);
  Assert.AreEqual('WIN32:Nur32', SharedText);
  NewGroup;
  Assert.AreEqual(0, ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil), 'nächster Start');
end;

procedure TIndexGroupDefinesTests.ProjectCacheDropsOutdatedVersion;
begin
  NewGroup;
  ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil);
  FFiles.Put('C:\G\Shared.pas', cShared + #10, 2);
  ProjectParsed(['WIN32'], ['C:\G\Shared.pas'], nil);
  ProjectParsed(['WIN64'], ['C:\G\Shared.pas'], nil);
  Assert.AreEqual('', SharedKeysIn(FFileSystem, ProjectCacheOf(['WIN64'])), 'Datei geändert');
  NewGroup;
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
  FBuilders.Add(mBuilder);
  mBuilder.Build(AFiles, ASearchFiles, nil, nil, nil, nil);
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
  NewGroup;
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
  // Die anonyme Methode oben fängt mSecond ein, und mSecond hält denselben Rahmen: ohne nil käme er nie frei.
  mSecond := nil;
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

{ TIndexGroupOwnerTests }

procedure TIndexGroupOwnerTests.Setup;
begin
  FFiles := TMemoryIndexFileSystem.Create;
  FFileSystem := FFiles;
  FFiles.Put(cSharedFile, cShared, 1);
  FFiles.Put(cAppFile, 'unit App;'#10'interface'#10'uses Shared;'#10'implementation'#10'end.', 1);
  FFiles.Put('C:\G\Other.pas', 'unit Other;'#10'interface'#10'implementation'#10'end.', 1);
  FFiles.Put('C:\Lib\Common.pas', cCommon, 1);
  FFiles.Put('C:\Lib\Extra.pas', StringReplace(cCommon, 'Common', 'Extra', [rfReplaceAll]), 1);
  FIndex := TSymbolIndex.Create;
  FFirst := TIndexService.Create(FIndex, FFileSystem);
  FSecond := TIndexService.Create(FIndex, FFileSystem);
end;

procedure TIndexGroupOwnerTests.TearDown;
begin
  FreeAndNil(FSecond);
  FreeAndNil(FFirst);
  FIndex := nil;
  FFileSystem := nil;
end;

function TIndexGroupOwnerTests.RequestOf(const AFiles, ADefines: TArray<string>): TIndexRequest;
begin
  Result := Default(TIndexRequest);
  Result.Files := AFiles;
  Result.Defines := ADefines;
  Result.CacheFile := ProjectCacheOf(ADefines);
  Result.ResolveUnit := ResolveGroup;
end;

procedure TIndexGroupOwnerTests.Build(AService: TIndexService; const AFiles, ADefines: TArray<string>);
begin
  AService.Start(RequestOf(AFiles, ADefines));
  AService.WaitFor;
end;

procedure TIndexGroupOwnerTests.BuildGroup(const AFirst, ASecond: TArray<string>);
begin
  Build(FFirst, AFirst, ['WIN32']);
  Build(FSecond, ASecond, ['WIN64']);
end;

procedure TIndexGroupOwnerTests.NotifyShared(ASecondFirst: Boolean);
var
  mChanges: TArray<TFileChange>;
begin
  mChanges := TArray<TFileChange>.Create(TFileChange.Create(cSharedFile, TFileChangeKind.Changed));
  if ASecondFirst then
  begin
    FSecond.ApplyChanges(mChanges);
  end;
  FFirst.ApplyChanges(mChanges);
  if not ASecondFirst then
  begin
    FSecond.ApplyChanges(mChanges);
  end;
end;

procedure TIndexGroupOwnerTests.TypeShared(const AText: string; ASecondFirst: Boolean);
begin
  if ASecondFirst then
  begin
    FSecond.ApplyText(cSharedFile, AText);
  end;
  FFirst.ApplyText(cSharedFile, AText);
  if not ASecondFirst then
  begin
    FSecond.ApplyText(cSharedFile, AText);
  end;
end;

function TIndexGroupOwnerTests.TextOf(const AFileName: string): string;
var
  mUnit: TUnitIndex;
begin
  Result := '';
  if FIndex.FindFile(AFileName, mUnit) then
  begin
    Result := UnitText(mUnit);
  end;
end;

procedure TIndexGroupOwnerTests.SwitchedProjectReadsItsUnitsAgain;
begin
  Build(FFirst, [cSharedFile], ['WIN32']);
  Assert.AreEqual('WIN32:Nur32', TextOf(cSharedFile));
  Assert.AreEqual('WIN32:Common32', TextOf('C:\Lib\Common.pas'));
  Build(FFirst, [cSharedFile], ['WIN64']);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile), 'größerer Schlüssel');
  Assert.AreEqual('WIN64:Common64', TextOf('C:\Lib\Common.pas'), 'über uses erreicht');
  Build(FFirst, [cSharedFile], ['WIN32']);
  Assert.AreEqual('WIN32:Nur32', TextOf(cSharedFile), 'zurück');
  Assert.AreEqual('WIN32:Common32', TextOf('C:\Lib\Common.pas'), 'über uses erreicht, zurück');
end;

procedure TIndexGroupOwnerTests.SwitchedProjectIgnoresKeysOfForeignProjects;
begin
  Build(FSecond, ['C:\G\Other.pas'], ['WIN32']);
  Build(FFirst, [cSharedFile], ['WIN32']);
  Build(FFirst, [cSharedFile], ['WIN64']);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile));
end;

procedure TIndexGroupOwnerTests.SwitchKeepsVersionOfOtherOwner;
begin
  Build(FSecond, [cSharedFile], ['WIN32']);
  Build(FFirst, [cSharedFile], ['WIN32']);
  Build(FFirst, [cSharedFile], ['WIN64']);
  Assert.AreEqual('WIN32:Nur32', TextOf(cSharedFile));
end;

procedure TIndexGroupOwnerTests.SwitchedSearchPathUnitStaysProjectUnit;
var
  mBuilder: TIndexBuilder;
  mUnit: TUnitIndex;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ['WIN32'], ResolveGroup);
  try
    mBuilder.Build([cAppFile], [cSharedFile], nil, nil, nil, nil);
  finally
    mBuilder.Free;
  end;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ['WIN64'], ResolveGroup);
  try
    Assert.AreEqual(3, mBuilder.Build([cAppFile], [cSharedFile], nil, nil, nil, nil).Parsed,
      'App, Shared und Common je einmal');
  finally
    mBuilder.Free;
  end;
  Assert.IsTrue(FIndex.FindFile(cSharedFile, mUnit));
  Assert.AreEqual('WIN64:Nur64', UnitText(mUnit));
  Assert.IsFalse(mUnit.Library_, 'bleibt Projekt-Unit');
end;

procedure TIndexGroupOwnerTests.SwitchDropsUnitsOfUnusedDefines;
begin
  Build(FFirst, [cSharedFile], ['WIN32']);
  Assert.IsTrue(FFirst.EnsureUnit('Extra'));
  Assert.AreEqual('WIN32:Extra32', TextOf('C:\Lib\Extra.pas'));
  Build(FFirst, [cSharedFile], ['WIN64']);
  Assert.AreEqual('', TextOf('C:\Lib\Extra.pas'), 'alte Zweige');
  Assert.IsTrue(FFirst.EnsureUnit('Extra'));
  Assert.AreEqual('WIN64:Extra64', TextOf('C:\Lib\Extra.pas'));
end;

procedure TIndexGroupOwnerTests.ChangeKeepsDefinesOfTheOnlyProject;
begin
  BuildGroup([cAppFile], [cSharedFile]);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile), 'nach dem Aufbau');
  FFiles.Put(cSharedFile, cShared + #10'// neu', 2);
  NotifyShared(False);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile));
  FFiles.Put(cSharedFile, cShared + #10'// noch neuer', 3);
  NotifyShared(True);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile), 'andere Reihenfolge');
end;

procedure TIndexGroupOwnerTests.UnchangedNoticeKeepsDefinesOfTheOnlyProject;
begin
  BuildGroup([cAppFile], [cSharedFile]);
  NotifyShared(False);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile));
  NotifyShared(True);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile), 'andere Reihenfolge');
end;

procedure TIndexGroupOwnerTests.TypedTextKeepsDefinesOfTheOnlyProject;
begin
  BuildGroup([cAppFile], [cSharedFile]);
  TypeShared(cTyped, False);
  Assert.AreEqual('WIN64:Nur64 Getippt', TextOf(cSharedFile));
  TypeShared(cTyped + #10'// mehr', True);
  Assert.AreEqual('WIN64:Nur64 Getippt', TextOf(cSharedFile), 'zweites Tippen');
  NotifyShared(False);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile), 'ohne Speichern geschlossen');
end;

procedure TIndexGroupOwnerTests.SharedUnitKeepsSmallestDefinesAfterChange;
begin
  BuildGroup([cSharedFile], [cSharedFile]);
  FFiles.Put(cSharedFile, cShared + #10'// neu', 2);
  NotifyShared(False);
  Assert.AreEqual('WIN32:Nur32', TextOf(cSharedFile), 'Änderung');
  FFiles.Put(cSharedFile, cShared + #10'// noch neuer', 3);
  NotifyShared(True);
  Assert.AreEqual('WIN32:Nur32', TextOf(cSharedFile), 'Änderung, andere Reihenfolge');
  TypeShared(cTyped, False);
  Assert.AreEqual('WIN32:Nur32 Getippt', TextOf(cSharedFile), 'getippt');
  TypeShared(cTyped + #10'// mehr', True);
  Assert.AreEqual('WIN32:Nur32 Getippt', TextOf(cSharedFile), 'getippt, andere Reihenfolge');
  NotifyShared(True);
  Assert.AreEqual('WIN32:Nur32', TextOf(cSharedFile), 'ohne Speichern geschlossen');
end;

procedure TIndexGroupOwnerTests.ReachedUnitKeepsItsDefines;
begin
  // Shared.pas gehört keinem der beiden; nur das zweite Projekt erreicht sie.
  Build(FSecond, [cAppFile], ['WIN64']);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile), 'nach dem Aufbau');
  Build(FFirst, ['C:\G\Other.pas'], ['WIN65']);
  FFirst.ApplyText(cSharedFile, cTyped);
  FSecond.ApplyText(cSharedFile, cTyped);
  Assert.AreEqual('WIN64:Nur64 Getippt', TextOf(cSharedFile));
  FFirst.ApplyText(cSharedFile, cTyped + #10'// mehr');
  FSecond.ApplyText(cSharedFile, cTyped + #10'// mehr');
  Assert.AreEqual('WIN64:Nur64 Getippt', TextOf(cSharedFile), 'zweites Tippen');
end;

procedure TIndexGroupOwnerTests.ChangedIncludeKeepsDefinesOfTheOnlyProject;
var
  mChanges: TArray<TFileChange>;
  mInclude: string;
begin
  mInclude := TTestData.Native('C:\G\Schalter.inc');
  FFiles.Put(mInclude, '', 1);
  FFiles.Put(cSharedFile, StringReplace(cShared, 'uses Common;', '{$I ' + mInclude + '}', []), 1);
  BuildGroup(['C:\G\Other.pas'], [cSharedFile]);
  Assert.AreEqual('WIN64:Nur64', TextOf(cSharedFile), 'nach dem Aufbau');
  FFiles.Put(mInclude, 'procedure AusInclude;', 2);
  mChanges := TArray<TFileChange>.Create(TFileChange.Create(mInclude, TFileChangeKind.Changed));
  FFirst.ApplyChanges(mChanges);
  FSecond.ApplyChanges(mChanges);
  Assert.AreEqual('WIN64:Nur64 AusInclude', TextOf(cSharedFile));
end;

procedure TIndexGroupOwnerTests.DeletedFileLeavesIndex;
begin
  BuildGroup([cAppFile], [cSharedFile]);
  FFiles.Delete(cSharedFile);
  FFirst.ApplyChanges(TArray<TFileChange>.Create(TFileChange.Create(cSharedFile, TFileChangeKind.Deleted)));
  Assert.AreEqual('', TextOf(cSharedFile));
end;

procedure TIndexGroupOwnerTests.TypedTextStaysOutOfCache;
var
  mRequest: TIndexRequest;
begin
  FFirst.OnProjectReady :=
    procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
    begin
      FFirst.ApplyText(cSharedFile, cTyped);
    end;
  mRequest := RequestOf([cSharedFile], ['WIN32']);
  // Eine neu gelesene Unit nach der Projektstufe, damit der Aufbau den Cache am Ende noch einmal schreibt.
  mRequest.SearchFiles := ['C:\G\Other.pas'];
  FFirst.Start(mRequest);
  FFirst.WaitFor;
  FFirst.OnProjectReady := nil;
  Assert.AreEqual('WIN32:Nur32 Getippt', TextOf(cSharedFile), 'im Index');
  FreeAndNil(FFirst);
  FIndex := TSymbolIndex.Create;
  FFirst := TIndexService.Create(FIndex, FFileSystem);
  Build(FFirst, [cSharedFile], ['WIN32']);
  Assert.AreEqual('WIN32:Nur32', TextOf(cSharedFile), 'nächster Start');
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexGroupDefinesTests);
  TDUnitX.RegisterTestFixture(TIndexGroupOwnerTests);

end.
