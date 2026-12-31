/// <summary>Tests der Anbieter des Issue-Trackers (Atlas.IDE.Tracker.Shell.TrackerProviders).</summary>
unit Atlas.IDE.Tracker.Shell.TrackerProviders.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasTrackerProviders.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerProvidersTests = class
  public
    /// <summary>YouTrack und GitHub, in dieser Reihenfolge.</summary>
    [Test]
    procedure KnowsYouTrackAndGitHub;
    /// <summary>Jeder Aufruf der Fabrik gibt neue Anbieter, damit keiner den Zustand eines anderen Laufs
    /// hält.</summary>
    [Test]
    procedure EveryCallGivesNewProviders;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Shell.TrackerProviders,
  Atlas.IDE.Tracker.Issues.Contract.Access;

{ TAtlasTrackerProvidersTests }

procedure TAtlasTrackerProvidersTests.KnowsYouTrackAndGitHub;
var
  mFactory: TAtlasTrackerProvidersFactory;
  mProviders: TArray<IAtlasTrackerProvider>;
begin
  mFactory := TAtlasTrackerProviders.Factory();
  mProviders := mFactory();
  Assert.AreEqual(2, Integer(Length(mProviders)));
  Assert.AreEqual('youtrack', mProviders[0].Name);
  Assert.AreEqual('github', mProviders[1].Name);
end;

procedure TAtlasTrackerProvidersTests.EveryCallGivesNewProviders;
var
  mFactory: TAtlasTrackerProvidersFactory;
  mFirst, mSecond: TArray<IAtlasTrackerProvider>;
begin
  mFactory := TAtlasTrackerProviders.Factory();
  mFirst := mFactory();
  mSecond := mFactory();
  Assert.IsTrue(mFirst[0] <> mSecond[0], 'YouTrack');
  Assert.IsTrue(mFirst[1] <> mSecond[1], 'GitHub');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerProvidersTests);

end.
