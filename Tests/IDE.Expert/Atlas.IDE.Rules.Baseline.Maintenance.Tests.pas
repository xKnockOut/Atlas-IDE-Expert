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
    FArguments: string;
    FOutputFile: string;
    FToolError: string;
    FToolText: string;
    procedure UseSettingsFile;
    /// <summary>Projekt und ein Werkzeug, das ToolText in die Ausgabedatei schreibt und ToolError meldet.</summary>
    procedure UseTool(const AToolText, AToolError: string);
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
    [Test]
    procedure PatternsWithoutProjectSayNoProject;
    [Test]
    procedure PatternsRunTheToolAndReadItsFile;
    [Test]
    procedure PatternsPassOnTheErrorOfTheTool;
    [Test]
    procedure SuppressionsReadTheFileOfTheTool;
    [Test]
    procedure SuppressionsPassOnTheErrorOfTheTool;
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
  FArguments := '';
  FOutputFile := '';
  FToolError := '';
  FToolText := '';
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

procedure TAtlasBaselineMaintenanceTests.UseTool(const AToolText, AToolError: string);
var
  mServices: TAtlasBaselineMaintenanceServices;
begin
  FToolText := AToolText;
  FToolError := AToolError;
  mServices := Default(TAtlasBaselineMaintenanceServices);
  mServices.SettingsFile :=
    function: string
    begin
      Result := FSettingsFile;
    end;
  mServices.CurrentProject :=
    function: string
    begin
      Result := 'C:\Demo\Demo.dproj';
    end;
  mServices.RunTool :=
    function(const AArguments: string; out AOutput: string): string
    var
      mStart: Integer;
    begin
      FArguments := AArguments;
      AOutput := '';
      // Die Ausgabedatei steht in Anführungszeichen hinter --output.
      mStart := Pos('--output "', AArguments) + Length('--output "');
      FOutputFile := Copy(AArguments, mStart, Pos('"', Copy(AArguments, mStart, MaxInt)) - 1);
      TFile.WriteAllText(FOutputFile, FToolText, TEncoding.UTF8);
      Result := FToolError;
    end;
  TAtlasIdeRulesMaintenance.Use(mServices);
end;

procedure TAtlasBaselineMaintenanceTests.PatternsWithoutProjectSayNoProject;
var
  mAnswer: string;
begin
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.ProjectSettingsNoProject),
    TAtlasIdeRulesMaintenance.Patterns(mAnswer));
  Assert.AreEqual('', mAnswer);
end;

procedure TAtlasBaselineMaintenanceTests.PatternsRunTheToolAndReadItsFile;
var
  mAnswer: string;
begin
  UseTool('{"patterns":[],"files":3,"minSize":10}', '');
  Assert.AreEqual('', TAtlasIdeRulesMaintenance.Patterns(mAnswer));
  Assert.AreEqual('{"patterns":[],"files":3,"minSize":10}', mAnswer);
  Assert.IsTrue(FArguments.StartsWith('--check "C:\Demo\Demo.dproj" --suppression-patterns --format json'),
    FArguments);
  Assert.IsFalse(FileExists(FOutputFile), 'Die Ausgabedatei wird gelöscht.');
end;

procedure TAtlasBaselineMaintenanceTests.PatternsPassOnTheErrorOfTheTool;
var
  mAnswer: string;
begin
  UseTool('nicht gelesen', 'Server nicht gefunden');
  Assert.AreEqual('Server nicht gefunden', TAtlasIdeRulesMaintenance.Patterns(mAnswer));
  Assert.AreEqual('', mAnswer, 'Bei einem Fehler keine Antwort');
  Assert.IsFalse(FileExists(FOutputFile));
end;

procedure TAtlasBaselineMaintenanceTests.SuppressionsReadTheFileOfTheTool;
var
  mRows: TArray<string>;
begin
  UseTool('{"suppressions":[{"rule":"no-with","total":3,"unused":1,"files":2}]}', '');
  mRows := TAtlasIdeRulesMaintenance.Suppressions;
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.IsTrue(mRows[0].StartsWith('no-with'), mRows[0]);
  Assert.IsTrue(FArguments.Contains('--suppression-stats --format json'), FArguments);
  Assert.IsFalse(FileExists(FOutputFile));
end;

procedure TAtlasBaselineMaintenanceTests.SuppressionsPassOnTheErrorOfTheTool;
var
  mRows: TArray<string>;
begin
  UseTool('', 'Zeitüberschreitung');
  mRows := TAtlasIdeRulesMaintenance.Suppressions;
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual('Zeitüberschreitung', mRows[0]);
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
