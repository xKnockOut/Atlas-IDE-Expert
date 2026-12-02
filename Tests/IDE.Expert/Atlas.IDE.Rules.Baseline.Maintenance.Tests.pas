unit Atlas.IDE.Rules.Baseline.Maintenance.Tests;

// Tests der Baseline-Wartung auf der Seite Prüfregeln (#97, #147) über die Dienste der Shell: Baseline-Datei neben
// der Projektdatei, Stand ohne Projekt und ohne Baseline, Löschen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasBaselineMaintenanceTests = class
  private
    FFolder: string;
    FSettingsFile: string;
    procedure UseSettingsFile;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutProjectNoFile;
    [Test]
    procedure FileNextToProjectSettings;
    [Test]
    procedure DeleteRemovesFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Baseline,
  Atlas.IDE.Rules.Baseline.Texts,
  Atlas.IDE.Rules.Baseline.Maintenance;

{ TAtlasBaselineMaintenanceTests }

procedure TAtlasBaselineMaintenanceTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBaselineMaintenance' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FSettingsFile := TPath.Combine(FFolder, 'atlas.json');
  UseSettingsFile;
end;

procedure TAtlasBaselineMaintenanceTests.TearDown;
begin
  TAtlasIdeRulesMaintenance.Use(Default(TAtlasBaselineMaintenanceServices));
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FSettingsFile := '';
end;

procedure TAtlasBaselineMaintenanceTests.UseSettingsFile;
var
  mServices: TAtlasBaselineMaintenanceServices;
begin
  mServices := Default(TAtlasBaselineMaintenanceServices);
  mServices.SettingsFile :=
    function: string
    begin
      Result := FSettingsFile;
    end;
  TAtlasIdeRulesMaintenance.Use(mServices);
end;

procedure TAtlasBaselineMaintenanceTests.WithoutProjectNoFile;
begin
  FSettingsFile := '';
  Assert.AreEqual('', TAtlasIdeRulesMaintenance.BaselineFile);
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject), TAtlasIdeRulesMaintenance.BaselineText);
end;

procedure TAtlasBaselineMaintenanceTests.FileNextToProjectSettings;
begin
  Assert.AreEqual(TPath.Combine(FFolder, TAtlasBaselineInfo.cFileName), TAtlasIdeRulesMaintenance.BaselineFile);
  Assert.AreEqual(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.ServerPageBaselineNone),
    TAtlasIdeRulesMaintenance.BaselineText);
end;

procedure TAtlasBaselineMaintenanceTests.DeleteRemovesFile;
var
  mFileName: string;
begin
  mFileName := TPath.Combine(FFolder, TAtlasBaselineInfo.cFileName);
  TFile.WriteAllText(mFileName, '{}', TEncoding.UTF8);
  Assert.AreEqual(TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId.ServerPageBaselineNone),
    TAtlasIdeRulesMaintenance.DeleteBaseline);
  Assert.IsFalse(FileExists(mFileName));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBaselineMaintenanceTests);

end.
