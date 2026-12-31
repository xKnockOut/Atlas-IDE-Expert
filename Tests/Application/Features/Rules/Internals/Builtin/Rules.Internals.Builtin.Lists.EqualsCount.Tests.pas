unit Rules.Internals.Builtin.Lists.EqualsCount.Tests;

// Tests der Regel index-equals-count (#3386): das Beispiel aus dem Issue mit Meldung und Korrektur, alle Formen des
// Zugriffs (Standardeigenschaft, Items, Strings, Objects, Names, Schreiben, Delete, Exchange, Move), Arrays mit
// High als Korrektur, Count plus Konstante ohne Korrektur, Felder, Strings nur mit {$ZEROBASEDSTRINGS ON}, alle
// Gegenbeispiele (Insert, anderes Objekt, Count - 1, unbekannter Typ, eigene Klasse, Dictionary) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIndexEqualsCountTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure ArrayGetsHighAsFix;
    [Test]
    procedure PropertiesAndWrites;
    [Test]
    procedure MethodsDeleteExchangeMove;
    [Test]
    procedure CountPlusConstantHasNoFix;
    [Test]
    procedure FieldsAndChains;
    [Test]
    procedure StringsOnlyWithZeroBasedStrings;
    [Test]
    procedure CorrectAndUnknownAccessesAreSilent;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Lists.EqualsCount,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cHeader = 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Classes, System.Generics.Collections;'#10 +
    'type'#10'  TEigen = class'#10'    function Zahl: Integer;'#10'    property Eintraege[AIndex: Integer]: string read ' +
    'Eintrag; default;'#10'    function Eintrag(AIndex: Integer): string;'#10'  end;'#10'  TFall = class'#10 +
    '    FListe: TStringList;'#10'    FWerte: TArray<string>;'#10'    procedure Lies;'#10'  end;'#10;

/// <summary>Unit mit der Routine Pruefe (Parameter Liste, Array, generische Liste, Wörterbuch, String) und den
/// Anweisungen AStatements.</summary>
function ListUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure Pruefe(AList, ANeben: TStringList; AItems: TArray<string>; AGen: TList<string>; ' +
    'ADict: TDictionary<Integer, string>; AEigen: TEigen; S: string);'#10'var'#10'  mWert: string;'#10'begin'#10 +
    AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TIndexEqualsCountRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Anzahl der Treffer in ASource.</summary>
function Count(const ASource: string): Integer;
begin
  Result := TRuleAssert.FindingCount(TIndexEqualsCountRule.Create, ASource);
end;

{ TIndexEqualsCountTests }

procedure TIndexEqualsCountTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := ListUnit('  mWert := AList[AList.Count];'#10);
  mFound := Findings(mSource);
  Assert.AreEqual('20: AList[AList.Count] liegt immer ein Element hinter dem Ende: Das letzte Element einer ' +
    'nullbasierten Liste hat den Index Count - 1. Gemeint ist wohl AList[AList.Count - 1]?', Messages(mFound));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsTrue(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, 'AList[AList.Count]', 'AList[AList.Count - 1]', []), mFixed);
  Assert.AreEqual('', Messages(Findings(mFixed)));
  mFound := nil;
end;

procedure TIndexEqualsCountTests.ArrayGetsHighAsFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := ListUnit('  mWert := AItems[Length(AItems)];'#10);
  mFound := Findings(mSource);
  Assert.AreEqual('20: AItems[Length(AItems)] liegt immer ein Element hinter dem Ende: Das letzte Element eines ' +
    'dynamischen Arrays hat den Index High. Gemeint ist wohl AItems[High(AItems)]?', Messages(mFound));
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, 'AItems[Length(AItems)]', 'AItems[High(AItems)]', []), mFixed);
  Assert.AreEqual('', Messages(Findings(mFixed)));
  mFound := nil;
end;

