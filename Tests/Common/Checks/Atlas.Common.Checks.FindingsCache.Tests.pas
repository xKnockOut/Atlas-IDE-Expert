unit Atlas.Common.Checks.FindingsCache.Tests;

// Tests für den Befund-Cache auf der Platte (#3957): Ablage neben dem Index-Cache, Schreiben und Lesen,
// Verwerfen bei anderem Laufschlüssel, älterem Format oder beschädigter Datei; Schlüssel, Stand des Projekts (Teil 2)
// und der Deklarationen (Teil 4) kommen mit zurück, ob der Eintrag gilt, entscheidet der Aufrufer.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFindingsCacheTests = class
  private
    FFolder: string;
    function CacheFile: string;
    /// <summary>Speichert einen Befund mit Korrektur, ersetzt im Text der Datei AOld durch ANew und lädt sie;
    /// Ergebnis: Load. ACount: Zahl der Einträge danach.</summary>
    function LoadsAfterEdit(const AOld, ANew: string; out ACount: Integer): Boolean;
    /// <summary>Schreibt den Cache des Laufschlüssels ARunKey und setzt seinen Zeitstempel AAgeDays Tage zurück.
    /// </summary>
    function WriteRun(const ARunKey: string; const AAgeDays: Double): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FileLiesBesideIndexCache;
    [Test]
    procedure ProjectFileIsSeparate;
    /// <summary>get_diagnostics im MCP-Modus hat eine dritte Datei.</summary>
    [Test]
    procedure McpFileIsSeparate;
    [Test]
    procedure ClearedCacheIsWritten;
    [Test]
    procedure KeyFollowsText;
    [Test]
    procedure SavedEntryComesBack;
    [Test]
    procedure UnknownPathMisses;
    [Test]
    procedure OtherRunKeyDiscardsAll;
    [Test]
    procedure DamagedFileGivesEmptyCache;
    /// <summary>Ein Verweis außerhalb der Texttabelle, dahinter oder negativ, verwirft den ganzen Cache, statt mit
    /// einer Ausnahme zu enden.</summary>
    [Test]
    procedure BrokenTextReferenceGivesEmptyCache;
    [Test]
    procedure MissingFileGivesEmptyCache;
    [Test]
    procedure PathIgnoresCase;
    /// <summary>Umlaute im Pfad zählen wie A bis Z (#4378).</summary>
    [Test]
    procedure PathIgnoresCaseOfUmlauts;
    [Test]
    procedure UnchangedCacheIsNotWritten;
    [Test]
    procedure OlderFormatIsDiscarded;
    [Test]
    procedure OlderFormatFilesAreRemoved;
    /// <summary>Entfernt wird nur, was es auf der Platte nicht mehr gibt und im Lauf nicht vorkam.</summary>
    [Test]
    procedure RemovesEntriesOfMissingFiles;
    [Test]
    procedure LongTextsAreStoredOnce;
    /// <summary>Zwei Laufschlüssel haben zwei Dateien und verdrängen einander nicht.</summary>
    [Test]
    procedure RunsHaveTheirOwnFiles;
    /// <summary>Über der Höchstzahl geht die am längsten unbenutzte Datei; ein Lauf ohne Änderung zählt als Benutzung.
    /// </summary>
    [Test]
    procedure LeastUsedRunIsRemoved;
    /// <summary>Eine Datei, die niemand mehr benutzt, geht nach cMaxRunDays Tagen.</summary>
    [Test]
    procedure OldRunIsRemoved;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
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

/// <summary>Eintrag zum Text cUnit mit den Befunden AFindings.</summary>
function Entry(const AFindings: TArray<TRuleFinding>): TFindingsCacheEntry;
begin
  Result := Default(TFindingsCacheEntry);
  Result.State.Key := TFindingsCache.KeyOf(cUnit);
  Result.State.Project := 'projekt';
  Result.State.Declarations := 'deklarationen';
  Result.Findings := AFindings;
  Result.Scopes := TFindingScopeReader.FromText(cUnit);
end;

{ TFindingsCacheTests }

procedure TFindingsCacheTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-FindingsCache-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
end;

