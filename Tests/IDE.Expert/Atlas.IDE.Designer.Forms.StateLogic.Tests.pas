unit Atlas.IDE.Designer.Forms.StateLogic.Tests;

// Tests für die Logik der Gruppe State hinter den Contract-Schnittstellen (TAtlasDesignerStateLogics, #3093): Jeder
// Bereich ist belegt, und die Fabriken liefern Instanzen, die an die Root-Klassen weiterreichen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerStateLogicsTests = class
  public
    [Test]
    procedure NewFillsEveryArea;
    [Test]
    procedure GroupStoreKeepsGroupsAndChanged;
    [Test]
    procedure GroupRulesWithoutState;
    [Test]
    procedure SelectionSetStoreKeepsSets;
    [Test]
    procedure SelectionSetRulesWithoutState;
    [Test]
    procedure DesktopSwitchStartsEmpty;
    [Test]
    procedure UndoFlowWithoutSurfaceHasNoHistory;
    [Test]
    procedure UndoHistoryInstanceLeavesForeignHistory;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Contract.StateLogic,
  Atlas.IDE.Designer.Forms.Contract.Groups,
  Atlas.IDE.Designer.Forms.Contract.SelectionSets,
  Atlas.IDE.Designer.Forms.Contract.DesktopSwitch,
  Atlas.IDE.Designer.Forms.Contract.Undo,
  Atlas.IDE.Designer.Forms.Contract.UndoApply,
  Atlas.IDE.Designer.Forms.Contract.UndoFlow,
  Atlas.IDE.Designer.Forms.Undo,
  Atlas.IDE.Designer.Forms.StateLogic;

procedure TAtlasDesignerStateLogicsTests.NewFillsEveryArea;
var
  mLogic: TAtlasDesignerStateLogic;
begin
  mLogic := TAtlasDesignerStateLogics.New;
  Assert.IsTrue(mLogic.StoredButtons <> nil, 'StoredButtons');
  Assert.IsTrue(mLogic.DesktopLayouts <> nil, 'DesktopLayouts');
  Assert.IsTrue(mLogic.DesktopSwitches <> nil, 'DesktopSwitches');
  Assert.IsTrue(mLogic.GroupRules <> nil, 'GroupRules');
  Assert.IsTrue(mLogic.GroupStores <> nil, 'GroupStores');
  Assert.IsTrue(mLogic.SetMenu <> nil, 'SetMenu');
  Assert.IsTrue(mLogic.SelectionSetStores <> nil, 'SelectionSetStores');
  Assert.IsTrue(mLogic.UndoFlows <> nil, 'UndoFlows');
end;

procedure TAtlasDesignerStateLogicsTests.GroupStoreKeepsGroupsAndChanged;
var
  mGroups: IAtlasDesignerGroups;
begin
  mGroups := TAtlasDesignerStateLogics.New.GroupStores.New;
  Assert.AreEqual(0, mGroups.Add('Form1', 'Adresse', TArray<string>.Create('edtName', 'edtOrt')));
  Assert.AreEqual(Integer(1), Integer(Length(mGroups.GroupsOf('Form1'))));
  Assert.AreEqual(0, mGroups.IndexOf('Form1', 'edtOrt'));
  Assert.IsTrue(mGroups.Changed);
  mGroups.Changed := False;
  Assert.IsFalse(mGroups.Changed);
end;

procedure TAtlasDesignerStateLogicsTests.GroupRulesWithoutState;
var
  mStores: IAtlasGroupStores;
begin
  mStores := TAtlasDesignerStateLogics.New.GroupStores;
  Assert.IsTrue(mStores.SameParent(TArray<string>.Create('Panel1', 'Panel1')));
  Assert.IsFalse(mStores.SameParent(TArray<string>.Create('Panel1', 'Panel2')));
end;

procedure TAtlasDesignerStateLogicsTests.SelectionSetStoreKeepsSets;
var
  mSets: IAtlasSelectionSets;
begin
  mSets := TAtlasDesignerStateLogics.New.SelectionSetStores.New;
  mSets.Add('Form1', 'Knöpfe', TArray<string>.Create('btnOK', 'btnCancel'));
  Assert.AreEqual(Integer(1), Integer(Length(mSets.SetsOf('Form1'))));
  Assert.AreEqual('Knöpfe', mSets.SetsOf('Form1')[0].Name);
  Assert.IsTrue(mSets.Changed);
end;

procedure TAtlasDesignerStateLogicsTests.SelectionSetRulesWithoutState;
var
  mStores: IAtlasSelectionSetStores;
begin
  mStores := TAtlasDesignerStateLogics.New.SelectionSetStores;
  Assert.AreEqual(1, mStores.ShortcutOf(0));
  Assert.AreEqual(0, mStores.ShortcutOf(-1));
end;

procedure TAtlasDesignerStateLogicsTests.DesktopSwitchStartsEmpty;
var
  mSwitch: IAtlasDesktopSwitch;
begin
  mSwitch := TAtlasDesignerStateLogics.New.DesktopSwitches.New;
  Assert.AreEqual('', mSwitch.Remembered);
end;

procedure TAtlasDesignerStateLogicsTests.UndoFlowWithoutSurfaceHasNoHistory;
var
  mFlow: IAtlasDesignerUndoFlow;
  mHistory: IAtlasFormUndoHistory;
begin
  mFlow := TAtlasDesignerStateLogics.New.UndoFlows.New(Default(TAtlasUndoWords), Default(TAtlasUndoReasons));
  mFlow.Enabled := True;
  Assert.IsTrue(mFlow.Enabled);
  Assert.IsFalse(mFlow.Active(nil, mHistory));
  Assert.IsTrue(mHistory = nil);
  Assert.AreEqual(0, mFlow.FormCount);
end;

procedure TAtlasDesignerStateLogicsTests.UndoHistoryInstanceLeavesForeignHistory;
var
  mHistory: TAtlasFormUndoHistory;
  mInstance: IAtlasFormUndoHistory;
begin
  mHistory := TAtlasFormUndoHistory.Create(TAtlasFormUndoHistory.cMinSteps);
  try
    mHistory.Add('object Form1 end', '');
    mHistory.Add('object Form1 Left = 1 end', 'Left');
    mInstance := TAtlasFormUndoHistoryInstance.Create(mHistory, False);
    Assert.IsTrue(mInstance.CanUndo);
    Assert.AreEqual('Left', mInstance.State(mInstance.Index).Caption);
    mInstance := nil;
    Assert.AreEqual(2, Integer(mHistory.Count));
  finally
    mHistory.Free;
  end;
end;

end.
