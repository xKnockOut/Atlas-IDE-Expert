unit Atlas.IDE.Assistants.Ai.Internals.Settings.Tests;

// Einstellungen zu Anbieter, Modell und Grenzen der Assistenten, die nur dieses Modul liest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAiSettingsTests = class
  public
    /// <summary>Jedes Feld hat einen Namen aus dem Schema, und die Vorgaben liegen in den Grenzen.</summary>
    [Test]
    procedure FieldsMatchCatalog;
    /// <summary>Ab Werk geht nichts hinaus: Vorschläge aus, kein Anbieter.</summary>
    [Test]
    procedure DefaultsSendNothing;
    /// <summary>Zu kleine und zu große Zahlen kommen in ihre Grenzen.</summary>
    [Test]
    procedure NormalizeClampsNumbers;
    /// <summary>Anbieter ohne Leerraum und klein geschrieben; ein unbekannter wird „keiner“.</summary>
    [Test]
    procedure UnknownProviderBecomesNone;
    /// <summary>Leere Texte fallen auf die Vorgabe zurück, Leerraum am Rand entfällt.</summary>
    [Test]
    procedure EmptyTextsFallBackToDefault;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.IDE.Assistants.Ai.Internals.Settings,
  Atlas.IDE.Assistants.Ai.Contract.Settings;

{ TAiSettingsTests }

procedure TAiSettingsTests.FieldsMatchCatalog;
begin
  Assert.AreEqual('', TModuleSettingsCheck<TAtlasAiValues>.Faults(TAtlasAiSettings.Create));
end;

procedure TAiSettingsTests.DefaultsSendNothing;
var
  mValues: TAtlasAiValues;
begin
  mValues := TAtlasAiSettings.Defaults;
  Assert.IsFalse(mValues.AssistantsInlineSuggestions, 'Standard aus');
  Assert.AreEqual('none', mValues.AssistantsProvider);
  Assert.AreEqual('claude-haiku-5-5', mValues.AssistantsModel);
  Assert.AreEqual(40, mValues.AssistantsContextLines);
  Assert.AreEqual(300, mValues.AssistantsDailyLimit);
  Assert.AreEqual(cDefaultAssistantsOpenAiTimeoutMs, mValues.AssistantsOpenAiTimeoutMs);
  Assert.AreEqual('', mValues.AssistantsExclude);
end;

procedure TAiSettingsTests.NormalizeClampsNumbers;
var
  mValues: TAtlasAiValues;
begin
  mValues := TAtlasAiSettings.Defaults;
  mValues.AssistantsContextLines := 5;
  mValues.AssistantsDailyLimit := 0;
  mValues.AssistantsOpenAiTimeoutMs := 1;
  TAtlasAiSettings.Normalize(mValues);
  Assert.AreEqual(10, mValues.AssistantsContextLines);
  Assert.AreEqual(1, mValues.AssistantsDailyLimit);
  Assert.AreEqual(500, mValues.AssistantsOpenAiTimeoutMs);
  mValues.AssistantsContextLines := 5000;
  mValues.AssistantsDailyLimit := MaxInt;
  mValues.AssistantsOpenAiTimeoutMs := MaxInt;
  TAtlasAiSettings.Normalize(mValues);
  Assert.AreEqual(200, mValues.AssistantsContextLines);
  Assert.AreEqual(100000, mValues.AssistantsDailyLimit);
  Assert.AreEqual(cMaxAssistantsOpenAiTimeoutMs, mValues.AssistantsOpenAiTimeoutMs);
end;

procedure TAiSettingsTests.UnknownProviderBecomesNone;
var
  mValues: TAtlasAiValues;
begin
  mValues := TAtlasAiSettings.Defaults;
  mValues.AssistantsProvider := ' Anthropic ';
  TAtlasAiSettings.Normalize(mValues);
  Assert.AreEqual('anthropic', mValues.AssistantsProvider);
  mValues.AssistantsProvider := 'gibtsnicht';
  TAtlasAiSettings.Normalize(mValues);
  Assert.AreEqual('none', mValues.AssistantsProvider);
end;

procedure TAiSettingsTests.EmptyTextsFallBackToDefault;
var
  mValues: TAtlasAiValues;
begin
  mValues := TAtlasAiSettings.Defaults;
  mValues.AssistantsModel := '   ';
  mValues.AssistantsOpenAiUrl := ' ';
  mValues.AssistantsExclude := '  *\Geheim\*  ';
  TAtlasAiSettings.Normalize(mValues);
  Assert.AreEqual(TAtlasAiSettings.Defaults.AssistantsModel, mValues.AssistantsModel);
  Assert.AreEqual(TAtlasAiSettings.Defaults.AssistantsOpenAiUrl, mValues.AssistantsOpenAiUrl);
  Assert.AreEqual('*\Geheim\*', mValues.AssistantsExclude);
end;

initialization
  TDUnitX.RegisterTestFixture(TAiSettingsTests);

end.
