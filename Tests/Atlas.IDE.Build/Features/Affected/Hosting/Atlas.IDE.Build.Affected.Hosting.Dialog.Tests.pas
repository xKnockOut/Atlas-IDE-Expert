unit Atlas.IDE.Build.Affected.Hosting.Dialog.Tests;

// Dialog „Betroffene Projekte bauen“ (#565): entsteht mit kleinster Eingabe und bekommt Fenster für sich und alle
// Steuerelemente (TAtlasDialogSmoke), zeigt je Projekt eine Zeile mit dem Grund, alle vorgewählt, und liefert die
// gewählten Dateien in der Reihenfolge der Liste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasAffectedDialogTests = class
  public
    [Test]
    procedure BuildsWithWindowAndChecksAllProjects;
    [Test]
    procedure UncheckedProjectIsLeftOut;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Affected.Contract,
  Atlas.IDE.Build.Affected.Hosting.Dialog,
  Atlas.Tests.DialogSmoke;

function Sample: TArray<TAtlasAffectedProject>;
begin
  SetLength(Result, 2);
  Result[0].FileName := 'C:\G\Core.dproj';
  Result[0].Name := 'Core';
  Result[0].Reason := TAtlasAffectedReason.UnitsChanged;
  Result[0].Detail := 'Core.Utils';
  Result[1].FileName := 'C:\G\App.dproj';
  Result[1].Name := 'App';
  Result[1].Reason := TAtlasAffectedReason.DependsOn;
  Result[1].Detail := 'Core';
end;

{ TAtlasAffectedDialogTests }

procedure TAtlasAffectedDialogTests.BuildsWithWindowAndChecksAllProjects;
var
  mDialog: TAtlasAffectedDialog;
  mChosen: TArray<string>;
begin
  mDialog := TAtlasAffectedDialog.CreateSelection(nil, Sample);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    mDialog.Fill;
    Assert.AreEqual(2, Integer(mDialog.List.Items.Count));
    mChosen := mDialog.Chosen;
    Assert.AreEqual(2, Integer(Length(mChosen)));
    Assert.AreEqual('C:\G\Core.dproj', mChosen[0]);
    Assert.AreEqual('C:\G\App.dproj', mChosen[1]);
    mChosen := nil;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasAffectedDialogTests.UncheckedProjectIsLeftOut;
var
  mDialog: TAtlasAffectedDialog;
  mChosen: TArray<string>;
begin
  mDialog := TAtlasAffectedDialog.CreateSelection(nil, Sample);
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Fill;
    mDialog.List.Checked[0] := False;
    mChosen := mDialog.Chosen;
    Assert.AreEqual(1, Integer(Length(mChosen)));
    Assert.AreEqual('C:\G\App.dproj', mChosen[0]);
    mChosen := nil;
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAffectedDialogTests);

end.
