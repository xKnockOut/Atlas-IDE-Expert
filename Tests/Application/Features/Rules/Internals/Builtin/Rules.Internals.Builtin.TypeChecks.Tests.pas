unit Rules.Internals.Builtin.TypeChecks.Tests;

// Tests der Regeln aus Builtin.TypeChecks. dynamic-array-misuse (#1038):
// Beispiel Dispose mit Korrektur, New und SetLength auf Arrays, New(Typ) mit
// und ohne Länge, Alias über die Datei und TBytes ohne Index, stille Fälle
// (Zeiger, offene Array-Parameter, eigene Routine New), Abschalten.
// local-routine-as-callback (#1039): Beispiel mit Korrektur (Auslagern),
// Zuweisung, Prozedur und parameterlose Funktion, ohne Korrektur bei Zugriff
// auf äußere Namen, Adresse in typisierter Konstante, stille Fälle (Aufrufe,
// of object, reference to, Unit-Routinen, @Routine), Abschalten.
// hresult-integer-mix (#1040): Beispiel mit Korrektur in Deklaration und
// Rumpf, umgekehrt und über eine Zuordnung IFoo.Bar = Baz, Interface samt
// Vorfahr aus dem Index, stille Fälle (gleiche Typen, Cardinal, Varianten in
// bedingten Zweigen, andere Parameter), Abschalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDynamicArrayMisuseTests = class
  public
    [Test]
    procedure IssueExampleDisposeWithFix;
    [Test]
    procedure NewAndSetLengthOnArrays;
    [Test]
    procedure NewWithTypeIdentifier;
    [Test]
    procedure AliasesAndRtlArrays;
    [Test]
    procedure PointersAndOpenArraysAreSilent;
    [Test]
    procedure OffAndExclude;
    [Test]
    procedure RuleIsRegistered;
  end;

  [TestFixture]
  THresultIntegerMixTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure ReverseAndResolutionClause;
    [Test]
    procedure InterfaceFromIndex;
    [Test]
    procedure MatchingAndConditionalVariantsAreSilent;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TInvalidVarArgumentTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure ConstantsPropertiesAndResults;
    [Test]
    procedure OpenArraysSliceAndExpressions;
    [Test]
    procedure AddressOfExpression;
    /// <summary>@F einer prozeduralen Variablen ist eine Variable vom Typ Pointer und geht an var P: Pointer
    /// (Laden('Name', @xFunc)); @ einer Integer-Variablen nicht.</summary>
    [Test]
    procedure ProceduralAddressIsVariable;
    /// <summary>@P einer Variablen prozeduralen Typs an einen var-Pointer-Parameter ist bei dcc eine Variable (JCL:
    /// HookImport(…, @OldProc)).</summary>
    [Test]
    procedure AddressOfProcedureVariableIsVariable;
    [Test]
    procedure PropertyFixWritesBack;
    [Test]
    procedure VariablesAndUntypedParametersAreSilent;
    /// <summary>Eine lokale Routine ohne Signatur im Index: Die Parameter kommen aus ihrem Kopf im Baum, je Name ein
    /// Eintrag mit const, var, out und constref (#3990).</summary>
    [Test]
    procedure NestedRoutineParametersFromTree;
    [Test]
    procedure RoutinesFromIndex;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TConditionNotBooleanTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure LoopsPointersStringsAndClasses;
    [Test]
    procedure BooleansAndUnknownTypesAreSilent;
    [Test]
    procedure OverloadChosenByAliasArgument;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TForInNotEnumerableTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure NumbersRecordsAndIncompleteEnumerators;
    [Test]
    procedure EnumerableAndUnknownTypesAreSilent;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TLocalRoutineAsCallbackTests = class
  public
    [Test]
    procedure IssueExampleWithMoveFix;
    [Test]
    procedure AssignmentAndParameterlessRoutines;
    [Test]
    procedure NoMoveWhenOuterNamesAreUsed;
    [Test]
    procedure AddressInTypedConstant;
    [Test]
    procedure CallsAndOtherTypesAreSilent;
    [Test]
    procedure OffAndExclude;
  end;

  /// <summary>Hilfsfunktionen für Typtexte aus Builtin.TypeChecks.Types.</summary>
  [TestFixture]
  TTypeCheckTypesTests = class
  public
    [Test]
    procedure NormalizedTypeAndDynamicArrayText;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.TypeChecks,
  Rules.Internals.Builtin.TypeChecks.Types,
  Rules.Internals.Builtin.TypeChecks.Hresult,
  Rules.Internals.Builtin.TypeChecks.VarArguments,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

/// <summary>Index mit System (TObject, TArray&lt;T&gt;).</summary>
function SystemIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText('unit System;'#10'interface'#10'type'#10'  TObject = class'#10 +
    '  end;'#10'  TArray<T> = array of T;'#10'implementation'#10'end.', 'C:\BDS\source\System.pas', nil));
end;

function Apply(const AText: string; const AFix: TRuleFix): string;
begin
  Result := TTextChanges.Apply(AText, AFix.Edits);
end;

{ TDynamicArrayMisuseTests }

function ArrayFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TDynamicArrayMisuseRule.Create, ASource, SystemIndex, '', 'Werte.pas');
end;

function ArrayFindings(const ASource, AConfig, APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TDynamicArrayMisuseRule.Create, ASource, SystemIndex, AConfig, APath);
end;

/// <summary>Unit mit TWerte = array of Double, TPunkt (Record) und PPunkt; AStatements im Rumpf von Rechnen.
/// </summary>
function Werte(const AStatements: string): string;
begin
  Result := 'unit Werte;'#10'interface'#10'type'#10'  TWerte = array of Double;'#10'  TReihe = TWerte;'#10 +
    '  TPunkt = record'#10'    X: Integer;'#10'  end;'#10'  PPunkt = ^TPunkt;'#10'implementation'#10 +
    'procedure Rechnen(Offen: array of Integer);'#10'var'#10'  Werte: TArray<Double>;'#10'  Reihe: TReihe;'#10 +
    '  Liste: array of Integer;'#10'  Punkt: PPunkt;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

{ TDynamicArrayMisuseTests }

