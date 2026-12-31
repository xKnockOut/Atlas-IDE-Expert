unit Atlas.IDE.Build.ExeSize.Hosting.Dialog.Tests;

// Dialog „Größe der exe“ (#559): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), auch ohne Map-Datei; die Hinweise der Zeilen haben Texte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasExeSizeDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsRows;
    [Test]
    procedure BuildsWithoutMapFile;
    [Test]
    procedure EmptyReportBuildsToo;
    [Test]
    procedure MarksSmallAndInitializationUnits;
    [Test]
    procedure SortsByUnitFirstAndCopiesShownOrder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.ExeSize.Contract,
  Atlas.IDE.Build.ExeSize.Providers.View,
  Atlas.IDE.Build.ExeSize.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

function Sample: TAtlasExeSizeReport;
var
  mUnit: TAtlasExeSizeUnit;
begin
  Result := Default(TAtlasExeSizeReport);
  Result.Project := 'C:\p\App.dproj';
  Result.Config := 'Release';
  Result.Platform := 'Win32';
  Result.State := 'ok';
  Result.Total := 2000000;
  mUnit := Default(TAtlasExeSizeUnit);
  mUnit.Name := 'MainForm';
  mUnit.Origin := 'project';
  mUnit.Total := 2000000;
  Result.Units := [mUnit];
  Result.Groups := [Default(TAtlasExeSizeGroup)];
  Result.Groups[0].Origin := 'project';
  Result.Groups[0].Units := 1;
  Result.Groups[0].Total := 2000000;
end;

{ TAtlasExeSizeDialogTests }

procedure TAtlasExeSizeDialogTests.BuildsWithWindowAndShowsRows;
var
  mDialog: TAtlasExeSizeDialog;
  mChanges: TArray<TAtlasExeSizeChange>;
begin
  mChanges := TArray<TAtlasExeSizeChange>.Create(Default(TAtlasExeSizeChange));
  mChanges[0].Name := 'MainForm';
  mChanges[0].Before := 1000000;
  mChanges[0].Now := 2000000;
  mDialog := TAtlasExeSizeDialog.CreateDialog(nil, Sample, mChanges, TAtlasExeSizeReader.Create, 'MainForm');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
    mChanges := nil;
  end;
end;

procedure TAtlasExeSizeDialogTests.BuildsWithoutMapFile;
var
  mDialog: TAtlasExeSizeDialog;
  mReport: TAtlasExeSizeReport;
begin
  mReport := Sample;
  mReport.State := 'noMap';
  mReport.Units := nil;
  mDialog := TAtlasExeSizeDialog.CreateDialog(nil, mReport, nil, TAtlasExeSizeReader.Create, '');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasExeSizeDialogTests.EmptyReportBuildsToo;
var
  mDialog: TAtlasExeSizeDialog;
begin
  mDialog := TAtlasExeSizeDialog.CreateDialog(nil, Default(TAtlasExeSizeReport), nil, TAtlasExeSizeReader.Create, '');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasExeSizeDialogTests.MarksSmallAndInitializationUnits;
var
  mUnit: TAtlasExeSizeUnit;
begin
  mUnit := Default(TAtlasExeSizeUnit);
  Assert.AreEqual('', TAtlasExeSizeDialog.MarkText(mUnit));
  mUnit.Small := True;
  Assert.AreNotEqual('', TAtlasExeSizeDialog.MarkText(mUnit));
  mUnit.InitOnly := True;
  Assert.AreNotEqual(TAtlasExeSizeDialog.MarkText(Default(TAtlasExeSizeUnit)), TAtlasExeSizeDialog.MarkText(mUnit));
end;

procedure TAtlasExeSizeDialogTests.SortsByUnitFirstAndCopiesShownOrder;
var
  mReport: TAtlasExeSizeReport;
  mDialog: TAtlasExeSizeDialog;
begin
  mReport := Sample;
  SetLength(mReport.Units, 2);
  mReport.Units[1] := Default(TAtlasExeSizeUnit);
  mReport.Units[1].Name := 'Alpha';
  mReport.Units[1].Origin := 'library';
  mReport.Units[1].Total := 4000000;
  mDialog := TAtlasExeSizeDialog.CreateDialog(nil, mReport, nil, TAtlasExeSizeReader.Create, '');
  try
    Assert.AreEqual('Alpha', mDialog.List.Items[0].Caption, 'beim Öffnen Unit aufsteigend');
    Assert.AreEqual(0, mDialog.List.SortColumn);
    Assert.IsTrue(mDialog.CopyText.StartsWith('Alpha' + #9), mDialog.CopyText);
    mDialog.SortBy(1, False);
    Assert.AreEqual('MainForm', mDialog.List.Items[0].Caption, 'Größe nach Bytes');
    Assert.IsTrue(mDialog.CopyText.StartsWith('MainForm' + #9), mDialog.CopyText);
    Assert.AreEqual(1, mDialog.List.SortColumn);
  finally
    mDialog.Free;
    mReport := Default(TAtlasExeSizeReport);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasExeSizeDialogTests);

end.
