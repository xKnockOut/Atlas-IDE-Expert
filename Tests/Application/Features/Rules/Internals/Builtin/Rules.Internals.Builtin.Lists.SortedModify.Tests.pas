unit Rules.Internals.Builtin.Lists.SortedModify.Tests;

// Tests der Regel sorted-list-modify (#3389): das Beispiel aus dem Issue mit Korrektur, Sorted := True und der Konstruktor
// Create(Duplicates, True, …), alle Änderungen (Insert, InsertObject, Move, Exchange, Strings[I] :=, [I] :=), das zweite Add
// bei dupError, THashedStringList, Felder und die Gegenbeispiele (Sorted := False, Aufruf mit der Liste, Zuweisung, Objects,
// Lesen, eigene Ableitung, Verzweigung mit Sorted := False).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSortedListModifyTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure SortedByConstructor;
    [Test]
    procedure EveryModification;
    [Test]
    procedure ReadingAndObjectsAreFine;
    [Test]
    procedure DuplicatesWithDupError;
    [Test]
    procedure HashedStringListsAndFields;
    [Test]
    procedure UnknownStateIsSilent;
    [Test]
    procedure BranchesKeepTheState;
    [Test]
    procedure RuleIsRegistered;
    /// <summary>#4622: Values[Name] := … schreibt wie Strings[I] := …, der leere Wert löscht nur.</summary>
    [Test]
    procedure WritingValuesIsReported;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Lists.SortedModify,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cHeader = 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Classes, System.IniFiles;'#10'type'#10 +
    '  TEigen = class(TStringList)'#10'    procedure Insert(AIndex: Integer; const S: string); override;'#10 +
    '  end;'#10'  TFall = class'#10'    FListe: TStringList;'#10'    procedure Lade;'#10'    procedure Pruefe;'#10 +
    '  end;'#10;

/// <summary>Unit mit der Routine Pruefe (lokale Listen mUnits, mHashed, mEigen) und den Anweisungen AStatements.</summary>
function ListUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure Sortiere(AList: TStringList);'#10'begin'#10'end;'#10'procedure Pruefe(AName: string);'#10 +
    'var'#10'  mUnits: TStringList;'#10'  mAndere: TStringList;'#10'  mHashed: THashedStringList;'#10 +
    '  mEigen: TEigen;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

/// <summary>Unit mit der Methode TFall.Pruefe (Feld FListe) und den Anweisungen AStatements.</summary>
function FieldUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure TFall.Lade;'#10'begin'#10'end;'#10'procedure TFall.Pruefe;'#10'begin'#10 + AStatements +
    'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TSortedListModifyRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Anzahl der Treffer in ASource.</summary>
function Count(const ASource: string): Integer;
begin
  Result := TRuleAssert.FindingCount(TSortedListModifyRule.Create, ASource);
end;

{ TSortedListModifyTests }

