unit Atlas.IDE.Designer.Forms.Internals.Groups.Tests;

// Tests für Gruppen ohne Container (#744): Gruppenbildung, Parent-Prüfung,
// Erweitern der Auswahl, Umbenennen, Löschen bis zur Auflösung, Kopieren und
// Ablage als JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerGroupsTests = class
  public
    [Test]
    procedure GroupAndExpand;
    [Test]
    procedure MemberChangesGroup;
    [Test]
    procedure Parents;
    [Test]
    procedure RenameAndDelete;
    [Test]
    procedure CopyBecomesGroup;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure Names;
    [Test]
    procedure FormKeyAndStorePath;
    [Test]
    procedure TouchesIgnoresCase;
    [Test]
    procedure SecondClickOnlyInTime;
    [Test]
    procedure FrameAroundMembers;
    [Test]
    procedure TopLeftLabel;
    [Test]
    procedure RestoreReplacesGroups;
    [Test]
    procedure RulesForHosting;
    [Test]
    procedure StoredGroupsServeHosting;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  System.Types,
  Atlas.IDE.Designer.Forms.Internals.SelectionSets,
  Atlas.IDE.Designer.Forms.Internals.Groups,
  Atlas.IDE.Designer.Forms.Contract.Groups,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets;

/// <summary>Prüfling als IAtlasGroupRules.</summary>
function GroupRulesLogic: IAtlasGroupRules;
begin
  Result := TAtlasGroupRules.Create;
end;

/// <summary>Prüfling als IAtlasGroupStores.</summary>
function GroupStoresLogic: IAtlasGroupStores;
begin
  Result := TAtlasGroupStores.Create;
end;

/// <summary>Prüfling als IAtlasSelectionSetStores.</summary>
function SelectionSetStoresLogic: IAtlasSelectionSetStores;
begin
  Result := TAtlasSelectionSetStores.Create;
end;

const
  cForm = 'C:\Projekt\Main.dfm';

{ TAtlasDesignerGroupsTests }

procedure TAtlasDesignerGroupsTests.GroupAndExpand;
var
  mGroups: TAtlasDesignerGroups;
  mSelection: TArray<string>;
begin
  mGroups := TAtlasDesignerGroups.Create;
  try
    Assert.AreEqual(-1, mGroups.Add(cForm, 'Allein', ['edtA']), 'eins reicht nicht');
    Assert.AreEqual(0, mGroups.Add(cForm, 'Lieferant', ['lblLieferant', 'edtLieferant', 'btnLieferant']));
    mSelection := mGroups.Expand(cForm, ['edtLieferant']);
    Assert.AreEqual(3, Integer(Length(mSelection)));
    Assert.AreEqual('edtLieferant', mSelection[0], 'Geklicktes zuerst');
    Assert.AreEqual(1, Integer(Length(mGroups.Expand(cForm, ['edtOther']))));
    Assert.IsTrue(mGroups.Ungroup(cForm, 'btnLieferant'));
    Assert.AreEqual(1, Integer(Length(mGroups.Expand(cForm, ['edtLieferant']))), 'aufgelöst');
    Assert.IsFalse(mGroups.Ungroup(cForm, 'btnLieferant'));
  finally
    mGroups.Free;
  end;
end;

procedure TAtlasDesignerGroupsTests.MemberChangesGroup;
var
  mGroups: TAtlasDesignerGroups;
begin
  mGroups := TAtlasDesignerGroups.Create;
  try
    mGroups.Add(cForm, 'A', ['a1', 'a2']);
    mGroups.Add(cForm, 'B', ['b1', 'b2', 'b3']);
    mGroups.Add(cForm, 'C', ['a1', 'b1']);
    // A behält nur a2 und löst sich auf, B behält zwei.
    Assert.AreEqual(2, Integer(Length(mGroups.GroupsOf(cForm))));
    Assert.AreEqual(-1, mGroups.IndexOf(cForm, 'a2'));
    Assert.AreEqual(2, Integer(Length(mGroups.GroupsOf(cForm)[mGroups.IndexOf(cForm, 'b2')].Members)));
    Assert.AreEqual('C', mGroups.GroupsOf(cForm)[mGroups.IndexOf(cForm, 'a1')].Name);
  finally
    mGroups.Free;
  end;
