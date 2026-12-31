unit Atlas.IDE.VersionControl.Branching.Internals.Plan.Tests;

// Tests für die Entscheidungen von „Branch anlegen“ (#1288): Ort der Suche und Abschluss des Laufs.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsBranchingPlanTests = class
  public
    /// <summary>Ort aus dem Dialog unter „^/“, sonst die Vorgabe.</summary>
    [Test]
    procedure SearchLocationPrefersDialog;
    /// <summary>Reihenfolge: vorhanden, Ordner belegt, angelegt, Rückfrage, gescheitert.</summary>
    [Test]
    procedure BranchFinishInOrder;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Branching.Contract,
  Atlas.IDE.VersionControl.Branching.Internals.Plan;

{ TAtlasVcsBranchingPlanTests }

procedure TAtlasVcsBranchingPlanTests.SearchLocationPrefersDialog;
begin
  Assert.AreEqual('^/branches', TAtlasVcsBranchingPlan.SearchLocation('branches', '^/feature'));
  Assert.AreEqual('^/feature', TAtlasVcsBranchingPlan.SearchLocation('', '^/feature'));
end;

procedure TAtlasVcsBranchingPlanTests.BranchFinishInOrder;
begin
  Assert.AreEqual(Ord(TAtlasVcsBranchFinish.Exists),
    Ord(TAtlasVcsBranchingPlan.BranchFinish(True, True, True, True, True)));
  Assert.AreEqual(Ord(TAtlasVcsBranchFinish.FolderTaken),
    Ord(TAtlasVcsBranchingPlan.BranchFinish(False, True, True, True, True)));
  Assert.AreEqual(Ord(TAtlasVcsBranchFinish.Created),
    Ord(TAtlasVcsBranchingPlan.BranchFinish(False, False, True, True, True)));
  Assert.AreEqual(Ord(TAtlasVcsBranchFinish.OfferLocal),
    Ord(TAtlasVcsBranchingPlan.BranchFinish(False, False, False, True, True)));
  Assert.AreEqual(Ord(TAtlasVcsBranchFinish.Failed),
    Ord(TAtlasVcsBranchingPlan.BranchFinish(False, False, False, False, True)), 'zweiter Lauf fragt nicht');
  Assert.AreEqual(Ord(TAtlasVcsBranchFinish.Failed),
    Ord(TAtlasVcsBranchingPlan.BranchFinish(False, False, False, True, False)), 'anderer Fehler');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsBranchingPlanTests);

end.
