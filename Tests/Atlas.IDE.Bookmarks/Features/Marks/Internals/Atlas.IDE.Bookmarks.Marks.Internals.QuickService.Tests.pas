unit Atlas.IDE.Bookmarks.Marks.Internals.QuickService.Tests;

// Schnelle Lesezeichen (#1104), Ablauf: Tasten zum Setzen und Springen, nächstes und voriges, die Spalte links der
// Zeilennummern und die Übernahme der IDE-Lesezeichen. IDE und Dienste von Base kommen aus dem Prüfstand
// (Atlas.Tests.MarksBench).

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.MarksBench,
  Atlas.IDE.Bookmarks.Marks.Internals.Service,
  Atlas.IDE.Bookmarks.Marks.Internals.QuickService;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasQuickBookmarkServiceTests = class
  private
    FBench: TTestMarksBench;
    FMarks: IAtlasBookmarkService;
    /// <summary>Geprüfter Dienst auf FMarks.</summary>
    FQuick: IAtlasQuickBookmarkService;
    /// <summary>Stellt die Schreibmarke auf ALine von Kunde.pas.</summary>
    procedure Caret(ALine: Integer);
    /// <summary>Legt die Nummer ANumber an ALine von Kunde.pas.</summary>
    procedure Number(ANumber, ALine: Integer);
    /// <summary>Benanntes Lesezeichen AName an ALine; liefert seine Kennung.</summary>
    function Named(const AName: string; ALine: Integer): string;
    /// <summary>Lesezeichen der Platte als „Nummer@Zeile;“ in der Reihenfolge der Liste.</summary>
    function Saved: string;
    /// <summary>Spalte gezeichnet, IDE-Lesezeichen 1 an Zeile 8 und 2 an Zeile 9 gesetzt, Übernahme an.</summary>
    procedure PrepareImport;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ToggleSetsAndRemovesMark;
    /// <summary>Dieselbe Nummer in einer anderen Zeile zieht um, in derselben fällt sie weg.</summary>
    [Test]
    procedure SetNumberMovesAndRemoves;
    /// <summary>Ausgeschaltet, ohne Datei bzw. ohne Projekt sagt die Meldung, was fehlt.</summary>
    [Test]
    procedure KeysExplainWhatIsMissing;
    [Test]
    procedure JumpFollowsInsertedLines;
    [Test]
    procedure JumpToFreeNumberSaysSo;
    /// <summary>bookmarks.quick.scope = file springt nicht in andere Dateien.</summary>
    [Test]
    procedure JumpStaysInFileWhenScoped;
    /// <summary>Ist die Zeile gelöscht, geht der Sprung zur letzten bekannten und das Statusfeld sagt es.</summary>
    [Test]
    procedure JumpToLostNumberWarns;
    [Test]
    procedure NextAndPreviousGoRound;
    [Test]
    procedure ClickSetsLowestFreeNumberAndRemoves;
    /// <summary>bookmarks.quick.gutterClick aus: Der Klick bleibt ohne Wirkung.</summary>
    [Test]
    procedure ClickCanBeSwitchedOff;
    /// <summary>„Nummer vergeben“ gibt sie dem Marker der Zeile, sonst einem neuen.</summary>
    [Test]
    procedure AssignUsesMarkOfLine;
    /// <summary>„Namen geben“ macht aus dem schnellen ein benanntes Lesezeichen mit derselben Nummer.</summary>
    [Test]
    procedure NameKeepsNumber;
    [Test]
    procedure NameOnEmptyLineCreatesNamedMark;
    [Test]
    procedure CancelledNameChangesNothing;
    /// <summary>Entfernen löscht schnelle ganz; benannte verlieren nur ihre Nummer.</summary>
    [Test]
    procedure RemoveKeepsNamedMarks;
    [Test]
    procedure TargetsNameFileLineAndMark;
    /// <summary>Die Übersichtsleiste zeigt nur gefundene; ausgeschaltet gar keine.</summary>
    [Test]
    procedure OverviewSkipsLostMarks;
    /// <summary>Übernommene IDE-Lesezeichen verschwinden bei der IDE; je Datei nur einmal.</summary>
    [Test]
    procedure ImportTakesIdeMarksOnce;
    /// <summary>Ohne gezeichnete Spalte, ausgeschaltet oder für eine andere Datei bleibt alles bei der IDE.</summary>
    [Test]
    procedure ImportLeavesIdeMarksWhenNotShown;
    /// <summary>Lesezeichen 0 gehört der IDE: nichts zu übernehmen, keine Meldung.</summary>
    [Test]
    procedure ImportLeavesNumberZeroToIde;
    /// <summary>Lässt sich die Liste nicht speichern, bleiben die Lesezeichen bei der IDE.</summary>
    [Test]
    procedure ImportKeepsIdeMarksWhenSavingFails;
    /// <summary>Ausgeschaltet ändert kein Befehl der Spalte etwas.</summary>
    [Test]
    procedure ColumnCommandsNeedQuickMarks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