end;

procedure TAtlasDesignerGroupsTests.Parents;
begin
  Assert.IsTrue(GroupStoresLogic.SameParent(['pnlA', 'PNLA', 'pnlA']));
  Assert.IsFalse(GroupStoresLogic.SameParent(['pnlA', 'pnlB']));
  Assert.IsFalse(GroupStoresLogic.SameParent([]));
end;

procedure TAtlasDesignerGroupsTests.RenameAndDelete;
var
  mGroups: TAtlasDesignerGroups;
begin
  mGroups := TAtlasDesignerGroups.Create;
  try
    mGroups.Add(cForm, 'Zeile', ['lblA', 'edtA', 'btnA']);
    mGroups.ComponentRenamed(cForm, 'edtA', 'edtName');
    Assert.AreEqual(0, mGroups.IndexOf(cForm, 'edtName'));
    mGroups.ComponentDeleted(cForm, 'btnA');
    Assert.AreEqual(0, mGroups.IndexOf(cForm, 'lblA'), 'zwei bleiben');
    mGroups.ComponentDeleted(cForm, 'lblA');
    Assert.AreEqual(0, Integer(Length(mGroups.GroupsOf(cForm))), 'eine allein löst sich auf');
  finally
    mGroups.Free;
  end;
end;

procedure TAtlasDesignerGroupsTests.CopyBecomesGroup;
var
  mGroups: TAtlasDesignerGroups;
  mGroup, mCopy, mOther: TArray<TAtlasGroupShape>;
begin
  mGroups := TAtlasDesignerGroups.Create;
  try
    mGroups.Add(cForm, 'Lieferant', ['lblA', 'edtA']);
    mGroup := [TAtlasGroupShape.Create('lblA', 'TLabel', Bounds(10, 13, 50, 15)),
      TAtlasGroupShape.Create('edtA', 'TEdit', Bounds(70, 10, 120, 23))];
    mCopy := [TAtlasGroupShape.Create('edtA2', 'TEdit', Bounds(80, 50, 120, 23)),
      TAtlasGroupShape.Create('lblA2', 'TLabel', Bounds(20, 53, 50, 15))];
    mOther := [TAtlasGroupShape.Create('edtB', 'TEdit', Bounds(80, 90, 120, 23)),
      TAtlasGroupShape.Create('lblB', 'TLabel', Bounds(10, 93, 50, 15))];
    Assert.IsTrue(GroupStoresLogic.IsCopy(mGroup, mCopy));
    Assert.IsFalse(GroupStoresLogic.IsCopy(mGroup, mOther), 'andere Lage zueinander');
    Assert.AreEqual(-1, mGroups.AddCopy(cForm, [mGroup], mOther));
    Assert.AreEqual(1, mGroups.AddCopy(cForm, [mGroup], mCopy));
    Assert.AreEqual('Lieferant 2', mGroups.GroupsOf(cForm)[1].Name);
  finally
    mGroups.Free;
  end;
end;

procedure TAtlasDesignerGroupsTests.JsonRoundTrip;
var
  mGroups, mLoaded: TAtlasDesignerGroups;
begin
  mGroups := nil;
  mLoaded := nil;
  try
    mGroups := TAtlasDesignerGroups.Create;
    mLoaded := TAtlasDesignerGroups.Create;
    mGroups.Add(cForm, 'Zeile', ['lblA', 'edtA']);
    Assert.IsTrue(mGroups.Changed);
    Assert.IsTrue(mLoaded.LoadJson(mGroups.ToJson));
    Assert.AreEqual(0, mLoaded.IndexOf(cForm, 'edtA'));
    mLoaded.Restore(cForm, nil);
    Assert.AreEqual(-1, mLoaded.IndexOf(cForm, 'edtA'), 'Rückgängig leert');
    Assert.IsFalse(mLoaded.LoadJson('kaputt'));
  finally
    mLoaded.Free;
    mGroups.Free;
  end;
end;

