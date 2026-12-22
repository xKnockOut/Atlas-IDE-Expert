unit Atlas.Text.GeneratedFiles.Tests;

// Tests für die Liste der erzeugten Dateien (Atlas.Text.GeneratedFiles, #3855): Lesen der Tabelle mit reinen und
// gemischten Dateien, Zuordnung eines Pfads, Unterschied nur in den Zahlen der Regelzeilen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextGeneratedFilesTests = class
  public
    /// <summary>Reine Dateien unter files, gemischte samt Kennzeichen ihrer Zeilen unter mixed.</summary>
    [Test]
    procedure ReadsFilesAndMixedFiles;
    /// <summary>Ohne mixed bleibt die Liste gültig; ohne files, path, script oder numbersIn ist sie es nicht.
    /// </summary>
    [Test]
    procedure RejectsIncompleteTables;
    /// <summary>Der Pfad passt auf den Eintrag mit Platzhalter, Groß-/Kleinschreibung zählt wie in Git.</summary>
    [Test]
    procedure FindsEntryByPath;
    /// <summary>Nur Ziffern in Zeilen mit einem Kennzeichen zählen als erzeugt (Groß-/Kleinschreibung egal).
    /// </summary>
    [Test]
    procedure RecognizesNumbersOnly;
    /// <summary>Gleicher Text, Text von Hand oder Zahlen in anderen Zeilen: nichts Erzeugtes geändert.</summary>
    [Test]
    procedure IgnoresTextWrittenByHand;
    /// <summary>Zeilenenden zählen nicht: Git liefert #10, die Datei hat #13#10.</summary>
    [Test]
    procedure IgnoresLineEndings;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.GeneratedFiles;

const
  cTable = '{"files":[{"path":"docs/Regeln.md","script":"Tools/Update-RuleCatalog.ps1"},' +
    '{"path":"Src/Data*.pas","script":"Tools/Update-ConfigDoc.ps1"}],' +
    '"mixed":[{"path":"README.md","script":"Tools/Update-RuleCatalog.ps1","numbersIn":["check rules","Prüfregeln"]}]}';

function Mixed: TTextGeneratedFile;
begin
  Result := Default(TTextGeneratedFile);
  Result.NumbersIn := ['check rules', 'Prüfregeln'];
end;

procedure TTextGeneratedFilesTests.ReadsFilesAndMixedFiles;
var
  mTable: TTextGeneratedTable;
begin
  Assert.IsTrue(TTextGeneratedFiles.TryParse(cTable, mTable));
  Assert.AreEqual(2, Integer(Length(mTable.Files)));
  Assert.AreEqual('Src/Data*.pas', mTable.Files[1].Path);
  Assert.AreEqual('Tools/Update-ConfigDoc.ps1', mTable.Files[1].Script);
  Assert.AreEqual(1, Integer(Length(mTable.Mixed)));
  Assert.AreEqual('README.md', mTable.Mixed[0].Path);
  Assert.AreEqual('Tools/Update-RuleCatalog.ps1', mTable.Mixed[0].Script);
  Assert.AreEqual('check rules|Prüfregeln', string.Join('|', mTable.Mixed[0].NumbersIn));
end;

procedure TTextGeneratedFilesTests.RejectsIncompleteTables;
var
  mTable: TTextGeneratedTable;
begin
  Assert.IsTrue(TTextGeneratedFiles.TryParse('{"files":[]}', mTable));
  Assert.IsFalse(TTextGeneratedFiles.TryParse('', mTable));
  Assert.IsFalse(TTextGeneratedFiles.TryParse('[]', mTable));
  Assert.IsFalse(TTextGeneratedFiles.TryParse('{"mixed":[]}', mTable));
  Assert.IsFalse(TTextGeneratedFiles.TryParse('{"files":[{"path":"a.md"}]}', mTable));
  Assert.IsFalse(TTextGeneratedFiles.TryParse('{"files":[{"script":"a.ps1"}]}', mTable));
  Assert.IsFalse(TTextGeneratedFiles.TryParse('{"files":[],"mixed":[{"path":"a.md","script":"a.ps1"}]}', mTable));
  Assert.AreEqual(0, Integer(Length(mTable.Mixed)));
end;

procedure TTextGeneratedFilesTests.FindsEntryByPath;
var
  mTable: TTextGeneratedTable;
  mFile: TTextGeneratedFile;
begin
  Assert.IsTrue(TTextGeneratedFiles.TryParse(cTable, mTable));
  Assert.IsTrue(TTextGeneratedFiles.Find(mTable.Files, 'Src/DataB.pas', mFile));
  Assert.AreEqual('Tools/Update-ConfigDoc.ps1', mFile.Script);
  Assert.AreEqual('Src/DataB.pas', mFile.Path);
  Assert.IsFalse(TTextGeneratedFiles.Find(mTable.Files, 'docs/regeln.md', mFile));
  Assert.IsFalse(TTextGeneratedFiles.Find(mTable.Files, 'README.md', mFile));
  // Pfade aus dem Editor (Windows) ohne Groß-/Kleinschreibung.
  Assert.IsTrue(TTextGeneratedFiles.FindFile(mTable.Files, 'docs/regeln.md', mFile));
  Assert.AreEqual('docs/regeln.md', mFile.Path);
  Assert.IsFalse(TTextGeneratedFiles.FindFile(mTable.Files, 'readme.md', mFile));
end;

procedure TTextGeneratedFilesTests.RecognizesNumbersOnly;
begin
  Assert.IsTrue(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, 'a'#10'**12 check rules** in 4 parts',
    'a'#10'**130 check rules** in 4 parts'));
  Assert.IsTrue(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, '12 Check Rules', '13 Check Rules'));
  Assert.IsTrue(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, '9 Prüfregeln', '10 Prüfregeln'));
end;

procedure TTextGeneratedFilesTests.IgnoresTextWrittenByHand;
begin
  Assert.IsFalse(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, '12 check rules', '12 check rules'));
  Assert.IsFalse(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, '12 check rules'#10'alt', '13 check rules'#10'neu'));
  Assert.IsFalse(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, 'Delphi 12', 'Delphi 13'));
  Assert.IsFalse(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, '12 check rules', '12 check rules'#10));
end;

procedure TTextGeneratedFilesTests.IgnoresLineEndings;
begin
  Assert.IsTrue(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, '12 check rules'#10'b'#10, '13 check rules'#13#10'b'#13#10));
  Assert.IsFalse(TTextGeneratedFiles.OnlyNumbersChanged(Mixed, '12 check rules'#10'b', '12 check rules'#13#10'b'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextGeneratedFilesTests);

end.
