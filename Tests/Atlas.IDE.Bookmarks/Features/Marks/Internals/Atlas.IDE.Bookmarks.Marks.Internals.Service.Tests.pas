unit Atlas.IDE.Bookmarks.Marks.Internals.Service.Tests;

// Benannte Lesezeichen (#622), Ablauf: setzen, anspringen, umbenennen, löschen, umsortieren, dem Text folgen, Rinne,
// Seitenfenster und Statusfeld. IDE und Dienste von Base kommen aus dem Prüfstand (Atlas.Tests.MarksBench), die Listen
// liegen wirklich auf der Platte.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.MarksBench,
  Atlas.IDE.Bookmarks.Marks.Internals.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkServiceTests = class
  private
    FBench: TTestMarksBench;
    /// <summary>Geprüfter Dienst, gestartet.</summary>
    FMarks: IAtlasBookmarkService;
    /// <summary>Setzt ein Lesezeichen AName an ALine von Kunde.pas und liefert seine Kennung.</summary>
    function Add(const AName: string; ALine: Integer): string;
    /// <summary>Zeigt das Seitenfenster und vergisst die bisherigen Aufrufe.</summary>
    procedure OpenWindow;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Name, Zeile und Methode stehen danach in der Datei neben dem Projekt.</summary>
    [Test]
    procedure AddWritesMarkAtCaret;
    /// <summary>Ein Rechtsklick in die Rinne gilt vor der Schreibmarke.</summary>
    [Test]
    procedure AddPrefersLineClickedInGutter;
    [Test]
    procedure CancelledNameAddsNothing;
    /// <summary>Ausgeschaltet, ohne Datei bzw. ohne Projekt sagt die Meldung, was fehlt.</summary>
    [Test]
    procedure AddExplainsWhatIsMissing;
    /// <summary>Das offene Fenster zeigt das neue Lesezeichen ausgewählt und nennt Zahl und Ablage.</summary>
    [Test]
    procedure AddSelectsNewMarkInOpenWindow;
    [Test]
    procedure GoToOffersMarksAndJumpsToChoice;
    /// <summary>Vor dem Zeigen folgen die Lesezeichen dem geänderten Text; verlorene tragen ihren Zeilentext.</summary>
    [Test]
    procedure GoToFollowsChangedTextFirst;
    [Test]
    procedure GoToExplainsWhyNothingAppears;
    [Test]
    procedure OpenFollowsInsertedLinesAndSavesThem;
    /// <summary>Fehlt die Datei, nennt die Meldung das Lesezeichen und der Sprung geht zur letzten Zeile.</summary>
    [Test]
    procedure OpenLostMarkSaysSo;
    [Test]
    procedure RenameDeleteAndMoveChangeTheFile;
    [Test]
    procedure DeleteKeepsMarkWhenRefused;
    /// <summary>Unbekannte Kennungen ändern nichts und springen nirgendwohin.</summary>
    [Test]
    procedure UnknownMarkIsIgnored;
    [Test]
    procedure NumberMovesBetweenMarks;
    [Test]
    procedure TrackFollowsTextAndSaves;
    /// <summary>Das Seitenfenster wechselt zum Projekt der Datei vorn.</summary>
    [Test]
    procedure TrackSwitchesWindowToProjectInFront;
    /// <summary>bookmarks.groups.autoDone hakt Stellen ab, an denen der Suchtext fehlt; die Rinne zeigt sie nicht
    /// mehr.</summary>
    [Test]
    procedure TrackChecksOffFinishedGroupPlaces;
    [Test]
    procedure TrackIgnoresFilesWithoutProjectOrMarks;
    /// <summary>Nummerierte stehen nur dann nicht in der Rinne, wenn die Spalte sie wirklich zeigt (#1281).</summary>
    [Test]
    procedure GutterLeavesNumbersToPaintedColumn;
    /// <summary>Weicht die Zeile im Editor vom Anker ab, zeichnet die Rinne nichts.</summary>
    [Test]
    procedure GutterNeedsMatchingLineText;
    [Test]
    procedure ShowWindowFillsAndFocuses;
    [Test]
    procedure ShowWindowStopsWhenOffOrFailing;
    [Test]
    procedure SwitchingBothKindsOffHidesWindow;
    /// <summary>bookmarks.shared wechselt die Ablage; das Team beginnt mit dem lokalen Stand, die Fußzeile nennt sie.
    /// </summary>
    [Test]
    procedure SwitchingStorageReadsSharedFile;
    [Test]
    procedure StatusHintGoesAwayWithQuickMarks;
    [Test]
    procedure StatusWithoutFieldBecomesMessage;
    /// <summary>Nach Release erreicht nichts mehr Base oder die IDE.</summary>
    [Test]
    procedure ReleaseLetsGoOfBaseAndIde;
    [Test]
    procedure ThemeReachesWindow;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Groups,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

