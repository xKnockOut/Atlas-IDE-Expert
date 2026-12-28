/// <summary>Tests zum Abschnitt stringLiteral von atlas.json: Leser, Meldungen, Schichtung und Ablage.</summary>
unit Atlas.Common.Pascal.StringLiterals.Settings.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests zum angemeldeten Abschnitt "stringLiteral".</summary>
  [TestFixture]
  TPascalStringLiteralsSettingsTests = class
  public
    /// <summary>Leser, Vorgaben und Meldungen.</summary>
    [Test]
    procedure ReadsStringLiteral;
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
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.StringLiterals.Settings;

{ TPascalStringLiteralsSettingsTests }

procedure TPascalStringLiteralsSettingsTests.ReadsStringLiteral;
var
  mSettings: TServerSettings;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSettings := Parse('{}', mIssues);
  Assert.AreEqual(Ord(TStringLiteralStyle.Auto), Ord(TStringLiteralSection.From(mSettings).Style));
  Assert.AreEqual(Ord(TStringLiteralBreak.SLineBreak), Ord(TStringLiteralSection.From(mSettings).LineBreak));
  Assert.AreEqual(0, TStringLiteralSection.From(mSettings).MaxLineLength);
  mSettings := Parse('{"stringLiteral": {"style": "concat", "lineBreak": "#13#10", "maxLineLength": 100}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
  Assert.AreEqual(Ord(TStringLiteralStyle.Concat), Ord(TStringLiteralSection.From(mSettings).Style));
  Assert.AreEqual(Ord(TStringLiteralBreak.CrLf), Ord(TStringLiteralSection.From(mSettings).LineBreak));
  Assert.AreEqual(100, TStringLiteralSection.From(mSettings).MaxLineLength);
  mSettings :=
    Parse('{"stringLiteral": {"style": "kurz", "lineBreak": "space", "maxLineLength": -1, "x": 1}}', mIssues);
  // Ungültiger Stil und negative Länge (Fehler), "x" unbekannt (Warnung).
  Assert.AreEqual(3, Integer(Length(mIssues)));
  Assert.AreEqual(Ord(TStringLiteralBreak.Space), Ord(TStringLiteralSection.From(mSettings).LineBreak));
  Assert.AreEqual(Ord(TStringLiteralStyle.Auto), Ord(TStringLiteralSection.From(mSettings).Style));
end;

procedure TPascalStringLiteralsSettingsTests.LayersWholeSection;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mSettings := TConfigurationParser.ParseLayered('{"stringLiteral": {"maxLineLength": 77}}', '{}',
    mIssues);
  Assert.AreEqual(77, TStringLiteralSection.From(mSettings).MaxLineLength, 'Datei nennt den Abschnitt nicht');
  mSettings := TConfigurationParser.ParseLayered('{"stringLiteral": {"maxLineLength": 77}}',
    '{"stringLiteral": {}}', mIssues);
  Assert.AreEqual(0, TStringLiteralSection.From(mSettings).MaxLineLength, 'Datei ersetzt den Abschnitt');
end;

procedure TPascalStringLiteralsSettingsTests.CopiesKeepTheirValues;
var
  mIssues: TArray<TConfigurationIssue>;
  mSettings, mCopy: TServerSettings;
begin
  mSettings := Parse('{"stringLiteral": {"maxLineLength": 77}}', mIssues);
  mCopy := mSettings;
  TStringLiteralSection.StoreIn(mSettings, TStringLiteralSettings.Default);
  Assert.AreEqual(77, TStringLiteralSection.From(mCopy).MaxLineLength, 'Kopie');
  Assert.AreEqual(0, TStringLiteralSection.From(mSettings).MaxLineLength, 'Original');
end;

initialization
  TDUnitX.RegisterTestFixture(TPascalStringLiteralsSettingsTests);

end.
