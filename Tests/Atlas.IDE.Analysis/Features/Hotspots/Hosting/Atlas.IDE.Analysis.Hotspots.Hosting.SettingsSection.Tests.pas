unit Atlas.IDE.Analysis.Hotspots.Hosting.SettingsSection.Tests;

// Hotspots (#1354) auf „Allgemein“ (#1456): Laden, Speichern, Unterpunkt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  THotspotsSettingsSectionTests = class
  private
    FRegistrations: TArray<IAtlasRegistration>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RoundTrip;
    /// <summary>Die Zeilen stehen auf ihrem Unterpunkt (x-node).</summary>
    [Test]
    procedure RowsOnTheirNode;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Analysis.Hotspots.Hosting.SettingsSection;

{ THotspotsSettingsSectionTests }

procedure THotspotsSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasHotspotsSettingsSection]);
end;

procedure THotspotsSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure THotspotsSettingsSectionTests.RoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'HotspotsEnabled').Checked);
    Assert.AreEqual('12', EditOf(mPage, 'HotspotsMonths').Text);
    Assert.AreEqual('5', EditOf(mPage, 'HotspotsCouplingMinCommits').Text);
    CheckOf(mPage, 'HotspotsEnabled').Checked := False;
    EditOf(mPage, 'HotspotsMonths').Text := '6';
    EditOf(mPage, 'HotspotsCouplingMinCommits').Text := '9';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.HotspotsEnabled, 'abschaltbar');
    Assert.AreEqual(6, mSaved.HotspotsMonths);
    Assert.AreEqual(9, mSaved.HotspotsCouplingMinCommits);
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual('6', EditOf(mPage, 'HotspotsMonths').Text);
  finally
    mPage.Free;
  end;
end;

procedure THotspotsSettingsSectionTests.RowsOnTheirNode;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    Assert.AreSame(mPage.NodeSheet('general.hotspots'), SheetOf(CheckOf(mPage, 'HotspotsEnabled')));
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(THotspotsSettingsSectionTests);

end.
