unit Atlas.IDE.Bookmarks.Marks.Internals.GroupService.Tests;

// Lesezeichengruppen (#2557), Ablauf: aus Suchtreffern anlegen, abhaken, zum nächsten offenen springen, aufräumen und
// löschen. IDE und Dienste von Base kommen aus dem Prüfstand (Atlas.Tests.MarksBench).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.Tests.MarksBench,
  Atlas.IDE.Bookmarks.Marks.Internals.Service,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupService;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasMarkGroupServiceTests = class
  private
    FBench: TTestMarksBench;
    FMarks: IAtlasBookmarkService;
    /// <summary>Geprüfter Dienst auf FMarks.</summary>
    FGroups: IAtlasMarkGroupService;
    /// <summary>Stellen in Kunde.pas an ALines.</summary>
    function Places(const ALines: TArray<Integer>): TArray<TAtlasBookmarkGroupPlace>;
    /// <summary>Legt die Gruppe AName aus drei Stellen (Zeilen 8 bis 10) an und liefert ihre Kennung; das Fenster
    /// ist danach offen.</summary>
    function AddThree(const AName: string): string;
    /// <summary>Kennung des Lesezeichens AIndex der Liste.</summary>
    function IdOf(AIndex: Integer): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Gruppe steht auf der Platte, die Meldung nennt Name und Zahl, das Fenster zeigt sie.</summary>
    [Test]
    procedure AddStoresGroupAndShowsWindow;
    [Test]
    procedure AddStopsWhenCancelledOrEmpty;
    /// <summary>Über 500 Stellen fragt Atlas nach; Nein legt nichts an.</summary>
    [Test]
    procedure AddAsksBeforeHundredsOfPlaces;
    [Test]
    procedure AddWithoutProjectSaysSo;
    /// <summary>Ohne benannte Lesezeichen (bookmarks.named) gibt es keine Gruppen.</summary>
    [Test]
    procedure NothingHappensWhenSwitchedOff;
    [Test]
    procedure MarkDoneIsStoredAndKeepsSelection;
    /// <summary>Wer in einer Gruppe abhakt, arbeitet mit „Nächstes offenes“ in ihr weiter.</summary>
    [Test]
    procedure MarkDoneChoosesGroupForNextOpen;
    /// <summary>„Nächstes offenes“ geht von der Schreibmarke aus reihum und überspringt abgehakte.</summary>
    [Test]
    procedure NextOpenContinuesFromCaret;
    [Test]
    procedure NextOpenFollowsInsertedLines;
    /// <summary>Ist die benutzte Gruppe fertig, geht es mit der nächsten offenen weiter; zuletzt sagt es das
    /// Statusfeld.</summary>
    [Test]
    procedure NextOpenSwitchesToGroupWithOpenPlaces;
    [Test]
    procedure NextOpenInFinishedGroupSaysSo;
    [Test]
    procedure NextOpenWithoutProjectSaysSo;
    [Test]
    procedure RemoveDoneCountsInStatus;
    [Test]
    procedure DeleteGroupAsksWithNameAndCount;
    /// <summary>Nach dem Abmelden beginnt „Nächstes offenes“ wieder bei der ersten Gruppe.</summary>
    [Test]
    procedure ReleaseForgetsUsedGroup;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupPlan,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

const
  cCheckLine = 8;
  cSaveLine = 9;
  cFreeLine = 10;

{ TAtlasMarkGroupServiceTests }

procedure TAtlasMarkGroupServiceTests.Setup;
begin
  FBench := TTestMarksBench.Create;
  FMarks := TAtlasIdeBookmarks.Create;
  FMarks.Start(FBench.Base, FBench.Ide);
  FGroups := TAtlasIdeBookmarkGroups.Create(FMarks);
end;

procedure TAtlasMarkGroupServiceTests.TearDown;
begin
  FGroups := nil;
  if FMarks <> nil then
  begin
    FMarks.Release;
  end;
  FMarks := nil;
  FreeAndNil(FBench);
end;

function TAtlasMarkGroupServiceTests.Places(const ALines: TArray<Integer>): TArray<TAtlasBookmarkGroupPlace>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    Result[mIndex].FileName := FBench.UnitFile;
    Result[mIndex].Line := ALines[mIndex];
  end;
end;

function TAtlasMarkGroupServiceTests.AddThree(const AName: string): string;
var
  mList: TAtlasBookmarkList;
begin
  FBench.Fake.GivenName := AName;
  Assert.AreEqual(3, FGroups.AddGroup('Vorschlag', ';', Places([cCheckLine, cSaveLine, cFreeLine])));
  mList := FMarks.Lists.List(FBench.Project);
  Result := mList.Groups[High(mList.Groups)].Id;
  FBench.Messages := '';
end;

function TAtlasMarkGroupServiceTests.IdOf(AIndex: Integer): string;
begin
  Result := FMarks.Lists.List(FBench.Project).Bookmarks[AIndex].Id;
end;

procedure TAtlasMarkGroupServiceTests.AddStoresGroupAndShowsWindow;
var
  mList: TAtlasBookmarkList;
