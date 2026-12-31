/// <summary>Fenster „Merge-Konflikt vergleichen“ (#1892): Spalten je Art des Blocks, Größe der Ansicht, Wahl der
/// Knöpfe. Baut das Fenster wirklich auf; läuft nur mit der VCL.</summary>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Compare.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Compare;

type
  /// <summary>Tests von TAtlasConflictCompare.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasConflictCompareTests = class
  private
    /// <summary>Fenster zum ersten Block von AText; der Aufrufer gibt es frei.</summary>
    function DialogFor(const AText: string): TAtlasConflictCompareDialog;
  public
    /// <summary>Zweiwege: zwei Spalten, die zusammen das Fenster füllen, eine Zeile je Zeile des Blocks.</summary>
    [Test]
    procedure TwoWayShowsTwoColumns;
    /// <summary>Dreiwege: die Basis steht in der Mitte.</summary>
    [Test]
    procedure ThreeWayShowsTheBaseInTheMiddle;
    /// <summary>Lange Zeilen verbreitern die Spalten; jeder Kopf steht trotzdem über seiner Spalte.</summary>
    [Test]
    procedure HeadsStandOverWideColumns;
    /// <summary>Jeder Knopf liefert seine Fassung, Schließen keine.</summary>
    [Test]
    procedure ButtonsChooseAVersion;
  end;

implementation

uses
  System.UITypes,
  Atlas.IDE.VersionControl.Conflicts.Contract,
  Atlas.IDE.VersionControl.Conflicts.Providers.Plan,
  Atlas.Tests.DialogSmoke;

{ TAtlasConflictCompareTests }

function TAtlasConflictCompareTests.DialogFor(const AText: string): TAtlasConflictCompareDialog;
var
  mPlan: IAtlasConflictPlan;
begin
  mPlan := TAtlasConflictPlan.Create;
  Result := TAtlasConflictCompareDialog.CreateDialog(nil, 'C:\p\A.pas', mPlan.Blocks(AText)[0],
    mPlan.Rows(mPlan.Blocks(AText)[0]));
end;

procedure TAtlasConflictCompareTests.TwoWayShowsTwoColumns;
var
  mDialog: TAtlasConflictCompareDialog;
begin
  mDialog := DialogFor('<<<<<<< HEAD'#10'A := 1;'#10'B := 1;'#10'======='#10'A := 2;'#10'>>>>>>> topic'#10);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(Length(mDialog.Heads)));
    Assert.AreEqual(2 * mDialog.View.ColumnWidth, Integer(mDialog.View.Width));
    Assert.AreEqual(2 * mDialog.View.RowHeight, Integer(mDialog.View.Height));
    Assert.IsTrue(mDialog.SummaryLabel.Caption <> '');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasConflictCompareTests.ThreeWayShowsTheBaseInTheMiddle;
var
  mDialog: TAtlasConflictCompareDialog;
begin
  mDialog := DialogFor('<<<<<<< HEAD'#10'A := 1;'#10'||||||| 1a2b3c'#10'A := 0;'#10'======='#10'A := 2;'#10 +
    '>>>>>>> topic'#10);
  try
    Assert.AreEqual(3, Integer(Length(mDialog.Heads)));
    Assert.Contains(mDialog.Heads[1].Caption, '1a2b3c');
    Assert.Contains(mDialog.Heads[2].Caption, 'topic');
    Assert.AreEqual(3 * mDialog.View.ColumnWidth, Integer(mDialog.View.Width));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasConflictCompareTests.HeadsStandOverWideColumns;
const
  cLong = 300;
var
  mDialog: TAtlasConflictCompareDialog;
begin
  mDialog := DialogFor('<<<<<<< HEAD'#10 + StringOfChar(Char('a'), cLong) + #10'======='#10'b'#10'>>>>>>> topic'#10);
  try
    Assert.IsTrue(mDialog.View.Width > mDialog.ClientWidth, 'breiter als das Fenster');
    Assert.AreEqual(mDialog.View.ColumnWidth, Integer(mDialog.Heads[1].Left - mDialog.Heads[0].Left));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasConflictCompareTests.ButtonsChooseAVersion;
var
  mButton: TAtlasConflictButton;
begin
  Assert.IsTrue(TAtlasConflictCompareDialog.ButtonOf(TAtlasConflictCompareDialog.cTakeMine, mButton));
  Assert.AreEqual(Ord(TAtlasConflictButton.Mine), Ord(mButton));
  Assert.IsTrue(TAtlasConflictCompareDialog.ButtonOf(TAtlasConflictCompareDialog.cTakeTheirs, mButton));
  Assert.AreEqual(Ord(TAtlasConflictButton.Theirs), Ord(mButton));
  Assert.IsTrue(TAtlasConflictCompareDialog.ButtonOf(TAtlasConflictCompareDialog.cTakeBoth, mButton));
  Assert.AreEqual(Ord(TAtlasConflictButton.Both), Ord(mButton));
  Assert.IsFalse(TAtlasConflictCompareDialog.ButtonOf(mrCancel, mButton));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConflictCompareTests);

end.
