unit Rules.Internals.Builtin.RtlTypePatterns.ConversionSources.Tests;

// Tests der Quellen von unchecked-conversion (#3400): INI-Datei und Registry (ReadString), Values[…],
// ValueFromIndex[…], ParamStr, GetEnvironmentVariable, TJSONValue.Value und TField.AsString, dazu die Korrektur
// zu ReadInteger, alle Gegenbeispiele (try/except, TryStrToInt, ReadInteger, eigene Klassen gleichen Mitgliedsnamens)
// und eigene Einträge der Option sources.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConversionSourcesTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure ReadIntegerFix;
    [Test]
    procedure ReadIntegerFixNeedsANumberAsDefault;
    [Test]
    procedure OtherIniClassesAndRegistry;
    [Test]
    procedure StringListValues;
    [Test]
    procedure CommandLineAndEnvironment;
    [Test]
    procedure JsonValueAndFieldText;
    [Test]
    procedure OtherTypesAreSilent;
    [Test]
    procedure CheckedConversionsAreSilent;
    [Test]
    procedure WithoutDeclarationsTheReceiverTypeDecides;
    [Test]
    procedure OptionSources;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Configuration.Contract,
  Rules.Internals.Builtin.RtlTypePatterns.Conversions,
  Atlas.Tests.RuleAssert;

const
  cTypes =
    'unit U;'#10'interface'#10'type'#10 +
    '  TStrings = class(TObject)'#10'  public'#10'    property Values[const AName: string]: string; default;'#10 +
    '    property ValueFromIndex[AIndex: Integer]: string;'#10'  end;'#10 +
    '  TIniFile = class(TObject)'#10'  public'#10 +
    '    function ReadString(const ASection, AIdent, ADefault: string): string;'#10 +
    '    function ReadInteger(const ASection, AIdent: string; ADefault: Integer): Integer;'#10'  end;'#10 +
    '  TMemIniFile = class(TIniFile)'#10'  end;'#10 +
    '  TRegistry = class(TObject)'#10'  public'#10'    function ReadString(const AName: string): string;'#10'  end;'#10 +
    '  TJSONValue = class(TObject)'#10'  public'#10'    property Value: string;'#10'  end;'#10 +
    '  TOther = class(TObject)'#10'  public'#10'    property Value: string;'#10 +
    '    function ReadString(const AName: string): string;'#10'  end;'#10 +
    '  TField = class(TObject)'#10'  public'#10'    property AsString: string;'#10'  end;'#10 +
    '  TParam = class(TObject)'#10'  public'#10'    property AsString: string;'#10'  end;'#10 +
    '  TDataSet = class(TObject)'#10'  public'#10'    function FieldByName(const AName: string): TField;'#10 +
    '    function ParamByName(const AName: string): TParam;'#10'  end;'#10 +
    '  TServer = class(TObject)'#10'  public'#10 +
    '    procedure Run(AIni: TIniFile; AMem: TMemIniFile; AReg: TRegistry; AJson: TJSONValue; AOther: TOther;'#10 +
    '      AQuery: TDataSet; AList: TStrings);'#10'  end;'#10 +
    'implementation'#10 +
    'function ParamStr(AIndex: Integer): string;'#10'begin'#10'  Result := '''';'#10'end;'#10;

/// <summary>Quelltext mit den Typen von cTypes und der Methode Run mit den Anweisungen ABody (Variable mPort).</summary>
function Server(const ABody: string; const AOwnParamStr: Boolean = False): string;
var
  mHead: string;
