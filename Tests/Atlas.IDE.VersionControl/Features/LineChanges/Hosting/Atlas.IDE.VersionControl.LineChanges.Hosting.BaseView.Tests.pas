unit Atlas.IDE.VersionControl.LineChanges.Hosting.BaseView.Tests;

// Dialog „Vergleichsbasis der Änderungsmarken“ ohne VCL (#898): Einträge je System, Vorauswahl und gewählte Basis.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseView;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineBaseViewTests = class
  private
    FLanguage: TAtlasLanguage;
    function Question(const ABase: string): TAtlasLineBaseQuestion;
    function ChosenText(const ACurrent: string; AIndex: Integer; const ABranch: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CaptionsNameTheStandsOfGit;
    [Test]
    [TestCase('Arbeitskopie', 'workingCopy,0')]
    [TestCase('Repository', 'upstream,1')]
    [TestCase('Abzweigpunkt', 'branchPoint,2')]
    [TestCase('Branch', 'branch:develop,3')]
    [TestCase('Revision', 'revision:4711,4')]
    procedure CurrentBaseIsPreselected(const ABase: string; AExpected: Integer);
    [Test]
    procedure FixedBaseNeedsNoBranch;
    [Test]
    procedure BranchNeedsAName;
    [Test]
    procedure RevisionStaysWhenKept;
    [Test]
    procedure NothingChosenIsNoBase;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison;

const
  cBranchIndex = 3;
  cNone = 'keine';

{ TAtlasLineBaseViewTests }

procedure TAtlasLineBaseViewTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasLineBaseViewTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasLineBaseViewTests.Question(const ABase: string): TAtlasLineBaseQuestion;
begin
  Result.Current := TAtlasVcsBase.FromText(ABase);
  Result.Kind := TAtlasVcsKind.Git;
  Result.MainBranch := 'main';
end;

function TAtlasLineBaseViewTests.ChosenText(const ACurrent: string; AIndex: Integer; const ABranch: string): string;
var
  mBase: TAtlasVcsBase;
begin
  Result := cNone;
  if TAtlasLineBaseView.Chosen(Question(ACurrent), AIndex, ABranch, mBase) then
  begin
    Result := mBase.ToText;
  end;
end;

procedure TAtlasLineBaseViewTests.CaptionsNameTheStandsOfGit;
begin
  Assert.AreEqual('Letzter Stand der Arbeitskopie (HEAD)|Neuester Stand im Repository (@{upstream})|' +
    'Abzweigpunkt von „main“|Anderer Branch', string.Join('|', TAtlasLineBaseView.Captions(Question('workingCopy'))));
end;

procedure TAtlasLineBaseViewTests.CurrentBaseIsPreselected(const ABase: string; AExpected: Integer);
begin
  Assert.AreEqual(AExpected, TAtlasLineBaseView.Choice(Question(ABase)));
end;

procedure TAtlasLineBaseViewTests.FixedBaseNeedsNoBranch;
begin
  Assert.AreEqual('branchPoint', ChosenText('workingCopy', 2, ''));
  Assert.AreEqual('upstream', ChosenText('branch:develop', 1, 'develop'), 'der Branch gehört nicht dazu');
  Assert.IsFalse(TAtlasLineBaseView.NeedsBranch(Question('workingCopy'), 1));
end;

procedure TAtlasLineBaseViewTests.BranchNeedsAName;
begin
  Assert.IsTrue(TAtlasLineBaseView.NeedsBranch(Question('workingCopy'), cBranchIndex));
  Assert.AreEqual(cNone, ChosenText('workingCopy', cBranchIndex, '  '));
  Assert.AreEqual('branch:develop', ChosenText('workingCopy', cBranchIndex, ' develop '));
end;

procedure TAtlasLineBaseViewTests.RevisionStaysWhenKept;
begin
  Assert.AreEqual('revision:4711', ChosenText('revision:4711', 4, ''));
  Assert.AreEqual(cNone, ChosenText('workingCopy', 4, ''), 'ohne gewählte Revision gibt es den Eintrag nicht');
end;

procedure TAtlasLineBaseViewTests.NothingChosenIsNoBase;
begin
  Assert.AreEqual(cNone, ChosenText('workingCopy', -1, 'develop'));
  Assert.IsFalse(TAtlasLineBaseView.NeedsBranch(Question('workingCopy'), -1));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineBaseViewTests);

end.
