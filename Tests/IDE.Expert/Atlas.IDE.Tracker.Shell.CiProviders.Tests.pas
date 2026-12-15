unit Atlas.IDE.Tracker.Shell.CiProviders.Tests;

// Tests der Auswahl des CI-Anbieters nach dem Namen aus .atlas (#763, #1435):
// alle vier Anbieter, Groß-/Kleinschreibung egal, unbekannte und leere Namen
// geben keinen Anbieter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCiProvidersTests = class
  public
    [Test]
    procedure KnowsAllProviders;
    [Test]
    procedure UnknownNameGivesNil;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Shell.CiProviders;

{ TAtlasCiProvidersTests }

procedure TAtlasCiProvidersTests.KnowsAllProviders;
const
  cNames: array[0..3] of string = ('jenkins', 'github', 'gitlab', 'teamcity');
var
  mName: string;
  mProvider: IAtlasCiProvider;
begin
  for mName in cNames do
  begin
    mProvider := TAtlasCiProviders.ByName(mName);
    Assert.IsNotNull(mProvider, mName);
    Assert.AreEqual(mName, mProvider.Name);
  end;
  Assert.AreEqual('gitlab', TAtlasCiProviders.ByName('GitLab').Name);
end;

procedure TAtlasCiProvidersTests.UnknownNameGivesNil;
begin
  Assert.IsNull(TAtlasCiProviders.ByName('buildkite'));
  Assert.IsNull(TAtlasCiProviders.ByName(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCiProvidersTests);

end.
