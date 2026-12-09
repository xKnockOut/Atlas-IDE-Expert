unit Rules.Builtin.Lists.NegativeCheck.Tests;

// Tests der Regel access-after-negative-check (#3387): die Beispiele aus dem Issue mit Meldung (leere Liste, Schlüssel
// fehlt, Schlüssel doppelt), alle Bedingungen, die Leere beweisen (Count = 0, < 1, <= 0, Length, nil, IsEmpty, not, else),
// frühes Exit, while, Kurzschluss von and und or, IndexOf < 0 und alle Gegenbeispiele (Add davor, Aufruf mit der Liste,
// TryAdd, AddOrSetValue, geänderter Schlüssel, Feld nach Aufruf einer eigenen Methode) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAccessAfterNegativeCheckTests = class
  public
    [Test]
    procedure IssueExamples;
    [Test]
    procedure EveryProofOfEmptiness;
    [Test]
    procedure ElseBranchAndEarlyExit;
    [Test]
    procedure WhileLoopBody;
    [Test]
    procedure ShortCircuitOperators;
    [Test]
    procedure DictionaryKeys;
    [Test]
    procedure SearchWithoutResult;
    [Test]
    procedure ArraysAndFirstLast;
    [Test]
    procedure ChangesBetweenCheckAndAccessAreSilent;
    [Test]
    procedure CorrectCodeIsSilent;
    [Test]
    procedure FieldsRunStrictly;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Builtin,
  Rules.Builtin.Lists.NegativeCheck,
  Atlas.Tests.RuleAssert,
  Atlas.Tests.SourceText,
  Atlas.Common.Findings.Contract;

const
  cHeader = 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Classes, System.Generics.Collections, ' +
    'System.SysUtils;'#10'type'#10'  TFall = class'#10'    FListe: TStringList;'#10'    FDict: TDictionary<string, ' +
    'Integer>;'#10'    procedure Lade;'#10'    procedure Pruefe(AName: string);'#10'  end;'#10;

/// <summary>Unit mit der Routine Pruefe (Liste, Array, generische Liste, Wörterbuch) und den Anweisungen AStatements.
/// </summary>
function ListUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure Fuelle(AList: TStrings);'#10'begin'#10'end;'#10 +
    'procedure Pruefe(AList: TStringList; AItems: TArray<string>; AGen: TList<string>; ADict: TDictionary<string, ' +
    'Integer>; AName: string);'#10'var'#10'  mWert: string;'#10'  mZahl: Integer;'#10'begin'#10 + AStatements +
    'end;'#10'end.';
end;

/// <summary>Unit mit der Methode TFall.Pruefe und den Anweisungen AStatements.</summary>
function FieldUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure TFall.Lade;'#10'begin'#10'end;'#10'procedure TFall.Pruefe(AName: string);'#10 +
    'var'#10'  mWert: string;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TAccessAfterNegativeCheckRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Anzahl der Treffer in ASource.</summary>
function Count(const ASource: string): Integer;
begin
  Result := TRuleAssert.FindingCount(TAccessAfterNegativeCheckRule.Create, ASource);
end;

/// <summary>Zeile (ab 0) der ersten Stelle von ASnippet in ASource.</summary>
function LineOf(const ASource, ASnippet: string): Integer;
begin
  Result := TTestSource.LineOf(ASource, ASnippet);
end;

{ TAccessAfterNegativeCheckTests }

