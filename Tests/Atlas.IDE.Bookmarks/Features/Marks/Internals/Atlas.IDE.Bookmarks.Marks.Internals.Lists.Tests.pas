unit Atlas.IDE.Bookmarks.Marks.Internals.Lists.Tests;

// Listen der Lesezeichen je Projekt: Speicher, Ablage, Zuordnung der Dateien, Übernahme je Sitzung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.Tests.MarksIde,
  Atlas.IDE.Bookmarks.Marks.Internals.Lists,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasIdeBookmarkListsTests = class
  private
    FLists: IAtlasBookmarkLists;
    FSource: TAtlasSettingsSource;
    FFolder: string;
    FFile: string;
    FHost: TTestMarksHost;
    /// <summary>Schaltet bookmarks.shared.</summary>
    procedure UseShared(AShared: Boolean);
    /// <summary>Liste mit einem Lesezeichen an „procedure Run;“.</summary>
    function OneMark: TAtlasBookmarkList;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StoresNextToTheProject;
    [Test]
    procedure ForgetsPutListsOnClose;
    [Test]
    procedure KnowsTheListOfAResolvedFile;
    [Test]
    procedure ImportsAFileOncePerSession;
    [Test]
    procedure SwitchingTheStorageDropsTheLists;
    [Test]
    procedure RelocateFollowsTheText;
    [Test]
    procedure RelocateLosesAMissingFile;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings;

{ TAtlasIdeBookmarkListsTests }

procedure TAtlasIdeBookmarkListsTests.UseShared(AShared: Boolean);
var
  mSettings: TAtlasPluginSettings;
  mValues: TAtlasMarksValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mValues := TAtlasMarksSettings.From(mSettings);
  mValues.BookmarksShared := AShared;
  TAtlasMarksSettings.StoreIn(mValues, mSettings);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasIdeBookmarkListsTests.OneMark: TAtlasBookmarkList;
begin
  Result := TAtlasBookmarkList.Create(FHost.Project);
  Result.Add(FFile, FHost.Text, 1, 'Run', EncodeDate(2026, 12, 31));
end;

procedure TAtlasIdeBookmarkListsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBookmarkLists' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
  FHost := TTestMarksHost.Create;
  FHost.Project := TPath.Combine(FFolder, 'P.dproj');
  FFile := TPath.Combine(FFolder, 'U.pas');
  FHost.Text := 'unit U;'#10'procedure Run;'#10'begin'#10'end;';
  FSource := TAtlasSettings.Source;
  UseShared(False);
  FLists := TAtlasIdeBookmarkLists.Create;
  FLists.Open(FHost.Base);
end;

procedure TAtlasIdeBookmarkListsTests.TearDown;
begin
  FLists := nil;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FFile := '';
  FreeAndNil(FHost);
end;

procedure TAtlasIdeBookmarkListsTests.StoresNextToTheProject;
begin
  Assert.IsTrue(FLists.Store(OneMark));
  FLists.Close;
  Assert.IsFalse(FLists.IsOpen);
  Assert.AreEqual(1, FLists.List(FHost.Project).Count, 'von der Platte');
  Assert.AreEqual('', FHost.Said);
end;

procedure TAtlasIdeBookmarkListsTests.ForgetsPutListsOnClose;
begin
  FLists.Put(OneMark);
  Assert.AreEqual(1, FLists.List(FHost.Project).Count);
  FLists.Close;
  Assert.AreEqual(0, FLists.List(FHost.Project).Count, 'Put schreibt nicht auf die Platte');
end;

procedure TAtlasIdeBookmarkListsTests.KnowsTheListOfAResolvedFile;
var
  mList: TAtlasBookmarkList;
begin
  FLists.Put(OneMark);
  Assert.IsFalse(FLists.LoadedList(FFile, mList), 'Datei noch unbekannt');
  Assert.AreEqual(FHost.Project, FLists.ResolveProject(FFile));
  Assert.IsTrue(FLists.LoadedList(FFile, mList));
  Assert.AreEqual(1, mList.Count);
end;

procedure TAtlasIdeBookmarkListsTests.ImportsAFileOncePerSession;
begin
  Assert.IsTrue(FLists.TakeImport(FFile));
  Assert.IsFalse(FLists.TakeImport(FFile));
  FLists.Close;
  Assert.IsFalse(FLists.TakeImport(FFile), 'nicht offen');
  FLists.Open(FHost.Base);
  Assert.IsTrue(FLists.TakeImport(FFile), 'neue Sitzung');
end;

procedure TAtlasIdeBookmarkListsTests.SwitchingTheStorageDropsTheLists;
var
  mList: TAtlasBookmarkList;
begin
  FLists.Put(OneMark);
  FLists.ResolveProject(FFile);
  Assert.IsFalse(FLists.SwitchStorage, 'unverändert');
  UseShared(True);
  Assert.IsTrue(FLists.SwitchStorage);
  Assert.IsTrue(FLists.Shared);
  Assert.IsFalse(FLists.LoadedList(FFile, mList));
  Assert.AreEqual(0, FLists.List(FHost.Project).Count);
end;

procedure TAtlasIdeBookmarkListsTests.RelocateFollowsTheText;
var
  mList: TAtlasBookmarkList;
begin
  mList := OneMark;
  FHost.Text := '// neu'#10 + FHost.Text;
  Assert.IsTrue(FLists.RelocateAll(mList));
  Assert.AreEqual(2, mList.Bookmarks[0].Line);
end;

procedure TAtlasIdeBookmarkListsTests.RelocateLosesAMissingFile;
var
  mList: TAtlasBookmarkList;
begin
  mList := OneMark;
  FHost.Text := '';
  Assert.IsTrue(FLists.RelocateFile(mList, FFile));
  Assert.AreEqual(1, mList.LostCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeBookmarkListsTests);

end.
