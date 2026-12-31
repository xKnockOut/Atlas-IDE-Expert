unit Editing.Internals.TestDrafts.Tests;

// Tests für den Entwurf eines Testfalls (#1226): Methode an der Zeile finden,
// Kopf lesen, Platzhalter je Typ, Aufruf über Objekt, Klasse oder lokales
// Objekt, WillRaise mit Werten (#1873), Objekte für Klassenparameter (#3570)
// und Eintragen in eine Testunit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTestDraftsTests = class
  public
    [Test]
    procedure PlaceholdersPerType;
    [Test]
    procedure LocalNameAvoidsReservedWordsAndTakenNames;
    [Test]
    procedure DraftAtReadsMethodFromBodyAndDeclaration;
    [Test]
    procedure DraftAtSkipsConstructorsRecordsAndOtherLines;
    [Test]
    procedure MethodTextCallsSubjectWithLocals;
    [Test]
    procedure ClassMethodIsCalledViaClass;
    [Test]
    procedure LocalSubjectIsFreedInFinally;
    [Test]
    procedure RaisesWithValuesAndFields;
    [Test]
    procedure BareDraftOnlyFails;
    [Test]
    procedure NonPublicRoutinesAreBare;
    [Test]
    procedure AddToTestUnitNumbersAndUsesSubjectField;
    [Test]
    procedure AddToTestUnitWithoutFixtureFails;
    [Test]
    procedure ParameterizedWithTestCases;
    [Test]
    procedure ClassParameterGetsInstance;
    [Test]
    procedure ClassParametersUseFewestConstructorArguments;
    [Test]
    procedure ClassParameterWithLocalSubject;
    [Test]
    procedure ClassFromUsedUnitViaIndex;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.TreeCache,
  Editing.Internals.TestDrafts,
  Atlas.Tests.SourceText;