procedure TAccessAfterNegativeCheckTests.IssueExamples;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := ListUnit('  if AList.Count = 0 then'#10'    mWert := AList[0]'#10'  else'#10'    mWert := '''';'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(IntToStr(LineOf(mSource, 'mWert := AList[0]')) + ': AList[0] greift in dem Zweig zu, in dem ' +
    'AList.Count = 0 gilt (Zeile ' + IntToStr(LineOf(mSource, 'if AList.Count = 0') + 1) + '). Löst ' +
    'EStringListError aus.', Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mSource := ListUnit('  if ADict.ContainsKey(AName) then'#10'    ADict.Add(AName, 1);'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(IntToStr(LineOf(mSource, 'ADict.Add')) + ': ADict.Add(AName, 1) fügt einen Schlüssel hinzu, der ' +
    'in dem Zweig schon da ist, in dem ADict.ContainsKey(AName) gilt (Zeile ' +
    IntToStr(LineOf(mSource, 'if ADict') + 1) + '). Löst EListError (doppelter Schlüssel) aus.', Messages(mFound));
  mSource := ListUnit('  if not ADict.ContainsKey(AName) then'#10'    mZahl := ADict[AName];'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(IntToStr(LineOf(mSource, 'mZahl := ADict')) + ': ADict[AName] liest einen Schlüssel, der in dem ' +
    'Zweig fehlt, in dem not (ADict.ContainsKey(AName)) gilt (Zeile ' + IntToStr(LineOf(mSource, 'if not') + 1) +
    '). Löst EListError (Schlüssel nicht gefunden) aus.', Messages(mFound));
  mFound := nil;
end;

procedure TAccessAfterNegativeCheckTests.EveryProofOfEmptiness;
begin
  // Count = 0, < 1, <= 0, 0 = Count, Length(A) = 0, A = nil, IsEmpty, not (Count > 0), not (Count <> 0), Count <> 0 im else.
  Assert.AreEqual(1, Count(ListUnit('  if AList.Count < 1 then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if AList.Count <= 0 then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if 0 = AList.Count then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if Length(AItems) = 0 then'#10'    mWert := AItems[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if AItems = nil then'#10'    mWert := AItems[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if not (AList.Count > 0) then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if not (AList.Count <> 0) then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if AList.Count > 0 then'#10'    mZahl := 0'#10'  else'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if (AName = '''') and (AList.Count = 0) then'#10'    mWert := AList[0];'#10)));
end;

procedure TAccessAfterNegativeCheckTests.ElseBranchAndEarlyExit;
begin
  // Hinter einem then-Zweig mit Exit läuft der Rest nur bei der Gegenbedingung.
  Assert.AreEqual(1, Count(ListUnit('  if AList.Count > 0 then'#10'    Exit;'#10'  mWert := AList[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if AList.Count > 0 then'#10'    raise Exception.Create(''x'');'#10 +
    '  mWert := AList.Strings[0];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if AList.Count = 0 then'#10'    mZahl := 1'#10'  else'#10'    Exit;'#10 +
    '  mWert := AList[0];'#10)));
  // Ohne Exit im Zweig gilt nichts dahinter.
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count > 0 then'#10'    mZahl := 1;'#10'  mWert := AList[0];'#10)));
end;

procedure TAccessAfterNegativeCheckTests.WhileLoopBody;
begin
  Assert.AreEqual(1, Count(ListUnit('  while AList.Count = 0 do'#10'  begin'#10'    mWert := AList[0];'#10'  end;'#10)));
end;

procedure TAccessAfterNegativeCheckTests.ShortCircuitOperators;
begin
  // (A = 0) and (A[0] ...) meldet, (A = 0) or (A[0] ...) ist richtig.
  Assert.AreEqual(1, Count(ListUnit('  if (AList.Count = 0) and (AList[0] = '''') then'#10'    Exit;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if (AList.Count = 0) or (AList[0] = '''') then'#10'    Exit;'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if (AList.Count > 0) or (AList[0] = '''') then'#10'    Exit;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if (AList.Count > 0) and (AList[0] = '''') then'#10'    Exit;'#10)));
end;

procedure TAccessAfterNegativeCheckTests.DictionaryKeys;
begin
  // TryGetValue, Lesen über Items, im else-Zweig des Gegenteils.
  Assert.AreEqual(1, Count(ListUnit('  if not ADict.TryGetValue(AName, mZahl) then'#10'    mZahl := ADict.Items[AName];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  if ADict.ContainsKey(AName) then'#10'    mZahl := 1'#10'  else'#10 +
    '    mZahl := ADict[AName];'#10)));
  // Der Schlüssel, der fehlt, darf geschrieben werden; TryAdd und AddOrSetValue sind richtig.
  Assert.AreEqual(0, Count(ListUnit('  if not ADict.ContainsKey(AName) then'#10'    ADict[AName] := 1;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if ADict.ContainsKey(AName) then'#10'    ADict.AddOrSetValue(AName, 1);'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if ADict.ContainsKey(AName) then'#10'    ADict.TryAdd(AName, 1);'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if not ADict.ContainsKey(AName) then'#10'    ADict.Add(AName, 1);'#10)));
  // Ein anderer Schlüssel.
  Assert.AreEqual(0, Count(ListUnit('  if ADict.ContainsKey(AName) then'#10'    ADict.Add(AName + ''x'', 1);'#10)));
end;

procedure TAccessAfterNegativeCheckTests.SearchWithoutResult;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ListUnit('  if AList.IndexOf(AName) < 0 then'#10'    AList.Delete(AList.IndexOf(AName));'#10 +
    '  if AGen.IndexOf(AName) = -1 then'#10'    mWert := AGen[AGen.IndexOf(AName)];'#10));
  Assert.AreEqual(2, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('AList.Delete(AList.IndexOf(AName)) nimmt den Index -1', Messages(mFound)) > 0, Messages(mFound));
  mFound := nil;
  // Gefunden, anderer Name, mit Variable (nicht dasselbe Ausdruck).
  Assert.AreEqual(0, Count(ListUnit('  if AList.IndexOf(AName) >= 0 then'#10'    AList.Delete(AList.IndexOf(AName));'#10 +
    '  if AList.IndexOf(AName) < 0 then'#10'    AList.Delete(AList.IndexOf(mWert));'#10)));
end;

procedure TAccessAfterNegativeCheckTests.ArraysAndFirstLast;
begin
  Assert.AreEqual(2, Count(ListUnit('  if AGen.Count = 0 then'#10'  begin'#10'    mWert := AGen.First;'#10 +
    '    mWert := AGen.Last;'#10'  end;'#10)));
end;

procedure TAccessAfterNegativeCheckTests.ChangesBetweenCheckAndAccessAreSilent;
begin
  // Add davor, Aufruf mit der Liste, Zuweisung, Clear, Sorted, eine andere Liste, Verzweigung mit Add.
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count = 0 then'#10'  begin'#10'    AList.Add(''Kopf'');'#10 +
    '    mWert := AList[0];'#10'  end;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count = 0 then'#10'  begin'#10'    Fuelle(AList);'#10 +
    '    mWert := AList[0];'#10'  end;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count = 0 then'#10'  begin'#10'    AList := TStringList.Create;'#10 +
    '    mWert := AList[0];'#10'  end;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count = 0 then'#10'  begin'#10'    if AName <> '''' then'#10 +
    '      AList.Add(AName);'#10'    mWert := AList[0];'#10'  end;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count = 0 then'#10'  begin'#10'    AList.Insert(0, ''x'');'#10 +
    '    mWert := AList[0];'#10'  end;'#10)));
  // Ein Schlüssel, der zwischendurch hinzukommt.
  Assert.AreEqual(0, Count(ListUnit('  if not ADict.ContainsKey(AName) then'#10'  begin'#10'    ADict.Add(AName, 1);'#10 +
    '    mZahl := ADict[AName];'#10'  end;'#10)));
end;

procedure TAccessAfterNegativeCheckTests.CorrectCodeIsSilent;
begin
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count = 0 then'#10'    mWert := '''''#10'  else'#10 +
    '    mWert := AList[0];'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count > 0 then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if AList.Count = 0 then'#10'    Exit;'#10'  mWert := AList[0];'#10)));
  Assert.AreEqual(0, Count(ListUnit('  if not ADict.ContainsKey(AName) then'#10'    Exit;'#10'  mZahl := ADict[AName];'#10)));
end;

procedure TAccessAfterNegativeCheckTests.FieldsRunStrictly;
begin
  Assert.AreEqual(1, Count(FieldUnit('  if FListe.Count = 0 then'#10'    mWert := FListe[0];'#10)));
  // Der Aufruf einer eigenen Methode kann das Feld ändern.
  Assert.AreEqual(0, Count(FieldUnit('  if FListe.Count = 0 then'#10'  begin'#10'    Lade;'#10 +
    '    mWert := FListe[0];'#10'  end;'#10)));
  Assert.AreEqual(1, Count(FieldUnit('  if FDict.ContainsKey(AName) then'#10'    FDict.Add(AName, 1);'#10)));
end;

procedure TAccessAfterNegativeCheckTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cAccessAfterNegativeCheckRuleId);
  end;
  Assert.IsTrue(mFound);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cAccessAfterNegativeCheckRuleId));
end;

initialization
  TDUnitX.RegisterTestFixture(TAccessAfterNegativeCheckTests);

end.
