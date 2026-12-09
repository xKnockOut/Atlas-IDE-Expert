unit Atlas.IDE.Build.RuntimeFiles.Hosting.Dialog.Tests;

// Dialog „Laufzeitdateien“ (#573): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke); die Orte der Dateien haben Texte.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuntimeFilesDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndShowsRows;
    [Test]
    procedure EmptyReportBuildsToo;
    [Test]
    procedure EveryLocationHasAText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.RuntimeFiles.Contract,
  Atlas.IDE.Build.RuntimeFiles.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

function Sample: TAtlasRuntimeReport;
var
  mFile: TAtlasRuntimeFile;
begin
  Result := Default(TAtlasRuntimeReport);
  Result.Project := 'C:\p\App.dproj';
  Result.Config := 'Release';
  Result.Platform := 'Win32';
  Result.ExeFolder := 'C:\p\bin';
  mFile := Default(TAtlasRuntimeFile);
  mFile.Name := 'vcl290.bpl';
  mFile.Kind := 'package';
  mFile.Reason := 'Laufzeit-Package';
  mFile.FilePath := 'C:\Delphi\bin\vcl290.bpl';
  mFile.Location := TAtlasRuntimeLocation.Installation;
  mFile.CanCopy := True;
  Result.Files := [mFile];
end;

{ TAtlasRuntimeFilesDialogTests }

procedure TAtlasRuntimeFilesDialogTests.BuildsWithWindowAndShowsRows;
var
  mDialog: TAtlasRuntimeFilesDialog;
begin
  mDialog := TAtlasRuntimeFilesDialog.CreateDialog(nil, Sample, 'vcl290.bpl');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasRuntimeFilesDialogTests.EmptyReportBuildsToo;
var
  mDialog: TAtlasRuntimeFilesDialog;
begin
  mDialog := TAtlasRuntimeFilesDialog.CreateDialog(nil, Default(TAtlasRuntimeReport), '');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasRuntimeFilesDialogTests.EveryLocationHasAText;
var
  mLocation: TAtlasRuntimeLocation;
begin
  for mLocation := Low(TAtlasRuntimeLocation) to High(TAtlasRuntimeLocation) do
  begin
    Assert.AreNotEqual('', TAtlasRuntimeFilesDialog.LocationText(mLocation));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuntimeFilesDialogTests);

end.
