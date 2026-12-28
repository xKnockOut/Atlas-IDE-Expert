/// <summary>Tests zum Abschnitt hints von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Semantics.Hints.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "hints".</summary>
  [TestFixture]
  TSemanticsHintsSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsHints;
    /// <summary>Schalter des Hovers unter hints (#2426, #2566, #2592, #3076).</summary>
    [Test]
    procedure ReadsHoverSwitches;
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
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Semantics.Hints.Settings;

{ TSemanticsHintsSettingsTests }

procedure TSemanticsHintsSettingsTests.ReadsHints;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(THintSettings.cExpandLast, THintSettings.From(mSettings).XmlDocExpand);
  Assert.AreEqual(0, THintSettings.From(mSettings).XmlDocMaxLines);
  // published-Mitglieder im Hover (#110).
  Assert.IsTrue(THintSettings.From(mSettings).PublishedMembers);
  Assert.IsFalse(THintSettings.From(Parse('{"hints": {"publishedMembers": false}}', mIssues)).PublishedMembers);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Parse('{"hints": {"publishedMembers": 0}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  mSettings := Parse('{"hints": {"xmlDocExpand": "collapsed", "xmlDocMaxLines": 10}}', mIssues);
  Assert.AreEqual(THintSettings.cExpandCollapsed, THintSettings.From(mSettings).XmlDocExpand);
  Assert.AreEqual(10, THintSettings.From(mSettings).XmlDocMaxLines);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  // Außerhalb 0–50 bzw. falsch getypt (Fehler), unbekannter Schlüssel (Warnung); Vorgaben bleiben.
  mSettings := Parse('{"hints": {"xmlDocMaxLines": 51, "xmlDocExpand": "auf", "x": 1}}', mIssues);
  Assert.AreEqual(0, THintSettings.From(mSettings).XmlDocMaxLines);
  Assert.AreEqual(THintSettings.cExpandLast, THintSettings.From(mSettings).XmlDocExpand);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsTrue(mIssues[1].IsError);
  Assert.IsFalse(mIssues[2].IsError);
  Parse('{"hints": {"xmlDocMaxLines": -1}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  // Veraltetes xmlDocFull (#770): true = expanded, false = collapsed, mit Warnung; xmlDocExpand gewinnt.
  mSettings := Parse('{"hints": {"xmlDocFull": false}}', mIssues);
  Assert.AreEqual(THintSettings.cExpandCollapsed, THintSettings.From(mSettings).XmlDocExpand);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsFalse(mIssues[0].IsError);
  mSettings := Parse('{"hints": {"xmlDocFull": true}}', mIssues);
  Assert.AreEqual(THintSettings.cExpandExpanded, THintSettings.From(mSettings).XmlDocExpand);
  mSettings := Parse('{"hints": {"xmlDocExpand": "last", "xmlDocFull": false}}', mIssues);
  Assert.AreEqual(THintSettings.cExpandLast, THintSettings.From(mSettings).XmlDocExpand);
  // Die Datei ersetzt den Block aus dem Editor (IDE-Plugin).
  mSettings := TConfigurationParser.ParseLayered('{"hints": {"xmlDocExpand": "collapsed"}}',
    '{"hints": {"xmlDocMaxLines": 5}}', mIssues);
  Assert.AreEqual(THintSettings.cExpandLast, THintSettings.From(mSettings).XmlDocExpand);
  Assert.AreEqual(5, THintSettings.From(mSettings).XmlDocMaxLines);
  // Begründungen (#1123): Schalter, Marken, ADR-Ordner.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(THintSettings.From(mSettings).Rationale);
  Assert.AreEqual(0, Integer(Length(THintSettings.From(mSettings).RationaleMarkers)));
  Assert.AreEqual('', THintSettings.From(mSettings).AdrFolder);
  mSettings := Parse('{"hints": {"rationale": false, "rationaleMarkers": ["WHY", " PERF "], ' +
    '"adrFolder": "doc/decisions"}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THintSettings.From(mSettings).Rationale);
  Assert.AreEqual('WHY PERF', string.Join(' ', THintSettings.From(mSettings).RationaleMarkers));
  Assert.AreEqual('doc/decisions', THintSettings.From(mSettings).AdrFolder);
  mSettings := Parse('{"hints": {"rationale": "ja", "rationaleMarkers": ["WHY", ""], "adrFolder": 3}}', mIssues);
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.IsTrue(THintSettings.From(mSettings).Rationale);
  mSettings := Parse('{"hints": {"rationaleMarkers": "WHY"}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual(0, Integer(Length(THintSettings.From(mSettings).RationaleMarkers)));
end;

procedure TSemanticsHintsSettingsTests.ReadsHoverSwitches;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  // XMLDoc über dem Methodenrumpf (#2426): Vorgabe an, abschaltbar.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(THintSettings.From(mSettings).XmlDocAtBody);
  mSettings := Parse('{"hints": {"xmlDocAtBody": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THintSettings.From(mSettings).XmlDocAtBody);
  // Typargumente im Hover (#2566): Vorgabe an, abschaltbar.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(THintSettings.From(mSettings).GenericBindings);
  mSettings := Parse('{"hints": {"genericBindings": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THintSettings.From(mSettings).GenericBindings);
  // Verdrahtete Handler im Hover (#2592): Vorgabe an, abschaltbar.
  Assert.IsTrue(THintSettings.From(Parse('{}', mIssues)).EventBindings);
  mSettings := Parse('{"hints": {"eventBindings": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THintSettings.From(mSettings).EventBindings);
  // Mitglieder im Hover (#3076): Vorgabe an, abschaltbar.
  Assert.IsTrue(THintSettings.From(Parse('{}', mIssues)).TypeMembers);
  mSettings := Parse('{"hints": {"typeMembers": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THintSettings.From(mSettings).TypeMembers);
  // „Kann auslösen“ (#2598): Vorgabe an mit Tiefe 3, Tiefe 1 bis 5.
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(THintSettings.From(mSettings).Raises);
  Assert.AreEqual(3, THintSettings.From(mSettings).RaisesDepth);
  mSettings := Parse('{"hints": {"raises": false, "raisesDepth": 5}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THintSettings.From(mSettings).Raises);
  Assert.AreEqual(5, THintSettings.From(mSettings).RaisesDepth);
  mSettings := Parse('{"hints": {"raisesDepth": 9}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual(3, THintSettings.From(mSettings).RaisesDepth);
  // Wirkungen im Hover (#3928): Vorgabe an, abschaltbar.
  Assert.IsTrue(THintSettings.From(Parse('{}', mIssues)).Effects);
  mSettings := Parse('{"hints": {"effects": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.IsFalse(THintSettings.From(mSettings).Effects);
end;

procedure TSemanticsHintsSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"hints": {"raises": false}}', '{}',
    mIssues);
  Assert.IsFalse(THintSettings.From(mSettings).Raises, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"hints": {"raises": false}}',
    '{"hints": {}}', mIssues);
  Assert.IsTrue(THintSettings.From(mSettings).Raises, 'Datei ersetzt den Abschnitt');
end;

procedure TSemanticsHintsSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"hints": {"raises": false}}', mIssues);
  mCopy := mSettings;
  THintSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(THintSettings.From(mCopy).Raises, 'Kopie');
  Assert.IsTrue(THintSettings.From(mSettings).Raises, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TSemanticsHintsSettingsTests);

end.