procedure TDynamicArrayMisuseTests.IssueExampleDisposeWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Werte('  Dispose(Werte);'#10);
  mFound := ArrayFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cDynamicArrayMisuseRuleId, mFound[0].RuleId);
  Assert.AreEqual('Dispose ist für dynamische Arrays nicht erlaubt und nicht nötig (wie E2008).', mFound[0].Message);
  Assert.AreEqual(17, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Werte := nil', mFound[0].Fixes[0].Title);
  mFixed := Apply(mSource, mFound[0].Fixes[0]);
  Assert.IsTrue(Pos('  Werte := nil;'#10, mFixed) > 0, mFixed);
  Assert.AreEqual(0, Integer(Length(ArrayFindings(mFixed))), mFixed);
end;

procedure TDynamicArrayMisuseTests.NewAndSetLengthOnArrays;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Werte('  New(Liste);'#10);
  mFound := ArrayFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('New ist für dynamische Arrays nicht erlaubt; die Länge setzt SetLength (wie E2255).',
    mFound[0].Message);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFixed := Apply(mSource, mFound[0].Fixes[0]);
  Assert.IsTrue(Pos('  SetLength(Liste, 1);'#10, mFixed) > 0, mFixed);
  Assert.AreEqual(0, Integer(Length(ArrayFindings(mFixed))), mFixed);
  mFound := ArrayFindings(Werte('  SetLength(Werte);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('SetLength braucht für das dynamische Array Werte mindestens eine Länge (wie E2246).',
    mFound[0].Message);
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  // Richtige Formen.
  Assert.AreEqual(0, Integer(Length(ArrayFindings(Werte('  SetLength(Werte, 3);'#10'  Werte := nil;'#10 +
    '  SetLength(Liste, 2, 3);'#10)))));
end;

procedure TDynamicArrayMisuseTests.NewWithTypeIdentifier;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := ArrayFindings(Werte('  Reihe := New(TWerte);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('New für das dynamische Array TWerte braucht mindestens eine Länge (wie E2308).', mFound[0].Message);
  mFound := ArrayFindings(Werte('  Reihe := New(TPunkt, 3);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('New mit Länge erwartet den Typ eines dynamischen Arrays; TPunkt ist keiner (wie E2008).',
    mFound[0].Message);
  // Eingebauter Typ ohne System im Index (#1369, Fall Cm.E2307).
  mFound := ArrayFindings(Werte('  Liste := New(Integer, 3);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('New mit Länge erwartet den Typ eines dynamischen Arrays; Integer ist keiner (wie E2008).',
    mFound[0].Message);
  Assert.AreEqual(0, Integer(Length(ArrayFindings(Werte('  Reihe := New(TWerte, 3);'#10)))));
end;

procedure TDynamicArrayMisuseTests.AliasesAndRtlArrays;
var
  mFound: TArray<TRuleFinding>;
begin
  // TReihe = TWerte = array of Double.
  mFound := ArrayFindings(Werte('  Dispose(Reihe);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  // TBytes ohne System.SysUtils im Index.
  mFound := ArrayFindings('unit Puffer;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'implementation'#10 +
    'procedure Lesen;'#10'var'#10'  Daten: TBytes;'#10'begin'#10'  Dispose(Daten);'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFound)));
end;

procedure TDynamicArrayMisuseTests.PointersAndOpenArraysAreSilent;
begin
  Assert.AreEqual(0, Integer(Length(ArrayFindings(Werte('  New(Punkt);'#10'  Dispose(Punkt);'#10 +
    '  Punkt := New(PPunkt);'#10)))));
  // Offener Array-Parameter: kein dynamisches Array (eigener Fehler des Compilers).
  Assert.AreEqual(0, Integer(Length(ArrayFindings(Werte('  Dispose(Offen);'#10)))));
  // Unbekannte Namen und eine eigene Routine New.
  Assert.AreEqual(0, Integer(Length(ArrayFindings(Werte('  Dispose(Unbekannt);'#10)))));
  Assert.AreEqual(0, Integer(Length(ArrayFindings(Werte('  New(Liste);'#10).Replace('procedure Rechnen',
    'procedure New(var A: array of Integer);'#10'begin'#10'end;'#10'procedure Rechnen')))));
end;

procedure TDynamicArrayMisuseTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Werte('  Dispose(Werte);'#10);
  Assert.AreEqual(1, Integer(Length(ArrayFindings(mSource, '', 'Source/Werte.pas'))));
  Assert.AreEqual(0, Integer(Length(ArrayFindings(mSource, '{"rules": {"dynamic-array-misuse": "off"}}',
    'Source/Werte.pas'))));
  Assert.AreEqual(0, Integer(Length(ArrayFindings(mSource, '{"rules": {"group:compiler": "off"}}',
    'Source/Werte.pas'))));
  Assert.AreEqual(0, Integer(Length(ArrayFindings(mSource,
    '{"rules": {"dynamic-array-misuse": {"exclude": ["Source/*.pas"]}}}', 'Source/Werte.pas'))));
end;

procedure TDynamicArrayMisuseTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cDynamicArrayMisuseRuleId), cDynamicArrayMisuseRuleId);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cLocalRoutineAsCallbackRuleId), cLocalRoutineAsCallbackRuleId);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cHresultIntegerMixRuleId), cHresultIntegerMixRuleId);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cInvalidVarArgumentRuleId), cInvalidVarArgumentRuleId);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cConditionNotBooleanRuleId), cConditionNotBooleanRuleId);
  Assert.IsTrue(TRuleAssert.IsBuiltin(cForInNotEnumerableRuleId), cForInNotEnumerableRuleId);
end;

{ THresultIntegerMixTests }

function MixFindings(const ASource: string; const AIndex: ISymbolIndex): TArray<TRuleFinding>; overload;
var
  mIndex: ISymbolIndex;
begin
  mIndex := AIndex;
  if mIndex = nil then
  begin
    mIndex := SystemIndex;
  end;
  Result := TRuleAssert.IndexFindings(THresultIntegerMixRule.Create, ASource, mIndex, '', 'Export.pas');
end;

function MixFindings(const ASource, AConfig, APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(THresultIntegerMixRule.Create, ASource, SystemIndex, AConfig, APath);
end;

/// <summary>IExport mit Schreiben: HRESULT; TExport implementiert es mit AResult.</summary>
function Export(const AResult: string): string;
begin
  Result := 'unit Export;'#10'interface'#10'type'#10'  IExport = interface'#10'    function Schreiben: HRESULT; stdcall;'#10 +
    '  end;'#10'  TExport = class(TInterfacedObject, IExport)'#10'    function Schreiben: ' + AResult + '; stdcall;'#10 +
    '  end;'#10'implementation'#10'function TExport.Schreiben: ' + AResult + ';'#10'begin'#10'  Result := 0;'#10 +
    'end;'#10'end.';
end;

{ THresultIntegerMixTests }

procedure THresultIntegerMixTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Export('Integer');
  mFound := MixFindings(mSource, nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cHresultIntegerMixRuleId, mFound[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFound[0].Severity));
  Assert.AreEqual('IExport.Schreiben liefert HRESULT, die Implementierung Integer (wie W1008).', mFound[0].Message);
  Assert.AreEqual(7, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Ergebnistyp HRESULT wie im Interface', mFound[0].Fixes[0].Title);
  mFixed := Apply(mSource, mFound[0].Fixes[0]);
  Assert.AreEqual(Export('HRESULT'), mFixed);
  Assert.AreEqual(0, Integer(Length(MixFindings(mFixed, nil))), mFixed);
end;

procedure THresultIntegerMixTests.ReverseAndResolutionClause;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := MixFindings(Export('Integer').Replace('function Schreiben: HRESULT;', 'function Schreiben: Integer;')
    .Replace(': Integer; stdcall;'#10'  end;'#10'implementation', ': HResult; stdcall;'#10'  end;'#10'implementation'), nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('IExport.Schreiben liefert Integer, die Implementierung HResult (wie W1008).', mFound[0].Message);
  // Zuordnung: Schreiben implementiert SchreibenIntern.
  mFound := MixFindings('unit Export;'#10'interface'#10'type'#10'  IExport = interface'#10 +
    '    function Schreiben: HRESULT; stdcall;'#10'  end;'#10'  TExport = class(TInterfacedObject, IExport)'#10 +
    '    function IExport.Schreiben = SchreibenIntern;'#10'    function Schreiben: HRESULT; stdcall;'#10 +
    '    function SchreibenIntern: LongInt; stdcall;'#10'  end;'#10'implementation'#10'end.', nil);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('IExport.Schreiben liefert HRESULT, die Implementierung LongInt (wie W1008).', mFound[0].Message);
  Assert.AreEqual(9, mFound[0].Range.StartPos.Line);
end;

procedure THresultIntegerMixTests.InterfaceFromIndex;
var
  mIndex: ISymbolIndex;
  mFound: TArray<TRuleFinding>;
begin
  mIndex := SystemIndex;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Schnittstellen;'#10'interface'#10'type'#10 +
    '  IBasis = interface'#10'    function Pruefen(const A: string): HRESULT; stdcall;'#10'  end;'#10 +
    '  IExport = interface(IBasis)'#10'    procedure Leeren;'#10'  end;'#10'implementation'#10'end.',
    'C:\Projekt\Schnittstellen.pas', nil));
  mFound := MixFindings('unit Export;'#10'interface'#10'uses'#10'  Schnittstellen;'#10'type'#10 +
    '  TExport = class(TInterfacedObject, IExport)'#10'    function Pruefen(const A: string): Integer; stdcall;'#10 +
    '    procedure Leeren;'#10'  end;'#10'implementation'#10'end.', mIndex);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('IBasis.Pruefen liefert HRESULT, die Implementierung Integer (wie W1008).', mFound[0].Message);
end;

procedure THresultIntegerMixTests.MatchingAndConditionalVariantsAreSilent;
begin
  Assert.AreEqual(0, Integer(Length(MixFindings(Export('HRESULT'), nil))));
  Assert.AreEqual(0, Integer(Length(MixFindings(Export('HResult'), nil))));
  Assert.AreEqual(0, Integer(Length(MixFindings(Export('Cardinal'), nil))));
  // Andere Parameter: implementiert etwas anderes.
  Assert.AreEqual(0, Integer(Length(MixFindings(Export('Integer').Replace('    function Schreiben: Integer; stdcall;',
    '    function Schreiben(A: Integer): Integer; stdcall;'#10'    function Schreiben: HRESULT; stdcall;')
    .Replace('function TExport.Schreiben: Integer;', 'function TExport.Schreiben(A: Integer): Integer;'), nil))));
  // Varianten in bedingten Zweigen: eine passt.
  Assert.AreEqual(0, Integer(Length(MixFindings(Export('Integer').Replace('    function Schreiben: Integer; stdcall;',
    '{$IFDEF ALT}'#10'    function Schreiben: Integer; stdcall;'#10'{$ELSE}'#10'    function Schreiben: HRESULT; stdcall;' +
    #10'{$ENDIF}'), nil))));
end;

procedure THresultIntegerMixTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Export('Integer');
  Assert.AreEqual(1, Integer(Length(MixFindings(mSource, '', 'Source/Export.pas'))));
  Assert.AreEqual(0, Integer(Length(MixFindings(mSource, '{"rules": {"hresult-integer-mix": "off"}}',
    'Source/Export.pas'))));
  Assert.AreEqual(0, Integer(Length(MixFindings(mSource, '{"rules": {"group:compiler": "off"}}',
    'Source/Export.pas'))));
  Assert.AreEqual(0, Integer(Length(MixFindings(mSource,
    '{"rules": {"hresult-integer-mix": {"exclude": ["Source/*.pas"]}}}', 'Source/Export.pas'))));
end;

{ TLocalRoutineAsCallbackTests }

function CallbackFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TLocalRoutineAsCallbackRule.Create, ASource, SystemIndex, '', 'Listen.pas');
end;

function CallbackFindings(const ASource, AConfig, APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TLocalRoutineAsCallbackRule.Create, ASource, SystemIndex, AConfig, APath);
end;

/// <summary>Unit mit TListe.Sort(Compare: TVergleich), Ereignis und Methodenreferenz; ANested sind die
/// verschachtelten Routinen von TListe.Sortieren, AStatements ihr Rumpf.</summary>
function Liste(const ANested, AStatements: string): string;
begin
  Result := 'unit Listen;'#10'interface'#10'type'#10'  TVergleich = function(A, B: Pointer): Integer;'#10 +
    '  TAktion = procedure;'#10'  TEreignis = procedure of object;'#10'  TAufgabe = reference to procedure;'#10 +
    '  TListe = class'#10'  private'#10'    FAnzahl: Integer;'#10'  public'#10 +
    '    procedure Sort(Compare: TVergleich);'#10'    procedure Ausfuehren(Aufgabe: TAufgabe; Ereignis: TEreignis);'#10 +
    '    procedure Sortieren;'#10'  end;'#10'implementation'#10'procedure TListe.Sort(Compare: TVergleich);'#10 +
    'begin'#10'end;'#10'procedure TListe.Ausfuehren(Aufgabe: TAufgabe; Ereignis: TEreignis);'#10'begin'#10'end;'#10 +
    'procedure TListe.Sortieren;'#10'var'#10'  Aktion: TAktion;'#10 + ANested + 'begin'#10 + AStatements + 'end;'#10 +
    'end.';
end;

const
  cVergleich = '  function Vergleich(A, B: Pointer): Integer;'#10'  begin'#10'    Result := 0;'#10'  end;'#10;

{ TLocalRoutineAsCallbackTests }

procedure TLocalRoutineAsCallbackTests.IssueExampleWithMoveFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Liste(cVergleich, '  Sort(Vergleich);'#10);
  mFound := CallbackFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cLocalRoutineAsCallbackRuleId, mFound[0].RuleId);
  Assert.AreEqual('Die lokale Funktion Vergleich kann nicht als Prozedurvariable übergeben werden (wie E2094).',
    mFound[0].Message);
  Assert.AreEqual(30, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Vergleich als Routine der Unit auslagern', mFound[0].Fixes[0].Title);
  mFixed := Apply(mSource, mFound[0].Fixes[0]);
  Assert.IsTrue(Pos('end;'#10'function Vergleich(A, B: Pointer): Integer;'#10'begin'#10'  Result := 0;'#10'end;'#10#10 +
    'procedure TListe.Sortieren;'#10'var'#10'  Aktion: TAktion;'#10'begin'#10'  Sort(Vergleich);', mFixed) > 0, mFixed);
  Assert.AreEqual(0, Integer(Length(CallbackFindings(mFixed))), mFixed);
end;

procedure TLocalRoutineAsCallbackTests.AssignmentAndParameterlessRoutines;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := CallbackFindings(Liste('  procedure Melden;'#10'  begin'#10'  end;'#10, '  Aktion := Melden;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die lokale Prozedur Melden kann keiner Prozedurvariablen zugewiesen werden (wie E2094).',
    mFound[0].Message);
  // Parameterlose Funktion an einen Integer: ein Aufruf.
  Assert.AreEqual(0, Integer(Length(CallbackFindings(Liste('  function Null: Integer;'#10'  begin'#10 +
    '    Result := 0;'#10'  end;'#10, '  FAnzahl := Null;'#10)))));
end;

procedure TLocalRoutineAsCallbackTests.NoMoveWhenOuterNamesAreUsed;
var
  mFound: TArray<TRuleFinding>;
begin
  // FAnzahl gehört zur Klasse: Auf Unit-Ebene wäre es unbekannt.
  mFound := CallbackFindings(Liste('  function Vergleich(A, B: Pointer): Integer;'#10'  begin'#10 +
    '    Result := FAnzahl;'#10'  end;'#10, '  Sort(Vergleich);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  // Lokale Variable der äußeren Routine.
  mFound := CallbackFindings(Liste('  function Vergleich(A, B: Pointer): Integer;'#10'  begin'#10 +
    '    Aktion := nil;'#10'    Result := 0;'#10'  end;'#10, '  Sort(Vergleich);'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
end;

procedure TLocalRoutineAsCallbackTests.AddressInTypedConstant;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := CallbackFindings('unit Zeiger;'#10'interface'#10'implementation'#10'procedure Lesen;'#10'var'#10 +
    '  Wert: Integer;'#10'const'#10'  Adresse: Pointer = @Wert;'#10'begin'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Adresse des lokalen Symbols Wert ist keine Konstante (wie E2278).', mFound[0].Message);
  // Globale Variable: erlaubt.
  Assert.AreEqual(0, Integer(Length(CallbackFindings('unit Zeiger;'#10'interface'#10'implementation'#10'var'#10 +
    '  Wert: Integer;'#10'procedure Lesen;'#10'const'#10'  Adresse: Pointer = @Wert;'#10'begin'#10'end;'#10 +
    'end.'))));
end;

procedure TLocalRoutineAsCallbackTests.CallsAndOtherTypesAreSilent;
begin
  // Aufrufe, Adresse mit @ (untypisierter Zeiger), anonyme Methode.
  Assert.AreEqual(0, Integer(Length(CallbackFindings(Liste(cVergleich, '  Vergleich(nil, nil);'#10 +
    '  FAnzahl := Vergleich(nil, nil);'#10'  Sort(function(A, B: Pointer): Integer begin Result := 0; end);'#10)))));
  // Methodenzeiger und Methodenreferenz meldet der Compiler mit anderen Codes.
  Assert.AreEqual(0, Integer(Length(CallbackFindings(Liste('  procedure Melden;'#10'  begin'#10'  end;'#10,
    '  Ausfuehren(Melden, Melden);'#10)))));
  // Routine der Unit statt lokaler Routine.
  Assert.AreEqual(0, Integer(Length(CallbackFindings(Liste('', '  Sort(Vergleich);'#10).Replace(
    'procedure TListe.Sortieren;'#10, cVergleich.Replace('  ', '') + 'procedure TListe.Sortieren;'#10)))));
end;

procedure TLocalRoutineAsCallbackTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Liste(cVergleich, '  Sort(Vergleich);'#10);
  Assert.AreEqual(1, Integer(Length(CallbackFindings(mSource, '', 'Source/Listen.pas'))));
  Assert.AreEqual(0, Integer(Length(CallbackFindings(mSource, '{"rules": {"local-routine-as-callback": "off"}}',
    'Source/Listen.pas'))));
  Assert.AreEqual(0, Integer(Length(CallbackFindings(mSource, '{"rules": {"group:compiler": "off"}}',
    'Source/Listen.pas'))));
  Assert.AreEqual(0, Integer(Length(CallbackFindings(mSource,
    '{"rules": {"local-routine-as-callback": {"exclude": ["Source/*.pas"]}}}', 'Source/Listen.pas'))));
end;

{ TInvalidVarArgumentTests }

function VarFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TInvalidVarArgumentRule.Create, ASource, SystemIndex, '', 'Zeilen.pas');
end;

function VarFindings(const ASource, AConfig, APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TInvalidVarArgumentRule.Create, ASource, SystemIndex, AConfig, APath);
end;

/// <summary>Routinen mit var-, out- und untypisierten Parametern; AStatements stehen in Bearbeiten.</summary>
function Zeilen(const AStatements: string): string;
begin
  Result := 'unit Zeilen;'#10'interface'#10'type'#10'  TZeile = class'#10'  private'#10'    FText: string;'#10 +
    '    FAnzahl: Integer;'#10'  public'#10'    property Text: string read FText write FText;'#10 +
    '    property Anzahl: Integer read FAnzahl;'#10'  end;'#10'const'#10'  Grenze = 10;'#10 +
    '  Start: Integer = 1;'#10'implementation'#10'procedure Erhoehen(var Zeichen: Char);'#10'begin'#10'end;'#10 +
    'procedure Zaehlen(var Ziel: Integer);'#10'begin'#10'end;'#10'procedure Lesen(out Ziel: Integer);'#10 +
    'begin'#10'end;'#10'procedure Fuellen(var Werte: array of Integer);'#10'begin'#10'end;'#10 +
    'procedure Leeren(out Werte: array of Integer); begin end; procedure Puffer(var Daten);'#10'begin'#10'end;'#10 +
    'procedure Anhaengen(var Text: string);'#10'begin'#10 +
    'end;'#10'function Doppelt(Zahl: Integer): Integer;'#10'begin'#10'  Result := Zahl * 2;'#10'end;'#10 +
    'procedure Bearbeiten(const Fest: Integer; Zeile: TZeile);'#10'var'#10'  S: string;'#10'  Zahl: Integer;'#10 +
    '  Feld: array[0..3] of Integer;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

{ TInvalidVarArgumentTests }

procedure TInvalidVarArgumentTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  // Das Beispiel aus #1037 (S[1] an einen var-Zeichen-Parameter) übersetzt dcc still (#1383, Cm.E2354).
  Assert.AreEqual(0, Integer(Length(VarFindings(Zeilen('  Erhoehen(S[1]);'#10)))));
  // Korrektur über eine lokale Variable am Beispiel eines Funktionsergebnisses.
  mSource := Zeilen('  Zaehlen(Doppelt(2));'#10);
  mFound := VarFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cInvalidVarArgumentRuleId, mFound[0].RuleId);
  Assert.AreEqual(43, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(10, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFixed := Apply(mSource, mFound[0].Fixes[0]);
  Assert.AreEqual(0, Integer(Length(VarFindings(mFixed))), mFixed);
end;

procedure TInvalidVarArgumentTests.ConstantsPropertiesAndResults;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := VarFindings(Zeilen('  Zaehlen(Grenze);'#10'  Zaehlen(Start);'#10'  Zaehlen(Fest);'#10 +
    '  Zaehlen(Zeile.Anzahl);'#10'  Zaehlen(Doppelt(2));'#10'  Zaehlen(5);'#10));
  Assert.AreEqual(6, Integer(Length(mFound)));
  Assert.AreEqual('Die Konstante Grenze ist keine Variable und kann nicht an einen var-Parameter übergeben ' +
    'werden (wie E2197).', mFound[0].Message);
  Assert.AreEqual('Die typisierte Konstante Start ist keine Variable und kann nicht an einen var-Parameter ' +
    'übergeben werden (wie E2197).', mFound[1].Message);
  Assert.AreEqual('Der const-Parameter Fest ist keine Variable und kann nicht an einen var-Parameter übergeben ' +
    'werden (wie E2197).', mFound[2].Message);
  Assert.AreEqual('Die Eigenschaft Zeile.Anzahl ist keine Variable und kann nicht an einen var-Parameter ' +
    'übergeben werden (wie E2197).', mFound[3].Message);
  Assert.AreEqual('Das Ergebnis von Doppelt ist keine Variable und kann nicht an einen var-Parameter übergeben ' +
    'werden (wie E2197).', mFound[4].Message);
  Assert.AreEqual('Der Wert 5 ist keine Variable und kann nicht an einen var-Parameter übergeben werden ' +
    '(wie E2197).', mFound[5].Message);
  // Ohne Rückschreiben: Die Korrektur übergibt eine Kopie.
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  // Mit {$J+} sind typisierte Konstanten beschreibbar.
  Assert.AreEqual(0, Integer(Length(VarFindings('{$J+}'#10 + Zeilen('  Zaehlen(Start);'#10)))));
end;

procedure TInvalidVarArgumentTests.OpenArraysSliceAndExpressions;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := VarFindings(Zeilen('  Fuellen(Grenze);'#10'  Fuellen([1, 2]);'#10'  Leeren(Slice(Feld, 2));'#10 +
    '  Zaehlen(Zahl + 1);'#10'  Lesen(-Zahl);'#10));
  // Slice an ein out-Open-Array übersetzt dcc (IV4, #1328) und bleibt still.
  Assert.AreEqual(4, Integer(Length(mFound)));
  Assert.AreEqual('Eine Konstante kann nicht als offenes Array an einen var-Parameter übergeben werden (wie E2192).',
    mFound[0].Message);
  Assert.AreEqual(mFound[0].Message, mFound[1].Message);
  Assert.AreEqual('An einen var-Parameter muss eine Variable übergeben werden, kein Ausdruck (wie E2036).',
    mFound[2].Message);
  Assert.AreEqual('An einen out-Parameter muss eine Variable übergeben werden, kein Ausdruck (wie E2036).',
    mFound[3].Message);
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual(1, Integer(Length(mFound[2].Fixes)));
  // Ein konstanter Ausdruck ist für Delphi 13 ein konstantes Objekt (VG3 aus Tests/DccFaelle, #1382).
  mFound := VarFindings(Zeilen('  Zaehlen(Grenze + 1);'#10'  Zaehlen(-(Grenze * 2));'#10));
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('Der konstante Ausdruck Grenze + 1 ist keine Variable und kann nicht an einen var-Parameter ' +
    'übergeben werden (wie E2197).', mFound[0].Message);
  Assert.AreEqual('Der konstante Ausdruck -(Grenze * 2) ist keine Variable und kann nicht an einen var-Parameter ' +
    'übergeben werden (wie E2197).', mFound[1].Message);
  // Slice an ein var-Open-Array übersetzt dcc (Spring4D, IV1-IV3, #1328).
  Assert.AreEqual(0, Integer(Length(VarFindings(Zeilen('  Fuellen(Slice(Feld, 2));'#10)))));
end;

procedure TInvalidVarArgumentTests.AddressOfExpression;
var
  mFound: TArray<TRuleFinding>;
begin
  // Cm.E2036: @ vor einem Rechenausdruck (#1380).
  mFound := VarFindings(Zeilen('  Puffer(Pointer(@(Zahl + 1))^);'#10'  if @(Zahl * 2) = nil then;'#10));
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('@ braucht eine Variable; (Zahl + 1) ist ein Ausdruck ohne Adresse (wie E2036).', mFound[0].Message);
  Assert.AreEqual('@ braucht eine Variable; (Zahl * 2) ist ein Ausdruck ohne Adresse (wie E2036).', mFound[1].Message);
  // Variablen, Elemente, Felder, Routinen und Dereferenzierung haben eine Adresse.
  Assert.AreEqual(0, Integer(Length(VarFindings(Zeilen('  if (@Zahl = nil) or (@(Zahl) = nil) or (@Feld[1] = nil) ' +
    'or (@Doppelt = nil) or (@S[1] = nil) or (@Zeile.FText = nil) then;'#10)))));
end;

procedure TInvalidVarArgumentTests.ProceduralAddressIsVariable;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := VarFindings('unit Lader;'#10'interface'#10'implementation'#10'type'#10 +
    '  TRechnen = function(A: Integer): Integer; stdcall;'#10'var'#10'  xRechnen: TRechnen;'#10 +
    '  xZaehlen: function: Integer;'#10'  Zahl: Integer;'#10 +
    'procedure Laden(const AName: string; var AZeiger: Pointer);'#10'begin'#10'end;'#10 +
    'procedure Tun;'#10'begin'#10'  Laden(''Rechnen'', @xRechnen);'#10'  Laden(''Zaehlen'', @xZaehlen);'#10 +
    '  Laden(''Zahl'', @Zahl);'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(16, mFound[0].Range.StartPos.Line, '@Zahl');
end;

procedure TInvalidVarArgumentTests.AddressOfProcedureVariableIsVariable;
begin
  Assert.AreEqual(0, Integer(Length(VarFindings('unit Haken;'#10'interface'#10'implementation'#10'type'#10 +
    '  TOeffnen = function(A: Integer): Boolean; stdcall;'#10'var'#10'  Alt: TOeffnen;'#10 +
    'procedure Einhaengen(Neu: Pointer; var Original: Pointer);'#10'begin'#10'end;'#10 +
    'function Oeffne(A: Integer): Boolean; stdcall;'#10'begin'#10'  Result := False;'#10'end;'#10 +
    'procedure Lauf;'#10'begin'#10'  Einhaengen(@Oeffne, @Alt);'#10'end;'#10'end.'))));
end;

procedure TInvalidVarArgumentTests.PropertyFixWritesBack;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Zeilen('  Anhaengen(Zeile.Text);'#10);
  mFound := VarFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFixed := Apply(mSource, mFound[0].Fixes[0]);
  Assert.IsTrue(Pos('  Wert: string;'#10'begin'#10'  Wert := Zeile.Text;'#10'  Anhaengen(Wert);'#10 +
    '  Zeile.Text := Wert;'#10, mFixed) > 0, mFixed);
  // out: ohne Zuweisung vorab; Anzahl hat kein write, also kein Rückschreiben.
  mSource := Zeilen('  Lesen(Zeile.Anzahl);'#10);
  mFound := VarFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  mFixed := Apply(mSource, mFound[0].Fixes[0]);
  Assert.IsTrue(Pos('  Wert: Integer;'#10'begin'#10'  Lesen(Wert);'#10'end;', mFixed) > 0, mFixed);
end;

procedure TInvalidVarArgumentTests.VariablesAndUntypedParametersAreSilent;
begin
  Assert.AreEqual(0, Integer(Length(VarFindings(Zeilen('  Zaehlen(Zahl);'#10'  Lesen(Feld[0]);'#10 +
    '  Puffer(S[1]);'#10'  Inc(Zahl);'#10'  Zaehlen(Integer(Zahl));'#10'  Fuellen(Feld);'#10 +
    '  Zahl := Doppelt(Grenze);'#10'  Zaehlen(Zeile.FAnzahl);'#10'  Anhaengen(S);'#10)))));
end;

procedure TInvalidVarArgumentTests.NestedRoutineParametersFromTree;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := VarFindings('unit Innen;'#10'interface'#10'implementation'#10'procedure Aussen;'#10'var'#10 +
    '  Z: Integer;'#10'  procedure Setzen(const A: string; var Ziel, Zweit: Integer; out C: Integer; ' +
    'constref D: Integer; E: Integer);'#10'  begin'#10'  end;'#10'begin'#10'  Setzen(''x'', 5, Z, Z, Z, 1);'#10 +
    '  Setzen(''x'', Z, Z, 7, Z, 1);'#10'  Setzen(''x'', Z, 3, Z, 4, 1);'#10'end;'#10'end.');
  // Zweit steht im selben Kopfteil wie Ziel und ist ebenfalls var; constref D und E nehmen Werte an.
  Assert.AreEqual('10:14 Der Wert 5 ist keine Variable und kann nicht an einen var-Parameter übergeben werden ' +
    '(wie E2197).|11:20 Der Wert 7 ist keine Variable und kann nicht an einen out-Parameter übergeben werden ' +
    '(wie E2197).|12:17 Der Wert 3 ist keine Variable und kann nicht an einen var-Parameter übergeben werden ' +
    '(wie E2197).|', TRuleAssert.PositionMessages(mFound));
end;

procedure TInvalidVarArgumentTests.RoutinesFromIndex;
var
  mIndex: ISymbolIndex;
  mFound: TArray<TRuleFinding>;
begin
  mIndex := SystemIndex;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Fremd;'#10'interface'#10'type'#10'  TLeser = class'#10 +
    '    class procedure Holen(out A: Integer); overload;'#10 +
    '    class procedure Holen(A: Integer; out B: Integer); overload;'#10'  end;'#10 +
    'procedure Setzen(var A: Integer; B: Integer = 0);'#10'implementation'#10'end.', 'C:\Projekt\Fremd.pas', nil));
  // Überladungen aus einer anderen Unit: Die Auswahl kennt Atlas nicht sicher, also still.
  mFound := TRuleAssert.IndexFindings(TInvalidVarArgumentRule.Create, 'unit Nutzer;'#10'interface'#10 +
    'implementation'#10'uses'#10'  Fremd;'#10'procedure Tun;'#10'var'#10'  Zahl: Integer;'#10'begin'#10 +
    '  TLeser.Holen(5, Zahl);'#10'  Setzen(Zahl, 2);'#10'  Setzen(3);'#10'end;'#10'end.', mIndex, '', 'Nutzer.pas');
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(11, mFound[0].Range.StartPos.Line);
end;

procedure TInvalidVarArgumentTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Zeilen('  Zaehlen(Doppelt(2));'#10);
  Assert.AreEqual(1, Integer(Length(VarFindings(mSource, '', 'Source/Zeilen.pas'))));
  Assert.AreEqual(0, Integer(Length(VarFindings(mSource, '{"rules": {"invalid-var-argument": "off"}}',
    'Source/Zeilen.pas'))));
  Assert.AreEqual(0, Integer(Length(VarFindings(mSource, '{"rules": {"group:compiler": "off"}}',
    'Source/Zeilen.pas'))));
  Assert.AreEqual(0, Integer(Length(VarFindings(mSource,
    '{"rules": {"invalid-var-argument": {"exclude": ["Source/*.pas"]}}}', 'Source/Zeilen.pas'))));
end;

{ TConditionNotBooleanTests }

function ConditionFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TConditionNotBooleanRule.Create, ASource, SystemIndex, '', 'Bedingungen.pas');
end;

function ConditionFindings(const ASource, AConfig, APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TConditionNotBooleanRule.Create, ASource, SystemIndex, AConfig, APath);
end;

/// <summary>Liste mit Count, Rest und Leer; AStatements stehen in Pruefen (ab Zeile 24).</summary>
function Bedingungen(const AStatements: string): string;
begin
  Result := 'unit Bedingungen;'#10'interface'#10'type'#10'  TListe = class'#10'  public'#10'    Count: Integer;'#10 +
    '    function Rest: Int64;'#10'    function Leer: Boolean;'#10'  end;'#10'  PZahl = ^Integer;'#10 +
    'implementation'#10'function TListe.Rest: Int64;'#10'begin'#10'  Result := 0;'#10'end;'#10 +
    'function TListe.Leer: Boolean;'#10'begin'#10'  Result := Count = 0;'#10'end;'#10'procedure Verarbeiten;'#10 +
    'begin'#10'end;'#10'procedure Pruefen(Liste: TListe; Zeiger: PZahl; P: Pointer; S: string; B: LongBool; ' +
    'D: Double);'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

{ TConditionNotBooleanTests }

procedure TConditionNotBooleanTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Bedingungen('  if Liste.Count then'#10'    Verarbeiten;'#10);
  mFound := ConditionFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cConditionNotBooleanRuleId, mFound[0].RuleId);
  Assert.AreEqual('Die Bedingung ist Integer, nicht Boolean (wie E2012).', mFound[0].Message);
  Assert.AreEqual(24, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(5, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(2, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Liste.Count <> 0', mFound[0].Fixes[0].Title);
  Assert.IsFalse(mFound[0].Fixes[0].Alternative);
  Assert.AreEqual('Liste.Count > 0', mFound[0].Fixes[1].Title);
  Assert.IsTrue(mFound[0].Fixes[1].Alternative);
  mFixed := Apply(mSource, mFound[0].Fixes[1]);
  Assert.AreEqual(Bedingungen('  if Liste.Count > 0 then'#10'    Verarbeiten;'#10), mFixed);
  Assert.AreEqual(0, Integer(Length(ConditionFindings(mFixed))), mFixed);
end;

procedure TConditionNotBooleanTests.LoopsPointersStringsAndClasses;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := ConditionFindings(Bedingungen('  while Liste.Rest do'#10'    Verarbeiten;'#10'  repeat'#10 +
    '    Verarbeiten;'#10'  until Zeiger;'#10'  if P then'#10'    Verarbeiten;'#10'  if (S) then'#10 +
    '    Verarbeiten;'#10'  if D then'#10'    Verarbeiten;'#10'  if Liste then'#10'    Verarbeiten;'#10));
  Assert.AreEqual(6, Integer(Length(mFound)));
  Assert.AreEqual('Die Bedingung ist Int64, nicht Boolean (wie E2012).', mFound[0].Message);
  Assert.AreEqual('Die Bedingung ist PZahl, nicht Boolean (wie E2012).', mFound[1].Message);
  Assert.AreEqual('Zeiger <> nil', mFound[1].Fixes[0].Title);
  Assert.AreEqual('Assigned(Zeiger)', mFound[1].Fixes[1].Title);
  Assert.AreEqual('Die Bedingung ist Pointer, nicht Boolean (wie E2012).', mFound[2].Message);
  Assert.AreEqual('Die Bedingung ist string, nicht Boolean (wie E2012).', mFound[3].Message);
  Assert.AreEqual('(S) <> ''''', mFound[3].Fixes[0].Title);
  Assert.AreEqual(1, Integer(Length(mFound[3].Fixes)));
  Assert.AreEqual('Die Bedingung ist Double, nicht Boolean (wie E2012).', mFound[4].Message);
  Assert.AreEqual('Die Bedingung ist TListe, nicht Boolean (wie E2012).', mFound[5].Message);
  Assert.AreEqual('Assigned(Liste)', mFound[5].Fixes[1].Title);
  // Bedingter Ausdruck (ab Delphi 13).
  mFound := ConditionFindings(Bedingungen('  D := if Liste.Count then 1 else 0;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Bedingung ist Integer, nicht Boolean (wie E2012).', mFound[0].Message);
end;

procedure TConditionNotBooleanTests.BooleansAndUnknownTypesAreSilent;
begin
  Assert.AreEqual(0, Integer(Length(ConditionFindings(Bedingungen('  if B then'#10'    Verarbeiten;'#10 +
    '  if Liste.Leer then'#10'    Verarbeiten;'#10'  if not Liste.Leer then'#10'    Verarbeiten;'#10 +
    '  while (Liste.Count <> 0) and B do'#10'    Verarbeiten;'#10'  if Unbekannt then'#10'    Verarbeiten;'#10 +
    '  repeat'#10'    Verarbeiten;'#10'  until Liste.Count > 3;'#10)))));
end;

procedure TConditionNotBooleanTests.OverloadChosenByAliasArgument;
const
  // Wie FileAge der RTL: Die erste Überladung liefert LongInt, die mit out-Parameter vom Alias-Typ Boolean.
  cSource =
    'unit Bedingungen;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TDatum = type Double;'#10 +
    'function Alter(const AName: string): LongInt; overload;'#10 +
    'function Alter(const AName: string; out ADatum: TDatum; AFolgen: Boolean = True): Boolean; overload;'#10 +
    'implementation'#10 +
    'function Alter(const AName: string): LongInt;'#10 +
    'begin'#10 +
    '  Result := 0;'#10 +
    'end;'#10 +
    'function Alter(const AName: string; out ADatum: TDatum; AFolgen: Boolean): Boolean;'#10 +
    'begin'#10 +
    '  ADatum := 0;'#10 +
    '  Result := False;'#10 +
    'end;'#10 +
    'procedure Pruefen(const AName: string);'#10 +
    'var'#10 +
    '  Datum: TDatum;'#10 +
    'begin'#10 +
    '  if Alter(AName, Datum) then'#10 +
    '    Datum := 1;'#10 +
    '  if Alter(AName) then'#10 +
    '    Datum := 2;'#10 +
    'end;'#10 +
    'end.';
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := ConditionFindings(cSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Bedingung ist LongInt, nicht Boolean (wie E2012).', mFound[0].Message);
  Assert.AreEqual(22, mFound[0].Range.StartPos.Line);
end;

procedure TConditionNotBooleanTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Bedingungen('  if Liste.Count then'#10'    Verarbeiten;'#10);
  Assert.AreEqual(1, Integer(Length(ConditionFindings(mSource, '', 'Source/Bedingungen.pas'))));
  Assert.AreEqual(0, Integer(Length(ConditionFindings(mSource, '{"rules": {"condition-not-boolean": "off"}}',
    'Source/Bedingungen.pas'))));
  Assert.AreEqual(0, Integer(Length(ConditionFindings(mSource, '{"rules": {"group:compiler": "off"}}',
    'Source/Bedingungen.pas'))));
  Assert.AreEqual(0, Integer(Length(ConditionFindings(mSource,
    '{"rules": {"condition-not-boolean": {"exclude": ["Source/*.pas"]}}}', 'Source/Bedingungen.pas'))));
end;

{ TForInNotEnumerableTests }

function ForInFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TForInNotEnumerableRule.Create, ASource, SystemIndex, '', 'Schleifen.pas');
end;

function ForInFindings(const ASource, AConfig, APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.IndexFindings(TForInNotEnumerableRule.Create, ASource, SystemIndex, AConfig, APath);
end;

/// <summary>Typen mit und ohne Enumerator; AStatements stehen in Laufen (ab Zeile 45).</summary>
function Schleifen(const AStatements: string): string;
begin
  Result := 'unit Schleifen;'#10'interface'#10'type'#10'  TDataSet = class'#10'  end;'#10'  TFeld = class'#10 +
    '  end;'#10'  TFeldEnumerator = class'#10'  public'#10'    function MoveNext: Boolean;'#10 +
    '    function GetCurrent: TFeld;'#10'    property Current: TFeld read GetCurrent;'#10'  end;'#10 +
    '  TFields = class'#10'  public'#10'    Dataset: TDataSet;'#10'    Count: Integer;'#10 +
    '    function GetEnumerator: TFeldEnumerator;'#10'  end;'#10'  TOhneCurrent = class'#10'  public'#10 +
    '    function MoveNext: Boolean;'#10'  end;'#10'  THalb = class'#10'  public'#10 +
    '    function GetEnumerator: TOhneCurrent;'#10'  end;'#10'  TListe = class(TFields)'#10'  end;'#10 +
    '  TMitCount = class'#10'  public'#10'    Count: Integer;'#10'  end;'#10'  TPunkt = record'#10 +
    '    X: Integer;'#10'  end;'#10'  TFremd = class(TUnbekannt)'#10'  end;'#10'implementation'#10 +
    'procedure Laufen(Felder: TFields; Halb: THalb; Liste: TListe; MitCount: TMitCount; Punkt: TPunkt; ' +
    'Fremd: TFremd; N: Integer; S: string; A: array of Integer);'#10'var'#10'  O: TObject;'#10'  I: Integer;'#10 +
    '  C: Char;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

{ TForInNotEnumerableTests }

procedure TForInNotEnumerableTests.IssueExample;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := ForInFindings(Schleifen('  for O in Felder.Dataset do'#10'    O.Free;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cForInNotEnumerableRuleId, mFound[0].RuleId);
  Assert.AreEqual('TDataSet hat keinen Enumerator; for-in ist hier nicht möglich (wie E2430).', mFound[0].Message);
  Assert.AreEqual(45, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(11, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
end;

procedure TForInNotEnumerableTests.NumbersRecordsAndIncompleteEnumerators;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := ForInFindings(Schleifen('  for O in MitCount do'#10'    O.Free;'#10'  for I in N do'#10'    Inc(I);'#10 +
    '  for O in Punkt do'#10'    O.Free;'#10'  for O in Halb do'#10'    O.Free;'#10));
  Assert.AreEqual(4, Integer(Length(mFound)));
  Assert.AreEqual('TMitCount hat keinen Enumerator; for-in ist hier nicht möglich; stattdessen über Count mit ' +
    'Index durchlaufen (wie E2430).', mFound[0].Message);
  Assert.AreEqual('Integer hat keinen Enumerator; for-in ist hier nicht möglich (wie E2430).', mFound[1].Message);
  Assert.AreEqual('TPunkt hat keinen Enumerator; for-in ist hier nicht möglich (wie E2430).', mFound[2].Message);
  Assert.AreEqual('Der Enumerator TOhneCurrent von THalb hat kein öffentliches Current; for-in ist hier nicht ' +
    'möglich (wie E2431).', mFound[3].Message);
end;

procedure TForInNotEnumerableTests.EnumerableAndUnknownTypesAreSilent;
begin
  Assert.AreEqual(0, Integer(Length(ForInFindings(Schleifen('  for O in Felder do'#10'    O.Free;'#10 +
    '  for O in Liste do'#10'    O.Free;'#10'  for C in S do'#10'    Inc(I);'#10'  for I in A do'#10 +
    '    Inc(I);'#10'  for O in Fremd do'#10'    O.Free;'#10'  for O in Unbekannt do'#10'    O.Free;'#10)))));
end;

procedure TForInNotEnumerableTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Schleifen('  for O in Felder.Dataset do'#10'    O.Free;'#10);
  Assert.AreEqual(1, Integer(Length(ForInFindings(mSource, '', 'Source/Schleifen.pas'))));
  Assert.AreEqual(0, Integer(Length(ForInFindings(mSource, '{"rules": {"for-in-not-enumerable": "off"}}',
    'Source/Schleifen.pas'))));
  Assert.AreEqual(0, Integer(Length(ForInFindings(mSource, '{"rules": {"group:compiler": "off"}}',
    'Source/Schleifen.pas'))));
  Assert.AreEqual(0, Integer(Length(ForInFindings(mSource,
    '{"rules": {"for-in-not-enumerable": {"exclude": ["Source/*.pas"]}}}', 'Source/Schleifen.pas'))));
end;

{ TTypeCheckTypesTests }

procedure TTypeCheckTypesTests.NormalizedTypeAndDynamicArrayText;
begin
  Assert.AreEqual('TArray<Integer>', NormalizedType(' TArray <Integer> '));
  Assert.IsTrue(IsDynamicArrayText('array of Double'));
  Assert.IsTrue(IsDynamicArrayText('TArray < string >'));
  Assert.IsTrue(IsDynamicArrayText('System.TArray<Byte>'));
  Assert.IsFalse(IsDynamicArrayText('array of const'));
  Assert.IsFalse(IsDynamicArrayText('array[0..1] of Integer'));
  Assert.IsFalse(IsDynamicArrayText('TList<Integer>'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDynamicArrayMisuseTests);
  TDUnitX.RegisterTestFixture(TLocalRoutineAsCallbackTests);
  TDUnitX.RegisterTestFixture(THresultIntegerMixTests);
  TDUnitX.RegisterTestFixture(TInvalidVarArgumentTests);
  TDUnitX.RegisterTestFixture(TConditionNotBooleanTests);
  TDUnitX.RegisterTestFixture(TForInNotEnumerableTests);
  TDUnitX.RegisterTestFixture(TTypeCheckTypesTests);

end.
