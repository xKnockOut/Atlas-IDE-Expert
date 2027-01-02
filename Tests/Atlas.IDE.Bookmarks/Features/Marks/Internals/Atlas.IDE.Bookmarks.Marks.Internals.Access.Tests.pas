unit Atlas.IDE.Bookmarks.Marks.Internals.Access.Tests;

// Zugang der Oberfläche zu den Lesezeichen (IAtlasMarksAccess): Befehle des Seitenfensters gelten für das Projekt, das
// es zeigt, die Spalte erreicht die schnellen Lesezeichen, die Vorschau den aktuellen Text. Echte Dienste auf dem
// Prüfstand (Atlas.Tests.MarksBench).

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.MarksBench,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasMarksAccessTests = class
  private
    FBench: TTestMarksBench;
    FMarks: IAtlasBookmarkService;
    /// <summary>Geprüfter Zugang.</summary>
    FAccess: IAtlasMarksAccess;
    /// <summary>Setzt ein Lesezeichen AName an ALine von Kunde.pas und liefert seine Kennung.</summary>
    function Add(const AName: string; ALine: Integer): string;
    /// <summary>Legt eine Gruppe aus den Zeilen 8 und 9 an und liefert ihre Kennung.</summary>
    function AddGroup: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Befehle treffen das Projekt des Fensters, auch wenn vorn inzwischen ein anderes steht.</summary>
    [Test]
    procedure WindowCommandsUseProjectOfWindow;
    /// <summary>Ein neu angelegtes Fenster füllt sich mit dem aktuellen Stand.</summary>
    [Test]
    procedure NewWindowIsFilled;
    [Test]
    procedure GroupCommandsReachGroups;
    [Test]
    procedure DeletedGroupTakesItsMarks;
    [Test]
    procedure PreviewShowsCurrentCode;
    [Test]
    procedure FilterFindsAllWords;
    [Test]
    procedure ColumnCommandsReachQuickMarks;
    [Test]
    procedure ColumnImportsIdeMarks;
    /// <summary>Der Zeitgeber der Spalte räumt einen frischen Hinweis noch nicht weg.</summary>
    [Test]
    procedure ExpireKeepsFreshHint;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Bookmarks.Marks.Internals.Access,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupService,
  Atlas.IDE.Bookmarks.Marks.Internals.QuickService,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

const
  cCheckLine = 8;
  cSaveLine = 9;
  cFreeLine = 10;

{ TAtlasMarksAccessTests }

procedure TAtlasMarksAccessTests.Setup;
var
  mQuick: IAtlasQuickBookmarkService;
  mGroups: IAtlasMarkGroupService;
begin
  FBench := TTestMarksBench.Create;
  FMarks := TAtlasIdeBookmarks.Create;
  FMarks.Start(FBench.Base, FBench.Ide);
  mQuick := TAtlasIdeQuickBookmarks.Create(FMarks);
  mGroups := TAtlasIdeBookmarkGroups.Create(FMarks);
  FAccess := TAtlasMarksAccess.Create(FMarks, mQuick, mGroups);
end;

procedure TAtlasMarksAccessTests.TearDown;
begin
  FAccess := nil;
  if FMarks <> nil then
  begin
    FMarks.Release;
  end;
  FMarks := nil;
  FreeAndNil(FBench);
end;

function TAtlasMarksAccessTests.Add(const AName: string; ALine: Integer): string;
var
  mList: TAtlasBookmarkList;
begin
  FBench.Fake.GivenName := AName;
  FBench.Fake.Active(FBench.UnitFile, ALine);
  FMarks.AddBookmark;
  mList := FMarks.Lists.List(FBench.Project);
  Result := mList.Bookmarks[mList.Count - 1].Id;
end;

function TAtlasMarksAccessTests.AddGroup: string;
var
  mPlaces: TArray<TAtlasBookmarkGroupPlace>;
  mGroups: IAtlasMarkGroupService;
