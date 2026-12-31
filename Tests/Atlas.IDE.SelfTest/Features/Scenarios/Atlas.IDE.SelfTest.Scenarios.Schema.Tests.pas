unit Atlas.IDE.SelfTest.Scenarios.Schema.Tests;

// Tests für schemas/selftest-scenario.schema.json (#3638): Das Schema und der Leser der Szenariodateien
// (Atlas.IDE.SelfTest.Scenarios.Internals.Reader) beschreiben dieselben Schlüssel. Jeder Schlüssel des Schemas muss dem
// Leser bekannt sein (er meldet sonst „unknown key“), die Namen der Vergleiche und Schritte stimmen mit denen des
// Lesers überein.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioSchemaTests = class
  public
    /// <summary>Alle Schlüssel der Datei, der Szenarien, Stellen, Erwartungen und Warteschritte kennt der Leser.
    /// </summary>
    [Test]
    procedure ReaderKnowsEveryKeyOfTheSchema;
    /// <summary>Das Schema nennt genau die Vergleiche und Schritte, die der Leser kennt.</summary>
    [Test]
    procedure SchemaNamesTheComparesAndStepsOfTheReader;
    /// <summary>Ein Schlüssel, den das Schema nicht kennt, lehnt auch der Leser ab.</summary>
    [Test]
    procedure ReaderRejectsWhatTheSchemaDoesNot;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Tests.Files,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Internals.Conditions,
  Atlas.IDE.SelfTest.Scenarios.Internals.Reader;

/// <summary>Das Schema als JSON-Objekt; der Aufrufer gibt es frei.</summary>
function LoadSchema: TJSONObject;
var
  mFile, mText: string;
begin
  mFile := TTestData.Path(TPath.Combine('..', TPath.Combine('schemas', 'selftest-scenario.schema.json')));
  Assert.IsTrue(mFile <> '', 'schemas/selftest-scenario.schema.json nicht gefunden');
  mText := TFile.ReadAllText(mFile, TEncoding.UTF8);
  if (mText <> '') and (mText[1] = #$FEFF) then
  begin
    Delete(mText, 1, 1);
  end;
  Result := TJsonRead.ParseObject(mText);
  Assert.IsNotNull(Result, 'das Schema ist kein JSON-Objekt');
end;

/// <summary>Namen der Eigenschaften des Objekts AObject.properties.</summary>
function PropertyNames(AObject: TJSONObject): TArray<string>;
var
  mProperties: TJSONObject;
  mIndex: Integer;
begin
  Result := nil;
  mProperties := TJsonRead.Obj(AObject, 'properties');
  Assert.IsNotNull(mProperties, 'Schema ohne "properties"');
  SetLength(Result, mProperties.Count);
  for mIndex := 0 to mProperties.Count - 1 do
  begin
    Result[mIndex] := mProperties.Pairs[mIndex].JsonString.Value;
  end;
end;

/// <summary>Definition AName aus „definitions“ des Schemas.</summary>
function Definition(ASchema: TJSONObject; const AName: string): TJSONObject;
begin
  Result := TJsonRead.Obj(TJsonRead.Obj(ASchema, 'definitions'), AName);
  Assert.IsNotNull(Result, 'Definition fehlt: ' + AName);
end;

/// <summary>Ob AText einen „unknown key“-Fehler des Lesers enthält.</summary>
function IsUnknownKey(const AText: string): Boolean;
begin
  Result := Pos('unknown key', AText) > 0;
end;

/// <summary>Die Gründe aller ungültigen Szenarien der Datei AFileText (auch der Fehler der ganzen Datei), mit
/// Leerzeichen getrennt.</summary>
function Reasons(const AFileText: string): string;
var
  mScenario: TAtlasScenario;
begin
  Result := '';
  for mScenario in TAtlasScenarioReader.ReadText(AFileText, 'schema.json').Scenarios do
  begin
    Result := Result + ' ' + mScenario.Invalid;
  end;
end;

/// <summary>Kommt AName in AList vor?</summary>
function Listed(const AList: TArray<string>; const AName: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or (mItem = AName);
  end;
end;

/// <summary>Die Störungen, die das Schema unter „fault“ aufzählt.</summary>
function FaultNames(ASchema: TJSONObject): TArray<string>;
var
  mFault: TJSONObject;
begin
  mFault := TJsonRead.Obj(TJsonRead.Obj(Definition(ASchema, 'faultStep'), 'properties'), 'fault');
  Assert.IsNotNull(mFault, 'Schema ohne "fault"');
  Result := TJsonRead.Strings(TJsonRead.Value(mFault, 'enum'));
end;

const
  // Alles, was vor Stelle, Schritten und Erwartungen verlangt wird; so erreicht der Leser sie.
  cHead = '"id":"x","title":"T","area":"A","file":"f.pas"';

/// <summary>Jeden Schlüssel der Definition ADefinition kennt der Leser im Schritt AStep („"waitFor":"p.x"“).</summary>
procedure AssertStepKeysKnown(ASchema: TJSONObject; const ADefinition, AStep: string);
var
  mName: string;
begin
  for mName in PropertyNames(Definition(ASchema, ADefinition)) do
  begin
    Assert.IsFalse(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"steps":[{' + AStep + ',"' + mName +
      '":null}]}]}')), ADefinition + ': ' + mName);
  end;
end;

{ TAtlasScenarioSchemaTests }

procedure TAtlasScenarioSchemaTests.ReaderKnowsEveryKeyOfTheSchema;
var
  mSchema: TJSONObject;
  mName: string;
begin
  mSchema := LoadSchema;
  try
    for mName in PropertyNames(mSchema) do
    begin
      Assert.IsFalse(IsUnknownKey(Reasons('{"' + mName + '":null,"scenarios":[]}')), 'Datei: ' + mName);
    end;
    for mName in PropertyNames(Definition(mSchema, 'scenario')) do
    begin
      Assert.IsFalse(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"' + mName + '":null}]}')),
        'Szenario: ' + mName);
    end;
    for mName in PropertyNames(Definition(mSchema, 'place')) do
    begin
      Assert.IsFalse(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"place":{"' + mName + '":null}}]}')),
        'Stelle: ' + mName);
    end;
    for mName in PropertyNames(Definition(mSchema, 'expectation')) do
    begin
      Assert.IsFalse(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"expect":[{"' + mName + '":null}]}]}')),
        'Erwartung: ' + mName);
    end;
    for mName in PropertyNames(Definition(mSchema, 'forEachModule')) do
    begin
      Assert.IsFalse(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"forEachModule":{"' + mName +
        '":null}}]}')), 'Je Modul: ' + mName);
    end;
    AssertStepKeysKnown(mSchema, 'waitStep', '"waitFor":"p.x"');
    AssertStepKeysKnown(mSchema, 'holdStep', '"hold":"p.x"');
    AssertStepKeysKnown(mSchema, 'unloadStep', '"unload":"a"');
    AssertStepKeysKnown(mSchema, 'loadStep', '"load":"a"');
    // module.timerStall ist die Störung mit allen Angaben (name, ms, count).
    AssertStepKeysKnown(mSchema, 'faultStep', '"fault":"module.timerStall"');
  finally
    mSchema.Free;
  end;
