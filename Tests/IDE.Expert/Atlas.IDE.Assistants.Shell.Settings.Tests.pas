unit Atlas.IDE.Assistants.Shell.Settings.Tests;

// Einstellungen der Assistenten, gelesen in der Shell, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAssistantsShellSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
    /// <summary>Ab Werk ist der Anbieter der IDE aus, und Änderungen gehen nur nach Zustimmung hinaus.</summary>
    [Test]
    procedure IdeProviderDefaultsAreOff;
    /// <summary>Quelle ohne Leerraum und klein geschrieben; eine unbekannte wird „ide“.</summary>
    [Test]
    procedure UnknownTextSourceBecomesIde;
    /// <summary>Auswahl und Protokoll kommen in ihre Grenzen.</summary>
    [Test]
    procedure NormalizeClampsNumbers;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Assistants.Shell.Settings;

{ TAssistantsShellSettingsTests }

procedure TAssistantsShellSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasAssistantsShellValues>.Faults(TAtlasAssistantsShellSettings.Create));
end;

procedure TAssistantsShellSettingsTests.IdeProviderDefaultsAreOff;
var
  mValues: TAtlasAssistantsShellValues;
begin
  mValues := TAtlasAssistantsShellSettings.Defaults;
  Assert.IsFalse(mValues.AssistantsIdeProvider, 'Anbieter der IDE aus');
  Assert.IsFalse(mValues.AssistantsRegisterInIde, 'nicht bei der IDE anmelden');
  Assert.IsFalse(FlagSetting(TAtlasPluginSettings.Defaults, 'AssistantsFinishCheck'), 'nur nach Zustimmung');
  Assert.AreEqual('', mValues.AssistantsIdeProviderName);
  Assert.AreEqual('ide', mValues.AssistantsTextSource);
end;

procedure TAssistantsShellSettingsTests.UnknownTextSourceBecomesIde;
var
  mValues: TAtlasAssistantsShellValues;
begin
  mValues := TAtlasAssistantsShellSettings.Defaults;
  mValues.AssistantsTextSource := ' Own ';
  mValues.AssistantsIdeProviderName := '  OpenAI  ';
  TAtlasAssistantsShellSettings.Normalize(mValues);
  Assert.AreEqual('own', mValues.AssistantsTextSource);
  Assert.AreEqual('OpenAI', mValues.AssistantsIdeProviderName);
  mValues.AssistantsTextSource := 'irgendwas';
  TAtlasAssistantsShellSettings.Normalize(mValues);
  Assert.AreEqual('ide', mValues.AssistantsTextSource);
end;

procedure TAssistantsShellSettingsTests.NormalizeClampsNumbers;
var
  mValues: TAtlasAssistantsShellValues;
begin
  mValues := TAtlasAssistantsShellSettings.Defaults;
  mValues.AssistantsContextSelectionMax := -1;
  mValues.AssistantsLogMax := 1;
  TAtlasAssistantsShellSettings.Normalize(mValues);
  Assert.AreEqual(0, mValues.AssistantsContextSelectionMax);
  Assert.AreEqual(TAtlasAssistantsShellSettings.cMinAssistantsLogMax, mValues.AssistantsLogMax);
  mValues.AssistantsContextSelectionMax := MaxInt;
  mValues.AssistantsLogMax := MaxInt;
  TAtlasAssistantsShellSettings.Normalize(mValues);
  Assert.AreEqual(TAtlasAssistantsShellSettings.cMaxAssistantsContextSelectionMax,
    mValues.AssistantsContextSelectionMax);
  Assert.AreEqual(5000, mValues.AssistantsLogMax);
end;

initialization
  TDUnitX.RegisterTestFixture(TAssistantsShellSettingsTests);

end.