begin
  mPlaces := nil;
  SetLength(mPlaces, 2);
  mPlaces[0].FileName := FBench.UnitFile;
  mPlaces[0].Line := cCheckLine;
  mPlaces[1].FileName := FBench.UnitFile;
  mPlaces[1].Line := cSaveLine;
  FBench.Fake.GivenName := 'Gruppe';
  mGroups := TAtlasIdeBookmarkGroups.Create(FMarks);
  Assert.AreEqual(2, mGroups.AddGroup('Gruppe', ';', mPlaces));
  Result := FMarks.Lists.List(FBench.Project).Groups[0].Id;
end;

procedure TAtlasMarksAccessTests.WindowCommandsUseProjectOfWindow;
var
  mFirst, mSecond, mProject: string;
  mList: TAtlasBookmarkList;
begin
  mFirst := Add('Eins', cCheckLine);
  mSecond := Add('Zwei', cSaveLine);
  FAccess.ShowWindow;
  Assert.AreEqual(FBench.Project, FMarks.WindowProject);
  mProject := FBench.Project;
  FBench.Project := FBench.FileOf('Fremd' + PathDelim + 'Andere.dproj');
  FAccess.RenameBookmark(mFirst, 'Uno');
  FAccess.NumberBookmark(mFirst, 7);
  FAccess.MoveBookmark(mSecond, mFirst);
  FAccess.OpenBookmark(mSecond);
  FBench.Project := mProject;
  mList := FBench.Stored;
  Assert.AreEqual('Zwei', mList.Bookmarks[0].Name);
  Assert.AreEqual('Uno', mList.Bookmarks[1].Name);
  Assert.AreEqual(7, mList.Bookmarks[1].Number);
  Assert.AreEqual('Kunde.pas:9;', FBench.Opened);
  FAccess.DeleteBookmark(mSecond);
  Assert.AreEqual(1, Integer(FBench.Stored.Count));
  Assert.AreEqual('Uno', FBench.Stored.Bookmarks[0].Name);
end;

procedure TAtlasMarksAccessTests.NewWindowIsFilled;
begin
  Add('Eins', cCheckLine);
  FBench.Fake.WindowShown := True;
  FAccess.Track(FBench.UnitFile, TTestMarksBench.Code);
  FBench.Fake.WindowMarks := nil;
  FAccess.WindowReady;
  Assert.AreEqual(1, Integer(Length(FBench.Fake.WindowMarks)));
  Assert.AreEqual('Eins', FBench.Fake.WindowMarks[0].Name);
end;

procedure TAtlasMarksAccessTests.GroupCommandsReachGroups;
var
  mGroup, mFirst: string;
begin
  mGroup := AddGroup;
  mFirst := FBench.Stored.Bookmarks[0].Id;
  FAccess.MarkDone(mFirst, True);
  Assert.IsTrue(FBench.Stored.Bookmarks[0].Done);
  FAccess.NextOpen(mGroup);
  Assert.AreEqual('Kunde.pas:9;', FBench.Opened);
  FAccess.RemoveDone(mGroup);
  Assert.AreEqual(1, Integer(FBench.Stored.Count));
  Assert.AreEqual(cSaveLine, FBench.Stored.Bookmarks[0].Line);
end;

procedure TAtlasMarksAccessTests.DeletedGroupTakesItsMarks;
var
  mGroup: string;
begin
  Add('Bleibt', cFreeLine);
  mGroup := AddGroup;
  Assert.AreEqual(3, Integer(FBench.Stored.Count));
  FAccess.DeleteGroup(mGroup);
  Assert.AreEqual(1, Integer(FBench.Stored.Count));
  Assert.AreEqual('Bleibt', FBench.Stored.Bookmarks[0].Name);
end;

procedure TAtlasMarksAccessTests.PreviewShowsCurrentCode;
var
  mId: string;
  mSnippet: TAtlasCodeSnippet;
