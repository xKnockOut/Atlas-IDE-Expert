unit Atlas.IDE.Analysis.Architecture.Hosting.SettingsSection.Tests;

// Modulschalter und Architekturübersicht (#1118) auf „Allgemein“ (#1456): Laden, Speichern, Unterpunkt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Analysis')]
  TArchitectureSettingsSectionTests = class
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
  Atlas.IDE.Analysis.Architecture.Hosting.SettingsSection;

{ TArchitectureSettingsSectionTests }

procedure TArchitectureSettingsSectionTests.Setup;
begin
  FRegistrations := ProvideSections([TAtlasArchitectureSettingsSection]);
end;

procedure TArchitectureSettingsSectionTests.TearDown;
begin
  RevokeAll(FRegistrations);
end;

procedure TArchitectureSettingsSectionTests.RoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(CheckOf(mPage, 'AnalysisEnabled').Checked, 'Modulschalter');
    Assert.IsTrue(CheckOf(mPage, 'ArchitectureEnabled').Checked);
    Assert.AreEqual(0, ChoiceOf(mPage, 'ArchitectureScope').Choice, 'Projektgruppe');
    Assert.AreEqual('15', EditOf(mPage, 'ArchitectureCentralUnits').Text);
    CheckOf(mPage, 'ArchitectureEnabled').Checked := False;
    ChoiceOf(mPage, 'ArchitectureScope').Choice := 1;
    EditOf(mPage, 'ArchitectureCentralUnits').Text := '30';
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.ArchitectureEnabled, 'abschaltbar');
    Assert.AreEqual('project', mSaved.ArchitectureScope);
    Assert.AreEqual(30, mSaved.ArchitectureCentralUnits);
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    mPage.LoadFrom(mSaved);
    Assert.IsFalse(CheckOf(mPage, 'ArchitectureEnabled').Checked);
    Assert.AreEqual(1, ChoiceOf(mPage, 'ArchitectureScope').Choice);
  finally
    mPage.Free;
  end;
end;

procedure TArchitectureSettingsSectionTests.RowsOnTheirNode;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
begin
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    Assert.AreSame(mPage.NodeSheet('general.architecture'), SheetOf(CheckOf(mPage, 'ArchitectureEnabled')));
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TArchitectureSettingsSectionTests);

end.
