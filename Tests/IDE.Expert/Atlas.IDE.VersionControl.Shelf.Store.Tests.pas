unit Atlas.IDE.VersionControl.Shelf.Store.Tests;

// Ablage der beiseitegelegten Blöcke auf der Platte (#898): ablegen, lesen, ändern, entfernen und zurückholen, je
// Projektgruppe getrennt, auch bei gleichem Namen.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Shelf.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasShelfStoreTests = class
  private
    FFolder: string;
    FGroup: string;
    FNow: TDateTime;
    FStore: IAtlasShelfStore;
    /// <summary>Legt einen Block mit dem Namen AName ab.</summary>
    function AddNamed(const AName: string): TAtlasShelfEntry;
    /// <summary>Namen der Einträge, durch Komma getrennt.</summary>
    function Names: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EmptyWithoutFolder;
    [Test]
    procedure NewestFirst;
    [Test]
    procedure SameSecondGetsItsOwnFile;
    [Test]
    procedure UpdateRewritesTheFile;
    [Test]
    procedure UpdateDoesNotReviveARemovedEntry;
    [Test]
    procedure RemoveAndUndo;
    /// <summary>Verworfen ohne Zurückholen: Die Datei ist weg.</summary>
    [Test]
    procedure DropDeletesTheFile;
    [Test]
    procedure GroupsAreSeparate;
    [Test]
    procedure SameNamedGroupsStaySeparate;
    [Test]
    procedure UndoStaysInItsGroup;
    /// <summary>Das Fenster kann noch die Liste des vorigen Projekts zeigen.</summary>
    [Test]
    procedure ChangesReachTheGroupOfTheEntry;
    [Test]
    procedure ReloadReadsTheFile;
    [Test]
    procedure UnreadableFilesAreSkipped;
    [Test]
    procedure WithoutProjectThereIsStillAShelf;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.VersionControl.Shelf.Providers.Store;

{ TAtlasShelfStoreTests }

procedure TAtlasShelfStoreTests.Setup;
var
  mSources: TAtlasShelfStoreSources;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-shelf-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FGroup := TPath.Combine(TPath.Combine(FFolder, 'Eins'), 'Kasse.groupproj');
  FNow := EncodeDateTime(2026, 12, 22, 6, 0, 0, 0);
  mSources.Root := TPath.Combine(FFolder, 'Beiseite');
  mSources.GroupKey :=
    function: string
    begin
      Result := FGroup;
    end;
  mSources.UtcNow :=
    function: TDateTime
    begin
      Result := FNow;
    end;
  FStore := TAtlasShelfStoreProvider.Create(mSources);
end;

procedure TAtlasShelfStoreTests.TearDown;
begin
  FStore := nil;
  FGroup := '';
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasShelfStoreTests.AddNamed(const AName: string): TAtlasShelfEntry;
begin
  Result := Default(TAtlasShelfEntry);
  Result.FileName := TPath.Combine(FFolder, 'Kasse.pas');
  Result.Name := AName;
  Result.Hunk.NewLines := ['neu'];
  Assert.IsTrue(FStore.Add(Result));
end;

function TAtlasShelfStoreTests.Names: string;
var
  mEntries: TAtlasShelfEntries;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mEntries := FStore.Entries;
  mNames := nil;
  SetLength(mNames, Length(mEntries));
  for mIndex := 0 to High(mEntries) do
  begin
    mNames[mIndex] := mEntries[mIndex].Name;
  end;
  Result := string.Join(',', mNames);
end;

procedure TAtlasShelfStoreTests.EmptyWithoutFolder;
begin
  Assert.IsTrue(FStore.Entries = nil);
  Assert.IsFalse(FStore.CanUndo);
  Assert.IsFalse(FStore.Undo);
end;

procedure TAtlasShelfStoreTests.NewestFirst;
var
  mEntry: TAtlasShelfEntry;
begin
  AddNamed('alt');
  FNow := IncMinute(FNow);
  mEntry := AddNamed('neu');
  Assert.AreEqual('neu,alt', Names);
  Assert.IsTrue(SameDateTime(FNow, mEntry.TakenAt));
  Assert.AreEqual(mEntry.Id, FStore.Entries[0].Id);
end;

procedure TAtlasShelfStoreTests.SameSecondGetsItsOwnFile;
begin
  AddNamed('a');
  AddNamed('b');
  Assert.AreEqual('b,a', Names);
end;

procedure TAtlasShelfStoreTests.UpdateRewritesTheFile;
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := AddNamed('');
  mEntry.Name := 'Rabatt';
  mEntry.Revision := '42';
  Assert.IsTrue(FStore.Update(mEntry));
  Assert.AreEqual('Rabatt', Names);
  Assert.AreEqual('42', FStore.Entries[0].Revision);
end;

procedure TAtlasShelfStoreTests.UpdateDoesNotReviveARemovedEntry;
var
  mEntry: TAtlasShelfEntry;
