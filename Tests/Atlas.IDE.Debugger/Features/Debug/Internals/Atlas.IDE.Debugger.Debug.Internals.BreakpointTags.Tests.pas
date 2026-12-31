unit Atlas.IDE.Debugger.Debug.Internals.BreakpointTags.Tests;

// Tests der Haltepunkt-Etiketten (#863): Setzen ohne Doppel, Entfernen,
// Vergessen, alle Etiketten eines Projekts, JSON hin und zurück,
// Laden und Speichern im Ordner.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointTags,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointTags;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasBreakpointTagsTests = class
  private
    FFolder: string;
    /// <summary>Hält die Ablagen eines Tests bis zum Aufräumen.</summary>
    FStores: TArray<IAtlasBreakpointTagStore>;
    /// <summary>Leere Ablage, die bis zum Aufräumen lebt.</summary>
    function NewStore: TAtlasBreakpointTagStore;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SetTagsNormalizes;
    [Test]
    procedure AddAndRemoveTag;
    [Test]
    procedure ForgetDropsEntry;
    [Test]
    procedure AllTagsPerProject;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure ParseDropsBrokenEntries;
    [Test]
    procedure LoadAndSave;
    /// <summary>Haltepunkt gewandert: Die Etiketten ziehen mit und ergänzen die an der neuen Zeile (#4570).</summary>
    [Test]
    procedure MoveTakesTagsAlong;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder;

const
  cProject = 'C:\App\App.dproj';
  cOther = 'C:\Anderes\Anderes.dproj';
  cKunde = 'C:\App\Kunde.pas';

{ TAtlasBreakpointTagsTests }

function TAtlasBreakpointTagsTests.NewStore: TAtlasBreakpointTagStore;
var
  mStore: IAtlasBreakpointTagStore;
begin
  Result := TAtlasBreakpointTagStore.Create;
  mStore := Result;
  FStores := FStores + [mStore];
end;

procedure TAtlasBreakpointTagsTests.TearDown;
begin
  FStores := nil;
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasBreakpointTagsTests.SetTagsNormalizes;
var
  mTags: TAtlasBreakpointTagStore;
  mList: TArray<string>;
begin
  mTags := NewStore;
  Assert.IsTrue(mTags.SetTags(cProject, cKunde, 42, TArray<string>.Create(' Import ', 'import', '', 'Bug 4711')));
  mList := mTags.TagsOf(cProject, 'c:/app/KUNDE.pas', 42);
  Assert.AreEqual(2, Integer(Length(mList)));
  Assert.AreEqual('Import', mList[0]);
  Assert.AreEqual('Bug 4711', mList[1]);
  Assert.IsFalse(mTags.SetTags(cProject, cKunde, 42, TArray<string>.Create('Import', 'Bug 4711')), 'gleich');
  Assert.IsFalse(mTags.SetTags(cProject, cKunde, 0, TArray<string>.Create('X')), 'ohne Zeile');
  Assert.IsFalse(mTags.SetTags(cProject, cKunde, 43, nil), 'nichts zu setzen');
  Assert.AreEqual(0, Integer(Length(mTags.TagsOf(cOther, cKunde, 42))), 'anderes Projekt');
  Assert.IsTrue(mTags.SetTags(cProject, cKunde, 42, nil));
  Assert.AreEqual(0, Integer(Length(mTags.Entries)), 'ohne Etiketten fällt der Eintrag weg');
end;

procedure TAtlasBreakpointTagsTests.AddAndRemoveTag;
var
  mTags: TAtlasBreakpointTagStore;
begin
  mTags := NewStore;
  Assert.IsTrue(mTags.AddTag(cProject, cKunde, 42, 'Import'));
  Assert.IsFalse(mTags.AddTag(cProject, cKunde, 42, 'IMPORT '));
  Assert.IsFalse(mTags.AddTag(cProject, cKunde, 42, ' '));
  Assert.IsTrue(mTags.AddTag(cProject, cKunde, 42, 'Bug 4711'));
  Assert.AreEqual(2, Integer(Length(mTags.TagsOf(cProject, cKunde, 42))));
  Assert.IsTrue(mTags.RemoveTag(cProject, cKunde, 42, 'import'));
  Assert.IsFalse(mTags.RemoveTag(cProject, cKunde, 42, 'Import'));
  Assert.AreEqual('Bug 4711', mTags.TagsOf(cProject, cKunde, 42)[0]);
  Assert.IsTrue(mTags.RemoveTag(cProject, cKunde, 42, 'Bug 4711'));
  Assert.AreEqual(0, Integer(Length(mTags.Entries)));
end;

procedure TAtlasBreakpointTagsTests.ForgetDropsEntry;
var
  mTags: TAtlasBreakpointTagStore;
begin
  mTags := NewStore;
  mTags.AddTag(cProject, cKunde, 42, 'Import');
  Assert.IsTrue(mTags.Forget(cProject, cKunde, 42));
  Assert.IsFalse(mTags.Forget(cProject, cKunde, 42));
  Assert.AreEqual(0, Integer(Length(mTags.Entries)));
end;

procedure TAtlasBreakpointTagsTests.AllTagsPerProject;
var
  mTags: TAtlasBreakpointTagStore;
  mAll: TArray<string>;