const
  cCheckLine = 8;
  cSaveLine = 9;
  cFreeLine = 10;
  cInserted = '// neu'#13#10'// neu'#13#10;
  cInsertedCount = 2;

{ TAtlasBookmarkServiceTests }

procedure TAtlasBookmarkServiceTests.Setup;
begin
  FBench := TTestMarksBench.Create;
  FMarks := TAtlasIdeBookmarks.Create;
  FMarks.Start(FBench.Base, FBench.Ide);
end;

procedure TAtlasBookmarkServiceTests.TearDown;
begin
  if FMarks <> nil then
  begin
    FMarks.Release;
  end;
  FMarks := nil;
  FreeAndNil(FBench);
end;

function TAtlasBookmarkServiceTests.Add(const AName: string; ALine: Integer): string;
var
  mList: TAtlasBookmarkList;
begin
  FBench.Fake.GivenName := AName;
  FBench.Fake.Active(FBench.UnitFile, ALine);
  FMarks.AddBookmark;
  mList := FMarks.Lists.List(FBench.Project);
  Assert.AreEqual(AName, mList.Bookmarks[mList.Count - 1].Name);
  Result := mList.Bookmarks[mList.Count - 1].Id;
end;

procedure TAtlasBookmarkServiceTests.OpenWindow;
begin
  FMarks.ShowWindow;
  FBench.Fake.WindowLog := '';
end;

procedure TAtlasBookmarkServiceTests.AddWritesMarkAtCaret;
var
  mList: TAtlasBookmarkList;
begin
  Add('Prüfung', cCheckLine);
  Assert.AreEqual('Laden: Pruefen;', FBench.Fake.SuggestedName, 'Vorschlag aus Methode und Zeile');
  mList := FBench.Stored;
  Assert.AreEqual(1, Integer(mList.Count));
  Assert.AreEqual('Prüfung', mList.Bookmarks[0].Name);
  Assert.AreEqual(cCheckLine, mList.Bookmarks[0].Line);
  Assert.AreEqual('Laden', mList.Bookmarks[0].Method);
  Assert.AreEqual(FBench.UnitFile, mList.Bookmarks[0].FileName);
  Assert.AreEqual(1, FBench.Redrawn, 'die Rinne zeigt es sofort');
  Assert.AreEqual('', FBench.Messages);
end;

procedure TAtlasBookmarkServiceTests.AddPrefersLineClickedInGutter;
begin
  FBench.ClickedLine := cFreeLine;
  Add('Freigabe', cCheckLine);
  Assert.AreEqual(cFreeLine, FBench.Stored.Bookmarks[0].Line);
end;

procedure TAtlasBookmarkServiceTests.CancelledNameAddsNothing;
begin
  FMarks.AddBookmark;
  Assert.AreEqual('Laden: Pruefen;', FBench.Fake.SuggestedName, 'gefragt wurde');
  Assert.IsFalse(FMarks.HasBookmarks(FBench.UnitFile));
  Assert.IsFalse(FileExists(TAtlasBookmarks.FileFor(FBench.Project, False)), 'keine Datei');
  Assert.AreEqual(0, FBench.Redrawn);
end;

procedure TAtlasBookmarkServiceTests.AddExplainsWhatIsMissing;
begin
  FBench.Fake.GivenName := 'X';
  FBench.Switch(False, True);
  FMarks.AddBookmark;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksDisabled) + sLineBreak, FBench.Messages);
  FBench.Messages := '';
  FBench.Switch(True, True);
  FBench.Fake.Active('', 0);
  FMarks.AddBookmark;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoEditor) + sLineBreak, FBench.Messages);
  FBench.Messages := '';
  FBench.Fake.Active(FBench.UnitFile, cCheckLine);
  FBench.Project := '';
  FMarks.AddBookmark;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject) + sLineBreak, FBench.Messages);
  Assert.AreEqual('', FBench.Fake.SuggestedName, 'ohne Ziel keine Frage nach dem Namen');
