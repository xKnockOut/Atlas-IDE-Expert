unit Atlas.IDE.Analysis.DialogSmoke.Tests;

// Rauchtest der Dialoge von Atlas.IDE.Analysis: Jeder Dialog entsteht mit kleinster Eingabe, bekommt Fenster für
// sich und alle Steuerelemente, durchläuft DoShow wie beim Zeigen und wird freigegeben (TAtlasDialogSmoke).
// Dialoge mit eigenen Tests stehen dort; Tools/Check-DialogTests.ps1 prüft, dass jeder Dialog gebaut wird.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TAtlasAnalysisDialogSmokeTests = class
  public
    [Test]
    procedure RoleUnit;
    [Test]
    procedure UnitSplit;
  end;

implementation

uses
  Atlas.IDE.Analysis.RoleUnit.Contract,
  Atlas.IDE.Analysis.RoleUnit.Providers.Rules,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Dialog,
  Atlas.IDE.Analysis.UnitSplit.Contract,
  Atlas.IDE.Analysis.UnitSplit.Providers.Protocol,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Dialog,
  Atlas.IDE.Analysis.UnitSplit.Internals.Model.Tests,
  Atlas.Tests.DialogSmoke;

{ TAtlasAnalysisDialogSmokeTests }

procedure TAtlasAnalysisDialogSmokeTests.RoleUnit;
var
  mInput: TAtlasRoleUnitInput;
  mDialog: TAtlasRoleUnitDialog;
  mRules: IAtlasRoleUnitRules;
begin
  mInput := Default(TAtlasRoleUnitInput);
  mInput.Prefix := 'Atlas';
  mInput.Feature := 'Demo';
  mInput.Role := TAtlasArchitectureRole.Adapters;
  mInput.Thing := 'Datei';
  mRules := TAtlasRoleUnitRules.Create;
  mDialog := TAtlasRoleUnitDialog.CreateDialog(nil, mRules, TArray<string>.Create('Atlas'));
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    mDialog.Input := mInput;
    Assert.AreEqual('Demo', mDialog.Input.Feature);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasAnalysisDialogSmokeTests.UnitSplit;
var
  mProtocol: IAtlasUnitSplitProtocol;
  mModel: TAtlasUnitSplitModel;
  mDialog: TAtlasUnitSplitDialog;
  mGroup: Integer;
begin
  mProtocol := TAtlasUnitSplitProtocol.Create;
  Assert.IsTrue(mProtocol.Parse(SampleUnitSplitAnswer, mModel));
  mDialog := TAtlasUnitSplitDialog.CreateDialog(nil, mProtocol, mModel);
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    // Ohne OnRecalculate wartet der Dialog auf keine Antwort.
    mDialog.MoveMember('TStore', 1);
    Assert.IsFalse(mDialog.Pending);
    Assert.AreEqual(1, mDialog.Model.GroupOf('TStore'));
    mDialog.ShowModel(mModel);
    Assert.AreEqual(0, mDialog.Model.GroupOf('TStore'));
    // Zyklus, viel genutzte Deklaration, private Mitglieder, Deklaration ins interface.
    mModel.Groups[1].OnCycle := True;
    Assert.AreEqual(4, Integer(Length(TAtlasUnitSplitDialog.WarningLines(mModel))));
    mDialog.ShowModel(mModel);
    Assert.AreNotEqual('', TAtlasUnitSplitDialog.ProblemText(mModel, mProtocol.Problem(mModel, mGroup), mGroup));
    mDialog.ShowError('Fehler');
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAnalysisDialogSmokeTests);

end.
