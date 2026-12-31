unit Atlas.IDE.Designer.Forms.Internals.SelectionSets.Tests;

// Tests der Auswahlsätze (#739): Namensvorschlag, Tasten, Umbenennen und
// Löschen von Komponenten, Sätze pflegen und sortieren, JSON hin und zurück.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Designer.Forms.Internals.SelectionSets,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasSelectionSetsTests = class
  private
    FSets: TAtlasSelectionSets;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SuggestsCommonWord;
    [Test]
    procedure ShortcutsFollowOrder;
    [Test]
    procedure AddSameNameReplaces;
    [Test]
    procedure RenamedComponentStays;
    [Test]
    procedure DeletedComponentLeavesEmptySet;
    [Test]
    procedure MaintainSets;
    [Test]
    procedure FormsAreSeparate;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure BrokenJsonIsEmpty;
    [Test]
    procedure MissingMembers;
    [Test]
    procedure StoreAndKey;
    [Test]
    procedure MenuTagsRoundTrip;
    [Test]
    procedure MenuActions;
    [Test]
    procedure CombinedSelection;
    [Test]
    procedure LowercaseNameIsOneWord;
    [Test]
    procedure MenuAnswersForHosting;
    [Test]
    procedure MenuCombinesSelection;
    [Test]
    procedure StoredSetsServeHosting;
    [Test]
    procedure StoresNamesAndPaths;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils;

/// <summary>Prüfling als IAtlasSetMenu.</summary>
function SetMenuLogic: IAtlasSetMenu;
begin
  Result := TAtlasSetMenu.Create;
end;

/// <summary>Prüfling als IAtlasSelectionSetStores.</summary>
function SelectionSetStoresLogic: IAtlasSelectionSetStores;
begin
  Result := TAtlasSelectionSetStores.Create;
end;

const
  cForm = 'C:\Projekt\uKunden.dfm';

{ TAtlasSelectionSetsTests }

procedure TAtlasSelectionSetsTests.Setup;
begin
  FSets := TAtlasSelectionSets.Create;
end;

procedure TAtlasSelectionSetsTests.TearDown;
begin
  FSets.Free;
  FSets := nil;
end;

procedure TAtlasSelectionSetsTests.SuggestsCommonWord;
begin
  Assert.AreEqual('Adresse', SelectionSetStoresLogic.SuggestName(['edtAdresseStrasse', 'edtAdressePlz',
    'lblAdresseOrt']));
  Assert.AreEqual('Kunde', SelectionSetStoresLogic.SuggestName(['Kunde_Name', 'edtKunde2']));
  Assert.AreEqual('', SelectionSetStoresLogic.SuggestName(['btnOk', 'btnAbbrechen']), 'nur das Präfix gemeinsam');
  Assert.AreEqual('', SelectionSetStoresLogic.SuggestName(['edtName']), 'ein Name allein');
end;

procedure TAtlasSelectionSetsTests.ShortcutsFollowOrder;
begin
  Assert.AreEqual(1, SelectionSetStoresLogic.ShortcutOf(0));
  Assert.AreEqual(9, SelectionSetStoresLogic.ShortcutOf(8));
  Assert.AreEqual(0, SelectionSetStoresLogic.ShortcutOf(9));
  Assert.AreEqual(0, SelectionSetStoresLogic.ShortcutOf(-1));
end;

procedure TAtlasSelectionSetsTests.AddSameNameReplaces;
begin
  Assert.AreEqual(0, FSets.Add(cForm, 'Adressfelder', ['edtStrasse', 'edtPlz', 'edtPlz']));
  Assert.AreEqual(1, FSets.Add(cForm, 'Knöpfe', ['btnOk']));
  Assert.AreEqual(0, FSets.Add(cForm, ' adressfelder ', ['edtOrt']));
  Assert.AreEqual(2, Integer(Length(FSets.SetsOf(cForm))));
  Assert.AreEqual(1, Integer(Length(FSets.SetsOf(cForm)[0].Members)));
  Assert.AreEqual('edtOrt', FSets.SetsOf(cForm)[0].Members[0]);
  Assert.AreEqual(1, Integer(Length(FSets.SetsOf(cForm)[1].Members)), 'Knöpfe unverändert');
  Assert.IsTrue(FSets.Changed);