procedure TAtlasDesignerGroupsTests.Names;
begin
  Assert.AreEqual('Lieferant', GroupStoresLogic.SuggestName(['lblX', 'edtY'], '&Lieferant:'));
  Assert.AreEqual(SelectionSetStoresLogic.SuggestName(['edtAdresseStrasse', 'edtAdressePlz']),
    GroupStoresLogic.SuggestName(['edtAdresseStrasse', 'edtAdressePlz'], ''));
end;

procedure TAtlasDesignerGroupsTests.FormKeyAndStorePath;
var
  mForm: string;
begin
  mForm := TPath.Combine(TPath.Combine('projekt', 'src'), 'Main.dfm');
  Assert.AreEqual('Main.dfm', GroupRulesLogic.FormKey(mForm, True));
  Assert.AreEqual(mForm, GroupRulesLogic.FormKey(mForm, False));
  Assert.AreEqual(TPath.Combine(TPath.Combine('projekt', 'src'), TAtlasGroupRules.cSharedFile),
    GroupRulesLogic.StorePath(mForm, True, 'lokal', 'temp'));
  Assert.AreEqual(TPath.Combine(TPath.Combine('lokal', 'Atlas'), TAtlasGroupRules.cLocalFile),
    GroupRulesLogic.StorePath(mForm, False, 'lokal', 'temp'));
  Assert.AreEqual(TPath.Combine(TPath.Combine('temp', 'Atlas'), TAtlasGroupRules.cLocalFile),
    GroupRulesLogic.StorePath(mForm, False, '', 'temp'));
end;

procedure TAtlasDesignerGroupsTests.TouchesIgnoresCase;
begin
  Assert.IsTrue(GroupRulesLogic.Touches(TArray<string>.Create('Edit1', 'Label1'), TArray<string>.Create('LABEL1')));
  Assert.IsFalse(GroupRulesLogic.Touches(TArray<string>.Create('Edit1'), TArray<string>.Create('Edit2')));
  Assert.IsFalse(GroupRulesLogic.Touches(TArray<string>.Create('Edit1'), nil));
end;

procedure TAtlasDesignerGroupsTests.SecondClickOnlyInTime;
begin
  Assert.IsTrue(GroupRulesLogic.SecondClick(True, TArray<string>.Create('edit1'), 'Edit1', 300, 500));
  Assert.IsFalse(GroupRulesLogic.SecondClick(True, TArray<string>.Create('Edit1'), 'Edit1', 600, 500));
  Assert.IsFalse(GroupRulesLogic.SecondClick(False, TArray<string>.Create('Edit1'), 'Edit1', 300, 500));
  Assert.IsFalse(GroupRulesLogic.SecondClick(True, TArray<string>.Create('Edit1', 'Edit2'), 'Edit1', 300, 500));
  Assert.IsFalse(GroupRulesLogic.SecondClick(True, TArray<string>.Create('Edit2'), 'Edit1', 300, 500));
end;

procedure TAtlasDesignerGroupsTests.FrameAroundMembers;
var
  mFrame: TRect;
begin
  mFrame := GroupRulesLogic.Frame(TArray<TRect>.Create(Rect(10, 10, 50, 30), Rect(60, 40, 100, 60)), 4);
  Assert.AreEqual(6, mFrame.Left);
  Assert.AreEqual(6, mFrame.Top);
  Assert.AreEqual(104, mFrame.Right);
  Assert.AreEqual(64, mFrame.Bottom);
  Assert.IsTrue(GroupRulesLogic.Frame(nil, 4).IsEmpty);
end;

procedure TAtlasDesignerGroupsTests.TopLeftLabel;
begin
  // Oberste zuerst, bei gleicher Höhe die linke.
  Assert.AreEqual(2, GroupRulesLogic.TopLeft(TArray<TRect>.Create(Rect(50, 20, 90, 33), Rect(80, 10, 120, 23),
    Rect(10, 10, 40, 23))));
  Assert.AreEqual(-1, GroupRulesLogic.TopLeft(nil));
end;

procedure TAtlasDesignerGroupsTests.RestoreReplacesGroups;
var
  mGroups: TAtlasDesignerGroups;
