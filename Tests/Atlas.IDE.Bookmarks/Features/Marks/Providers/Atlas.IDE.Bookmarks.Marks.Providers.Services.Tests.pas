unit Atlas.IDE.Bookmarks.Marks.Providers.Services.Tests;

// Dienste des Features Marks im Verbund, wie die Shell sie benutzt: Schnelle und benannte Lesezeichen, Gruppen und der
// Zugang der Oberfläche teilen sich die Listen; vor dem Start und nach dem Abmelden bleiben die Befehle ohne Wirkung.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.Tests.MarksIde;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasMarksServicesTests = class
  private
    FFolder: string;
    FFile: string;
    FProject: string;
    FMessages: string;
    FFake: TTestMarksIde;
    FIde: IAtlasMarksIde;
    FSource: TAtlasSettingsSource;
    /// <summary>Geprüfte Dienste.</summary>
    FMarks: IAtlasMarksServices;
    /// <summary>Dienste von Base: Text und Projekt fest, Meldungen in FMessages.</summary>
    function Base: TAtlasMarksBase;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein schnelles Lesezeichen steht auch bei den benannten und in der Übersichtsleiste.</summary>
    [Test]
    procedure QuickAndNamedShareTheirLists;
    /// <summary>Eine Gruppe lässt sich anlegen, solange die Lesezeichen laufen.</summary>
    [Test]
    procedure GroupsFollowTheBookmarks;
    /// <summary>Vor dem Start tut kein Befehl etwas.</summary>
    [Test]
    procedure NothingRunsBeforeStart;
    /// <summary>Nach Release sind die Listen weg, und der Sprung bleibt ohne Wirkung.</summary>
    [Test]
    procedure ReleaseForgetsTheLists;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Bookmarks.Marks.Providers.Services,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder;

const
  cCode = 'unit Kunde;'#10'interface'#10'implementation'#10'end.'#10;
  cLine = 2;

{ TAtlasMarksServicesTests }

procedure TAtlasMarksServicesTests.Setup;
var
  mSettings: TAtlasPluginSettings;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMarksServices' + IntToStr(Random(1000000)));
  ForceDirectories(FFolder);
  FFile := TPath.Combine(FFolder, 'Kunde.pas');
  FProject := TPath.Combine(FFolder, 'Demo.dproj');
  FMessages := '';
  FSource := TAtlasSettings.Source;
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.BookmarksNamed := True;
  mSettings.QuickBookmarks := True;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  FFake := TTestMarksIde.Create;
  FIde := FFake;
  FFake.Active(FFile, cLine);
  FMarks := TAtlasMarksServices.Create;
end;

procedure TAtlasMarksServicesTests.TearDown;
begin
  if FMarks <> nil then
  begin
    FMarks.Bookmarks.Release;
  end;
  FMarks := nil;
  FFake := nil;
  FIde := nil;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  FFile := '';
  FProject := '';
  FMessages := '';
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
end;

function TAtlasMarksServicesTests.Base: TAtlasMarksBase;
begin
  Result := Default(TAtlasMarksBase);
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + AText + sLineBreak;
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := cCode;
    end;
  Result.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := FProject;
    end;
end;

procedure TAtlasMarksServicesTests.QuickAndNamedShareTheirLists;
var
  mMarks: TArray<TAtlasBookmarkView>;
begin
  FMarks.Bookmarks.Start(Base, FIde);
  FMarks.Quick.QuickSetNumber(3);
  Assert.IsTrue(FMarks.Bookmarks.HasBookmarks(FFile), 'benannte lesen dieselbe Liste');
  Assert.IsTrue(FMarks.Quick.OverviewMarks(FFile, mMarks));
  Assert.AreEqual(1, Integer(Length(mMarks)));
  Assert.AreEqual(cLine, mMarks[0].Line);
  Assert.AreEqual(3, mMarks[0].Number);
end;

procedure TAtlasMarksServicesTests.GroupsFollowTheBookmarks;
begin
  Assert.IsFalse(FMarks.Groups.Available, 'vor dem Start');
  FMarks.Bookmarks.Start(Base, FIde);
  Assert.IsTrue(FMarks.Groups.Available);
end;

procedure TAtlasMarksServicesTests.NothingRunsBeforeStart;
begin
  FMarks.Quick.QuickToggle;
  FMarks.Bookmarks.AddBookmark;
  FMarks.Notes.AddOrEdit;
  FMarks.NoteActions.MoveOrphan;
  FMarks.NoteHandoff.TodoAtCursor;
  FMarks.Places.Push;
  FMarks.Tours.AddStep;
  Assert.IsFalse(FMarks.Bookmarks.HasBookmarks(FFile));
  Assert.IsFalse(FMarks.Places.Running or FMarks.Tours.Running);
  Assert.AreEqual('', FMessages);
end;

procedure TAtlasMarksServicesTests.ReleaseForgetsTheLists;
begin
  FMarks.Bookmarks.Start(Base, FIde);
  FMarks.Quick.QuickToggle;
  FMarks.Bookmarks.Release;
  FMarks.Quick.NextBookmark;
  Assert.IsFalse(FMarks.Bookmarks.HasBookmarks(FFile));
  Assert.IsFalse(FMarks.Groups.Available);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMarksServicesTests);

end.