end;

procedure TAtlasSelectionSetsTests.RenamedComponentStays;
begin
  FSets.Add(cForm, 'Adressfelder', ['edtStrasse', 'edtPlz', 'edtOrt', 'edtLand']);
  FSets.ComponentRenamed(cForm, 'EDTORT', 'edtWohnort');
  Assert.AreEqual('edtWohnort', FSets.SetsOf(cForm)[0].Members[2]);
  Assert.AreEqual(4, Integer(Length(FSets.SetsOf(cForm)[0].Members)));
end;

procedure TAtlasSelectionSetsTests.DeletedComponentLeavesEmptySet;
begin
  FSets.Add(cForm, 'Adressfelder', ['edtStrasse', 'edtPlz', 'edtOrt', 'edtLand']);
  FSets.ComponentDeleted(cForm, 'edtPlz');
  Assert.AreEqual(3, Integer(Length(FSets.SetsOf(cForm)[0].Members)));
  FSets.Add(cForm, 'Einer', ['btnOk']);
  FSets.ComponentDeleted(cForm, 'btnOk');
  Assert.AreEqual(2, Integer(Length(FSets.SetsOf(cForm))), 'leerer Satz bleibt');
  Assert.AreEqual(0, Integer(Length(FSets.SetsOf(cForm)[1].Members)));
end;

procedure TAtlasSelectionSetsTests.MaintainSets;
var
  mSets: TArray<TAtlasSelectionSet>;
begin
  FSets.Add(cForm, 'A', ['a1']);
  FSets.Add(cForm, 'B', ['b1']);
  FSets.Add(cForm, 'C', ['c1']);
  FSets.Move(cForm, 2, -1);
  FSets.Move(cForm, 0, -1);
  mSets := FSets.SetsOf(cForm);
  Assert.AreEqual('A', mSets[0].Name, 'am Rand bleibt er stehen');
  Assert.AreEqual('C', mSets[1].Name);
  Assert.AreEqual('B', mSets[2].Name);
  FSets.Rename(cForm, 1, 'Knöpfe');
  FSets.Rename(cForm, 1, '  ');
  FSets.Replace(cForm, 0, ['x', 'y']);
  FSets.Extend(cForm, 0, ['y', 'z']);
  FSets.Delete(cForm, 2);
  FSets.Delete(cForm, 7);
  mSets := FSets.SetsOf(cForm);
  Assert.AreEqual(2, Integer(Length(mSets)));
  Assert.AreEqual('Knöpfe', mSets[1].Name, 'leerer Name ändert nichts');
  Assert.AreEqual(3, Integer(Length(mSets[0].Members)));
  Assert.AreEqual('z', mSets[0].Members[2]);
end;

procedure TAtlasSelectionSetsTests.FormsAreSeparate;
begin
  FSets.Add(cForm, 'A', ['a1']);
  FSets.Add('C:\Projekt\uLager.dfm', 'B', ['a1']);
  FSets.ComponentDeleted(cForm, 'a1');
  Assert.AreEqual(1, Integer(Length(FSets.SetsOf('c:\projekt\ulager.dfm')[0].Members)));
  Assert.AreEqual(0, Integer(Length(FSets.SetsOf(cForm)[0].Members)));
end;

procedure TAtlasSelectionSetsTests.JsonRoundTrip;
var
  mText: string;
  mLoaded: TAtlasSelectionSets;
  mSets: TArray<TAtlasSelectionSet>;
begin
  FSets.Add(cForm, 'Adressfelder', ['edtStrasse', 'edtPlz']);
  FSets.Add(cForm, 'Leer', []);
  mText := FSets.ToJson;
  mLoaded := TAtlasSelectionSets.Create;
  try
    Assert.IsTrue(mLoaded.LoadJson(mText));
    Assert.IsFalse(mLoaded.Changed);
    mSets := mLoaded.SetsOf(cForm);
    Assert.AreEqual(2, Integer(Length(mSets)));
    Assert.AreEqual('Adressfelder', mSets[0].Name);
    Assert.AreEqual('edtPlz', mSets[0].Members[1]);
    Assert.AreEqual(0, Integer(Length(mSets[1].Members)));
  finally
    mLoaded.Free;
  end;
