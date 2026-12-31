unit Atlas.IDE.Bookmarks.Marks.Internals.Groups.Tests;

// Tests der Lesezeichengruppen in der Liste eines Projekts (#2557): Anlegen aus Fundstellen (doppelte Stellen
// einmal, Name aus dem Suchtext), Abhaken, abgehakte entfernen, Gruppe löschen, automatisch abhaken, wenn der
// Suchtext nicht mehr in der Zeile steht, Ablage der Gruppen in der Datei und Kopf im Fenster.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkGroupsTests = class
  public
    /// <summary>Ein Lesezeichen ohne Namen je Zeile; Gruppe mit Name und Suchtext.</summary>
    [Test]
    procedure AddCreatesOneBookmarkPerLine;
    /// <summary>Ohne Name heißt die Gruppe wie der Suchtext; ohne Stellen keine Gruppe.</summary>
    [Test]
    procedure AddNamesGroupAfterSearch;
    [Test]
    procedure SetDoneOnlyForGroupedBookmarks;
    /// <summary>Abgehakte verschwinden; eine leere Gruppe auch.</summary>
    [Test]
    procedure RemoveDonePrunesEmptyGroup;
    [Test]
    procedure DeleteGroupRemovesItsBookmarks;
    /// <summary>Steht der Suchtext nicht mehr in der Zeile, gilt die Stelle als erledigt.</summary>
    [Test]
    procedure AutoDoneWhenSearchTextGone;
    /// <summary>Gruppen, Zugehörigkeit und Haken überstehen Speichern und Lesen; ohne Gruppen kein Feld.</summary>
    [Test]
    procedure GroupsSurviveJson;
    /// <summary>Ansichten tragen Name und Fortschritt der Gruppe.</summary>
    [Test]
    procedure ViewsCarryProgress;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasBookmarkGroupViewTests = class
  public
    /// <summary>Lesezeichen ohne Gruppe zuerst, dann die Gruppen in der Reihenfolge; ohne Gruppe keine Abschnitte.
    /// </summary>
    [Test]
    procedure SectionsPutUngroupedFirst;
    [Test]
    procedure DoneAndCheckText;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.Groups,
  Atlas.IDE.Bookmarks.Marks.Hosting.GroupView;

const
  cFolder = 'C:\Projekte\';
  cFile = 'C:\Projekte\Source\Kunde.pas';
  cOther = 'C:\Projekte\Source\Liste.pas';
  cProject = 'C:\Projekte\Demo.dproj';

function KundeText: string;
begin
  Result := string.Join(#13#10, TArray<string>.Create('unit Kunde;', '', 'implementation', '',
    'procedure Laden;', 'begin', '  FreeAndNil(mListe);', '  Pruefen;', '  FreeAndNil(mTabelle);', 'end;', '',
    'end.'));
end;

function ListeText: string;
begin
  Result := string.Join(#13#10, TArray<string>.Create('unit Liste;', '', 'implementation', '',
    'procedure Leeren;', 'begin', '  FreeAndNil(mEintrag);', 'end;', '', 'end.'));
end;

function TextOf(AFileName: string): string;
begin
  Result := ListeText;
  if SameText(AFileName, cFile) then
  begin
    Result := KundeText;
  end;
end;

function Place(const AFileName: string; ALine: Integer): TAtlasBookmarkGroupPlace;
begin
  Result := Default(TAtlasBookmarkGroupPlace);
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function Places: TArray<TAtlasBookmarkGroupPlace>;
begin
  Result := [Place(cFile, 6), Place(cOther, 6), Place(cFile, 8), Place(cFile, 6)];
end;

function NewGroup(var AList: TAtlasBookmarkList; const AName: string): string;
begin
  Result := TAtlasBookmarkGroups.Add(AList, AName, 'FreeAndNil', Places, TextOf, EncodeDate(2026, 12, 3));
end;

{ TAtlasBookmarkGroupsTests }

procedure TAtlasBookmarkGroupsTests.AddCreatesOneBookmarkPerLine;
var
  mList: TAtlasBookmarkList;
  mGroup: string;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  mGroup := NewGroup(mList, '  Aufräumen  ');
  Assert.AreNotEqual('', mGroup);
  Assert.AreEqual(3, Integer(mList.Count), 'doppelte Stelle nur einmal');
  Assert.AreEqual(1, Integer(Length(mList.Groups)));
  Assert.AreEqual('Aufräumen', mList.GroupName(mGroup));
  Assert.AreEqual('FreeAndNil', mList.Groups[0].Search);
  Assert.AreEqual(mGroup, mList.Bookmarks[0].Group);
  Assert.AreEqual('', mList.Bookmarks[0].Name, 'Lesezeichen einer Gruppe bleiben ohne Namen');
  Assert.AreEqual(6, mList.Bookmarks[0].Line);
  Assert.AreEqual(8, mList.Bookmarks[1].Line, 'Datei für Datei');
  Assert.AreEqual(cOther, mList.Bookmarks[2].FileName);
  Assert.IsFalse(mList.Bookmarks[0].Done);
