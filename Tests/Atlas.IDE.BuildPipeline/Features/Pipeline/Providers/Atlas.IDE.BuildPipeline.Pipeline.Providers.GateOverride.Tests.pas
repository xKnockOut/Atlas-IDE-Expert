unit Atlas.IDE.BuildPipeline.Pipeline.Providers.GateOverride.Tests;

// Erlaubnis zum einmaligen Übersteuern eines blockierten Builds (#2639) ohne IDE: Geltung, Frist und Vermerk.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasGateOverrideGrantsTests = class
  public
    /// <summary>Eine Erlaubnis gilt für das eine Projekt (Groß- und Kleinschreibung egal), bis sie zurückgenommen
    /// wird oder abläuft.</summary>
    [Test]
    procedure GrantCoversOneProjectUntilRevokedOrExpired;
    /// <summary>Der Vermerk für die Projekt-Zusammenfassung trägt Quelle und bereinigten Grund.</summary>
    [Test]
    procedure EntryCarriesSourceAndReason;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.GateOverride;

const
  cProjectFile = 'C:\P\Kasse.dproj';

{ TAtlasGateOverrideGrantsTests }

procedure TAtlasGateOverrideGrantsTests.GrantCoversOneProjectUntilRevokedOrExpired;
var
  mClock: Int64;
  mGrants: IAtlasGateOverrideGrants;
begin
  mClock := 1000;
  mGrants := TAtlasGateOverrideGrants.Create(
    function: Int64
    begin
      Result := mClock;
    end);
  Assert.IsFalse(mGrants.Active(cProjectFile), 'ohne Erlaubnis');
  mGrants.Grant(cProjectFile);
  Assert.IsTrue(mGrants.Active(cProjectFile));
  Assert.IsTrue(mGrants.Active(LowerCase(cProjectFile)), 'Groß- und Kleinschreibung egal');
  Assert.IsFalse(mGrants.Active('C:\P\Andere.dproj'), 'anderes Projekt');
  mGrants.Revoke(cProjectFile);
  Assert.IsFalse(mGrants.Active(cProjectFile), 'zurückgenommen');
  mGrants.Grant(cProjectFile);
  Inc(mClock, TAtlasGateOverrideGrants.cGrantMs);
  Assert.IsTrue(mGrants.Active(cProjectFile), 'genau am Ende der Frist');
  Inc(mClock);
  Assert.IsFalse(mGrants.Active(cProjectFile), 'abgelaufen');
end;

procedure TAtlasGateOverrideGrantsTests.EntryCarriesSourceAndReason;
var
  mGrants: IAtlasGateOverrideGrants;
  mEntry: TAtlasProjectGateOverride;
begin
  mGrants := TAtlasGateOverrideGrants.Create(nil);
  mEntry := mGrants.Entry(TAtlasGateOverrideSource.Release, Now, 'main', 'a1b2c3d', nil, ' Notfall ');
  Assert.AreEqual('release', mEntry.Source);
  Assert.AreEqual('main', mEntry.Branch);
  Assert.AreEqual('Notfall', mEntry.Reason);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGateOverrideGrantsTests);

end.
