unit Atlas.IDE.Tracker.Issues.Internals.MergeRisksLink.Tests;

// Meldung nach „Beenden“ an die Prüfung der Merge-Risiken (#3637): mit Versionsverwaltung kommt das Projekt an, ohne
// sie geschieht nichts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerMergeRisksLinkTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EndedIssueReachesVersionControl;
    [Test]
    procedure WithoutVersionControlNothingHappens;
  end;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.MergeRisks,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Tracker.Issues.Internals.MergeRisksLink,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Merkt sich die gemeldeten Projekte.</summary>
  TFakeMergeRisks = class(TInterfacedObject, IAtlasMergeRisks)
  public
    FProjects: string;
    procedure IssueEnded(const AProject: string);
  end;

procedure TFakeMergeRisks.IssueEnded(const AProject: string);
begin
  FProjects := FProjects + AProject + ';';
end;

/// <summary>Setzt ARegistry als Registry des Trackers ein.</summary>
procedure UseRegistry(const ARegistry: IAtlasModuleRegistry);
var
  mWindows: TAtlasTrackerWindows;
  mRegistry: IAtlasModuleRegistry;
begin
  mRegistry := ARegistry;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Services.Registry :=
    function: IAtlasModuleRegistry
    begin
      Result := mRegistry;
    end;
  TTrackerTestEnvironment.Use(mWindows);
end;

{ TAtlasTrackerMergeRisksLinkTests }

procedure TAtlasTrackerMergeRisksLinkTests.TearDown;
begin
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
end;

procedure TAtlasTrackerMergeRisksLinkTests.EndedIssueReachesVersionControl;
var
  mRegistry: IAtlasModuleRegistry;
  mFake: TFakeMergeRisks;
  mRef: IAtlasMergeRisks;
  mProvision: IAtlasRegistration;
begin
  mRegistry := TAtlasModuleRegistry.Create;
  mFake := TFakeMergeRisks.Create;
  mRef := mFake;
  mProvision := mRegistry.Provide(IAtlasMergeRisks, mRef);
  UseRegistry(mRegistry);
  TAtlasTrackerMergeRisksLink.IssueEnded(TTrackerTestEnvironment.Views, 'Kasse.dproj');
  Assert.AreEqual('Kasse.dproj;', mFake.FProjects);
  mProvision.Revoke;
  TAtlasTrackerMergeRisksLink.IssueEnded(TTrackerTestEnvironment.Views, 'Lager.dproj');
  Assert.AreEqual('Kasse.dproj;', mFake.FProjects, 'Modul abgemeldet');
end;

procedure TAtlasTrackerMergeRisksLinkTests.WithoutVersionControlNothingHappens;
begin
  Assert.WillNotRaise(
    procedure
    begin
      TAtlasTrackerMergeRisksLink.IssueEnded(TTrackerTestEnvironment.Views, 'Kasse.dproj');
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerMergeRisksLinkTests);

end.
