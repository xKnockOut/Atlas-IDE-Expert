/// <summary>Tests zum Abschnitt memberOrder von atlas.json: Vorgaben, Leser, Meldungen, Schichtung und Ablage.
/// </summary>
unit Editing.Internals.MemberOrder.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "memberOrder".</summary>
  [TestFixture]
  TMemberOrderSettingsTests = class
  public
    /// <summary>Vorgaben, Reihenfolgen, Schalter und Meldungen (#89).</summary>
    [Test]
    procedure ReadsMemberOrder;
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
  Editing.Contract.CodeActions,
  Editing.Internals.MemberOrder.Settings;

{ TMemberOrderSettingsTests }

procedure TMemberOrderSettingsTests.ReadsMemberOrder;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(6, Integer(Length(TMemberOrderSection.From(mSettings).Sections)));
  Assert.AreEqual('field', TMemberOrderSection.From(mSettings).Members[0]);
  Assert.IsFalse(TMemberOrderSection.From(mSettings).SortFields);
  mSettings := Parse('{"memberOrder": {"sections": ["public", "private"], "members": ["method", "field"], ' +
    '"sortFields": true, "sortPublished": true}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual('public', TMemberOrderSection.From(mSettings).Sections[0]);
  Assert.AreEqual('method', TMemberOrderSection.From(mSettings).Members[0]);
  Assert.IsTrue(TMemberOrderSection.From(mSettings).SortFields);
  Assert.IsTrue(TMemberOrderSection.From(mSettings).SortPublished);
  Parse('{"memberOrder": {"sections": ["intern"], "x": 1}}', mIssues);
  // Unbekannte Sichtbarkeit (Fehler), "x" unbekannt (Warnung).
  Assert.AreEqual(2, Integer(Length(mIssues)));
end;

procedure TMemberOrderSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"memberOrder": {"sortFields": true}}', '{}', mIssues);
  Assert.IsTrue(TMemberOrderSection.From(mSettings).SortFields, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"memberOrder": {"sortFields": true}}',
    '{"memberOrder": {}}', mIssues);
  Assert.IsFalse(TMemberOrderSection.From(mSettings).SortFields, 'Datei ersetzt den Abschnitt');
end;

procedure TMemberOrderSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"memberOrder": {"sortFields": true}}', mIssues);
  mCopy := mSettings;
  TMemberOrderSection.StoreIn(mSettings, TMemberOrderSettings.Default);
  Assert.IsTrue(TMemberOrderSection.From(mCopy).SortFields, 'Kopie');
  Assert.IsFalse(TMemberOrderSection.From(mSettings).SortFields, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TMemberOrderSettingsTests);

end.
