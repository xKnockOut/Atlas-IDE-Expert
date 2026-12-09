unit Rules.Builtin.Lists.BeyondKnownCount.Tests;

// Tests der Regel index-beyond-known-count (#3385): das Beispiel aus dem Issue mit Meldung, alle Listenarten (TStrings,
// TList, TList<T>, TObjectList<T>, dynamische Arrays), First/Last und jeder Index auf der sicher leeren Liste, Zählung
// durch Zweige und try-finally, Felder (streng) und alle Gegenbeispiele (Aufruf mit der Liste, Verzweigung, Schleife,
// Insert/Delete/Clear, Alias, with, Sorted, Erzeugen mit Argumenten, Bedingung mit Count, eingefangene Variable) und
// die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIndexBeyondKnownCountTests = class
  public
    [Test]
    procedure IssueExampleIsReported;
    [Test]
    procedure AllListKinds;
    [Test]
    procedure EmptyListReportsFirstLastAndAnyIndex;
    [Test]
    procedure CountingThroughBranchesAndTry;
    [Test]
    procedure FieldsRunStrictly;
    [Test]
    procedure UsesOfTheListEndTheCount;
    [Test]
    procedure CountGuardsAndInRangeAccessesAreSilent;
    [Test]
    procedure CaptureAndCreationWithArgumentsAreSilent;
    [Test]
    procedure ConditionalBranchesAreSilent;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Builtin,
  Rules.Builtin.Lists.BeyondKnownCount,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cHeader = 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  System.Classes, System.Generics.Collections, ' +
    'System.SysUtils;'#10'type'#10'  TFoo = class end;'#10'  TFall = class'#10'    FListe: TStringList;'#10 +
    '    procedure Lade;'#10'    procedure Fuelle;'#10'    procedure Aendere(AKey: string);'#10'  end;'#10;

/// <summary>Unit mit den lokalen Variablen AVars und den Anweisungen AStatements in der Routine Pruefe.</summary>
function ListUnit(const AVars, AStatements: string): string;
begin
  Result := cHeader + 'procedure Fuelle(AList: TStrings);'#10'begin'#10'end;'#10 +
    'procedure Pruefe(AKey: string; AIndex: Integer);'#10'var'#10'  mWert: string;'#10'  mZahl: Integer;'#10 + AVars +
    'begin'#10 + AStatements + 'end;'#10'end.';
end;

/// <summary>Unit mit der Methode TFall.Aendere und den Anweisungen AStatements.</summary>
function FieldUnit(const AStatements: string): string;
begin
  Result := cHeader + 'procedure TFall.Lade;'#10'begin'#10'end;'#10'procedure TFall.Fuelle;'#10'begin'#10'end;'#10 +
    'procedure TFall.Aendere(AKey: string);'#10'var'#10'  mWert: string;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TIndexBeyondKnownCountRule.Create, ASource, '', 'Fall.pas');
end;

function Messages(const AFound: TArray<TRuleFinding>): string;
begin
  Result := TRuleAssert.NumberedMessages(AFound, ' | ', 0);
end;

/// <summary>Anzahl der Treffer in ASource.</summary>
function Count(const ASource: string): Integer;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ASource);
  Result := Length(mFound);
  mFound := nil;
end;

/// <summary>Zeile (ab 0) der ersten Stelle von ASnippet in ASource.</summary>
function LineOf(const ASource, ASnippet: string): Integer;
var
  mPos, mIndex: Integer;
begin
  Result := 0;
  mPos := Pos(ASnippet, ASource);
  for mIndex := 1 to mPos - 1 do
  begin
    if ASource[mIndex] = #10 then
    begin
      Inc(Result);
    end;
  end;
end;

{ TIndexBeyondKnownCountTests }