begin
  mTags := NewStore;
  mTags.SetTags(cProject, cKunde, 1, TArray<string>.Create('Import', 'Bug 4711'));
  mTags.SetTags(cProject, cKunde, 2, TArray<string>.Create('import', 'Reimport'));
  mTags.SetTags(cOther, cKunde, 1, TArray<string>.Create('Fremd'));
  mAll := mTags.AllTags(cProject);
  Assert.AreEqual(3, Integer(Length(mAll)));
  Assert.AreEqual('Bug 4711', mAll[0]);
  Assert.AreEqual('Import', mAll[1], 'erste Schreibweise');
  Assert.AreEqual('Reimport', mAll[2]);
  Assert.AreEqual(1, Integer(Length(mTags.AllTags(cOther))));
end;

procedure TAtlasBreakpointTagsTests.JsonRoundTrip;
var
  mTags, mLoaded: TAtlasBreakpointTagStore;
begin
  mTags := NewStore;
  mTags.SetTags(cProject, cKunde, 42, TArray<string>.Create('Import', 'Bug 4711'));
  mLoaded := NewStore;
  Assert.IsTrue(mLoaded.Parse(mTags.ToJson));
  Assert.AreEqual(1, Integer(Length(mLoaded.Entries)));
  Assert.AreEqual(cProject, mLoaded.Entries[0].Project);
  Assert.AreEqual(cKunde, mLoaded.Entries[0].FileName);
  Assert.AreEqual(42, mLoaded.Entries[0].Line);
  Assert.AreEqual(2, Integer(Length(mLoaded.Entries[0].Tags)));
  Assert.AreEqual('Bug 4711', mLoaded.Entries[0].Tags[1]);
  Assert.IsTrue(Pos('"format"', mTags.ToJson) > 0);
end;

procedure TAtlasBreakpointTagsTests.ParseDropsBrokenEntries;
var
  mLoaded: TAtlasBreakpointTagStore;
begin
  mLoaded := NewStore;
  Assert.IsTrue(mLoaded.Parse('{"breakpoints": [7, {"project": "p", "file": "a.pas", "line": 0, ' +
    '"tags": ["X"]}, {"project": "p", "file": "a.pas", "line": 3, "tags": [1, "Y", "y"]}, ' +
    '{"project": "p", "file": "a.pas", "line": 4, "tags": "Z"}]}'));
  Assert.AreEqual(1, Integer(Length(mLoaded.Entries)));
  Assert.AreEqual(3, mLoaded.Entries[0].Line);
  Assert.AreEqual(1, Integer(Length(mLoaded.Entries[0].Tags)), 'Zahl ist kein Etikett, y doppelt');
  Assert.AreEqual('Y', mLoaded.Entries[0].Tags[0]);
  Assert.IsFalse(mLoaded.Parse('kein JSON'));
  Assert.AreEqual(0, Integer(Length(mLoaded.Entries)));
end;

procedure TAtlasBreakpointTagsTests.LoadAndSave;
var
  mTags, mLoaded: IAtlasBreakpointTagStore;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBreakpointTags' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  mLoaded := TAtlasBreakpointTagStore.Load(FFolder);
  Assert.AreEqual(0, Integer(Length(mLoaded.AllTags(cProject))), 'ohne Datei leer');
  mTags := NewStore;
  mTags.AddTag(cProject, cKunde, 42, 'Import');
  Assert.IsTrue(mTags.Save(FFolder));
  Assert.IsTrue(TFile.Exists(TPath.Combine(FFolder, TAtlasBreakpointTagStore.cFileName)));
  mLoaded := TAtlasBreakpointTagStore.Load(FFolder);
  Assert.AreEqual('Import', mLoaded.TagsOf(cProject, cKunde, 42)[0]);
  Assert.IsFalse(mTags.Save(''));
  Assert.AreEqual(0, Integer(Length(TAtlasBreakpointTagStore.Load('').AllTags(cProject))));
end;

procedure TAtlasBreakpointTagsTests.MoveTakesTagsAlong;
var
  mTags: TAtlasBreakpointTagStore;
begin
  mTags := NewStore;
  mTags.SetTags(cProject, cKunde, 42, TArray<string>.Create('Import', 'Bug 4711'));
  Assert.IsTrue(mTags.Move(cProject, 'c:/app/KUNDE.pas', 42, 44));
  Assert.AreEqual(0, Integer(Length(mTags.TagsOf(cProject, cKunde, 42))));
  Assert.AreEqual(2, Integer(Length(mTags.TagsOf(cProject, cKunde, 44))));
  mTags.AddTag(cProject, cKunde, 50, 'Export');
  mTags.AddTag(cProject, cKunde, 50, 'import');
  Assert.IsTrue(mTags.Move(cProject, cKunde, 44, 50));
  Assert.AreEqual('Export,import,Bug 4711', string.Join(',', mTags.TagsOf(cProject, cKunde, 50)));
  Assert.AreEqual(1, Integer(Length(mTags.Entries)));
  Assert.IsFalse(mTags.Move(cProject, cKunde, 7, 8), 'ohne Etiketten');
  Assert.IsFalse(mTags.Move(cProject, cKunde, 50, 50), 'gleiche Zeile');
  Assert.AreEqual(3, Integer(Length(mTags.TagsOf(cProject, cKunde, 50))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakpointTagsTests);

end.
