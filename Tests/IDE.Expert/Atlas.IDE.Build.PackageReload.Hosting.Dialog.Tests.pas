unit Atlas.IDE.Build.PackageReload.Hosting.Dialog.Tests;

// Dialog „Package austauschen“ (#534): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasPackageReloadDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndNote;
    [Test]
    procedure BuildsWithoutForms;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.PackageReload.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

{ TAtlasPackageReloadDialogTests }

procedure TAtlasPackageReloadDialogTests.BuildsWithWindowAndNote;
var
  mDialog: TAtlasPackageReloadDialog;
begin
  mDialog := TAtlasPackageReloadDialog.CreateDialog(nil, 'Tools.bpl', TArray<string>.Create('A.dfm', 'B.dfm'));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.IsNotNull(mDialog.Note);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasPackageReloadDialogTests.BuildsWithoutForms;
var
  mDialog: TAtlasPackageReloadDialog;
begin
  mDialog := TAtlasPackageReloadDialog.CreateDialog(nil, 'Tools.bpl', nil);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageReloadDialogTests);

end.