end;

procedure TAtlasScenarioSchemaTests.SchemaNamesTheComparesAndStepsOfTheReader;
var
  mSchema: TJSONObject;
  mWait, mHold, mExpect: TArray<string>;
  mName, mDefinitions: string;
begin
  mSchema := LoadSchema;
  try
    mExpect := PropertyNames(Definition(mSchema, 'expectation'));
    mWait := PropertyNames(Definition(mSchema, 'waitStep'));
    mHold := PropertyNames(Definition(mSchema, 'holdStep'));
    for mName in TAtlasScenarioConditions.CompareNames do
    begin
      Assert.IsTrue(Listed(mExpect, mName), 'Erwartung ohne Vergleich ' + mName);
      Assert.IsTrue(Listed(mWait, mName), 'Warteschritt ohne Vergleich ' + mName);
      Assert.IsTrue(Listed(mHold, mName), 'Halteschritt ohne Vergleich ' + mName);
    end;
    // probe, argument, maxMs und alle Vergleiche; nicht mehr.
    Assert.AreEqual(Integer(Length(TAtlasScenarioConditions.CompareNames) + 3), Integer(Length(mExpect)));
    // waitFor, argument, timeoutMs und alle Vergleiche; nicht mehr.
    Assert.AreEqual(Integer(Length(TAtlasScenarioConditions.CompareNames) + 3), Integer(Length(mWait)));
    // hold, argument, forMs und alle Vergleiche; nicht mehr.
    Assert.AreEqual(Integer(Length(TAtlasScenarioConditions.CompareNames) + 3), Integer(Length(mHold)));
    Assert.AreEqual(string.Join(',', TAtlasScenarioReader.FaultNames), string.Join(',', FaultNames(mSchema)));
    mDefinitions := TJsonRead.Json(mSchema, 'definitions');
    for mName in TAtlasScenarioReader.StepKeys do
    begin
      Assert.IsTrue(Pos('"' + mName + '"', mDefinitions) > 0, 'Schritt ohne Schlüssel ' + mName);
    end;
  finally
    mSchema.Free;
  end;
end;

procedure TAtlasScenarioSchemaTests.ReaderRejectsWhatTheSchemaDoesNot;
begin
  Assert.IsTrue(IsUnknownKey(Reasons('{"colour":1,"scenarios":[]}')), 'Datei');
  Assert.IsTrue(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"colour":1}]}')), 'Szenario');
  Assert.IsTrue(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"place":{"colour":1}}]}')), 'Stelle');
  Assert.IsTrue(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"expect":[{"colour":1}]}]}')), 'Erwartung');
  Assert.IsTrue(IsUnknownKey(Reasons('{"scenarios":[{' + cHead + ',"steps":[{"waitFor":"p.x","colour":1}]}]}')),
    'Warteschritt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioSchemaTests);

end.
