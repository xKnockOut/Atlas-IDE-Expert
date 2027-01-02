unit Core.Linter.Corpus.List.Tests;

// Tests der Korpusliste für --run-corpus (#3857): Projekte mit Ordner oder Repository, Projektdatei oder "generate",
// Ziel der Prüfung und Befunde aus der JSON-Ausgabe von --check.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCorpusListTests = class
  public
    /// <summary>Ordner, Repository, Projektdatei, "generate", Speicher und Vorgaben werden gelesen.</summary>
    [Test]
    procedure ParseListReadsProjects;
    /// <summary>Fehlender Name, doppelter Name, Ordner und Repository zugleich, fremder Host, Projektdatei außerhalb:
    /// je ein Fehler, das Projekt fällt weg.</summary>
    [Test]
    procedure ParseListRejectsBadProjects;
    /// <summary>Kein JSON oder ohne Projekte: ein Fehler.</summary>
    [Test]
    procedure ParseListRejectsOtherInput;
    /// <summary>Nur "besitzer/name" gilt als Repository; die Adresse liegt auf github.com.</summary>
    [Test]
    procedure RepoUrlUsesGithub;
    /// <summary>"generate" prüft den Ordner, sonst die Projektdatei darin.</summary>
    [Test]
    procedure CheckTargetIsFolderOrProjectFile;
    /// <summary>Befunde aus der JSON-Ausgabe von --check: Pfad relativ zum Projekt mit "/", auch wenn --check ihn ab
    /// dem Ordner der Projektdatei oder absolut nennt; Zeile ab 1, Units = Dateien.</summary>
    [Test]
    procedure FindingsOfReadsCheckJson;
    /// <summary>Keine JSON-Ausgabe: keine Befunde und ein Fehlertext.</summary>
    [Test]
    procedure FindingsOfReportsUnreadableOutput;
    /// <summary>"indexUnits" 0: Prüfung ohne Symbolindex; mit Units und ohne das Feld nicht.</summary>
    [Test]
    procedure FindingsOfKnowsMissingIndex;
    /// <summary>#4620: "memoryMb" unter 1 nimmt die Vorgabe, sonst überschreiten die Läufe das Budget.</summary>
    [Test]
    procedure ProjectMemoryIsPositive;
  end;

implementation

uses
  System.SysUtils,
  Core.Linter.Corpus.List;

const
  cList =
    '{"parallel": 2, "memoryBudgetMb": 4096, "samplePerRule": 3, "projects": [' +
    '{"name": "jvcl", "repo": "jvcl/jvcl", "dproj": "generate"},' +
    '{"name": "Indy", "repo": "IndySockets/Indy", "dproj": "Lib/Indy.dproj", "memoryMb": 2048},' +
    '{"name": "eigen", "folder": "../Eigen"}]}';

{ TCorpusListTests }

procedure TCorpusListTests.ParseListReadsProjects;
var
  mList: TCorpusList;
  mErrors: TArray<string>;
begin
  mList := TCorpus.ParseList(cList, mErrors);
  Assert.AreEqual(NativeInt(0), NativeInt(Length(mErrors)), string.Join('; ', mErrors));
  Assert.AreEqual(NativeInt(3), NativeInt(Length(mList.Projects)));
  Assert.AreEqual(2, mList.Parallel);
  Assert.AreEqual(4096, mList.MemoryBudgetMb);
  Assert.AreEqual(3, mList.SamplePerRule);
  Assert.AreEqual('jvcl/jvcl', mList.Projects[0].Repo);
  Assert.AreEqual('', mList.Projects[0].ProjectFile, 'generate = ganzer Ordner');
  Assert.AreEqual(TCorpus.cDefaultMemoryMb, mList.Projects[0].MemoryMb);
  Assert.AreEqual('Lib/Indy.dproj', mList.Projects[1].ProjectFile);
  Assert.AreEqual(2048, mList.Projects[1].MemoryMb);
  Assert.AreEqual('../Eigen', mList.Projects[2].Folder);
  Assert.AreEqual('', mList.Projects[2].Repo);
  mList := TCorpus.ParseList('{"projects": [{"name": "a", "folder": "a"}]}', mErrors);
  Assert.AreEqual(TCorpus.cDefaultParallel, mList.Parallel);
  Assert.AreEqual(TCorpus.cDefaultBudgetMb, mList.MemoryBudgetMb);
  Assert.AreEqual(TCorpus.cDefaultSample, mList.SamplePerRule);
end;

procedure TCorpusListTests.ParseListRejectsBadProjects;
var
  mList: TCorpusList;
  mErrors: TArray<string>;
begin
  mList := TCorpus.ParseList('{"projects": [' +
    '{"folder": "a"},' +
    '{"name": "a", "folder": "a"},' +
    '{"name": "a", "folder": "b"},' +
    '{"name": "b", "folder": "b", "repo": "x/y"},' +
    '{"name": "c", "repo": "https://example.com/x/y"},' +
    '{"name": "d", "folder": "d", "dproj": "../d.dproj"},' +
    '{"name": "e/f", "folder": "e"},' +
    '{"name": "g"}]}', mErrors);
  Assert.AreEqual(NativeInt(1), NativeInt(Length(mList.Projects)));
  Assert.AreEqual('a', mList.Projects[0].Name);
  Assert.AreEqual(NativeInt(7), NativeInt(Length(mErrors)), string.Join('; ', mErrors));
end;

procedure TCorpusListTests.ParseListRejectsOtherInput;
var
  mErrors: TArray<string>;