const
  cKundenText =
    'unit Kunden;'#13#10 +                                                              // 0
    'interface'#13#10 +                                                                 // 1
    'type'#13#10 +                                                                      // 2
    '  TKunde = class'#13#10 +                                                          // 3
    '  public'#13#10 +                                                                  // 4
    '    constructor Create;'#13#10 +                                                   // 5
    '    function Berechne(const AMenge: Integer; var AName: string; AFaktor: Double): Double;'#13#10 + // 6
    '    class function Neu(const AText: string): TKunde;'#13#10 +                      // 7
    '  end;'#13#10 +                                                                    // 8
    '  TPunkt = record'#13#10 +                                                         // 9
    '    function Laenge: Double;'#13#10 +                                              // 10
    '  end;'#13#10 +                                                                    // 11
    'function Summe(A, B: Integer): Integer;'#13#10 +                                  // 12
    'implementation'#13#10 +                                                            // 13
    'constructor TKunde.Create;'#13#10 +                                                // 14
    'begin'#13#10 +                                                                     // 15
    'end;'#13#10 +                                                                      // 16
    'function TKunde.Berechne(const AMenge: Integer; var AName: string; AFaktor: Double): Double;'#13#10 + // 17
    'begin'#13#10 +                                                                     // 18
    '  Result := AMenge * AFaktor;'#13#10 +                                             // 19
    'end;'#13#10 +                                                                      // 20
    'class function TKunde.Neu(const AText: string): TKunde;'#13#10 +                   // 21
    'begin'#13#10 +                                                                     // 22
    '  Result := TKunde.Create;'#13#10 +                                                // 23
    'end;'#13#10 +                                                                      // 24
    'function TPunkt.Laenge: Double;'#13#10 +                                           // 25
    'begin'#13#10 +                                                                     // 26
    '  Result := 0;'#13#10 +                                                            // 27
    'end;'#13#10 +                                                                      // 28
    'function Summe(A, B: Integer): Integer;'#13#10 +                                  // 29
    'begin'#13#10 +                                                                     // 30
    '  Result := A + B;'#13#10 +                                                        // 31
    'end;'#13#10 +                                                                      // 32
    'end.'#13#10;

  cTestUnitText =
    'unit Kunden.Tests;'#13#10 +
    'interface'#13#10 +
    'uses'#13#10 +
    '  DUnitX.TestFramework;'#13#10 +
    'type'#13#10 +
    '  [TestFixture]'#13#10 +
    '  TKundeTests = class'#13#10 +
    '  private'#13#10 +
    '    FKunde: TKunde;'#13#10 +
    '  public'#13#10 +
    '    [Test]'#13#10 +
    '    procedure TestBerechne;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TKundeTests.TestBerechne;'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'initialization'#13#10 +
    '  TDUnitX.RegisterTestFixture(TKundeTests);'#13#10 +
    'end.'#13#10;

  // Klassen als Parameter (#3570): eigener Konstruktor ohne Argumente, mit Argumenten (überladen) und nur privat.
  cBestellText =
    'unit Bestellung;'#13#10 +                                                          // 0
    'interface'#13#10 +                                                                 // 1
    'type'#13#10 +                                                                      // 2
    '  TKunde = class'#13#10 +                                                          // 3
    '  public'#13#10 +                                                                  // 4
    '    constructor Create;'#13#10 +                                                   // 5
    '    function Bonus(AKunde: TKunde): Integer;'#13#10 +                              // 6
    '  end;'#13#10 +                                                                    // 7
    '  TPosten = class'#13#10 +                                                         // 8
    '  public'#13#10 +                                                                  // 9
    '    constructor Create(ANummer: Integer; const AText: string); overload;'#13#10 + // 10
    '    constructor Create(ANummer: Integer); overload;'#13#10 +                       // 11
    '  end;'#13#10 +                                                                    // 12
    '  TGeheim = class'#13#10 +                                                         // 13
    '  private'#13#10 +                                                                 // 14
    '    constructor Create;'#13#10 +                                                   // 15
    '  end;'#13#10 +                                                                    // 16
    'function Rabatt(ACustomer: TKunde): Double;'#13#10 +                               // 17
    'procedure Buche(AKunde: TKunde; APosten: TPosten; AGeheim: TGeheim; out AKopie: TKunde);'#13#10 + // 18
    'implementation'#13#10 +                                                            // 19
    'function Rabatt(ACustomer: TKunde): Double;'#13#10 +                               // 20
    'begin'#13#10 +                                                                     // 21
    '  Result := 0;'#13#10 +                                                            // 22
    'end;'#13#10 +                                                                      // 23
    'procedure Buche(AKunde: TKunde; APosten: TPosten; AGeheim: TGeheim; out AKopie: TKunde);'#13#10 + // 24
    'begin'#13#10 +                                                                     // 25
    '  AKopie := nil;'#13#10 +                                                          // 26
    'end;'#13#10 +                                                                      // 27
    'constructor TKunde.Create;'#13#10 +                                                // 28
    'begin'#13#10 +                                                                     // 29
    'end;'#13#10 +                                                                      // 30
    'function TKunde.Bonus(AKunde: TKunde): Integer;'#13#10 +                           // 31
    'begin'#13#10 +                                                                     // 32
    '  Result := 0;'#13#10 +                                                            // 33
    'end;'#13#10 +                                                                      // 34
    'constructor TPosten.Create(ANummer: Integer; const AText: string);'#13#10 +        // 35
    'begin'#13#10 +                                                                     // 36
    'end;'#13#10 +                                                                      // 37
    'constructor TPosten.Create(ANummer: Integer);'#13#10 +                             // 38
    'begin'#13#10 +                                                                     // 39
    'end;'#13#10 +                                                                      // 40
    'constructor TGeheim.Create;'#13#10 +                                               // 41
    'begin'#13#10 +                                                                     // 42
    'end;'#13#10 +                                                                      // 43
    'end.'#13#10;

function DraftAt(ALine: Integer; out ADraft: TTestDraft): Boolean;
begin
  Result := TTestDrafts.DraftAt(cKundenText, TPascalLexer.Tokenize(cKundenText),
    TIndexExtractor.ExtractText(cKundenText, 'Kunden.pas', nil), ALine, ADraft);
  ADraft.Fixture := 'TKundeTests';
  ADraft.UnitName := 'Kunden';
end;

function BestellDraftAt(ALine: Integer; out ADraft: TTestDraft): Boolean;
begin
  Result := TTestDrafts.DraftAt(cBestellText, TPascalLexer.Tokenize(cBestellText),
    TIndexExtractor.ExtractText(cBestellText, 'Bestellung.pas', nil), ALine, ADraft);
  ADraft.Fixture := 'TBestellungTests';
  ADraft.UnitName := 'Bestellung';
end;

