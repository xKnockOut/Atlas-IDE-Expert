unit Atlas.IDE.Bookmarks.Marks.Internals.NoteShelf.Tests;

// Notizbücher je Projekt: Speicher zwischen Open und Close, Platte, Zuordnung der Dateien.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.MarksIde,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteShelf;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteShelfTests = class
  private
    FShelf: TAtlasNoteShelf;
    FFolder: string;
    FFile: string;
    FHost: TTestMarksHost;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure KeepsBooksWhileOpen;
    [Test]
    procedure WritesToDiskAfterClose;
    [Test]
    procedure KnowsTheBookOfAResolvedFile;
    [Test]
    procedure ReportsAFailedSave;
    [Test]
    procedure RelocateFollowsTheText;
    [Test]
    procedure RelocateOrphansAMissingFile;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Atlas.Text.Anchors.Line,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore;

/// <summary>Notizbuch zu AProject mit einer Notiz an „procedure Run;“.</summary>
function BookWithNote(const AProject, AFile, AText: string): TAtlasNoteBook;
begin
  Result := TAtlasNoteBook.Create(AProject);
  Result.Add(AFile, TAtlasLineAnchors.Lines(AText), 1, 'Notiz', EncodeDate(2026, 12, 31));
end;

{ TAtlasNoteShelfTests }

procedure TAtlasNoteShelfTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasNoteShelf' + IntToStr(Random(1000000)));
  FHost := TTestMarksHost.Create;
  FHost.Project := TPath.Combine(FFolder, 'P.dproj');
  FFile := TPath.Combine(FFolder, 'U.pas');
  FHost.Text := 'unit U;'#10'procedure Run;'#10'begin'#10'end;';
  FShelf := TAtlasNoteShelf.Create;
  FShelf.Folder := FFolder;
end;

procedure TAtlasNoteShelfTests.TearDown;
begin
  FreeAndNil(FShelf);
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FFile := '';
  FreeAndNil(FHost);
end;

procedure TAtlasNoteShelfTests.KeepsBooksWhileOpen;
begin
  FShelf.Open(FHost.Base);
  Assert.IsTrue(FShelf.IsOpen);
  FShelf.Put(BookWithNote(FHost.Project, FFile, FHost.Text));
  Assert.AreEqual(1, FShelf.Book(FHost.Project).Count, 'im Speicher');
  FShelf.Close;
  Assert.IsFalse(FShelf.IsOpen);
  Assert.AreEqual(0, FShelf.Book(FHost.Project).Count, 'Put schreibt nicht auf die Platte');
end;

procedure TAtlasNoteShelfTests.WritesToDiskAfterClose;
begin
  // Dialog noch offen, während sich das Modul abmeldet: Die Notiz geht nicht verloren.
  Assert.IsTrue(FShelf.Store(BookWithNote(FHost.Project, FFile, FHost.Text)));
  Assert.AreEqual(1, FShelf.Book(FHost.Project).Count);
end;

procedure TAtlasNoteShelfTests.KnowsTheBookOfAResolvedFile;
var
  mBook: TAtlasNoteBook;
begin
  FShelf.Open(FHost.Base);
  FShelf.Put(BookWithNote(FHost.Project, FFile, FHost.Text));
  Assert.IsFalse(FShelf.LoadedBook(FFile, mBook), 'Datei noch unbekannt');
  Assert.AreEqual(FHost.Project, FShelf.ResolveProject(FFile));
  Assert.IsTrue(FShelf.LoadedBook(FFile, mBook));
  Assert.AreEqual(1, mBook.Count);
end;

procedure TAtlasNoteShelfTests.ReportsAFailedSave;
begin
  FShelf.Open(FHost.Base);
  ForceDirectories(FFolder);
  // Der Ordner ist eine Datei: Schreiben scheitert.
  FShelf.Folder := TPath.Combine(FFolder, 'keinOrdner');
  TFile.WriteAllText(FShelf.Folder, '');
  Assert.IsFalse(FShelf.Store(BookWithNote(FHost.Project, FFile, FHost.Text)));
  Assert.AreNotEqual('', FHost.Said);
end;

procedure TAtlasNoteShelfTests.RelocateFollowsTheText;
var
  mBook: TAtlasNoteBook;
begin
  FShelf.Open(FHost.Base);
  mBook := BookWithNote(FHost.Project, FFile, FHost.Text);
  FHost.Text := '// neu'#10 + FHost.Text;
  Assert.IsTrue(FShelf.Relocate(mBook, FHost.Project));
  Assert.AreEqual(2, mBook.Notes[0].Line);
end;

procedure TAtlasNoteShelfTests.RelocateOrphansAMissingFile;
var
  mBook: TAtlasNoteBook;
begin
  FShelf.Open(FHost.Base);
  mBook := BookWithNote(FHost.Project, FFile, FHost.Text);
  FHost.Text := '';
  Assert.IsTrue(FShelf.Relocate(mBook, FHost.Project));
  Assert.AreEqual(1, mBook.OrphanCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoteShelfTests);

end.