const
  cCheckLine = 8;
  cSaveLine = 9;
  cFreeLine = 10;
  cInserted = '// neu'#13#10'// neu'#13#10;

{ TAtlasQuickBookmarkServiceTests }

procedure TAtlasQuickBookmarkServiceTests.Setup;
begin
  FBench := TTestMarksBench.Create;
  FMarks := TAtlasIdeBookmarks.Create;
  FMarks.Start(FBench.Base, FBench.Ide);
  FQuick := TAtlasIdeQuickBookmarks.Create(FMarks);
end;

procedure TAtlasQuickBookmarkServiceTests.TearDown;
begin
  FQuick := nil;
  if FMarks <> nil then
  begin
    FMarks.Release;
  end;
  FMarks := nil;
  FreeAndNil(FBench);
end;

procedure TAtlasQuickBookmarkServiceTests.Caret(ALine: Integer);
begin
  FBench.Fake.Active(FBench.UnitFile, ALine);
end;

procedure TAtlasQuickBookmarkServiceTests.Number(ANumber, ALine: Integer);
begin
  Caret(ALine);
  FQuick.QuickSetNumber(ANumber);
end;

function TAtlasQuickBookmarkServiceTests.Named(const AName: string; ALine: Integer): string;
var
  mList: TAtlasBookmarkList;
begin
  Caret(ALine);
  FBench.Fake.GivenName := AName;
  FMarks.AddBookmark;
  FBench.Fake.GivenName := '';
  mList := FMarks.Lists.List(FBench.Project);
  Result := mList.Bookmarks[mList.Count - 1].Id;
end;

function TAtlasQuickBookmarkServiceTests.Saved: string;
var
  mMark: TAtlasBookmark;
begin
  Result := '';
  for mMark in FBench.Stored.Bookmarks do
  begin
    Result := Result + Format('%d@%d;', [mMark.Number, mMark.Line]);
  end;
end;

procedure TAtlasQuickBookmarkServiceTests.PrepareImport;
var
  mValues: TAtlasMarksValues;
begin
  mValues := FBench.Settings;
  mValues.QuickBookmarksImportIde := True;
  FBench.Use(mValues);
  FMarks.ColumnPainted(True);
  FBench.Fake.Marks := [TAtlasIdeBookmarkPos.Create(1, cCheckLine), TAtlasIdeBookmarkPos.Create(2, cSaveLine)];
end;

procedure TAtlasQuickBookmarkServiceTests.ToggleSetsAndRemovesMark;
begin
  Caret(cSaveLine);
  FQuick.QuickToggle;
  Assert.AreEqual('0@9;', Saved);
  Assert.IsTrue(FQuick.HasColumnMarks(FBench.UnitFile));
  Assert.AreEqual(1, Integer(Length(FQuick.ColumnMarksAt(FBench.UnitFile, cSaveLine))));
  Assert.AreEqual(0, Integer(Length(FQuick.ColumnMarksAt(FBench.UnitFile, cCheckLine))));
  FQuick.QuickToggle;
  Assert.AreEqual('', Saved);
  Assert.IsFalse(FQuick.HasColumnMarks(FBench.UnitFile));
end;

procedure TAtlasQuickBookmarkServiceTests.SetNumberMovesAndRemoves;
begin
  Number(3, cCheckLine);
  Assert.AreEqual('3@8;', Saved);
  Number(3, cFreeLine);
  Assert.AreEqual('3@10;', Saved);
  Number(3, cFreeLine);
  Assert.AreEqual('', Saved);
  Number(0, cFreeLine);
  Assert.AreEqual('', Saved, 'es gibt nur 1 bis 9');
end;