/// <summary>Der Rumpf AMethod in einer Testunit parst ohne Fehler.</summary>
function Parses(const AMethod: string): Boolean;
begin
  Result := TTestSource.Parses('unit T;'#13#10'interface'#13#10'implementation'#13#10 + AMethod + #13#10'end.');
end;

{ TTestDraftsTests }

procedure TTestDraftsTests.PlaceholdersPerType;
begin
  Assert.AreEqual('0', TTestDrafts.Placeholder('Integer'));
  Assert.AreEqual('0', TTestDrafts.Placeholder('Double'));
  Assert.AreEqual('''''', TTestDrafts.Placeholder('string'));
  Assert.AreEqual('#0', TTestDrafts.Placeholder('Char'));
  Assert.AreEqual('False', TTestDrafts.Placeholder('Boolean'));
  Assert.AreEqual('nil', TTestDrafts.Placeholder('IKundenRepo'));
  Assert.AreEqual('nil', TTestDrafts.Placeholder('TArray<Integer>'));
  Assert.AreEqual('Default(TKunde)', TTestDrafts.Placeholder('TKunde'));
end;

procedure TTestDraftsTests.LocalNameAvoidsReservedWordsAndTakenNames;
begin
  // Namensregel: Lokale mit m, das A des Parameters fällt weg (#3570).
  Assert.AreEqual('mMenge', TTestDrafts.LocalName('AMenge', nil));
  Assert.AreEqual('mType', TTestDrafts.LocalName('AType', nil));
  Assert.AreEqual('mWert', TTestDrafts.LocalName('wert', nil));
  Assert.AreEqual('mActual2', TTestDrafts.LocalName('AActual', ['mActual']));
  Assert.AreEqual('mOd2', TTestDrafts.LocalName('AOd', nil), 'mod ist reserviert');
  Assert.AreEqual('mAlpha', TTestDrafts.LocalName('Alpha', nil), 'A ohne Großbuchstaben danach bleibt');
end;

procedure TTestDraftsTests.DraftAtReadsMethodFromBodyAndDeclaration;
var
  mDraft: TTestDraft;
begin
  Assert.IsTrue(DraftAt(19, mDraft), 'im Rumpf');
  Assert.AreEqual('TKunde', mDraft.ClassName);
  Assert.AreEqual('Berechne', mDraft.MethodName);
  Assert.AreEqual('TestBerechne', mDraft.TestName);
  Assert.AreEqual('Double', mDraft.ResultType);
  Assert.AreEqual(3, Integer(Length(mDraft.Parameters)));
  Assert.AreEqual('AName', mDraft.Parameters[1].Name);
  Assert.AreEqual('var', mDraft.Parameters[1].Modifier);
  Assert.AreEqual('string', mDraft.Parameters[1].TypeName);
  Assert.IsFalse(mDraft.ClassMethod);
  Assert.IsTrue(mDraft.Draft);
  Assert.IsTrue(DraftAt(6, mDraft), 'an der Deklaration');
  Assert.AreEqual('Berechne', mDraft.MethodName);
  Assert.IsTrue(DraftAt(22, mDraft), 'Klassenmethode');
  Assert.IsTrue(mDraft.ClassMethod);
  Assert.AreEqual('TKunde', mDraft.ResultType);
  Assert.IsTrue(DraftAt(31, mDraft), 'Routine');
  Assert.AreEqual('', mDraft.ClassName);
  Assert.AreEqual('Summe', mDraft.MethodName);
  Assert.AreEqual(2, Integer(Length(mDraft.Parameters)));
end;

procedure TTestDraftsTests.DraftAtSkipsConstructorsRecordsAndOtherLines;
var
  mDraft: TTestDraft;
begin
  Assert.IsFalse(DraftAt(15, mDraft), 'Konstruktor');
  Assert.IsFalse(DraftAt(5, mDraft), 'Konstruktor an der Deklaration');
  Assert.IsFalse(DraftAt(27, mDraft), 'Methode eines Records');
  Assert.IsFalse(DraftAt(2, mDraft), 'type');
end;

procedure TTestDraftsTests.MethodTextCallsSubjectWithLocals;
var
  mDraft: TTestDraft;
  mText: string;
begin
  Assert.IsTrue(DraftAt(19, mDraft));
  mDraft.Subject := 'FSubject';
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsTrue(StartsStr('procedure TKundeTests.TestBerechne;'#13#10'var'#13#10 +
    '  mMenge: Integer;'#13#10'  mName: string;'#13#10'  mFaktor: Double;'#13#10'  mActual: Double;'#13#10'begin', mText),
    mText);
  Assert.IsTrue(ContainsStr(mText, '  mMenge := 0;'#13#10'  mName := '''';'#13#10'  mFaktor := 0;'), mText);
  Assert.IsTrue(ContainsStr(mText, '  mActual := FSubject.Berechne(mMenge, mName, mFaktor);'), mText);
  Assert.IsTrue(ContainsStr(mText, '  Assert.AreEqual(0.0, mActual, 1E-9);'), mText);
  Assert.IsTrue(ContainsStr(mText, '  Assert.AreEqual('''', mName);'), 'var-Parameter wird geprüft: ' + mText);
  // Ohne Umlaute im Vergleich: Das FPC-Testprogramm liest Literale mit anderer Codepage.
  Assert.IsTrue(ContainsStr(mText, '  Assert.Fail(''Entwurf f'), mText);
  Assert.IsTrue(ContainsStr(mText, ' TKunde.Berechne: erwartete Werte eintragen und diese Zeile l'), mText);
  Assert.IsTrue(EndsStr('schen'');'#13#10'end;', mText), mText);
  Assert.IsFalse(ContainsStr(mText, 'try'), mText);
end;

procedure TTestDraftsTests.ClassMethodIsCalledViaClass;
var
  mDraft: TTestDraft;
  mText: string;
begin
  Assert.IsTrue(DraftAt(22, mDraft));
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsTrue(ContainsStr(mText, '  mActual := TKunde.Neu(mText);'), mText);
  Assert.IsTrue(ContainsStr(mText, '  Assert.AreEqual<TKunde>(Default(TKunde), mActual);'), mText);
  Assert.IsFalse(ContainsStr(mText, 'mSubject'), mText);
  Assert.IsTrue(DraftAt(31, mDraft));
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(ContainsStr(mText, '  mActual := Summe(mA, mB);'), mText);
  Assert.IsTrue(ContainsStr(mText, '  Assert.AreEqual(0, mActual);'), mText);
end;

procedure TTestDraftsTests.LocalSubjectIsFreedInFinally;
var
  mDraft: TTestDraft;
  mText: string;
begin
  Assert.IsTrue(DraftAt(19, mDraft));
  mDraft.CreateText := 'TKunde.Create';
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsTrue(ContainsStr(mText, '  mSubject: TKunde;'), mText);
  Assert.IsTrue(ContainsStr(mText, '  mSubject := TKunde.Create;'#13#10'  try'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '    mActual := mSubject.Berechne(mMenge, mName, mFaktor);'), mText);
  Assert.IsTrue(ContainsStr(mText, '  finally'#13#10'    mSubject.Free;'#13#10'  end;'#13#10'end;'), mText);
  mDraft.CreateText := '';
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsTrue(ContainsStr(mText, '  mSubject := nil; // '), mText);
end;

procedure TTestDraftsTests.RaisesWithValuesAndFields;
var
  mDraft: TTestDraft;
  mField: TTestDraftValue;
  mText: string;
begin
  Assert.IsTrue(DraftAt(19, mDraft));
  mDraft.Subject := 'FSubject';
  mDraft.Draft := False;
  mDraft.Kind := TTestDraftKind.Raises;
  mDraft.ExceptionClass := 'EConvertError';
  mDraft.Comment := 'Aus Debug-Halt, EConvertError';
  mDraft.Parameters[0].Value := '12';
  mDraft.Parameters[1].Value := '''12,5 kg''';
  mDraft.Parameters[2].Todo := True;
  mField := TTestDraftValue.Create('Einheit', 'string', '', '''kg''');
  mDraft.Fields := [mField];
  mField := TTestDraftValue.Create('FIntern', 'Integer', '', '3');
  mField.Accessible := False;
  mDraft.Fields := mDraft.Fields + [mField];
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsTrue(ContainsStr(mText, 'begin'#13#10'  // Aus Debug-Halt, EConvertError'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '  mMenge := 12;'#13#10'  mName := ''12,5 kg'';'#13#10 +
    '  mFaktor := 0; // TODO: mFaktor aufbauen (Double)'), mText);
  Assert.IsTrue(ContainsStr(mText, '  FSubject.Einheit := ''kg'';'), mText);
  Assert.IsTrue(ContainsStr(mText, '  // FIntern = 3 (nicht zug'), mText);
  Assert.IsTrue(ContainsStr(mText, '  Assert.WillRaise('#13#10'    procedure'#13#10'    begin'#13#10 +
    '      FSubject.Berechne(mMenge, mName, mFaktor);'#13#10'    end, EConvertError);'#13#10'end;'), mText);
  Assert.IsFalse(ContainsStr(mText, 'mActual'), mText);
  Assert.IsFalse(ContainsStr(mText, 'Assert.Fail'), mText);
end;

procedure TTestDraftsTests.BareDraftOnlyFails;
var
  mDraft: TTestDraft;
  mText: string;
begin
  mDraft := Default(TTestDraft);
  mDraft.Fixture := 'TKundeTests';
  mDraft.TestName := 'TestPruefe';
  mDraft.ClassName := 'TKunde';
  mDraft.MethodName := 'Pruefe';
  mDraft.Bare := True;
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(StartsStr('procedure TKundeTests.TestPruefe;'#13#10'begin'#13#10'  Assert.Fail(', mText), mText);
  Assert.IsTrue(EndsStr(');'#13#10'end;', mText), mText);
end;

procedure TTestDraftsTests.NonPublicRoutinesAreBare;
const
  cText =
    'unit Intern;'#13#10 +                    // 0
    'interface'#13#10 +                       // 1
    'type'#13#10 +                            // 2
    '  TKunde = class'#13#10 +                // 3
    '  private'#13#10 +                       // 4
    '    function Pruefe: Boolean;'#13#10 +   // 5
    '  end;'#13#10 +                          // 6
    'implementation'#13#10 +                  // 7
    'function Hilfe(A: Integer): Integer;'#13#10 + // 8
    'begin'#13#10 +                           // 9
    '  Result := A;'#13#10 +                  // 10
    'end;'#13#10 +                            // 11
    'function TKunde.Pruefe: Boolean;'#13#10 + // 12
    'begin'#13#10 +                           // 13
    '  Result := True;'#13#10 +               // 14
    'end;'#13#10 +                            // 15
    'end.'#13#10;
var
  mDraft: TTestDraft;
  mIndex: TUnitIndex;
begin
  mIndex := TIndexExtractor.ExtractText(cText, 'Intern.pas', nil);
  Assert.IsTrue(TTestDrafts.DraftAt(cText, TPascalLexer.Tokenize(cText), mIndex, 14, mDraft));
  Assert.AreEqual('Pruefe', mDraft.MethodName);
  Assert.IsTrue(mDraft.Bare, 'private Methode');
  Assert.IsTrue(TTestDrafts.DraftAt(cText, TPascalLexer.Tokenize(cText), mIndex, 10, mDraft));
  Assert.AreEqual('Hilfe', mDraft.MethodName);
  Assert.IsTrue(mDraft.Bare, 'Routine nur im implementation-Teil');
end;

procedure TTestDraftsTests.AddToTestUnitNumbersAndUsesSubjectField;
var
  mDraft: TTestDraft;
  mNewText, mName, mReason: string;
begin
  Assert.IsTrue(DraftAt(19, mDraft));
  Assert.IsTrue(TTestDrafts.AddToTestUnit(cTestUnitText, mDraft, False, mNewText, mName, mReason), mReason);
  Assert.AreEqual('TestBerechne2', mName);
  Assert.IsTrue(ContainsStr(mNewText, '    procedure TestBerechne;'#13#10'    [Test]'#13#10 +
    '    procedure TestBerechne2;'#13#10'  end;'), mNewText);
  Assert.IsTrue(ContainsStr(mNewText, '  mActual := FKunde.Berechne(mMenge, mName, mFaktor);'), mNewText);
  Assert.IsTrue(ContainsStr(mNewText, '  DUnitX.TestFramework, Kunden;'), mNewText);
  Assert.IsTrue(Pos('procedure TKundeTests.TestBerechne2;', mNewText) < Pos('initialization', mNewText), mNewText);
  // Nur wenn er fehlt: TestBerechne gibt es schon, nichts ändert sich.
  Assert.IsTrue(TTestDrafts.AddToTestUnit(cTestUnitText, mDraft, True, mNewText, mName, mReason), mReason);
  Assert.AreEqual(cTestUnitText, mNewText);
  Assert.AreEqual('TestBerechne', mName);
end;

procedure TTestDraftsTests.AddToTestUnitWithoutFixtureFails;
var
  mDraft: TTestDraft;
  mNewText, mName, mReason: string;
begin
  Assert.IsTrue(DraftAt(19, mDraft));
  Assert.IsFalse(TTestDrafts.AddToTestUnit('unit Leer;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10,
    mDraft, False, mNewText, mName, mReason));
  Assert.AreNotEqual('', mReason);
end;

procedure TTestDraftsTests.ParameterizedWithTestCases;
var
  mDraft: TTestDraft;
  mText, mNewText, mName, mReason: string;
begin
  // Grenzfälle (#2173): Werte als Parameter, Prüfung gegen AExpected, Attribute über der Deklaration.
  Assert.IsTrue(DraftAt(31, mDraft));
  mDraft.Parameterized := True;
  mDraft.TestName := 'TestSummeGrenzen';
  mDraft.Attributes := ['[TestCase(''Eins'', ''1,2,3'')]', '[TestCase(''Null'', ''0,0,0'')]'];
  Assert.AreEqual('(const A: Integer; const B: Integer; const AExpected: Integer)',
    TTestDrafts.ParameterList(mDraft));
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.AreEqual('procedure TKundeTests.TestSummeGrenzen(const A: Integer; const B: Integer; ' +
    'const AExpected: Integer);'#13#10'var'#13#10'  mActual: Integer;'#13#10'begin'#13#10 +
    '  mActual := Summe(A, B);'#13#10'  Assert.AreEqual(AExpected, mActual);'#13#10'end;', mText);
  Assert.IsTrue(TTestDrafts.AddToTestUnit(cTestUnitText, mDraft, False, mNewText, mName, mReason), mReason);
  Assert.IsTrue(ContainsStr(mNewText, '    procedure TestBerechne;'#13#10'    [TestCase(''Eins'', ''1,2,3'')]'#13#10 +
    '    [TestCase(''Null'', ''0,0,0'')]'#13#10'    procedure TestSummeGrenzen(const A: Integer; ' +
    'const B: Integer; const AExpected: Integer);'#13#10'  end;'), mNewText);
end;

procedure TTestDraftsTests.ClassParameterGetsInstance;
var
  mDraft: TTestDraft;
  mText: string;
begin
  // Default(TKunde) wäre nil und der Entwurf stürzte mit einer Zugriffsverletzung ab statt mit Assert.Fail.
  Assert.IsTrue(BestellDraftAt(22, mDraft));
  Assert.IsTrue(mDraft.Parameters[0].ClassType);
  Assert.AreEqual('TKunde.Create', mDraft.Parameters[0].CreateText);
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsFalse(ContainsStr(mText, 'Default(TKunde)'), mText);
  Assert.IsTrue(ContainsStr(mText, 'var'#13#10'  mCustomer: TKunde;'#13#10'  mActual: Double;'#13#10'begin'#13#10 +
    '  mCustomer := TKunde.Create;'#13#10'  try'#13#10'    // '), mText);
  Assert.IsTrue(ContainsStr(mText, '    mActual := Rabatt(mCustomer);'), mText);
  Assert.IsTrue(ContainsStr(mText, '    Assert.Fail('), mText);
  Assert.IsTrue(EndsStr('  finally'#13#10'    mCustomer.Free;'#13#10'  end;'#13#10'end;', mText), mText);
end;

procedure TTestDraftsTests.ClassParametersUseFewestConstructorArguments;
var
  mDraft: TTestDraft;
  mText: string;
begin
  Assert.IsTrue(BestellDraftAt(26, mDraft));
  Assert.AreEqual('TPosten.Create(0)', mDraft.Parameters[1].CreateText);
  Assert.IsTrue(mDraft.Parameters[2].ClassType, 'TGeheim ist eine Klasse');
  Assert.AreEqual('', mDraft.Parameters[2].CreateText, 'kein öffentlicher Konstruktor');
  Assert.IsFalse(mDraft.Parameters[3].ClassType, 'out-Parameter legt die Routine selbst an');
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  // Das erste Objekt vor try, die übrigen mit nil vorbelegt und im try angelegt: Scheitert ein Konstruktor,
  // gibt finally nur Angelegtes frei.
  Assert.IsTrue(ContainsStr(mText, 'begin'#13#10'  mKunde := TKunde.Create;'#13#10'  mPosten := nil;'#13#10 +
    '  mGeheim := nil;'#13#10'  try'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '    mPosten := TPosten.Create(0);'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '    mGeheim := nil; // TODO: TGeheim anlegen'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '    mKopie := nil;'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '    Buche(mKunde, mPosten, mGeheim, mKopie);'), mText);
  Assert.IsTrue(EndsStr('  finally'#13#10'    mGeheim.Free;'#13#10'    mPosten.Free;'#13#10'    mKunde.Free;'#13#10 +
    '  end;'#13#10'end;', mText), mText);
end;

procedure TTestDraftsTests.ClassParameterWithLocalSubject;
var
  mDraft: TTestDraft;
  mText: string;
begin
  Assert.IsTrue(BestellDraftAt(33, mDraft));
  mDraft.CreateText := 'TKunde.Create';
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsTrue(ContainsStr(mText, 'begin'#13#10'  mSubject := TKunde.Create;'#13#10'  mKunde := nil;'#13#10 +
    '  try'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '    mKunde := TKunde.Create;'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '    mActual := mSubject.Bonus(mKunde);'), mText);
  Assert.IsTrue(EndsStr('  finally'#13#10'    mKunde.Free;'#13#10'    mSubject.Free;'#13#10'  end;'#13#10'end;', mText),
    mText);
  // Mit Feld der Testklasse als Objekt unter Test: der Parameter führt die Freigabe an.
  mDraft.Subject := 'FSubject';
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsTrue(ContainsStr(mText, 'begin'#13#10'  mKunde := TKunde.Create;'#13#10'  try'#13#10), mText);
  Assert.IsTrue(ContainsStr(mText, '    mActual := FSubject.Bonus(mKunde);'), mText);
  Assert.IsTrue(EndsStr('  finally'#13#10'    mKunde.Free;'#13#10'  end;'#13#10'end;', mText), mText);
end;

procedure TTestDraftsTests.ClassFromUsedUnitViaIndex;
const
  cStamm =
    'unit Kundenstamm;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TKunde = class'#13#10 +
    '  public'#13#10 +
    '    constructor Create(const AName: string);'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'constructor TKunde.Create(const AName: string);'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;
  cRabatt =
    'unit Rabatte;'#13#10 +                                   // 0
    'interface'#13#10 +                                       // 1
    'uses'#13#10 +                                            // 2
    '  Kundenstamm;'#13#10 +                                  // 3
    'function Rabatt(AKunde: TKunde): Double;'#13#10 +        // 4
    'implementation'#13#10 +                                  // 5
    'function Rabatt(AKunde: TKunde): Double;'#13#10 +        // 6
    'begin'#13#10 +                                           // 7
    '  Result := 0;'#13#10 +                                  // 8
    'end;'#13#10 +                                            // 9
    'end.'#13#10;
var
  mIndex: ISymbolIndex;
  mUnit: TUnitIndex;
  mDraft: TTestDraft;
  mText: string;
begin
  mUnit := TIndexExtractor.ExtractText(cRabatt, 'Rabatte.pas', nil);
  // Ohne Index ist TKunde unbekannt: Platzhalter wie bisher.
  Assert.IsTrue(TTestDrafts.DraftAt(cRabatt, TPascalLexer.Tokenize(cRabatt), mUnit, 8, mDraft));
  Assert.IsFalse(mDraft.Parameters[0].ClassType);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cStamm, 'Kundenstamm.pas', nil));
  Assert.IsTrue(TTestDrafts.DraftAt(cRabatt, TPascalLexer.Tokenize(cRabatt), mUnit, 8, mDraft, mIndex));
  Assert.IsTrue(mDraft.Parameters[0].ClassType);
  Assert.AreEqual('TKunde.Create('''')', mDraft.Parameters[0].CreateText);
  mDraft.Fixture := 'TRabatteTests';
  mText := TTestDrafts.MethodText(mDraft, #13#10);
  Assert.IsTrue(Parses(mText), mText);
  Assert.IsTrue(ContainsStr(mText, '  mKunde := TKunde.Create('''');'#13#10'  try'#13#10), mText);
  mIndex := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TTestDraftsTests);

end.