end;

procedure TAtlasBookmarkGroupsTests.AddNamesGroupAfterSearch;
var
  mList: TAtlasBookmarkList;
  mGroup: string;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  mGroup := NewGroup(mList, '   ');
  Assert.AreEqual('FreeAndNil', mList.GroupName(mGroup));
  Assert.AreEqual('', TAtlasBookmarkGroups.Add(mList, 'Leer', 'x', nil, TextOf, 0));
  Assert.AreEqual(1, Integer(Length(mList.Groups)));
end;

procedure TAtlasBookmarkGroupsTests.SetDoneOnlyForGroupedBookmarks;
var
  mList: TAtlasBookmarkList;
  mPlain: string;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  NewGroup(mList, 'A');
  mPlain := mList.Add(cFile, KundeText, 7, 'Prüfen', 0);
  Assert.IsTrue(TAtlasBookmarkGroups.SetDone(mList, mList.Bookmarks[0].Id, True));
  Assert.IsTrue(mList.Bookmarks[0].Done);
  Assert.IsFalse(TAtlasBookmarkGroups.SetDone(mList, mList.Bookmarks[0].Id, True), 'schon abgehakt');
  Assert.IsFalse(TAtlasBookmarkGroups.SetDone(mList, mPlain, True), 'ohne Gruppe');
  Assert.IsFalse(TAtlasBookmarkGroups.SetDone(mList, 'unbekannt', True));
  Assert.IsTrue(TAtlasBookmarkGroups.SetDone(mList, mList.Bookmarks[0].Id, False));
end;

procedure TAtlasBookmarkGroupsTests.RemoveDonePrunesEmptyGroup;
var
  mList: TAtlasBookmarkList;
  mGroup: string;
  mIndex: Integer;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  mGroup := NewGroup(mList, 'A');
  TAtlasBookmarkGroups.SetDone(mList, mList.Bookmarks[1].Id, True);
  Assert.AreEqual(1, TAtlasBookmarkGroups.RemoveDone(mList, mGroup));
  Assert.AreEqual(2, Integer(mList.Count));
  Assert.AreEqual(1, Integer(Length(mList.Groups)));
  for mIndex := 0 to mList.Count - 1 do
  begin
    TAtlasBookmarkGroups.SetDone(mList, mList.Bookmarks[mIndex].Id, True);
  end;
  Assert.AreEqual(2, TAtlasBookmarkGroups.RemoveDone(mList, mGroup));
  Assert.AreEqual(0, Integer(Length(mList.Groups)), 'leere Gruppe verschwindet');
end;

procedure TAtlasBookmarkGroupsTests.DeleteGroupRemovesItsBookmarks;
var
  mList: TAtlasBookmarkList;
  mGroup: string;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  mGroup := NewGroup(mList, 'A');
  mList.Add(cFile, KundeText, 7, 'Prüfen', 0);
  Assert.IsTrue(TAtlasBookmarkGroups.DeleteGroup(mList, mGroup));
  Assert.AreEqual(1, Integer(mList.Count));
  Assert.AreEqual('Prüfen', mList.Bookmarks[0].Name);
  Assert.AreEqual(0, Integer(Length(mList.Groups)));
  Assert.IsFalse(TAtlasBookmarkGroups.DeleteGroup(mList, mGroup));
end;

procedure TAtlasBookmarkGroupsTests.AutoDoneWhenSearchTextGone;
var
  mList: TAtlasBookmarkList;
  mChanged: string;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  NewGroup(mList, 'A');
  Assert.IsFalse(TAtlasBookmarkGroups.AutoDone(mList, cFile, KundeText), 'alles steht noch');
  mChanged := KundeText.Replace('FreeAndNil(mListe)', 'mListe.Free');
  Assert.IsTrue(TAtlasBookmarkGroups.AutoDone(mList, cFile, mChanged));
  Assert.IsTrue(mList.Bookmarks[0].Done);
  Assert.IsFalse(mList.Bookmarks[1].Done);
  Assert.IsFalse(mList.Bookmarks[2].Done, 'andere Datei');
  Assert.IsFalse(TAtlasBookmarkGroups.AutoDone(mList, cFile, mChanged), 'schon abgehakt');
end;

