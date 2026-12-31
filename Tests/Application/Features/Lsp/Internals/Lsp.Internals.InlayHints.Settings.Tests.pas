/// <summary>Tests zum Abschnitt inlayHints von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.
/// </summary>
unit Lsp.Internals.InlayHints.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "inlayHints".</summary>
  [TestFixture]
  TInlayHintSettingsTests = class
  public
    /// <summary>Vorgaben, einzelne Schalter, Mindestlänge und Meldungen (#35, #860, #862).</summary>
    [Test]
    procedure ReadsInlayHints;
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
  Lsp.Internals.InlayHints.Settings;

{ TInlayHintSettingsTests }

procedure TInlayHintSettingsTests.ReadsInlayHints;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.IsTrue(TInlayHintSettings.From(mSettings).ParameterNames);
  Assert.AreEqual(20, TInlayHintSettings.From(mSettings).EndMarkerMinLines);
  Assert.IsTrue(TInlayHintSettings.From(mSettings).IncludeDefines);
  mSettings := Parse('{"inlayHints": {"includeDefines": false}}', mIssues);
  Assert.IsFalse(TInlayHintSettings.From(mSettings).IncludeDefines, '#860');
  Assert.IsTrue(TInlayHintSettings.From(mSettings).ControlChars, '#862 Vorgabe');
  mSettings := Parse('{"inlayHints": {"controlChars": false}}', mIssues);
  Assert.IsFalse(TInlayHintSettings.From(mSettings).ControlChars, '#862');
  Assert.AreEqual(0, Integer(Length(mIssues)));
  mSettings := Parse('{"inlayHints": {"parameterNames": false, "endMarkerMinLines": 8, "inferredTypes": 1, "x": true}}',
    mIssues);
  Assert.IsFalse(TInlayHintSettings.From(mSettings).ParameterNames);
  Assert.IsTrue(TInlayHintSettings.From(mSettings).InferredTypes);
  Assert.IsTrue(TInlayHintSettings.From(mSettings).EndMarkers);
  Assert.AreEqual(8, TInlayHintSettings.From(mSettings).EndMarkerMinLines);
  // inferredTypes falsch getypt (Fehler), "x" unbekannt (Warnung).
  Assert.AreEqual(2, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
  Assert.IsFalse(mIssues[1].IsError);
  // Die Datei ersetzt den ganzen Block aus dem Editor.
  mSettings := TConfigurationParser.ParseLayered('{"inlayHints": {"endMarkers": false}}',
    '{"inlayHints": {"endMarkerMinLines": 5}}', mIssues);
  Assert.IsTrue(TInlayHintSettings.From(mSettings).EndMarkers);
  Assert.AreEqual(5, TInlayHintSettings.From(mSettings).EndMarkerMinLines);
end;

procedure TInlayHintSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"inlayHints": {"endMarkers": false}}', '{}', mIssues);
  Assert.IsFalse(TInlayHintSettings.From(mSettings).EndMarkers, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"inlayHints": {"endMarkers": false}}',
    '{"inlayHints": {}}', mIssues);
  Assert.IsTrue(TInlayHintSettings.From(mSettings).EndMarkers, 'Datei ersetzt den Abschnitt');
end;

procedure TInlayHintSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"inlayHints": {"endMarkers": false}}', mIssues);
  mCopy := mSettings;
  TInlayHintSettings.Default.StoreIn(mSettings);
  Assert.IsFalse(TInlayHintSettings.From(mCopy).EndMarkers, 'Kopie');
  Assert.IsTrue(TInlayHintSettings.From(mSettings).EndMarkers, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TInlayHintSettingsTests);

end.