procedure TIndexEqualsCountTests.PropertiesAndWrites;
begin
  // Items, Strings, Objects, Names, eine generische Liste und der Schreibzugriff.
  Assert.AreEqual(6, Count(ListUnit('  mWert := AList.Strings[AList.Count];'#10'  AList.Objects[AList.Count] := nil;'#10 +
    '  mWert := AList.Names[AList.Count];'#10'  mWert := AGen.Items[AGen.Count];'#10'  mWert := AGen[AGen.Count];'#10 +
    '  AList[AList.Count] := ''x'';'#10)));
  // Klammern um den Index.
  Assert.AreEqual(1, Count(ListUnit('  mWert := AList[(AList.Count)];'#10)));
end;

procedure TIndexEqualsCountTests.MethodsDeleteExchangeMove;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ListUnit('  AList.Delete(AList.Count);'#10'  AList.Exchange(0, AList.Count);'#10 +
    '  AGen.Move(AGen.Count, 0);'#10));
  Assert.AreEqual(3, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('AList.Delete(AList.Count - 1)', Messages(mFound)) > 0, Messages(mFound));
  mFound := nil;
end;

procedure TIndexEqualsCountTests.CountPlusConstantHasNoFix;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ListUnit('  mWert := AList[AList.Count + 2];'#10'  mWert := AList[1 + AList.Count];'#10 +
    '  mWert := AList[AList.Count + 0];'#10));
  Assert.AreEqual(3, Integer(Length(mFound)), Messages(mFound));
  // Hinter dem Ende, ohne ein Element zu nennen; nur K = 0 hat die sichere Korrektur.
  Assert.IsTrue(Pos('AList[AList.Count + 2] liegt immer hinter dem Ende', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFound[1].Fixes)));
  Assert.AreEqual(1, Integer(Length(mFound[2].Fixes)));
  mFound := nil;
end;

procedure TIndexEqualsCountTests.FieldsAndChains;
begin
  Assert.AreEqual(2, Count(cHeader + 'procedure TFall.Lies;'#10'var'#10'  mWert: string;'#10'begin'#10 +
    '  mWert := FListe[FListe.Count];'#10'  mWert := Self.FListe[Self.FListe.Count];'#10'end;'#10'end.'));
  Assert.AreEqual(1, Count(cHeader + 'procedure TFall.Lies;'#10'var'#10'  mWert: string;'#10'begin'#10 +
    '  mWert := FWerte[Length(FWerte)];'#10'end;'#10'end.'));
end;

procedure TIndexEqualsCountTests.StringsOnlyWithZeroBasedStrings;
var
  mFound: TArray<TRuleFinding>;
begin
  // Einsbasiert: S[Length(S)] ist das letzte Zeichen.
  Assert.AreEqual(0, Count(ListUnit('  mWert := S[Length(S)];'#10)));
  mFound := Findings(StringReplace(ListUnit('  mWert := S[Length(S)];'#10), 'interface'#10,
    'interface'#10'{$ZEROBASEDSTRINGS ON}'#10, []));
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('Index Length - 1', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TIndexEqualsCountTests.CorrectAndUnknownAccessesAreSilent;
begin
  Assert.AreEqual(0, Count(ListUnit(
    // Der richtige Index, Insert an Count, Add, ein anderes Objekt, Differenz.
    '  mWert := AList[AList.Count - 1];'#10'  AList.Insert(AList.Count, ''x'');'#10'  mWert := AList[ANeben.Count];'#10 +
    '  mWert := AList[ANeben.Count + AList.Count];'#10'  mWert := AItems[High(AItems)];'#10 +
    '  mWert := AList[AList.Count - AList.Count];'#10)));
  Assert.AreEqual(0, Count(ListUnit(
    // Wörterbuch, eigene Klasse mit eigener Standardeigenschaft, Length einer Liste, unbekannter Name.
    '  mWert := ADict[ADict.Count];'#10'  mWert := AEigen[AEigen.Zahl];'#10'  mWert := AList[Length(AList)];'#10 +
    '  mWert := AUnbekannt[AUnbekannt.Count];'#10'  mWert := AList[GetListe.Count];'#10)));
end;

procedure TIndexEqualsCountTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cIndexEqualsCountRuleId);
  end;
  Assert.IsTrue(mFound);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cIndexEqualsCountRuleId));
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexEqualsCountTests);

end.
