unit Atlas.Common.Sbom.SettingsEdits.Tests;

// Tests von Atlas.Common.Sbom.SettingsEdits (#3614): ein Eintrag in sbom.components einer atlas.json in allen
// Lagen (ohne sbom, ohne components, mit Liste, leeres Objekt, Komma am Ende, Kommentare, CRLF); jedes Ergebnis wird
// mit dem Parser der Einstellungen zurückgelesen. SetComponent (#3618) ersetzt den Eintrag mit demselben match.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Sbom.Contract;

type
  [TestFixture]
  TConfigurationSbomEditsTests = class
  private
    function EntryOf(const AMatch, AVersion, ALicense: string): TSbomComponentSetting;
    function Added(const AText: string; const AEntry: TSbomComponentSetting): string;
    function Components(const AText: string): TArray<TSbomComponentSetting>;
    function Set_(const AText: string; const AEntry: TSbomComponentSetting): string;
  public
    [Test]
    procedure AddsSectionWhenSbomIsMissing;
    [Test]
    procedure AddsListWhenComponentsIsMissing;
    [Test]
    procedure AppendsToExistingList;
    [Test]
    procedure FillsEmptyObject;
    [Test]
    procedure KeepsTrailingCommaAndComments;
    [Test]
    procedure KeepsLineBreaksOfTheFile;
    [Test]
    procedure WritesEmptyMembersAndOptionalOnesOnlyWithValue;
    [Test]
    procedure EscapesBackslashesAndQuotes;
    [Test]
    procedure RefusesWhatItCannotEdit;
    /// <summary>Ein Eintrag mit demselben match wird ersetzt, die anderen Einträge und Kommentare bleiben.</summary>
    [Test]
    procedure SetReplacesTheEntryWithTheSameMatch;
    /// <summary>Groß-/Kleinschreibung und ein Schrägstrich am Ende ändern den match nicht.</summary>
    [Test]
    procedure SetIgnoresCaseAndTrailingSeparator;
    /// <summary>Ohne passenden Eintrag (auch ohne sbom) hängt SetComponent an wie AddComponent.</summary>
    [Test]
    procedure SetAppendsWhenNoEntryMatches;
    /// <summary>Zeilenumbruch und Einrückung des ersetzten Eintrags passen zur Datei.</summary>
    [Test]
    procedure SetKeepsLineBreaksAndIndentation;
    /// <summary>Was sich nicht bearbeiten lässt, weist SetComponent wie AddComponent ab.</summary>
    [Test]
    procedure SetRefusesWhatItCannotEdit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.SettingsEdits,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Common.Sbom.Settings;

function TConfigurationSbomEditsTests.EntryOf(const AMatch, AVersion, ALicense: string): TSbomComponentSetting;
begin
  Result := Default(TSbomComponentSetting);
  Result.Match := AMatch;
  Result.Name := 'ZeosLib';
  Result.Version := AVersion;
  Result.License := ALicense;
end;

function TConfigurationSbomEditsTests.Added(const AText: string; const AEntry: TSbomComponentSetting): string;
var
  mEdit: TSbomSettingsEdit;
begin
  Assert.IsTrue(TSbomSettingsEdits.AddComponent(AText, AEntry, mEdit), 'Edit möglich');
  Result := TSbomSettingsEdits.Applied(AText, mEdit);
end;

function TConfigurationSbomEditsTests.Set_(const AText: string; const AEntry: TSbomComponentSetting): string;
var
  mEdit: TSbomSettingsEdit;
begin
  Assert.IsTrue(TSbomSettingsEdits.SetComponent(AText, AEntry, mEdit), 'Edit möglich');
  Result := TSbomSettingsEdits.Applied(AText, mEdit);
end;

function TConfigurationSbomEditsTests.Components(const AText: string): TArray<TSbomComponentSetting>;
begin
  Result := TSbomSettings.From(SettingsOf(AText)).Components;
end;

procedure TConfigurationSbomEditsTests.AddsSectionWhenSbomIsMissing;
var
  mText: string;
  mList: TArray<TSbomComponentSetting>;
begin
  mText := Added('{' + #10 + '  "delphiVersion": "37.0"' + #10 + '}',
    EntryOf('C:\Komponenten\zeoslib', '', 'LGPL-2.1-only'));
  mList := Components(mText);
  Assert.AreEqual(1, Integer(Length(mList)));
  Assert.AreEqual('C:\Komponenten\zeoslib', mList[0].Match);
  Assert.AreEqual('LGPL-2.1-only', mList[0].License);
  Assert.AreEqual('37.0', SettingsOf(mText).DelphiVersion, 'übrige Einstellungen bleiben');
  Assert.IsTrue(Pos('"delphiVersion": "37.0",' + #10 + '  "sbom": {' + #10 + '    "components": [' + #10 + '      {',
    mText) > 0, 'Einrückung je Stufe zwei Leerzeichen');
