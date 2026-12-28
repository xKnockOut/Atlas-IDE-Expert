/// <summary>Tests zum Abschnitt classCompletion von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Semantics.ClassCompletion.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "classCompletion".</summary>
  [TestFixture]
  TSemanticsClassCompletionSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsClassCompletion;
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
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.ClassCompletion.Settings;

{ TSemanticsClassCompletionSettingsTests }

procedure TSemanticsClassCompletionSettingsTests.ReadsClassCompletion;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual('brace', TClassCompletionSection.From(mSettings).TypeComment, '{ TFoo } wie die IDE (#1835)');
  Assert.IsTrue(TClassCompletionSection.From(mSettings).LifecycleFirst, '#1836');
  Assert.IsTrue(TClassCompletionSection.From(mSettings).BodyStubs, '#1837');
  Assert.IsTrue(TClassCompletionSection.From(mSettings).BlankLines, '#1839');
  mSettings := Parse('{"classCompletion": {"typeComment": "region", "lifecycleFirst": false, "bodyStubs": false, ' +
    '"blankLines": false}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('region', TClassCompletionSection.From(mSettings).TypeComment);
  Assert.IsFalse(TClassCompletionSection.From(mSettings).LifecycleFirst);
  Assert.IsFalse(TClassCompletionSection.From(mSettings).BodyStubs);
  Assert.IsFalse(TClassCompletionSection.From(mSettings).BlankLines);
  mSettings := Parse('{"classCompletion": {"typeComment": "kasten"}}', mIssues);
  Assert.AreEqual('brace', TClassCompletionSection.From(mSettings).TypeComment, 'Unbekanntes bleibt bei der Vorgabe');
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.IsTrue(mIssues[0].IsError);
end;

procedure TSemanticsClassCompletionSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"classCompletion": {"bodyStubs": false}}', '{}',
    mIssues);
  Assert.IsFalse(TClassCompletionSection.From(mSettings).BodyStubs, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"classCompletion": {"bodyStubs": false}}',
    '{"classCompletion": {}}', mIssues);
  Assert.IsTrue(TClassCompletionSection.From(mSettings).BodyStubs, 'Datei ersetzt den Abschnitt');
end;

procedure TSemanticsClassCompletionSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"classCompletion": {"bodyStubs": false}}', mIssues);
  mCopy := mSettings;
  TClassCompletionSection.StoreIn(mSettings, TClassCompletionSettings.Default);
  Assert.IsFalse(TClassCompletionSection.From(mCopy).BodyStubs, 'Kopie');
  Assert.IsTrue(TClassCompletionSection.From(mSettings).BodyStubs, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TSemanticsClassCompletionSettingsTests);

end.
