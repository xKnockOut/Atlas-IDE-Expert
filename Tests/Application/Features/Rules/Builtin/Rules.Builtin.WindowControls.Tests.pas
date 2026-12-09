unit Rules.Builtin.WindowControls.Tests;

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
    procedure ChainOfVclClassComesFromTheTable;
    [Test]
    procedure ChainOfQualifiedNameIsTheSame;
    [Test]
    procedure ChainOfUnknownClassIsEmpty;
    [Test]
    procedure ChildControlsAreWinControlsWithoutForms;
    [Test]
    procedure HasIgnoresCase;
    [Test]
    procedure ParseKeepsValidEntriesAndDropsInvalidOnes;
    [Test]
    procedure DefaultsAreAllValid;
    [Test]
    procedure TabNeedIsOnlyFoundForKindTab;
    [Test]
    procedure BareNameCutsTheUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry,
  Rules.Builtin.WindowControls;

/// <summary>Kette von AClassName ohne Index (nur die VCL-Tabelle), als Text mit Komma.</summary>
function ChainText(const AClassName: string): string;
var
  mAncestry: TAncestry;
  mControls: TWindowControls;
begin
  mAncestry := TAncestry.Create(nil, Default(TUnitIndex));
  mControls := TWindowControls.Create(mAncestry, nil);
  try
    Result := string.Join(',', mControls.ChainOf(AClassName));
  finally
    mControls.Free;
    mAncestry.Free;
  end;
end;

{ TWindowControlsTests }

procedure TWindowControlsTests.ChainOfVclClassComesFromTheTable;
begin
  Assert.AreEqual('tlistbox,tcustomlistbox,twincontrol,tcontrol,tcomponent', ChainText('TListBox'));
  Assert.AreEqual('tform,tcustomform,tscrollingwincontrol,twincontrol,tcontrol,tcomponent', ChainText('TForm'));
end;

procedure TWindowControlsTests.ChainOfQualifiedNameIsTheSame;
begin
  Assert.AreEqual(ChainText('TListBox'), ChainText('Vcl.StdCtrls.TListBox'));
end;

procedure TWindowControlsTests.ChainOfUnknownClassIsEmpty;
begin
  Assert.AreEqual('', ChainText('TMeinDing'));
  Assert.AreEqual('', ChainText(''));
end;

procedure TWindowControlsTests.ChildControlsAreWinControlsWithoutForms;
begin
  Assert.IsTrue(TWindowControls.IsChildControl(TArray<string>.Create('tpanel', 'tcustompanel', 'twincontrol')));
  Assert.IsFalse(TWindowControls.IsChildControl(TArray<string>.Create('tform', 'tcustomform', 'twincontrol')));
  Assert.IsFalse(TWindowControls.IsChildControl(TArray<string>.Create('tgraphiccontrol', 'tcontrol')));
  Assert.IsFalse(TWindowControls.IsChildControl(nil));
end;

procedure TWindowControlsTests.HasIgnoresCase;
begin
  Assert.IsTrue(TWindowControls.Has(TArray<string>.Create('tlistbox', 'twincontrol'), 'TWinControl'));
  Assert.IsFalse(TWindowControls.Has(TArray<string>.Create('tlistbox'), 'TWinControl'));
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

procedure TWindowControlsTests.BareNameCutsTheUnit;
begin
  Assert.AreEqual('TListBox', TWindowControls.BareName('Vcl.StdCtrls.TListBox'));
  Assert.AreEqual('TListBox', TWindowControls.BareName('TListBox'));
  Assert.AreEqual('', TWindowControls.BareName(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TWindowControlsTests);

end.
