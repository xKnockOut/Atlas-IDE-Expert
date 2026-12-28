unit Atlas.IDE.Base.Platform.Diagnostics.PackageLoadsDialog.Tests;

// Fenster „Ladezeit der Packages“ (#516): entsteht mit und ohne Werte und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke); eine Zeile je Package, Hinweise und Text für die Zwischenablage.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPackageLoadsDialogTests = class
  public
    [Test]
    procedure ShowsOneRowPerPackageSlowestFirst;
    [Test]
    procedure BuildsWithoutValues;
    [Test]
    procedure SaysWhenMeasuringIsOff;
    [Test]
    procedure NotesNameOutlierAndEstimate;
    [Test]
    procedure MissingTypicalIsEmpty;
    [Test]
    procedure ReportTextListsEveryPackage;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Atlas.Plugin.Diagnostics.PackageLoads,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.IDE.Base.Platform.Diagnostics.PackageLoadsDialog,
  Atlas.Tests.DialogSmoke;

function Sample: TAtlasPackageLoadResult;
var
  mRow: TAtlasPackageLoad;
begin
  Result := Default(TAtlasPackageLoadResult);
  mRow := Default(TAtlasPackageLoad);
  mRow.Name := 'test.bpl';
  mRow.Ms := 520;
  mRow.Typical := 20;
  mRow.Outlier := True;
  Result.Rows := Result.Rows + [mRow];
  mRow := Default(TAtlasPackageLoad);
  mRow.Name := 'rtl.bpl';
  mRow.Ms := 90;
  mRow.Typical := -1;
  mRow.Estimated := True;
  Result.Rows := Result.Rows + [mRow];
  Result.TotalMs := 610;
  Result.Starts := 3;
  Result.Measured := True;
end;

{ TAtlasPackageLoadsDialogTests }

procedure TAtlasPackageLoadsDialogTests.ShowsOneRowPerPackageSlowestFirst;
var
  mDialog: TAtlasPackageLoadsDialog;
begin
  mDialog := TAtlasPackageLoadsDialog.CreateDialog(nil, Sample, True);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(2, Integer(mDialog.List.Items.Count));
    Assert.AreEqual('test.bpl', mDialog.List.Items[0].Caption);
    Assert.AreEqual('520', mDialog.List.Items[0].SubItems[0]);
    Assert.AreEqual('', mDialog.List.Items[1].SubItems[1]);
    Assert.AreEqual(4, Integer(mDialog.List.Columns.Count));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPackageLoadsDialogTests.BuildsWithoutValues;
var
  mDialog: TAtlasPackageLoadsDialog;
begin
  mDialog := TAtlasPackageLoadsDialog.CreateDialog(nil, Default(TAtlasPackageLoadResult), True);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual(0, Integer(mDialog.List.Items.Count));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPackageLoadsDialogTests.SaysWhenMeasuringIsOff;
var
  mDialog: TAtlasPackageLoadsDialog;
begin
  mDialog := TAtlasPackageLoadsDialog.CreateDialog(nil, Default(TAtlasPackageLoadResult), False);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsOff), mDialog.Summary.Caption);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPackageLoadsDialogTests.NotesNameOutlierAndEstimate;
var
  mRow: TAtlasPackageLoad;
begin
  mRow := Default(TAtlasPackageLoad);
  Assert.AreEqual('', TAtlasPackageLoadsDialog.NoteOf(mRow));
  mRow.Estimated := True;
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsEstimated),
    TAtlasPackageLoadsDialog.NoteOf(mRow));
  mRow.Outlier := True;
  Assert.AreEqual(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.PackageLoadsOutlier),
    TAtlasPackageLoadsDialog.NoteOf(mRow));
end;

procedure TAtlasPackageLoadsDialogTests.MissingTypicalIsEmpty;
begin
  Assert.AreEqual('', TAtlasPackageLoadsDialog.MsText(-1));
  Assert.AreEqual('0', TAtlasPackageLoadsDialog.MsText(0));
end;

procedure TAtlasPackageLoadsDialogTests.ReportTextListsEveryPackage;
var
  mText: string;
begin
  mText := TAtlasPackageLoadsDialog.ReportText(Sample);
  Assert.IsTrue(mText.Contains('test.bpl' + #9 + '520' + #9 + '20' + #9));
  Assert.IsTrue(mText.Contains('rtl.bpl' + #9 + '90' + #9 + #9));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageLoadsDialogTests);

end.
