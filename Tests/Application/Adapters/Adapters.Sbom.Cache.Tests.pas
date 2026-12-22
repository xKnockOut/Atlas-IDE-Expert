/// <summary>Tests des Zwischenspeichers der Antworten von OSV.dev auf der Platte (#3616).</summary>
unit Adapters.Sbom.Cache.Tests;

// Tests des Zwischenspeichers auf der Platte für die Antworten von OSV.dev (#3616, Adapters.Sbom.Cache).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract;

type
  /// <summary>Tests von TSbomFileCache in einem eigenen Ordner.</summary>
  [TestFixture]
  TSbomFileCacheTests = class
  private
    FFolder: string;
    /// <summary>Datei des Zwischenspeichers im Ordner des Tests.</summary>
    function CacheFile: string;
    /// <summary>Neuer Zwischenspeicher über CacheFile, wie ihn jeder Aufrufer bekommt.</summary>
    function Cache: ISbomVulnerabilityCache;
    /// <summary>Eintrag zu APackage mit einer Schwachstelle.</summary>
    function Entry(const APackage: string): TSbomCachedVulnerabilities;
  public
    /// <summary>Legt den Ordner an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht den Ordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Put legt Ordner und Datei an; ein zweiter Prozess (neues Objekt) liest den Eintrag.</summary>
    [Test]
    procedure KeepsEntriesAcrossInstances;
    /// <summary>Ohne Datei und bei unlesbarem Inhalt gibt es keinen Eintrag; Put schreibt trotzdem.</summary>
    [Test]
    procedure UnreadableFileCountsAsEmpty;
    /// <summary>Lässt sich nicht schreiben (der Ordner ist eine Datei), bleibt es ohne Ausnahme beim Leeren.
    /// </summary>
    [Test]
    procedure FailedWriteIsSilent;
    /// <summary>Ist die Datei gerade gesperrt, schreibt Put nicht: Die gemerkten Antworten bleiben.</summary>
    [Test]
    procedure LockedFileKeepsItsEntries;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Adapters.Sbom.Cache;

procedure TSbomFileCacheTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasSbomCache' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TSbomFileCacheTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TSbomFileCacheTests.CacheFile: string;
begin
  Result := TPath.Combine(TPath.Combine(FFolder, 'Atlas'), 'osv.json');
end;

function TSbomFileCacheTests.Cache: ISbomVulnerabilityCache;
begin
  Result := TSbomFileCache.Create(CacheFile);
end;

function TSbomFileCacheTests.Entry(const APackage: string): TSbomCachedVulnerabilities;
begin
  Result := Default(TSbomCachedVulnerabilities);
  Result.Package := APackage;
  Result.CheckedAt := EncodeDate(2026, 12, 15);
end;

procedure TSbomFileCacheTests.KeepsEntriesAcrossInstances;
var
  mCache: ISbomVulnerabilityCache;
  mEntry: TSbomCachedVulnerabilities;
begin
  mCache := Cache;
  mCache.Put(Entry('a'));
  mCache.Put(Entry('b'));
  mCache := Cache;
  Assert.IsTrue(mCache.TryGet('a', mEntry));
  Assert.AreEqual(EncodeDate(2026, 12, 15), mEntry.CheckedAt);
  Assert.IsTrue(mCache.TryGet('b', mEntry));
  Assert.IsFalse(mCache.TryGet('c', mEntry));
end;

procedure TSbomFileCacheTests.UnreadableFileCountsAsEmpty;
var
  mCache: ISbomVulnerabilityCache;
  mEntry: TSbomCachedVulnerabilities;
begin
  mCache := Cache;
  Assert.IsFalse(mCache.TryGet('a', mEntry), 'ohne Datei');
  TDirectory.CreateDirectory(ExtractFileDir(CacheFile));
  TFile.WriteAllText(CacheFile, '<html>', TEncoding.UTF8);
  Assert.IsFalse(mCache.TryGet('a', mEntry));
  mCache.Put(Entry('a'));
  Assert.IsTrue(mCache.TryGet('a', mEntry));
end;

procedure TSbomFileCacheTests.FailedWriteIsSilent;
var
  mCache: ISbomVulnerabilityCache;
  mEntry: TSbomCachedVulnerabilities;
begin
  TFile.WriteAllText(ExtractFileDir(CacheFile), 'kein Ordner', TEncoding.UTF8);
  mCache := Cache;
  mCache.Put(Entry('a'));
  Assert.IsFalse(mCache.TryGet('a', mEntry));
end;

procedure TSbomFileCacheTests.LockedFileKeepsItsEntries;
var
  mCache: ISbomVulnerabilityCache;
  mEntry: TSbomCachedVulnerabilities;
  mLock: TFileStream;
begin
  mCache := Cache;
  mCache.Put(Entry('a'));
  mLock := TFileStream.Create(CacheFile, fmOpenReadWrite or fmShareExclusive);
  try
    Assert.IsFalse(mCache.TryGet('a', mEntry), 'gesperrt: keine gemerkte Antwort');
    mCache.Put(Entry('b'));
  finally
    mLock.Free;
  end;
  Assert.IsTrue(mCache.TryGet('a', mEntry));
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomFileCacheTests);

end.