end;

procedure TAtlasBookmarkServiceTests.AddSelectsNewMarkInOpenWindow;
var
  mId: string;
begin
  OpenWindow;
  Add('Eins', cCheckLine);
  mId := Add('Zwei', cSaveLine);
  Assert.AreEqual(mId, FBench.Fake.WindowSelected);
  Assert.AreEqual(2, Integer(Length(FBench.Fake.WindowMarks)));
  Assert.AreEqual('Zwei', FBench.Fake.WindowMarks[1].DisplayName);
  Assert.AreEqual(FBench.UnitFile, FBench.Fake.WindowFile);
  Assert.AreEqual('Lesezeichen in Demo.dproj: 2, davon 0 nicht gefunden · ' +
    TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksStoredLocal), FBench.Fake.WindowPlace);
end;

procedure TAtlasBookmarkServiceTests.GoToOffersMarksAndJumpsToChoice;
var
  mId: string;
begin
  Add('Prüfung', cCheckLine);
  mId := Add('Freigabe', cFreeLine);
  FMarks.AssignNumber(FBench.Project, mId, 3);
  FMarks.GoToBookmark;
  Assert.AreEqual(2, Integer(Length(FBench.Fake.Picks)));
  Assert.AreEqual('Prüfung', FBench.Fake.Picks[0].Caption);
  Assert.AreEqual('3 · Freigabe', FBench.Fake.Picks[1].Caption);
  Assert.IsTrue(FBench.Fake.Picks[1].Path.EndsWith('Kunde.pas:11 › Laden'), FBench.Fake.Picks[1].Path);
  Assert.AreEqual('FreeAndNil(mListe);', FBench.Fake.Picks[1].Description);
  Assert.AreEqual('', FBench.Opened, 'erst die Auswahl springt');
  FBench.Fake.Choose(1);
  Assert.AreEqual('Kunde.pas:10;', FBench.Opened);
end;

procedure TAtlasBookmarkServiceTests.GoToFollowsChangedTextFirst;
var
  mList: TAtlasBookmarkList;
begin
  Add('Prüfung', cCheckLine);
  Add('Freigabe', cFreeLine);
  FBench.Put(FBench.UnitFile, cInserted + TTestMarksBench.Code.Replace('  FreeAndNil(mListe);'#13#10, ''));
  FMarks.GoToBookmark;
  Assert.IsFalse(FBench.Fake.Picks[0].Lost);
  Assert.IsTrue(FBench.Fake.Picks[1].Lost, 'seine Zeile ist gelöscht');
  Assert.AreEqual('FreeAndNil(mListe);', FBench.Fake.Picks[1].Description, 'der gemerkte Zeilentext');
  mList := FBench.Stored;
  Assert.AreEqual(cCheckLine + cInsertedCount, mList.Bookmarks[0].Line, 'gespeichert');
  Assert.IsTrue(mList.Bookmarks[1].Lost);
end;

procedure TAtlasBookmarkServiceTests.GoToExplainsWhyNothingAppears;
begin
  FMarks.GoToBookmark;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNone) + sLineBreak, FBench.Messages);
  FBench.Messages := '';
  FBench.Project := '';
  FMarks.GoToBookmark;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject) + sLineBreak, FBench.Messages);
  FBench.Messages := '';
  FBench.Switch(False, False);
  FMarks.GoToBookmark;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksDisabled) + sLineBreak, FBench.Messages);
  Assert.AreEqual(0, Integer(Length(FBench.Fake.Picks)));
end;

procedure TAtlasBookmarkServiceTests.OpenFollowsInsertedLinesAndSavesThem;
var
  mId: string;
