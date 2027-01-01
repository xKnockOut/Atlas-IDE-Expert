unit Atlas.IDE.Analysis.MetricsLens.Hosting.SettingsSection.Tests;

// Code Lens mit Code-Metriken (#66, #1756) auf „Editor“: Laden, Speichern, Unterpunkt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TMetricsLensSettingsSectionTests = class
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
  Atlas.IDE.Analysis.MetricsLens.Hosting.SettingsSection;

{ TMetricsLensSettingsSectionTests }

procedure TMetricsLensSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasMetricsLensSettingsSection]);
end;

procedure TMetricsLensSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TMetricsLensSettingsSectionTests.RoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'CodeLensMetrics').Checked, 'Vorgabe an (#66)');
    CheckOf(mPage, 'CodeLensMetrics').Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.CodeLensMetrics, 'abschaltbar');
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'CodeLensMetrics').Checked);
  finally
    mPage.Free;
  end;
end;

procedure TMetricsLensSettingsSectionTests.RowsOnTheirNode;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    Assert.AreSame(mPage.NodeSheet('editor.codeLens'), SheetOf(CheckOf(mPage, 'CodeLensMetrics')));
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMetricsLensSettingsSectionTests);

end.