begin
  Assert.AreEqual(NativeInt(0), NativeInt(Length(TCorpus.ParseList('', mErrors).Projects)));
  Assert.AreEqual(NativeInt(1), NativeInt(Length(mErrors)));
  TCorpus.ParseList('{"projects": []}', mErrors);
  Assert.AreEqual(NativeInt(1), NativeInt(Length(mErrors)));
end;

procedure TCorpusListTests.RepoUrlUsesGithub;
begin
  Assert.IsTrue(TCorpus.IsRepoName('IndySockets/Indy'));
  Assert.IsTrue(TCorpus.IsRepoName('synopse/mORMot2'));
  Assert.IsFalse(TCorpus.IsRepoName('Indy'));
  Assert.IsFalse(TCorpus.IsRepoName('a/b/c'));
  Assert.IsFalse(TCorpus.IsRepoName('../x'));
  Assert.IsFalse(TCorpus.IsRepoName('git@host:a/b'));
  Assert.AreEqual('https://github.com/IndySockets/Indy.git', TCorpus.RepoUrl('IndySockets/Indy'));
end;

procedure TCorpusListTests.CheckTargetIsFolderOrProjectFile;
var
  mProject: TCorpusProject;
begin
  mProject := Default(TCorpusProject);
  Assert.AreEqual('/k/jvcl', TCorpus.CheckTarget(mProject, '/k/jvcl'));
  mProject.ProjectFile := 'Lib/Indy.dproj';
  Assert.AreEqual(IncludeTrailingPathDelimiter('/k/Indy') + 'Lib' + PathDelim + 'Indy.dproj',
    TCorpus.CheckTarget(mProject, '/k/Indy'));
end;

procedure TCorpusListTests.FindingsOfReadsCheckJson;
var
  mFindings: TArray<TCorpusFinding>;
  mUnits: Integer;
  mWithoutIndex: Boolean;
  mError: string;
begin
  mFindings := TCorpus.FindingsOf('Indy', '/k/liste/../Indy', '/k/liste/../Indy/Lib', '{"files": [' +
    '{"path": "IdTCP.pas", "findings": [{"rule": "unused-variable", "range": {"start": ' +
    '{"line": 11, "character": 2}}}, {"rule": "empty-except", "range": {"start": {"line": 0}}}]},' +
    '{"path": "..\\Src\\IdGlobal.pas", "findings": [{"rule": "empty-except"}]},' +
    '{"path": "/k/Indy/Test/T.pas", "findings": [{"rule": "empty-except"}]},' +
    '{"path": "../../Andere/X.pas", "findings": [{"rule": "empty-except"}]},' +
    '{"path": "IdOhne.pas", "findings": []}], "summary": {"files": 5}}', mUnits, mWithoutIndex, mError);
  Assert.AreEqual('', mError);
  Assert.AreEqual(5, mUnits);
  Assert.AreEqual(NativeInt(5), NativeInt(Length(mFindings)));
  Assert.AreEqual('Indy', mFindings[0].Project);
  Assert.AreEqual('Lib/IdTCP.pas', mFindings[0].FileName);
  Assert.AreEqual(12, mFindings[0].Line);
  Assert.AreEqual('unused-variable', mFindings[0].RuleId);
  Assert.AreEqual(1, mFindings[1].Line);
  Assert.AreEqual('Src/IdGlobal.pas', mFindings[2].FileName);
  Assert.AreEqual('Test/T.pas', mFindings[3].FileName, 'absolut');
  Assert.AreEqual('../Andere/X.pas', mFindings[4].FileName, 'außerhalb des Projekts');
end;

procedure TCorpusListTests.FindingsOfReportsUnreadableOutput;
var
  mUnits: Integer;
  mWithoutIndex: Boolean;
  mError: string;
begin
  Assert.AreEqual(NativeInt(0), NativeInt(Length(TCorpus.FindingsOf('x', '/k', '/k', 'Fehler: kein Projekt',
    mUnits, mWithoutIndex, mError))));
  Assert.AreEqual(0, mUnits);
  Assert.IsTrue(mError.Contains('kein Projekt'), mError);
end;

procedure TCorpusListTests.FindingsOfKnowsMissingIndex;

  function WithoutIndex(const AField: string): Boolean;
  var
    mUnits: Integer;
    mError: string;
  begin
    TCorpus.FindingsOf('x', '/k', '/k', '{"files": [{"path": "A.pas", "findings": []}]' + AField + '}', mUnits, Result,
      mError);
    Assert.AreEqual('', mError);
  end;

begin
  Assert.IsTrue(WithoutIndex(', "indexUnits": 0'));
  Assert.IsFalse(WithoutIndex(', "indexUnits": 12'));
  Assert.IsFalse(WithoutIndex(''));
end;

procedure TCorpusListTests.ProjectMemoryIsPositive;
var
  mList: TCorpusList;
  mErrors: TArray<string>;
begin
  mList := TCorpus.ParseList('{"projects": [{"name": "a", "folder": "a", "memoryMb": 0},' +
    '{"name": "b", "folder": "b", "memoryMb": -512}]}', mErrors);
  Assert.AreEqual(TCorpus.cDefaultMemoryMb, mList.Projects[0].MemoryMb);
  Assert.AreEqual(TCorpus.cDefaultMemoryMb, mList.Projects[1].MemoryMb);
end;

initialization
  TDUnitX.RegisterTestFixture(TCorpusListTests);

end.