procedure TSortedListModifyTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10'  mUnits.Add(''System.Classes'');'#10 +
    '  mUnits.Insert(0, ''System.SysUtils'');'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('mUnits ist sortiert (Zeile 26); Insert löst EStringListError aus (Operation not allowed on sorted ' +
    'list). Verwenden Sie Add oder setzen Sie vorher Sorted := False.', Messages(mFound)) > 0, Messages(mFound));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsFalse(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(StringReplace(mSource, 'mUnits.Insert(0, ''System.SysUtils'')', 'mUnits.Add(''System.SysUtils'')', []),
    mFixed);
  Assert.AreEqual(0, Count(mFixed));
  mFound := nil;
end;

procedure TSortedListModifyTests.SortedByConstructor;
begin
  Assert.AreEqual(1, Count(ListUnit('  mUnits := TStringList.Create(dupIgnore, True, False);'#10 +
    '  mUnits.Insert(0, ''x'');'#10)));
  // Nicht sortiert (zweites Argument False) oder anderer Konstruktor.
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create(dupIgnore, False, False);'#10 +
    '  mUnits.Insert(0, ''x'');'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Insert(0, ''x'');'#10)));
end;

procedure TSortedListModifyTests.EveryModification;
const
  cSorted = '  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10'  mUnits.Add(''b'');'#10'  mUnits.Add(''c'');'#10;
var
  mFound: TArray<TRuleFinding>;
begin
  Assert.AreEqual(1, Count(ListUnit(cSorted + '  mUnits.InsertObject(0, ''a'', nil);'#10)));
  Assert.AreEqual(1, Count(ListUnit(cSorted + '  mUnits.Move(0, 1);'#10)));
  Assert.AreEqual(1, Count(ListUnit(cSorted + '  mUnits.Exchange(0, 1);'#10)));
  Assert.AreEqual(1, Count(ListUnit(cSorted + '  mUnits[0] := ''a'';'#10)));
  Assert.AreEqual(1, Count(ListUnit(cSorted + '  mUnits.Strings[0] := ''a'';'#10)));
  // Mehrere Änderungen: jede wird gemeldet.
  Assert.AreEqual(2, Count(ListUnit(cSorted + '  mUnits.Insert(0, ''a'');'#10'  mUnits.Move(0, 1);'#10)));
  // InsertObject bekommt AddObject, Move und Exchange keine Korrektur.
  mFound := Findings(ListUnit(cSorted + '  mUnits.InsertObject(0, ''a'', nil);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFound := Findings(ListUnit(cSorted + '  mUnits.Move(0, 1);'#10));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TSortedListModifyTests.ReadingAndObjectsAreFine;
const
  cSorted = '  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10'  mUnits.Add(''b'');'#10;
begin
  Assert.AreEqual(0, Count(ListUnit(cSorted + '  AName := mUnits[0];'#10'  AName := mUnits.Strings[0];'#10)));
  Assert.AreEqual(0, Count(ListUnit(cSorted + '  mUnits.Objects[0] := nil;'#10)));
  Assert.AreEqual(0, Count(ListUnit(cSorted + '  mUnits.AddObject(''a'', nil);'#10'  mUnits.Delete(0);'#10 +
    '  mUnits.Clear;'#10)));
  Assert.AreEqual(0, Count(ListUnit(cSorted + '  if mUnits.IndexOf(AName) >= 0 then'#10'    mUnits.Delete(0);'#10)));
  // Ohne Sorted ist Insert erlaubt.
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Add(''b'');'#10 +
    '  mUnits.Insert(0, ''a'');'#10)));
end;

procedure TSortedListModifyTests.DuplicatesWithDupError;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Duplicates := dupError;'#10 +
    '  mUnits.Sorted := True;'#10'  mUnits.Add(''a'');'#10'  mUnits.Add(''a'');'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('mUnits ist sortiert und erlaubt keine Duplikate (Zeile 27); das zweite Add von ''a'' löst ' +
    'EStringListError aus', Messages(mFound)) > 0, Messages(mFound));
  // dupError nach Sorted, aus dem Konstruktor.
  Assert.AreEqual(1, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  mUnits.Duplicates := dupError;'#10'  mUnits.Add(''a'');'#10'  mUnits.Add(''a'');'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mUnits := TStringList.Create(dupError, True, False);'#10'  mUnits.Add(''a'');'#10 +
    '  mUnits.Add(''a'');'#10)));
  // Vorgabe dupIgnore, dupAccept, verschiedene Werte, Delete dazwischen, Wert aus einer Variablen.
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  mUnits.Add(''a'');'#10'  mUnits.Add(''a'');'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create(dupAccept, True, False);'#10'  mUnits.Add(''a'');'#10 +
    '  mUnits.Add(''a'');'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create(dupError, True, False);'#10'  mUnits.Add(''a'');'#10 +
    '  mUnits.Add(''b'');'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create(dupError, True, False);'#10'  mUnits.Add(''a'');'#10 +
    '  mUnits.Delete(0);'#10'  mUnits.Add(''a'');'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create(dupError, True, False);'#10'  mUnits.Add(AName);'#10 +
    '  mUnits.Add(AName);'#10)));
  mFound := nil;
end;

procedure TSortedListModifyTests.HashedStringListsAndFields;
begin
  Assert.AreEqual(1, Count(ListUnit('  mHashed := THashedStringList.Create;'#10'  mHashed.Sorted := True;'#10 +
    '  mHashed.Insert(0, ''x'');'#10)));
  Assert.AreEqual(1, Count(FieldUnit('  FListe.Sorted := True;'#10'  FListe.Insert(0, ''x'');'#10)));
  // Ein Feld kann der Aufruf einer eigenen Methode ändern.
  Assert.AreEqual(0, Count(FieldUnit('  FListe.Sorted := True;'#10'  Lade;'#10'  FListe.Insert(0, ''x'');'#10)));
  // Eigene Ableitung (Insert kann überschrieben sein): still.
  Assert.AreEqual(0, Count(ListUnit('  mEigen := TEigen.Create;'#10'  mEigen.Sorted := True;'#10'  mEigen.Insert(0, ''x'');'#10)));
end;

procedure TSortedListModifyTests.UnknownStateIsSilent;
begin
  // Sorted := False, Aufruf mit der Liste, Zuweisung an eine andere Variable, Assign, Sort.
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  mUnits.Sorted := False;'#10'  mUnits.Insert(0, ''x'');'#10'  mUnits.Sorted := True;'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  Sortiere(mUnits);'#10'  mUnits.Insert(0, ''x'');'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  mAndere := mUnits;'#10'  mUnits.Insert(0, ''x'');'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  mUnits.Assign(mAndere);'#10'  mUnits.Insert(0, ''x'');'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  mUnits := mAndere;'#10'  mUnits.Insert(0, ''x'');'#10)));
end;

procedure TSortedListModifyTests.BranchesKeepTheState;
begin
  // Der Zweig mit Sorted := False beendet den Lauf, ein Zweig ohne Änderung nicht.
  Assert.AreEqual(0, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  if AName <> '''' then'#10'    mUnits.Sorted := False;'#10'  mUnits.Insert(0, ''x'');'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  if AName <> '''' then'#10'    mUnits.Insert(0, AName);'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10 +
    '  if AName <> '''' then'#10'    mAndere.Add(AName);'#10'  mUnits.Insert(0, ''x'');'#10)));
end;

procedure TSortedListModifyTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cSortedListModifyRuleId);
  end;
  Assert.IsTrue(mFound);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cSortedListModifyRuleId));
end;

procedure TSortedListModifyTests.WritingValuesIsReported;
const
  cSorted = '  mUnits := TStringList.Create;'#10'  mUnits.Sorted := True;'#10;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ListUnit(cSorted + '  mUnits.Values[''a''] := ''1'';'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), Messages(mFound));
  Assert.IsTrue(Pos('mUnits ist sortiert (Zeile 26); Values[Name] := löst EStringListError aus', mFound[0].Message) = 1,
    mFound[0].Message);
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  // Lesen und Löschen sind erlaubt; danach bleibt die Liste sortiert.
  Assert.AreEqual(0, Count(ListUnit(cSorted + '  AName := mUnits.Values[''a''];'#10)));
  Assert.AreEqual(0, Count(ListUnit(cSorted + '  mUnits.Values[''a''] := '''';'#10)));
  mFound := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TSortedListModifyTests);

end.
