unit Atlas.Common.Checks.FindingsCache.Tests;

// Tests für den Befund-Cache auf der Platte (#3957): Ablage neben dem Index-Cache, Schreiben und Lesen,
// Verwerfen bei anderem Laufschlüssel, älterem Format oder beschädigter Datei, Treffer nur mit gleichem Schlüssel der
// Datei; der Stand des Projekts für die projektweiten Regeln (Teil 2) kommt mit zurück.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFindingsCacheTests = class
  private
    FFolder: string;
    function CacheFile: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FileLiesBesideIndexCache;
    [Test]
    procedure KeyFollowsText;
    [Test]
    procedure SavedEntryComesBack;
    [Test]
    procedure OtherKeyMisses;
    [Test]
    procedure OtherRunKeyDiscardsAll;
    [Test]
    procedure DamagedFileGivesEmptyCache;
    [Test]
    procedure MissingFileGivesEmptyCache;
    [Test]
    procedure PathIgnoresCase;
    [Test]
    procedure UnchangedCacheIsNotWritten;
    [Test]
    procedure FormatOneIsDiscarded;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Checks.FindingsCache;

const
  cUnit = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'end;'#13#10 +
    'end.'#13#10;

function Finding(const ARuleId: string; ALine: Integer): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Range := TTextRange.Create(ALine, 0, ALine, 1);
  Result.Message := ARuleId;
end;

{ TFindingsCacheTests }

procedure TFindingsCacheTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-FindingsCache-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
end;

procedure TFindingsCacheTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
end;

function TFindingsCacheTests.CacheFile: string;
begin
  Result := TFindingsCache.FileBeside(TPath.Combine(FFolder, 'index-43.atlasidx'));
end;

procedure TFindingsCacheTests.FileLiesBesideIndexCache;
begin
  Assert.AreEqual(TPath.Combine(FFolder, Format('findings-%d.atlasidx', [TFindingsCache.cFormatVersion])), CacheFile);
end;

procedure TFindingsCacheTests.KeyFollowsText;
begin
  Assert.AreEqual(TFindingsCache.KeyOf(cUnit), TFindingsCache.KeyOf(cUnit));
  Assert.AreNotEqual(TFindingsCache.KeyOf(cUnit), TFindingsCache.KeyOf(cUnit + ' '));
end;

procedure TFindingsCacheTests.SavedEntryComesBack;
var
  mCache: TFindingsCache;
  mFindings: TArray<TRuleFinding>;
  mScopes: TFindingScopes;
  mProject: string;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('Src/U.pas', TFindingsCache.KeyOf(cUnit), 'projekt', [Finding('empty-block', 4)],
      TFindingScopes.FromText(cUnit));
    mCache.Save(CacheFile);
  finally
    mCache.Free;
  end;
  mCache := TFindingsCache.Create('lauf');
  try
    Assert.IsTrue(mCache.Load(CacheFile));
    Assert.AreEqual(1, mCache.Count);
    Assert.IsTrue(mCache.TryGet('Src/U.pas', TFindingsCache.KeyOf(cUnit), mFindings, mScopes, mProject));
    Assert.AreEqual(1, Integer(Length(mFindings)));
    Assert.AreEqual('empty-block', mFindings[0].RuleId);
    Assert.AreEqual(4, mFindings[0].Range.StartPos.Line);
    Assert.AreEqual('P', mScopes.At(4));
    Assert.AreEqual('projekt', mProject, 'Stand des Projekts für die projektweiten Regeln');
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.OtherKeyMisses;
var
  mCache: TFindingsCache;
  mFindings: TArray<TRuleFinding>;
  mScopes: TFindingScopes;
  mProject: string;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('U.pas', TFindingsCache.KeyOf(cUnit), 'projekt', [Finding('empty-block', 4)],
      TFindingScopes.FromText(cUnit));
    Assert.IsFalse(mCache.TryGet('U.pas', TFindingsCache.KeyOf(cUnit + ' '), mFindings, mScopes, mProject));
    Assert.IsFalse(mCache.TryGet('V.pas', TFindingsCache.KeyOf(cUnit), mFindings, mScopes, mProject));
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.OtherRunKeyDiscardsAll;
var
  mCache: TFindingsCache;
  mFindings: TArray<TRuleFinding>;
  mScopes: TFindingScopes;
  mProject: string;
begin
  mCache := TFindingsCache.Create('alt');
  try
    mCache.Put('U.pas', TFindingsCache.KeyOf(cUnit), 'projekt', [Finding('empty-block', 4)],
      TFindingScopes.FromText(cUnit));
    mCache.Save(CacheFile);
  finally
    mCache.Free;
  end;
  mCache := TFindingsCache.Create('neu');
  try
    Assert.IsFalse(mCache.Load(CacheFile));
    Assert.AreEqual(0, mCache.Count);
    Assert.IsFalse(mCache.TryGet('U.pas', TFindingsCache.KeyOf(cUnit), mFindings, mScopes, mProject));
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.DamagedFileGivesEmptyCache;
var
  mCache: TFindingsCache;
begin
  TFile.WriteAllText(CacheFile, '{"format": 2, "run": "lauf", "units": [{"path": ');
  mCache := TFindingsCache.Create('lauf');
  try
    Assert.IsFalse(mCache.Load(CacheFile));
    Assert.AreEqual(0, mCache.Count);
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.MissingFileGivesEmptyCache;
var
  mCache: TFindingsCache;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    Assert.IsFalse(mCache.Load(CacheFile));
    Assert.AreEqual(0, mCache.Count);
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.PathIgnoresCase;
var
  mCache: TFindingsCache;
  mFindings: TArray<TRuleFinding>;
  mScopes: TFindingScopes;
  mProject: string;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('Src\U.pas', TFindingsCache.KeyOf(cUnit), 'projekt', nil, TFindingScopes.FromText(cUnit));
    Assert.IsTrue(mCache.TryGet('src/u.PAS', TFindingsCache.KeyOf(cUnit), mFindings, mScopes, mProject));
    Assert.AreEqual(0, Integer(Length(mFindings)));
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.UnchangedCacheIsNotWritten;
var
  mCache: TFindingsCache;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Save(CacheFile);
    Assert.IsFalse(TFile.Exists(CacheFile));
    mCache.Put('U.pas', TFindingsCache.KeyOf(cUnit), 'projekt', nil, TFindingScopes.FromText(cUnit));
    mCache.Save(CacheFile);
    Assert.IsTrue(TFile.Exists(CacheFile));
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.FormatOneIsDiscarded;
var
  mCache: TFindingsCache;
begin
  // Teil 1 schrieb Format 1 ohne Stand des Projekts; solche Einträge taugen nicht mehr.
  TFile.WriteAllText(CacheFile, '{"format": 1, "run": "lauf", "units": [{"path": "u.pas", "key": "k", ' +
    '"scopes": {}, "findings": []}]}');
  mCache := TFindingsCache.Create('lauf');
  try
    Assert.IsFalse(mCache.Load(CacheFile));
    Assert.AreEqual(0, mCache.Count);
  finally
    mCache.Free;
  end;
end;

end.