begin
  mId := Add('Prüfung', cCheckLine);
  OpenWindow;
  FBench.Put(FBench.UnitFile, cInserted + TTestMarksBench.Code);
  FMarks.OpenBookmark(FBench.Project, mId);
  Assert.AreEqual('Kunde.pas:10;', FBench.Opened);
  Assert.AreEqual(cCheckLine + cInsertedCount, FBench.Stored.Bookmarks[0].Line);
  Assert.AreEqual(mId, FBench.Fake.WindowSelected);
  Assert.AreEqual(cCheckLine + cInsertedCount, FBench.Fake.WindowMarks[0].Line);
  Assert.AreEqual('', FBench.Messages);
end;

procedure TAtlasBookmarkServiceTests.OpenLostMarkSaysSo;
var
  mId: string;
begin
  mId := Add('Prüfung', cCheckLine);
  FBench.Put(FBench.UnitFile, '');
  FMarks.OpenBookmark(FBench.Project, mId);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarksLostJump, ['Prüfung']) + sLineBreak,
    FBench.Messages);
  Assert.AreEqual('Kunde.pas:8;', FBench.Opened);
  Assert.IsTrue(FBench.Stored.Bookmarks[0].Lost);
end;

procedure TAtlasBookmarkServiceTests.RenameDeleteAndMoveChangeTheFile;
var
  mFirst, mSecond: string;
  mList: TAtlasBookmarkList;
begin
  mFirst := Add('Eins', cCheckLine);
  mSecond := Add('Zwei', cSaveLine);
  OpenWindow;
  FMarks.RenameBookmark(FBench.Project, mFirst, 'Uno');
  Assert.AreEqual('Uno', FBench.Stored.Bookmarks[0].Name);
  Assert.AreEqual(mFirst, FBench.Fake.WindowSelected);
  FMarks.MoveBookmark(FBench.Project, mSecond, mFirst);
  mList := FBench.Stored;
  Assert.AreEqual('Zwei', mList.Bookmarks[0].Name);
  Assert.AreEqual('Uno', mList.Bookmarks[1].Name);
  Assert.AreEqual(mSecond, FBench.Fake.WindowSelected);
  FMarks.DeleteBookmark(FBench.Project, mSecond);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarksDeleteConfirm, ['Zwei']), FBench.Fake.Question);
  mList := FBench.Stored;
  Assert.AreEqual(1, Integer(mList.Count));
  Assert.AreEqual('Uno', mList.Bookmarks[0].Name);
  Assert.AreEqual(1, Integer(Length(FBench.Fake.WindowMarks)));
  FMarks.DeleteBookmark(FBench.Project, mFirst);
  Assert.IsFalse(FileExists(TAtlasBookmarks.FileFor(FBench.Project, False)), 'leere Liste ohne Datei');
end;

procedure TAtlasBookmarkServiceTests.DeleteKeepsMarkWhenRefused;
var
  mId: string;
begin
  mId := Add('Eins', cCheckLine);
  FBench.Fake.Refuse := True;
  FMarks.DeleteBookmark(FBench.Project, mId);
  Assert.AreNotEqual('', FBench.Fake.Question);
  Assert.AreEqual(1, Integer(FBench.Stored.Count));
end;

procedure TAtlasBookmarkServiceTests.UnknownMarkIsIgnored;
begin
  Add('Eins', cCheckLine);
  OpenWindow;
  FBench.Redrawn := 0;
  FMarks.OpenBookmark(FBench.Project, 'unbekannt');
  FMarks.RenameBookmark(FBench.Project, 'unbekannt', 'X');
  FMarks.MoveBookmark(FBench.Project, 'unbekannt', '');
  FMarks.DeleteBookmark(FBench.Project, 'unbekannt');
  FMarks.AssignNumber(FBench.Project, 'unbekannt', 1);
  Assert.AreEqual('', FBench.Opened);
  Assert.AreEqual('', FBench.Fake.Question, 'keine Rückfrage');
  Assert.AreEqual(0, FBench.Redrawn);
  Assert.AreEqual('Eins', FBench.Stored.Bookmarks[0].Name);
  Assert.AreEqual(0, FBench.Stored.Bookmarks[0].Number);
end;

procedure TAtlasBookmarkServiceTests.NumberMovesBetweenMarks;
var
  mFirst, mSecond: string;
  mList: TAtlasBookmarkList;