begin
  FBench.Fake.GivenName := 'Semikolons';
  Assert.AreEqual(2, FGroups.AddGroup('Treffer für ;', ';', Places([cCheckLine, cFreeLine, cCheckLine])));
  Assert.AreEqual('Treffer für ;', FBench.Fake.SuggestedName);
  mList := FBench.Stored;
  Assert.AreEqual(2, Integer(mList.Count), 'doppelte Stelle einmal');
  Assert.AreEqual('Semikolons', mList.Groups[0].Name);
  Assert.AreEqual(';', mList.Groups[0].Search);
  Assert.AreEqual(cFreeLine, mList.Bookmarks[1].Line);
  Assert.AreEqual('FreeAndNil(mListe);', mList.Bookmarks[1].Preview, 'verankert am Text der Datei');
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsCreated, ['Semikolons', 2]) + sLineBreak,
    FBench.Messages);
  Assert.AreEqual(2, Integer(Length(FBench.Fake.WindowMarks)));
  Assert.AreEqual('Semikolons', FBench.Fake.WindowMarks[0].GroupName);
end;

procedure TAtlasMarkGroupServiceTests.AddStopsWhenCancelledOrEmpty;
begin
  Assert.AreEqual(0, FGroups.AddGroup('A', ';', Places([cCheckLine])), 'Name abgebrochen');
  FBench.Fake.GivenName := 'A';
  Assert.AreEqual(0, FGroups.AddGroup('A', ';', nil), 'ohne Treffer');
  Assert.AreEqual(0, FGroups.AddGroup('A', ';', Places([-1])), 'ohne gültige Zeile');
  Assert.AreEqual(0, Integer(FBench.Stored.Count));
  Assert.AreEqual(0, Integer(Length(FBench.Stored.Groups)));
  Assert.AreEqual('', FBench.Messages);
end;

procedure TAtlasMarkGroupServiceTests.AddAsksBeforeHundredsOfPlaces;
var
  mLines: TArray<Integer>;
  mCount: Integer;
begin
  mCount := TAtlasBookmarkGroupPlan.cAskAbove + 1;
  mLines := nil;
  SetLength(mLines, mCount);
  FBench.Fake.GivenName := 'Viele';
  FBench.Fake.Refuse := True;
  Assert.AreEqual(0, FGroups.AddGroup('Viele', ';', Places(mLines)));
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsAsk, [mCount]), FBench.Fake.Question);
  Assert.AreEqual('', FBench.Fake.SuggestedName, 'nach dem Nein keine Frage nach dem Namen');
  FBench.Fake.Refuse := False;
  Assert.AreEqual(1, FGroups.AddGroup('Viele', ';', Places(mLines)), 'alle in Zeile 0');
end;

procedure TAtlasMarkGroupServiceTests.AddWithoutProjectSaysSo;
begin
  FBench.Project := '';
  FBench.Fake.GivenName := 'A';
  Assert.AreEqual(0, FGroups.AddGroup('A', ';', Places([cCheckLine])));
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject) + sLineBreak, FBench.Messages);
end;

procedure TAtlasMarkGroupServiceTests.NothingHappensWhenSwitchedOff;
var
  mGroup: string;
begin
  mGroup := AddThree('A');
  FBench.Switch(False, True);
  Assert.IsFalse(FGroups.Available);
  FGroups.MarkDone(IdOf(0), True);
  FGroups.RemoveDone(mGroup);
  FGroups.DeleteGroup(mGroup);
  FGroups.NextOpen;
  FGroups.NextOpenIn(mGroup);
  Assert.AreEqual(0, FGroups.AddGroup('B', ';', Places([cCheckLine])));
  Assert.AreEqual(3, Integer(FBench.Stored.Count));
  Assert.IsFalse(FBench.Stored.Bookmarks[0].Done);
  Assert.AreEqual('', FBench.Opened);
  Assert.AreEqual('', FBench.Fake.Question);
end;

procedure TAtlasMarkGroupServiceTests.MarkDoneIsStoredAndKeepsSelection;
begin
  AddThree('A');
  FGroups.MarkDone(IdOf(1), True);
  Assert.IsTrue(FBench.Stored.Bookmarks[1].Done);
  Assert.AreEqual(IdOf(1), FBench.Fake.WindowSelected);
  Assert.AreEqual(1, FBench.Fake.WindowMarks[0].GroupDone);
  FGroups.MarkDone(IdOf(1), False);
  Assert.IsFalse(FBench.Stored.Bookmarks[1].Done);
end;

procedure TAtlasMarkGroupServiceTests.MarkDoneChoosesGroupForNextOpen;
begin
  AddThree('A');
  FBench.Fake.GivenName := 'B';
  FGroups.AddGroup('B', 'unit', Places([0]));
  FGroups.MarkDone(IdOf(0), True);
  FBench.Fake.Active(FBench.UnitFile, 1);
  FGroups.NextOpen;
  Assert.AreEqual('Kunde.pas:9;', FBench.Opened);
end;