procedure TAtlasQuickBookmarkServiceTests.KeysExplainWhatIsMissing;
begin
  FBench.Switch(True, False);
  FQuick.QuickJump(1);
  FQuick.QuickToggle;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.QuickBookmarkDisabled) + sLineBreak +
    TAtlasMarksTexts.Text(TAtlasMarksTextId.QuickBookmarkDisabled) + sLineBreak, FBench.Messages);
  FBench.Switch(True, True);
  FBench.Messages := '';
  FBench.Fake.Active('', 0);
  FQuick.QuickSetNumber(1);
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoEditor) + sLineBreak, FBench.Messages);
  FBench.Messages := '';
  Caret(cCheckLine);
  FBench.Project := '';
  FQuick.QuickToggle;
  FQuick.QuickJump(1);
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject) + sLineBreak +
    TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksNoProject) + sLineBreak, FBench.Messages);
  Assert.AreEqual('', FBench.Opened);
end;

procedure TAtlasQuickBookmarkServiceTests.JumpFollowsInsertedLines;
begin
  Number(2, cFreeLine);
  FBench.Put(FBench.UnitFile, cInserted + TTestMarksBench.Code);
  FQuick.QuickJump(2);
  Assert.AreEqual('Kunde.pas:12;', FBench.Opened);
  Assert.AreEqual('2@12;', Saved);
  Assert.AreEqual('', FBench.Status);
end;

procedure TAtlasQuickBookmarkServiceTests.JumpToFreeNumberSaysSo;
begin
  FQuick.QuickJump(7);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.QuickBookmarkNotAssigned, [7]), FBench.Status);
  Assert.AreEqual('', FBench.Opened);
end;

procedure TAtlasQuickBookmarkServiceTests.JumpStaysInFileWhenScoped;
var
  mValues: TAtlasMarksValues;
begin
  Number(2, cFreeLine);
  FBench.Fake.Active(FBench.FileOf('Liste.pas'), 0);
  FQuick.QuickJump(2);
  Assert.AreEqual('Kunde.pas:10;', FBench.Opened, 'Vorgabe: im ganzen Projekt');
  mValues := FBench.Settings;
  mValues.QuickBookmarksScope := 'file';
  FBench.Use(mValues);
  FQuick.QuickJump(2);
  Assert.AreEqual('Kunde.pas:10;', FBench.Opened, 'kein weiterer Sprung');
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.QuickBookmarkOtherFile, [2]), FBench.Status);
  Caret(0);
  FQuick.QuickJump(2);
  Assert.AreEqual('Kunde.pas:10;Kunde.pas:10;', FBench.Opened, 'in der eigenen Datei');
end;

procedure TAtlasQuickBookmarkServiceTests.JumpToLostNumberWarns;
begin
  Number(2, cFreeLine);
  FBench.Put(FBench.UnitFile, '');
  FQuick.QuickJump(2);
  Assert.AreEqual('Kunde.pas:10;', FBench.Opened);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.QuickBookmarkNotFound, [2]), FBench.Status);
  Assert.IsTrue(FBench.Stored.Bookmarks[0].Lost);
end;

procedure TAtlasQuickBookmarkServiceTests.NextAndPreviousGoRound;
begin
  Caret(0);
  FQuick.NextBookmark;
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.QuickBookmarkNoneInFile), FBench.Status);
  Number(1, cFreeLine);
  Number(2, cCheckLine);
  FQuick.NextBookmark;
  Caret(cFreeLine);
  FQuick.NextBookmark;
  FQuick.PreviousBookmark;
  Caret(cCheckLine);
  FQuick.PreviousBookmark;
  Assert.AreEqual('Kunde.pas:10;Kunde.pas:8;Kunde.pas:8;Kunde.pas:10;', FBench.Opened);
end;

procedure TAtlasQuickBookmarkServiceTests.ClickSetsLowestFreeNumberAndRemoves;
begin
  Assert.AreEqual(1, FQuick.NextNumber(FBench.UnitFile));
  Number(1, cCheckLine);
  Assert.AreEqual(2, FQuick.NextNumber(FBench.UnitFile));
  FQuick.ColumnClick(FBench.UnitFile, cFreeLine);
  Assert.AreEqual('1@8;2@10;', Saved);
  FQuick.ColumnClick(FBench.UnitFile, cCheckLine);
  Assert.AreEqual('2@10;', Saved);
  Assert.AreEqual(1, FQuick.NextNumber(FBench.UnitFile));
end;

procedure TAtlasQuickBookmarkServiceTests.ClickCanBeSwitchedOff;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  mSettings.QuickBookmarksGutterClick := False;
  TAtlasSettings.Update(mSettings);
  FQuick.ColumnClick(FBench.UnitFile, cFreeLine);
  Assert.AreEqual('', Saved);
  Assert.AreEqual('', FBench.Messages);
end;

