unit Core.CheckCi.Plan.Tests;

// Tests des Plans von --check-ci (#3854): Packages und Zählweise wie Tools/Linux/Check-PluginPackages.sh --seit,
// Änderungen aus der Git-Ausgabe, Arten der Änderungen und die Skripte aus der Tabelle Tools/CI/check-ci.json.

interface

uses
  DUnitX.TestFramework,
  Core.CheckCi.Plan;

type
  [TestFixture]
  TCheckCiPlanTests = class
  public
    /// <summary>Datei in einem Plugin-Package: nur dieses Package, nur Treffer in geänderten Dateien.</summary>
    [Test]
    procedure PackageFileSelectsOnlyItsPackage;
    /// <summary>atlas.json bzw. atlas-baseline.json eines Packages: dort zählen alle Treffer.</summary>
    [Test]
    procedure PackageConfigCountsAllFindings;
    /// <summary>Doku, gemeinsame Quellen, Application, Tests, Tools außer Tools/Linux: kein Package.</summary>
    [Test]
    procedure NeutralPathsSelectNothing;
    /// <summary>Tools/Linux, atlas.json im Wurzelordner, andere Packages: alle Packages, alle Treffer.</summary>
    [Test]
    procedure UnknownPathsSelectAll;
    /// <summary>Die Packages folgen der Reihenfolge der bekannten; fremde Namen fallen weg.</summary>
    [Test]
    procedure KeepsOrderOfKnownPackages;
    /// <summary>name-status und nicht versionierte Dateien.</summary>
    [Test]
    procedure ParsesGitOutput;
    /// <summary>Alte Fassungen aus einem Aufruf von git diff (#4322): ohne BOM, auch mit Zeilen, die wie ein Kopf
    /// aussehen; binäre Dateien fehlen.</summary>
    [Test]
    procedure ReadsOldTextsFromDiff;
    /// <summary>uses-Klauseln ohne Kommentare und Pfade; nur geänderte Einträge zählen.</summary>
    [Test]
    procedure ComparesUsesClauses;
    /// <summary>Arten nach Pfad, Status und uses.</summary>
    [Test]
    procedure DerivesKinds;
    /// <summary>Tabelle lesen; unbekannte Art und fehlende Felder lösen eine Ausnahme aus.</summary>
    [Test]
    procedure ParsesTable;
    /// <summary>Nur Skripte, deren Arten vorkommen, in der Reihenfolge der Tabelle, mit den Arten.</summary>
    [Test]
    procedure SelectsScriptsByKind;
    /// <summary>Die Tabelle im Repository ist gültig und nennt nur vorhandene Skripte.</summary>
    [Test]
    procedure RepositoryTableIsValid;
    /// <summary>Liste der erzeugten Dateien lesen (#3855); ohne "files" bzw. ohne path und script eine Ausnahme.
    /// </summary>
    [Test]
    procedure ParsesGeneratedTable;
    /// <summary>Geänderte Pfade gegen die Einträge (Platzhalter *), je mit dem Skript des Eintrags.</summary>
    [Test]
    procedure MatchesChangedGeneratedFiles;
    /// <summary>Die Liste der erzeugten Dateien im Repository ist gültig und nennt nur vorhandene Skripte.</summary>
    [Test]
    procedure RepositoryGeneratedTableIsValid;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.GeneratedFiles,
  Atlas.Common.Localization.Texts;

function Change(const APath: string; AAdded: Boolean = False; AUses: Boolean = False): TCheckCiChange;
begin
  Result := Default(TCheckCiChange);
  Result.Path := APath;
  Result.Added := AAdded;
  Result.UsesChanged := AUses;
end;

const
  cKnown: array[0..2] of string = ('Atlas.IDE.Base', 'Atlas.IDE.Designer', 'Atlas.IDE.Editor');

function Known: TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in cKnown do
  begin
    Result := Result + [mName];
  end;
end;

procedure TCheckCiPlanTests.PackageFileSelectsOnlyItsPackage;
var
  mScope: TCheckCiScope;