begin
  mGroups := TAtlasDesignerGroups.Create;
  try
    mGroups.Add(cForm, 'Alt', ['lblA', 'edtA']);
    mGroups.Changed := False;
    mGroups.Restore(cForm, [TAtlasSelectionSet.Create('Neu', ['lblB', 'edtB']),
      TAtlasSelectionSet.Create('Zwei', ['lblC', 'edtC'])]);
    Assert.AreEqual(-1, mGroups.IndexOf(cForm, 'edtA'), 'alte Gruppe weg');
    Assert.AreEqual(2, Integer(Length(mGroups.GroupsOf(cForm))));
    Assert.AreEqual('Zwei', mGroups.GroupsOf(cForm)[mGroups.IndexOf(cForm, 'lblC')].Name);
    Assert.IsTrue(mGroups.Changed);
  finally
    mGroups.Free;
  end;
end;

procedure TAtlasDesignerGroupsTests.RulesForHosting;
var
  mRules: IAtlasGroupRules;
  mFrame: TRect;
begin
  mRules := TAtlasGroupRules.Create;
  Assert.AreEqual('Main.dfm', mRules.FormKey(TPath.Combine('projekt', 'Main.dfm'), True));
  Assert.AreEqual(TPath.Combine(TPath.Combine('lokal', 'Atlas'), TAtlasGroupRules.cLocalFile),
    mRules.StorePath(cForm, False, 'lokal', 'temp'));
  Assert.IsTrue(mRules.Touches(['edtA', 'lblA'], ['LBLA']));
  Assert.IsFalse(mRules.Touches(['edtA'], ['edtB']));
  Assert.IsTrue(mRules.SecondClick(True, ['edtA'], 'EDTA', 100, 500));
  Assert.IsFalse(mRules.SecondClick(True, ['edtA'], 'edtA', 501, 500), 'zu spät');
  mFrame := mRules.Frame([Rect(10, 20, 30, 40)], 2);
  Assert.AreEqual(8, mFrame.Left);
  Assert.AreEqual(42, mFrame.Bottom);
  Assert.AreEqual(1, mRules.TopLeft([Rect(10, 30, 20, 40), Rect(50, 5, 60, 15)]));
end;

procedure TAtlasDesignerGroupsTests.StoredGroupsServeHosting;
var
  mStores: IAtlasGroupStores;
  mGroups, mLoaded: IAtlasDesignerGroups;
  mShape, mCopy: TArray<TAtlasGroupShape>;
begin
  mStores := TAtlasGroupStores.Create;
  mGroups := mStores.New;
  Assert.AreEqual(0, mGroups.Add(cForm, 'Zeile', ['lblA', 'edtA', 'btnA']));
  Assert.AreEqual('lblA', mGroups.Expand(cForm, ['edtA'])[1]);
  mGroups.ComponentRenamed(cForm, 'lblA', 'lblName');
  mGroups.ComponentDeleted(cForm, 'btnA');
  Assert.AreEqual('edtA,lblName', string.Join(',', mGroups.Expand(cForm, ['edtA'])));
  mShape := [TAtlasGroupShape.Create('lblName', 'TLabel', Bounds(0, 3, 40, 15)),
    TAtlasGroupShape.Create('edtA', 'TEdit', Bounds(50, 0, 90, 23))];
  mCopy := [TAtlasGroupShape.Create('lblName2', 'TLabel', Bounds(0, 33, 40, 15)),
    TAtlasGroupShape.Create('edtA2', 'TEdit', Bounds(50, 30, 90, 23))];
  Assert.IsTrue(mStores.IsCopy(mShape, mCopy));
  Assert.AreEqual(1, mGroups.AddCopy(cForm, [mShape], mCopy));
  mLoaded := mStores.New;
  Assert.IsTrue(mLoaded.LoadJson(mGroups.ToJson));
  Assert.AreEqual(1, mLoaded.IndexOf(cForm, 'edtA2'));
  mLoaded.Restore(cForm, nil);
  Assert.IsFalse(mLoaded.Ungroup(cForm, 'edtA'), 'nach dem Leeren keine Gruppe');
  mLoaded.Changed := False;
  Assert.IsFalse(mLoaded.Changed);
  Assert.IsTrue(mStores.SameParent(['pnlA', 'pnlA']));
  Assert.AreEqual('Kunde', mStores.SuggestName(['lblX', 'edtY'], 'Kunde:'));
end;

end.