procedure TAtlasQuickBookmarkServiceTests.AssignUsesMarkOfLine;
begin
  Caret(cCheckLine);
  FQuick.QuickToggle;
  FQuick.ColumnAssign(FBench.UnitFile, cCheckLine, 5);
  Assert.AreEqual('5@8;', Saved, 'der vorhandene Marker bekommt sie');
  FQuick.ColumnAssign(FBench.UnitFile, cSaveLine, 6);
  Assert.AreEqual('5@8;6@9;', Saved);
  FQuick.ColumnAssign(FBench.UnitFile, cSaveLine, 5);
  Assert.AreEqual('0@8;5@9;', Saved, 'die Nummer wechselt den Träger');
end;

procedure TAtlasQuickBookmarkServiceTests.NameKeepsNumber;
var
  mMark: TAtlasBookmark;
begin
  Number(4, cCheckLine);
  FBench.Fake.GivenName := 'Prüfung';
  FQuick.ColumnName(FBench.UnitFile, cCheckLine);
  Assert.AreEqual('Laden', FBench.Fake.SuggestedName, 'bisherige Anzeige als Vorschlag');
  mMark := FBench.Stored.Bookmarks[0];
  Assert.AreEqual('Prüfung', mMark.Name);
  Assert.AreEqual(4, mMark.Number);
  Assert.IsTrue(mMark.Kind = TAtlasBookmarkKind.Named);
end;

procedure TAtlasQuickBookmarkServiceTests.NameOnEmptyLineCreatesNamedMark;
var
  mMark: TAtlasBookmark;
begin
  FBench.Fake.GivenName := 'Speichern prüfen';
  FQuick.ColumnName(FBench.UnitFile, cSaveLine);
  Assert.AreEqual('Laden: Speichern;', FBench.Fake.SuggestedName);
  mMark := FBench.Stored.Bookmarks[0];
  Assert.AreEqual('Speichern prüfen', mMark.Name);
  Assert.AreEqual(cSaveLine, mMark.Line);
  Assert.AreEqual(0, mMark.Number);
  Assert.IsTrue(mMark.Kind = TAtlasBookmarkKind.Named);
end;

procedure TAtlasQuickBookmarkServiceTests.CancelledNameChangesNothing;
begin
  Number(4, cCheckLine);
  FQuick.ColumnName(FBench.UnitFile, cCheckLine);
  FQuick.ColumnName(FBench.UnitFile, cSaveLine);
  Assert.AreEqual('4@8;', Saved);
  Assert.AreEqual('', FBench.Stored.Bookmarks[0].Name);
end;

procedure TAtlasQuickBookmarkServiceTests.RemoveKeepsNamedMarks;
var
  mId: string;
begin
  mId := Named('Prüfung', cCheckLine);
  FMarks.AssignNumber(FBench.Project, mId, 1);
  Number(2, cSaveLine);
  Number(3, cFreeLine);
  FQuick.ColumnRemove(FBench.UnitFile, cSaveLine);
  Assert.AreEqual('1@8;3@10;', Saved);
  FBench.Redrawn := 0;
  FQuick.ColumnRemove(FBench.UnitFile, cSaveLine);
  Assert.AreEqual(0, FBench.Redrawn, 'nichts mehr da');
  FQuick.ColumnRemoveFile(FBench.UnitFile);
  Assert.AreEqual('0@8;', Saved);
  Assert.AreEqual('Prüfung', FBench.Stored.Bookmarks[0].Name);
end;

procedure TAtlasQuickBookmarkServiceTests.TargetsNameFileLineAndMark;
var
  mTargets: TArray<string>;
begin
  Number(4, cCheckLine);
  mTargets := FQuick.NumberTargets(FBench.UnitFile);
  Assert.AreEqual(cMaxBookmarkNumber + 1, Integer(Length(mTargets)));
  Assert.AreEqual('Kunde.pas:9 Laden', mTargets[4]);
  Assert.AreEqual('', mTargets[1]);
  FBench.Project := '';
  Assert.AreEqual('', FQuick.NumberTargets(FBench.UnitFile)[4], 'ohne Projekt');
  FMarks.Release;
  Assert.AreEqual(cMaxBookmarkNumber + 1, Integer(Length(FQuick.NumberTargets(FBench.UnitFile))),
    'auch nach dem Abmelden ein Eintrag je Nummer');
end;

procedure TAtlasQuickBookmarkServiceTests.OverviewSkipsLostMarks;
var
  mMarks: TArray<TAtlasBookmarkView>;