begin
  mFirst := Add('Eins', cCheckLine);
  mSecond := Add('Zwei', cSaveLine);
  FMarks.AssignNumber(FBench.Project, mFirst, 4);
  Assert.AreEqual(4, FBench.Stored.Bookmarks[0].Number);
  FMarks.AssignNumber(FBench.Project, mSecond, 4);
  mList := FBench.Stored;
  Assert.AreEqual(0, mList.Bookmarks[0].Number, 'die Nummer gibt es nur einmal');
  Assert.AreEqual(4, mList.Bookmarks[1].Number);
  FBench.Switch(True, False);
  FMarks.AssignNumber(FBench.Project, mFirst, 5);
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.QuickBookmarkDisabled) + sLineBreak, FBench.Messages);
  Assert.AreEqual(0, FBench.Stored.Bookmarks[0].Number);
end;

procedure TAtlasBookmarkServiceTests.TrackFollowsTextAndSaves;
begin
  Add('Prüfung', cCheckLine);
  Assert.IsFalse(FMarks.Track(FBench.UnitFile, TTestMarksBench.Code), 'nichts bewegt');
  Assert.IsTrue(FMarks.Track(FBench.UnitFile, cInserted + TTestMarksBench.Code));
  Assert.AreEqual(cCheckLine + cInsertedCount, FBench.Stored.Bookmarks[0].Line);
  Assert.AreEqual(1, Integer(Length(FMarks.BookmarksAt(FBench.UnitFile, cCheckLine + cInsertedCount))));
  Assert.AreEqual(0, Integer(Length(FMarks.BookmarksAt(FBench.UnitFile, cCheckLine))));
end;

procedure TAtlasBookmarkServiceTests.TrackSwitchesWindowToProjectInFront;
begin
  Add('Prüfung', cCheckLine);
  OpenWindow;
  Assert.AreEqual(1, Integer(Length(FBench.Fake.WindowMarks)));
  FBench.Project := FBench.FileOf('Andere.dproj');
  // Andere.dproj im selben Ordner teilt sich die Ablage; die Fußzeile nennt das neue Projekt.
  FMarks.Track(FBench.UnitFile, TTestMarksBench.Code);
  Assert.AreEqual(FBench.Project, FMarks.WindowProject);
  Assert.IsTrue(FBench.Fake.WindowPlace.StartsWith('Lesezeichen in Andere.dproj: '), FBench.Fake.WindowPlace);
end;

procedure TAtlasBookmarkServiceTests.TrackChecksOffFinishedGroupPlaces;
var
  mList: TAtlasBookmarkList;
  mPlace: TAtlasBookmarkGroupPlace;
  mValues: TAtlasMarksValues;
  mChanged: string;
begin
  mPlace := Default(TAtlasBookmarkGroupPlace);
  mPlace.FileName := FBench.UnitFile;
  mPlace.Line := cFreeLine;
  mList := FMarks.Lists.List(FBench.Project);
  TAtlasBookmarkGroups.Add(mList, 'Freigaben', 'FreeAndNil', [mPlace],
    function(AFileName: string): string
    begin
      Result := TTestMarksBench.Code;
    end, 0);
  FMarks.Lists.ResolveProject(FBench.UnitFile);
  FMarks.Commit(mList, True, '');
  Assert.AreEqual(1, Integer(Length(FMarks.BookmarksAt(FBench.UnitFile, cFreeLine))));
  mChanged := TTestMarksBench.Code.Replace('FreeAndNil(mListe)', 'mListe.Free');
  Assert.IsTrue(FMarks.Track(FBench.UnitFile, mChanged), 'die Zeile ist geändert');
  Assert.IsFalse(FBench.Stored.Bookmarks[0].Done, 'ausgeschaltet bleibt die Stelle offen');
  mValues := FBench.Settings;
  mValues.BookmarkGroupsAutoDone := True;
  FBench.Use(mValues);
  Assert.IsTrue(FMarks.Track(FBench.UnitFile, mChanged));
  Assert.IsTrue(FBench.Stored.Bookmarks[0].Done);
  Assert.AreEqual(0, Integer(Length(FMarks.BookmarksAt(FBench.UnitFile, cFreeLine))), 'erledigt: nicht in der Rinne');
end;