end;

procedure TAtlasSelectionSetsTests.BrokenJsonIsEmpty;
begin
  FSets.Add(cForm, 'A', ['a1']);
  Assert.IsFalse(FSets.LoadJson('{kaputt'));
  Assert.AreEqual(0, Integer(Length(FSets.SetsOf(cForm))));
  Assert.IsTrue(FSets.LoadJson('{"forms":{"X":[{"name":""},{"name":"B","members":[1,"b"]},7]}}'));
  Assert.AreEqual(1, Integer(Length(FSets.SetsOf('x'))));
  Assert.AreEqual('b', FSets.SetsOf('x')[0].Members[0]);
end;

procedure TAtlasSelectionSetsTests.MissingMembers;
var
  mMissing: TArray<string>;
begin
  mMissing := SelectionSetStoresLogic.Missing(TAtlasSelectionSet.Create('A', ['edtPlz', 'edtOrt']), ['EDTPLZ']);
  Assert.AreEqual(1, Integer(Length(mMissing)));
  Assert.AreEqual('edtOrt', mMissing[0]);
end;

procedure TAtlasSelectionSetsTests.StoreAndKey;
begin
  Assert.AreEqual(TPath.Combine('C:\P\', '.atlas-selection-sets.json'),
    SelectionSetStoresLogic.StorePath('C:\P\Main.dfm', True, 'C:\Local', 'C:\Temp'));
  Assert.AreEqual(TPath.Combine(TPath.Combine('C:\Local', 'Atlas'), 'designer-selection-sets.json'),
    SelectionSetStoresLogic.StorePath('C:\P\Main.dfm', False, 'C:\Local', 'C:\Temp'));
  Assert.AreEqual(TPath.Combine(TPath.Combine('C:\Temp', 'Atlas'), 'designer-selection-sets.json'),
    SelectionSetStoresLogic.StorePath('C:\P\Main.dfm', False, '', 'C:\Temp'), 'ohne LOCALAPPDATA');
  Assert.AreEqual('C:\P\Main.dfm', SelectionSetStoresLogic.FormKey('C:\P\Main.dfm', False));
  Assert.AreEqual(ExtractFileName('C:\P\Main.dfm'), SelectionSetStoresLogic.FormKey('C:\P\Main.dfm', True));
end;

procedure TAtlasSelectionSetsTests.MenuTagsRoundTrip;
var
  mIndex: Integer;
  mAction: TAtlasSetAction;
begin
  Assert.IsTrue(SetMenuLogic.TryDecode(SetMenuLogic.TagOf(3, TAtlasSetAction.Rename), mIndex, mAction));
  Assert.AreEqual(3, mIndex);
  Assert.AreEqual(Ord(TAtlasSetAction.Rename), Ord(mAction));
  Assert.IsTrue(SetMenuLogic.TryDecode(SetMenuLogic.TagOf(0, TAtlasSetAction.Delete), mIndex, mAction));
  Assert.AreEqual(0, mIndex);
  Assert.AreEqual(Ord(TAtlasSetAction.Delete), Ord(mAction));
  Assert.IsFalse(SetMenuLogic.TryDecode(TAtlasSetMenu.cSaveTag, mIndex, mAction), 'Auswahl speichern');
end;

procedure TAtlasSelectionSetsTests.MenuActions;
begin
  Assert.AreEqual(Ord(TAtlasSetAction.Add), Ord(SetMenuLogic.ClickAction(TAtlasSetAction.Restore, True, True)),
    'Umschalt vor Strg');
  Assert.AreEqual(Ord(TAtlasSetAction.Remove), Ord(SetMenuLogic.ClickAction(TAtlasSetAction.Restore, False, True)));
  Assert.AreEqual(Ord(TAtlasSetAction.Restore), Ord(SetMenuLogic.ClickAction(TAtlasSetAction.Restore, False, False)));
  Assert.AreEqual(Ord(TAtlasSetAction.Rename), Ord(SetMenuLogic.ClickAction(TAtlasSetAction.Rename, True, False)),
    'nur Wiederherstellen');
  Assert.IsFalse(SetMenuLogic.Enabled(TAtlasSetAction.Restore, 0), 'leerer Satz grau');
  Assert.IsTrue(SetMenuLogic.Enabled(TAtlasSetAction.Rename, 0), 'pflegen geht');
  Assert.IsTrue(SetMenuLogic.Enabled(TAtlasSetAction.Add, 2));
  Assert.IsTrue(SetMenuLogic.BreakBefore(TAtlasSetAction.Overwrite));
  Assert.IsTrue(SetMenuLogic.BreakBefore(TAtlasSetAction.Up));
  Assert.IsFalse(SetMenuLogic.BreakBefore(TAtlasSetAction.Down));
  Assert.AreEqual(0, SetMenuLogic.ShortcutIndex(Ord('1'), True));
  Assert.AreEqual(8, SetMenuLogic.ShortcutIndex(Ord('9'), True));
  Assert.AreEqual(-1, SetMenuLogic.ShortcutIndex(Ord('0'), True));
  Assert.AreEqual(-1, SetMenuLogic.ShortcutIndex(Ord('1'), False), 'ohne Strg+Umschalt');
end;

procedure TAtlasSelectionSetsTests.CombinedSelection;
var
  mOwner: TComponent;
  mA, mB, mC: TComponent;
  mResult: TArray<TComponent>;
begin
  mOwner := TComponent.Create(nil);
  try
    mA := TComponent.Create(mOwner);
    mB := TComponent.Create(mOwner);
    mC := TComponent.Create(mOwner);
    mResult := SetMenuLogic.Combined(TArray<TComponent>.Create(mA, mB), TArray<TComponent>.Create(mB, mC),
      TAtlasSetAction.Restore);
    Assert.AreEqual(2, Integer(Length(mResult)));
    Assert.AreSame(mB, mResult[0]);
    Assert.AreSame(mC, mResult[1]);
    mResult := SetMenuLogic.Combined(TArray<TComponent>.Create(mA, mB), TArray<TComponent>.Create(mB, mC),
      TAtlasSetAction.Add);
    Assert.AreEqual(3, Integer(Length(mResult)));
    Assert.AreSame(mA, mResult[0]);
    Assert.AreSame(mB, mResult[1]);
    Assert.AreSame(mC, mResult[2]);
    mResult := SetMenuLogic.Combined(TArray<TComponent>.Create(mA, mB), TArray<TComponent>.Create(mB, mC),
      TAtlasSetAction.Remove);
    Assert.AreEqual(1, Integer(Length(mResult)));
    Assert.AreSame(mA, mResult[0]);
    mResult := nil;
  finally
    mOwner.Free;
  end;
end;

procedure TAtlasSelectionSetsTests.LowercaseNameIsOneWord;
begin
  // Ein Name nur aus Kleinbuchstaben hat kein Präfix, er ist selbst das Wort.
  Assert.AreEqual('kunde', SelectionSetStoresLogic.SuggestName(['kunde', 'KundeNeu']));
  Assert.AreEqual('', SelectionSetStoresLogic.SuggestName(['kunde', 'edtLager']));
end;

procedure TAtlasSelectionSetsTests.MenuAnswersForHosting;
var
  mMenu: IAtlasSetMenu;
  mIndex: Integer;
  mAction: TAtlasSetAction;
begin
  mMenu := TAtlasSetMenu.Create;
  Assert.IsTrue(mMenu.TryDecode(mMenu.TagOf(5, TAtlasSetAction.Extend), mIndex, mAction));
  Assert.AreEqual(5, mIndex);
  Assert.AreEqual(Ord(TAtlasSetAction.Extend), Ord(mAction));
  Assert.IsFalse(mMenu.TryDecode(TAtlasSetMenuConsts.cSaveTag, mIndex, mAction));
  Assert.AreEqual(Ord(TAtlasSetAction.Remove), Ord(mMenu.ClickAction(TAtlasSetAction.Restore, False, True)),
    'Strg nimmt heraus');
  Assert.AreEqual(Ord(TAtlasSetAction.Add), Ord(mMenu.ClickAction(TAtlasSetAction.Restore, True, False)));
  Assert.IsTrue(mMenu.Selects(TAtlasSetAction.Remove));
  Assert.IsFalse(mMenu.Selects(TAtlasSetAction.Overwrite));
  Assert.IsFalse(mMenu.Enabled(TAtlasSetAction.Add, 0), 'leerer Satz');
  Assert.IsTrue(mMenu.Enabled(TAtlasSetAction.Delete, 0));
  Assert.IsTrue(mMenu.BreakBefore(TAtlasSetAction.Up));
  Assert.IsFalse(mMenu.BreakBefore(TAtlasSetAction.Rename));
  Assert.AreEqual(2, mMenu.ShortcutIndex(Ord('3'), True));
  Assert.AreEqual(-1, mMenu.ShortcutIndex(Ord('3'), False));
end;

procedure TAtlasSelectionSetsTests.MenuCombinesSelection;
var
  mOwner, mA, mB: TComponent;
  mResult: TArray<TComponent>;
begin
  mOwner := TComponent.Create(nil);
  try
    mA := TComponent.Create(mOwner);
    mB := TComponent.Create(mOwner);
    mResult := (TAtlasSetMenu.Create as IAtlasSetMenu).Combined(TArray<TComponent>.Create(mA),
      TArray<TComponent>.Create(mB), TAtlasSetAction.Add);
    Assert.AreEqual(2, Integer(Length(mResult)), 'Satz dazu');
    Assert.AreSame(mA, mResult[0]);
    Assert.AreSame(mB, mResult[1]);
    mResult := nil;
  finally
    mOwner.Free;
  end;
end;

procedure TAtlasSelectionSetsTests.StoredSetsServeHosting;
var
  mSets, mLoaded: IAtlasSelectionSets;
  mStored: TArray<TAtlasSelectionSet>;
begin
  mSets := (TAtlasSelectionSetStores.Create as IAtlasSelectionSetStores).New;
  Assert.AreEqual(0, mSets.Add(cForm, 'Erster', ['edtA']));
  Assert.AreEqual(1, mSets.Add(cForm, 'Zweiter', ['edtB', 'edtC']));
  mSets.Replace(cForm, 0, ['edtX']);
  mSets.Extend(cForm, 0, ['edtY']);
  mSets.Rename(cForm, 1, 'Paar');
  mSets.Move(cForm, 1, -1);
  mSets.ComponentRenamed(cForm, 'edtB', 'edtNeu');
  mSets.ComponentDeleted(cForm, 'edtC');
  mStored := mSets.SetsOf(cForm);
  Assert.AreEqual('Paar', mStored[0].Name, 'nach oben verschoben');
  Assert.AreEqual('edtNeu', string.Join(',', mStored[0].Members));
  Assert.AreEqual('edtX,edtY', string.Join(',', mStored[1].Members));
  mSets.Delete(cForm, 0);
  Assert.IsTrue(mSets.Changed);
  mSets.Changed := False;
  Assert.IsFalse(mSets.Changed);
  mLoaded := (TAtlasSelectionSetStores.Create as IAtlasSelectionSetStores).New;
  Assert.IsTrue(mLoaded.LoadJson(mSets.ToJson));
  Assert.AreEqual(1, Integer(Length(mLoaded.SetsOf(cForm))));
  Assert.AreEqual('Erster', mLoaded.SetsOf(cForm)[0].Name);
end;

procedure TAtlasSelectionSetsTests.StoresNamesAndPaths;
var
  mStores: IAtlasSelectionSetStores;
  mMissing: TArray<string>;
begin
  mStores := TAtlasSelectionSetStores.Create;
  Assert.AreEqual(3, mStores.ShortcutOf(2));
  Assert.AreEqual('Lager', mStores.SuggestName(['edtLagerOrt', 'lblLager']));
  mMissing := mStores.Missing(TAtlasSelectionSet.Create('A', ['edtA', 'edtB']), ['edtB']);
  Assert.AreEqual('edtA', string.Join(',', mMissing));
  Assert.AreEqual(TPath.Combine('C:\P\', '.atlas-selection-sets.json'),
    mStores.StorePath('C:\P\Main.dfm', True, 'C:\Local', 'C:\Temp'), 'gemeinsam neben dem Formular');
  Assert.AreEqual(ExtractFileName('C:\P\Main.dfm'), mStores.FormKey('C:\P\Main.dfm', True));
  Assert.AreEqual('C:\P\Main.dfm', mStores.FormKey('C:\P\Main.dfm', False));
end;

end.