procedure TAtlasBookmarkGroupsTests.GroupsSurviveJson;
var
  mList, mBack: TAtlasBookmarkList;
  mGroup, mJson: string;
  mRoot: TJSONObject;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  mList.Add(cFile, KundeText, 7, 'Prüfen', 0);
  mRoot := TJSONObject(TJSONObject.ParseJSONValue(TAtlasBookmarks.ToJson(mList, cFolder)));
  try
    Assert.IsNull(mRoot.GetValue('groups'), 'ohne Gruppen kein Feld');
  finally
    mRoot.Free;
  end;
  mGroup := NewGroup(mList, 'Aufräumen');
  TAtlasBookmarkGroups.SetDone(mList, mList.Bookmarks[1].Id, True);
  mJson := TAtlasBookmarks.ToJson(mList, cFolder);
  Assert.IsTrue(TAtlasBookmarks.Parse(mJson, cFolder, mBack));
  Assert.AreEqual(1, Integer(Length(mBack.Groups)));
  Assert.AreEqual(mGroup, mBack.Groups[0].Id);
  Assert.AreEqual('Aufräumen', mBack.Groups[0].Name);
  Assert.AreEqual('FreeAndNil', mBack.Groups[0].Search);
  Assert.AreEqual(4, Integer(mBack.Count));
  Assert.AreEqual('', mBack.Bookmarks[0].Group);
  Assert.AreEqual('Prüfen', mBack.Bookmarks[0].Name);
  Assert.AreEqual(mGroup, mBack.Bookmarks[1].Group);
  Assert.IsTrue(mBack.Bookmarks[1].Done);
  Assert.AreEqual('', mBack.Bookmarks[2].Name, 'ohne Namen bleibt ohne Namen');
  Assert.IsFalse(mBack.Bookmarks[2].Done);
end;

procedure TAtlasBookmarkGroupsTests.ViewsCarryProgress;
var
  mList: TAtlasBookmarkList;
  mViews: TArray<TAtlasBookmarkView>;
begin
  mList := TAtlasBookmarkList.Create(cProject);
  NewGroup(mList, 'Aufräumen');
  TAtlasBookmarkGroups.SetDone(mList, mList.Bookmarks[0].Id, True);
  mViews := mList.Views;
  Assert.AreEqual('Aufräumen', mViews[1].GroupName);
  Assert.AreEqual(3, mViews[1].GroupTotal);
  Assert.AreEqual(1, mViews[1].GroupDone);
  Assert.IsTrue(mViews[0].Done);
  Assert.IsFalse(mViews[1].Done);
end;

{ TAtlasBookmarkGroupViewTests }

function View(const AId, AGroup: string; ADone: Boolean): TAtlasBookmarkView;
begin
  Result := Default(TAtlasBookmarkView);
  Result.Id := AId;
  Result.Group := AGroup;
  Result.Done := ADone;
end;

procedure TAtlasBookmarkGroupViewTests.SectionsPutUngroupedFirst;
var
  mSections: TArray<string>;
begin
  mSections := TAtlasBookmarkGroupView.Sections([View('a', 'g2', False), View('b', '', False),
    View('c', 'g1', False), View('d', 'G2', False)]);
  Assert.AreEqual(3, Integer(Length(mSections)));
  Assert.AreEqual('', mSections[0]);
  Assert.AreEqual('g2', mSections[1]);
  Assert.AreEqual('g1', mSections[2]);
  Assert.AreEqual(0, Integer(Length(TAtlasBookmarkGroupView.Sections([View('a', '', False)]))),
    'ohne Gruppe keine Gruppenansicht');
  mSections := TAtlasBookmarkGroupView.Sections([View('a', 'g', False)]);
  Assert.AreEqual(1, Integer(Length(mSections)), 'nur Gruppen: kein leerer Abschnitt');
end;

procedure TAtlasBookmarkGroupViewTests.DoneAndCheckText;
var
  mShown: TArray<TAtlasBookmarkView>;
begin
  mShown := [View('a', 'g', True), View('b', 'g', False)];
  Assert.IsTrue(TAtlasBookmarkGroupView.DoneOf(mShown, 'A'));
  Assert.IsFalse(TAtlasBookmarkGroupView.DoneOf(mShown, 'b'));
  Assert.IsFalse(TAtlasBookmarkGroupView.DoneOf(mShown, 'x'));
  Assert.AreEqual(TAtlasBookmarkGroupView.cDone, TAtlasBookmarkGroupView.CheckText(True));
  Assert.AreEqual(TAtlasBookmarkGroupView.cOpen, TAtlasBookmarkGroupView.CheckText(False));
end;

end.
