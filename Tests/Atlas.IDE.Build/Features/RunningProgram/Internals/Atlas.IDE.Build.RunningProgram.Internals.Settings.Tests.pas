unit Atlas.IDE.Build.RunningProgram.Internals.Settings.Tests;

// Einstellung zum laufenden Programm vor dem Build, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TRunningProgramSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
    /// <summary>Unbekannte Werte zählen als Rückfrage.</summary>
    [Test]
    procedure UnknownModeIsAsk;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Build.RunningProgram.Internals.Settings;

{ TRunningProgramSettingsTests }

procedure TRunningProgramSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasRunningProgramValues>.Faults(TAtlasRunningProgramSettings.Create));
end;

procedure TRunningProgramSettingsTests.UnknownModeIsAsk;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'BuildStopRunningProgram', ' Always ');
  Assert.AreEqual('always', TAtlasRunningProgramSettings.From(mSettings).BuildStopRunningProgram);
  PutSetting(mSettings, 'BuildStopRunningProgram', 'immer');
  Assert.AreEqual('ask', TAtlasRunningProgramSettings.From(mSettings).BuildStopRunningProgram);
end;

initialization
  TDUnitX.RegisterTestFixture(TRunningProgramSettingsTests);

end.