procedure TAtlasBookmarkServiceTests.TrackIgnoresFilesWithoutProjectOrMarks;
begin
  Assert.IsFalse(FMarks.Track('', ''));
  Assert.IsFalse(FMarks.Track(FBench.UnitFile, TTestMarksBench.Code), 'ohne Lesezeichen');
  Add('Prüfung', cCheckLine);
  FBench.Project := '';
  Assert.IsFalse(FMarks.Track(FBench.UnitFile, cInserted + TTestMarksBench.Code), 'ohne Projekt');
  FBench.Project := FBench.FileOf('Demo.dproj');
  FBench.Switch(False, False);
  Assert.IsFalse(FMarks.Track(FBench.UnitFile, cInserted + TTestMarksBench.Code), 'ausgeschaltet');
  Assert.AreEqual(cCheckLine, FBench.Stored.Bookmarks[0].Line);
end;

procedure TAtlasBookmarkServiceTests.GutterLeavesNumbersToPaintedColumn;
var
  mId: string;
begin
  mId := Add('Prüfung', cCheckLine);
  FMarks.AssignNumber(FBench.Project, mId, 1);
  Assert.AreEqual(1, Integer(Length(FMarks.BookmarksAt(FBench.UnitFile, cCheckLine))), 'Spalte noch nicht gezeichnet');
  FBench.Redrawn := 0;
  FMarks.ColumnPainted(True);
  FMarks.ColumnPainted(True);
  Assert.AreEqual(1, FBench.Redrawn, 'nur die Änderung zeichnet neu');
  Assert.IsTrue(FMarks.ColumnShown);
  Assert.AreEqual(0, Integer(Length(FMarks.BookmarksAt(FBench.UnitFile, cCheckLine))));
  FMarks.ColumnPainted(False);
  Assert.AreEqual(1, Integer(Length(FMarks.BookmarksAt(FBench.UnitFile, cCheckLine))));
end;

procedure TAtlasBookmarkServiceTests.GutterNeedsMatchingLineText;
begin
  Add('Prüfung', cCheckLine);
  Assert.IsTrue(FMarks.MarkAt(FBench.UnitFile, cCheckLine, '    Pruefen;  ', True), 'Einrückung zählt nicht');
  Assert.IsFalse(FMarks.MarkAt(FBench.UnitFile, cCheckLine, '  Anderes;', True));
  Assert.IsTrue(FMarks.MarkAt(FBench.UnitFile, cCheckLine, '', False), 'ohne Zeilentext gilt der Anker');
  Assert.IsFalse(FMarks.MarkAt(FBench.UnitFile, cSaveLine, '', False));
  Assert.IsFalse(FMarks.MarkAt(FBench.FileOf('Fremd.pas'), cCheckLine, '', False));
end;

procedure TAtlasBookmarkServiceTests.ShowWindowFillsAndFocuses;
begin
  Add('Prüfung', cCheckLine);
  FBench.Put(FBench.UnitFile, cInserted + TTestMarksBench.Code);
  FMarks.ShowWindow;
  Assert.AreEqual('prepare;show;focus;', FBench.Fake.WindowLog);
  Assert.AreEqual(FBench.Project, FMarks.WindowProject);
  Assert.AreEqual(cCheckLine + cInsertedCount, FBench.Fake.WindowMarks[0].Line, 'vorher wiedergefunden');
  Assert.AreEqual(cCheckLine + cInsertedCount, FBench.Stored.Bookmarks[0].Line);
  FBench.Project := '';
  FMarks.ShowWindow;
  Assert.AreEqual(0, Integer(Length(FBench.Fake.WindowMarks)));
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProjectList), FBench.Fake.WindowPlace);
end;

procedure TAtlasBookmarkServiceTests.ShowWindowStopsWhenOffOrFailing;
begin
  FBench.Fake.WindowFails := True;
  FMarks.ShowWindow;
  Assert.AreEqual('prepare;show;', FBench.Fake.WindowLog, 'ohne Fenster kein Fokus');
  FBench.Fake.WindowLog := '';
  FBench.Switch(False, False);
  FMarks.ShowWindow;
  Assert.AreEqual('', FBench.Fake.WindowLog);
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksDisabled) + sLineBreak, FBench.Messages);
end;

