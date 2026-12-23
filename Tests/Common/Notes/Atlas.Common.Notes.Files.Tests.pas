unit Atlas.Common.Notes.Files.Tests;

// Tests des Lesens der Ablage für get_notes (#3335): Notizbuch (Format 1) und Lesezeichen-Datei (Format 2) lesen,
// Pfade relativ und mit $(BDS) auflösen, Notizbücher der Projekte unter der Wurzel finden, nur lesend, und Zeilen
// gegen den aktuellen Text neu verankern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCodeMarkFilesTests = class
  private
    FFolder: string;
    procedure WriteText(const AName, AText: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Notizen mit Text, Zeile, Anker und Zeit; ohne Kennung oder Datei übergangen.</summary>
    [Test]
    procedure ParseNotesReadsFormatOne;
    /// <summary>Notizen in Quellen der IDE stehen wie Lesezeichen mit $(Name) im Notizbuch (#3337).</summary>
    [Test]
    procedure ParseNotesResolvesVariables;
    /// <summary>Ein höheres Format oder kaputtes JSON liest sich nicht.</summary>
    [Test]
    procedure ParseNotesRejectsHigherFormat;
    /// <summary>Lesezeichen: Name, relative Pfade, $(BDS), verlorene; unbekannte Variable gilt als nicht gefunden.
    /// </summary>
    [Test]
    procedure ParseBookmarksResolvesPaths;
    /// <summary>#3337: Variablen des Bibliothekspfads kommen mit der Umgebung der IDE zum Server.</summary>
    [Test]
    procedure ParseBookmarksKnowsEnvironment;
    /// <summary>Aus der Umgebung kommt nur ein Ordner am Anfang des Pfads: Andere Werte (Schlüssel, Kennwörter)
    /// und Variablen mitten im Pfad bleiben als $(Name) stehen.</summary>
    [Test]
    procedure ParseBookmarksKeepsOtherEnvironmentClosed;
    /// <summary>Nur Notizbücher, deren Projekt unter der Wurzel liegt; der Ordner bleibt unverändert.</summary>
    [Test]
    procedure ReadNoteBooksKeepsProjectsUnderRoot;
    /// <summary>Lesezeichen beider Dateien neben dem Projekt, jedes einmal; ohne Datei AFound False.</summary>
    [Test]
    procedure ReadBookmarksMergesLocalAndShared;
    /// <summary>Zeilen folgen dem Text auf der Platte; fehlt die Zeile oder die Datei, ist der Eintrag verwaist.
    /// </summary>
    [Test]
    procedure RelocateFollowsTextOnDisk;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Notes.Contract,
  Atlas.Common.Notes.Files,
  Atlas.Tests.TempFolder;

const
  /// <summary>Umgebungsvariable, deren Wert ein vorhandener Ordner ist.</summary>
  cFolderVariable = {$IFDEF MSWINDOWS}'TEMP'{$ELSE}'HOME'{$ENDIF};
  cKunde = 'unit Kunde;'#13#10'interface'#13#10'implementation'#13#10'function Runde(X: Double): Integer;'#13#10 +
    'begin'#13#10'  Result := Round(X);'#13#10'end;'#13#10'end.'#13#10;

function NoteJson(const AId, AFile, ALineText: string; ALine: Integer): string;
begin
  Result := Format('{"id":%s,"file":%s,"line":%d,"text":"Rundung\nprüfen","lineText":%s,' +
    '"created":"2026-11-28T09:30:00Z"}', [TJsonText.Quote(AId), TJsonText.Quote(AFile), ALine,
    TJsonText.Quote(ALineText)]);
end;

function NoteBookJson(const AProject, ANotes: string): string;
begin
  Result := Format('{"format":1,"project":%s,"notes":[%s]}', [TJsonText.Quote(AProject), ANotes]);
end;

procedure TCodeMarkFilesTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-notes-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}',
    ''));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TCodeMarkFilesTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TCodeMarkFilesTests.WriteText(const AName, AText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(TPath.Combine(FFolder, AName)));
  TFile.WriteAllText(TPath.Combine(FFolder, AName), AText, TEncoding.UTF8);
end;

procedure TCodeMarkFilesTests.ParseNotesReadsFormatOne;
var
  mBook: TCodeMarkBook;
