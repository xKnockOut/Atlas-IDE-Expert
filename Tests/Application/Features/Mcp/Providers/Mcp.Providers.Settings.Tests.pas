unit Mcp.Providers.Settings.Tests;

// Werte des Abschnitts mcp für den Host: abgeschaltete Werkzeuge, globale Einstellungen und Sprache der Anleitungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpSettingsProviderTests = class
  public
    /// <summary>Ohne Angaben: kein Werkzeug aus, globale Einstellungen an.</summary>
    [Test]
    procedure DefaultsApplyWithoutSection;
    /// <summary>Die Werte kommen aus dem Abschnitt mcp der Einstellungen.</summary>
    [Test]
    procedure ReadsSection;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Localization.Texts,
  Mcp.Contract.Settings,
  Mcp.Internals.Settings,
  Mcp.Providers.Settings;

{ TMcpSettingsProviderTests }

procedure TMcpSettingsProviderTests.DefaultsApplyWithoutSection;
var
  mSettings: IMcpSettings;
begin
  mSettings := TMcpSettingsProvider.Create;
  Assert.AreEqual(0, Integer(Length(mSettings.DisabledTools(TServerSettings.Default))));
  Assert.IsTrue(mSettings.UsesGlobalSettings(TServerSettings.Default));
end;

procedure TMcpSettingsProviderTests.ReadsSection;
var
  mSettings: IMcpSettings;
  mSection: TMcpSettings;
  mServer: TServerSettings;
begin
  mSettings := TMcpSettingsProvider.Create;
  mServer := TServerSettings.Default;
  mSection := TMcpSettings.Defaults;
  mSection.DisabledTools := TArray<string>.Create('format_code', 'get_todos');
  mSection.GlobalSettings := False;
  mSection.PromptLanguage := 'de';
  mSection.StoreIn(mServer);
  Assert.AreEqual('format_code,get_todos', string.Join(',', mSettings.DisabledTools(mServer)));
  Assert.IsFalse(mSettings.UsesGlobalSettings(mServer));
  Assert.AreEqual(TAtlasLocale.Code(TTextLanguage.German), mSettings.PromptLanguage(mServer));
  mSection.PromptLanguage := 'en';
  mSection.StoreIn(mServer);
  Assert.AreEqual(TAtlasLocale.Code(TTextLanguage.English), mSettings.PromptLanguage(mServer));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpSettingsProviderTests);

end.
