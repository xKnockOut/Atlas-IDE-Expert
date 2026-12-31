/// <summary>Tests zum Abschnitt slashCommands von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Editing.Internals.SlashCommands.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "slashCommands".</summary>
  [TestFixture]
  TEditingSlashCommandsSettingsTests = class
  public
    /// <summary>Hauptschalter und abgeschaltete Befehle (#293).</summary>
    [Test]
    procedure ReadsSwitches;
    /// <summary>Texte, Reihenfolge von /sortuses und Schalter der Befehle.</summary>
    [Test]
    procedure ReadsTextsAndOrder;
    /// <summary>Nennt die Datei den Abschnitt nicht, bleiben die Werte der unteren Ebene; nennt sie ihn, ersetzt sie
    /// ihn ganz.</summary>
    [Test]
    procedure LayersWholeSection;
    /// <summary>Eine Kopie der Einstellungen behält ihre Werte, wenn das Original neue bekommt.</summary>
    [Test]
    procedure CopiesKeepTheirValues;
  end;

implementation

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Editing.Internals.SlashCommands.Settings;

{ TEditingSlashCommandsSettingsTests }

procedure TEditingSlashCommandsSettingsTests.ReadsSwitches;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Schnellbefehle (#293)
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TSlashCommandSettings.From(mSettings).Enabled);
  Assert.AreEqual(0, Integer(Length(TSlashCommandSettings.From(mSettings).Disabled)));
  mSettings := Parse('{"slashCommands": {"enabled": false, "disabled": ["uses", "var"]}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TSlashCommandSettings.From(mSettings).Enabled);
  Assert.AreEqual('var', TSlashCommandSettings.From(mSettings).Disabled[1]);
  Parse('{"slashCommands": {"disabled": "uses", "x": 1}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"slashCommands": {"disabled": ["uses"]}}', '{}', mIssues);
  Assert.AreEqual(1, Integer(Length(TSlashCommandSettings.From(mSettings).Disabled)));
end;

procedure TEditingSlashCommandsSettingsTests.ReadsTextsAndOrder;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // Protokollaufruf für /log und /except (#304)
  Assert.AreEqual('', TSlashCommandSettings.From(Parse('{}', mIssues)).LogCall);
  mSettings := Parse('{"slashCommands": {"logCall": "Log.Debug"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('Log.Debug', TSlashCommandSettings.From(mSettings).LogCall);
  mSettings := Parse('{"slashCommands": {"logCall": 3}}', mIssues);
  Assert.AreEqual('', TSlashCommandSettings.From(mSettings).LogCall);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := TConfigurationParser.ParseLayered('{"slashCommands": {"logCall": "Log.Debug"}}', '{}', mIssues);
  Assert.AreEqual('Log.Debug', TSlashCommandSettings.From(mSettings).LogCall);
  // Palettenseite für /component (#299)
  Assert.AreEqual('Eigene', TSlashCommandSettings.From(Parse('{}', mIssues)).ComponentPalette);
  Assert.AreEqual('Firma',
    TSlashCommandSettings.From(Parse('{"slashCommands": {"componentPalette": "Firma"}}', mIssues)).ComponentPalette);
  // #297: Name und Kategorie für /todo, ungenutzte uses bei /sortuses.
  mSettings := Parse('{"slashCommands": {"todoOwner": "Marco", "todoCategory": "Review", ' +
    '"sortUsesRemoveUnused": false}}', mIssues);
  Assert.AreEqual('Marco', TSlashCommandSettings.From(mSettings).TodoOwner);
  Assert.AreEqual('Review', TSlashCommandSettings.From(mSettings).TodoCategory);
  Assert.IsFalse(TSlashCommandSettings.From(mSettings).SortUsesRemoveUnused);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsTrue(TSlashCommandSettings.From(Parse('{}', mIssues)).SortUsesRemoveUnused);
  // #2794: Reihenfolge von /sortuses, per Vorgabe nach Herkunft.
  Assert.AreEqual('origin', TSlashCommandSettings.From(Parse('{}', mIssues)).SortUsesOrder);
  Assert.AreEqual('namespace',
    TSlashCommandSettings.From(Parse('{"slashCommands": {"sortUsesOrder": "namespace"}}', mIssues)).SortUsesOrder);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('origin',
    TSlashCommandSettings.From(Parse('{"slashCommands": {"sortUsesOrder": "zufall"}}', mIssues)).SortUsesOrder);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('', TSlashCommandSettings.From(Parse('{}', mIssues)).TodoOwner);
  // #875: /helper für Aufzählungen
  Assert.IsTrue(TSlashCommandSettings.From(Parse('{}', mIssues)).EnumHelper);
  Assert.IsFalse(TSlashCommandSettings.From(Parse('{"slashCommands": {"enumHelper": false}}', mIssues)).EnumHelper);
  Assert.IsFalse(
    TSlashCommandSettings.From(TConfigurationParser.ParseLayered('{"slashCommands": {"enumHelper": false}}', '{}',
    mIssues)).EnumHelper);
  Assert.IsTrue(TSlashCommandSettings.From(Parse('{}', mIssues)).SetHelper);
  Assert.IsFalse(TSlashCommandSettings.From(Parse('{"slashCommands": {"setHelper": false}}', mIssues)).SetHelper);
  Assert.IsFalse(
    TSlashCommandSettings.From(TConfigurationParser.ParseLayered('{"slashCommands": {"setHelper": false}}', '{}',
    mIssues)).SetHelper);
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;

procedure TEditingSlashCommandsSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"slashCommands": {"enabled": false}}', '{}',
    mIssues);
  Assert.IsFalse(TSlashCommandSettings.From(mSettings).Enabled, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"slashCommands": {"enabled": false}}',
    '{"slashCommands": {}}', mIssues);
  Assert.IsTrue(TSlashCommandSettings.From(mSettings).Enabled, 'Datei ersetzt den Abschnitt');
end;

procedure TEditingSlashCommandsSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"slashCommands": {"enabled": false}}', mIssues);
  mCopy := mSettings;
  TSlashCommandSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TSlashCommandSettings.From(mCopy).Enabled, 'Kopie');
  Assert.IsTrue(TSlashCommandSettings.From(mSettings).Enabled, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingSlashCommandsSettingsTests);

end.
