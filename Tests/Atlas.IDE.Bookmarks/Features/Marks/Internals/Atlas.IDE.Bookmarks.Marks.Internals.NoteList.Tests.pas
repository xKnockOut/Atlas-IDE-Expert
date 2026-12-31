unit Atlas.IDE.Bookmarks.Marks.Internals.NoteList.Tests;

// Texte der Notizliste: gekürzter Pfad (#3337) und Zusatz „Zeile geändert“ (#3334). Die Liste im Ergebnisfenster prüft
// Atlas.IDE.Bookmarks.Marks.Hosting.NoteDialog.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteListTextTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure GroupShowsShortPath;
    [Test]
    procedure ChangedLineIsNamed;
    /// <summary>Eine verwaiste Notiz hat keine Zeile mehr, die sich geändert haben könnte.</summary>
    [Test]
    procedure OrphanHasNoChangedLine;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteList,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths;

const
  cFile = 'C:\Projekte\Kunde.pas';

/// <summary>Notiz „Rundung“ in Zeile 42 von AFileName.</summary>
function Note(const AFileName: string): TAtlasNote;
begin
  Result := Default(TAtlasNote);
  Result.FileName := AFileName;
  Result.Text := 'Rundung';
  Result.Anchor.Line := 41;
end;

{ TAtlasNoteListTextTests }

procedure TAtlasNoteListTextTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  TAtlasMarkPaths.Use(nil);
end;

procedure TAtlasNoteListTextTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasNoteListTextTests.GroupShowsShortPath;
var
  mGroup: TAtlasNoteGroup;
begin
  mGroup := Default(TAtlasNoteGroup);
  mGroup.FileName := cFile;
  mGroup.Notes := [Note(cFile)];
  Assert.AreEqual(cFile + ' (1)', TAtlasNotesList.GroupText(mGroup));
  mGroup.FileName := 'C:\Projekte\Kundenverwaltung\Source\Fachlogik\Stammdaten\Kunde.Stammdaten.pas';
  Assert.AreEqual(TAtlasMarkPaths.Short(mGroup.FileName) + ' (1)', TAtlasNotesList.GroupText(mGroup));
  Assert.IsTrue(TAtlasNotesList.GroupText(mGroup).Contains('…'), TAtlasNotesList.GroupText(mGroup));
  Assert.AreEqual(cFile + ', Zeile 42: Rundung', TAtlasNotesList.NoteText(Note(cFile), True));
end;

procedure TAtlasNoteListTextTests.ChangedLineIsNamed;
var
  mNote: TAtlasNote;
begin
  mNote := Note(cFile);
  Assert.AreEqual('42: Rundung', TAtlasNotesList.NoteText(mNote, False));
  mNote.LineChanged := True;
  Assert.AreEqual('42: Rundung · Zeile geändert', TAtlasNotesList.NoteText(mNote, False));
end;

procedure TAtlasNoteListTextTests.OrphanHasNoChangedLine;
var
  mNote: TAtlasNote;
begin
  mNote := Note(cFile);
  mNote.LineChanged := True;
  mNote.Orphaned := True;
  Assert.AreEqual(cFile + ', Zeile 42: Rundung', TAtlasNotesList.NoteText(mNote, True));
end;

end.
