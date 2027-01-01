unit Atlas.IDE.Tracker.Shell.SettingsBranches.Tests;

// Unterpunkt „Versionsverwaltung“ des Issue-Trackers (#1903): gehört dem Tracker, nur mit Versionsverwaltung.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Anlegen des Abschnitts je Optionsseite.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeTrackerBranchSettingsTests = class
  public
    /// <summary>Der Abschnitt steht im Bereich „issues“ und trägt die Kennung des Moduls.</summary>
    [Test]
    procedure BelongsToTracker;
    /// <summary>Ohne Abfrage und ohne Versionsverwaltung gibt es keinen Abschnitt.</summary>
    [Test]
    procedure OnlyWithVersionControl;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Tracker.Shell.SettingsBranches;

/// <summary>Abschnitt bei vorhandener (AProvided) oder fehlender Versionsverwaltung.</summary>
function SectionWith(AProvided: Boolean): IAtlasSettingsSection;
begin
  Result := TAtlasIdeTrackerBranchSettings.NewSection('atlas.tracker',
    function: Boolean
    begin
      Result := AProvided;
    end);
end;

{ TAtlasIdeTrackerBranchSettingsTests }

procedure TAtlasIdeTrackerBranchSettingsTests.BelongsToTracker;
var
  mSection: IAtlasSettingsSection;
begin
  mSection := SectionWith(True);
  Assert.AreEqual('atlas.tracker', mSection.OwnerId);
  Assert.AreEqual('issues', mSection.AreaId);
  mSection.Close;
end;

procedure TAtlasIdeTrackerBranchSettingsTests.OnlyWithVersionControl;
begin
  Assert.IsTrue(TAtlasIdeTrackerBranchSettings.NewSection('atlas.tracker', nil) = nil, 'ohne Abfrage kein Abschnitt');
  Assert.IsTrue(SectionWith(False) = nil, 'ohne Versionsverwaltung kein Abschnitt');
  Assert.IsTrue(SectionWith(True) <> nil);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeTrackerBranchSettingsTests);

end.