procedure TFindingsCacheTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TFindingsCacheTests.CacheFile: string;
begin
  Result := TFindingsCache.FileBeside(TPath.Combine(FFolder, 'index-43.atlasidx'), 'lauf');
end;

procedure TFindingsCacheTests.FileLiesBesideIndexCache;
begin
  Assert.AreEqual(TPath.Combine(FFolder, Format('findings-%d-%s.atlasidx', [TFindingsCache.cFormatVersion,
    TFindingsCache.KeyOf('lauf').Substring(0, 16)])), CacheFile);
end;

procedure TFindingsCacheTests.McpFileIsSeparate;
begin
  Assert.AreEqual(TPath.Combine(FFolder, Format('mcp-findings-%d.atlasidx', [TFindingsCache.cFormatVersion])),
    TFindingsCache.McpFileBeside(TPath.Combine(FFolder, 'index-43.atlasidx')));
end;

procedure TFindingsCacheTests.ProjectFileIsSeparate;
var
  mFile, mOlder: string;
  mCache: TFindingsCache;
begin
  mFile := TFindingsCache.ProjectFileBeside(TPath.Combine(FFolder, 'index-43.atlasidx'));
  Assert.AreEqual(TPath.Combine(FFolder, Format('project-findings-%d.atlasidx', [TFindingsCache.cFormatVersion])),
    mFile);
  mOlder := TPath.Combine(FFolder, 'project-findings-1.atlasidx');
  TFile.WriteAllText(mOlder, '');
  TFile.WriteAllText(TPath.Combine(FFolder, 'findings-1.atlasidx'), '');
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('U.pas', Entry(nil));
    Assert.IsTrue(mCache.Save(mFile));
  finally
    mCache.Free;
  end;
  Assert.IsFalse(TFile.Exists(mOlder), 'älteres Format derselben Datei');
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, 'findings-1.atlasidx')), 'Cache von --check bleibt');
end;

procedure TFindingsCacheTests.ClearedCacheIsWritten;
var
  mCache: TFindingsCache;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('U.pas', Entry(nil));
    Assert.IsTrue(mCache.Save(CacheFile));
    mCache.Clear;
    Assert.AreEqual(0, mCache.Count);
    Assert.IsTrue(mCache.Save(CacheFile));
    Assert.IsTrue(mCache.Load(CacheFile));
    Assert.AreEqual(0, mCache.Count);
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.KeyFollowsText;
begin
  Assert.AreEqual(TFindingsCache.KeyOf(cUnit), TFindingsCache.KeyOf(cUnit));
  Assert.AreNotEqual(TFindingsCache.KeyOf(cUnit), TFindingsCache.KeyOf(cUnit + ' '));
end;

procedure TFindingsCacheTests.SavedEntryComesBack;
var
  mCache: TFindingsCache;
  mEntry: TFindingsCacheEntry;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('Src/U.pas', Entry([Finding('empty-block', 4)]));
    mCache.Save(CacheFile);
  finally
    mCache.Free;
  end;
  mCache := TFindingsCache.Create('lauf');
  try
    Assert.IsTrue(mCache.Load(CacheFile));
    Assert.AreEqual(1, mCache.Count);
    Assert.IsTrue(mCache.TryGet('Src/U.pas', mEntry));
    Assert.AreEqual(TFindingsCache.KeyOf(cUnit), mEntry.State.Key);
    Assert.AreEqual(1, Integer(Length(mEntry.Findings)));
    Assert.AreEqual('empty-block', mEntry.Findings[0].RuleId);
    Assert.AreEqual(4, mEntry.Findings[0].Range.StartPos.Line);
    Assert.AreEqual('P', mEntry.Scopes.At(4));
    Assert.AreEqual('projekt', mEntry.State.Project, 'Stand des Projekts für die projektweiten Regeln');
    Assert.AreEqual('deklarationen', mEntry.State.Declarations, 'Stand der Deklarationen');
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.UnknownPathMisses;
var
  mCache: TFindingsCache;
  mEntry: TFindingsCacheEntry;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('U.pas', Entry([Finding('empty-block', 4)]));
    Assert.IsFalse(mCache.TryGet('V.pas', mEntry));
    Assert.AreEqual('', mEntry.State.Key);
    Assert.AreEqual(0, Integer(Length(mEntry.Findings)));
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.OtherRunKeyDiscardsAll;
var
  mCache: TFindingsCache;
  mEntry: TFindingsCacheEntry;
