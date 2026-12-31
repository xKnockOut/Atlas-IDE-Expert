unit Atlas.IDE.Tracker.Issues.Providers.Settings.Tests;

// Einstellungen des Moduls über den Vertrag: Jede Angabe folgt genau ihrem Schalter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TTrackerIssuesSettingsAccessTests = class
  public
    /// <summary>Alle Angebote sind mit ihrem Schalter an und einzeln abschaltbar.</summary>
    [Test]
    procedure EveryOfferFollowsItsSwitch;
    /// <summary>Muster, Anbieter und Taste kommen aus dem aktuellen Stand.</summary>
    [Test]
    procedure TextsAndKeyAreCurrent;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract.Settings,
  Atlas.IDE.Tracker.Issues.Providers.Settings;

/// <summary>Angebote von ASettings als Folge aus 0 und 1.</summary>
function Offers(const ASettings: IAtlasIssuesSettings): string;
var
  mOffer: Boolean;
begin
  Result := '';
  for mOffer in TArray<Boolean>.Create(ASettings.LoginOffered, ASettings.PreviewOffered,
    ASettings.TimeTrackingOffered, ASettings.BoardOffered, ASettings.FlowMapOffered, ASettings.AttachOffered) do
  begin
    Result := Result + Copy('01', 1 + Ord(mOffer), 1);
  end;
end;

procedure TTrackerIssuesSettingsAccessTests.EveryOfferFollowsItsSwitch;
const
  cNames: array[0..5] of string = ('TrackerLogin', 'IssuesPreview', 'IssuesTimeTracking', 'IssuesBoard',
    'IssuesFlowMap', 'IssuesAttach');
var
  mBefore: TAtlasSettingsSource;
  mSettings: TAtlasPluginSettings;
  mOff, mName: Integer;
  mExpected: string;
  mAccess: IAtlasIssuesSettings;
begin
  mBefore := TAtlasSettings.Source;
  mAccess := TAtlasIssuesSettingsAccess.Create;
  try
    for mOff := 0 to High(cNames) do
    begin
      mSettings := TAtlasPluginSettings.Defaults;
      mExpected := '';
      for mName := 0 to High(cNames) do
      begin
        PutSetting(mSettings, cNames[mName], mName <> mOff);
        mExpected := mExpected + Copy('01', 1 + Ord(mName <> mOff), 1);
      end;
      TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
      Assert.AreEqual(mExpected, Offers(mAccess), cNames[mOff]);
    end;
  finally
    TAtlasSettings.Use(mBefore);
  end;
end;

procedure TTrackerIssuesSettingsAccessTests.TextsAndKeyAreCurrent;
var
  mBefore: TAtlasSettingsSource;
  mSettings: TAtlasPluginSettings;
  mAccess: IAtlasIssuesSettings;
begin
  mBefore := TAtlasSettings.Source;
  mAccess := TAtlasIssuesSettingsAccess.Create;
  try
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.CreateIssueKey := 77;
    PutSetting(mSettings, 'IssuesCommitPattern', '#{nummer} ');
    PutSetting(mSettings, 'WelcomePageTestsCiProvider', 'gitlab');
    TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
    Assert.AreEqual(77, mAccess.CreateIssueKey);
    Assert.AreEqual('#{nummer} ', mAccess.CommitPattern);
    Assert.AreEqual('gitlab', mAccess.CiProvider);
  finally
    TAtlasSettings.Use(mBefore);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTrackerIssuesSettingsAccessTests);

end.
