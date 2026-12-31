unit Lsp.Adapters.SbomDetails.Tests;

// Befehl atlas.server.sbomDetails (#3618, Lsp.Adapters.SbomDetails): Eintrag in sbom.components einer atlas.json
// ergänzen oder
// ersetzen, die Lizenz als SPDX-Ausdruck prüfen (mit Vorschlag) und die Fehler für fehlenden Ordner und eine
// atlas.json, die sich nicht bearbeiten lässt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspSbomDetailsTests = class
  public
    /// <summary>Ohne atlas.json (Text leer) entsteht ein Objekt mit sbom.components und dem Eintrag.</summary>
    [Test]
    procedure CreatesTheSectionInAnEmptyFile;
    /// <summary>Die Lizenz kommt in der Schreibweise der SPDX-Liste, Operatoren in Großbuchstaben, in die Datei.</summary>
    [Test]
    procedure WritesTheLicenseInCanonicalForm;
    /// <summary>Ein Eintrag mit demselben match wird ersetzt, andere Einträge und Kommentare bleiben.</summary>
    [Test]
    procedure ReplacesTheEntryWithTheSameMatch;
    /// <summary>Ein ungültiger Ausdruck wird nicht geschrieben; die Antwort nennt den Grund und einen Vorschlag.</summary>
    [Test]
    procedure RefusesInvalidLicenseWithSuggestion;
    /// <summary>Ohne Ordner und bei einer nicht bearbeitbaren Datei gibt es einen Fehler am richtigen Feld.</summary>
    [Test]
    procedure RefusesMissingMatchAndUneditableText;
    /// <summary>Eine leere Lizenz ist erlaubt: Der Eintrag nimmt dann nur Version, Lieferant oder Namen auf.</summary>
    [Test]
    procedure EmptyLicenseIsAllowed;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.TestSupport,
  Atlas.Text.Json,
  Lsp.Adapters.SbomDetails,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Settings;

function Ask(const AText, AMatch, AVersion, ALicense: string): TJSONObject;
var
  mOptions: TJSONObject;
  mArguments: TJSONArray;
begin
  mOptions := TJSONObject.Create;
  mOptions.AddPair('text', AText);
  mOptions.AddPair('match', AMatch);
  mOptions.AddPair('name', 'ZeosLib');
  mOptions.AddPair('version', AVersion);
  mOptions.AddPair('license', ALicense);
  mOptions.AddPair('supplier', 'Zeos Team');
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(mOptions);
    Result := TLspSbomDetails.Run(mArguments);
  finally
    mArguments.Free;
  end;
end;

function Entries(const AAnswer: TJSONObject): TArray<TSbomComponentSetting>;
begin
  Assert.IsTrue(TJsonRead.Flag(AAnswer, 'ok'), 'ok');
  Result := TSbomSettings.From(SettingsOf(TJsonRead.Text(AAnswer, 'text'))).Components;
end;

{ TLspSbomDetailsTests }

procedure TLspSbomDetailsTests.CreatesTheSectionInAnEmptyFile;
var
  mAnswer: TJSONObject;
  mList: TArray<TSbomComponentSetting>;
begin
  mAnswer := Ask('', 'C:\Lib\Zeos', '8.0.1', 'LGPL-2.1-only');
  try
    mList := Entries(mAnswer);
    Assert.AreEqual(1, Integer(Length(mList)));
    Assert.AreEqual('C:\Lib\Zeos', mList[0].Match);
    Assert.AreEqual('ZeosLib', mList[0].Name);
    Assert.AreEqual('8.0.1', mList[0].Version);
    Assert.AreEqual('Zeos Team', mList[0].Supplier);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomDetailsTests.WritesTheLicenseInCanonicalForm;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('{}', 'C:\Lib\Zeos', '1', 'mit or apache-2.0');
  try
    Assert.AreEqual('MIT OR Apache-2.0', TJsonRead.Text(mAnswer, 'license'));
    Assert.AreEqual('MIT OR Apache-2.0', Entries(mAnswer)[0].License);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomDetailsTests.ReplacesTheEntryWithTheSameMatch;
var
  mAnswer: TJSONObject;
  mList: TArray<TSbomComponentSetting>;
  mText: string;
begin
  mText := '{' + #10 + '  // Bibliotheken' + #10 + '  "sbom": {"components": [{"match": "C:\\Lib\\a", "version": "1"},' +
    '{"match": "c:\\lib\\zeos\\", "version": ""}]}' + #10 + '}';
  mAnswer := Ask(mText, 'C:\Lib\Zeos', '8.0.1', 'MIT');
  try
    mList := Entries(mAnswer);
    Assert.AreEqual(2, Integer(Length(mList)), 'kein dritter Eintrag');
    Assert.AreEqual('1', mList[0].Version, 'der andere Eintrag bleibt');
    Assert.AreEqual('8.0.1', mList[1].Version);
    Assert.IsTrue(Pos('// Bibliotheken', TJsonRead.Text(mAnswer, 'text')) > 0, 'Kommentar bleibt');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomDetailsTests.RefusesInvalidLicenseWithSuggestion;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('{}', 'C:\Lib\Zeos', '1', 'apache 2.0');
  try
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'ok'));
    Assert.AreEqual('license', TJsonRead.Text(mAnswer, 'field'));
    Assert.AreEqual('Apache-2.0', TJsonRead.Text(mAnswer, 'suggestion'));
    Assert.AreNotEqual('', TJsonRead.Text(mAnswer, 'message'), 'Grund');
    Assert.AreEqual('', TJsonRead.Text(mAnswer, 'text'), 'nichts geschrieben');
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomDetailsTests.RefusesMissingMatchAndUneditableText;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('{}', '  ', '1', 'MIT');
  try
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'ok'));
    Assert.AreEqual('match', TJsonRead.Text(mAnswer, 'field'));
  finally
    mAnswer.Free;
  end;
  mAnswer := Ask('{"sbom": 3}', 'C:\Lib\Zeos', '1', 'MIT');
  try
    Assert.IsFalse(TJsonRead.Flag(mAnswer, 'ok'));
    Assert.AreEqual('text', TJsonRead.Text(mAnswer, 'field'));
    Assert.AreEqual('', TJsonRead.Text(mAnswer, 'suggestion'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspSbomDetailsTests.EmptyLicenseIsAllowed;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Ask('{}', 'C:\Lib\Zeos', '8.0.1', '');
  try
    Assert.AreEqual('', Entries(mAnswer)[0].License);
    Assert.AreEqual('8.0.1', Entries(mAnswer)[0].Version);
  finally
    mAnswer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspSbomDetailsTests);

end.
