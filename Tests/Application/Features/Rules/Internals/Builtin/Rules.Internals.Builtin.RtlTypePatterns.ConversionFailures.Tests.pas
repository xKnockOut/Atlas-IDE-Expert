unit Rules.Internals.Builtin.RtlTypePatterns.ConversionFailures.Tests;

// Tests der Regel conversion-always-fails (#3400): Ganzzahltexte (leer, keine Zahl, Bereich je Typ, hexadezimal),
// Kalender (Schaltjahre, Monatslängen, Teilwerte), Uhrzeit, StrToBool und StringToGUID, dazu alle Gegenbeispiele
// (gültige Werte, Variablen, try/except, WillRaise, [WillRaise], eigene Routine gleichen Namens).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConversionFailuresTests = class
  public
    [Test]
    procedure IssueExamples;
    [Test]
    procedure IntegerTexts;
    [Test]
    procedure IntegerRanges;
    [Test]
    procedure HexadecimalTexts;
    [Test]
    procedure ValidIntegersAreSilent;
    [Test]
    procedure CalendarDates;
    [Test]
    procedure LeapYears;
    [Test]
    procedure PartiallyKnownDates;
    [Test]
    procedure TimesOfDay;
    [Test]
    procedure DateTimes;
    [Test]
    procedure Booleans;
    [Test]
    procedure Guids;
    [Test]
    procedure ConstantsAndConcatenation;
    [Test]
    procedure ExpectedExceptionsAreSilent;
    [Test]
    procedure TestAttributesAreSilent;
    [Test]
    procedure ExceptBlockAndFinallyStillReport;
    [Test]
    procedure OwnRoutinesAndOtherQualifiersAreSilent;
    [Test]
    procedure VariablesAndOtherCallsAreSilent;
    [Test]
    procedure FixedNumberLocaleHint;
    [Test]
    procedure CatalogDescriptor;
    [Test]
    procedure PureFunctions;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Documents.TextChanges,
  Rules.Contract,
  Rules.Internals.Builtin.RtlTypePatterns.Conversions,
  Rules.Internals.Builtin.RtlTypePatterns.ConversionFailures,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

/// <summary>Unit mit der Routine Run, deren Rumpf ABody ist; AExtra steht vor Run (Konstanten, eigene Routinen).</summary>
function Source(const ABody: string; const AExtra: string = ''): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10 + AExtra + 'procedure Run;'#10'var'#10'  mValue: Integer;'#10 +
    '  mDate: TDateTime;'#10'  mFlag: Boolean;'#10'begin'#10 + ABody + 'end;'#10'end.';
end;

