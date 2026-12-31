unit Rules.Internals.Builtin.Performance.LinearLookup.Tests;

// Tests der Regel linear-lookup-in-loop (#3319): das Dedupe-Muster mit Contains und IndexOf auf TList<T>,
// TObjectList<T> und TStringList in for-in-, while- und verschachtelten Schleifen, mit Meldungstext; stille Fälle
// (sortierte TStringList, THashSet und TDictionary, feste Grenzen, Liste wächst nicht, andere Liste, außerhalb einer
// Schleife) und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinearLookupTests = class
  public
    [Test]
    procedure IssueExampleIsReported;
    [Test]
    procedure IndexOfAndOtherListTypes;
    [Test]
    procedure NestedLoopReportsInnerLookup;
    [Test]
    procedure SilentCases;
    [Test]
    procedure FixedBoundsAreSilent;
    [Test]
    procedure ListWithoutAddInLoopNotReported;
    [Test]
    procedure ReassignedListNotReported;
    [Test]
    procedure CountBoundedByConstantNotReported;
    [Test]
    procedure NamedConstantsBoundCount;
    [Test]
    procedure ElseBranchDoesNotBound;
    [Test]
    procedure GrowingListStillReported;
    [Test]
    procedure LoopIndexBoundedByConstantNotReported;
    [Test]
    procedure ReassignInRareBranchStillReported;
    [Test]
    procedure ReassignEachRoundNotReported;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Performance.LinearLookup,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

