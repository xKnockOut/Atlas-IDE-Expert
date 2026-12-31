unit Atlas.IDE.VersionControl.Repository.Internals.Plan.Tests;

// Tests für die Entscheidungen der Versionsverwaltung in der IDE (#571): Zeitlimit und Zustand ohne Prozess.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsPlanTests = class
  public
    /// <summary>Das größere der beiden Zeitlimits.</summary>
    [Test]
    procedure AtLeastTakesLarger;
    /// <summary>Aus, keine Arbeitskopie, Programm fehlt, bereit.</summary>
    [Test]
    procedure LocalOutcomeInOrder;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Repository.Internals.Plan;

{ TAtlasVcsPlanTests }

procedure TAtlasVcsPlanTests.AtLeastTakesLarger;
begin
  Assert.AreEqual(Int64(30000), Int64(TAtlasVcsPlan.AtLeast(10000, 30000)));
  Assert.AreEqual(Int64(60000), Int64(TAtlasVcsPlan.AtLeast(60000, 30000)));
end;

procedure TAtlasVcsPlanTests.LocalOutcomeInOrder;
begin
  Assert.AreEqual(Ord(TAtlasVcsOutcome.Disabled), Ord(TAtlasVcsPlan.LocalOutcome(TAtlasVcsProvider.Off,
    TAtlasVcsKind.Git, TAtlasVcsKind.Git)), 'aus');
  Assert.AreEqual(Ord(TAtlasVcsOutcome.NoWorkingCopy), Ord(TAtlasVcsPlan.LocalOutcome(TAtlasVcsProvider.Auto,
    TAtlasVcsKind.None, TAtlasVcsKind.Git)));
  Assert.AreEqual(Ord(TAtlasVcsOutcome.ToolMissing), Ord(TAtlasVcsPlan.LocalOutcome(TAtlasVcsProvider.Git,
    TAtlasVcsKind.Git, TAtlasVcsKind.None)));
  Assert.AreEqual(Ord(TAtlasVcsOutcome.Ok), Ord(TAtlasVcsPlan.LocalOutcome(TAtlasVcsProvider.Svn,
    TAtlasVcsKind.Svn, TAtlasVcsKind.Svn)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsPlanTests);

end.
