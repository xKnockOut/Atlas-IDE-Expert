unit Rules.Internals.Builtin.Lists.Facts.Tests;

// Tests der Beweise aus Bedingungen (#3387, Rules.Internals.Builtin.Lists.Facts): Eine Probe-Regel meldet jeden
// Zugriff, der zu einem Beweis passt, mit Art, Liste, Schlüssel, Bedingung, Zeile und Strenge des Beweises. So sieht
// man, welche Bedingung was beweist (Count, Length, nil, IsEmpty, ContainsKey, TryGetValue, IndexOf, not, else, Exit),
// dass unbekannte Typen nichts beweisen und dass Felder streng laufen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TListFactsTests = class
  public
    [Test]
    procedure EmptinessIsProvedByCounts;
    [Test]
    procedure EmptinessIsProvedByNilAndIsEmpty;
    [Test]
    procedure KeysAreProvedByContainsKeyAndTryGetValue;
    [Test]
    procedure SearchWithoutResultIsProvedByIndexOf;
    [Test]
    procedure NegationAndElseBranchFlipTheProof;
    [Test]
    procedure ConstantOnTheLeftSideCounts;
    [Test]
    procedure EarlyExitProvesTheOtherCase;
    [Test]
    procedure UnknownTypesAndOpenConditionsProveNothing;
    [Test]
    procedure FieldsAreProvedStrictly;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.Lists.Shared,
  Rules.Internals.Builtin.Lists.Facts,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Tests.RuleAssert;

const
  cHeader = 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Classes, System.Generics.Collections, ' +
    'System.SysUtils;'#10'type'#10'  TFall = class'#10'    FListe: TStringList;'#10'    FDict: TDictionary<string, ' +
    'Integer>;'#10'    procedure Pruefe(AName: string);'#10'  end;'#10'  TEigen = class'#10'    Count: Integer;'#10 +
    '  end;'#10;
  cKinds: array[TFactKind] of string = ('empty', 'absent', 'present', 'noindex');
  cListKinds: array[TListKind] of string = ('none', 'strings', 'items', 'array', 'dictionary');

type
  /// <summary>Meldet jeden Zugriff im bewiesenen Zweig mit allem, was der Beweis weiß.</summary>
  TFactProbe = class(TFactRun)
  protected
    procedure Breach(const AFact: TFact; AAccess: TSyntaxNode); override;
  end;

  TFactProbeRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

{ TFactProbe }

procedure TFactProbe.Breach(const AFact: TFact; AAccess: TSyntaxNode);
var
  mStrict: string;
begin
  mStrict := 'lax';
  if AFact.IsStrict then
  begin
    mStrict := 'strict';
  end;
  FReport.Add(TTextRange.Create(AAccess.StartPos, AAccess.EndPos), Format('%s %s %s [%s] [%s] line %d %s',
    [cKinds[AFact.Kind], cListKinds[AFact.ListKind], AFact.Name, AFact.Needle, AFact.Condition, AFact.Line + 1,
    mStrict]), TRuleConfidence.High, []);
end;

{ TFactProbeRule }

function TFactProbeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('probe-facts', TRuleSeverity.Error, 'Probe');
end;

procedure TFactProbeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mProbe: TFactProbe;
begin
  mProbe := TFactProbe.Create(AContext, AReport);
  try
    mProbe.Run;
  finally
    mProbe.Free;
  end;
end;