begin
  mEntry := AddNamed('a');
  Assert.IsTrue(FStore.Remove(mEntry));
  Assert.IsFalse(FStore.Update(mEntry));
  Assert.IsTrue(FStore.Entries = nil);
end;

procedure TAtlasShelfStoreTests.RemoveAndUndo;
var
  mFirst, mSecond: TAtlasShelfEntry;
begin
  mFirst := AddNamed('a');
  mSecond := AddNamed('b');
  Assert.IsTrue(FStore.Remove(mFirst));
  Assert.IsTrue(FStore.Remove(mSecond));
  Assert.IsFalse(FStore.Remove(mSecond));
  Assert.AreEqual('', Names);
  Assert.IsTrue(FStore.Undo);
  Assert.AreEqual('b', Names);
  Assert.IsTrue(FStore.Undo);
  Assert.AreEqual('b,a', Names);
  Assert.IsFalse(FStore.CanUndo);
end;

procedure TAtlasShelfStoreTests.DropDeletesTheFile;
const
  cPatches = '*.patch';
var
  mFolder: string;
  mEntry: TAtlasShelfEntry;
begin
  mFolder := TPath.Combine(FFolder, 'Beiseite');
  mEntry := AddNamed('a');
  AddNamed('b');
  Assert.AreEqual(2, Integer(Length(TDirectory.GetFiles(mFolder, cPatches, TSearchOption.soAllDirectories))));
  FStore.Drop(mEntry);
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(mFolder, cPatches, TSearchOption.soAllDirectories))));
  Assert.AreEqual('b', Names);
  Assert.IsFalse(FStore.CanUndo);
end;

procedure TAtlasShelfStoreTests.GroupsAreSeparate;
begin
  AddNamed('Kasse');
  FGroup := TPath.Combine(FFolder, 'Lager.dproj');
  Assert.AreEqual('', Names);
  AddNamed('Lager');
  Assert.AreEqual('Lager', Names);
end;

procedure TAtlasShelfStoreTests.SameNamedGroupsStaySeparate;
begin
  AddNamed('eins');
  FGroup := TPath.Combine(TPath.Combine(FFolder, 'Zwei'), 'Kasse.groupproj');
  Assert.AreEqual('', Names);
  AddNamed('zwei');
  Assert.AreEqual('zwei', Names);
end;

procedure TAtlasShelfStoreTests.UndoStaysInItsGroup;
var
  mGroup: string;
begin
  mGroup := FGroup;
  FStore.Remove(AddNamed('a'));
  FGroup := TPath.Combine(FFolder, 'Lager.dproj');
  Assert.IsFalse(FStore.CanUndo);
  FGroup := mGroup;
  Assert.IsTrue(FStore.Undo);
  Assert.AreEqual('a', Names);
end;

procedure TAtlasShelfStoreTests.ChangesReachTheGroupOfTheEntry;
var
  mGroup: string;
  mFirst, mSecond: TAtlasShelfEntry;
begin
  mGroup := FGroup;
  AddNamed('a');
  AddNamed('b');
  mSecond := FStore.Entries[0];
  mFirst := FStore.Entries[1];
  FGroup := TPath.Combine(FFolder, 'Lager.dproj');
  // Gleiche Sekunde, gleiche Kennung: Der Eintrag der anderen Gruppe bleibt unberührt.
  AddNamed('Lager');
  mFirst.Name := 'neu';
  Assert.IsTrue(FStore.Update(mFirst));
  Assert.IsTrue(FStore.Remove(mSecond));
  Assert.IsFalse(FStore.CanUndo);
  Assert.AreEqual('Lager', Names);
  FGroup := mGroup;
  Assert.AreEqual('neu', Names);
  Assert.IsTrue(FStore.Undo);
  Assert.AreEqual('b,neu', Names);
end;

procedure TAtlasShelfStoreTests.ReloadReadsTheFile;
var
  mEntry, mNow: TAtlasShelfEntry;
begin
  mEntry := AddNamed('a');
  mNow := mEntry;
  mNow.Name := 'b';
  FStore.Update(mNow);
  FGroup := TPath.Combine(FFolder, 'Lager.dproj');
  Assert.IsTrue(FStore.Reload(mEntry));
  Assert.AreEqual('b', mEntry.Name);
  Assert.AreEqual(mNow.Id, mEntry.Id);
  Assert.IsTrue(FStore.Remove(mEntry));
  Assert.IsFalse(FStore.Reload(mEntry));
end;

procedure TAtlasShelfStoreTests.UnreadableFilesAreSkipped;
begin
  AddNamed('a');
  TFile.WriteAllText(TPath.Combine(TPath.Combine(TPath.Combine(FFolder, 'Beiseite'), 'Kasse'), 'kaputt.patch'), 'x');
  Assert.AreEqual('a', Names);
end;

procedure TAtlasShelfStoreTests.WithoutProjectThereIsStillAShelf;
begin
  FGroup := '';
  AddNamed('a');
  Assert.AreEqual('a', Names);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasShelfStoreTests);

end.