procedure TAtlasBookmarkServiceTests.SwitchingBothKindsOffHidesWindow;
begin
  OpenWindow;
  FBench.Switch(False, True);
  FMarks.ApplySettings;
  Assert.IsTrue(FBench.Fake.WindowShown, 'die schnellen laufen noch');
  FBench.Redrawn := 0;
  FBench.Switch(False, False);
  FMarks.ApplySettings;
  Assert.IsFalse(FBench.Fake.WindowShown);
  Assert.AreEqual(1, FBench.Redrawn, 'die Rinne leert sich');
end;

procedure TAtlasBookmarkServiceTests.SwitchingStorageReadsSharedFile;
var
  mValues: TAtlasMarksValues;
begin
  Add('Lokal', cCheckLine);
  OpenWindow;
  mValues := FBench.Settings;
  mValues.BookmarksShared := True;
  FBench.Use(mValues);
  FMarks.ApplySettings;
  Assert.IsTrue(FBench.Fake.WindowPlace.EndsWith(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksStoredShared)),
    FBench.Fake.WindowPlace);
  Assert.AreEqual('Lokal', FBench.Fake.WindowMarks[0].Name);
  Add('Team', cSaveLine);
  Assert.IsTrue(FileExists(TAtlasBookmarks.FileFor(FBench.Project, True)));
  Assert.AreEqual(2, Integer(FBench.Stored.Count));
  mValues.BookmarksShared := False;
  FBench.Use(mValues);
  FMarks.ApplySettings;
  Assert.AreEqual(1, Integer(Length(FBench.Fake.WindowMarks)), 'die lokale Datei blieb, wie sie war');
end;

procedure TAtlasBookmarkServiceTests.StatusHintGoesAwayWithQuickMarks;
begin
  FMarks.Status('Hinweis');
  Assert.AreEqual('Hinweis', FBench.Status);
  FMarks.ExpireStatus;
  Assert.AreEqual('Hinweis', FBench.Status, 'bleibt einige Sekunden stehen');
  FMarks.ApplySettings;
  Assert.AreEqual('Hinweis', FBench.Status);
  FBench.Switch(True, False);
  FMarks.ApplySettings;
  Assert.AreEqual('', FBench.Status);
  Assert.AreEqual('', FBench.Messages);
end;

procedure TAtlasBookmarkServiceTests.StatusWithoutFieldBecomesMessage;
var
  mBase: TAtlasMarksBase;
begin
  mBase := FBench.Base;
  mBase.Status := nil;
  FMarks.Start(mBase, FBench.Ide);
  FMarks.Status('Hinweis');
  Assert.AreEqual('Hinweis' + sLineBreak, FBench.Messages);
end;

procedure TAtlasBookmarkServiceTests.ReleaseLetsGoOfBaseAndIde;
var
  mFileName: string;
  mLine: Integer;
begin
  Add('Prüfung', cCheckLine);
  FMarks.ColumnPainted(True);
  FMarks.Status('Hinweis');
  FBench.Fake.WindowLog := '';
  FMarks.Release;
  Assert.AreEqual('release;', FBench.Fake.WindowLog);
  Assert.AreEqual('', FBench.Status);
  Assert.IsFalse(FMarks.Running);
  Assert.IsFalse(FMarks.ColumnShown);
  FBench.Redrawn := 0;
  FMarks.ApplySettings;
  FMarks.ThemeChanged;
  FMarks.Say('zu spät');
  FMarks.OpenAt(FBench.UnitFile, 1);
  FMarks.GoToBookmark;
  FMarks.ShowWindow;
  Assert.IsFalse(FMarks.ActiveFile(mFileName, mLine));
  Assert.AreEqual('', mFileName);
  Assert.AreEqual('', FMarks.CurrentProject);
  Assert.AreEqual('', FBench.Messages);
  Assert.AreEqual('', FBench.Opened);
  Assert.AreEqual(0, FBench.Redrawn);
  Assert.AreEqual('release;', FBench.Fake.WindowLog);
end;

procedure TAtlasBookmarkServiceTests.ThemeReachesWindow;
begin
  FBench.Fake.WindowLog := '';
  FMarks.ThemeChanged;
  Assert.AreEqual('theme;', FBench.Fake.WindowLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBookmarkServiceTests);

end.