/// <summary>Unit mit der Routine Pruefe (Liste, Array, generische Liste, Wörterbuch, eigene Klasse) und den Anweisungen
/// AStatements.</summary>
function ListUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure Pruefe(AList: TStringList; AItems: TArray<string>; AGen: TList<string>; ADict: ' +
    'TDictionary<string, Integer>; AEigen: TEigen; AName: string);'#10'var'#10'  mWert: string;'#10'  mZahl: ' +
    'Integer;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

/// <summary>Was die Probe in ASource meldet, eine Zeile je Zugriff.</summary>
function Proofs(const ASource: string): string;
begin
  Result := TRuleAssert.NumberedMessages(TRuleAssert.Findings(TFactProbeRule.Create, ASource, '', 'Fall.pas'), #10, 0);
end;

{ TListFactsTests }

procedure TListFactsTests.EmptinessIsProvedByCounts;
begin
  Assert.IsTrue(Pos('empty strings AList [] [AList.Count = 0] line ', Proofs(ListUnit('  if AList.Count = 0 then'#10 +
    '    mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('[AList.Count < 1]', Proofs(ListUnit('  if AList.Count < 1 then'#10'    mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('[AList.Count <= 0]', Proofs(ListUnit('  if AList.Count <= 0 then'#10'    mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('empty items AGen', Proofs(ListUnit('  if AGen.Count = 0 then'#10'    mWert := AGen[0];'#10))) > 0);
  Assert.IsTrue(Pos('empty array AItems', Proofs(ListUnit('  if Length(AItems) = 0 then'#10'    mWert := AItems[0];'#10))) > 0);
  // Count > 0 und Count <= 1 beweisen keine Leere.
  Assert.AreEqual('', Proofs(ListUnit('  if AList.Count > 0 then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual('', Proofs(ListUnit('  if AList.Count <= 1 then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual('', Proofs(ListUnit('  if AList.Count = 1 then'#10'    mWert := AList[0];'#10)));
end;

procedure TListFactsTests.EmptinessIsProvedByNilAndIsEmpty;
begin
  Assert.IsTrue(Pos('empty array AItems [] [AItems = nil]',
    Proofs(ListUnit('  if AItems = nil then'#10'    mWert := AItems[0];'#10))) > 0);
  Assert.IsTrue(Pos('empty strings AList [] [AList.IsEmpty]',
    Proofs(ListUnit('  if AList.IsEmpty then'#10'    mWert := AList[0];'#10))) > 0);
  // Eine Liste, die nicht nil ist, ist nicht leer.
  Assert.AreEqual('', Proofs(ListUnit('  if AList = nil then'#10'    mWert := AList[0];'#10)));
end;

procedure TListFactsTests.KeysAreProvedByContainsKeyAndTryGetValue;
begin
  Assert.IsTrue(Pos('absent dictionary ADict [AName] [not (ADict.ContainsKey(AName))]',
    Proofs(ListUnit('  if not ADict.ContainsKey(AName) then'#10'    mZahl := ADict[AName];'#10))) > 0);
  Assert.IsTrue(Pos('present dictionary ADict [AName] [ADict.ContainsKey(AName)]',
    Proofs(ListUnit('  if ADict.ContainsKey(AName) then'#10'    ADict.Add(AName, 1);'#10))) > 0);
  Assert.IsTrue(Pos('absent dictionary ADict [AName] [not (ADict.TryGetValue(AName, mZahl))]',
    Proofs(ListUnit('  if not ADict.TryGetValue(AName, mZahl) then'#10'    mZahl := ADict[AName];'#10))) > 0);
  // Ein Schlüssel mit Aufruf ist nicht zweimal derselbe.
  Assert.AreEqual('', Proofs(ListUnit('  if not ADict.ContainsKey(Trim(AName)) then'#10 +
    '    mZahl := ADict[Trim(AName)];'#10)));
end;

procedure TListFactsTests.SearchWithoutResultIsProvedByIndexOf;
begin
  Assert.IsTrue(Pos('noindex strings AList [AList.IndexOf(AName)] [AList.IndexOf(AName) < 0]',
    Proofs(ListUnit('  if AList.IndexOf(AName) < 0 then'#10'    AList.Delete(AList.IndexOf(AName));'#10))) > 0);
  Assert.IsTrue(Pos('[AGen.IndexOf(AName) = -1]',
    Proofs(ListUnit('  if AGen.IndexOf(AName) = -1 then'#10'    mWert := AGen[AGen.IndexOf(AName)];'#10))) > 0);
  Assert.IsTrue(Pos('[AGen.IndexOf(AName) <= -1]',
    Proofs(ListUnit('  if AGen.IndexOf(AName) <= -1 then'#10'    mWert := AGen[AGen.IndexOf(AName)];'#10))) > 0);
  // Gefunden (>= 0) beweist nichts für den Zweig.
  Assert.AreEqual('', Proofs(ListUnit('  if AList.IndexOf(AName) >= 0 then'#10 +
    '    AList.Delete(AList.IndexOf(AName));'#10)));
end;

procedure TListFactsTests.NegationAndElseBranchFlipTheProof;
begin
  Assert.IsTrue(Pos('[not (AList.Count > 0)]', Proofs(ListUnit('  if not (AList.Count > 0) then'#10 +
    '    mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('[not (AList.Count > 0)]', Proofs(ListUnit('  if AList.Count > 0 then'#10'    mWert := ''x'''#10 +
    '  else'#10'    mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('present dictionary', Proofs(ListUnit('  if not ADict.ContainsKey(AName) then'#10 +
    '    mZahl := 0'#10'  else'#10'    ADict.Add(AName, 1);'#10))) > 0);
  // Mit and (wahr) und or (falsch) stehen beide Seiten fest.
  Assert.IsTrue(Pos('[AList.Count = 0]', Proofs(ListUnit('  if (AList.Count = 0) and (AName <> '''') then'#10 +
    '    mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('[not (AList.Count > 0)]', Proofs(ListUnit('  if (AList.Count > 0) or (AName <> '''') then'#10 +
    '    mWert := ''x'''#10'  else'#10'    mWert := AList[0];'#10))) > 0);
  // Mit or (wahr) und and (falsch) weiß man nicht, welche Seite gilt.
  Assert.AreEqual('', Proofs(ListUnit('  if (AList.Count = 0) or (AName = '''') then'#10'    mWert := AList[0];'#10)));
end;

procedure TListFactsTests.ConstantOnTheLeftSideCounts;
begin
  Assert.IsTrue(Pos('[0 = AList.Count]', Proofs(ListUnit('  if 0 = AList.Count then'#10'    mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('[1 > AList.Count]', Proofs(ListUnit('  if 1 > AList.Count then'#10'    mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('[0 >= AList.Count]', Proofs(ListUnit('  if 0 >= AList.Count then'#10'    mWert := AList[0];'#10))) > 0);
  Assert.AreEqual('', Proofs(ListUnit('  if 0 < AList.Count then'#10'    mWert := AList[0];'#10)));
end;

procedure TListFactsTests.EarlyExitProvesTheOtherCase;
begin
  // Ein Zweig, der immer endet: Hinter dem if gilt das Gegenteil seiner Bedingung.
  Assert.IsTrue(Pos('[not (AList.Count > 0)]', Proofs(ListUnit('  if AList.Count > 0 then'#10'    Exit;'#10 +
    '  mWert := AList[0];'#10))) > 0);
  Assert.IsTrue(Pos('present dictionary', Proofs(ListUnit('  if not ADict.ContainsKey(AName) then'#10'    Exit;'#10 +
    '  ADict.Add(AName, 1);'#10))) > 0);
  Assert.AreEqual('', Proofs(ListUnit('  if AList.Count = 0 then'#10'    Exit;'#10'  mWert := AList[0];'#10)));
end;

procedure TListFactsTests.UnknownTypesAndOpenConditionsProveNothing;
begin
  // Eine eigene Klasse mit Count: kein Beweis; eine Bedingung ohne Konstante und ohne Schlüssel ebenfalls.
  Assert.AreEqual('', Proofs(ListUnit('  if AEigen.Count = 0 then'#10'    mZahl := AEigen.Count;'#10)));
  Assert.AreEqual('', Proofs(ListUnit('  if AList.Count = mZahl then'#10'    mWert := AList[0];'#10)));
  Assert.AreEqual('', Proofs(ListUnit('  if AName = '''' then'#10'    mWert := AList[0];'#10)));
end;

procedure TListFactsTests.FieldsAreProvedStrictly;
begin
  Assert.IsTrue(Pos('empty strings FListe [] [FListe.Count = 0] line', Proofs(cHeader +
    'procedure TFall.Pruefe(AName: string);'#10'var'#10'  mWert: string;'#10'begin'#10 +
    '  if FListe.Count = 0 then'#10'    mWert := FListe[0];'#10'end;'#10'end.')) > 0);
  Assert.IsTrue(Pos('strict', Proofs(cHeader + 'procedure TFall.Pruefe(AName: string);'#10'var'#10 +
    '  mWert: string;'#10'begin'#10'  if FListe.Count = 0 then'#10'    mWert := FListe[0];'#10'end;'#10'end.')) > 0);
  Assert.IsTrue(Pos('lax', Proofs(ListUnit('  if AList.Count = 0 then'#10'    mWert := AList[0];'#10))) > 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TListFactsTests);

end.