begin
  mCache := TFindingsCache.Create('alt');
  try
    mCache.Put('U.pas', Entry([Finding('empty-block', 4)]));
    mCache.Save(CacheFile);
  finally
    mCache.Free;
  end;
  mCache := TFindingsCache.Create('neu');
  try
    Assert.IsFalse(mCache.Load(CacheFile));
    Assert.AreEqual(0, mCache.Count);
    Assert.IsFalse(mCache.TryGet('U.pas', mEntry));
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

function TFindingsCacheTests.LoadsAfterEdit(const AOld, ANew: string; out ACount: Integer): Boolean;
var
  mCache: TFindingsCache;
  mFinding: TRuleFinding;
  mFix: TRuleFix;
  mOther: TRuleFileEdits;
  mText: string;
begin
  mOther := Default(TRuleFileEdits);
  mOther.FileName := 'P.dproj';
  mOther.BaseText := 'Projekt';
  mFix := TRuleFix.Create('Kommentar', nil);
  mFix.OtherFiles := [mOther];
  mFinding := Finding('project-form-comment', 1);
  mFinding.Fixes := [mFix];
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('U.pas', Entry([mFinding]));
    Assert.IsTrue(mCache.Save(CacheFile));
  finally
    mCache.Free;
  end;
  mText := TFile.ReadAllText(CacheFile, TEncoding.UTF8);
  Assert.Contains(mText, AOld);
  TFile.WriteAllText(CacheFile, mText.Replace(AOld, ANew), TEncoding.UTF8);
  mCache := TFindingsCache.Create('lauf');
  try
    Result := mCache.Load(CacheFile);
    ACount := mCache.Count;
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.BrokenTextReferenceGivesEmptyCache;
const
  cTable = '"texts":["","Projekt"]';
  cReference = '"baseRef":1';
var
  mCount: Integer;
begin
  Assert.IsTrue(LoadsAfterEdit(cTable, cTable, mCount), 'unverändert lesbar');
  Assert.AreEqual(1, mCount);
  Assert.IsFalse(LoadsAfterEdit(cTable, '"texts":[""]', mCount), 'hinter der Tabelle');
  Assert.AreEqual(0, mCount);
  Assert.IsFalse(LoadsAfterEdit(cReference, '"baseRef":-1', mCount), 'negativ');
  Assert.AreEqual(0, mCount);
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
  mEntry: TFindingsCacheEntry;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('Src\U.pas', Entry(nil));
    Assert.IsTrue(mCache.TryGet('src/u.PAS', mEntry));
    Assert.AreEqual(0, Integer(Length(mEntry.Findings)));
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.PathIgnoresCaseOfUmlauts;
var
  mCache: TFindingsCache;
  mEntry: TFindingsCacheEntry;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('Prüfung\Übersicht.pas', Entry(nil));
    Assert.IsTrue(mCache.TryGet('PRÜFUNG/übersicht.pas', mEntry));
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
    mCache.Put('U.pas', Entry(nil));
    mCache.Save(CacheFile);
    Assert.IsTrue(TFile.Exists(CacheFile));
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.OlderFormatIsDiscarded;
var
  mCache: TFindingsCache;
begin
  // Format 3 kennt den Stand der Deklarationen nicht; solche Einträge taugen nicht mehr.
  TFile.WriteAllText(CacheFile, '{"format": 3, "run": "lauf", "units": [{"path": "u.pas", "key": "k", ' +
    '"project": "p", "scopes": {}, "findings": []}], "texts": [""]}');
  mCache := TFindingsCache.Create('lauf');
  try
    Assert.IsFalse(mCache.Load(CacheFile));
    Assert.AreEqual(0, mCache.Count);
  finally
    mCache.Free;
  end;
end;

procedure TFindingsCacheTests.OlderFormatFilesAreRemoved;
var
  mCache: TFindingsCache;
  mOld: string;
