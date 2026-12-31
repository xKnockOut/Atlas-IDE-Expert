unit Atlas.IDE.VersionControl.LineChanges.Hosting.BaseDialog.Tests;

// Dialog „Vergleichsbasis der Änderungsmarken“ (#898): Vorauswahl, Branch nur bei „Anderer Branch“, „Übernehmen“ erst
// mit einer Basis, nachgeladene Branches lassen die Eingabe stehen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseDialog;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineBaseDialogTests = class
  private
    FDialog: TAtlasLineBaseDialog;
    procedure Open(const ABase: string);
    procedure Select(AIndex: Integer);
    function ChosenText: string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure StartsWithTheCurrentBase;
    [Test]
    procedure BranchOnlyForOtherBranch;
    [Test]
    procedure LoadedBranchesKeepTheInput;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseView;

const
  cBranchIndex = 3;

{ TAtlasLineBaseDialogTests }

procedure TAtlasLineBaseDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
end;

procedure TAtlasLineBaseDialogTests.Open(const ABase: string);
var
  mQuestion: TAtlasLineBaseQuestion;
begin
  mQuestion.Current := TAtlasVcsBase.FromText(ABase);
  mQuestion.Kind := TAtlasVcsKind.Git;
  mQuestion.MainBranch := 'main';
  FDialog := TAtlasLineBaseDialog.CreateFor(nil, mQuestion);
end;

procedure TAtlasLineBaseDialogTests.Select(AIndex: Integer);
begin
  // Auswahl von Hand löst OnChange aus, das Setzen im Code nicht.
  FDialog.Kinds.Choice := AIndex;
  FDialog.Kinds.OnChange(FDialog.Kinds);
end;

function TAtlasLineBaseDialogTests.ChosenText: string;
var
  mBase: TAtlasVcsBase;
begin
  Result := '';
  if FDialog.Chosen(mBase) then
  begin
    Result := mBase.ToText;
  end;
end;

procedure TAtlasLineBaseDialogTests.StartsWithTheCurrentBase;
begin
  Open('branch:develop');
  Assert.AreEqual(cBranchIndex, FDialog.Kinds.Choice);
  Assert.AreEqual('develop', FDialog.Branches.Text);
  Assert.IsTrue(FDialog.ApplyButton.Enabled);
  Assert.AreEqual('branch:develop', ChosenText);
end;

procedure TAtlasLineBaseDialogTests.BranchOnlyForOtherBranch;
begin
  Open('workingCopy');
  Assert.IsFalse(FDialog.Branches.Enabled);
  Select(cBranchIndex);
  Assert.IsTrue(FDialog.Branches.Enabled);
  Assert.IsFalse(FDialog.ApplyButton.Enabled, 'der Branch fehlt noch');
  Select(1);
  Assert.IsFalse(FDialog.Branches.Enabled);
  Assert.AreEqual('upstream', ChosenText);
end;

procedure TAtlasLineBaseDialogTests.LoadedBranchesKeepTheInput;
begin
  Open('branch:feature/a');
  FDialog.SetBranches(['develop', 'main']);
  Assert.AreEqual('feature/a', FDialog.Branches.Text);
  Assert.AreEqual('branch:feature/a', ChosenText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineBaseDialogTests);

end.
