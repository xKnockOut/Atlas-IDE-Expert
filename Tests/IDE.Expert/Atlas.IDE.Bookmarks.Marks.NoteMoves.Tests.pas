unit Atlas.IDE.Bookmarks.Marks.NoteMoves.Tests;

// Suche nach der neuen Datei einer verschobenen Methode (#3334): Anfrage an die Symbolsuche des Servers und Dateien aus
// seiner Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteMovesTests = class
  public
    /// <summary>Gesucht wird die Klasse (Methodennamen wie Create gibt es zu oft), ohne Klasse die Routine.</summary>
    [Test]
    procedure AsksForClassOrRoutine;
    /// <summary>Nur Treffer mit genau diesem Namen samt umgebender Klasse zählen, jede Datei einmal.</summary>
    [Test]
    procedure FilesDeclareExactlyThatClass;
    [Test]
    procedure FilesOfNestedClassAndRoutine;
    [Test]
    procedure UnusableAnswerGivesNoFiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Uris,
  Atlas.IDE.Bookmarks.Marks.NoteMoves;

function Symbol(const AName, AContainer, AFileName: string): string;
begin
  Result := Format('{"name": "%s", "kind": 5, "containerName": "%s", "location": {"uri": "%s", "range": {}}}',
    [AName, AContainer, TTextUris.FromPath(AFileName)]);
end;

{ TAtlasNoteMovesTests }

procedure TAtlasNoteMovesTests.AsksForClassOrRoutine;
begin
  Assert.AreEqual('{"query":"TKunde"}', TAtlasNoteMoves.RequestOf('TKunde.Runde'));
  Assert.AreEqual('{"query":"TInnen"}', TAtlasNoteMoves.RequestOf('TKunde.TInnen.Create'));
  Assert.AreEqual('{"query":"Runde"}', TAtlasNoteMoves.RequestOf('Runde'));
  Assert.AreEqual('', TAtlasNoteMoves.RequestOf(''));
end;

procedure TAtlasNoteMovesTests.FilesDeclareExactlyThatClass;
var
  mFiles: TArray<string>;
begin
  mFiles := TAtlasNoteMoves.FilesOf('[' + Symbol('TKunde', 'Verkauf.Kunde', 'C:\P\Verkauf.Kunde.pas') + ',' +
    Symbol('tkunde', 'Verkauf.Kunde', 'C:\P\Verkauf.Kunde.pas') + ',' +
    Symbol('TKundeListe', 'Verkauf.Kunde', 'C:\P\Liste.pas') + ',' +
    Symbol('TKunde', 'Alt.TAussen', 'C:\P\Alt.pas') + ',' +
    Symbol('TKunde', 'Neu', 'C:\P\Neu.pas') + ']', 'TKunde.Runde');
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('C:\P\Verkauf.Kunde.pas', mFiles[0]);
  Assert.AreEqual('C:\P\Neu.pas', mFiles[1]);
end;

procedure TAtlasNoteMovesTests.FilesOfNestedClassAndRoutine;
var
  mFiles: TArray<string>;
begin
  mFiles := TAtlasNoteMoves.FilesOf('[' + Symbol('TInnen', 'Neu.TKunde', 'C:\P\Neu.pas') + ',' +
    Symbol('TInnen', 'Neu2', 'C:\P\Neu2.pas') + ']', 'TKunde.TInnen.Create');
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('C:\P\Neu.pas', mFiles[0]);
  mFiles := TAtlasNoteMoves.FilesOf('[' + Symbol('Runde', 'Rechnen', 'C:\P\Rechnen.pas') + ',' +
    Symbol('Runde', 'Kunde.TKunde', 'C:\P\Kunde.pas') + ']', 'Runde');
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('C:\P\Rechnen.pas', mFiles[0]);
end;

procedure TAtlasNoteMovesTests.UnusableAnswerGivesNoFiles;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasNoteMoves.FilesOf('', 'TKunde.Runde'))));
  Assert.AreEqual(0, Integer(Length(TAtlasNoteMoves.FilesOf('{"error": 1}', 'TKunde.Runde'))));
  Assert.AreEqual(0, Integer(Length(TAtlasNoteMoves.FilesOf('[1, {"name": "TKunde"}]', 'TKunde.Runde'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoteMovesTests);

end.