procedure TIndexBeyondKnownCountTests.IssueExampleIsReported;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := ListUnit('  mList: TStrings;'#10,
    '  mList := TStringList.Create;'#10'  try'#10'    mList.Add(''123'');'#10'    mList.Add(''456'');'#10 +
    '    mList.Add(''789'');'#10'    if mList[3] = '''' then'#10'      Exit;'#10'  finally'#10'    mList.Free;'#10 +
    '  end;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(IntToStr(LineOf(mSource, 'if mList[3]')) + ': Index 3 liegt außerhalb: mList hat hier genau 3 ' +
    'Einträge (Zeilen ' + IntToStr(LineOf(mSource, 'mList := TStringList') + 1) + '–' +
    IntToStr(LineOf(mSource, '''789''') + 1) + '). Löst EStringListError aus.', Messages(mFound));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  mFound := nil;
end;

procedure TIndexBeyondKnownCountTests.AllListKinds;
begin
  // TList, TList<T>, TObjectList<T>.
  Assert.AreEqual(1, Count(ListUnit('  mListe: TList<string>;'#10,
    '  mListe := TList<string>.Create;'#10'  mListe.Add(''a'');'#10'  mWert := mListe[1];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mListe: TObjectList<TFoo>;'#10,
    '  mListe := TObjectList<TFoo>.Create(True);'#10'  mListe.Add(TFoo.Create);'#10'  mListe.Items[1] := nil;'#10)));
  // Eigenschaften mit Index: Strings, Objects, Names, ValueFromIndex.
  Assert.AreEqual(2, Count(ListUnit('  mListe: TStringList;'#10,
    '  mListe := TStringList.Create;'#10'  mListe.AddObject(''a'', nil);'#10'  mWert := mListe.Strings[1];'#10 +
    '  mListe.Objects[2] := nil;'#10)));
  // Dynamische Arrays: SetLength mit Konstante, Array-Literal, TArray<T>.Create.
  Assert.AreEqual(1, Count(ListUnit('  mFeld: TArray<Integer>;'#10,
    '  SetLength(mFeld, 3);'#10'  mZahl := mFeld[3];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mWerte: array of string;'#10,
    '  mWerte := [''a'', ''b''];'#10'  mWert := mWerte[2];'#10)));
  Assert.AreEqual(1, Count(ListUnit('  mDrei: TArray<string>;'#10,
    '  mDrei := TArray<string>.Create(''a'', ''b'', ''c'');'#10'  mWert := mDrei[3];'#10)));
end;

procedure TIndexBeyondKnownCountTests.EmptyListReportsFirstLastAndAnyIndex;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := ListUnit('  mListe: TList<string>;'#10'  mNamen: TStringList;'#10,
    '  mListe := TList<string>.Create;'#10'  mWert := mListe.First;'#10'  mWert := mListe.Last;'#10 +
    '  mNamen := TStringList.Create;'#10'  mWert := mNamen[AIndex];'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(IntToStr(LineOf(mSource, 'mListe.First')) + ': mListe.First greift zu, aber mListe ist hier leer ' +
    '(Zeile ' + IntToStr(LineOf(mSource, 'mListe := TList') + 1) + '). Löst EListError (bei generischen Listen ' +
    'EArgumentOutOfRangeException) aus. | ' + IntToStr(LineOf(mSource, 'mListe.Last')) + ': mListe.Last greift zu, ' +
    'aber mListe ist hier leer (Zeile ' + IntToStr(LineOf(mSource, 'mListe := TList') + 1) + '). Löst EListError (bei ' +
    'generischen Listen EArgumentOutOfRangeException) aus. | ' + IntToStr(LineOf(mSource, 'mNamen[AIndex]')) +
    ': mNamen[AIndex] greift zu, aber mNamen ist hier leer (Zeile ' + IntToStr(LineOf(mSource, 'mNamen := ') + 1) +
    '). Löst EStringListError aus.', Messages(mFound));
  mFound := nil;
  // Ein Add davor: First ist erlaubt.
  Assert.AreEqual(0, Count(ListUnit('  mListe: TList<string>;'#10,
    '  mListe := TList<string>.Create;'#10'  mListe.Add(''a'');'#10'  mWert := mListe.First;'#10)));
end;

procedure TIndexBeyondKnownCountTests.CountingThroughBranchesAndTry;
begin
  // Der Zugriff steht im Zweig eines if, das die Liste nicht verändert.
  Assert.AreEqual(1, Count(ListUnit('  mListe: TStringList;'#10,
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  if AKey = '''' then'#10'    mWert := mListe[1]'#10 +
    '  else'#10'    mWert := ''x'';'#10)));
  // In einem verschachtelten begin-end und hinter einem try-finally ohne die Liste.
  Assert.AreEqual(1, Count(ListUnit('  mListe: TStringList;'#10,
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  begin'#10'    mListe.Add(''b'');'#10'  end;'#10 +
    '  try'#10'    mWert := AKey;'#10'  finally'#10'    mZahl := 0;'#10'  end;'#10'  mWert := mListe[2];'#10)));
  // Das Erzeugen im try, die Zugriffe im selben Rumpf.
  Assert.AreEqual(1, Count(ListUnit('  mListe: TStringList;'#10,
    '  try'#10'    mListe := TStringList.Create;'#10'    mListe.Add(''a'');'#10'    mWert := mListe[1];'#10 +
    '  finally'#10'    mListe.Free;'#10'  end;'#10)));
end;

procedure TIndexBeyondKnownCountTests.FieldsRunStrictly;
begin
  // Ohne weitere Anweisung dazwischen zählt das Feld wie eine Variable.
  Assert.AreEqual(1, Count(FieldUnit('  FListe := TStringList.Create;'#10'  FListe.Add(''a'');'#10 +
    '  mWert := FListe[1];'#10)));
  Assert.AreEqual(1, Count(FieldUnit('  Self.FListe := TStringList.Create;'#10'  Self.FListe.Add(''a'');'#10 +
    '  mWert := Self.FListe[1];'#10)));
  // Ein Aufruf einer eigenen Methode dazwischen kann die Liste verändern.
  Assert.AreEqual(0, Count(FieldUnit('  FListe := TStringList.Create;'#10'  FListe.Add(''a'');'#10'  Fuelle;'#10 +
    '  mWert := FListe[1];'#10)));
  Assert.AreEqual(0, Count(FieldUnit('  FListe := TStringList.Create;'#10'  FListe.Add(''a'');'#10'  mWert := AKey;'#10 +
    '  mWert := FListe[1];'#10)));
  // Ein Aufruf im Argument des Add.
  Assert.AreEqual(0, Count(FieldUnit('  FListe := TStringList.Create;'#10'  FListe.Add(Format(''%s'', [AKey]));'#10 +
    '  mWert := FListe[1];'#10)));
end;

procedure TIndexBeyondKnownCountTests.UsesOfTheListEndTheCount;
begin
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10'  mAndere: TStringList;'#10,
    // Aufruf mit der Liste, Verzweigung mit Add, Schleife mit Add, Insert, Delete, Clear, Assign, AddStrings, Text.
    '  mListe := TStringList.Create;'#10'  mListe.Add(''1'');'#10'  Fuelle(mListe);'#10'  mWert := mListe[1];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Add(''1'');'#10'  if AKey <> '''' then'#10'    mListe.Add(''x'');'#10 +
    '  mWert := mListe[1];'#10 +
    '  mListe := TStringList.Create;'#10'  for mZahl := 1 to 3 do'#10'    mListe.Add(''x'');'#10'  mWert := mListe[3];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Insert(0, ''x'');'#10'  mWert := mListe[3];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Add(''1'');'#10'  mListe.Delete(0);'#10'  mWert := mListe[0];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Clear;'#10'  mWert := mListe[0];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Assign(mAndere);'#10'  mWert := mListe[0];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.AddStrings(mAndere);'#10'  mWert := mListe[0];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Text := ''a'';'#10'  mWert := mListe[0];'#10)));
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10'  mAndere: TStringList;'#10,
    // Zuweisung an eine andere Variable, with, Sorted, Aufruf einer lokalen Funktion mit der Liste als Ergebnis des Add.
    '  mListe := TStringList.Create;'#10'  mAndere := mListe;'#10'  mAndere.Add(''x'');'#10'  mWert := mListe[0];'#10 +
    '  mListe := TStringList.Create;'#10'  with mListe do'#10'    Add(''x'');'#10'  mWert := mListe[3];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Sorted := True;'#10'  mListe.Add(''a'');'#10'  mWert := mListe[3];'#10 +
    '  mListe := TStringList.Create;'#10'  mZahl := mListe.Add(''a'');'#10'  mWert := mListe[3];'#10)));
end;

procedure TIndexBeyondKnownCountTests.CountGuardsAndInRangeAccessesAreSilent;
begin
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10,
    // Zugriff im Bereich, Bedingung mit Count (Schutz), Zugriff vor dem letzten Add, Schleife über Count.
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  mListe.Add(''b'');'#10'  mWert := mListe[1];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  if mListe.Count > 1 then'#10 +
    '    mWert := mListe[1];'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  if (mListe.Count > 1) and (mListe[1] = '''') then'#10 +
    '    Exit;'#10 +
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  mWert := mListe[0];'#10'  mListe.Add(''b'');'#10 +
    '  mWert := mListe[1];'#10)));
  // Ein Index, der nicht konstant ist, auf einer Liste mit Einträgen.
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10,
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  mWert := mListe[AIndex];'#10)));
  // Ein Ende der Folge: Exit, Marke, raise.
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10,
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  if AKey = '''' then'#10'    Exit;'#10 +
    '  raise Exception.Create(''x'');'#10'  mWert := mListe[1];'#10)));
end;

procedure TIndexBeyondKnownCountTests.CaptureAndCreationWithArgumentsAreSilent;
begin
  // Eine anonyme Methode, die die Liste nennt, kann sie jederzeit verändern.
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10'  mProc: TProc;'#10,
    '  mListe := TStringList.Create;'#10'  mProc := procedure begin mListe.Add(''x'') end;'#10'  mProc;'#10 +
    '  mWert := mListe[0];'#10)));
  // Erzeugen mit Argumenten: Sortierung und Elemente sind nicht sicher.
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10'  mGenerisch: TList<string>;'#10'  mAndere: TList<string>;'#10,
    '  mListe := TStringList.Create(dupIgnore, True, False);'#10'  mListe.Add(''a'');'#10'  mWert := mListe[3];'#10 +
    '  mGenerisch := TList<string>.Create(mAndere);'#10'  mWert := mGenerisch[0];'#10)));
  // Ein Array mit Bereich im Literal, eine nicht konstante Länge, Length im Zugriff.
  Assert.AreEqual(0, Count(ListUnit('  mFeld: TArray<Integer>;'#10,
    '  SetLength(mFeld, mZahl);'#10'  mZahl := mFeld[3];'#10'  SetLength(mFeld, 3);'#10'  mZahl := Length(mFeld);'#10 +
    '  mZahl := mFeld[3];'#10)));
end;

procedure TIndexBeyondKnownCountTests.ConditionalBranchesAreSilent;
begin
  // Ein Add in einem {$IFDEF}-Zweig: Die Anzahl hängt von der Übersetzung ab.
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10,
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'{$IFDEF EXTRA}'#10'  mListe.Add(''b'');'#10 +
    '{$ENDIF}'#10'  mWert := mListe[2];'#10)));
  // Der Zugriff im Zweig, die Liste davor.
  Assert.AreEqual(0, Count(ListUnit('  mListe: TStringList;'#10,
    '  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'{$IFDEF EXTRA}'#10'  mWert := mListe[1];'#10 +
    '{$ENDIF}'#10)));
  // Alles im selben Zweig: der Fall ist sicher.
  Assert.AreEqual(1, Count(ListUnit('  mListe: TStringList;'#10,
    '{$IFDEF EXTRA}'#10'  mListe := TStringList.Create;'#10'  mListe.Add(''a'');'#10'  mWert := mListe[1];'#10 +
    '{$ENDIF}'#10)));
end;

procedure TIndexBeyondKnownCountTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cIndexBeyondKnownCountRuleId);
  end;
  Assert.IsTrue(mFound);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cIndexBeyondKnownCountRuleId));
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexBeyondKnownCountTests);

end.
