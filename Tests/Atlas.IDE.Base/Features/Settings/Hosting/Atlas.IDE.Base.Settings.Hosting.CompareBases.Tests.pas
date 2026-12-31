unit Atlas.IDE.Base.Settings.Hosting.CompareBases.Tests;

// Vergleichsbasis der Änderungsmarken in den Einstellungen (#898): fester Eintrag, Branch aus der Datei, Rückweg.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasCompareBasesTests = class
  public
    [Test]
    [TestCase('leer', ',0')]
    [TestCase('Arbeitskopie', 'workingCopy,0')]
    [TestCase('Repository', 'UPSTREAM,1')]
    [TestCase('Abzweigpunkt', 'branchPoint,2')]
    [TestCase('Branch', 'branch:develop,3')]
    procedure ChoiceOfText(const ABase: string; AExpected: Integer);
    [Test]
    procedure FixedChoiceReplacesTheBranch;
    [Test]
    procedure BranchFromTheFileStays;
    [Test]
    procedure EveryFixedBaseIsKnown;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.Base.Settings.Hosting.CompareBases;

{ TAtlasCompareBasesTests }

procedure TAtlasCompareBasesTests.ChoiceOfText(const ABase: string; AExpected: Integer);
begin
  Assert.AreEqual(AExpected, TAtlasCompareBases.ChoiceOf(ABase));
end;

procedure TAtlasCompareBasesTests.FixedChoiceReplacesTheBranch;
begin
  Assert.AreEqual('upstream', TAtlasCompareBases.BaseOf(1, 'branch:develop'));
end;

procedure TAtlasCompareBasesTests.BranchFromTheFileStays;
begin
  Assert.AreEqual('branch:develop', TAtlasCompareBases.BaseOf(TAtlasCompareBases.ChoiceOf('branch:develop'),
    'branch:develop'));
  Assert.AreEqual('branchPoint', TAtlasCompareBases.BaseOf(-1, 'branchPoint'), 'ohne Auswahl bleibt der Wert');
end;

procedure TAtlasCompareBasesTests.EveryFixedBaseIsKnown;
var
  mBase: string;
begin
  // Unbekannte Texte liest FromText als Arbeitskopie: Jeder feste Wert muss denselben Text ergeben.
  for mBase in TAtlasCompareBases.Fixed do
  begin
    Assert.AreEqual(mBase, TAtlasVcsBase.FromText(mBase).ToText);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompareBasesTests);

end.