begin
  mScope := TCheckCiPlan.Scope([Change('Packages/Atlas.IDE.Designer/Source/A.pas')], Known);
  Assert.IsFalse(mScope.All);
  Assert.AreEqual(1, Integer(Length(mScope.Packages)));
  Assert.AreEqual('Atlas.IDE.Designer', mScope.Packages[0]);
  Assert.IsFalse(mScope.CountsAll('Atlas.IDE.Designer'));
  Assert.IsTrue(mScope.IsChanged('Packages/Atlas.IDE.Designer/Source/A.pas'));
  Assert.IsFalse(mScope.IsChanged('Packages/Atlas.IDE.Designer/Source/B.pas'));
end;

procedure TCheckCiPlanTests.PackageConfigCountsAllFindings;
var
  mScope: TCheckCiScope;
begin
  mScope := TCheckCiPlan.Scope([Change('Packages/Atlas.IDE.Base/atlas-baseline.json'),
    Change('Packages/Atlas.IDE.Editor/Source/atlas.json')], Known);
  Assert.AreEqual(2, Integer(Length(mScope.Packages)));
  Assert.IsTrue(mScope.CountsAll('Atlas.IDE.Base'));
  // Nur atlas.json direkt im Package-Ordner zählt wie im Skript.
  Assert.IsFalse(mScope.CountsAll('Atlas.IDE.Editor'));
end;

procedure TCheckCiPlanTests.NeutralPathsSelectNothing;
var
  mScope: TCheckCiScope;
begin
  mScope := TCheckCiPlan.Scope([Change('docs/MCP.md'), Change('changelog.d/1-x.md'), Change('.github/workflows/a.yml'),
    Change('README.md'), Change('Tools/Check-TestCoverage.ps1'), Change('Packages/Atlas.Common/Source/A.pas'),
    Change('Packages/Atlas.Text/A.pas'), Change('Application/Source/Core/Core.CheckCi.pas'),
    Change('Tests/Atlas.Tests.dpr')], Known);
  Assert.IsFalse(mScope.All);
  Assert.AreEqual(0, Integer(Length(mScope.Packages)));
  Assert.AreEqual(9, Integer(Length(mScope.Changed)));
end;

procedure TCheckCiPlanTests.UnknownPathsSelectAll;
var
  mPath: string;
  mScope: TCheckCiScope;
begin
  for mPath in ['Tools/Linux/Check-PluginPackages.sh', 'atlas.json', 'Packages/Atlas.Plugin/A.pas',
    'schemas/atlas.schema.json'] do
  begin
    mScope := TCheckCiPlan.Scope([Change('docs/a.md'), Change(mPath)], Known);
    Assert.IsTrue(mScope.All, mPath);
    Assert.AreEqual(mPath, mScope.AllReason);
    Assert.AreEqual(3, Integer(Length(mScope.Packages)), mPath);
    Assert.IsTrue(mScope.CountsAll('Atlas.IDE.Base'), mPath);
  end;
end;

procedure TCheckCiPlanTests.KeepsOrderOfKnownPackages;
var
  mScope: TCheckCiScope;
begin
  mScope := TCheckCiPlan.Scope([Change('Packages/Atlas.IDE.Editor/A.pas'), Change('Packages/Atlas.IDE.Base/B.pas'),
    Change('Packages/Atlas.IDE.Fremd/C.pas')], Known);
  Assert.AreEqual(2, Integer(Length(mScope.Packages)));
  Assert.AreEqual('Atlas.IDE.Base', mScope.Packages[0]);
  Assert.AreEqual('Atlas.IDE.Editor', mScope.Packages[1]);
end;

procedure TCheckCiPlanTests.ReadsOldTextsFromDiff;
var
  mTexts: TArray<TCheckCiOldText>;