/// <summary>Befunde von conversion-always-fails für die Anweisung AStatement in Run.</summary>
function Found(const AStatement: string; const AExtra: string = ''): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TConversionAlwaysFailsRule.Create, Source('  ' + AStatement + #10, AExtra));
end;

/// <summary>Zahl der Befunde für AStatement.</summary>
function Count(const AStatement: string; const AExtra: string = ''): Integer;
begin
  Result := Length(Found(AStatement, AExtra));
end;

/// <summary>Meldung des einen Befunds für AStatement ('' bei keinem).</summary>
function MessageOf(const AStatement: string; const AExtra: string = ''): string;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Found(AStatement, AExtra);
  Result := '';
  if Length(mFound) = 1 then
  begin
    Result := mFound[0].Message;
  end;
end;

{ TConversionFailuresTests }

procedure TConversionFailuresTests.IssueExamples;
begin
  Assert.AreEqual('EncodeDate(2026, 2, 30) löst immer EConvertError aus: Februar 2026 hat 28 Tage.',
    MessageOf('mDate := EncodeDate(2026, 2, 30);'));
  Assert.AreEqual('StrToInt(''abc'') löst immer EConvertError aus: ''abc'' ist keine Zahl.',
    MessageOf('mValue := StrToInt(''abc'');'));
  Assert.AreEqual(1, Count('mValue := StrToInt('''');'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(2028, 2, 29);'));
end;

procedure TConversionFailuresTests.IntegerTexts;
var
  mText: string;
begin
  Assert.AreEqual('StrToInt('''') löst immer EConvertError aus: der Text ist leer.',
    MessageOf('mValue := StrToInt('''');'));
  for mText in ['abc', '1.5', '1,5', '12 ', '--1', '1e3', '12a', '+', '-', '$', '$XYZ', '0xZZ'] do
  begin
    Assert.AreEqual(1, Count('mValue := StrToInt(''' + mText + ''');'), mText);
    Assert.AreEqual(1, Count('mValue := StrToInt64(''' + mText + ''');'), mText);
    Assert.AreEqual(1, Count('mValue := StrToUInt(''' + mText + ''');'), mText);
    Assert.AreEqual(1, Count('mValue := StrToUInt64(''' + mText + ''');'), mText);
  end;
end;

procedure TConversionFailuresTests.IntegerRanges;
begin
  Assert.AreEqual('StrToInt(''2147483648'') löst immer EConvertError aus: ''2147483648'' liegt außerhalb von Integer ' +
    '(-2147483648..2147483647).', MessageOf('mValue := StrToInt(''2147483648'');'));
  Assert.AreEqual(1, Count('mValue := StrToInt(''-2147483649'');'));
  Assert.AreEqual(0, Count('mValue := StrToInt(''-2147483648'');'));
  Assert.AreEqual(0, Count('mValue := StrToInt(''2147483647'');'));
  Assert.AreEqual(1, Count('mValue := StrToInt64(''9223372036854775808'');'));
  Assert.AreEqual(0, Count('mValue := StrToInt64(''-9223372036854775808'');'));
  Assert.AreEqual(0, Count('mValue := StrToInt64(''9223372036854775807'');'));
  Assert.AreEqual(1, Count('mValue := StrToUInt(''4294967296'');'));
  Assert.AreEqual(0, Count('mValue := StrToUInt(''4294967295'');'));
  Assert.AreEqual(1, Count('mValue := StrToUInt(''-1'');'));
  Assert.AreEqual(0, Count('mValue := StrToUInt(''-0'');'));
  Assert.AreEqual(1, Count('mValue := StrToUInt64(''18446744073709551616'');'));
  Assert.AreEqual(0, Count('mValue := StrToUInt64(''18446744073709551615'');'));
  // Führende Nullen zählen nicht mit.
  Assert.AreEqual(0, Count('mValue := StrToInt(''0000000000000000000000042'');'));
  Assert.AreEqual(1, Count('mValue := StrToInt(''00000000000000000000002147483648'');'));
end;

procedure TConversionFailuresTests.HexadecimalTexts;
begin
  Assert.AreEqual(0, Count('mValue := StrToInt(''$FF'');'));
  Assert.AreEqual(0, Count('mValue := StrToInt(''0xFF'');'));
  Assert.AreEqual(0, Count('mValue := StrToInt(''-$FF'');'));
  // Hexadezimal darf in den Vorzeichenbereich überlaufen (StrToInt('$FFFFFFFF') = -1).
  Assert.AreEqual(0, Count('mValue := StrToInt(''$FFFFFFFF'');'));
  Assert.AreEqual(1, Count('mValue := StrToInt(''$100000000'');'));
  Assert.AreEqual(0, Count('mValue := StrToInt64(''$FFFFFFFFFFFFFFFF'');'));
  Assert.AreEqual(1, Count('mValue := StrToInt64(''$10000000000000000'');'));
  Assert.AreEqual(1, Count('mValue := StrToInt(''$GG'');'));
end;

procedure TConversionFailuresTests.ValidIntegersAreSilent;
var
  mText: string;
begin
  for mText in ['0', '42', '-7', '+7', ' 12', '007', '1234567890'] do
  begin
    Assert.AreEqual(0, Count('mValue := StrToInt(''' + mText + ''');'), mText);
    Assert.AreEqual(0, Count('mValue := StrToInt64(''' + mText + ''');'), mText);
  end;
end;

procedure TConversionFailuresTests.CalendarDates;
begin
  Assert.AreEqual(1, Count('mDate := EncodeDate(2026, 4, 31);'));
  Assert.AreEqual('EncodeDate(2026, 4, 31) löst immer EConvertError aus: April hat 30 Tage.',
    MessageOf('mDate := EncodeDate(2026, 4, 31);'));
  Assert.AreEqual('EncodeDate(2026, 13, 1) löst immer EConvertError aus: den Monat 13 gibt es nicht.',
    MessageOf('mDate := EncodeDate(2026, 13, 1);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(2026, 0, 1);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(2026, 1, 0);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(2026, 1, 32);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(0, 1, 1);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(10000, 1, 1);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(9999, 12, 31);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(1, 1, 1);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(2026, 12, 31);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(2026, 4, 30);'));
end;

procedure TConversionFailuresTests.LeapYears;
begin
  Assert.AreEqual(0, Count('mDate := EncodeDate(2028, 2, 29);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(2000, 2, 29);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(2100, 2, 29);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(2026, 2, 29);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(2028, 2, 30);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(2026, 2, 28);'));
end;

procedure TConversionFailuresTests.PartiallyKnownDates;
begin
  // Teilwerte genügen, wenn sie schon scheitern.
  Assert.AreEqual(1, Count('mDate := EncodeDate(mValue, 13, 1);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(mValue, 4, 31);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(mValue, 2, 30);'));
  Assert.AreEqual('EncodeDate(mValue, 2, 30) löst immer EConvertError aus: Februar hat höchstens 29 Tage.',
    MessageOf('mDate := EncodeDate(mValue, 2, 30);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(mValue, mValue, 32);'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(10000, mValue, mValue);'));
  // Ob es ein Schaltjahr ist, steht nicht fest.
  Assert.AreEqual(0, Count('mDate := EncodeDate(mValue, 2, 29);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(mValue, mValue, 31);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(mValue, mValue, mValue);'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(mValue, 12, 31);'));
end;

procedure TConversionFailuresTests.TimesOfDay;
begin
  Assert.AreEqual('EncodeTime(24, 0, 0, 0) löst immer EConvertError aus: die Stunde 24 liegt außerhalb von 0..23.',
    MessageOf('mDate := EncodeTime(24, 0, 0, 0);'));
  Assert.AreEqual(1, Count('mDate := EncodeTime(12, 60, 0, 0);'));
  Assert.AreEqual(1, Count('mDate := EncodeTime(12, 0, 60, 0);'));
  Assert.AreEqual(1, Count('mDate := EncodeTime(12, 0, 0, 1000);'));
  Assert.AreEqual(1, Count('mDate := EncodeTime(mValue, 0, 0, 1000);'));
  Assert.AreEqual(0, Count('mDate := EncodeTime(23, 59, 59, 999);'));
  Assert.AreEqual(0, Count('mDate := EncodeTime(0, 0, 0, 0);'));
  Assert.AreEqual(0, Count('mDate := EncodeTime(mValue, mValue, mValue, mValue);'));
end;

procedure TConversionFailuresTests.DateTimes;
begin
  Assert.AreEqual(1, Count('mDate := EncodeDateTime(2026, 2, 30, 0, 0, 0, 0);'));
  Assert.AreEqual(1, Count('mDate := EncodeDateTime(2026, 1, 1, 25, 0, 0, 0);'));
  Assert.AreEqual('EncodeDateTime(2026, 1, 1, 12, 0, 0, 1000) löst immer EConvertError aus: ' +
    'die Millisekunde 1000 liegt außerhalb von 0..999.', MessageOf('mDate := EncodeDateTime(2026, 1, 1, 12, 0, 0, 1000);'));
  Assert.AreEqual(0, Count('mDate := EncodeDateTime(2028, 2, 29, 23, 59, 59, 999);'));
  Assert.AreEqual(0, Count('mDate := EncodeDateTime(mValue, mValue, mValue, 0, 0, 0, 0);'));
  // Falsche Zahl der Argumente (eine eigene Überladung): nicht beurteilbar.
  Assert.AreEqual(0, Count('mDate := EncodeDate(2026, 2);'));
end;

procedure TConversionFailuresTests.Booleans;
var
  mText: string;
begin
  Assert.AreEqual('StrToBool(''yes'') löst immer EConvertError aus: ''yes'' ist weder True noch False noch eine Zahl.',
    MessageOf('mFlag := StrToBool(''yes'');'));
  for mText in ['', 'ja', 'on', 'wahr'] do
  begin
    Assert.AreEqual(1, Count('mFlag := StrToBool(''' + mText + ''');'), mText);
  end;
  for mText in ['True', 'false', 'TRUE', '0', '1', '-1', '2.5'] do
  begin
    Assert.AreEqual(0, Count('mFlag := StrToBool(''' + mText + ''');'), mText);
  end;
  // Ändert die Unit TrueBoolStrs, sind andere Wörter gültig.
  Assert.AreEqual(0, Count('mFlag := StrToBool(''yes'');', 'procedure Setup;'#10'begin'#10 +
    '  TrueBoolStrs := [''yes''];'#10'end;'#10));
end;

procedure TConversionFailuresTests.Guids;
begin
  Assert.AreEqual(0, Count('StringToGUID(''{6F9619FF-8B86-D011-B42D-00C04FC964FF}'');'));
  Assert.AreEqual(0, Count('StringToGUID(''{6f9619ff-8b86-d011-b42d-00c04fc964ff}'');'));
  Assert.AreEqual(1, Count('StringToGUID(''abc'');'));
  Assert.AreEqual(1, Count('StringToGUID('''');'));
  // Ohne Klammern, zu kurz, falscher Trenner, keine Hexziffer.
  Assert.AreEqual(1, Count('StringToGUID(''6F9619FF-8B86-D011-B42D-00C04FC964FF'');'));
  Assert.AreEqual(1, Count('StringToGUID(''{6F9619FF-8B86-D011-B42D-00C04FC964F}'');'));
  Assert.AreEqual(1, Count('StringToGUID(''{6F9619FF_8B86-D011-B42D-00C04FC964FF}'');'));
  Assert.AreEqual(1, Count('StringToGUID(''{6F9619FG-8B86-D011-B42D-00C04FC964FF}'');'));
  Assert.AreEqual('StringToGUID(''abc'') löst immer EConvertError aus: ''abc'' ist keine GUID; erwartet wird ' +
    '{XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX}.', MessageOf('StringToGUID(''abc'');'));
end;

procedure TConversionFailuresTests.ConstantsAndConcatenation;
const
  cConstants = 'const'#10'  cYear = 2026;'#10'  cPort = ''abc'';'#10'  cPrefix = ''12'';'#10;
begin
  Assert.AreEqual(1, Count('mDate := EncodeDate(cYear, 2, 29);', cConstants));
  Assert.AreEqual(0, Count('mDate := EncodeDate(cYear, 2, 28);', cConstants));
  Assert.AreEqual(1, Count('mValue := StrToInt(cPort);', cConstants));
  Assert.AreEqual(1, Count('mValue := StrToInt(cPrefix + ''x'');', cConstants));
  Assert.AreEqual(0, Count('mValue := StrToInt(cPrefix + ''3'');', cConstants));
  Assert.AreEqual(1, Count('mValue := StrToInt(''1'' + ''2'' + ''.5'');'));
  Assert.AreEqual(1, Count('mDate := EncodeDate(2000 + 26, 1 + 12, 1);'));
  Assert.AreEqual(0, Count('mValue := StrToInt(cPrefix + mText);', cConstants));
end;

procedure TConversionFailuresTests.ExpectedExceptionsAreSilent;
begin
  Assert.AreEqual(0, Count('try mValue := StrToInt(''abc''); except mValue := 0; end;'));
  Assert.AreEqual(0, Count('try mValue := StrToInt(''abc''); except on EConvertError do mValue := 0; end;'));
  Assert.AreEqual(0, Count('try'#10'    mDate := EncodeDate(2026, 2, 30);'#10'  except'#10'    mDate := 0;'#10'  end;'));
  Assert.AreEqual(0, Count('Assert.WillRaise(procedure begin StrToInt(''abc'') end, EConvertError);'));
  Assert.AreEqual(0, Count('Assert.Throws(EConvertError, procedure begin StrToInt(''abc'') end);'));
  Assert.AreEqual(0, Count('CheckException(procedure begin StrToInt(''abc'') end, EConvertError);'));
end;

procedure TConversionFailuresTests.TestAttributesAreSilent;
const
  cClass = 'type'#10'  TTests = class'#10'  public'#10'    [Test]'#10'    [WillRaise(EConvertError)]'#10 +
    '    procedure BadNumber;'#10'    [Test]'#10'    procedure BadDate;'#10'  end;'#10;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TConversionAlwaysFailsRule.Create,
    'unit U;'#10'interface'#10 + cClass + 'implementation'#10'procedure TTests.BadNumber;'#10'begin'#10 +
    '  StrToInt(''abc'');'#10'end;'#10'procedure TTests.BadDate;'#10'begin'#10'end;'#10'end.'))));
  // Die Methode ohne Attribut meldet weiter.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TConversionAlwaysFailsRule.Create,
    'unit U;'#10'interface'#10 + cClass + 'implementation'#10'procedure TTests.BadNumber;'#10'begin'#10'end;'#10 +
    'procedure TTests.BadDate;'#10'begin'#10'  EncodeDate(2026, 2, 30);'#10'end;'#10'end.'))));
end;

procedure TConversionFailuresTests.ExceptBlockAndFinallyStillReport;
begin
  // Im except-Teil fängt niemand die Ausnahme ab, im finally-Teil auch nicht.
  Assert.AreEqual(1, Count('try mValue := 0; except mValue := StrToInt(''abc''); end;'));
  Assert.AreEqual(1, Count('try mValue := 0; finally mValue := StrToInt(''abc''); end;'));
  // Ein try/finally ohne except fängt nichts ab.
  Assert.AreEqual(1, Count('try mValue := StrToInt(''abc''); finally mValue := 0; end;'));
end;

procedure TConversionFailuresTests.OwnRoutinesAndOtherQualifiersAreSilent;
begin
  Assert.AreEqual(0, Count('mValue := StrToInt(''abc'');',
    'function StrToInt(const AText: string): Integer;'#10'begin'#10'  Result := 0;'#10'end;'#10));
  Assert.AreEqual(0, Count('mDate := EncodeDate(2026, 2, 30);',
    'function EncodeDate(AYear, AMonth, ADay: Word): TDateTime;'#10'begin'#10'  Result := 0;'#10'end;'#10));
  Assert.AreEqual(0, Count('mValue := TMy.StrToInt(''abc'');'));
  Assert.AreEqual(0, Count('mValue := Parser.StrToInt(''abc'');'));
  Assert.AreEqual(1, Count('mValue := System.SysUtils.StrToInt(''abc'');'));
  Assert.AreEqual(1, Count('mValue := SysUtils.StrToInt(''abc'');'));
  Assert.AreEqual(1, Count('mDate := System.DateUtils.EncodeDateTime(2026, 2, 30, 0, 0, 0, 0);'));
end;

procedure TConversionFailuresTests.VariablesAndOtherCallsAreSilent;
begin
  Assert.AreEqual(0, Count('mValue := StrToInt(mText);'));
  Assert.AreEqual(0, Count('mValue := StrToInt(Edit1.Text);'));
  Assert.AreEqual(0, Count('mValue := StrToIntDef(''abc'', 0);'));
  Assert.AreEqual(0, Count('if TryStrToInt(''abc'', mValue) then mValue := 0;'));
  Assert.AreEqual(0, Count('mFlag := StrToBoolDef(''yes'', False);'));
  Assert.AreEqual(0, Count('mValue := StrToInt;'));
  Assert.AreEqual(0, Count('mDate := EncodeDate(mValue, mValue, mValue);'));
end;

procedure TConversionFailuresTests.FixedNumberLocaleHint;
var
  mFound: TArray<TRuleFinding>;
  mSource: string;
begin
  // Fester Text mit Punkt oder Komma: format-without-settings nennt den Dezimaltrenner, ohne zweiten Befund.
  mSource := Source('  mDate := StrToFloat(''1.5'');'#10);
  mFound := TRuleAssert.Findings(TFormatWithoutSettingsRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('StrToFloat(''1.5'') hängt vom Gebietsschema ab: Wo das Komma der Dezimaltrenner ist, löst der ' +
    'feste Text EConvertError aus; eine feste TFormatSettings übergeben', mFound[0].Message);
  Assert.AreEqual(Source('  mDate := StrToFloat(''1.5'', FormatSettings);'#10),
    TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits));
  mFound := TRuleAssert.Findings(TFormatWithoutSettingsRule.Create, Source('  mDate := StrToCurr(''1,5'');'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('StrToCurr(''1,5'') hängt vom Gebietsschema ab', Copy(mFound[0].Message, 1, 43));
  // Ohne Punkt und Komma, mit Variable und für andere Umwandlungen bleibt die allgemeine Meldung.
  mFound := TRuleAssert.Findings(TFormatWithoutSettingsRule.Create, Source('  mDate := StrToFloat(''15'');'#10));
  Assert.AreEqual('StrToFloat ohne TFormatSettings hängt vom Gebietsschema ab (Dezimaltrenner, Datumsformat); für ' +
    'Dateien und Protokolle eine feste TFormatSettings übergeben', mFound[0].Message);
  mFound := TRuleAssert.Findings(TFormatWithoutSettingsRule.Create, Source('  mDate := StrToFloat(mText);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('StrToFloat ohne TFormatSettings', Copy(mFound[0].Message, 1, 31));
  mFound := TRuleAssert.Findings(TFormatWithoutSettingsRule.Create, Source('  mDate := StrToDate(''1.5.2026'');'#10));
  Assert.AreEqual('StrToDate ohne TFormatSettings', Copy(mFound[0].Message, 1, 30));
  // Mit TFormatSettings ist alles fest.
  TRuleAssert.Silent(TFormatWithoutSettingsRule.Create, Source('  mDate := StrToFloat(''1.5'', cInvariant);'#10));
  // conversion-always-fails meldet den Fall nicht (er scheitert nur auf manchen Systemen).
  Assert.AreEqual(0, Count('mDate := StrToFloat(''1.5'');'));
end;

procedure TConversionFailuresTests.CatalogDescriptor;
var
  mDescriptor: TRuleDescriptor;
begin
  mDescriptor := (TConversionAlwaysFailsRule.Create as IRule).Descriptor;
  Assert.AreEqual('conversion-always-fails', mDescriptor.Id);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mDescriptor.DefaultSeverity));
  Assert.AreEqual('conversion-always-fails', cConversionAlwaysFailsRuleId);
end;

procedure TConversionFailuresTests.PureFunctions;
var
  mKnown, mUnknown: TKnownValue;
begin
  mKnown.Known := True;
  mKnown.Value := 2;
  mUnknown.Known := False;
  mUnknown.Value := 0;
  Assert.AreEqual('', TConversionFailures.IntegerProblem('42', TNumberKind.Signed32));
  Assert.AreNotEqual('', TConversionFailures.IntegerProblem('abc', TNumberKind.Unsigned64));
  Assert.AreEqual('', TConversionFailures.BooleanProblem('1'));
  Assert.AreEqual('', TConversionFailures.GuidProblem('{6F9619FF-8B86-D011-B42D-00C04FC964FF}'));
  Assert.AreEqual('', TConversionFailures.DateProblem(mUnknown, mUnknown, mUnknown));
  Assert.AreEqual('', TConversionFailures.TimeProblem(mUnknown, mUnknown, mUnknown, mUnknown));
  mKnown.Value := 13;
  Assert.AreNotEqual('', TConversionFailures.DateProblem(mUnknown, mKnown, mUnknown));
end;

end.