begin
  Assert.IsTrue(TCodeMarkFiles.ParseNotes(NoteBookJson('P.dproj', NoteJson('n1', 'K.pas', 'Result := 1;', 4) +
    ',' + NoteJson('', 'K.pas', 'x', 1) + ',' + NoteJson('n3', '', 'x', 1)), nil, mBook));
  Assert.AreEqual('P.dproj', mBook.Project);
  Assert.AreEqual(1, Integer(Length(mBook.Marks)), 'ohne Kennung oder Datei übergangen');
  Assert.IsTrue(mBook.Marks[0].Kind = TCodeMarkKind.Note);
  Assert.AreEqual('n1', mBook.Marks[0].Id);
  Assert.AreEqual('Rundung'#10'prüfen', mBook.Marks[0].Text);
  Assert.AreEqual(3, mBook.Marks[0].Line);
  Assert.AreEqual('Result := 1;', mBook.Marks[0].Anchor.Anchor.Text);
  Assert.IsTrue(mBook.Marks[0].Created > 0, 'Zeit gelesen');
end;

procedure TCodeMarkFilesTests.ParseNotesResolvesVariables;
var
  mBook: TCodeMarkBook;
begin
  Assert.IsTrue(TCodeMarkFiles.ParseNotes(NoteBookJson('P.dproj', NoteJson('n1', '$(BDS)\source\Vcl.pas', 'x', 1) +
    ',' + NoteJson('n2', '$(UNBEKANNT)\a.pas', 'x', 1) + ',' + NoteJson('n3', 'C:\P\K.pas', 'x', 1)),
    [TPair<string, string>.Create('BDS', FFolder)], mBook));
  Assert.AreEqual(TPath.Combine(TPath.Combine(FFolder, 'source'), 'Vcl.pas'), mBook.Marks[0].FileName);
  Assert.IsFalse(mBook.Marks[0].Orphaned);
  Assert.IsTrue(mBook.Marks[1].FileName.StartsWith('$(UNBEKANNT)'), mBook.Marks[1].FileName);
  Assert.IsTrue(mBook.Marks[1].Orphaned, 'unbekannte Variable');
  Assert.AreEqual('C:\P\K.pas', mBook.Marks[2].FileName, 'voller Pfad unverändert');
end;

procedure TCodeMarkFilesTests.ParseNotesRejectsHigherFormat;
var
  mBook: TCodeMarkBook;
begin
  Assert.IsFalse(TCodeMarkFiles.ParseNotes('{"format":2,"project":"P.dproj","notes":[]}', nil, mBook));
  Assert.IsFalse(TCodeMarkFiles.ParseNotes('kein JSON', nil, mBook));
end;

procedure TCodeMarkFilesTests.ParseBookmarksResolvesPaths;
const
  cJson = '{"format":2,"bookmarks":[' +
    '{"id":"b1","name":"Achsenteilung","file":"Source/Kunde.pas","line":6,"lineText":"Result := Round(X);"},' +
    '{"id":"b2","kind":"quick","number":3,"file":"$(BDS)/source/Vcl.pas","line":2,"lost":true},' +
    '{"id":"b3","name":"weg","file":"$(UNBEKANNT)/a.pas","line":1}]}';
var
  mMarks: TArray<TCodeMark>;
begin
  mMarks := TCodeMarkFiles.ParseBookmarks(cJson, FFolder, [TPair<string, string>.Create('BDS', FFolder)], True);
  Assert.AreEqual(3, Integer(Length(mMarks)));
  Assert.IsTrue(mMarks[0].Kind = TCodeMarkKind.Bookmark);
  Assert.AreEqual('Achsenteilung', mMarks[0].Text);
  Assert.AreEqual(ExpandFileName(TPath.Combine(TPath.Combine(FFolder, 'Source'), 'Kunde.pas')), mMarks[0].FileName);
  Assert.AreEqual(5, mMarks[0].Line);
  Assert.IsTrue(mMarks[0].Shared);
  Assert.IsFalse(mMarks[0].Orphaned);
  Assert.AreEqual('', mMarks[1].Text, 'schnelles Lesezeichen ohne Namen');
  Assert.AreEqual(TPath.Combine(TPath.Combine(FFolder, 'source'), 'Vcl.pas'), mMarks[1].FileName);
  Assert.IsTrue(mMarks[1].Orphaned, 'lost');
  Assert.IsTrue(mMarks[2].Orphaned, 'unbekannte Variable');
  Assert.AreEqual(0, Integer(Length(TCodeMarkFiles.ParseBookmarks('{"format":3,"bookmarks":[]}', FFolder, nil,
    False))));
end;

procedure TCodeMarkFilesTests.ParseBookmarksKnowsEnvironment;
var
  mMarks: TArray<TCodeMark>;
begin
  mMarks := TCodeMarkFiles.ParseBookmarks('{"format":2,"bookmarks":[' +
    '{"id":"b1","name":"Lib","file":"$(' + cFolderVariable + ')/a.pas","line":1}]}', FFolder, nil, True);
  Assert.AreEqual(1, Integer(Length(mMarks)));
  Assert.IsFalse(mMarks[0].Orphaned);
  Assert.AreEqual(TPath.Combine(GetEnvironmentVariable(cFolderVariable), 'a.pas'), mMarks[0].FileName);
end;

procedure TCodeMarkFilesTests.ParseBookmarksKeepsOtherEnvironmentClosed;
var
  mStored: string;
  mMarks: TArray<TCodeMark>;
begin
  // PATH gibt es unter Windows und Linux; der Wert ist eine Liste und damit kein Ordner.
  for mStored in TArray<string>.Create('$(PATH)/a.pas', 'Sub/$(PATH)/a.pas', '//fremd.example/$(PATH)/a.pas',
    '//fremd.example/$(' + cFolderVariable + ')/a.pas', '$(' + cFolderVariable + ')/$(PATH)/a.pas') do
  begin
    mMarks := TCodeMarkFiles.ParseBookmarks('{"format":2,"bookmarks":[{"id":"b1","name":"Lib","file":"' + mStored +
      '","line":1}]}', FFolder, nil, True);
    Assert.AreEqual(1, Integer(Length(mMarks)), mStored);
    Assert.IsTrue(mMarks[0].Orphaned, mStored);
    Assert.AreEqual(mStored.Replace('/', PathDelim), mMarks[0].FileName);
  end;
end;

procedure TCodeMarkFilesTests.ReadNoteBooksKeepsProjectsUnderRoot;
var
  mRoot, mNotes: string;
  mBooks: TArray<TCodeMarkBook>;
begin
  mRoot := TPath.Combine(FFolder, 'Repo');
  mNotes := TPath.Combine(FFolder, 'Notes');
  WriteText(TPath.Combine('Notes', 'a.json'), NoteBookJson(TPath.Combine(mRoot, 'Demo.dproj'),
    NoteJson('n1', TPath.Combine(mRoot, 'Kunde.pas'), 'Result := Round(X);', 6)));
  WriteText(TPath.Combine('Notes', 'b.json'), NoteBookJson(TPath.Combine(FFolder, 'Fremd.dproj'), ''));
  WriteText(TPath.Combine('Notes', 'c.json'), 'kaputt');
  mBooks := TCodeMarkFiles.ReadNoteBooks(mNotes, mRoot, nil);
  Assert.AreEqual(1, Integer(Length(mBooks)));
  Assert.AreEqual(TPath.Combine(mRoot, 'Demo.dproj'), mBooks[0].Project);
  Assert.AreEqual('kaputt', TFile.ReadAllText(TPath.Combine(mNotes, 'c.json')), 'nichts beiseitegelegt');
  Assert.IsFalse(FileExists(TPath.Combine(mNotes, 'c.json.defekt')));
  Assert.AreEqual(0, Integer(Length(TCodeMarkFiles.ReadNoteBooks(TPath.Combine(FFolder, 'fehlt'), mRoot, nil))));
end;

procedure TCodeMarkFilesTests.ReadBookmarksMergesLocalAndShared;
const
  cOne = '{"format":2,"bookmarks":[{"id":"b1","name":"Team","file":"Kunde.pas","line":1}]}';
  cBoth = '{"format":2,"bookmarks":[{"id":"b1","name":"Lokal","file":"Kunde.pas","line":1},' +
    '{"id":"b2","name":"Zwei","file":"Kunde.pas","line":2}]}';
var
  mMarks: TArray<TCodeMark>;
  mFound: Boolean;
begin
  mMarks := TCodeMarkFiles.ReadBookmarks([FFolder], nil, mFound);
  Assert.IsFalse(mFound);
  Assert.AreEqual(0, Integer(Length(mMarks)));
  WriteText(TCodeMarkFiles.cSharedBookmarks, cOne);
  WriteText(TCodeMarkFiles.cLocalBookmarks, cBoth);
  mMarks := TCodeMarkFiles.ReadBookmarks([FFolder, IncludeTrailingPathDelimiter(FFolder)], nil, mFound);
  Assert.IsTrue(mFound);
  Assert.AreEqual(2, Integer(Length(mMarks)), 'jede Kennung und jeder Ordner einmal');
  Assert.AreEqual('Team', mMarks[0].Text, 'die Datei des Teams zuerst');
  Assert.IsTrue(mMarks[0].Shared);
  Assert.AreEqual('Zwei', mMarks[1].Text);
  Assert.IsFalse(mMarks[1].Shared);
end;

procedure TCodeMarkFilesTests.RelocateFollowsTextOnDisk;
var
  mBook: TCodeMarkBook;
  mMarks: TArray<TCodeMark>;
begin
  Assert.IsTrue(TCodeMarkFiles.ParseNotes(NoteBookJson('P.dproj', NoteJson('n1', 'Kunde.pas',
    'Result := Round(X);', 2) + ',' + NoteJson('n2', 'Kunde.pas', 'gibt es nicht', 2) + ',' +
    NoteJson('n3', 'Fehlt.pas', 'Result := Round(X);', 2)), nil, mBook));
  mMarks := mBook.Marks;
  TCodeMarkFiles.Relocate(mMarks,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AFileName = 'Kunde.pas';
      AText := cKunde;
    end);
  Assert.AreEqual(5, mMarks[0].Line, 'Zeile gefolgt');
  Assert.IsFalse(mMarks[0].Orphaned);
  Assert.IsTrue(mMarks[1].Orphaned, 'Zeile fehlt');
  Assert.IsTrue(mMarks[2].Orphaned, 'Datei fehlt');
end;

initialization
  TDUnitX.RegisterTestFixture(TCodeMarkFilesTests);

end.
