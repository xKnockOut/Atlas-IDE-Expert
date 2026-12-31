/// <summary>Tests für die Entscheidungen der Arbeitssitzung, wie die Shell sie über IAtlasBranchSessionPlan fragt
/// (#513).</summary>
unit Atlas.IDE.VersionControl.Sessions.Providers.Plan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Sessions.Contract.Flow;

type
  /// <summary>TAtlasBranchSessionPlanProvider über IAtlasBranchSessionPlan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionPlanProviderTests = class
  private
    FPlan: IAtlasBranchSessionPlan;
  public
    /// <summary>Neue Entscheidungen je Test.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Gibt sie frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Einstellung wird gelesen; Unbekanntes heißt ask.</summary>
    [Test]
    procedure ReadsTheSetting;
    /// <summary>Der Text zu einer Stufe ist der Wert der Einstellung, aus dem sie gelesen wird.</summary>
    [Test]
    procedure WritesTheSetting;
    /// <summary>Geschlossen wird, was nicht in der Sitzung steht.</summary>
    [Test]
    procedure ObsoleteNamesFilesOutsideTheSession;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Providers.Plan;

{ TAtlasBranchSessionPlanProviderTests }

procedure TAtlasBranchSessionPlanProviderTests.SetUp;
begin
  FPlan := TAtlasBranchSessionPlanProvider.Create;
end;

procedure TAtlasBranchSessionPlanProviderTests.TearDown;
begin
  FPlan := nil;
end;

procedure TAtlasBranchSessionPlanProviderTests.ReadsTheSetting;
begin
  Assert.IsTrue(FPlan.ModeOf('off') = TAtlasBranchSessionMode.Off, 'off');
  Assert.IsTrue(FPlan.ModeOf('auto') = TAtlasBranchSessionMode.Auto, 'auto');
  Assert.IsTrue(FPlan.ModeOf('immer') = TAtlasBranchSessionMode.Ask, 'unbekannt');
end;

procedure TAtlasBranchSessionPlanProviderTests.WritesTheSetting;
begin
  Assert.AreEqual('off', FPlan.TextOf(TAtlasBranchSessionMode.Off));
  Assert.AreEqual('ask', FPlan.TextOf(TAtlasBranchSessionMode.Ask));
  Assert.AreEqual('auto', FPlan.TextOf(TAtlasBranchSessionMode.Auto));
end;

procedure TAtlasBranchSessionPlanProviderTests.ObsoleteNamesFilesOutsideTheSession;
var
  mOpen: TArray<TAtlasBranchOpenFile>;
  mSession: TAtlasBranchSession;
  mObsolete: TArray<string>;
begin
  SetLength(mOpen, 2);
  mOpen[0].FileName := 'A.pas';
  mOpen[1].FileName := 'B.pas';
  mSession := Default(TAtlasBranchSession);
  SetLength(mSession.Files, 1);
  mSession.Files[0].FileName := 'A.pas';
  mObsolete := FPlan.Obsolete(mOpen, mSession);
  Assert.AreEqual(1, Integer(Length(mObsolete)));
  Assert.AreEqual('B.pas', mObsolete[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionPlanProviderTests);

end.