/// <summary>Unit mit den Variablen AVars und den Anweisungen AStatements in einer Routine.</summary>
function LoopUnit(const AVars, AStatements: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Generics.Collections, System.Classes;'#10 +
    'type'#10'  TArt = (aEins, aZwei, aDrei);'#10'  TFoo = class end;'#10 +
    'procedure Sammle(const AUnits: TArray<string>);'#10'var'#10'  mUnit: string;'#10'  mArt: TArt;'#10 + AVars +
    'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TLinearLookupInLoopRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

{ TLinearLookupTests }

procedure TLinearLookupTests.IssueExampleIsReported;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(LoopUnit('  mSeen: TList<string>;'#10,
    '  for mUnit in AUnits do'#10'  begin'#10'    if not mSeen.Contains(mUnit) then'#10'    begin'#10 +
    '      mSeen.Add(mUnit);'#10'    end;'#10'  end;'#10));
  Assert.AreEqual('16: mSeen.Contains sucht in jeder Runde linear durch mSeen, das in derselben Schleife wächst ' +
    '(quadratisch). Für Mengen THashSet<T> oder TDictionary, für Reihenfolge Liste und Menge zusammen.',
    Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TLinearLookupTests.IndexOfAndOtherListTypes;
begin
  // IndexOf < 0 mit TStringList, Contains mit TObjectList<T>, while-Schleife, Insert statt Add.
  Assert.AreEqual(3, Integer(Length(Findings(LoopUnit('  mNamen: TStringList;'#10'  mObjekte: TObjectList<TFoo>;'#10 +
    '  mFoo: TFoo;'#10'  mIndex: Integer;'#10,
    '  for mUnit in AUnits do'#10'    if mNamen.IndexOf(mUnit) < 0 then'#10'      mNamen.Add(mUnit);'#10 +
    '  mIndex := 0;'#10'  while mIndex < 5 do'#10'  begin'#10'    if not mObjekte.Contains(mFoo) then'#10 +
    '      mObjekte.Add(mFoo);'#10'    Inc(mIndex);'#10'  end;'#10 +
    '  for mUnit in AUnits do'#10'    if not mNamen.Contains(mUnit) then'#10'      mNamen.Insert(0, mUnit);'#10)))));
end;

procedure TLinearLookupTests.NestedLoopReportsInnerLookup;
begin
  // Die Liste wächst in der äußeren Schleife, die Suche steht in der inneren.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mZweite: Integer;'#10,
    '  for mUnit in AUnits do'#10'  begin'#10'    for mZweite := 0 to High(AUnits) do'#10 +
    '      if mSeen.Contains(AUnits[mZweite]) then'#10'        Break;'#10'    mSeen.Add(mUnit);'#10'  end;'#10)))));
end;

procedure TLinearLookupTests.SilentCases;
begin
  Assert.AreEqual('', Messages(Findings(LoopUnit('  mSorted: TStringList;'#10'  mSet: THashSet<string>;'#10 +
    '  mMap: TDictionary<string, Integer>;'#10'  mFest: TList<string>;'#10'  mAndere: TList<string>;'#10 +
    '  mLeer: TList<string>;'#10,
    // Sortiert gesetzt, Menge und Wörterbuch, Liste wächst nicht, andere Liste wächst, Suche außerhalb der Schleife.
    '  mSorted.Sorted := True;'#10'  for mUnit in AUnits do'#10'    if mSorted.IndexOf(mUnit) < 0 then'#10 +
    '      mSorted.Add(mUnit);'#10'  for mUnit in AUnits do'#10'    if not mSet.Contains(mUnit) then'#10 +
    '      mSet.Add(mUnit);'#10'  for mUnit in AUnits do'#10'    if not mMap.ContainsKey(mUnit) then'#10 +
    '      mMap.Add(mUnit, 1);'#10'  for mUnit in AUnits do'#10'    if mFest.Contains(mUnit) then'#10 +
    '      Exit;'#10'  for mUnit in AUnits do'#10'    if not mFest.Contains(mUnit) then'#10 +
    '      mAndere.Add(mUnit);'#10'  if mLeer.Contains(''x'') then'#10'    mLeer.Add(''x'');'#10))));
end;

procedure TLinearLookupTests.FixedBoundsAreSilent;
begin
  Assert.AreEqual('', Messages(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mZahl: Integer;'#10,
    // Feste Grenzen: Konstanten und Low/High eines Aufzählungstyps.
    '  for mZahl := 1 to 3 do'#10'    if not mSeen.Contains(''x'') then'#10'      mSeen.Add(''x'');'#10 +
    '  for mArt := Low(TArt) to High(TArt) do'#10'    if not mSeen.Contains(''y'') then'#10 +
    '      mSeen.Add(''y'');'#10))));
end;

procedure TLinearLookupTests.ListWithoutAddInLoopNotReported;
begin
  // Nur Delete und Remove in der Schleife, kein Add: die Liste wächst nicht.
  Assert.AreEqual('', Messages(Findings(LoopUnit('  mListe: TList<string>;'#10,
    '  for mUnit in AUnits do'#10'  begin'#10'    if mListe.IndexOf(mUnit) >= 0 then'#10 +
    '      mListe.Delete(mListe.IndexOf(mUnit));'#10'    mListe.Remove(mUnit);'#10'  end;'#10))));
end;

procedure TLinearLookupTests.ReassignedListNotReported;
begin
  // Jede Runde eine andere Liste: die Schleife füllt sie nicht über Runden hinweg.
  Assert.AreEqual('', Messages(Findings(LoopUnit('  mListe: TList<string>;'#10'  mAlle: TObjectList<TList<string>>;'#10,
    '  for mUnit in AUnits do'#10'  begin'#10'    mListe := mAlle[0];'#10'    if mListe.IndexOf(mUnit) >= 0 then'#10 +
    '      mListe.Delete(0)'#10'    else'#10'      mListe.Add(mUnit);'#10'  end;'#10))));
end;

procedure TLinearLookupTests.CountBoundedByConstantNotReported;
begin
  // Größe durch eine Konstante begrenzt: im selben Ausdruck, im umschließenden if und als Zähler.
  Assert.AreEqual('', Messages(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mZahl: Integer;'#10,
    '  for mUnit in AUnits do'#10'    if not mSeen.Contains(mUnit) and (mSeen.Count < 5) then'#10 +
    '      mSeen.Add(mUnit);'#10 +
    '  for mUnit in AUnits do'#10'    if mSeen.Count < 5 then'#10'      if not mSeen.Contains(mUnit) then'#10 +
    '        mSeen.Add(mUnit);'#10 +
    '  for mUnit in AUnits do'#10'    if (mSeen.Count <= 10) and not mSeen.Contains(mUnit) then'#10 +
    '      mSeen.Add(mUnit);'#10))));
end;

procedure TLinearLookupTests.NamedConstantsBoundCount;
const
  cUnit = 'unit Fall;'#10'interface'#10'type'#10'  TSammler = class'#10'  public'#10'    const cKlasse = 5;'#10 +
    '    procedure Sammle(const AUnits: TArray<string>);'#10'  end;'#10'implementation'#10'uses'#10 +
    '  System.Generics.Collections;'#10'const'#10'  cMax = 7;'#10 +
    'procedure TSammler.Sammle(const AUnits: TArray<string>);'#10'var'#10'  mUnit: string;'#10 +
    '  mSeen: TList<string>;'#10'begin'#10 +
    '  for mUnit in AUnits do'#10'    if (mSeen.Count < cMax) and not mSeen.Contains(mUnit) then'#10 +
    '      mSeen.Add(mUnit);'#10 +
    '  for mUnit in AUnits do'#10'    if (mSeen.Count < cKlasse) and not mSeen.Contains(mUnit) then'#10 +
    '      mSeen.Add(mUnit);'#10'end;'#10'end.';
begin
  Assert.AreEqual('', Messages(Findings(cUnit)));
end;

procedure TLinearLookupTests.ElseBranchDoesNotBound;
begin
  // Die Begrenzung gilt nur für Bedingung und then-Teil, nicht für den else-Teil.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10,
    '  for mUnit in AUnits do'#10'    if mSeen.Count < 5 then'#10'      mSeen.Add(mUnit)'#10'    else'#10 +
    '      if not mSeen.Contains(mUnit) then'#10'        mSeen.Add(mUnit);'#10)))));
end;

procedure TLinearLookupTests.GrowingListStillReported;
begin
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10,
    '  for mUnit in AUnits do'#10'    if not mSeen.Contains(mUnit) then'#10'      mSeen.Add(mUnit);'#10)))));
  // Ein Schleifenindex gegen eine Konstante begrenzt die Zahl der Adds nicht sicher.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mZahl: Integer;'#10,
    '  for mZahl := 0 to High(AUnits) do'#10'    if (mZahl < 1000000) and not mSeen.Contains(AUnits[mZahl]) then'#10 +
    '      mSeen.Add(AUnits[mZahl]);'#10)))));
  // Ein Zähler gegen eine andere Variable (keine Konstante) begrenzt nichts.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mGrenze: Integer;'#10,
    '  for mUnit in AUnits do'#10'    if (mSeen.Count < mGrenze) and not mSeen.Contains(mUnit) then'#10 +
    '      mSeen.Add(mUnit);'#10)))));
  // Eine Grenze in einem or-Glied begrenzt nichts: Der andere Zweig genügt allein.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mErzwingen: Boolean;'#10,
    '  for mUnit in AUnits do'#10'    if (mSeen.Count < 5) or mErzwingen then'#10 +
    '      if not mSeen.Contains(mUnit) then'#10'        mSeen.Add(mUnit);'#10)))));
end;

procedure TLinearLookupTests.LoopIndexBoundedByConstantNotReported;
const
  // Muster aus TAtlasMetricsProfile.TopMethods (#3869): Laufvariable gegen eine benannte Konstante, ein Add je Runde.
  cUnit = 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Generics.Collections;'#10'const'#10 +
    '  cTopCount = 5;'#10'procedure Sammle(const AOrder: TArray<Integer>);'#10'var'#10 +
    '  mList: TList<Integer>;'#10'  mIndex: Integer;'#10'begin'#10'  for mIndex := 0 to High(AOrder) do'#10 +
    '  begin'#10'    if mIndex < cTopCount then'#10'    begin'#10'      mList.Add(AOrder[mIndex]);'#10'    end;'#10 +
    '  end;'#10'  for mIndex := 0 to High(AOrder) do'#10'  begin'#10 +
    '    if (mIndex < cTopCount) and not mList.Contains(AOrder[mIndex]) then'#10'    begin'#10 +
    '      mList.Add(AOrder[mIndex]);'#10'    end;'#10'  end;'#10'end;'#10'end.';
begin
  Assert.AreEqual('', Messages(Findings(cUnit)));
  // Kleines Literal als Grenze der Laufvariablen, Grenze im umschließenden if.
  Assert.AreEqual('', Messages(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mZahl: Integer;'#10,
    '  for mZahl := 0 to High(AUnits) do'#10'    if mZahl < 10 then'#10 +
    '      if not mSeen.Contains(AUnits[mZahl]) then'#10'        mSeen.Add(AUnits[mZahl]);'#10))));
  // Zwei Adds je Runde: Die Laufvariable begrenzt die Größe nicht.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mZahl: Integer;'#10,
    '  for mZahl := 0 to High(AUnits) do'#10'    if (mZahl < 10) and not mSeen.Contains(AUnits[mZahl]) then'#10 +
    '    begin'#10'      mSeen.Add(AUnits[mZahl]);'#10'      mSeen.Add(mUnit);'#10'    end;'#10)))));
  // Benannte Konstante mit großem Wert begrenzt nichts.
  Assert.AreEqual(1, Integer(Length(Findings(StringReplace(cUnit, 'cTopCount = 5', 'cTopCount = 1000000', [])))));
  // Grenze nur in einem or-Glied: begrenzt nichts.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mZahl: Integer;'#10 +
    '  mAlle: Boolean;'#10,
    '  for mZahl := 0 to High(AUnits) do'#10'    if (mZahl < 10) or mAlle then'#10 +
    '      if not mSeen.Contains(AUnits[mZahl]) then'#10'        mSeen.Add(AUnits[mZahl]);'#10)))));
end;

procedure TLinearLookupTests.ReassignInRareBranchStillReported;
begin
  // Die Neuzuweisung läuft nur im seltenen Zweig; in den übrigen Runden wächst dieselbe Liste (#3869).
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mAndere: TList<string>;'#10 +
    '  mReset: Boolean;'#10,
    '  for mUnit in AUnits do'#10'  begin'#10'    if mReset then'#10'      mSeen := mAndere;'#10 +
    '    if not mSeen.Contains(mUnit) then'#10'      mSeen.Add(mUnit);'#10'  end;'#10)))));
  // Neuzuweisung in einer inneren Anweisung (while) zählt ebenfalls nicht als je Runde.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mAndere: TList<string>;'#10 +
    '  mReset: Boolean;'#10,
    '  for mUnit in AUnits do'#10'  begin'#10'    while mReset do'#10'      mSeen := mAndere;'#10 +
    '    if not mSeen.Contains(mUnit) then'#10'      mSeen.Add(mUnit);'#10'  end;'#10)))));
  // Rumpf ohne begin/end: Die Zuweisung im then-Teil ist ein Zweig, nicht je Runde.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mAndere: TList<string>;'#10 +
    '  mReset: Boolean;'#10,
    '  for mUnit in AUnits do'#10'    if mReset then'#10'      mSeen := mAndere'#10'    else'#10 +
    '      if not mSeen.Contains(mUnit) then'#10'        mSeen.Add(mUnit);'#10)))));
  // Neuzuweisung erst nach der Suche: Die Suche läuft vorher auf der gewachsenen Liste.
  Assert.AreEqual(1, Integer(Length(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mAndere: TList<string>;'#10,
    '  for mUnit in AUnits do'#10'  begin'#10'    if not mSeen.Contains(mUnit) then'#10'      mSeen.Add(mUnit);'#10 +
    '    mSeen := mAndere;'#10'  end;'#10)))));
end;

procedure TLinearLookupTests.ReassignEachRoundNotReported;
begin
  // Zuweisung auf oberster Ebene des Rumpfs vor der Suche: jede Runde eine andere Liste.
  Assert.AreEqual('', Messages(Findings(LoopUnit('  mSeen: TList<string>;'#10'  mAndere: TList<string>;'#10,
    '  for mUnit in AUnits do'#10'  begin'#10'    mSeen := mAndere;'#10 +
    '    if not mSeen.Contains(mUnit) then'#10'      mSeen.Add(mUnit);'#10'  end;'#10))));
end;

procedure TLinearLookupTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cLinearLookupInLoopRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TLinearLookupTests);

end.