begin
  // Dateien älterer Formate neben dem Index-Cache liest kein Server dieser Version mehr: Schreiben räumt sie weg.
  mOld := TPath.Combine(FFolder, 'findings-3.atlasidx');
  TFile.WriteAllText(mOld, '{"format": 3}');
  TFile.WriteAllText(TPath.Combine(FFolder, 'findings-4-0123456789abcdef.atlasidx'), '{"format": 4}');
  TFile.WriteAllText(TPath.Combine(FFolder, 'findings-999.atlasidx'), '{"format": 999}');
  TFile.WriteAllText(TPath.Combine(FFolder, 'index-43.atlasidx'), 'Index');
  mCache := TFindingsCache.Create('lauf');
  try
    mCache.Put('U.pas', Entry(nil));
    Assert.IsTrue(mCache.Save(CacheFile));
  finally
    mCache.Free;
  end;
  Assert.IsFalse(TFile.Exists(mOld), 'Format 3');
  Assert.IsFalse(TFile.Exists(TPath.Combine(FFolder, 'findings-4-0123456789abcdef.atlasidx')), 'mit Laufschlüssel');
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, 'findings-999.atlasidx')), 'neueres Format bleibt');
  Assert.IsTrue(TFile.Exists(CacheFile));
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, 'index-43.atlasidx')), 'Index-Cache bleibt');
end;

procedure TFindingsCacheTests.RemovesEntriesOfMissingFiles;
var
  mCache: TFindingsCache;
  mEntry: TFindingsCacheEntry;
begin
  mCache := TFindingsCache.Create('lauf');
  try
    mEntry := Entry(nil);
    mEntry.FileName := TPath.Combine(FFolder, 'Da.pas');
    TFile.WriteAllText(mEntry.FileName, cUnit);
    mCache.Put('Da.pas', mEntry);
    mEntry.FileName := TPath.Combine(FFolder, 'Weg.pas');
    mCache.Put('Weg.pas', mEntry);
    mEntry.FileName := TPath.Combine(FFolder, 'Geprueft.pas');
    mCache.Put('Geprueft.pas', mEntry);
    mCache.RemoveMissing;
    Assert.AreEqual(3, mCache.Count, 'eben aufgenommen');
    Assert.IsTrue(mCache.Save(CacheFile));
  finally
    mCache.Free;
  end;
  mCache := TFindingsCache.Create('lauf');
  try
    Assert.IsTrue(mCache.Load(CacheFile));
    Assert.IsTrue(mCache.TryGet('Geprueft.pas', mEntry));
    mCache.RemoveMissing;
    Assert.AreEqual(2, mCache.Count);
    Assert.IsFalse(mCache.TryGet('Weg.pas', mEntry));
    Assert.IsTrue(mCache.Save(CacheFile));
  finally
    mCache.Free;
  end;
  Assert.DoesNotContain(TFile.ReadAllText(CacheFile, TEncoding.UTF8), 'weg.pas');
end;

procedure TFindingsCacheTests.LongTextsAreStoredOnce;
const
  cUnits = 40;
var
  mCache: TFindingsCache;
  mSaved: TFindingsCacheEntry;
  mFinding: TRuleFinding;
  mFix: TRuleFix;
  mOther: TRuleFileEdits;
  mBase: string;
  mIndex: Integer;
  mEntry: TFindingsCacheEntry;
begin
  // Korrekturen an der .dproj tragen ihren ganzen Text (project-form-comment); im Cache steht er nur einmal.
  mBase := StringOfChar('x', 20000);
  mOther := Default(TRuleFileEdits);
  mOther.FileName := 'P.dproj';
  mOther.BaseText := mBase;
  mFix := TRuleFix.Create('Kommentar', nil);
  mFix.OtherFiles := [mOther];
  mFinding := Finding('project-form-comment', 1);
  mFinding.Fixes := [mFix];
  mSaved := Entry([mFinding]);
  // Kurze Schlüssel: Gemessen wird der Platz der Texte.
  mSaved.State.Key := 'k';
  mCache := TFindingsCache.Create('lauf');
  try
    for mIndex := 1 to cUnits do
    begin
      mCache.Put(Format('U%d.pas', [mIndex]), mSaved);
    end;
    Assert.IsTrue(mCache.Save(CacheFile));
  finally
    mCache.Free;
  end;
  Assert.IsTrue(TFile.GetSize(CacheFile) < 2 * Length(mBase), 'Größe ' + IntToStr(TFile.GetSize(CacheFile)));
  mCache := TFindingsCache.Create('lauf');
  try
    Assert.IsTrue(mCache.Load(CacheFile));
    Assert.IsTrue(mCache.TryGet('U7.pas', mEntry));
    Assert.AreEqual(mBase, mEntry.Findings[0].Fixes[0].OtherFiles[0].BaseText);
  finally
    mCache.Free;
  end;
