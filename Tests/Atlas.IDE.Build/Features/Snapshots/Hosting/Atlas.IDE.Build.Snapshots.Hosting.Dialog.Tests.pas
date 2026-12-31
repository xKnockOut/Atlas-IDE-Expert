unit Atlas.IDE.Build.Snapshots.Hosting.Dialog.Tests;

// Dialog „Was hat den Build kaputt gemacht?“ (#555): entsteht mit kleinster Eingabe und bekommt Fenster für sich und
// alle Steuerelemente (TAtlasDialogSmoke), zeigt je Datei eine Zeile in der Reihenfolge der Eingabe, wählt die erste
// vor und liefert die gewählte Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasSnapshotsDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndSelectsTheFirstFile;
    [Test]
    procedure ChosenFollowsTheSelection;
    [Test]
    procedure LineNamesFileKindAndFolder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Snapshots.Hosting.Dialog,
  Atlas.IDE.Build.Snapshots.Contract,
  Atlas.Tests.DialogSmoke;

function Sample: TArray<TAtlasSnapshotChange>;
begin
  SetLength(Result, 2);
  Result[0].Kind := TAtlasSnapshotKind.Changed;
  Result[0].FileName := 'C:\P\Main.pas';
  Result[0].HasError := True;
  Result[1].Kind := TAtlasSnapshotKind.Added;
  Result[1].FileName := 'C:\P\New.pas';
  Result[1].HasError := False;
end;

{ TAtlasSnapshotsDialogTests }

procedure TAtlasSnapshotsDialogTests.BuildsWithWindowAndSelectsTheFirstFile;
var
  mDialog: TAtlasSnapshotsDialog;
begin
  mDialog := TAtlasSnapshotsDialog.CreateSelection(nil, Sample, '2026-12-10');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    mDialog.Fill;
    Assert.AreEqual(2, Integer(mDialog.List.Items.Count));
    Assert.AreEqual('C:\P\Main.pas', mDialog.Chosen);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasSnapshotsDialogTests.ChosenFollowsTheSelection;
var
  mDialog: TAtlasSnapshotsDialog;
begin
  mDialog := TAtlasSnapshotsDialog.CreateSelection(nil, Sample, '');
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Fill;
    mDialog.List.ItemIndex := 1;
    Assert.AreEqual('C:\P\New.pas', mDialog.Chosen);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasSnapshotsDialogTests.LineNamesFileKindAndFolder;
var
  mLine: string;
begin
  mLine := TAtlasSnapshotsDialog.LineOf(Sample[0]);
  Assert.IsTrue(mLine.StartsWith('Main.pas'));
  Assert.IsTrue(mLine.Contains('C:\P'));
  Assert.IsTrue(mLine.Contains('Fehler'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSnapshotsDialogTests);

end.
