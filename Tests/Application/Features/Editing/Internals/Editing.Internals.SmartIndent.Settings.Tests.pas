/// <summary>Tests zum Abschnitt smartIndent von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.
/// </summary>
unit Editing.Internals.SmartIndent.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "smartIndent".</summary>
  [TestFixture]
  TSmartIndentSettingsTests = class
  public
    /// <summary>Vorgaben, alle Glieder und Meldungen (#1827, #3320).</summary>
    [Test]
    procedure ReadsSmartIndent;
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
  Editing.Internals.SmartIndent.Settings;

{ TSmartIndentSettingsTests }

procedure TSmartIndentSettingsTests.ReadsSmartIndent;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TSmartIndentSettings.From(mSettings).Enabled, 'Einrückung beim Tippen standardmäßig an (#1827)');
  Assert.IsTrue(TSmartIndentSettings.From(mSettings).AfterEnter);
  Assert.IsTrue(TSmartIndentSettings.From(mSettings).OutdentClosers);
  Assert.IsTrue(TSmartIndentSettings.From(mSettings).SplitStrings);
  Assert.AreEqual('indent', TSmartIndentSettings.From(mSettings).SplitStringsIndent);
  Assert.AreEqual('auto', TSmartIndentSettings.From(mSettings).AfterThenDo,
    'Stil der Datei hinter then/else/do (#3320)');
  mSettings := Parse('{"smartIndent": {"enabled": false, "afterEnter": false, "outdentClosers": false, ' +
    '"splitStrings": false, "splitStringsIndent": "align", "afterThenDo": "keep"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(TSmartIndentSettings.From(mSettings).Enabled);
  Assert.IsFalse(TSmartIndentSettings.From(mSettings).AfterEnter);
  Assert.IsFalse(TSmartIndentSettings.From(mSettings).OutdentClosers);
  Assert.IsFalse(TSmartIndentSettings.From(mSettings).SplitStrings);
  Assert.AreEqual('align', TSmartIndentSettings.From(mSettings).SplitStringsIndent);
  Assert.AreEqual('keep', TSmartIndentSettings.From(mSettings).AfterThenDo);
  mSettings := Parse('{"smartIndent": {"splitStringsIndent": "rechts", "x": true}}', mIssues);
  Assert.AreEqual('indent', TSmartIndentSettings.From(mSettings).SplitStringsIndent);
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsFalse(mIssues[1].IsError);
end;

procedure TSmartIndentSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"smartIndent": {"enabled": false}}', '{}', mIssues);
  Assert.IsFalse(TSmartIndentSettings.From(mSettings).Enabled, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"smartIndent": {"enabled": false}}',
    '{"smartIndent": {}}', mIssues);
  Assert.IsTrue(TSmartIndentSettings.From(mSettings).Enabled, 'Datei ersetzt den Abschnitt');
end;

procedure TSmartIndentSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"smartIndent": {"enabled": false}}', mIssues);
  mCopy := mSettings;
  TSmartIndentSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TSmartIndentSettings.From(mCopy).Enabled, 'Kopie');
  Assert.IsTrue(TSmartIndentSettings.From(mSettings).Enabled, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TSmartIndentSettingsTests);

end.
