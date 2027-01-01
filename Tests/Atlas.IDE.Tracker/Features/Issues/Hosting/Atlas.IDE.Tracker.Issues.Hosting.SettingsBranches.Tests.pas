/// <summary>Tests des Unterpunkts „Versionsverwaltung“ (#1903) auf einer einfachen Seite.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsBranches.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Eigenes Speichern des Commit-Präfixes.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerBranchSectionTests = class
  public
    /// <summary>Das Leerzeichen am Ende des Präfixes bleibt; nach Close schreibt der Abschnitt nichts mehr.</summary>
    [Test]
    procedure CommitPatternKeepsItsTrailingSpace;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Tests.SettingsValues,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsBranches,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows.TestSupport;

{ TAtlasTrackerBranchSectionTests }

procedure TAtlasTrackerBranchSectionTests.CommitPatternKeepsItsTrailingSpace;
const
  cKey = TAtlasTrackerBranchSection.cCommitPatternKey;
var
  mForm: TForm;
  mSection: TAtlasTrackerBranchSection;
  mValues: IAtlasSettingsValues;
begin
  mValues := TFakeSettingsValues.Create;
  mForm := TForm.CreateNew(nil);
  mSection := TAtlasTrackerBranchSection.Create;
  try
    mSection.Build(TPanelHost.Create(mForm) as IAtlasSettingsSectionHost);
    mSection.CommitPattern.Text := '{kennung} ';
    mSection.Save(mValues);
    Assert.AreEqual('{kennung} ', mValues.ReadString(cKey));
    mSection.Close;
    mValues.WriteString(cKey, 'bleibt');
    mSection.Save(mValues);
    Assert.AreEqual('bleibt', mValues.ReadString(cKey));
  finally
    mSection.Free;
    mForm.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerBranchSectionTests);

end.