end;

function TFindingsCacheTests.WriteRun(const ARunKey: string; const AAgeDays: Double): string;
var
  mCache: TFindingsCache;
begin
  Result := TFindingsCache.FileBeside(TPath.Combine(FFolder, 'index-43.atlasidx'), ARunKey);
  mCache := TFindingsCache.Create(ARunKey);
  try
    mCache.Put('U.pas', Entry([Finding(ARunKey, 1)]));
    Assert.IsTrue(mCache.Save(Result));
  finally
    mCache.Free;
  end;
  TFile.SetLastWriteTime(Result, Now - AAgeDays);
end;

procedure TFindingsCacheTests.RunsHaveTheirOwnFiles;
var
  mFirst, mRunKey: string;
  mCache: TFindingsCache;
  mEntry: TFindingsCacheEntry;
begin
  mFirst := WriteRun('eins', 0);
  Assert.AreNotEqual(mFirst, WriteRun('zwei', 0));
  for mRunKey in TArray<string>.Create('eins', 'zwei') do
  begin
    mCache := TFindingsCache.Create(mRunKey);
    try
      Assert.IsTrue(mCache.Load(TFindingsCache.FileBeside(mFirst, mRunKey)), mRunKey);
      Assert.IsTrue(mCache.TryGet('U.pas', mEntry), mRunKey);
      Assert.AreEqual(mRunKey, mEntry.Findings[0].RuleId);
    finally
      mCache.Free;
    end;
  end;
end;

procedure TFindingsCacheTests.LeastUsedRunIsRemoved;
var
  mFiles: TArray<string>;
  mIndex: Integer;
  mCache: TFindingsCache;
begin
  SetLength(mFiles, TFindingsCache.cMaxRuns);
  for mIndex := 0 to High(mFiles) do
  begin
    mFiles[mIndex] := WriteRun('lauf' + IntToStr(mIndex), 20 - mIndex);
  end;
  // Der älteste wird benutzt, ohne dass sich etwas ändert.
  mCache := TFindingsCache.Create('lauf0');
  try
    Assert.IsTrue(mCache.Load(mFiles[0]));
    Assert.IsTrue(mCache.Save(mFiles[0]));
  finally
    mCache.Free;
  end;
  TFile.WriteAllText(TPath.Combine(FFolder, 'index-43.atlasidx'), 'Index');
  WriteRun('neu', 0);
  Assert.IsTrue(TFile.Exists(mFiles[0]), 'eben benutzt');
  Assert.IsFalse(TFile.Exists(mFiles[1]), 'am längsten unbenutzt');
  Assert.IsTrue(TFile.Exists(mFiles[2]));
  Assert.AreEqual(Integer(TFindingsCache.cMaxRuns),
    Integer(Length(TDirectory.GetFiles(FFolder, 'findings-*.atlasidx'))));
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, 'index-43.atlasidx')), 'Index-Cache bleibt');
end;

procedure TFindingsCacheTests.OldRunIsRemoved;
var
  mOld, mRecent: string;
begin
  mOld := WriteRun('alt', TFindingsCache.cMaxRunDays + 1);
  mRecent := WriteRun('jung', TFindingsCache.cMaxRunDays - 1);
  // Das Schreiben des zweiten hat den ersten schon entfernt.
  Assert.IsFalse(TFile.Exists(mOld));
  WriteRun('neu', 0);
  Assert.IsTrue(TFile.Exists(mRecent));
end;

end.