begin
  mId := Add('Eins', cCheckLine);
  Assert.IsTrue(FAccess.PreviewOf(mId).IsEmpty, 'ohne Fenster kein Projekt');
  FAccess.ShowWindow;
  FBench.Put(FBench.UnitFile, TTestMarksBench.Code.Replace('Speichern', 'Sichern'));
  mSnippet := FAccess.PreviewOf(mId);
  Assert.AreEqual('Laden', mSnippet.Title);
  Assert.AreEqual('Pruefen;', Trim(mSnippet.Lines[mSnippet.Marked]));
  Assert.AreEqual('Sichern;', Trim(mSnippet.Lines[mSnippet.Marked + 1]), 'aktueller Text, nicht der gemerkte');
  Assert.AreEqual('', mSnippet.Hint);
  Assert.IsTrue(FAccess.PreviewOf('unbekannt').IsEmpty);
end;

procedure TAtlasMarksAccessTests.FilterFindsAllWords;
var
  mFound: TArray<Integer>;
begin
  Add('Kunde prüfen', cCheckLine);
  Add('Kunde speichern', cSaveLine);
  FAccess.ShowWindow;
  mFound := FAccess.Filter(FBench.Fake.WindowMarks, 'SPEICHERN kunde');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, mFound[0]);
  Assert.AreEqual(2, Integer(Length(FAccess.Filter(FBench.Fake.WindowMarks, ''))));
end;

procedure TAtlasMarksAccessTests.ColumnCommandsReachQuickMarks;
var
  mFile: string;
begin
  mFile := FBench.UnitFile;
  Assert.AreEqual(1, FAccess.NextNumber(mFile));
  FAccess.ColumnClick(mFile, cCheckLine);
  Assert.IsTrue(FAccess.HasColumnMarks(mFile));
  Assert.AreEqual(1, FAccess.ColumnMarksAt(mFile, cCheckLine)[0].Number);
  Assert.AreEqual('Kunde.pas:9 Laden', FAccess.NumberTargets(mFile)[1]);
  FAccess.ColumnAssign(mFile, cCheckLine, 6);
  Assert.AreEqual(6, FAccess.ColumnMarksAt(mFile, cCheckLine)[0].Number);
  FBench.Fake.GivenName := 'Prüfung';
  FAccess.ColumnName(mFile, cCheckLine);
  Assert.AreEqual('Prüfung', FBench.Stored.Bookmarks[0].Name);
  FAccess.ColumnRemove(mFile, cCheckLine);
  Assert.IsFalse(FAccess.HasColumnMarks(mFile));
  Assert.AreEqual(1, Integer(FBench.Stored.Count), 'das benannte bleibt');
  FBench.Fake.Active(mFile, cFreeLine);
  FAccess.QuickToggle;
  Assert.AreEqual(1, Integer(Length(FAccess.ColumnMarksAt(mFile, cFreeLine))));
  FAccess.ColumnRemoveFile(mFile);
  Assert.AreEqual(1, Integer(FBench.Stored.Count));
end;

procedure TAtlasMarksAccessTests.ColumnImportsIdeMarks;
var
  mValues: TAtlasMarksValues;
begin
  mValues := FBench.Settings;
  mValues.QuickBookmarksImportIde := True;
  FBench.Use(mValues);
  FBench.Fake.Marks := [TAtlasIdeBookmarkPos.Create(3, cFreeLine)];
  FAccess.ImportIde(FBench.UnitFile);
  Assert.IsFalse(FAccess.HasColumnMarks(FBench.UnitFile), 'Spalte noch nicht gezeichnet');
  FAccess.ColumnPainted(True);
  FAccess.ImportIde(FBench.UnitFile);
  Assert.AreEqual(3, FAccess.ColumnMarksAt(FBench.UnitFile, cFreeLine)[0].Number);
  Assert.AreEqual(1, Integer(Length(FBench.Fake.Removed)));
end;

procedure TAtlasMarksAccessTests.ExpireKeepsFreshHint;
begin
  FMarks.Status('Hinweis');
  FAccess.ExpireStatus;
  Assert.AreEqual('Hinweis', FBench.Status);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMarksAccessTests);

end.