begin
  mHead := cTypes;
  if not AOwnParamStr then
  begin
    mHead := StringReplace(mHead, 'function ParamStr(AIndex: Integer): string;'#10'begin'#10'  Result := '''';'#10 +
      'end;'#10, '', []);
  end;
  Result := mHead + 'procedure TServer.Run(AIni: TIniFile; AMem: TMemIniFile; AReg: TRegistry; AJson: TJSONValue;'#10 +
    '  AOther: TOther; AQuery: TDataSet; AList: TStrings);'#10'var'#10'  mPort: Integer;'#10'begin'#10 + ABody +
    'end;'#10'end.';
end;

/// <summary>Zahl der Treffer von unchecked-conversion in ABody.</summary>
function Count(const ABody: string; const AConfig: string = ''; AOwnParamStr: Boolean = False): Integer;
begin
  Result := Length(TRuleAssert.Findings(TUncheckedConversionRule.Create, Server(ABody, AOwnParamStr), AConfig));
end;

{ TConversionSourcesTests }

procedure TConversionSourcesTests.IssueExample;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := TRuleAssert.Findings(TUncheckedConversionRule.Create,
    Server('  mPort := StrToInt(AIni.ReadString(''Server'', ''Port'', ''''));'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Eingabe aus AIni.ReadString(''Server'', ''Port'', '''') ohne Prüfung umgewandelt; eine ' +
    'Fehleingabe löst EConvertError aus.', mFound[0].Message);
  // Ohne Zahl als Vorgabe nur die Korrektur zu TryStrToInt.
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('In TryStrToInt mit Fehlerzweig umschreiben', mFound[0].Fixes[0].Title);
end;

procedure TConversionSourcesTests.ReadIntegerFix;
var
  mFound: TArray<TRuleFinding>;
  mSource: string;
begin
  mSource := Server('  mPort := StrToInt(AIni.ReadString(''Server'', ''Port'', ''8080''));'#10);
  mFound := TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(2, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Durch ReadInteger mit Vorgabe ersetzen', mFound[0].Fixes[0].Title);
  Assert.IsTrue(mFound[0].Fixes[0].Safe, 'sicher');
  Assert.AreEqual(Server('  mPort := AIni.ReadInteger(''Server'', ''Port'', 8080);'#10),
    TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits));
  // Auch als Teil eines Ausdrucks und mit negativer Vorgabe.
  mSource := Server('  mPort := 2 * StrToInt(AMem.ReadString(''A'', ''B'', ''-1''));'#10);
  mFound := TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource);
  Assert.AreEqual(Server('  mPort := 2 * AMem.ReadInteger(''A'', ''B'', -1);'#10),
    TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits));
end;

procedure TConversionSourcesTests.ReadIntegerFixNeedsANumberAsDefault;
var
  mFound: TArray<TRuleFinding>;
  mBody: string;
begin
  for mBody in ['  mPort := StrToInt(AIni.ReadString(''S'', ''K'', ''abc''));'#10,
    '  mPort := StrToInt(AIni.ReadString(''S'', ''K'', '' 5''));'#10,
    '  mPort := StrToInt(AIni.ReadString(''S'', ''K'', ''99999999999''));'#10,
    '  mPort := StrToInt(AIni.ReadString(''S'', ''K'', mText));'#10,
    '  mPort := StrToInt(Trim(AIni.ReadString(''S'', ''K'', ''5'')));'#10] do
  begin
    mFound := TRuleAssert.Findings(TUncheckedConversionRule.Create, Server(mBody));
    Assert.AreEqual(1, Integer(Length(mFound)), mBody);
    Assert.IsFalse((Length(mFound[0].Fixes) > 0) and (mFound[0].Fixes[0].Title = 'Durch ReadInteger mit Vorgabe ersetzen'),
      mBody);
  end;
  // StrToInt64 hat kein ReadInteger-Gegenstück.
  mFound := TRuleAssert.Findings(TUncheckedConversionRule.Create,
    Server('  mPort := StrToInt64(AIni.ReadString(''S'', ''K'', ''5''));'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.IsFalse((Length(mFound[0].Fixes) > 0) and (mFound[0].Fixes[0].Title = 'Durch ReadInteger mit Vorgabe ersetzen'));
end;

procedure TConversionSourcesTests.OtherIniClassesAndRegistry;
begin
  Assert.AreEqual(1, Count('  mPort := StrToInt(AMem.ReadString(''S'', ''K'', ''0''));'#10));
  Assert.AreEqual(1, Count('  mPort := StrToInt(AReg.ReadString(''Port''));'#10));
  Assert.AreEqual(1, Count('  mPort := StrToInt(Trim(AReg.ReadString(''Port'')));'#10));
end;

procedure TConversionSourcesTests.StringListValues;
begin
  Assert.AreEqual(1, Count('  mPort := StrToInt(AList.Values[''Port'']);'#10));
  Assert.AreEqual(1, Count('  mPort := StrToInt(AList.ValueFromIndex[0]);'#10));
end;

procedure TConversionSourcesTests.CommandLineAndEnvironment;
begin
  Assert.AreEqual(1, Count('  mPort := StrToInt(ParamStr(1));'#10));
  Assert.AreEqual(1, Count('  mPort := StrToInt(GetEnvironmentVariable(''PORT''));'#10));
  Assert.AreEqual(1, Count('  mPort := StrToInt(Trim(ParamStr(2)));'#10));
  Assert.AreEqual(1, Count('  mPort := StrToInt(ParamStr(1));'#10, '', True));
end;

procedure TConversionSourcesTests.JsonValueAndFieldText;
begin
  Assert.AreEqual(1, Count('  mPort := StrToInt(AJson.Value);'#10));
  Assert.AreEqual(1, Count('  mPort := StrToInt(AQuery.FieldByName(''Port'').AsString);'#10));
end;

procedure TConversionSourcesTests.OtherTypesAreSilent;
begin
  // Eine eigene Klasse mit Value und ReadString, ein Parameter statt eines Felds.
  Assert.AreEqual(0, Count('  mPort := StrToInt(AOther.Value);'#10));
  Assert.AreEqual(0, Count('  mPort := StrToInt(AOther.ReadString(''Port''));'#10));
  Assert.AreEqual(0, Count('  mPort := StrToInt(AQuery.ParamByName(''Port'').AsString);'#10));
  Assert.AreEqual(0, Count('  mPort := StrToInt(IntToStr(mPort));'#10));
  Assert.AreEqual(0, Count('  mPort := StrToInt(''42'');'#10));
end;

procedure TConversionSourcesTests.CheckedConversionsAreSilent;
begin
  // ReadInteger, TryStrToInt, StrToIntDef und try/except schützen.
  Assert.AreEqual(0, Count('  mPort := AIni.ReadInteger(''Server'', ''Port'', 8080);'#10));
  Assert.AreEqual(0, Count('  if not TryStrToInt(AIni.ReadString(''Server'', ''Port'', ''''), mPort) then'#10 +
    '    mPort := 8080;'#10));
  Assert.AreEqual(0, Count('  mPort := StrToIntDef(ParamStr(1), 8080);'#10));
  Assert.AreEqual(0, Count('  try'#10'    mPort := StrToInt(AIni.ReadString(''Server'', ''Port'', ''''));'#10 +
    '  except'#10'    mPort := 8080;'#10'  end;'#10));
  // try/finally schützt nicht.
  Assert.AreEqual(1, Count('  try'#10'    mPort := StrToInt(ParamStr(1));'#10'  finally'#10'    mPort := 1;'#10'  end;'#10));
end;

procedure TConversionSourcesTests.WithoutDeclarationsTheReceiverTypeDecides;
var
  mSource: string;
begin
  // Ohne Deklaration der Klassen entscheidet der deklarierte Typ des Empfängers.
  mSource := 'unit U;'#10'interface'#10'type'#10'  TServer = class(TObject)'#10'  public'#10 +
    '    procedure Run(AIni: TIniFile; AOther: TFremd; AQuery: TFDQuery);'#10'  end;'#10'implementation'#10 +
    'procedure TServer.Run(AIni: TIniFile; AOther: TFremd; AQuery: TFDQuery);'#10'var'#10'  mPort: Integer;'#10 +
    'begin'#10'  mPort := StrToInt(AIni.ReadString(''S'', ''K'', ''''));'#10 +
    '  mPort := StrToInt(AOther.ReadString(''S'', ''K'', ''''));'#10 +
    '  mPort := StrToInt(AQuery.FieldByName(''Port'').AsString);'#10'end;'#10'end.';
  Assert.AreEqual(2, Integer(Length(TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource))));
end;

procedure TConversionSourcesTests.OptionSources;
const
  cBody = '  mPort := StrToInt(ParamStr(1));'#10'  mPort := StrToInt(AList.Values[''Port'']);'#10 +
    '  mPort := StrToInt(AIni.ReadString(''S'', ''K'', ''''));'#10'  mPort := StrToInt(AJson.Value);'#10;
begin
  Assert.AreEqual(4, Count(cBody));
  // Die Option ersetzt die Vorgabe.
  Assert.AreEqual(1, Count(cBody, '{"rules": {"unchecked-conversion": {"sources": ["ParamStr"]}}}'));
  Assert.AreEqual(2, Count(cBody, '{"rules": {"unchecked-conversion": {"sources": ["Values", "TIniFile.ReadString"]}}}'));
  // Ein Name ohne Typ gilt für jeden Aufruf dieses Namens, auch für eine eigene Routine.
  Assert.AreEqual(1, Count('  mPort := StrToInt(AOther.ReadString(''Port''));'#10,
    '{"rules": {"unchecked-conversion": {"sources": ["ReadString"]}}}'));
  Assert.AreEqual(0, Count(cBody, '{"rules": {"unchecked-conversion": {"sources": []}}}'));
end;

end.