begin
  Number(1, cCheckLine);
  Number(2, cFreeLine);
  FMarks.Track(FBench.UnitFile, TTestMarksBench.Code.Replace('  FreeAndNil(mListe);'#13#10, ''));
  Assert.IsTrue(FQuick.OverviewMarks(FBench.UnitFile, mMarks));
  Assert.AreEqual(1, Integer(Length(mMarks)));
  Assert.AreEqual(1, mMarks[0].Number);
  FBench.Switch(True, False);
  Assert.IsFalse(FQuick.OverviewMarks(FBench.UnitFile, mMarks));
  Assert.AreEqual(0, Integer(Length(mMarks)));
end;

procedure TAtlasQuickBookmarkServiceTests.ImportTakesIdeMarksOnce;
begin
  Number(1, cFreeLine);
  PrepareImport;
  FQuick.ImportIde(FBench.UnitFile);
  Assert.AreEqual('1@10;0@8;2@9;', Saved, 'eine vergebene Nummer kommt ohne Nummer dazu');
  Assert.AreEqual(2, Integer(Length(FBench.Fake.Removed)));
  Assert.AreEqual(1, FBench.Fake.Removed[0]);
  Assert.AreEqual(2, FBench.Fake.Removed[1]);
  Assert.AreEqual(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.QuickBookmarkImported, [2, 'Kunde.pas']) + sLineBreak,
    FBench.Messages);
  FBench.Fake.Marks := [TAtlasIdeBookmarkPos.Create(5, 0)];
  FQuick.ImportIde(FBench.UnitFile);
  Assert.AreEqual('1@10;0@8;2@9;', Saved, 'später gesetzte bleiben bei der IDE');
  Assert.AreEqual(2, Integer(Length(FBench.Fake.Removed)));
end;

procedure TAtlasQuickBookmarkServiceTests.ImportLeavesIdeMarksWhenNotShown;
var
  mValues: TAtlasMarksValues;
begin
  PrepareImport;
  FMarks.ColumnPainted(False);
  FQuick.ImportIde(FBench.UnitFile);
  FMarks.ColumnPainted(True);
  mValues := FBench.Settings;
  mValues.QuickBookmarksImportIde := False;
  FBench.Use(mValues);
  FQuick.ImportIde(FBench.UnitFile);
  mValues.QuickBookmarksImportIde := True;
  FBench.Use(mValues);
  FQuick.ImportIde(FBench.FileOf('Liste.pas'));
  Assert.AreEqual('', Saved);
  Assert.AreEqual(0, Integer(Length(FBench.Fake.Removed)));
  // Keiner der Versuche zählt als „schon übernommen“.
  FQuick.ImportIde(FBench.UnitFile);
  Assert.AreEqual('1@8;2@9;', Saved);
end;

procedure TAtlasQuickBookmarkServiceTests.ImportLeavesNumberZeroToIde;
begin
  PrepareImport;
  FBench.Fake.Marks := [TAtlasIdeBookmarkPos.Create(0, cCheckLine)];
  FQuick.ImportIde(FBench.UnitFile);
  Assert.AreEqual('', Saved);
  Assert.AreEqual(0, Integer(Length(FBench.Fake.Removed)));
  Assert.AreEqual('', FBench.Messages);
end;

procedure TAtlasQuickBookmarkServiceTests.ImportKeepsIdeMarksWhenSavingFails;
begin
  PrepareImport;
  // Ein Ordner mit dem Namen der Ablage: Schreiben scheitert.
  ForceDirectories(TAtlasBookmarks.FileFor(FBench.Project, False));
  FQuick.ImportIde(FBench.UnitFile);
  Assert.AreEqual(0, Integer(Length(FBench.Fake.Removed)));
  Assert.AreEqual(TAtlasMarksTexts.Text(TAtlasMarksTextId.BookmarksSaveFailed) + sLineBreak, FBench.Messages);
end;

procedure TAtlasQuickBookmarkServiceTests.ColumnCommandsNeedQuickMarks;
begin
  Number(4, cCheckLine);
  FBench.Switch(True, False);
  FBench.Fake.GivenName := 'X';
  FQuick.ColumnClick(FBench.UnitFile, cCheckLine);
  FQuick.ColumnAssign(FBench.UnitFile, cCheckLine, 5);
  FQuick.ColumnName(FBench.UnitFile, cCheckLine);
  FQuick.ColumnRemove(FBench.UnitFile, cCheckLine);
  FQuick.ColumnRemoveFile(FBench.UnitFile);
  Assert.AreEqual('4@8;', Saved);
  Assert.AreEqual('', FBench.Stored.Bookmarks[0].Name);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQuickBookmarkServiceTests);

end.