procedure TAtlasMarkGroupServiceTests.NextOpenContinuesFromCaret;
begin
  AddThree('A');
  FGroups.MarkDone(IdOf(1), True);
  FBench.Fake.Active(FBench.UnitFile, cCheckLine);
  FGroups.NextOpen;
  Assert.AreEqual('Kunde.pas:10;', FBench.Opened, 'Zeile 9 ist abgehakt');
  Assert.AreEqual(IdOf(2), FBench.Fake.WindowSelected);
  FBench.Fake.Active(FBench.UnitFile, cFreeLine);
  FGroups.NextOpen;
  Assert.AreEqual('Kunde.pas:10;Kunde.pas:8;', FBench.Opened, 'reihum');
  FBench.Fake.Active('', 0);
  FGroups.NextOpen;
  Assert.AreEqual('Kunde.pas:10;Kunde.pas:8;Kunde.pas:8;', FBench.Opened, 'ohne Editor beim ersten');
end;

procedure TAtlasMarkGroupServiceTests.NextOpenFollowsInsertedLines;
var
  mGroup: string;
begin
  mGroup := AddThree('A');
  FBench.Put(FBench.UnitFile, '// neu'#13#10 + TTestMarksBench.Code);
  FGroups.NextOpenIn(mGroup);
  Assert.AreEqual('Kunde.pas:9;', FBench.Opened);
  Assert.AreEqual(cCheckLine + 1, FBench.Stored.Bookmarks[0].Line);
end;

procedure TAtlasMarkGroupServiceTests.NextOpenSwitchesToGroupWithOpenPlaces;
var
  mFirst, mSecond: string;
begin
  mFirst := AddThree('A');
  FBench.Fake.GivenName := 'B';
  FGroups.AddGroup('B', 'unit', Places([0]));
  mSecond := IdOf(3);
  FBench.Fake.Active(FBench.UnitFile, 1);
  FGroups.NextOpen;
  Assert.AreEqual('Kunde.pas:0;', FBench.Opened, 'zuletzt angelegte Gruppe zuerst');
  FGroups.MarkDone(mSecond, True);
  FGroups.NextOpen;
  Assert.AreEqual('Kunde.pas:0;Kunde.pas:8;', FBench.Opened);
  FGroups.DeleteGroup(mFirst);
  FGroups.NextOpen;
  Assert.AreEqual('Kunde.pas:0;Kunde.pas:8;', FBench.Opened);
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarkGroupsNone), FBench.Status);
end;

procedure TAtlasMarkGroupServiceTests.NextOpenInFinishedGroupSaysSo;
var
  mGroup: string;
  mIndex: Integer;
begin
  mGroup := AddThree('A');
  for mIndex := 0 to 2 do
  begin
    FGroups.MarkDone(IdOf(mIndex), True);
  end;
  FGroups.NextOpenIn(mGroup);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsNoOpen, ['A']), FBench.Status);
  Assert.AreEqual('', FBench.Opened);
end;

procedure TAtlasMarkGroupServiceTests.NextOpenWithoutProjectSaysSo;
begin
  FBench.Project := '';
  FGroups.NextOpen;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject) + sLineBreak, FBench.Messages);
end;

procedure TAtlasMarkGroupServiceTests.RemoveDoneCountsInStatus;
var
  mGroup: string;
begin
  mGroup := AddThree('A');
  FGroups.RemoveDone(mGroup);
  Assert.AreEqual('', FBench.Status, 'nichts abgehakt');
  FGroups.MarkDone(IdOf(0), True);
  FGroups.MarkDone(IdOf(2), True);
  FGroups.RemoveDone(mGroup);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsRemoved, [2]), FBench.Status);
  Assert.AreEqual(1, Integer(FBench.Stored.Count));
  Assert.AreEqual(cSaveLine, FBench.Stored.Bookmarks[0].Line);
  Assert.AreEqual(1, Integer(Length(FBench.Fake.WindowMarks)));
end;

procedure TAtlasMarkGroupServiceTests.DeleteGroupAsksWithNameAndCount;
var
  mGroup: string;
begin
  mGroup := AddThree('Semikolons');
  FBench.Fake.Refuse := True;
  FGroups.DeleteGroup(mGroup);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.BookmarkGroupsDeleteConfirm, ['Semikolons', 3]),
    FBench.Fake.Question);
  Assert.AreEqual(3, Integer(FBench.Stored.Count));
  FBench.Fake.Refuse := False;
  FGroups.DeleteGroup(mGroup);
  Assert.AreEqual(0, Integer(FBench.Stored.Count));
  Assert.AreEqual(0, Integer(Length(FBench.Fake.WindowMarks)));
end;

procedure TAtlasMarkGroupServiceTests.ReleaseForgetsUsedGroup;
begin
  AddThree('A');
  FBench.Fake.GivenName := 'B';
  FGroups.AddGroup('B', 'unit', Places([0]));
  FBench.Fake.Active(FBench.UnitFile, 1);
  FGroups.Release;
  FGroups.NextOpen;
  Assert.AreEqual('Kunde.pas:8;', FBench.Opened);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMarkGroupServiceTests);

end.
