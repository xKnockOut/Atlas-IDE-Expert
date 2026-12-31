unit Rules.Internals.Builtin.WindowControls.Tests;

// Tests des Wissens der Regel control-without-parent (#3390): Vorfahrenkette aus der VCL-Tabelle, Steuerelemente mit
// Fenster (ohne Formulare), Einträge der Option needsWindow (gültig und ungültig), Vorgabe und Namen mit Unit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TWindowControlsTests = class
  public
    [Test]
    procedure ChildControlsAreWinControlsWithoutForms;
    [Test]
    procedure ParseKeepsValidEntriesAndDropsInvalidOnes;
    [Test]
    procedure DefaultsAreAllValid;
    [Test]
    procedure TabNeedIsOnlyFoundForKindTab;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.WindowControls;

{ TWindowControlsTests }

procedure TWindowControlsTests.ChildControlsAreWinControlsWithoutForms;
begin
  Assert.IsTrue(TWindowControls.IsChildControl(TArray<string>.Create('tpanel', 'tcustompanel', 'twincontrol')));
  Assert.IsFalse(TWindowControls.IsChildControl(TArray<string>.Create('tform', 'tcustomform', 'twincontrol')));
  Assert.IsFalse(TWindowControls.IsChildControl(TArray<string>.Create('tgraphiccontrol', 'tcontrol')));
  Assert.IsFalse(TWindowControls.IsChildControl(nil));
end;

procedure TWindowControlsTests.ParseKeepsValidEntriesAndDropsInvalidOnes;
var
  mNeeds: TArray<TWindowNeed>;
begin
  mNeeds := TWindowControls.Parse(TArray<string>.Create('TCustomListBox.Items:write', ' TWinControl.Handle ',
    'ohnepunkt', 'TX.Y:unbekannt', '', '.Member'));
  Assert.AreEqual(2, Integer(Length(mNeeds)));
  Assert.AreEqual('TCustomListBox', mNeeds[0].OwnerClass);
  Assert.AreEqual('Items', mNeeds[0].Member);
  Assert.IsTrue(mNeeds[0].Access = TWindowAccess.Write);
  Assert.AreEqual('TWinControl', mNeeds[1].OwnerClass);
  Assert.IsTrue(mNeeds[1].Access = TWindowAccess.Any);
  mNeeds := nil;
end;

procedure TWindowControlsTests.DefaultsAreAllValid;
begin
  Assert.AreEqual(11, Integer(Length(TWindowControls.Defaults)));
  Assert.AreEqual(Integer(Length(TWindowControls.Defaults)),
    Integer(Length(TWindowControls.Parse(TWindowControls.Defaults))));
end;

procedure TWindowControlsTests.TabNeedIsOnlyFoundForKindTab;
var
  mAncestry: TAncestry;
  mControls: TWindowControls;
begin
  mAncestry := TAncestry.Create(nil, Default(TUnitIndex));
  mControls := TWindowControls.Create(mAncestry, TWindowControls.Parse(TWindowControls.Defaults));
  try
    Assert.IsTrue(mControls.HasTabNeed('PageControl'));
    Assert.IsFalse(mControls.HasTabNeed('Items'));
    Assert.IsFalse(mControls.HasTabNeed('Handle'));
  finally
    mControls.Free;
    mAncestry.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TWindowControlsTests);

end.