begin
  mTexts := TCheckCiPlan.OldTexts('diff --git a/A.pas b/A.pas'#10'index 1..2 100644'#10'--- a/A.pas'#10'+++ b/A.pas'#10 +
    '@@ -1,4 +1,3 @@'#10' '#$FEFF'unit A;'#10'--- a/uses Alt;'#10'-uses B;'#10'+uses C;'#10''#10 +
    'diff --git a/X.pas b/X.pas'#10'Binary files a/X.pas and b/X.pas differ'#10 +
    'diff --git a/Mit Leer.pas b/Mit Leer.pas'#10'--- a/Mit Leer.pas'#9#10'+++ b/Mit Leer.pas'#9#10 +
    '@@ -1 +1 @@'#10'-alt'#10'\ No newline at end of file'#10'+neu'#10);
  Assert.AreEqual(2, Integer(Length(mTexts)));
  Assert.AreEqual('A.pas', mTexts[0].Path);
  Assert.AreEqual('unit A;'#10'-- a/uses Alt;'#10'uses B;'#10#10, mTexts[0].Text);
  Assert.AreEqual('Mit Leer.pas', mTexts[1].Path);
  Assert.AreEqual('alt'#10, mTexts[1].Text);
end;

procedure TCheckCiPlanTests.ParsesGitOutput;
var
  mChanges: TArray<TCheckCiChange>;
begin
  mChanges := TCheckCiPlan.ParseGit(
    'M'#9'Packages/Atlas.IDE.Base/A.pas'#10'A'#9'Packages/Atlas.IDE.Base/B.pas'#13#10 +
    'D'#9'docs/alt.md'#10'R087'#9'alt/C.pas'#9'Packages/Atlas.IDE.Base/C.pas'#10,
    'Tests/Neu.Tests.pas'#10);
  Assert.AreEqual(5, Integer(Length(mChanges)));
  Assert.AreEqual('Packages/Atlas.IDE.Base/A.pas', mChanges[0].Path);
  Assert.IsFalse(mChanges[0].Added);
  Assert.IsFalse(mChanges[0].UsesChanged);
  Assert.IsTrue(mChanges[1].Added);
  Assert.IsTrue(mChanges[2].Deleted);
  Assert.AreEqual('Packages/Atlas.IDE.Base/C.pas', mChanges[3].Path);
  // Umbenannt: Projektdateien und Testliste brauchen den neuen Namen wie bei einer neuen Unit.
  Assert.IsTrue(mChanges[3].Added);
  Assert.IsTrue(TCheckCiKind.NewUnit in TCheckCiPlan.KindsOf(mChanges[3]));
  Assert.AreEqual('Tests/Neu.Tests.pas', mChanges[4].Path);
  Assert.IsTrue(mChanges[4].Added);
end;

procedure TCheckCiPlanTests.ComparesUsesClauses;
const
  cOld = 'unit A;'#10'interface'#10'uses'#10'  System.SysUtils, // Kommentar'#10'  Atlas.B;'#10 +
    'implementation'#10'uses Atlas.C in ''..\C.pas'';'#10'begin Result := 1; end.';
begin
  Assert.AreEqual(3, Integer(Length(TCheckCiPlan.UsesOf(cOld))));
  Assert.AreEqual('atlas.c', TCheckCiPlan.UsesOf(cOld)[2]);
  // Andere Zeilen, Kommentare und Groß-/Kleinschreibung ändern die uses-Klausel nicht.
  Assert.IsTrue(TCheckCiPlan.SameUses(cOld, cOld.Replace('Result := 1', 'Result := 2').Replace('// Kommentar',
    '{ anders }').Replace('Atlas.B', 'atlas.b')));
  Assert.IsFalse(TCheckCiPlan.SameUses(cOld, cOld.Replace('Atlas.B;', 'Atlas.B, Atlas.D;')));
  Assert.IsFalse(TCheckCiPlan.SameUses('', cOld));
  Assert.IsTrue(TCheckCiPlan.SameUses('', 'unit A; interface implementation end.'));
end;

procedure TCheckCiPlanTests.DerivesKinds;
var
  mDeleted: TCheckCiChange;
begin
  Assert.IsTrue(TCheckCiPlan.KindsOf(Change('A/B.pas', True, True)) = [TCheckCiKind.UsesClause,
    TCheckCiKind.NewUnit, TCheckCiKind.SourceUnit]);
  Assert.IsTrue(TCheckCiPlan.KindsOf(Change('Tests/A.Tests.pas')) = [TCheckCiKind.SourceUnit, TCheckCiKind.Test]);
  Assert.IsTrue(TCheckCiPlan.KindsOf(Change('Application/AtlasServer.dproj')) = [TCheckCiKind.Project]);
  Assert.IsTrue(TCheckCiPlan.KindsOf(Change('schemas/atlas.schema.json')) = [TCheckCiKind.Setting]);
  Assert.IsTrue(TCheckCiPlan.KindsOf(Change('Packages/Atlas.IDE.Base/atlas-baseline.json')) =
    [TCheckCiKind.Baseline]);
  Assert.IsTrue(TCheckCiPlan.KindsOf(Change('A/Form.dfm')) = [TCheckCiKind.Form]);
  Assert.IsTrue(TCheckCiPlan.KindsOf(Change('docs/a.md')) = []);
  mDeleted := Change('A/B.pas');
  mDeleted.Deleted := True;
  Assert.IsTrue(TCheckCiPlan.KindsOf(mDeleted) = []);
end;

procedure TCheckCiPlanTests.ParsesTable;
var
  mTable: TCheckCiTable;
  mLanguage: TTextLanguage;
begin
  mTable := TCheckCiPlan.ParseTable('{"scripts":[{"script":"Tools/A.ps1","when":["uses","test"]}],' +
    '"hints":{"line-length":{"de":"umbrechen","en":"wrap"}}}');
  Assert.AreEqual(1, Integer(Length(mTable.Entries)));
  Assert.AreEqual('Tools/A.ps1', mTable.Entries[0].Script);
  Assert.IsTrue(mTable.Entries[0].Kinds = [TCheckCiKind.UsesClause, TCheckCiKind.Test]);
  mLanguage := TAtlasLocale.Language;
  try
    TAtlasLocale.Use(TTextLanguage.English);
    Assert.AreEqual('wrap', mTable.HintFor('line-length'));
    Assert.AreEqual('', mTable.HintFor('public-field'));
  finally
    TAtlasLocale.Use(mLanguage);
  end;
  Assert.WillRaise(
    procedure
    begin
      TCheckCiPlan.ParseTable('{"scripts":[{"script":"Tools/A.ps1","when":["sonstwas"]}]}');
    end, EArgumentException);
  Assert.WillRaise(
    procedure
    begin
      TCheckCiPlan.ParseTable('{"scripts":[{"when":["uses"]}]}');
    end, EArgumentException);
  Assert.WillRaise(
    procedure
    begin
      TCheckCiPlan.ParseTable('[]');
    end, EArgumentException);
end;

procedure TCheckCiPlanTests.SelectsScriptsByKind;
var
  mTable: TCheckCiTable;
  mScripts: TArray<TCheckCiScript>;
begin
  mTable := TCheckCiPlan.ParseTable('{"scripts":[{"script":"Tools/Deps.ps1","when":["uses","project"]},' +
    '{"script":"Tools/Forms.ps1","when":["form"]},{"script":"Tools/Tests.ps1","when":["newUnit","test"]}]}');
  mScripts := TCheckCiPlan.Scripts([Change('A/B.pas', True, True), Change('docs/a.md')], mTable);
  Assert.AreEqual(2, Integer(Length(mScripts)));
  Assert.AreEqual('Tools/Deps.ps1', mScripts[0].Script);
  Assert.IsTrue(mScripts[0].Kinds = [TCheckCiKind.UsesClause]);
  Assert.AreEqual('Tools/Tests.ps1', mScripts[1].Script);
  Assert.IsTrue(mScripts[1].Kinds = [TCheckCiKind.NewUnit]);
  Assert.AreEqual(0, Integer(Length(TCheckCiPlan.Scripts([Change('docs/a.md')], mTable))));
end;

/// <summary>Wurzel des Repositorys über dem Testprogramm (dort liegt Tools/CI/check-ci.json).</summary>
function RepositoryRoot: string;
begin
  Result := ExtractFilePath(ParamStr(0));
  while (Result <> '') and not TFile.Exists(TPath.Combine(Result, 'Tools/CI/check-ci.json'.Replace('/', PathDelim)))
    do
  begin
    if ExtractFilePath(ExcludeTrailingPathDelimiter(Result)) = Result then
    begin
      Exit('');
    end;
    Result := ExtractFilePath(ExcludeTrailingPathDelimiter(Result));
  end;
end;

procedure TCheckCiPlanTests.RepositoryTableIsValid;
var
  mRoot: string;
  mTable: TCheckCiTable;
  mEntry: TCheckCiTableEntry;
begin
  mRoot := RepositoryRoot;
  // Alle Bauwege laufen im Repository: Ohne es prüfte der Test still nichts (#4340).
  Assert.AreNotEqual('', mRoot, 'Repository über dem Programm nicht gefunden');
  mTable := TCheckCiPlan.ParseTable(TFile.ReadAllText(TPath.Combine(mRoot,
    TCheckCiPlan.cTableFile.Replace('/', PathDelim)), TEncoding.UTF8));
  Assert.IsTrue(Length(mTable.Entries) > 5);
  for mEntry in mTable.Entries do
  begin
    Assert.IsTrue(TFile.Exists(TPath.Combine(mRoot, mEntry.Script.Replace('/', PathDelim))), mEntry.Script);
  end;
  Assert.AreNotEqual('', mTable.HintFor('metric-exit-points'));
end;

const
  cGenerated = '{"files":[{"path":"docs/Regeln.md","script":"Tools/Update-RuleCatalog.ps1"},' +
    '{"path":"Src/Data*.pas","script":"Tools/Update-ConfigDoc.ps1"}]}';

procedure TCheckCiPlanTests.ParsesGeneratedTable;
var
  mEntries: TArray<TTextGeneratedFile>;
begin
  mEntries := TCheckCiPlan.ParseGenerated(cGenerated).Files;
  Assert.AreEqual(2, Integer(Length(mEntries)));
  Assert.AreEqual('Src/Data*.pas', mEntries[1].Path);
  Assert.AreEqual('Tools/Update-ConfigDoc.ps1', mEntries[1].Script);
  Assert.WillRaise(
    procedure
    begin
      TCheckCiPlan.ParseGenerated('[]');
    end, EArgumentException);
  Assert.WillRaise(
    procedure
    begin
      TCheckCiPlan.ParseGenerated('{"files":[{"path":"docs/Regeln.md"}]}');
    end, EArgumentException);
end;

procedure TCheckCiPlanTests.MatchesChangedGeneratedFiles;
var
  mChanged: TArray<TCheckCiGenerated>;
begin
  mChanged := TCheckCiPlan.GeneratedChanged(['docs/MCP.md', 'Src/DataB.pas', 'docs/Regeln.md', 'Src/Other.pas'],
    TCheckCiPlan.ParseGenerated(cGenerated).Files);
  Assert.AreEqual(2, Integer(Length(mChanged)));
  Assert.AreEqual('Src/DataB.pas', mChanged[0].Path);
  Assert.AreEqual('Tools/Update-ConfigDoc.ps1', mChanged[0].Script);
  Assert.AreEqual('docs/Regeln.md', mChanged[1].Path);
  Assert.AreEqual('Tools/Update-RuleCatalog.ps1', mChanged[1].Script);
  Assert.AreEqual(0, Integer(Length(TCheckCiPlan.GeneratedChanged(['docs/regeln.md'], TCheckCiPlan.ParseGenerated(
    cGenerated).Files))));
end;

procedure TCheckCiPlanTests.RepositoryGeneratedTableIsValid;
var
  mRoot: string;
  mEntry: TTextGeneratedFile;
  mTable: TTextGeneratedTable;
begin
  mRoot := RepositoryRoot;
  // Alle Bauwege laufen im Repository: Ohne es prüfte der Test still nichts (#4340).
  Assert.AreNotEqual('', mRoot, 'Repository über dem Programm nicht gefunden');
  mTable := TCheckCiPlan.ParseGenerated(TFile.ReadAllText(TPath.Combine(mRoot,
    TCheckCiPlan.cGeneratedFile.Replace('/', PathDelim)), TEncoding.UTF8));
  Assert.IsTrue(Length(mTable.Files) > 5);
  Assert.IsTrue(Length(mTable.Mixed) > 0);
  for mEntry in mTable.Files + mTable.Mixed do
  begin
    Assert.IsTrue(TFile.Exists(TPath.Combine(mRoot, mEntry.Script.Replace('/', PathDelim))), mEntry.Script);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCheckCiPlanTests);

end.
