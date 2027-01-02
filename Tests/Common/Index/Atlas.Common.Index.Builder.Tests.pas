unit Atlas.Common.Index.Builder.Tests;

// Tests des Index-Aufbaus (TIndexBuilder, TIndexService) und der gemeinsamen Caches einer Projektgruppe.
// Dateisystem im Speicher und Unit A aus Atlas.Common.Index.Tests.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Builder,
  Atlas.Common.Index.Tests;

type
  [TestFixture]
  TIndexBuilderTests = class
  private
    FFiles: TMemoryIndexFileSystem;
    FFileSystem: IIndexFileSystem;
    FIndex: ISymbolIndex;
    function Resolve(const AUnitName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IndexesProjectAndReferencedUnits;
    [Test]
    procedure ReusesCacheWithoutReading;
    [Test]
    procedure ReparsesChangedFiles;
    [Test]
    procedure ReportsProgressAndCancels;
    [Test]
    procedure EnsureUnitIndexesOnDemand;
    [Test]
    procedure AppliesExternalChanges;
    [Test]
    procedure AppliesUnsavedTextOfKnownUnits;
    /// <summary>{$IF Declared(X)} beim Lesen der Units fragt den Rückruf des Aufbaus, nicht einen gemeinsamen.
    /// </summary>
    [Test]
    procedure DeclaredOfTheBuilderSelectsBranches;
    [Test]
    procedure ChangedIncludeReindexesUnit;
    [Test]
    procedure CachedIncludeUnitReusedUntilIncludeChanges;
    [Test]
    procedure DecodesOnlyUsedCacheEntries;
    [Test]
    procedure CompactLibraryCacheReusedUnderBudget;
    [Test]
    procedure ReleaseCacheDropsEntries;
    [Test]
    procedure ServiceBuildsInBackgroundAndWritesCache;
    [Test]
    procedure EnsureUnitDoesNotWaitForOtherRequests;
    /// <summary>#1236: Fragen mehrere Threads dieselbe Unit gleichzeitig an, liest und parst sie nur einer.</summary>
    [Test]
    procedure ConcurrentEnsureUnitParsesOnce;
    [Test]
    procedure ReadOnlyServiceWaitsForOtherWriter;
    [Test]
    procedure ServiceSharesLibraryCache;
    /// <summary>Ergänzt ein anderer Schreiber den Bibliotheks-Cache, nachdem dieser Aufbau ihn gelesen hat,
    /// bleiben dessen Units erhalten.</summary>
    [Test]
    procedure ServiceKeepsLibraryUnitsOfOtherWriters;
    /// <summary>Hält ein anderer die Schreibsperre des Bibliotheks-Caches, wartet der Aufbau darauf.</summary>
    [Test]
    procedure ServiceWaitsForLibraryWriteLock;
    /// <summary>Ein nicht geschriebener Cache wird gemeldet statt verschluckt.</summary>
    [Test]
    procedure ServiceReportsUnwrittenCache;
    /// <summary>Speicher (3 GB bei acht Projekten): Projekte, die zusammen aufbauen, schreiben
    /// den gemeinsamen Bibliotheks-Cache nur einmal, statt jedes für sich gegen seinen Startstand.</summary>
    [Test]
    [IgnoreMemoryLeaks]
    procedure ConcurrentServicesWriteLibraryCacheOnce;
    /// <summary>Diagnoselog nennt, warum Units nicht aus dem Cache kamen .</summary>
    [Test]
    procedure CountsWhyUnitsWereParsed;
    [Test]
    procedure ReadOnlyServiceStopsWaitingAfterLimit;
    [Test]
    procedure IndexesSearchAndLibraryStages;
    [Test]
    procedure ReportsProjectStageBeforeSearchPaths;
    [Test]
    procedure SkipsUnitIndexedUnderOtherName;
    /// <summary>Gleichnamige Units: die Projektdatei (in-Pfad der dpr) gilt, nicht die zuletzt gelesene.</summary>
    [Test]
    procedure ProjectUnitWinsOverSameNamedSearchUnit;
    [Test]
    procedure ReadsInstallationUnitsWithoutProjectDefines;
    [Test]
    procedure ServiceWritesCacheAfterProjectStage;
    /// <summary>Fehler im Aufbau gehen genau einmal an OnError.</summary>
    [Test]
    procedure ServiceReportsCacheWriteFailureOnce;
    [Test]
    procedure ServiceReportsCacheReadFailure;
    [Test]
    procedure ServiceSurvivesFailingErrorHandler;
    /// <summary>#874: Ein neuer Start wartet nicht auf den alten Aufbau; der neue beginnt erst nach dessen
    /// Ende, Prepare läuft dann im Index-Thread.</summary>
    [Test]
    procedure RestartDoesNotWaitForRunningBuild;
    /// <summary>Scheitert das frühe Schreiben des Projekt-Caches, holt das Ende des Aufbaus es nach (#4631).</summary>
    [Test]
    procedure RefusedProjectCacheIsWrittenLater;
  end;

  /// <summary>Speicher bei Projektgruppen: gemeinsamer Suchpfad-Cache und keine doppelte
  /// Übernahme. Eigene Klasse neben TIndexBuilderTests, deren Dateien sie über PutBuilderFiles teilt.</summary>
  [TestFixture]
  TIndexGroupCacheTests = class
  private
    FFileSystem: IIndexFileSystem;
    FIndex: ISymbolIndex;
    // Projekte der Gruppe aus Parsed: Sie bleiben angemeldet, damit ihre Defines weiter gelten.
    FBuilders: TObjectList<TIndexBuilder>;
    function Resolve(const AUnitName: string): string;
    /// <summary>Neu gelesene Units eines Aufbaus von P, A und F mit ADefines.</summary>
    function Parsed(const ADefines: TArray<string>): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Speicher: Suchpfad-Units stehen in einem gemeinsamen Cache statt im Cache
    /// jedes Projekts; ein zweites Projekt mit denselben Suchpfaden liest sie von dort.</summary>
    [Test]
    procedure ServiceSharesSearchPathCache;
    /// <summary>Speicher: Units aus dem Bibliothekspfad außerhalb der Delphi-Installation (Komponenten, Firmencode)
    /// stehen in einem gemeinsamen Cache statt im Cache jedes Projekts. Sonst schrieb jedes Projekt einer Gruppe
    /// alle diese Units der ganzen Gruppe in seinen Cache und hielt sie bis zum Ende seines Aufbaus im Speicher.
    /// </summary>
    [Test]
    procedure ServiceSharesLibraryPathCache;
    /// <summary>Speicher: Ein weiteres Projekt der Gruppe übernimmt Units, die mit gleichem
    /// Stand und gleichen oder ordinal kleineren Defines schon im Index stehen, nicht noch einmal (#3983).</summary>
    [Test]
    procedure BuilderSkipsUnitsAlreadyIndexed;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  Atlas.Tests.Files,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Internals.Memory,
  Atlas.Common.Index.Cache,
  Atlas.Common.Index.Internals.ActiveProjects,
  Atlas.Common.Index.Service;

/// <summary>Kurzform von TTestData.Native.</summary>
function Native(const AWindowsPath: string): string;
begin
  Result := TTestData.Native(AWindowsPath);
end;

/// <summary>Projekt P mit A und die Bibliothek B bis F der Index-Aufbau-Tests.</summary>
procedure PutBuilderFiles(AFiles: TMemoryIndexFileSystem);
begin
  AFiles.Put(Native('C:\P\P.dpr'), 'program P;'#10'uses A in ''A.pas'';'#10'begin end.', 1);
  AFiles.Put(Native('C:\P\A.pas'), cUnitA, 1);
  AFiles.Put(Native('C:\Lib\B.pas'), 'unit B;'#10'interface'#10'uses D;'#10'type TB = class end;'#10 +
    'implementation'#10'uses E;'#10'end.', 1);
  AFiles.Put(Native('C:\Lib\C.pas'), 'unit C;'#10'interface'#10'implementation'#10'end.', 1);
  AFiles.Put(Native('C:\Lib\D.pas'), 'unit D;'#10'interface'#10'implementation'#10'end.', 1);
  AFiles.Put(Native('C:\Lib\E.pas'), 'unit E;'#10'interface'#10'implementation'#10'end.', 1);
  AFiles.Put(Native('C:\Lib\F.pas'), 'unit F;'#10'interface'#10'type TF = class end;'#10'implementation'#10'end.', 1);
end;

/// <summary>Units der Tests liegen unter C:\Lib; System.SysUtils gibt es nicht.</summary>
function ResolveLibraryUnit(const AUnitName: string): string;
begin
  if SameText(AUnitName, 'System.SysUtils') then
  begin
    Result := '';
  end
  else
  begin
    Result := Native('C:\Lib\') + AUnitName + '.pas';
  end;
end;

/// <summary>Namen der Units im Cache AData, groß geschrieben und sortiert, mit Komma getrennt.</summary>
function CachedNames(const AData: TBytes): string;
var
  mNames: TStringList;
  mUnitIndex: TUnitIndex;
begin
  mNames := TStringList.Create;
  try
    for mUnitIndex in TIndexCache.Deserialize(AData) do
    begin
      mNames.Add(UpperCase(ExtractFileName(mUnitIndex.FileName)));
    end;
    mNames.Sort;
    Result := mNames.CommaText;
  finally
    mNames.Free;
  end;
end;

/// <summary>Startet R mit AFirst und Q mit ASecond auf denselben Bibliotheks-Cache.</summary>
procedure StartTwoProjects(AFirst, ASecond: TIndexService; const AResolve: TUnitFileResolver);
var
  mRequest: TIndexRequest;
begin
  mRequest := Default(TIndexRequest);
  mRequest.ResolveUnit := AResolve;
  mRequest.LibraryCacheFile := Native('C:\Cache\bibliothek.json');
  mRequest.Files := [Native('C:\P\R.dpr')];
  mRequest.CacheFile := Native('C:\Cache\r.json');
  AFirst.Start(mRequest);
  mRequest.Files := [Native('C:\Q\Q.dpr')];
  mRequest.CacheFile := Native('C:\Cache\q.json');
  mRequest.Priority := 1;
  ASecond.Start(mRequest);
end;

/// <summary>Wartet, bis ACounter nicht mehr 0 ist, höchstens ATimeoutMs.</summary>
procedure WaitWhileZero(var ACounter: Integer; ATimeoutMs: Int64);
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  while (TInterlocked.CompareExchange(ACounter, 0, 0) = 0) and (mWatch.ElapsedMilliseconds < ATimeoutMs) do
  begin
    TThread.Sleep(10);
  end;
end;

{ TIndexBuilderTests }

function TIndexBuilderTests.Resolve(const AUnitName: string): string;
begin
  Result := ResolveLibraryUnit(AUnitName);
end;

/// <summary>Defines wie vom Server, der immer mindestens die des Compilers nennt. Ohne Defines hat eine Unit keinen
/// Schlüssel und wird immer neu gelesen.</summary>
function ServerDefines: TArray<string>;
begin
  Result := ['MSWINDOWS'];
end;

procedure TIndexBuilderTests.Setup;
begin
  FFiles := TMemoryIndexFileSystem.Create;
  FFileSystem := FFiles;
  PutBuilderFiles(FFiles);
  FIndex := TSymbolIndex.Create;
end;

procedure TIndexBuilderTests.TearDown;
begin
  FIndex := nil;
  FFileSystem := nil;
end;

procedure TIndexBuilderTests.IndexesProjectAndReferencedUnits;
var
  mBuilder: TIndexBuilder;
  mBuildResult: TIndexBuildResult;
  U: TUnitIndex;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuildResult := mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  // P, A aus dem Projekt; B und C aus den uses von A; D aus dem interface von B.
  // E steht nur im implementation-Teil von B und bleibt draußen, F wird nie referenziert.
  Assert.AreEqual(5, mBuildResult.Parsed);
  Assert.IsTrue(FIndex.FindUnit('B', U));
  Assert.IsTrue(FIndex.FindUnit('C', U));
  Assert.IsTrue(FIndex.FindUnit('D', U));
  Assert.IsFalse(FIndex.FindUnit('E', U));
  Assert.IsFalse(FIndex.FindUnit('F', U));
end;

procedure TIndexBuilderTests.ReusesCacheWithoutReading;
var
  mBuilder: TIndexBuilder;
  mCache: TArray<TUnitIndex>;
  mBuildResult: TIndexBuildResult;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  mCache := TIndexCache.Deserialize(TIndexCache.Serialize(FIndex.Units));
  FIndex := TSymbolIndex.Create;
  FFiles.Reads := 0;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.UseCache(mCache);
    mBuildResult := mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(0, mBuildResult.Parsed);
  Assert.AreEqual(5, mBuildResult.FromCache);
  Assert.AreEqual(0, FFiles.Reads);
  Assert.AreEqual(5, FIndex.UnitCount);
end;

procedure TIndexBuilderTests.ReparsesChangedFiles;
var
  mBuilder: TIndexBuilder;
  mCache: TArray<TUnitIndex>;
  mBuildResult: TIndexBuildResult;
  mFound: TArray<TSymbolLocation>;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.Build([Native('C:\Lib\C.pas'), Native('C:\Lib\D.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  mCache := FIndex.Units;
  // C: neuer Zeitstempel, gleicher Inhalt → aus dem Cache. D: neuer Inhalt → neu einlesen.
  FFiles.Put(Native('C:\Lib\C.pas'), 'unit C;'#10'interface'#10'implementation'#10'end.', 2);
  FFiles.Put(Native('C:\Lib\D.pas'), 'unit D;'#10'interface'#10'type TNeu = class end;'#10'implementation'#10'end.', 2);
  FIndex := TSymbolIndex.Create;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.UseCache(mCache);
    mBuildResult := mBuilder.Build([Native('C:\Lib\C.pas'), Native('C:\Lib\D.pas'), Native('C:\Lib\Fehlt.pas')],
      nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(1, mBuildResult.Parsed);
  Assert.AreEqual(1, mBuildResult.FromCache);
  Assert.AreEqual(1, mBuildResult.Missing);
  mFound := FIndex.FindSymbols('TNeu');
  Assert.AreEqual<NativeInt>(1, Length(mFound));
end;

procedure TIndexBuilderTests.ReportsProgressAndCancels;
var
  mBuilder: TIndexBuilder;
  mEvents: TList<TIndexProgressKind>;
  mBuildResult: TIndexBuildResult;
begin
  mEvents := nil;
  mBuilder := nil;
  try
    mEvents := TList<TIndexProgressKind>.Create;
    mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
    mBuildResult := mBuilder.Build([Native('C:\P\A.pas'), Native('C:\Lib\C.pas')],
      procedure(AKind: TIndexProgressKind; const AMessage: string; APercent: Integer)
      begin
        mEvents.Add(AKind);
      end,
      function: Boolean
      begin
        // Nach der ersten Datei abbrechen.
        Result := FIndex.UnitCount >= 1;
      end);
    Assert.IsTrue(mBuildResult.Cancelled);
    Assert.AreEqual(1, FIndex.UnitCount);
    Assert.AreEqual<TIndexProgressKind>(TIndexProgressKind.Started, mEvents.First);
    Assert.AreEqual<TIndexProgressKind>(TIndexProgressKind.Finished, mEvents.Last);
  finally
    mBuilder.Free;
    mEvents.Free;
  end;
end;

procedure TIndexBuilderTests.EnsureUnitIndexesOnDemand;
var
  mBuilder: TIndexBuilder;
  U: TUnitIndex;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    Assert.IsTrue(mBuilder.EnsureUnit('F'));
    Assert.IsTrue(FIndex.FindUnit('F', U));
    Assert.IsFalse(mBuilder.EnsureUnit('GibtEsNicht'));
    Assert.IsFalse(mBuilder.EnsureUnit('System.SysUtils'));
  finally
    mBuilder.Free;
  end;
end;

procedure TIndexBuilderTests.AppliesExternalChanges;
var
  mBuilder: TIndexBuilder;
  U: TUnitIndex;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.Build([Native('C:\Lib\C.pas'), Native('C:\Lib\D.pas')], nil, nil);
    Assert.IsFalse(mBuilder.EnsureUnit('G'));
    // D geändert, C gelöscht, G neu angelegt, F unbekannt und unverändert.
    FFiles.Put(Native('C:\Lib\D.pas'), 'unit D;'#10'interface'#10'type TNeu = class end;'#10 +
      'implementation'#10'end.', 2);
    FFiles.Delete(Native('C:\Lib\C.pas'));
    FFiles.Put(Native('C:\Lib\G.pas'), 'unit G;'#10'interface'#10'implementation'#10'end.', 2);
    Assert.AreEqual(2, mBuilder.ApplyChanges([TFileChange.Create(Native('C:\Lib\D.pas'), TFileChangeKind.Changed),
      TFileChange.Create(Native('C:\Lib\C.pas'), TFileChangeKind.Deleted),
      TFileChange.Create(Native('C:\Lib\G.pas'), TFileChangeKind.Created),
      TFileChange.Create(Native('C:\Lib\F.pas'), TFileChangeKind.Changed)]));
    Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('TNeu')));
    Assert.IsFalse(FIndex.FindUnit('C', U));
    Assert.IsFalse(FIndex.FindUnit('F', U));
    // Neue Dateien kommen erst bei Bedarf in den Index, auch wenn die Unit vorher fehlte.
    Assert.IsFalse(FIndex.FindUnit('G', U));
    Assert.IsTrue(mBuilder.EnsureUnit('G'));
  finally
    mBuilder.Free;
  end;
end;

procedure TIndexBuilderTests.AppliesUnsavedTextOfKnownUnits;
var
  mBuilder: TIndexBuilder;
  U: TUnitIndex;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.Build([Native('C:\Lib\D.pas')], nil, nil);
    // Getippt, nicht gespeichert: neue Klasse sofort im Index, Datei unverändert.
    Assert.IsTrue(mBuilder.ApplyText(Native('C:\Lib\D.pas'),
      'unit D;'#10'interface'#10'type TGetippt = class end;'#10'implementation'#10'end.'));
    Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('TGetippt')));
    Assert.IsTrue(FIndex.FindUnit('D', U));
    // Gleicher Text: nichts zu tun; unbekannte Datei: nichts.
    Assert.IsFalse(mBuilder.ApplyText(Native('C:\Lib\D.pas'),
      'unit D;'#10'interface'#10'type TGetippt = class end;'#10'implementation'#10'end.'));
    Assert.IsFalse(mBuilder.ApplyText(Native('C:\Lib\Neu.pas'), 'unit Neu;'#10'interface'#10'implementation'#10'end.'));
    // Schließen ohne Speichern: der Stand der Platte gilt wieder.
    mBuilder.ApplyChanges([TFileChange.Create(Native('C:\Lib\D.pas'), TFileChangeKind.Changed)]);
    Assert.AreEqual<NativeInt>(0, Length(FIndex.FindSymbols('TGetippt')));
  finally
    mBuilder.Free;
  end;
end;

procedure TIndexBuilderTests.DeclaredOfTheBuilderSelectsBranches;
var
  mBuilder: TIndexBuilder;
begin
  FFiles.Put(Native('C:\Lib\G.pas'), 'unit G;'#10'interface'#10'type'#10 +
    '{$IF not Declared(TFoo)}TOhneFoo = class end;{$ELSE}TMitFoo = class end;{$ENDIF}'#10'implementation'#10'end.', 1);
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.Declared :=
      function(const AName: string): Boolean
      begin
        Result := SameText(AName, 'TFoo');
      end;
    mBuilder.Build([Native('C:\Lib\G.pas')], nil, nil);
    Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('TMitFoo')));
    Assert.AreEqual<NativeInt>(0, Length(FIndex.FindSymbols('TOhneFoo')));
  finally
    mBuilder.Free;
  end;
end;

procedure TIndexBuilderTests.ChangedIncludeReindexesUnit;
const
  cUnitText = 'unit H;'#10'interface'#10'{$I %s}'#10 +
    '{$IFDEF NEU}type TMitNeu = class end;{$ELSE}type TOhneNeu = class end;{$ENDIF}'#10'implementation'#10'end.';
var
  mBuilder: TIndexBuilder;
  U: TUnitIndex;
begin
  // #264: $DEFINE aus der .inc wirkt; Änderung an der .inc liest H neu ein.
  FFiles.Put(Native('C:\Inc\Schalter.inc'), '{$DEFINE NEU}', 1);
  FFiles.Put(Native('C:\Lib\H.pas'), Format(cUnitText, [Native('C:\Inc\Schalter.inc')]), 1);
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.Build([Native('C:\Lib\H.pas')], nil, nil);
    Assert.IsTrue(FIndex.FindUnit('H', U));
    Assert.AreEqual<NativeInt>(1, Length(U.Includes));
    Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('TMitNeu')));
    FFiles.Put(Native('C:\Inc\Schalter.inc'), '', 2);
    Assert.AreEqual(1, mBuilder.ApplyChanges([TFileChange.Create(Native('C:\Inc\Schalter.inc'),
      TFileChangeKind.Changed)]));
    Assert.AreEqual<NativeInt>(0, Length(FIndex.FindSymbols('TMitNeu')));
    Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('TOhneNeu')));
  finally
    mBuilder.Free;
  end;
end;

procedure TIndexBuilderTests.CachedIncludeUnitReusedUntilIncludeChanges;
const
  cUnitText = 'unit H;'#10'interface'#10'{$I %s}'#10 +
    '{$IFDEF NEU}type TMitNeu = class end;{$ENDIF}'#10'implementation'#10'end.';
var
  mBuilder: TIndexBuilder;
  mCache: TArray<TUnitIndex>;
  mBuildResult: TIndexBuildResult;
begin
  // #617: Units mit Includes kommen aus dem Cache, solange keine Include-Datei sich ändert.
  FFiles.Put(Native('C:\Inc\Schalter.inc'), '{$DEFINE NEU}', 1);
  FFiles.Put(Native('C:\Lib\H.pas'), Format(cUnitText, [Native('C:\Inc\Schalter.inc')]), 1);
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.Build([Native('C:\Lib\H.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  mCache := TIndexCache.Deserialize(TIndexCache.Serialize(FIndex.Units));
  FIndex := TSymbolIndex.Create;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.UseCache(mCache);
    mBuildResult := mBuilder.Build([Native('C:\Lib\H.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(0, mBuildResult.Parsed);
  Assert.AreEqual(1, mBuildResult.FromCache);
  FFiles.Put(Native('C:\Inc\Schalter.inc'), '', 2);
  FIndex := TSymbolIndex.Create;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.UseCache(mCache);
    mBuildResult := mBuilder.Build([Native('C:\Lib\H.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(1, mBuildResult.Parsed);
  Assert.AreEqual<NativeInt>(0, Length(FIndex.FindSymbols('TMitNeu')));
end;

procedure TIndexBuilderTests.DecodesOnlyUsedCacheEntries;
var
  mBuilder: TIndexBuilder;
  mData: TBytes;
  mEntries: TArray<TIndexCacheEntry>;
  mEntry: TIndexCacheEntry;
  mBuildResult: TIndexBuildResult;
begin
  // #617: Der Builder liest nur die Köpfe und dekodiert die Symbole der Units, die er übernimmt.
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], nil, nil);
    Assert.IsTrue(mBuilder.EnsureUnit('F'));
  finally
    mBuilder.Free;
  end;
  mData := TIndexCache.Serialize(FIndex.Units);
  mEntries := TIndexCache.ReadEntries(mData);
  Assert.AreEqual<NativeInt>(6, Length(mEntries));
  // Den Symbolblock von F nach dem Lesen der Köpfe beschädigen (in der Datei fiele das schon an der
  // Prüfsumme auf, #492); die Einträge teilen sich die Daten.
  for mEntry in mEntries do
  begin
    if SameText(mEntry.Header.UnitName, 'F') then
    begin
      mEntry.Data[mEntry.SymbolOffset] := $FF;
      mEntry.Data[mEntry.SymbolOffset + 1] := $7F;
    end;
  end;
  FIndex := TSymbolIndex.Create;
  FFiles.Reads := 0;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.UseCache(mEntries);
    mBuildResult := mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], nil, nil);
    Assert.AreEqual(0, mBuildResult.Parsed);
    Assert.AreEqual(5, mBuildResult.FromCache);
    Assert.AreEqual(0, FFiles.Reads);
    Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('TB')));
    // F wurde nie gebraucht; erst EnsureUnit stößt auf den beschädigten Block und liest die Datei.
    Assert.IsTrue(mBuilder.EnsureUnit('F'));
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(1, FFiles.Reads);
  Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('TF')));
end;

procedure TIndexBuilderTests.CompactLibraryCacheReusedUnderBudget;
const
  cUnitText = 'unit K;'#10'interface'#10'type TK = class end;'#10'implementation'#10 +
    'procedure Versteckt; begin end;'#10'end.';
var
  mBuilder: TIndexBuilder;
  mCache: TArray<TUnitIndex>;
  mBuildResult: TIndexBuildResult;
begin
  // Bei knappem Budget stehen Bibliotheken kompakt im Cache. Sie werden
  // wiederverwendet, solange ein Budget gilt; ohne Budget braucht es alle Symbole.
  FFiles.Put(Native('C:\Lib\K.pas'), cUnitText, 1);
  FIndex.SetBudget(1);
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.Build(nil, nil, [Native('C:\Lib\K.pas')], nil, nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(1, FIndex.CompactCount);
  mCache := TIndexCache.Deserialize(TIndexCache.Serialize(FIndex.Units));
  Assert.IsTrue(mCache[0].Compact);
  FIndex := TSymbolIndex.Create;
  FIndex.SetBudget(1);
  FFiles.Reads := 0;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.UseCache(mCache);
    mBuildResult := mBuilder.Build(nil, nil, [Native('C:\Lib\K.pas')], nil, nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(0, mBuildResult.Parsed);
  Assert.AreEqual(1, mBuildResult.FromCache);
  Assert.AreEqual(0, FFiles.Reads);
  FIndex := TSymbolIndex.Create;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.UseCache(mCache);
    mBuildResult := mBuilder.Build(nil, nil, [Native('C:\Lib\K.pas')], nil, nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(1, mBuildResult.Parsed, 'ohne Budget neu einlesen');
  Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('Versteckt')));
end;

procedure TIndexBuilderTests.ReleaseCacheDropsEntries;
var
  mBuilder: TIndexBuilder;
  mCache: TArray<TUnitIndex>;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.Build([Native('C:\Lib\C.pas'), Native('C:\Lib\D.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  mCache := FIndex.Units;
  FIndex := TSymbolIndex.Create;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.UseCache(mCache);
    Assert.AreEqual(2, mBuilder.CachedCount);
    mBuilder.Build([Native('C:\Lib\C.pas'), Native('C:\Lib\D.pas')], nil, nil);
    mBuilder.ReleaseCache;
    Assert.AreEqual(0, mBuilder.CachedCount);
    // Später nachgeladene Units liest der Builder aus der Datei.
    Assert.IsTrue(mBuilder.EnsureUnit('C'));
  finally
    mBuilder.Free;
  end;
end;

procedure TIndexBuilderTests.ServiceBuildsInBackgroundAndWritesCache;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mFinished: Boolean;
  mData: TBytes;
begin
  mFinished := False;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        mFinished := True;
      end;
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\index.json');
    mService.Start(mRequest);
    mService.WaitFor;
    Assert.IsTrue(mFinished);
    Assert.AreEqual(5, mService.Index.UnitCount);
    Assert.IsTrue(mService.EnsureUnit('F'));
  finally
    mService.Free;
  end;
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\index.json'), mData));
  Assert.AreEqual<NativeInt>(5, Length(TIndexCache.Deserialize(mData)));
end;

procedure TIndexBuilderTests.EnsureUnitDoesNotWaitForOtherRequests;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mEntered, mRelease: TEvent;
  mOther: TThread;
  mWatch: TStopwatch;
begin
  // #617: Eine Anfrage, die gerade eine Unit sucht und parst, hält die anderen nicht auf.
  mEntered := nil;
  mRelease := nil;
  mService := nil;
  try
    mEntered := TEvent.Create(nil, True, False, '');
    mRelease := TEvent.Create(nil, True, False, '');
    mService := TIndexService.Create(FIndex, FFileSystem);
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit :=
      function(const AUnitName: string): string
      begin
        if SameText(AUnitName, 'Langsam') then
        begin
          mEntered.SetEvent;
          mRelease.WaitFor(5000);
          Exit('');
        end;
        Result := Resolve(AUnitName);
      end;
    mService.Start(mRequest);
    mService.WaitFor;
    mOther := TThread.CreateAnonymousThread(
      procedure
      begin
        mService.EnsureUnit('Langsam');
      end);
    mOther.FreeOnTerminate := False;
    mOther.Start;
    try
      Assert.AreEqual<TWaitResult>(TWaitResult.wrSignaled, mEntered.WaitFor(5000));
      mWatch := TStopwatch.StartNew;
      Assert.IsTrue(mService.EnsureUnit('F'));
      // Mit der alten globalen Sperre hätte F bis zur Freigabe (5 s) gewartet.
      Assert.IsTrue(mWatch.ElapsedMilliseconds < 2000, 'F wartete auf Langsam');
    finally
      mRelease.SetEvent;
      mOther.WaitFor;
      mOther.Free;
    end;
  finally
    mService.Free;
    mRelease.Free;
    mEntered.Free;
  end;
end;

procedure TIndexBuilderTests.ConcurrentEnsureUnitParsesOnce;
const
  cThreads = 4;
var
  mBuilder: TIndexBuilder;
  mThreads: array[0..cThreads - 1] of TThread;
  mIndex: Integer;
  mReadsOfF, mFound: Integer;
  U: TUnitIndex;
begin
  mReadsOfF := 0;
  mFound := 0;
  FFiles.BeforeReadText :=
    procedure(AFileName: string)
    begin
      if SameText(ExtractFileName(AFileName), 'F.pas') then
      begin
        TInterlocked.Increment(mReadsOfF);
        // Lange genug, dass die übrigen Threads währenddessen ankommen.
        Sleep(200);
      end;
    end;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ServerDefines, Resolve);
  try
    for mIndex := 0 to cThreads - 1 do
    begin
      mThreads[mIndex] := TThread.CreateAnonymousThread(
        procedure
        begin
          if mBuilder.EnsureUnit('F') then
          begin
            TInterlocked.Increment(mFound);
          end;
        end);
      mThreads[mIndex].FreeOnTerminate := False;
    end;
    for mIndex := 0 to cThreads - 1 do
    begin
      mThreads[mIndex].Start;
    end;
    for mIndex := 0 to cThreads - 1 do
    begin
      mThreads[mIndex].WaitFor;
      mThreads[mIndex].Free;
    end;
  finally
    mBuilder.Free;
    FFiles.BeforeReadText := nil;
  end;
  Assert.AreEqual(1, mReadsOfF, 'F nur einmal gelesen');
  Assert.AreEqual(cThreads, mFound, 'alle finden F');
  Assert.IsTrue(FIndex.FindUnit('F', U));
end;

procedure TIndexBuilderTests.ReadOnlyServiceWaitsForOtherWriter;
const
  cCacheFile = 'C:\Cache\index.json';
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mBuilder: TIndexBuilder;
  mCacheData: TBytes;
  mBusy: Boolean;
  mWriter: TThread;
begin
  // Stand der anderen Instanz vorbereiten, aber noch nicht schreiben.
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  mCacheData := TIndexCache.Serialize(FIndex.Units);
  FIndex := TSymbolIndex.Create;
  mBusy := True;
  // Die andere Instanz schreibt nach kurzer Zeit ihren Cache und gibt die Sperre frei.
  mWriter := TThread.CreateAnonymousThread(
    procedure
    begin
      TThread.Sleep(300);
      FFiles.WriteBytes(cCacheFile, mCacheData);
      mBusy := False;
    end);
  mWriter.FreeOnTerminate := False;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := cCacheFile;
    mRequest.ReadOnlyCache := True;
    mRequest.CacheBusy :=
      function: Boolean
      begin
        Result := mBusy;
      end;
    mRequest.CacheWaitMs := 10000;
    FFiles.Reads := 0;
    mWriter.Start;
    mService.Start(mRequest);
    mService.WaitFor;
    // Nur der Cache wurde gelesen, keine Quelldatei.
    Assert.AreEqual(1, FFiles.Reads);
    Assert.AreEqual(5, mService.Index.UnitCount);
  finally
    mService.Free;
    mWriter.WaitFor;
    mWriter.Free;
  end;
end;

procedure TIndexBuilderTests.ServiceSharesLibraryCache;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mData: TBytes;
  mFromCache: Integer;
  mUnitIndex: TUnitIndex;
begin
  // Erstes Projekt: Projekt-Units und Bibliothek getrennt (#492).
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\projekt1.json');
    mRequest.LibraryCacheFile := Native('C:\Cache\bibliothek.json');
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\projekt1.json'), mData));
  for mUnitIndex in TIndexCache.Deserialize(mData) do
  begin
    Assert.IsFalse(mUnitIndex.Library_, 'keine Bibliothek im Projekt-Cache: ' + mUnitIndex.FileName);
  end;
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\bibliothek.json'), mData));
  Assert.AreEqual<NativeInt>(3, Length(TIndexCache.Deserialize(mData)));
  // Zweites Projekt mit eigenem Cache: die Bibliothek kommt aus dem gemeinsamen.
  FIndex := TSymbolIndex.Create;
  mFromCache := -1;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        mFromCache := AResult.FromCache;
      end;
    mRequest.CacheFile := Native('C:\Cache\projekt2.json');
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.AreEqual(3, mFromCache, 'nur die Projekt-Units neu eingelesen');
end;

procedure TIndexBuilderTests.ServiceKeepsLibraryUnitsOfOtherWriters;
const
  cLibraryCache = 'C:\Cache\bibliothek.json';
var
  mOther: ISymbolIndex;
  mBuilder: TIndexBuilder;
  mForeign, mData: TBytes;
  mService: TIndexService;
  mRequest: TIndexRequest;
begin
  // Was ein anderer Prozess schreibt: F aus der Bibliothek, die dieses Projekt nicht braucht.
  mOther := TSymbolIndex.Create;
  mBuilder := TIndexBuilder.Create(mOther, FFileSystem, nil, Resolve);
  try
    mBuilder.Build(nil, nil, [Native('C:\Lib\F.pas')], nil, nil, nil);
  finally
    mBuilder.Free;
  end;
  mForeign := TIndexCache.Serialize(mOther.Units);
  mOther := nil;
  // Gleich nachdem dieser Aufbau den Cache (noch leer) gelesen hat, schreibt der andere.
  FFiles.AfterRead :=
    procedure(AFileName: string)
    begin
      if SameText(AFileName, cLibraryCache) then
      begin
        FFiles.AfterRead := nil;
        FFiles.WriteBytes(cLibraryCache, mForeign);
      end;
    end;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\projekt.json');
    mRequest.LibraryCacheFile := cLibraryCache;
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  FFiles.AfterRead := nil;
  Assert.IsTrue(FFileSystem.ReadBytes(cLibraryCache, mData));
  // Vorher überschrieb der Aufbau den Stand des anderen: nur B, C, D.
  Assert.AreEqual('B.PAS,C.PAS,D.PAS,F.PAS', CachedNames(mData));
end;

procedure TIndexBuilderTests.ServiceWaitsForLibraryWriteLock;
const
  cLibraryCache = 'C:\Cache\bibliothek.json';
var
  mLocked: TEvent;
  mReleaser: TThread;
  mService: TIndexService;
  mRequest: TIndexRequest;
  mData: TBytes;
  mNotWritten: string;
  mFiles: IIndexFileSystem;
begin
  // Ein anderer schreibt gerade und gibt die Sperre nach kurzer Zeit frei. Die Sperre gehört allein dem Thread:
  // Delphi hält das Interface-Ergebnis von TryLockWrite sonst in einem Zwischenwert bis zum Ende der Methode.
  mFiles := FFileSystem;
  mLocked := nil;
  mService := nil;
  mReleaser := nil;
  try
    mLocked := TEvent.Create;
    mReleaser := TThread.CreateAnonymousThread(
      procedure
      var
        Held: IInterface;
      begin
        Held := mFiles.TryLockWrite(cLibraryCache);
        mLocked.SetEvent;
        TThread.Sleep(300);
        Held := nil;
      end);
    mReleaser.FreeOnTerminate := False;
    mReleaser.Start;
    Assert.AreEqual<TWaitResult>(wrSignaled, mLocked.WaitFor(5000), 'Sperre genommen');
    Assert.IsNull(FFileSystem.TryLockWrite(cLibraryCache), 'nur ein Schreiber');
    mNotWritten := '';
    mService := TIndexService.Create(FIndex, FFileSystem);
    mService.OnCacheNotWritten :=
      procedure(const AFileName, AReason: string)
      begin
        mNotWritten := AReason;
      end;
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\projekt.json');
    mRequest.LibraryCacheFile := cLibraryCache;
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
    mReleaser.WaitFor;
    mReleaser.Free;
    mLocked.Free;
  end;
  Assert.AreEqual('', mNotWritten);
  Assert.IsTrue(FFileSystem.ReadBytes(cLibraryCache, mData));
  Assert.AreEqual('B.PAS,C.PAS,D.PAS', CachedNames(mData));
end;

procedure TIndexBuilderTests.ServiceReportsUnwrittenCache;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mReported: TStringList;
begin
  FFiles.RefuseWrites := True;
  mReported := TStringList.Create;
  try
    mService := TIndexService.Create(FIndex, FFileSystem);
    try
      mService.OnCacheNotWritten :=
        procedure(const AFileName, AReason: string)
        begin
          TMonitor.Enter(mReported);
          try
            mReported.Add(AFileName + '=' + AReason);
          finally
            TMonitor.Exit(mReported);
          end;
        end;
      mRequest := Default(TIndexRequest);
      mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
      mRequest.ResolveUnit := Resolve;
      mRequest.CacheFile := Native('C:\Cache\index.json');
      mService.Start(mRequest);
      mService.WaitFor;
    finally
      mService.Free;
    end;
    Assert.IsTrue(mReported.Count > 0, 'gemeldet');
    Assert.AreEqual(Native('C:\Cache\index.json=simuliert'), mReported[0]);
  finally
    mReported.Free;
  end;
end;

procedure TIndexBuilderTests.ConcurrentServicesWriteLibraryCacheOnce;
var
  mFirst, mSecond: TIndexService;
  mGate: TEvent;
  mWaiting, mLibraryWrites: Integer;
  mCounted: TIndexCacheWrittenEvent;
begin
  // Beide nutzen nur F: Nach dem ersten Schreiben gibt es nichts Neues mehr.
  FFiles.Put(Native('C:\P\R.dpr'), 'program R;'#10'uses F;'#10'begin end.', 1);
  FFiles.Put(Native('C:\Q\Q.dpr'), 'program Q;'#10'uses F;'#10'begin end.', 1);
  mWaiting := 0;
  mLibraryWrites := 0;
  mGate := TEvent.Create(nil, True, False, '');
  try
    // Das erste Schreiben wird aufgehalten, bis beide Aufbauten ihren Startstand gelesen haben.
    FFiles.BeforeWrite :=
      procedure
      begin
        TInterlocked.Increment(mWaiting);
        mGate.WaitFor(10000);
      end;
    mCounted :=
      procedure(ALibrary: Boolean; AUnits: Integer; ABytes, AElapsedMs: Int64)
      begin
        if ALibrary then
        begin
          TInterlocked.Increment(mLibraryWrites);
        end;
      end;
    mFirst := nil;
    mSecond := nil;
    try
      mFirst := TIndexService.Create(FIndex, FFileSystem);
      mSecond := TIndexService.Create(FIndex, FFileSystem);
      mFirst.OnCacheWritten := mCounted;
      mSecond.OnCacheWritten := mCounted;
      StartTwoProjects(mFirst, mSecond, Resolve);
      WaitWhileZero(mWaiting, 5000);
      // Der zweite Aufbau hat dann längst gelesen und wartet auf das Schreiben.
      // lsp-ignore: dunitx-fixed-sleep -- der zweite Aufbau liest und wartet: kein Signal vorhanden
      TThread.Sleep(300);
      mGate.SetEvent;
      mFirst.WaitFor;
      mSecond.WaitFor;
    finally
      mSecond.Free;
      mFirst.Free;
    end;
  finally
    FFiles.BeforeWrite := nil;
    mGate.Free;
  end;
  Assert.AreEqual(1, mLibraryWrites, 'Bibliotheks-Cache nur einmal geschrieben');
end;

procedure TIndexBuilderTests.CountsWhyUnitsWereParsed;
var
  mBuilder: TIndexBuilder;
  mCache: TArray<TUnitIndex>;
  mBuildResult: TIndexBuildResult;
  mPosition: Integer;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuildResult := mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas'), Native('C:\Lib\F.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(3, mBuildResult.Misses[TIndexCacheMiss.NoEntry]);
  mCache := Copy(FIndex.Units);
  // Kompakte Projekt-Unit taugt nicht; geänderte Datei wird neu gelesen; F kommt aus dem Cache.
  for mPosition := 0 to High(mCache) do
  begin
    if SameText(mCache[mPosition].UnitName, 'P') then
    begin
      mCache[mPosition] := TIndexMemory.Compacted(mCache[mPosition]);
    end;
  end;
  FFiles.Put(Native('C:\P\A.pas'), cUnitA + ' ', 2);
  FIndex := TSymbolIndex.Create;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, nil);
  try
    mBuilder.UseCache(mCache);
    mBuildResult := mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas'), Native('C:\Lib\F.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(2, mBuildResult.Parsed);
  Assert.AreEqual(1, mBuildResult.FromCache);
  Assert.AreEqual(1, mBuildResult.Misses[TIndexCacheMiss.Compact]);
  Assert.AreEqual(1, mBuildResult.Misses[TIndexCacheMiss.Changed]);
  Assert.AreEqual(0, mBuildResult.Misses[TIndexCacheMiss.NoEntry]);
  mCache := nil;
end;

procedure TIndexBuilderTests.ReadOnlyServiceStopsWaitingAfterLimit;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mData: TBytes;
begin
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\index.json');
    mRequest.ReadOnlyCache := True;
    mRequest.CacheBusy :=
      function: Boolean
      begin
        Result := True;
      end;
    mRequest.CacheWaitMs := 300;
    mService.Start(mRequest);
    mService.WaitFor;
    Assert.AreEqual(5, mService.Index.UnitCount);
  finally
    mService.Free;
  end;
  // Nur lesend: kein Cache geschrieben.
  Assert.IsFalse(FFileSystem.ReadBytes(Native('C:\Cache\index.json'), mData));
end;

procedure TIndexBuilderTests.IndexesSearchAndLibraryStages;
var
  mBuilder: TIndexBuilder;
  mBuildResult: TIndexBuildResult;
  U: TUnitIndex;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ServerDefines, Resolve);
  try
    // F nur über den Suchpfad, E nur über den Bibliothekspfad; B kam schon über uses und wird nicht neu gelesen.
    mBuildResult := mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], [Native('C:\Lib\F.pas')],
      [Native('C:\Lib\E.pas'), Native('C:\Lib\B.pas')],
      nil, nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(7, mBuildResult.Parsed);
  Assert.IsTrue(FIndex.FindUnit('F', U));
  Assert.IsFalse(U.Library_, 'Suchpfad-Units gehören zum Projekt');
  Assert.IsTrue(FIndex.FindUnit('E', U));
  Assert.IsTrue(U.Library_, 'Bibliotheks-Units sind Bibliothek');
end;

procedure TIndexBuilderTests.ProjectUnitWinsOverSameNamedSearchUnit;
var
  mBuilder: TIndexBuilder;
  U, mOther: TUnitIndex;
begin
  // JclContainerIntf (common/prototypes): beide Ordner im Suchpfad, die dpr bindet den einen mit in ein.
  FFiles.Put(Native('C:\P\Q.dpr'), 'program Q;'#10'uses X in ''a\X.pas'';'#10'begin end.', 1);
  FFiles.Put(Native('C:\P\a\X.pas'), 'unit X;'#10'interface'#10'type IFoo = interface end;'#10 +
    'implementation'#10'end.', 1);
  FFiles.Put(Native('C:\P\b\X.pas'), 'unit X;'#10'interface'#10'implementation'#10'end.', 1);
  FFiles.Put(Native('C:\Lib\X.pas'), 'unit X;'#10'interface'#10'implementation'#10'end.', 1);
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.Build([Native('C:\P\Q.dpr'), Native('C:\P\a\X.pas')], [Native('C:\P\b\X.pas')],
      [Native('C:\Lib\X.pas')], nil, nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.IsTrue(FIndex.FindUnit('X', U));
  Assert.AreEqual(Native('C:\P\a\X.pas'), U.FileName);
  // Erneut gelesen (Speichern) bleibt sie vorn; gelöscht übernimmt der nächste Suchpfad.
  Assert.IsTrue(FIndex.FindFile(Native('C:\P\b\X.pas'), mOther));
  FIndex.AddUnit(U);
  FIndex.AddUnit(mOther);
  Assert.IsTrue(FIndex.FindUnit('X', U));
  Assert.AreEqual(Native('C:\P\a\X.pas'), U.FileName);
  FIndex.RemoveFile(Native('C:\P\a\X.pas'));
  Assert.IsTrue(FIndex.FindUnit('X', U));
  Assert.AreEqual(Native('C:\P\b\X.pas'), U.FileName);
end;

procedure TIndexBuilderTests.ReportsProjectStageBeforeSearchPaths;
var
  mBuilder: TIndexBuilder;
  mStageParsed: Integer;
  mHadSearchUnit: Boolean;
  U: TUnitIndex;
begin
  mStageParsed := -1;
  mHadSearchUnit := True;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, nil, Resolve);
  try
    mBuilder.OnProjectDone :=
      procedure(const APartial: TIndexBuildResult)
      begin
        mStageParsed := APartial.Parsed;
        mHadSearchUnit := FIndex.FindUnit('F', U);
      end;
    mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], [Native('C:\Lib\F.pas')],
      [Native('C:\Lib\E.pas')], nil, nil, nil);
  finally
    mBuilder.Free;
  end;
  // P, A, B, C, D: Projektdateien und über uses erreichbare Units (#647).
  Assert.AreEqual(5, mStageParsed);
  Assert.IsFalse(mHadSearchUnit, 'Suchpfade kommen erst nach der Projektstufe');
end;

{ TIndexGroupCacheTests }

function TIndexGroupCacheTests.Resolve(const AUnitName: string): string;
begin
  Result := ResolveLibraryUnit(AUnitName);
end;

function TIndexGroupCacheTests.Parsed(const ADefines: TArray<string>): Integer;
var
  mBuilder: TIndexBuilder;
begin
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ADefines, Resolve);
  FBuilders.Add(mBuilder);
  Result := mBuilder.Build([Native('C:\P\P.dpr'), Native('C:\P\A.pas')], [Native('C:\Lib\F.pas')], nil, nil, nil,
    nil).Parsed;
end;

procedure TIndexGroupCacheTests.Setup;
var
  mFiles: TMemoryIndexFileSystem;
begin
  mFiles := TMemoryIndexFileSystem.Create;
  FFileSystem := mFiles;
  PutBuilderFiles(mFiles);
  FIndex := TSymbolIndex.Create;
  FBuilders := TObjectList<TIndexBuilder>.Create(True);
end;

procedure TIndexGroupCacheTests.TearDown;
begin
  FreeAndNil(FBuilders);
  FIndex := nil;
  FFileSystem := nil;
end;

procedure TIndexGroupCacheTests.ServiceSharesSearchPathCache;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mData: TBytes;
  mFromCache: Integer;
begin
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.SearchFiles := [Native('C:\Lib\F.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\projekt1.json');
    mRequest.LibraryCacheFile := Native('C:\Cache\bibliothek.json');
    mRequest.SearchCacheFile := Native('C:\Cache\suchpfade.json');
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\projekt1.json'), mData));
  Assert.AreEqual('A.PAS,P.DPR', CachedNames(mData), 'Suchpfad-Unit nicht im Projekt-Cache');
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\suchpfade.json'), mData));
  Assert.AreEqual('F.PAS', CachedNames(mData));
  // Zweites Projekt mit denselben Suchpfaden: F kommt aus dem gemeinsamen Cache.
  FIndex := TSymbolIndex.Create;
  mFromCache := -1;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        mFromCache := AResult.FromCache;
      end;
    mRequest.CacheFile := Native('C:\Cache\projekt2.json');
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.AreEqual(4, mFromCache, 'Bibliothek und Suchpfad-Unit aus den gemeinsamen Caches');
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\projekt2.json'), mData));
  Assert.AreEqual('A.PAS,P.DPR', CachedNames(mData));
end;

procedure TIndexGroupCacheTests.ServiceSharesLibraryPathCache;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mData: TBytes;
  mFromCache: Integer;
begin
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    // Installation woanders: B, C und D aus C:\Lib liegen im Bibliothekspfad, aber nicht unter ihr.
    mRequest.LibraryRoots := [Native('C:\Delphi')];
    mRequest.CacheFile := Native('C:\Cache\projekt1.json');
    mRequest.LibraryCacheFile := Native('C:\Cache\bibliothek.json');
    mRequest.LibraryPathCacheFile := Native('C:\Cache\bibliothekspfad.json');
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\projekt1.json'), mData));
  Assert.AreEqual('A.PAS,P.DPR', CachedNames(mData), 'Units aus dem Bibliothekspfad nicht im Projekt-Cache');
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\bibliothekspfad.json'), mData));
  Assert.AreEqual('B.PAS,C.PAS,D.PAS', CachedNames(mData));
  // Zweites Projekt: B, C und D kommen aus dem gemeinsamen Cache.
  FIndex := TSymbolIndex.Create;
  mFromCache := -1;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        mFromCache := AResult.FromCache;
      end;
    mRequest.CacheFile := Native('C:\Cache\projekt2.json');
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.AreEqual(3, mFromCache, 'Units aus dem Bibliothekspfad aus dem gemeinsamen Cache');
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\projekt2.json'), mData));
  Assert.AreEqual('A.PAS,P.DPR', CachedNames(mData));
end;

procedure TIndexGroupCacheTests.BuilderSkipsUnitsAlreadyIndexed;
begin
  Assert.IsTrue(Parsed(['WIN64']) > 0);
  // Der zweite Lauf findet über die implementation-uses der Bibliothek noch Units (E); danach ist alles da.
  Parsed(['WIN64']);
  Assert.AreEqual(0, Parsed(['WIN64']), 'gleiche Defines: nichts erneut übernehmen');
  // Andere Defines mit größerem Schlüssel: Die Fassung im Index bleibt (#3983); kleinere ersetzen sie, siehe
  // Atlas.Common.Index.GroupDefines.Tests.
  Assert.AreEqual(0, Parsed(['WIN64', 'DEBUG']), 'größerer Defines-Schlüssel: Fassung im Index bleibt');
end;

procedure TIndexBuilderTests.SkipsUnitIndexedUnderOtherName;
var
  mBuilder: TIndexBuilder;
  mBuildResult: TIndexBuildResult;
  mResolveScoped: TUnitFileResolver;
begin
  // "uses Forms" findet Vcl.Forms; im Index steht sie unter "Vcl.Forms" (#647).
  FFiles.Put(Native('C:\Lib\Vcl.Forms.pas'), 'unit Vcl.Forms;'#10'interface'#10'implementation'#10'end.', 1);
  FFiles.Put(Native('C:\Q\Q1.pas'), 'unit Q1;'#10'interface'#10'uses Forms;'#10'implementation'#10'end.', 1);
  FFiles.Put(Native('C:\Q\Q2.pas'), 'unit Q2;'#10'interface'#10'uses Forms;'#10'implementation'#10'end.', 1);
  mResolveScoped :=
    function(const AUnitName: string): string
    begin
      if SameText(AUnitName, 'Forms') then
      begin
        Result := Native('C:\Lib\Vcl.Forms.pas');
      end
      else
      begin
        Result := '';
      end;
    end;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ServerDefines, mResolveScoped);
  try
    mBuildResult := mBuilder.Build([Native('C:\Q\Q1.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(2, mBuildResult.Parsed);
  // Zweites Projekt mit demselben Index: Vcl.Forms ist schon da.
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ServerDefines, mResolveScoped);
  try
    mBuildResult := mBuilder.Build([Native('C:\Q\Q2.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual(1, mBuildResult.Parsed, 'nur Q2');
end;

procedure TIndexBuilderTests.ReadsInstallationUnitsWithoutProjectDefines;
const
  cSource = 'interface'#10'{$IFDEF APP}procedure NurApp;{$ENDIF}'#10'implementation'#10'end.';
var
  mBuilder: TIndexBuilder;
  mResolveScoped: TUnitFileResolver;
begin
  // RTL/VCL/FMX kommen als fertige DCUs: Projekt-Defines wirken dort nicht (#647).
  FFiles.Put(Native('C:\BDS\source\rtl\RtlUnit.pas'), 'unit RtlUnit;'#10 + cSource, 1);
  FFiles.Put(Native('C:\Firma\FirmaUnit.pas'), 'unit FirmaUnit;'#10 + cSource, 1);
  FFiles.Put(Native('C:\P\Haupt.pas'), 'unit Haupt;'#10'interface'#10'uses RtlUnit, FirmaUnit;'#10 +
    'implementation'#10'end.', 1);
  mResolveScoped :=
    function(const AUnitName: string): string
    begin
      if SameText(AUnitName, 'RtlUnit') then
      begin
        Result := Native('C:\BDS\source\rtl\RtlUnit.pas');
      end
      else if SameText(AUnitName, 'FirmaUnit') then
      begin
        Result := Native('C:\Firma\FirmaUnit.pas');
      end
      else
      begin
        Result := '';
      end;
    end;
  mBuilder := TIndexBuilder.Create(FIndex, FFileSystem, ['APP', 'MSWINDOWS'], mResolveScoped);
  try
    mBuilder.LibraryRoots := [Native('C:\BDS')];
    mBuilder.LibraryDefines := ['MSWINDOWS'];
    mBuilder.Build([Native('C:\P\Haupt.pas')], nil, nil);
  finally
    mBuilder.Free;
  end;
  Assert.AreEqual<NativeInt>(1, Length(FIndex.FindSymbols('NurApp')), 'nur FirmaUnit');
  Assert.AreEqual('FirmaUnit', FIndex.FindSymbols('NurApp')[0].UnitName);
  Assert.IsTrue(TIndexFileDefines.IsUnder(Native('c:\bds\x.pas'), [Native('C:\BDS\')]));
  Assert.IsFalse(TIndexFileDefines.IsUnder(Native('C:\BDS2\x.pas'), [Native('C:\BDS')]));
end;

procedure TIndexBuilderTests.ServiceWritesCacheAfterProjectStage;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mStageUnits: NativeInt;
  mData: TBytes;
begin
  mStageUnits := -1;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnProjectReady :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      var
        StageData: TBytes;
      begin
        // In einer Projektgruppe endet der ganze Aufbau erst spät; der Cache muss vorher stehen (#647).
        if FFileSystem.ReadBytes(Native('C:\Cache\index.json'), StageData) then
        begin
          mStageUnits := Length(TIndexCache.Deserialize(StageData));
        end;
      end;
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.SearchFiles := [Native('C:\Lib\F.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\index.json');
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.AreEqual<NativeInt>(5, mStageUnits);
  Assert.IsTrue(FFileSystem.ReadBytes(Native('C:\Cache\index.json'), mData));
  Assert.AreEqual<NativeInt>(6, Length(TIndexCache.Deserialize(mData)), 'am Ende mit Suchpfad-Unit');
end;

procedure TIndexBuilderTests.ServiceReportsCacheWriteFailureOnce;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mErrors, mFinished: Integer;
begin
  mErrors := 0;
  mFinished := 0;
  FFiles.FailWrites := True;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        Inc(mFinished);
      end;
    mService.OnError :=
      procedure(const AError: Exception)
      begin
        Inc(mErrors);
      end;
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\index.json');
    mService.Start(mRequest);
    mService.WaitFor;
    Assert.AreEqual(1, mErrors);
    Assert.AreEqual(0, mFinished);
  finally
    mService.Free;
  end;
end;

procedure TIndexBuilderTests.ServiceReportsCacheReadFailure;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mErrors: Integer;
  mErrorClass: string;
begin
  mErrors := 0;
  mErrorClass := '';
  FFiles.FailReads := True;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnError :=
      procedure(const AError: Exception)
      begin
        Inc(mErrors);
        mErrorClass := AError.ClassName;
      end;
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\index.json');
    mService.Start(mRequest);
    mService.WaitFor;
    Assert.AreEqual(1, mErrors);
    Assert.AreEqual('EInOutError', mErrorClass);
    // Der Builder wurde nie veröffentlicht (und nicht geleakt): EnsureUnit findet nichts.
    Assert.IsFalse(mService.EnsureUnit('X'));
  finally
    mService.Free;
  end;
end;

procedure TIndexBuilderTests.ServiceSurvivesFailingErrorHandler;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mFinished: Boolean;
begin
  mFinished := False;
  FFiles.FailWrites := True;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnError :=
      procedure(const AError: Exception)
      begin
        raise EInvalidOpException.Create('Meldung scheitert');
      end;
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        mFinished := True;
      end;
    mRequest := Default(TIndexRequest);
    mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mRequest.ResolveUnit := Resolve;
    mRequest.CacheFile := Native('C:\Cache\index.json');
    mService.Start(mRequest);
    mService.WaitFor;
    Assert.IsFalse(mFinished);
    // Der Thread endete geordnet; ein neuer Lauf ohne Fehler läuft durch.
    FFiles.FailWrites := False;
    mService.Start(mRequest);
    mService.WaitFor;
    Assert.IsTrue(mFinished);
  finally
    mService.Free;
  end;
end;

// Bisher gelaufene Schritte, durch Komma getrennt.
function StepsOf(AOrder: TThreadList<string>): string;
var
  mSeen: TList<string>;
begin
  mSeen := AOrder.LockList;
  try
    Result := string.Join(',', mSeen.ToArray);
  finally
    AOrder.UnlockList;
  end;
end;

procedure TIndexBuilderTests.RestartDoesNotWaitForRunningBuild;
var
  mService: TIndexService;
  mFirst, mSecond: TIndexRequest;
  mEntered, mRelease: TEvent;
  mOrder: TThreadList<string>;
  mWatch: TStopwatch;
begin
  mEntered := nil;
  mRelease := nil;
  mOrder := nil;
  mService := nil;
  try
    mEntered := TEvent.Create(nil, True, False, '');
    mRelease := TEvent.Create(nil, True, False, '');
    mOrder := TThreadList<string>.Create;
    mService := TIndexService.Create(FIndex, FFileSystem);
    mFirst := Default(TIndexRequest);
    mFirst.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
    mFirst.ResolveUnit := Resolve;
    mFirst.Prepare :=
      procedure
      begin
        mEntered.SetEvent;
        // Ein langer Aufbau, z. B. ein großes Projekt beim ersten Start.
        mRelease.WaitFor(5000);
        mOrder.Add('erster');
      end;
    mSecond := mFirst;
    mSecond.Prepare :=
      procedure
      begin
        mOrder.Add('zweiter');
      end;
    mService.Start(mFirst);
    Assert.AreEqual<TWaitResult>(TWaitResult.wrSignaled, mEntered.WaitFor(5000), 'der erste Aufbau läuft');
    mWatch := TStopwatch.StartNew;
    mService.Start(mSecond);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 2000, 'Start wartet nicht auf den laufenden Aufbau');
    Assert.AreEqual('', StepsOf(mOrder), 'der neue Aufbau beginnt nicht neben dem alten');
    mRelease.SetEvent;
    mService.WaitFor;
    Assert.AreEqual('erster,zweiter', StepsOf(mOrder));
    Assert.AreEqual(5, mService.Index.UnitCount, 'der zweite Aufbau läuft vollständig');
  finally
    mService.Free;
    mOrder.Free;
    mRelease.Free;
    mEntered.Free;
  end;
end;

procedure TIndexBuilderTests.RefusedProjectCacheIsWrittenLater;
var
  mService: TIndexService;
  mRequest: TIndexRequest;
  mWrites: Integer;
  mReads: Integer;
begin
  mRequest := Default(TIndexRequest);
  mRequest.Files := [Native('C:\P\P.dpr'), Native('C:\P\A.pas')];
  mRequest.ResolveUnit := Resolve;
  mRequest.CacheFile := Native('C:\Cache\index.json');
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  // Eine geänderte Unit: Der Cache hat danach so viele Einträge wie vorher.
  FFiles.Put(Native('C:\P\A.pas'), 'unit A;'#10'interface'#10'uses B, C;'#10'implementation'#10'end.', 2);
  mWrites := 0;
  FFiles.BeforeWrite :=
    procedure
    begin
      Inc(mWrites);
      FFiles.RefuseWrites := mWrites = 1;
    end;
  FIndex := TSymbolIndex.Create;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  FFiles.BeforeWrite := nil;
  Assert.AreEqual(2, mWrites);
  // Ein dritter Aufbau findet alles im Cache.
  mReads := -1;
  FIndex := TSymbolIndex.Create;
  mService := TIndexService.Create(FIndex, FFileSystem);
  try
    mService.OnFinished :=
      procedure(const AResult: TIndexBuildResult; AElapsedMs: Int64)
      begin
        mReads := AResult.Parsed;
      end;
    mService.Start(mRequest);
    mService.WaitFor;
  finally
    mService.Free;
  end;
  Assert.AreEqual(0, mReads);
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexBuilderTests);
  TDUnitX.RegisterTestFixture(TIndexGroupCacheTests);

end.
