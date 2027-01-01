unit Atlas.Common.Testing.ImpactOptions.Tests;

// Optionen der Auswirkungsanalyse (#1120) ohne Sprachserver: Werte aus den Einstellungen, jedes Mal neu gelesen, und die
// Testunits aus dem Testprogramm unter dem Ordner.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract;

type
  [TestFixture]
  TTestImpactOptionsTests = class
  private
    FSettings: TServerSettings;
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Treffersicherheit folgt einer Änderung der Einstellungen nach dem Anlegen.</summary>
    [Test]
    procedure ReadsSettingsOnEachCall;
    /// <summary>Units in den uses des Testprogramms zählen als Testunits.</summary>
    [Test]
    procedure TakesTestUnitsFromProgram;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Testing.ImpactOptions;

{ TTestImpactOptionsTests }

procedure TTestImpactOptionsTests.Setup;
begin
  FSettings := TServerSettings.Default;
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-impact-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TTestImpactOptionsTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FSettings := Default(TServerSettings);
  FFolder := '';
end;

procedure TTestImpactOptionsTests.ReadsSettingsOnEachCall;
var
  mOptionsFor: TImpactOptionsProvider;
  mOptions: TImpactOptions;
begin
  mOptionsFor := TTestImpactOptions.Provider(
    function: TServerSettings
    begin
      Result := FSettings;
    end, FFolder, nil);
  mOptions := mOptionsFor('');
  Assert.IsTrue(mOptions.References.Inferred, 'Vorgabe');
  Assert.AreEqual(2, mOptions.Depth);
  Assert.AreEqual(Integer(TTestImpactOptions.cTimeoutMs), mOptions.TimeoutMs);
  TReferenceSettings.SureOnly.StoreIn(FSettings);
  mOptions := mOptionsFor('');
  Assert.IsFalse(mOptions.References.Inferred, 'nach der Änderung');
end;

procedure TTestImpactOptionsTests.TakesTestUnitsFromProgram;
var
  mOptions: TImpactOptions;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Alle.dpr'), 'program Alle;'#10'uses'#10'  DUnitX.TestFramework,'#10 +
    '  Lagerpruefung;'#10'begin'#10'end.');
  // Gesucht wird die Projektdatei; sie nennt das Programm.
  TFile.WriteAllText(TPath.Combine(FFolder, 'Alle.dproj'), '<Project><PropertyGroup><MainSource>Alle.dpr</MainSource>' +
    '</PropertyGroup></Project>');
  mOptions := TTestImpactOptions.Provider(
    function: TServerSettings
    begin
      Result := FSettings;
    end, FFolder, nil)('');
  Assert.IsTrue(mOptions.Tests.Contains('Lagerpruefung'));
  Assert.IsFalse(mOptions.Tests.Contains('Lager'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestImpactOptionsTests);

end.