end;

procedure TConfigurationSbomEditsTests.AddsListWhenComponentsIsMissing;
var
  mList: TArray<TSbomComponentSetting>;
begin
  mList := Components(Added('{"sbom": {}}', EntryOf('C:\Libs\a', '1.0', '')));
  Assert.AreEqual(1, Integer(Length(mList)));
  Assert.AreEqual('1.0', mList[0].Version);
end;

procedure TConfigurationSbomEditsTests.AppendsToExistingList;
var
  mText: string;
  mList: TArray<TSbomComponentSetting>;
begin
  mText := Added('{"sbom": {"components": [{"match": "C:\\Libs\\a", "version": "1"}]}}',
    EntryOf('C:\Libs\b', '2', 'MIT'));
  mList := Components(mText);
  Assert.AreEqual(2, Integer(Length(mList)));
  Assert.AreEqual('C:\Libs\a', mList[0].Match, 'der vorhandene Eintrag bleibt vorn');
  Assert.AreEqual('C:\Libs\b', mList[1].Match);
  Assert.AreEqual('MIT', mList[1].License);
end;

procedure TConfigurationSbomEditsTests.FillsEmptyObject;
var
  mText: string;
begin
  mText := Added('{}', EntryOf('C:\Libs\a', '', ''));
  Assert.AreEqual(1, Integer(Length(Components(mText))));
  Assert.IsTrue(mText.StartsWith('{'), 'Anfang');
  Assert.IsTrue(mText.EndsWith('}'), 'Ende');
  mText := Added('{' + #10 + '}', EntryOf('C:\Libs\a', '', ''));
  Assert.AreEqual(1, Integer(Length(Components(mText))), 'Objekt mit Leerzeile');
  mText := Added('{"sbom": {"components": []}}', EntryOf('C:\Libs\a', '', ''));
  Assert.AreEqual(1, Integer(Length(Components(mText))), 'leere Liste');
end;

procedure TConfigurationSbomEditsTests.KeepsTrailingCommaAndComments;
var
  mText: string;
begin
  mText := Added('{' + #10 + '  // Bibliotheken' + #10 + '  "sbom": {"components": [{"match": "C:\\Libs\\a"},]},' +
    #10 + '}', EntryOf('C:\Libs\b', '', ''));
  Assert.AreEqual(2, Integer(Length(Components(mText))));
  Assert.IsTrue(Pos('// Bibliotheken', mText) > 0, 'Kommentar bleibt');
end;

procedure TConfigurationSbomEditsTests.KeepsLineBreaksOfTheFile;
var
  mText: string;
begin
  mText := Added('{' + #13#10 + '  "delphiVersion": "37.0"' + #13#10 + '}', EntryOf('C:\Libs\a', '', ''));
  Assert.AreEqual(0, Pos(#10, StringReplace(mText, #13#10, '', [rfReplaceAll])), 'nur CRLF');
  Assert.AreEqual(1, Integer(Length(Components(mText))));
end;

procedure TConfigurationSbomEditsTests.WritesEmptyMembersAndOptionalOnesOnlyWithValue;
var
  mEntry: TSbomComponentSetting;
  mText: string;
begin
  mEntry := EntryOf('C:\Libs\a', '', '');
  mText := Added('{}', mEntry);
  Assert.IsTrue(Pos('"version": ""', mText) > 0, 'Version leer zum Ausfüllen');
  Assert.IsTrue(Pos('"license": ""', mText) > 0, 'Lizenz leer zum Ausfüllen');
  Assert.AreEqual(0, Pos('"supplier"', mText), 'Lieferant nur mit Wert');
  Assert.AreEqual(0, Pos('"purl"', mText), 'purl nur mit Wert');
  mEntry.Supplier := 'Zeos';
  mEntry.Purl := 'pkg:github/x/y@1';
  mText := Added('{}', mEntry);
  Assert.AreEqual('Zeos', Components(mText)[0].Supplier);
  Assert.AreEqual('pkg:github/x/y@1', Components(mText)[0].Purl);
end;

procedure TConfigurationSbomEditsTests.EscapesBackslashesAndQuotes;
var
  mEntry: TSbomComponentSetting;
  mList: TArray<TSbomComponentSetting>;
begin
  mEntry := EntryOf('C:\Libs\"a"', '', '');
  mEntry.Name := 'Zeile' + #9 + 'Tab';
  mList := Components(Added('{}', mEntry));
  Assert.AreEqual('C:\Libs\"a"', mList[0].Match);
  Assert.AreEqual('Zeile' + #9 + 'Tab', mList[0].Name);
end;

procedure TConfigurationSbomEditsTests.RefusesWhatItCannotEdit;
var
  mEdit: TSbomSettingsEdit;
  mEntry: TSbomComponentSetting;
begin
  mEntry := EntryOf('C:\Libs\a', '', '');
  Assert.IsFalse(TSbomSettingsEdits.AddComponent('{"sbom": ', mEntry, mEdit), 'kein gültiges JSON');
  Assert.IsFalse(TSbomSettingsEdits.AddComponent('[]', mEntry, mEdit), 'Wurzel kein Objekt');
  Assert.IsFalse(TSbomSettingsEdits.AddComponent('{"sbom": 3}', mEntry, mEdit), 'sbom kein Objekt');
  Assert.IsFalse(TSbomSettingsEdits.AddComponent('{"sbom": {"components": {}}}', mEntry, mEdit),
    'components keine Liste');
end;

procedure TConfigurationSbomEditsTests.SetReplacesTheEntryWithTheSameMatch;
var
  mText: string;
  mList: TArray<TSbomComponentSetting>;
begin
  mText := Set_('{"sbom": {"components": [' + #10 + '  // erste' + #10 +
    '  {"match": "C:\\Libs\\a", "version": "1"},' + #10 + '  {"match": "C:\\Libs\\b", "version": "2"}]}}',
    EntryOf('C:\Libs\b', '2.5', 'MIT'));
  mList := Components(mText);
  Assert.AreEqual(2, Integer(Length(mList)), 'kein dritter Eintrag');
  Assert.AreEqual('1', mList[0].Version, 'der andere Eintrag bleibt');
  Assert.AreEqual('2.5', mList[1].Version);
  Assert.AreEqual('MIT', mList[1].License);
  Assert.IsTrue(Pos('// erste', mText) > 0, 'Kommentar bleibt');
end;

procedure TConfigurationSbomEditsTests.SetIgnoresCaseAndTrailingSeparator;
var
  mList: TArray<TSbomComponentSetting>;
begin
  mList := Components(Set_('{"sbom": {"components": [{"match": "c:\\libs\\a\\", "version": "1"}]}}',
    EntryOf('C:\Libs\a', '3', 'MIT')));
  Assert.AreEqual(1, Integer(Length(mList)));
  Assert.AreEqual('3', mList[0].Version);
  Assert.AreEqual('C:\Libs\a', mList[0].Match, 'der neue match ersetzt den alten');
end;

procedure TConfigurationSbomEditsTests.SetAppendsWhenNoEntryMatches;
var
  mText: string;
begin
  Assert.AreEqual(2, Integer(Length(Components(Set_('{"sbom": {"components": [{"match": "C:\\Libs\\a"}]}}',
    EntryOf('C:\Libs\b', '2', ''))))), 'anderer match');
  Assert.AreEqual(1, Integer(Length(Components(Set_('{}', EntryOf('C:\Libs\b', '2', ''))))), 'ohne sbom');
  mText := Set_('{"sbom": {"components": [{"name": "x"}]}}', EntryOf('C:\Libs\b', '2', ''));
  Assert.IsTrue(Pos('"name": "x"', mText) > 0, 'Eintrag ohne match bleibt');
  Assert.IsTrue(Pos('"match": "C:\\Libs\\b"', mText) > 0, 'zählt nicht als gleich, der neue Eintrag kommt dazu');
end;

procedure TConfigurationSbomEditsTests.SetKeepsLineBreaksAndIndentation;
var
  mText: string;
begin
  mText := Set_('{' + #13#10 + '  "sbom": {' + #13#10 + '    "components": [' + #13#10 + '      {' + #13#10 +
    '        "match": "C:\\Libs\\a",' + #13#10 + '        "version": ""' + #13#10 + '      }' + #13#10 + '    ]' +
    #13#10 + '  }' + #13#10 + '}', EntryOf('C:\Libs\a', '1.2', 'MIT'));
  Assert.AreEqual(0, Pos(#10, StringReplace(mText, #13#10, '', [rfReplaceAll])), 'nur CRLF');
  Assert.IsTrue(Pos('      {' + #13#10 + '        "match": "C:\\Libs\\a",' + #13#10 + '        "name": "ZeosLib",', mText) > 0,
    'Einrückung wie in der Datei');
  Assert.AreEqual('1.2', Components(mText)[0].Version);
end;

procedure TConfigurationSbomEditsTests.SetRefusesWhatItCannotEdit;
var
  mEdit: TSbomSettingsEdit;
  mEntry: TSbomComponentSetting;
begin
  mEntry := EntryOf('C:\Libs\a', '', '');
  Assert.IsFalse(TSbomSettingsEdits.SetComponent('{"sbom": ', mEntry, mEdit), 'kein gültiges JSON');
  Assert.IsFalse(TSbomSettingsEdits.SetComponent('[]', mEntry, mEdit), 'Wurzel kein Objekt');
  Assert.IsFalse(TSbomSettingsEdits.SetComponent('{"sbom": {"components": {}}}', mEntry, mEdit),
    'components keine Liste');
end;

initialization
  TDUnitX.RegisterTestFixture(TConfigurationSbomEditsTests);

end.
