unit Rules.Internals.Builtin.Declarations.Tests;

// Tests für declared-not-implemented und implemented-not-declared (#124) sowie
// signature-mismatch (#996) mit dem Angleichen abweichender Köpfe (#100):
// Beispiel aus dem Issue, Anzahl, Ergebnistyp, Namen, Modifizierer,
// Aufrufkonvention, nächstliegende Überladung, Abschalten und Ausnahmen;
// Typaliase, Qualifizierer, Kommentare, Attribute und {$IFDEF} im Kopf (#1324);
// interface-not-implemented (#1000): fehlende Interface-Methoden (E2291),
// abweichender Kopf (E2211, schlichte Typaliase gelten als ihr Ziel),
// Zuordnung ohne Interface (E2265), geerbte
// Methoden, Zuordnungen, implements und unbekannte Vorfahren.
// field-after-method (#986): Beispiel mit beiden Korrekturen, Attribute und
// Kommentare wandern mit, Records mit var zuerst, Feld neben anderem auf der
// Zeile, neue Abschnitte und var, Zweige bedingter Übersetzung, Abschalten.
// overload-directive-missing (#987): Beispiel mit Korrektur, E2267, E2252,
// E2301, Routinen der Unit über interface und implementation, verschachtelte
// Routinen, stille Fälle (var, Generika, Operatoren, forward, {$IF}-Zweige).
// default-parameter (#976): Beispiel mit Überladungen in Deklaration und Rumpf,
// Methoden mit mehreren Standardwerten, Routinen nur im implementation-Teil,
// Meldung ohne Korrektur bei vorgegebener Signatur, Abschalten.
// duplicate-declaration (#988): Beispiel mit Korrekturen, Bereiche (Routine,
// Typ, Record mit variantem Teil, Unit), uses mit checkUses, stille Fälle und
// Optionen.
// Sonderformen der Deklaration (#1325): die Minimalfälle F02, F03, F06, F07,
// F13 und F18 aus #1325 sowie asm- und external-Rümpfe, override und ein
// gleichnamiger generischer Typ neben dem nicht generischen sind still; echte Überladungen ohne overload und fehlende
// Rümpfe werden weiter
// gemeldet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDeclarationRulesTests = class
  public
    [Test]
    procedure MissingBodyReportsWithFix;
    /// <summary>Die Einfügestelle des Rumpfs ist die weitere Stelle des Befunds (#2569).</summary>
    [Test]
    procedure MissingBodyPointsToInsertionPlace;
    [Test]
    procedure ImplementedMethodIsSilent;
    /// <summary>Auskommentierte Direktive (procedure Lauf; virtual; {abstract;}): Die Methode ist nicht abstrakt,
    /// ihr Rumpf gehört zur Deklaration, ein fehlender Rumpf wird gemeldet.</summary>
    [Test]
    procedure DirectiveInCommentDoesNotCount;
    [Test]
    procedure CommentedOutAbstractIsNotAbstract;
    [Test]
    procedure MissingOverloadIsReported;
    [Test]
    procedure AbstractAndExternalAreSilent;
    [Test]
    procedure GenericTypeIsSilent;
    [Test]
    procedure ConditionalDeclarationIsSilent;
    [Test]
    procedure IncludeLowersConfidence;
    [Test]
    procedure BodiesInIncludeFilesCount;
    [Test]
    procedure BodyWithoutDeclarationReports;
    [Test]
    procedure FixAddsDeclarationToExistingPrivate;
    [Test]
    procedure FixCreatesPrivateSection;
    [Test]
    procedure GlobalRoutineIsSilent;
    [Test]
    procedure ModifierMismatchAlignsBothWays;
    [Test]
    procedure SyncActionCanBeSwitchedOff;
    [Test]
    procedure DefaultsStayInDeclaration;
    [Test]
    procedure AmbiguousOverloadOffersNoAlignment;
    [Test]
    procedure SignatureMismatchIssueExample;
    [Test]
    procedure SignatureMismatchVariants;
    [Test]
    procedure SignatureMismatchOffAndExclude;
    [Test]
    procedure SignatureMismatchBuiltinAliases;
    [Test]
    procedure SignatureMismatchCommentsAndAttributes;
    [Test]
    procedure SignatureMismatchConditionalHeader;
    [Test]
    procedure SignatureMismatchAliasesFromIndex;
    /// <summary>Im Methodenkopf eines verschachtelten Typs gilt wie bei dcc zuerst der verschachtelte Typ des
    /// umgebenden Typs, nicht der gleichnamige Typ aus dem uses (TTrack.TThumb vor Fremd.TThumb).</summary>
    [Test]
    procedure SignatureMismatchNestedTypeHidesUsedType;
    [Test]
    procedure SignatureMismatchUnitRoutine;
    [Test]
    procedure InterfaceIssueExample;
    [Test]
    procedure InterfaceImplementationsThatCount;
    [Test]
    procedure InterfaceUnknownAncestorIsSilent;
    [Test]
    procedure InterfaceDifferentSignature;
    [Test]
    procedure InterfaceAliasParameters;
    /// <summary>Typargumente des Interfaces in der Vorfahrenliste werden vor dem Vergleich eingesetzt, auch an
    /// zweiter Stelle, verschachtelt, mit mehreren Typparametern und über geerbte Interfaces.</summary>
    [Test]
    procedure InterfaceGenericArguments;
    [Test]
    procedure InterfaceResolutionForUnlistedInterface;
    [Test]
    procedure InterfaceOffAndExclude;
    /// <summary>declared-not-implemented, implemented-not-declared und signature-mismatch teilen sich die Zuordnung
    /// je Datei (#1477): Ein gemeinsamer Lauf liefert dieselben Treffer und Korrekturen wie je ein Lauf.</summary>
    [Test]
    procedure SharedMatchingSameAsSeparateRuns;
    /// <summary>#1477: 5 000 Methoden in 50 Klassen und 1 000 Routinen mit fehlenden, überzähligen und
    /// abweichenden Rümpfen bleiben je Regel unter einer Schranke; vorher wuchs die Zeit quadratisch.</summary>
    [Test]
    [Category('Benchmark')]
    procedure LargeUnitStaysFast;
  end;

  /// <summary>Regeln zu Feldreihenfolge, Überladungen, Sonderformen und doppelten Deklarationen.</summary>
  [TestFixture]
  TDeclarationOrderRulesTests = class
  public
    [Test]
    procedure FieldAfterMethodIssueExample;
    [Test]
    procedure FieldAfterMethodVariants;
    [Test]
    procedure FieldAfterMethodSilentCases;
    [Test]
    procedure FieldAfterMethodConditional;
    [Test]
    procedure FieldAfterMethodOffAndExclude;
    [Test]
    procedure OverloadIssueExample;
    [Test]
    procedure OverloadVariants;
    [Test]
    procedure OverloadSilentCases;
    [Test]
    procedure OverloadOffAndExclude;
    [Test]
    procedure SpecialFormClassConstructor;
    [Test]
    procedure SpecialFormMethodResolution;
    [Test]
    procedure SpecialFormGenericConstraints;
    [Test]
    procedure SpecialFormEmptyParentheses;
    [Test]
    procedure SpecialFormShortImplementation;
    [Test]
    procedure SpecialFormOpenArrayElementType;
    [Test]
    procedure SpecialFormAsmExternalAndOverride;
    [Test]
    procedure SpecialFormGenericNamesake;
    [Test]
    procedure SpecialFormCounterChecks;
    [Test]
    procedure DuplicateDeclarationIssueExample;
    [Test]
    procedure DuplicateDeclarationScopes;
    [Test]
    procedure DuplicateDeclarationUses;
    [Test]
    procedure DuplicateDeclarationSilentCases;
    [Test]
    procedure DuplicateDeclarationOverloadedDefaultProperty;
    [Test]
    procedure DuplicateDeclarationOptions;
  end;

  /// <summary>Regeln zu Variant-Feldern, zu großen Typen und Standardparametern.</summary>
  [TestFixture]
  TDeclarationTypeRulesTests = class
  public
    [Test]
    procedure VariantManagedIssueExample;
    [Test]
    procedure VariantManagedKinds;
    [Test]
    procedure VariantManagedMoveFixes;
    [Test]
    procedure VariantManagedGenericAndFile;
    [Test]
    procedure VariantManagedFromIndex;
    [Test]
    procedure VariantManagedSilentCases;
    [Test]
    procedure VariantManagedOffAndExclude;
    [Test]
    procedure TypeTooLargeIssueExample;
    [Test]
    procedure TypeTooLargeRecordsAndNames;
    [Test]
    procedure TypeTooLargeGenericInstance;
    [Test]
    procedure TypeTooLargeSilentCases;
    [Test]
    procedure TypeTooLargeOffAndExclude;
    [Test]
    procedure DefaultParameterReportedWithFix;
    [Test]
    procedure DefaultParameterMethodWithSeveral;
    [Test]
    procedure DefaultParameterImplementationOnly;
    /// <summary>Sicher (für --fix) nur, wo keine andere Unit die Routine sieht.</summary>
    [Test]
    procedure DefaultParameterSafeOnlyInsideUnit;
    [Test]
    procedure DefaultParameterWithoutFix;
    [Test]
    procedure DefaultParameterSwitchedOff;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Rules.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Rules.Internals.Builtin.Declarations,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Engine,
  Rules.Internals.Profiles,
  Atlas.Tests.TextEdits,
  Atlas.Tests.SourceText,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

function ClassUnit(const AMembers, AImplementation: string; const AHead: string): string; overload;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  ' + AHead + #10 + AMembers + #10'  end;'#10 +
    'implementation'#10 + AImplementation + #10'end.';
end;

function ClassUnit(const AMembers, AImplementation: string): string; overload;
begin
  Result := ClassUnit(AMembers, AImplementation, 'TFoo = class');
end;

/// <summary>Wendet die erste Korrektur des ersten Treffers an (Zeilen mit #10, Einfügung in einer Zeile).</summary>
function ApplyFirstFix(const AText: string; const AFindings: TArray<TRuleFinding>): string;
var
  mLines: TArray<string>;
  mEdit: TTextEdit;
  mLine: string;
begin
  mEdit := AFindings[0].Fixes[0].Edits[0];
  mLines := AText.Split([#10]);
  mLine := mLines[mEdit.Range.StartPos.Line];
  mLines[mEdit.Range.StartPos.Line] := Copy(mLine, 1, mEdit.Range.StartPos.Character) + mEdit.NewText +
    Copy(mLine, mEdit.Range.EndPos.Character + 1, MaxInt);
  Result := string.Join(#10, mLines);
end;

{ TDeclarationRulesTests }

procedure TDeclarationRulesTests.MissingBodyPointsToInsertionPlace;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf(A: Integer);', ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Related)));
  Assert.AreEqual('hier käme der Rumpf', mFindings[0].Related[0].Message);
  // Die Einfügestelle ist die der Korrektur.
  Assert.AreEqual(mFindings[0].Fixes[0].Edits[0].Range.StartPos.Line, mFindings[0].Related[0].Range.StartPos.Line);
  Assert.IsTrue(mFindings[0].Related[0].Range.StartPos.Line > mFindings[0].Range.StartPos.Line);
  mFindings := nil;
end;

procedure TDeclarationRulesTests.MissingBodyReportsWithFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf(A: Integer);', ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.Contains(mFindings[0].Message, 'TFoo.Lauf');
  Assert.AreEqual(4, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.Contains(mFindings[0].Fixes[0].Edits[0].NewText, 'procedure TFoo.Lauf(A: Integer);');
end;

procedure TDeclarationRulesTests.ImplementedMethodIsSilent;
begin
  TRuleAssert.Silent(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf(A: Integer);', 'procedure TFoo.Lauf(A: Integer);'#10'begin'#10'end;'));
  TRuleAssert.Silent(TImplementedNotDeclaredRule.Create,
    ClassUnit('    procedure Lauf(A: Integer);', 'procedure TFoo.Lauf(A: Integer);'#10'begin'#10'end;'));
end;

procedure TDeclarationRulesTests.DirectiveInCommentDoesNotCount;
begin
  TRuleAssert.Silent(TImplementedNotDeclaredRule.Create,
    ClassUnit('    procedure Lauf; virtual; {abstract;}', 'procedure TFoo.Lauf;'#10'begin'#10'end;'));
  TRuleAssert.Silent(TImplementedNotDeclaredRule.Create,
    ClassUnit('    procedure Lauf; virtual; // abstract', 'procedure TFoo.Lauf;'#10'begin'#10'end;'));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf; virtual; (* abstract; *)', '')))));
end;

procedure TDeclarationRulesTests.CommentedOutAbstractIsNotAbstract;
begin
  // virtual;// abstract; ist eine gewöhnliche virtuelle Methode: Der Rumpf gehört zur Deklaration.
  TRuleAssert.Silent(TImplementedNotDeclaredRule.Create,
    ClassUnit('    procedure Lauf(A: Integer); virtual;//  abstract;',
      'procedure TFoo.Lauf('#10'  A: Integer);'#10'begin'#10'end;'));
  TRuleAssert.Reports(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf(A: Integer); virtual; { abstract; }', ''));
end;

procedure TDeclarationRulesTests.MissingOverloadIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf(A: Integer); overload;'#10'    procedure Lauf(const S: string); overload;',
      'procedure TFoo.Lauf(A: Integer);'#10'begin'#10'end;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Line);
end;

procedure TDeclarationRulesTests.AbstractAndExternalAreSilent;
begin
  TRuleAssert.Silent(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf; virtual; abstract;'#10'    procedure Fremd; external ''x.dll'';', ''));
end;

procedure TDeclarationRulesTests.GenericTypeIsSilent;
begin
  TRuleAssert.Silent(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf(A: T);', '', 'TFoo<T> = class'));
end;

procedure TDeclarationRulesTests.ConditionalDeclarationIsSilent;
begin
  TRuleAssert.Silent(TDeclaredNotImplementedRule.Create,
    ClassUnit('{$IFDEF DEBUG}'#10'    procedure Lauf;'#10'{$ENDIF}', ''));
end;

procedure TDeclarationRulesTests.IncludeLowersConfidence;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TDeclaredNotImplementedRule.Create,
    ClassUnit('    procedure Lauf;', '{$I Teile.inc}'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
end;

/// <summary>Liest Teile.delphi.inc (Rumpf TFoo.Lauf, bindet Tiefer.inc ein) und Tiefer.inc (Rumpf
/// TFoo.TInnen&lt;T&gt;.Weiter); Teile.fpc.inc fehlt.</summary>
function IncludeReader: TRuleFileReader;
begin
  Result :=
    function(const AName: string; out AData: TBytes): Boolean
    begin
      Result := True;
      if SameText(AName, 'Teile.delphi.inc') then
      begin
        AData := TEncoding.UTF8.GetBytes('{$I Tiefer.inc}'#10'function TFoo.Lauf: Integer;'#10'begin'#10 +
          '  Result := 1;'#10'end;'#10);
      end
      else if SameText(AName, 'Tiefer.inc') then
      begin
        AData := TEncoding.UTF8.GetBytes('procedure TFoo.TInnen<T>.Weiter;'#10'begin'#10'end;'#10);
      end
      else
      begin
        Result := False;
      end;
    end;
end;

procedure TDeclarationRulesTests.BodiesInIncludeFilesCount;
var
  mContext: TRuleContext;
  mFindings: TArray<TRuleFinding>;
begin
  // Wie mORMot: Rümpfe in einer Include-Datei des implementation-Teils, je Compiler eine eigene.
  mContext := TRuleAssert.EmptyContext;
  mContext.RelativePath := 'U.pas';
  mContext.FileName := 'C:\P\U.pas';
  mContext.Text := 'unit U;'#10'interface'#10'type'#10'  TFoo = class'#10'  public type'#10 +
    '    TInnen<T> = class'#10'      procedure Weiter;'#10'    end;'#10'  public'#10 +
    '    function Lauf: Integer;'#10'    procedure Rest;'#10'  end;'#10'implementation'#10 +
    '{$IFDEF FPC}'#10'  {$include Teile.fpc.inc}'#10'{$ELSE}'#10'  {$include Teile.delphi.inc}'#10'{$ENDIF}'#10'end.';
  // Mit (): ohne Klammern nimmt Delphi die Funktion selbst statt ihres Ergebnisses (E2010).
  mContext.ReadFile := IncludeReader();
  mFindings := TRuleAssert.ContextFindings(TDeclaredNotImplementedRule.Create, mContext, '');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'TFoo.Rest');
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
end;

procedure TDeclarationRulesTests.BodyWithoutDeclarationReports;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TImplementedNotDeclaredRule.Create,
    ClassUnit('    procedure Lauf;', 'procedure TFoo.Lauf;'#10'begin'#10'end;'#10 +
      'procedure TFoo.Extra(A: Integer);'#10'begin'#10'end;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'TFoo.Extra');
end;

procedure TDeclarationRulesTests.FixAddsDeclarationToExistingPrivate;
var
  mSource, mFixed: string;
begin
  mSource := ClassUnit('  private'#10'    FWert: Integer;', 'function TFoo.Extra(A: Integer): string;'#10'begin'#10'end;');
  mFixed := ApplyFirstFix(mSource, TRuleAssert.Findings(TImplementedNotDeclaredRule.Create, mSource));
  Assert.AreEqual(ClassUnit('  private'#10'    function Extra(A: Integer): string;'#10'    FWert: Integer;',
    'function TFoo.Extra(A: Integer): string;'#10'begin'#10'end;'), mFixed);
  Assert.IsTrue(TTestSource.Parses(mFixed));
end;

procedure TDeclarationRulesTests.FixCreatesPrivateSection;
var
  mSource, mFixed: string;
begin
  mSource := ClassUnit('  public'#10'    procedure Lauf;', 'procedure TFoo.Lauf;'#10'begin'#10'end;'#10 +
    'procedure TFoo.Extra;'#10'begin'#10'end;');
  mFixed := ApplyFirstFix(mSource, TRuleAssert.Findings(TImplementedNotDeclaredRule.Create, mSource));
  Assert.AreEqual(ClassUnit('  public'#10'    procedure Lauf;'#10'  private'#10'    procedure Extra;',
    'procedure TFoo.Lauf;'#10'begin'#10'end;'#10'procedure TFoo.Extra;'#10'begin'#10'end;'), mFixed);
  Assert.IsTrue(TTestSource.Parses(mFixed));
  TRuleAssert.Silent(TImplementedNotDeclaredRule.Create, mFixed);
end;

procedure TDeclarationRulesTests.GlobalRoutineIsSilent;
begin
  TRuleAssert.Silent(TImplementedNotDeclaredRule.Create,
    'unit U;'#10'interface'#10'implementation'#10'procedure Hilfe;'#10'begin'#10'end;'#10'end.');
end;

procedure TDeclarationRulesTests.ModifierMismatchAlignsBothWays;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ClassUnit('    procedure Foo(A: Integer);', 'procedure TFoo.Foo(const A: Integer);'#10'begin'#10'end;');
  mFindings := TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Foo weicht von der Deklaration ab: A mit const (wie E2037).', mFindings[0].Message);
  // Rumpf angleichen zuerst, die Deklaration als zweite Aktion.
  Assert.AreEqual(2, Integer(Length(mFindings[0].Fixes)));
  Assert.IsFalse(mFindings[0].Fixes[0].Alternative);
  Assert.IsTrue(mFindings[0].Fixes[1].Alternative);
  Assert.AreEqual(ClassUnit('    procedure Foo(A: Integer);', 'procedure TFoo.Foo(A: Integer);'#10'begin'#10'end;'),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  Assert.AreEqual(ClassUnit('    procedure Foo(const A: Integer);',
    'procedure TFoo.Foo(const A: Integer);'#10'begin'#10'end;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[1]));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[1]));
  Assert.IsTrue(TTestSource.Parses(TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[1])));
  // Die beiden anderen Regeln schweigen: es fehlt kein Name.
  TRuleAssert.Silent(TDeclaredNotImplementedRule.Create, mSource);
  TRuleAssert.Silent(TImplementedNotDeclaredRule.Create, mSource);
end;

procedure TDeclarationRulesTests.SyncActionCanBeSwitchedOff;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // refactoring.syncSignatures aus (#100): Meldung bleibt, ohne Angleich-Aktionen.
  mSource := ClassUnit('    procedure Foo(A: Integer);', 'procedure TFoo.Foo(const A: Integer);'#10'begin'#10'end;');
  mFindings := TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource,
    '{"refactoring": {"syncSignatures": false}}');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TDeclarationRulesTests.DefaultsStayInDeclaration;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ClassUnit('    function Bar(A: Integer = 5; B: string = ''x;y''): Boolean;',
    'function TFoo.Bar(const A: Integer; B: string): Boolean;'#10'begin'#10'end;');
  mFindings := TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource);
  Assert.AreEqual('(A: Integer; B: string): Boolean', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual('(const A: Integer = 5; B: string = ''x;y''): Boolean', mFindings[0].Fixes[1].Edits[0].NewText);
end;

procedure TDeclarationRulesTests.AmbiguousOverloadOffersNoAlignment;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TImplementedNotDeclaredRule.Create, ClassUnit(
    '    procedure Foo(A: Integer); overload;'#10'    procedure Foo(A: string); overload;',
    'procedure TFoo.Foo(A: Double);'#10'begin'#10'end;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  // Nur "Deklaration ergänzen".
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
end;

procedure TDeclarationRulesTests.SignatureMismatchIssueExample;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ClassUnit('    procedure Buchen(const Betrag: Currency; Datum: TDate);',
    'procedure TKonto.Buchen(Betrag: Currency; Datum: TDateTime);'#10'begin'#10'end;', 'TKonto = class');
  mFindings := TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('signature-mismatch', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Buchen weicht von der Deklaration ab: Betrag ohne const, Datum TDateTime statt TDate (wie E2037).',
    mFindings[0].Message);
  // Gemeldet am Namen im Kopf der Implementierung.
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(17, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(ClassUnit('    procedure Buchen(const Betrag: Currency; Datum: TDate);',
    'procedure TKonto.Buchen(const Betrag: Currency; Datum: TDate);'#10'begin'#10'end;', 'TKonto = class'),
    TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  // Korrigierte Form und naheliegender Negativfall: anders gruppiert, ohne Parameterliste im Rumpf.
  TRuleAssert.Silent(TSignatureMismatchRule.Create, TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit('    procedure Buchen(const A, B: Currency);',
    'procedure TKonto.Buchen(const A: Currency; const B: Currency);'#10'begin'#10'end;', 'TKonto = class'));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit('    procedure Buchen(const A: Currency);',
    'procedure TKonto.Buchen;'#10'begin'#10'end;', 'TKonto = class'));
end;

procedure TDeclarationRulesTests.SignatureMismatchVariants;
var
  mFindings: TArray<TRuleFinding>;
  mSource: string;
begin
  Assert.AreEqual('Foo weicht von der Deklaration ab: 2 statt 1 Parameter (wie E2037).',
    TRuleAssert.Findings(TSignatureMismatchRule.Create, ClassUnit('    procedure Foo(A: Integer);',
    'procedure TFoo.Foo(A: Integer; B: Integer);'#10'begin'#10'end;'))[0].Message);
  Assert.AreEqual('Foo weicht von der Deklaration ab: Ergebnis Int64 statt Integer (wie E2037).',
    TRuleAssert.Findings(TSignatureMismatchRule.Create, ClassUnit('    function Foo: Integer;',
    'function TFoo.Foo: Int64;'#10'begin'#10'end;'))[0].Message);
  Assert.AreEqual('Foo weicht von der Deklaration ab: Wert statt A, Wert var statt out (wie E2037).',
    TRuleAssert.Findings(TSignatureMismatchRule.Create, ClassUnit('    procedure Foo(out A: Integer);',
    'procedure TFoo.Foo(var Wert: Integer);'#10'begin'#10'end;'))[0].Message);
  // Aufrufkonvention: weglassen ist erlaubt, eine andere Angabe nicht.
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit('    procedure Foo(A: Integer); stdcall;',
    'procedure TFoo.Foo(A: Integer);'#10'begin'#10'end;'));
  mSource := ClassUnit('    procedure Foo(A: Integer); stdcall;', 'procedure TFoo.Foo(A: Integer); cdecl;'#10'begin'#10'end;');
  mFindings := TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Foo weicht von der Deklaration ab: cdecl statt stdcall (wie E2037).', mFindings[0].Message);
  Assert.AreEqual(ClassUnit('    procedure Foo(A: Integer); stdcall;',
    'procedure TFoo.Foo(A: Integer); stdcall;'#10'begin'#10'end;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]));
  Assert.AreEqual(ClassUnit('    procedure Foo(A: Integer); cdecl;',
    'procedure TFoo.Foo(A: Integer); cdecl;'#10'begin'#10'end;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[1]));
  mSource := ClassUnit('    procedure Foo(A: Integer);', 'procedure TFoo.Foo(A: Integer); stdcall;'#10'begin'#10'end;');
  mFindings := TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource);
  Assert.AreEqual('Foo weicht von der Deklaration ab: stdcall statt register (wie E2037).', mFindings[0].Message);
  Assert.AreEqual(ClassUnit('    procedure Foo(A: Integer); stdcall;',
    'procedure TFoo.Foo(A: Integer); stdcall;'#10'begin'#10'end;'), TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[1]));
  // Überladung: verglichen wird mit der nächstliegenden Deklaration.
  mFindings := TRuleAssert.Findings(TSignatureMismatchRule.Create, ClassUnit(
    '    procedure Foo(A: Integer); overload;'#10'    procedure Foo(A, B: string); overload;',
    'procedure TFoo.Foo(A: Integer);'#10'begin'#10'end;'#10'procedure TFoo.Foo(A: string; B: Integer);'#10 +
    'begin'#10'end;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Foo weicht von der Deklaration ab: B Integer statt string (wie E2037).', mFindings[0].Message);
end;

procedure TDeclarationRulesTests.SignatureMismatchOffAndExclude;
var
  mSource: string;
begin
  mSource := ClassUnit('    procedure Foo(A: Integer);', 'procedure TFoo.Foo(const A: Integer);'#10'begin'#10'end;');
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource,
    '{"rules": {"signature-mismatch": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource,
    '{"rules": {"group:compiler": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TSignatureMismatchRule.Create, mSource,
    '{"rules": {"signature-mismatch": {"exclude": ["Source/*.pas"]}}}', 'Source/U.pas'))));
  // Ein fehlender Name bleibt bei den anderen Regeln.
  mSource := ClassUnit('    procedure Foo(A: Integer);', 'procedure TFoo.Bar(A: Integer);'#10'begin'#10'end;');
  TRuleAssert.Silent(TSignatureMismatchRule.Create, mSource);
  TRuleAssert.Reports(TDeclaredNotImplementedRule.Create, mSource);
  TRuleAssert.Reports(TImplementedNotDeclaredRule.Create, mSource);
end;

procedure TDeclarationRulesTests.SignatureMismatchBuiltinAliases;
const
  // Minimalfall F05 aus #1324.
  cF05 = 'unit F05_AliasSignature;'#10'interface'#10'type'#10'  TA = class'#10 +
    '    procedure P(const X: IInterface; var Y: Longint);'#10'  end;'#10'implementation'#10 +
    'procedure TA.P(const X: IUnknown; var Y: Integer); begin end;'#10'end.';
begin
  TRuleAssert.Silent(TSignatureMismatchRule.Create, cF05);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TSignatureMismatchRule.Create, cF05,
    TSymbolIndex.Create, '', ''))));
  // Qualifizierer: Unit vor Typargumenten, System.string, umgebender Typ.
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit('    function Liste: IList<ITestResult>;',
    'function TFoo.Liste: IList<DUnitX.TestFramework.ITestResult>;'#10'begin'#10'end;'));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit('    procedure Rollen(A: TList<string>);',
    'procedure TFoo.Rollen(A: TList<System.string>);'#10'begin'#10'end;'));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit('    type'#10'      TArt = (Eins, Zwei);'#10 +
    '    procedure Setze(A: TArt);', 'procedure TFoo.Setze(A: TFoo.TArt);'#10'begin'#10'end;'));
  // Gegentest: echte Abweichung.
  Assert.AreEqual('P weicht von der Deklaration ab: Y Int64 statt Longint (wie E2037).',
    TRuleAssert.Findings(TSignatureMismatchRule.Create, StringReplace(cF05, 'var Y: Integer', 'var Y: Int64',
    []))[0].Message);
end;

procedure TDeclarationRulesTests.SignatureMismatchCommentsAndAttributes;
begin
  // Kommentare im Kopf (Indy, Spring4D, mORMot): {Do not Localize}, //FI W521, {%H-}.
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit(
    '    procedure Lies(const AName: string = ''x'' {Do not Localize};'#10 +
    '      //FI W521'#10'      const AFlags: {Pointer}Integer);',
    'procedure TFoo.Lies(const AName: string; const {%H-}AFlags: Integer);'#10'begin'#10'end;'));
  // Attribut hinter dem Modifizierer (DMVCFramework): const [MVCFromBody] Obj.
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit(
    '    function Echo(const [MVCFromBody] Obj: TObject): TObject;',
    'function TFoo.Echo(const Obj: TObject): TObject;'#10'begin'#10'end;'));
  // Gegentest: Ohne const bleibt es eine Abweichung, auch mit Attribut.
  Assert.AreEqual('Echo weicht von der Deklaration ab: Obj ohne const (wie E2037).',
    TRuleAssert.Findings(TSignatureMismatchRule.Create, ClassUnit(
    '    function Echo(const [MVCFromBody] Obj: TObject): TObject;',
    'function TFoo.Echo(Obj: TObject): TObject;'#10'begin'#10'end;'))[0].Message);
end;

procedure TDeclarationRulesTests.SignatureMismatchConditionalHeader;
begin
  // {$IFDEF} in der Parameterliste (SynEdit, mORMot): Welche Parameter gelten, hängt von der Übersetzung ab.
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ClassUnit(
    '    procedure Lade(A: Integer {$IFDEF UNICODE}; B: Boolean{$ENDIF});',
    'procedure TFoo.Lade(A: Integer);'#10'begin'#10'end;'));
end;

procedure TDeclarationRulesTests.SignatureMismatchAliasesFromIndex;
const
  cFremd = 'unit Fremd;'#10'interface'#10'type'#10'  TPort = UInt16;'#10'  TGanz = Integer;'#10 +
    '  TEigen = type Integer;'#10'implementation'#10'end.';
var
  mIndex: ISymbolIndex;
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cFremd, 'C:\P\Fremd.pas', nil));
  mSource := 'unit U;'#10'interface'#10'uses'#10'  Fremd;'#10'type'#10'  TFoo = class'#10 +
    '    procedure A(P: TPort);'#10'    function B: TGanz;'#10'    procedure C(E: TEigen);'#10 +
    '    procedure D(X: TUnbekannt);'#10'    procedure E(X: Integer);'#10'  end;'#10'implementation'#10 +
    'procedure TFoo.A(P: Word);'#10'begin'#10'end;'#10'function TFoo.B: Longint;'#10'begin'#10'end;'#10 +
    'procedure TFoo.C(E: Integer);'#10'begin'#10'end;'#10'procedure TFoo.D(X: Integer);'#10'begin'#10'end;'#10 +
    'procedure TFoo.E(X: Int64);'#10'begin'#10'end;'#10'end.';
  mFindings := TRuleAssert.IndexFindings(TSignatureMismatchRule.Create, mSource, mIndex, '', '');
  // A und B: Aliase bis zum Ziel verfolgt. C: type TEigen = type Integer ist ein eigener Typ. D: TUnbekannt kann
  // ein Alias aus einer Unit außerhalb des Index sein. E: echte Abweichung.
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('C weicht von der Deklaration ab: E Integer statt TEigen (wie E2037).', mFindings[0].Message);
  Assert.AreEqual('E weicht von der Deklaration ab: X Int64 statt Integer (wie E2037).', mFindings[1].Message);
  mIndex := nil;
end;

procedure TDeclarationRulesTests.SignatureMismatchNestedTypeHidesUsedType;
const
  cFremd = 'unit Fremd;'#10'interface'#10'type'#10'  TThumb = class'#10'  end;'#10'implementation'#10'end.';
var
  mIndex: ISymbolIndex;
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cFremd, 'C:\P\Fremd.pas', nil));
  mSource := 'unit U;'#10'interface'#10'uses'#10'  Fremd;'#10'type'#10'  TTrack = class'#10'  type'#10 +
    '    TThumb = class'#10'    type'#10'      TStyles = class'#10'        function GetParent: TThumb;'#10 +
    '        function GetFremd: Fremd.TThumb;'#10'      end;'#10'    end;'#10'  end;'#10'implementation'#10 +
    'function TTrack.TThumb.TStyles.GetParent: TTrack.TThumb;'#10'begin'#10'  Result := nil;'#10'end;'#10 +
    'function TTrack.TThumb.TStyles.GetFremd: TTrack.TThumb;'#10'begin'#10'  Result := nil;'#10'end;'#10'end.';
  mFindings := TRuleAssert.IndexFindings(TSignatureMismatchRule.Create, mSource, mIndex, '', '');
  // Nur GetFremd weicht ab: Die Deklaration nennt ausdrücklich den Typ aus Fremd.
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(
    'GetFremd weicht von der Deklaration ab: Ergebnis TTrack.TThumb statt Fremd.TThumb (wie E2037).',
    mFindings[0].Message);
  mIndex := nil;
end;

procedure TDeclarationRulesTests.SignatureMismatchUnitRoutine;
var
  mFound: TArray<TRuleFinding>;

  function UnitWith(const AInterface, AImplementation: string): string;
  begin
    Result := 'unit U;'#10'interface'#10 + AInterface + #10'implementation'#10#10 + AImplementation + #10'end.';
  end;

begin
  // Cm.E2037: Routine im interface-Teil, Rumpf mit anderem Ergebnistyp (#1380).
  mFound := TRuleAssert.Findings(TSignatureMismatchRule.Create, UnitWith('function Liefere: Integer;',
    'function Liefere: string;'#10'begin'#10'  Result := '''';'#10'end;'));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Liefere weicht von der Deklaration ab: Ergebnis string statt Integer (wie E2037).',
    mFound[0].Message);
  Assert.AreEqual(5, mFound[0].Range.StartPos.Line);
  Assert.AreEqual('Nimm weicht von der Deklaration ab: B statt A (wie E2037).',
    TRuleAssert.Findings(TSignatureMismatchRule.Create, UnitWith('procedure Nimm(A: Integer);',
    'procedure Nimm(B: Integer);'#10'begin'#10'end;'))[0].Message);
  // Kurzform, overload, external, gleiche Köpfe und eine zweite Implementierung bleiben still.
  TRuleAssert.Silent(TSignatureMismatchRule.Create, UnitWith('function Liefere(A: Integer): Integer;',
    'function Liefere;'#10'begin'#10'  Result := A;'#10'end;'));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, UnitWith('function Liefere: Integer; overload;',
    'function Liefere: Integer;'#10'begin'#10'  Result := 0;'#10'end;'#10#10 +
    'function Liefere(A: Integer): Integer; overload;'#10'begin'#10'  Result := A;'#10'end;'));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, UnitWith('function Liefere: Integer; overload;',
    'function Liefere(A: Integer): Integer;'#10'begin'#10'  Result := A;'#10'end;'));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, UnitWith('function Liefere: Integer; external ''x.dll'';',
    'function Andere: string;'#10'begin'#10'end;'));
  TRuleAssert.Silent(TSignatureMismatchRule.Create, UnitWith('function Liefere(const A: string): Integer; stdcall;',
    'function Liefere(const A: string): Integer;'#10'begin'#10'  Result := 0;'#10'end;'));
end;

/// <summary>Unit mit ILogger (Info, Warnung, Fehler) und der Klasse AClass samt AImplementation.</summary>
function LoggerUnit(const AClass, AImplementation: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10 +
    '  ILogger = interface'#10 +
    '    procedure Info(const Text: string);'#10 +
    '    procedure Warnung(const Text: string);'#10 +
    '    procedure Fehler(const Text: string);'#10 +
    '  end;'#10 + AClass + #10'implementation'#10 + AImplementation + #10'end.';
end;

const
  cDateiLog = '  TDateiLog = class(TInterfacedObject, ILogger)'#10'  public'#10 +
    '    procedure Info(const Text: string);'#10'  end;';
  cDateiLogBody = 'procedure TDateiLog.Info(const Text: string);'#10'begin'#10'end;';

procedure TDeclarationRulesTests.InterfaceIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := LoggerUnit(cDateiLog, cDateiLogBody);
  mFindings := TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('ILogger.Fehler und ILogger.Warnung fehlen in TDateiLog (wie E2291).', mFindings[0].Message);
  Assert.AreEqual(8, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  // Die Korrektur deklariert die fehlenden Methoden und legt leere Rümpfe an.
  mFixed := TTestEdits.ApplyFix(mSource, mFindings[0].Fixes[0]);
  Assert.IsTrue(mFixed.Contains('    procedure Info(const Text: string);'#10 +
    '    procedure Warnung(const Text: string);'#10'    procedure Fehler(const Text: string);'#10'  end;'), mFixed);
  Assert.IsTrue(mFixed.Contains('procedure TDateiLog.Fehler(const Text: string);'), mFixed);
  Assert.IsTrue(TTestSource.Parses(mFixed), mFixed);
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, mFixed);
end;

procedure TDeclarationRulesTests.InterfaceImplementationsThatCount;
begin
  // Vollständig.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TLog = class(TInterfacedObject, ILogger)'#10'    procedure Info(const Text: string);'#10 +
    '    procedure Warnung(const Text: string);'#10'    procedure Fehler(const Text: string);'#10'  end;', ''));
  // Geerbt aus einer Vorfahrklasse.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TBasis = class(TInterfacedObject)'#10'    procedure Warnung(const Text: string);'#10 +
    '    procedure Fehler(const Text: string);'#10'  end;'#10 +
    '  TLog = class(TBasis, ILogger)'#10'    procedure Info(const Text: string);'#10'  end;', ''));
  // Methodenzuordnungen.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TLog = class(TInterfacedObject, ILogger)'#10'    procedure ILogger.Warnung = Melde;'#10 +
    '    procedure ILogger.Fehler = Melde;'#10'    procedure Info(const Text: string);'#10 +
    '    procedure Melde(const Text: string);'#10'  end;', ''));
  // implements-Delegation.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TLog = class(TInterfacedObject, ILogger)'#10'    FLog: ILogger;'#10 +
    '    property Log: ILogger read FLog implements ILogger;'#10'  end;', ''));
  // TObject-Methoden zählen (ToString), Methoden von IInterface bringt TInterfacedObject mit.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create,
    'unit U;'#10'interface'#10'type'#10'  IText = interface(IInterface)'#10'    function ToString: string;'#10 +
    '    function _AddRef: Integer; stdcall;'#10'  end;'#10'  TText = class(TInterfacedObject, IText)'#10'  end;'#10 +
    'implementation'#10'end.');
end;

procedure TDeclarationRulesTests.InterfaceUnknownAncestorIsSilent;
begin
  // Ein unbekannter Vorfahr kann die Methoden liefern; ein unbekanntes Interface ist nicht prüfbar.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TLog = class(TFremdeBasis, ILogger)'#10'    procedure Info(const Text: string);'#10'  end;', ''));
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TLog = class(TInterfacedObject, IFremd)'#10'    procedure Info(const Text: string);'#10'  end;', ''));
  // Bedingte Klasse.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, LoggerUnit('{$IFDEF DEBUG}'#10 + cDateiLog + #10'{$ENDIF}', ''));
end;

procedure TDeclarationRulesTests.InterfaceDifferentSignature;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TLog = class(TInterfacedObject, ILogger)'#10'    procedure Info(const Text: Integer);'#10 +
    '    procedure Warnung(const Text: string);'#10'    procedure Fehler(const Text: string);'#10'  end;', ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Info weicht von der Deklaration in ILogger ab (wie E2211).', mFindings[0].Message);
  Assert.AreEqual(9, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TDeclarationRulesTests.InterfaceAliasParameters;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Schlichte Aliase sind derselbe Typ wie ihr Ziel, auch über eine Kette und eingebaute Aliase (UnicodeString).
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TText = string;'#10'  TWort = UnicodeString;'#10'  TKette = TText;'#10 +
    '  TLog = class(TInterfacedObject, ILogger)'#10'    procedure Info(const Text: TText);'#10 +
    '    procedure Warnung(const Text: TWort);'#10'    procedure Fehler(const Text: TKette);'#10'  end;', ''));
  // "type string" ist ein eigener Typ: weiter E2211.
  mFindings := TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TEigen = type string;'#10'  TLog = class(TInterfacedObject, ILogger)'#10 +
    '    procedure Info(const Text: TEigen);'#10'    procedure Warnung(const Text: string);'#10 +
    '    procedure Fehler(const Text: string);'#10'  end;', ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Info weicht von der Deklaration in ILogger ab (wie E2211).', mFindings[0].Message);
end;

function GenericUnit(const AClass: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10 +
    '  TScoredItem = record'#10'    Score: Integer;'#10'  end;'#10 +
    '  TPaar<A, B> = record'#10'    Links: A;'#10'    Rechts: B;'#10'  end;'#10 +
    '  IComparer<T> = interface'#10'    function Compare(const Left, Right: T): Integer;'#10'  end;'#10 +
    '  IOrdered<T> = interface(IComparer<T>)'#10'    function Kleinstes(const AWerte: TArray<T>): T;'#10'  end;'#10 +
    '  IMap<K, V> = interface'#10'    function Get(const AKey: K): V;'#10 +
    '    procedure Put(const AKey: K; const AValue: V);'#10'  end;'#10 +
    AClass + #10'implementation'#10'end.';
end;

procedure TDeclarationRulesTests.InterfaceGenericArguments;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Zweiter Vorfahr mit Typargument (Fehlalarm E2211 aus der IDE).
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, GenericUnit(
    '  TScoredItemComparer = class(TInterfacedObject, IComparer<TScoredItem>)'#10'  public'#10 +
    '    function Compare(const Left, Right: TScoredItem): Integer;'#10'  end;'));
  // Mehrere Typparameter.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, GenericUnit(
    '  TMap = class(TInterfacedObject, IMap<string, Integer>)'#10 +
    '    function Get(const AKey: string): Integer;'#10 +
    '    procedure Put(const AKey: string; const AValue: Integer);'#10'  end;'));
  // Verschachtelte Typargumente.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, GenericUnit(
    '  TPaarComparer = class(TInterfacedObject, IComparer<TPaar<string, TArray<Integer>>>)'#10 +
    '    function Compare(const Left, Right: TPaar<string, TArray<Integer>>): Integer;'#10'  end;'));
  // Generische Klasse reicht ihren Typparameter weiter.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, GenericUnit(
    '  TComparer<T> = class(TInterfacedObject, IComparer<T>)'#10 +
    '    function Compare(const Left, Right: T): Integer; virtual; abstract;'#10'  end;'));
  // Geerbtes Interface mit durchgereichtem Typargument.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, GenericUnit(
    '  TOrdnung = class(TInterfacedObject, IOrdered<TScoredItem>)'#10 +
    '    function Compare(const Left, Right: TScoredItem): Integer;'#10 +
    '    function Kleinstes(const AWerte: TArray<TScoredItem>): TScoredItem;'#10'  end;'));
  // Mehrere Interfaces mit verschiedenen Typargumenten.
  TRuleAssert.Silent(TInterfaceNotImplementedRule.Create, GenericUnit(
    '  TBeides = class(TInterfacedObject, IComparer<TScoredItem>, IMap<Integer, string>)'#10 +
    '    function Compare(const Left, Right: TScoredItem): Integer;'#10 +
    '    function Get(const AKey: Integer): string;'#10 +
    '    procedure Put(const AKey: Integer; const AValue: string);'#10'  end;'));
  // Abweichung bleibt eine Meldung.
  mFindings := TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, GenericUnit(
    '  TScoredItemComparer = class(TInterfacedObject, IComparer<TScoredItem>)'#10 +
    '    function Compare(const Left, Right: Integer): Integer;'#10'  end;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Compare weicht von der Deklaration in IComparer ab (wie E2211).', mFindings[0].Message);
  mFindings := TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, GenericUnit(
    '  TMap = class(TInterfacedObject, IMap<string, Integer>)'#10 +
    '    function Get(const AKey: string): Integer;'#10 +
    '    procedure Put(const AKey: Integer; const AValue: string);'#10'  end;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Put weicht von der Deklaration in IMap ab (wie E2211).', mFindings[0].Message);
end;

procedure TDeclarationRulesTests.InterfaceResolutionForUnlistedInterface;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, LoggerUnit(
    '  TLog = class(TInterfacedObject, ILogger)'#10'    procedure IAnders.Info = Melde;'#10 +
    '    procedure Info(const Text: string);'#10'    procedure Warnung(const Text: string);'#10 +
    '    procedure Fehler(const Text: string);'#10'    procedure Melde(const Text: string);'#10'  end;', ''));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('IAnders steht nicht in der Interface-Liste von TLog (wie E2265).', mFindings[0].Message);
end;

procedure TDeclarationRulesTests.InterfaceOffAndExclude;
var
  mSource: string;
begin
  mSource := LoggerUnit(cDateiLog, cDateiLogBody);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, mSource,
    '{"rules": {"interface-not-implemented": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, mSource,
    '{"rules": {"group:compiler": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TInterfaceNotImplementedRule.Create, mSource,
    '{"rules": {"interface-not-implemented": {"exclude": ["Source/*.pas"]}}}', 'Source/U.pas'))));
end;

function Kunde(const AMembers: string): string;
begin
  Result := 'unit Kunden;'#10'interface'#10'type'#10'  TKunde = class'#10 + AMembers + '  end;'#10 +
    'implementation'#10'end.';
end;

procedure TDeclarationRulesTests.SharedMatchingSameAsSeparateRuns;
var
  mSource: string;
begin
  mSource := 'unit U;'#10'interface'#10'type'#10 +
    '  TFoo = class'#10 +
    '    procedure Fehlt(A: Integer);'#10 +
    '    procedure Lauf(A: Integer); overload;'#10 +
    '    procedure Lauf(const A: string); overload;'#10 +
    '    function Wert(A: Integer): Integer;'#10 +
    '  end;'#10 +
    'function Liefere: Integer;'#10 +
    'implementation'#10 +
    'procedure TFoo.Lauf(A: Integer);'#10'begin'#10'end;'#10 +
    'procedure TFoo.Lauf(var A: string);'#10'begin'#10'end;'#10 +
    'function TFoo.Wert(B: Integer): Integer;'#10'begin'#10'  Result := B;'#10'end;'#10 +
    'procedure TFoo.Extra;'#10'begin'#10'end;'#10 +
    'function Liefere: string;'#10'begin'#10'  Result := '''';'#10'end;'#10 +
    'end.';
  // Fehlt (fehlender Rumpf), Extra (ohne Deklaration), Lauf und Wert (abweichender Kopf), Liefere (#1380).
  Assert.AreEqual(5, TRuleAssert.SameAsSeparateRuns([TDeclaredNotImplementedRule.Create as IRule,
    TImplementedNotDeclaredRule.Create as IRule, TSignatureMismatchRule.Create as IRule], mSource));
end;

/// <summary>Unit mit AClasses Klassen zu je AMethods Methoden: je Klasse fehlen 10 Rümpfe, 10 Rümpfe haben keine
/// Deklaration, 10 weichen ab (var statt const); dazu ARoutines Routinen im interface-Teil, jede zehnte mit
/// abweichendem Rumpf.</summary>
function LargeUnit(AClasses, AMethods, ARoutines: Integer): string;
var
  mText: TStringBuilder;
  mClass, mMethod: Integer;
begin
  mText := TStringBuilder.Create;
  try
    mText.Append('unit Gross;'#10'interface'#10'type'#10);
    for mClass := 0 to AClasses - 1 do
    begin
      mText.Append('  TKlasse').Append(mClass).Append(' = class'#10'  public'#10);
      for mMethod := 0 to AMethods - 1 do
      begin
        mText.Append('    procedure Methode').Append(mMethod).Append('(const AWert: Integer);'#10);
      end;
      mText.Append('  end;'#10);
    end;
    for mMethod := 0 to ARoutines - 1 do
    begin
      mText.Append('procedure Routine').Append(mMethod).Append('(const AWert: Integer);'#10);
    end;
    mText.Append('implementation'#10);
    for mClass := 0 to AClasses - 1 do
    begin
      for mMethod := 10 to AMethods + 9 do
      begin
        mText.Append('procedure TKlasse').Append(mClass).Append('.Methode').Append(mMethod);
        if mMethod < 20 then
        begin
          mText.Append('(var AWert: Integer);'#10'begin'#10'end;'#10);
        end
        else
        begin
          mText.Append('(const AWert: Integer);'#10'begin'#10'end;'#10);
        end;
      end;
    end;
    for mMethod := 0 to ARoutines - 1 do
    begin
      mText.Append('procedure Routine').Append(mMethod);
      if mMethod mod 10 = 0 then
      begin
        mText.Append('(var AWert: Integer);'#10'begin'#10'end;'#10);
      end
      else
      begin
        mText.Append('(const AWert: Integer);'#10'begin'#10'end;'#10);
      end;
    end;
    mText.Append('end.');
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

procedure TDeclarationRulesTests.LargeUnitStaysFast;
const
  // Schranke je Regel; vorher brauchte declared-not-implemented für 250 fehlende Rümpfe in 2 500 Methoden 12 s.
  cMaxMs = 3000;
var
  mContext: TRuleContext;
  mTree: TSyntaxTree;
  mRules: TArray<IRule>;
  mCounts: TArray<Integer>;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  mContext := TRuleAssert.EmptyContext;
  mContext.Text := LargeUnit(50, 100, 1000);
  mRules := [TDeclaredNotImplementedRule.Create as IRule, TImplementedNotDeclaredRule.Create as IRule,
    TSignatureMismatchRule.Create as IRule];
  mCounts := [500, 500, 600];
  mTree := TPascalParser.Parse(mContext.Text);
  try
    mContext.Tree := mTree;
    for mIndex := 0 to High(mRules) do
    begin
      mWatch := TStopwatch.StartNew;
      Assert.AreEqual(mCounts[mIndex], Integer(Length(TRuleEngine.Run([mRules[mIndex]], TServerSettings.Default,
        mContext))), mRules[mIndex].Descriptor.Id);
      Assert.IsTrue(mWatch.ElapsedMilliseconds < cMaxMs, Format('%s: %d ms', [mRules[mIndex].Descriptor.Id,
        mWatch.ElapsedMilliseconds]));
    end;
  finally
    mTree.Free;
  end;
  mContext := Default(TRuleContext);
  mRules := nil;
  mCounts := nil;
end;

{ TDeclarationOrderRulesTests }

procedure TDeclarationOrderRulesTests.FieldAfterMethodIssueExample;
const
  cMembers = '  private'#10'    function GetName: string;'#10'    FName: string;'#10;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := TRuleAssert.Findings(TFieldAfterMethodRule.Create, Kunde(cMembers));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cFieldAfterMethodRuleId, mFindings[0].RuleId);
  Assert.AreEqual('Feld nach Methoden im selben Abschnitt (wie E2169).', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(6, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('Feld an den Anfang des Abschnitts verschieben', mFindings[0].Fixes[0].Title);
  mText := TTextChanges.Apply(Kunde(cMembers), mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Kunde('  private'#10'    FName: string;'#10'    function GetName: string;'#10), mText);
  TRuleAssert.Silent(TFieldAfterMethodRule.Create, mText);
  Assert.AreEqual('var davor setzen', mFindings[0].Fixes[1].Title);
  mText := TTextChanges.Apply(Kunde(cMembers), mFindings[0].Fixes[1].Edits);
  Assert.AreEqual(Kunde('  private'#10'    function GetName: string;'#10'    var FName: string;'#10), mText);
  TRuleAssert.Silent(TFieldAfterMethodRule.Create, mText);
end;

procedure TDeclarationOrderRulesTests.FieldAfterMethodVariants;
const
  cMembers = '  private'#10'    /// <summary>Name</summary>'#10'    [Stored]'#10'    property Name: string read FName;'#10 +
    '    procedure Setzen;'#10'    // Puffer'#10'    [Weak] FPuffer: TObject;'#10'    FA, FB: Integer;'#10;
  cRec = 'unit R;'#10'interface'#10'type'#10'  TPunkt = record'#10'    procedure Setzen;'#10'    X: Integer;'#10 +
    '  end;'#10'implementation'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Nach einer Property, mit Attribut und Kommentar; zwei Felder je eine Meldung.
  mFindings := TRuleAssert.Findings(TFieldAfterMethodRule.Create, Kunde(cMembers));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(Kunde('  private'#10'    // Puffer'#10'    [Weak] FPuffer: TObject;'#10 +
    '    /// <summary>Name</summary>'#10'    [Stored]'#10'    property Name: string read FName;'#10 +
    '    procedure Setzen;'#10'    FA, FB: Integer;'#10),
    TTextChanges.Apply(Kunde(cMembers), mFindings[0].Fixes[0].Edits));
  Assert.AreEqual(Kunde('  private'#10'    /// <summary>Name</summary>'#10'    [Stored]'#10 +
    '    property Name: string read FName;'#10'    procedure Setzen;'#10'    // Puffer'#10 +
    '    var [Weak] FPuffer: TObject;'#10'    FA, FB: Integer;'#10),
    TTextChanges.Apply(Kunde(cMembers), mFindings[0].Fixes[1].Edits));
  // Record: var zuerst, weil Verschieben das Speicherlayout ändert.
  mFindings := TRuleAssert.Findings(TFieldAfterMethodRule.Create, cRec);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('var davor setzen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual('Feld an den Anfang des Abschnitts verschieben', mFindings[0].Fixes[1].Title);
  // Feld auf derselben Zeile wie anderes: nur var.
  mFindings := TRuleAssert.Findings(TFieldAfterMethodRule.Create, Kunde('    procedure A; FX: Integer;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('var davor setzen', mFindings[0].Fixes[0].Title);
end;

procedure TDeclarationOrderRulesTests.FieldAfterMethodSilentCases;
begin
  // Felder zuerst, neuer Abschnitt, var und class var, verschiedene {$IF}-Zweige.
  TRuleAssert.Silent(TFieldAfterMethodRule.Create, Kunde('    FErst: Integer;'#10'    procedure A;'#10 +
    '  private'#10'    FZweit: Integer;'#10'    procedure B;'#10'    var'#10'      FDritt: Integer;'#10 +
    '    class var FKlasse: Integer;'#10'  public'#10'    procedure C;'#10'  type'#10'    TArt = Integer;'#10 +
    '  var'#10'    FViert: TArt;'#10));
  TRuleAssert.Silent(TFieldAfterMethodRule.Create, Kunde('{$IFDEF DEBUG}'#10'    procedure A;'#10'{$ENDIF}'#10 +
    '    FX: Integer;'#10));
  TRuleAssert.Silent(TFieldAfterMethodRule.Create, Kunde('{$IFDEF DEBUG}'#10'    procedure A;'#10'{$ELSE}'#10 +
    '    FX: Integer;'#10'{$ENDIF}'#10));
end;

procedure TDeclarationOrderRulesTests.FieldAfterMethodConditional;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Methode ohne Bedingung, Feld unter DEBUG: dort immer ein Fehler, verschoben wird nicht.
  mFindings := TRuleAssert.Findings(TFieldAfterMethodRule.Create, Kunde('    procedure A;'#10'{$IFDEF DEBUG}'#10 +
    '    FX: Integer;'#10'{$ENDIF}'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('var davor setzen', mFindings[0].Fixes[0].Title);
end;

procedure TDeclarationOrderRulesTests.FieldAfterMethodOffAndExclude;
const
  cMembers = '    procedure A;'#10'    FX: Integer;'#10;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TFieldAfterMethodRule.Create, Kunde(cMembers),
    '{"rules": {"field-after-method": "off"}}', 'Kunden.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TFieldAfterMethodRule.Create, Kunde(cMembers),
    '{"rules": {"group:compiler": "off"}}', 'Kunden.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TFieldAfterMethodRule.Create, Kunde(cMembers),
    '{"rules": {"field-after-method": {"exclude": ["Alt/*.pas"]}}}', 'Alt/Kunden.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TFieldAfterMethodRule.Create, Kunde(cMembers),
    '{"rules": {"field-after-method": {"exclude": ["Alt/*.pas"]}}}', 'Neu/Kunden.pas'))));
end;

procedure TDeclarationOrderRulesTests.OverloadIssueExample;
const
  cMembers = '    procedure Laden(const Datei: string);'#10'    procedure Laden(Strom: TStream);'#10;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, Kunde(cMembers));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cOverloadDirectiveMissingRuleId, mFindings[0].RuleId);
  Assert.AreEqual('Laden ist überladen, aber nicht mit overload markiert (wie E2254).', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(14, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('overload; an alle Deklarationen anhängen', mFindings[0].Fixes[0].Title);
  mText := TTextChanges.Apply(Kunde(cMembers), mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Kunde('    procedure Laden(const Datei: string); overload;'#10 +
    '    procedure Laden(Strom: TStream); overload;'#10), mText);
  TRuleAssert.Silent(TOverloadDirectiveMissingRule.Create, mText);
end;

procedure TDeclarationOrderRulesTests.OverloadVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Frühere ohne overload (E2267); overload vor den übrigen Direktiven.
  mFindings := TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, Kunde(
    '    procedure Laden(const Datei: string); virtual;'#10'    procedure Laden(Strom: TStream); overload;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Laden ist überladen, die frühere Deklaration in Zeile 5 trägt kein overload (wie E2267).',
    mFindings[0].Message);
  Assert.AreEqual(Kunde('    procedure Laden(const Datei: string); overload; virtual;'#10 +
    '    procedure Laden(Strom: TStream); overload;'#10), TTextChanges.Apply(Kunde(
    '    procedure Laden(const Datei: string); virtual;'#10'    procedure Laden(Strom: TStream); overload;'#10),
    mFindings[0].Fixes[0].Edits));
  // Gleiche Parameter (E2252) und gleiches Ergebnis (E2301), auch mit anderen Namen.
  mFindings := TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, Kunde(
    '    procedure Laden(A, B: Integer); overload;'#10'    procedure Laden(X: Integer; Y: integer); overload;'#10 +
    '    function Wert(const S: string): Integer; overload;'#10'    function Wert(const T: string): Integer; overload;'#10));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('Laden mit denselben Parametern gibt es schon in Zeile 5 (wie E2252).', mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('Wert mit denselben Parametern und demselben Ergebnistyp gibt es schon in Zeile 7 (wie E2301).',
    mFindings[1].Message);
  // Routinen der Unit: interface und implementation zusammen, Rumpf zur Deklaration zählt nicht.
  mFindings := TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, 'unit U;'#10'interface'#10 +
    'procedure Global(A: Integer);'#10'implementation'#10'procedure Global(A: Integer);'#10'begin'#10'end;'#10 +
    'procedure Global(const S: string);'#10'begin'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('unit U;'#10'interface'#10'procedure Global(A: Integer); overload;'#10'implementation'#10 +
    'procedure Global(A: Integer);'#10'begin'#10'end;'#10'procedure Global(const S: string); overload;'#10'begin'#10 +
    'end;'#10'end.', TTextChanges.Apply('unit U;'#10'interface'#10'procedure Global(A: Integer);'#10 +
    'implementation'#10'procedure Global(A: Integer);'#10'begin'#10'end;'#10'procedure Global(const S: string);'#10 +
    'begin'#10'end;'#10'end.', mFindings[0].Fixes[0].Edits));
  // Verschachtelte Routinen bilden einen eigenen Bereich.
  mFindings := TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure Aussen;'#10'  procedure Innen; begin end;'#10'  procedure Innen(X: Integer); begin end;'#10'begin'#10 +
    'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
end;

procedure TDeclarationOrderRulesTests.OverloadSilentCases;
begin
  // overload überall, var gegen Wert, Generika, Operatoren, Rumpf zu forward, Methodenrümpfe,
  // gleichnamige Methoden verschiedener Klassen und Zweige von {$IFDEF}/{$ELSE}.
  TRuleAssert.Silent(TOverloadDirectiveMissingRule.Create, 'unit U;'#10'interface'#10'type'#10'  TFoo = class'#10 +
    '    procedure Laden(A: Integer); overload;'#10'    procedure Laden(var A: Integer); overload;'#10 +
    '    procedure Laden<T>(A: Integer); overload;'#10'  end;'#10'  TBar = class'#10'    procedure Laden;'#10'  end;'#10 +
    '  TWert = record'#10'    class operator Implicit(A: Integer): TWert;'#10 +
    '    class operator Implicit(A: TWert): Integer;'#10'  end;'#10'implementation'#10 +
    'procedure Vorab(A: Integer); forward;'#10'procedure Vorab(A: Integer);'#10'begin'#10'end;'#10 +
    'procedure TFoo.Laden(A: Integer);'#10'begin'#10'end;'#10'procedure TBar.Laden;'#10'begin'#10'end;'#10 +
    '{$IFDEF DEBUG}'#10'procedure Schreiben(A: Integer);'#10'begin'#10'end;'#10'{$ELSE}'#10 +
    'procedure Schreiben(A: Integer);'#10'begin'#10'end;'#10'{$ENDIF}'#10'end.');
end;

procedure TDeclarationOrderRulesTests.OverloadOffAndExclude;
const
  cMembers = '    procedure Laden(const Datei: string);'#10'    procedure Laden(Strom: TStream);'#10;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, Kunde(cMembers),
    '{"rules": {"overload-directive-missing": "off"}}', 'Kunden.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, Kunde(cMembers),
    '{"rules": {"group:compiler": "off"}}', 'Kunden.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, Kunde(cMembers),
    '{"rules": {"overload-directive-missing": {"exclude": ["Alt/*.pas"]}}}', 'Alt/Kunden.pas'))));
end;

/// <summary>Meldet keine der Regeln, die Deklaration und Rumpf zuordnen, etwas zu ASource?</summary>
procedure AssertMatchingSilent(const ASource: string);
begin
  TRuleAssert.Silent(TDeclaredNotImplementedRule.Create, ASource);
  TRuleAssert.Silent(TImplementedNotDeclaredRule.Create, ASource);
  TRuleAssert.Silent(TSignatureMismatchRule.Create, ASource);
  TRuleAssert.Silent(TOverloadDirectiveMissingRule.Create, ASource);
end;

procedure TDeclarationOrderRulesTests.SpecialFormClassConstructor;
begin
  // F02: class constructor ist keine Überladung des Instanz-Konstruktors.
  AssertMatchingSilent('unit F02_ClassCtorOverload;'#10'interface'#10'type'#10'  TA = class'#10'  public'#10 +
    '    class constructor Create;'#10'    class destructor Destroy;'#10'    constructor Create; overload;'#10 +
    '    constructor Create(X: Integer); overload;'#10'    destructor Destroy; override;'#10'  end;'#10 +
    'implementation'#10'class constructor TA.Create; begin end;'#10'class destructor TA.Destroy; begin end;'#10 +
    'constructor TA.Create; begin end;'#10'constructor TA.Create(X: Integer); begin end;'#10 +
    'destructor TA.Destroy; begin end;'#10'end.');
end;

procedure TDeclarationOrderRulesTests.SpecialFormMethodResolution;
begin
  // F03: Methodenzuordnung braucht keinen Rumpf und ist keine Überladung.
  AssertMatchingSilent('unit F03_MethodResolution;'#10'interface'#10'type'#10'  IFoo = interface'#10 +
    '    function GetX: Integer;'#10'  end;'#10'  TA = class(TInterfacedObject, IFoo)'#10 +
    '    function IFoo.GetX = MyGetX;'#10'    function MyGetX: Integer;'#10'  end;'#10'implementation'#10 +
    'function TA.MyGetX: Integer; begin Result := 1; end;'#10'end.');
end;

procedure TDeclarationOrderRulesTests.SpecialFormGenericConstraints;
begin
  // F06: Constraints stehen nur in der Deklaration; das ";" darin beendet den Kopf nicht.
  AssertMatchingSilent('unit F06_GenericConstraints;'#10'interface'#10'type'#10'  TA = class'#10 +
    '    procedure Reg<TI: IInterface; TC: class>(const N: string); overload;'#10 +
    '    procedure Reg<TI: IInterface; TC: class>(const S: Boolean; const N: string); overload;'#10'  end;'#10 +
    'implementation'#10'procedure TA.Reg<TI, TC>(const N: string); begin end;'#10 +
    'procedure TA.Reg<TI, TC>(const S: Boolean; const N: string); begin end;'#10'end.');
end;

procedure TDeclarationOrderRulesTests.SpecialFormEmptyParentheses;
begin
  // F07: "()" in der Implementierung heißt keine Parameter.
  AssertMatchingSilent('unit F07_EmptyParens;'#10'interface'#10'uses Classes;'#10'type'#10'  TW = class(TThread)'#10 +
    '  protected'#10'    procedure Execute; override;'#10'    function Wert(): Integer;'#10'  end;'#10 +
    'implementation'#10'procedure TW.Execute(); begin end;'#10'function TW.Wert: Integer; begin Result := 0; end;'#10 +
    'end.');
end;

procedure TDeclarationOrderRulesTests.SpecialFormShortImplementation;
begin
  // F13: Die Kurzform der Implementierung gehört zur einzigen Deklaration gleichen Namens, auch mit Kommentaren
  // im mehrzeiligen Kopf; ebenso bei Methoden.
  AssertMatchingSilent('unit F13_ShortFormImpl;'#10'interface'#10'function Foo('#10'    A: Integer;   // erster'#10 +
    '    B: Integer    // zweiter'#10' ): Integer; stdcall;'#10'type'#10'  TA = class'#10 +
    '    function Bar(A: Integer): Integer;'#10'  end;'#10'implementation'#10'function Foo;'#10'begin'#10 +
    '  Result := A + B;'#10'end;'#10'function TA.Bar;'#10'begin'#10'  Result := A;'#10'end;'#10'end.');
end;

procedure TDeclarationOrderRulesTests.SpecialFormOpenArrayElementType;
begin
  // F18: Bei offenen Arrays zählt der Elementtyp.
  AssertMatchingSilent('unit F18_OpenArrayOverload;'#10'interface'#10'uses System.Rtti, System.TypInfo;'#10'type'#10 +
    '  TA = class'#10'    function Inject(const T: array of PTypeInfo): Integer; overload;'#10 +
    '    function Inject(const V: array of TValue): Integer; overload;'#10'  end;'#10 +
    'procedure Fill(const A: array of Integer); overload;'#10'procedure Fill(const A: array of string); overload;'#10 +
    'implementation'#10'function TA.Inject(const T: array of PTypeInfo): Integer; begin Result := 0; end;'#10 +
    'function TA.Inject(const V: array of TValue): Integer; begin Result := 1; end;'#10 +
    'procedure Fill(const A: array of Integer); begin end;'#10'procedure Fill(const A: array of string); begin end;'#10 +
    'end.');
end;

procedure TDeclarationOrderRulesTests.SpecialFormAsmExternalAndOverride;
begin
  // Rumpf aus asm, external im implementation-Teil (auch in Kurzform), forward mit asm-Rumpf; override ohne
  // overload übernimmt es von der überschriebenen Methode.
  AssertMatchingSilent('unit U;'#10'interface'#10'function BitsHighest(X: Cardinal): Integer;'#10 +
    'function Lese(P: Pointer): Integer; stdcall;'#10'function Schreibe(P: Pointer): Integer; stdcall;'#10'type'#10 +
    '  TB = class(TBasis)'#10'    procedure Add(P: PChar); override;'#10 +
    '    procedure Add(P: PChar; Len: Integer); override;'#10'  end;'#10'implementation'#10 +
    'procedure Move4(const ASource; var ADest); forward;'#10'function BitsHighest(X: Cardinal): Integer;'#10'asm'#10 +
    '  MOV EAX, -1'#10'end;'#10'function Lese(P: Pointer): Integer; stdcall; external ''a.dll'';'#10 +
    'function Schreibe; external ''a.dll'';'#10'procedure Move4(const ASource; var ADest);'#10'asm'#10'end;'#10 +
    'procedure TB.Add(P: PChar); begin end;'#10'procedure TB.Add(P: PChar; Len: Integer); begin end;'#10'end.');
end;

procedure TDeclarationOrderRulesTests.SpecialFormGenericNamesake;
begin
  // Neben TProperty steht ein generischer TProperty<T> gleichen Namens (Spring4D): Dessen Deklarationen und Rümpfe
  // gehören nicht zum nicht generischen Typ.
  AssertMatchingSilent('unit U;'#10'interface'#10'type'#10'  TProperty = class'#10 +
    '    constructor Create(const AName: string);'#10'  end;'#10'  TProperty<T: class> = class(TProperty)'#10 +
    '    constructor Create(const AName, APath: string);'#10'    function Wert: T;'#10'  end;'#10'implementation'#10 +
    'constructor TProperty.Create(const AName: string); begin end;'#10 +
    'constructor TProperty<T>.Create(const AName, APath: string); begin end;'#10 +
    'function TProperty<T>.Wert: T; begin Result := nil; end;'#10'end.');
  // Nicht generischer Typ in einem generischen: Die Rümpfe nennen den äußeren mit Typparametern.
  AssertMatchingSilent('unit U;'#10'interface'#10'type'#10'  TDict<TKey, TValue> = class'#10'  public type'#10 +
    '    TEnumerator = class'#10'      function MoveNext: Boolean;'#10'    end;'#10'  end;'#10'implementation'#10 +
    'function TDict<TKey, TValue>.TEnumerator.MoveNext: Boolean; begin Result := False; end;'#10'end.');
  // Gegenprobe: Fehlt der Rumpf, wird er gemeldet.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDeclaredNotImplementedRule.Create, 'unit U;'#10 +
    'interface'#10'type'#10'  TDict<TKey, TValue> = class'#10'  public type'#10'    TEnumerator = class'#10 +
    '      function MoveNext: Boolean;'#10'    end;'#10'  end;'#10'implementation'#10'end.'))));
end;

procedure TDeclarationOrderRulesTests.SpecialFormCounterChecks;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Zwei echte Überladungen ohne overload, auch neben einem class constructor.
  mFindings := TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, Kunde('    class constructor Create;'#10 +
    '    constructor Create;'#10'    constructor Create(X: Integer);'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Create ist überladen, aber nicht mit overload markiert (wie E2254).', mFindings[0].Message);
  // Offene Arrays mit gleichem Elementtyp sind gleiche Parameter (E2252).
  mFindings := TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, Kunde(
    '    procedure Fill(const A: array of Integer); overload;'#10 +
    '    procedure Fill(const B: array of Integer); overload;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Fill mit denselben Parametern gibt es schon in Zeile 5 (wie E2252).', mFindings[0].Message);
  // Die Kurzform passt nicht, wenn es zwei Deklarationen gleichen Namens gibt.
  mFindings := TRuleAssert.Findings(TOverloadDirectiveMissingRule.Create, 'unit U;'#10'interface'#10 +
    'procedure P(A: Integer); overload;'#10'procedure P(S: string); overload;'#10'implementation'#10 +
    'procedure P;'#10'begin'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  // Ein wirklich fehlender Rumpf, auch neben "()" und Kurzform.
  mFindings := TRuleAssert.Findings(TDeclaredNotImplementedRule.Create, Kunde('    procedure Lauf;'#10 +
    '    procedure Halt(A: Integer);'#10'    procedure Fehlt;'#10).Replace('implementation'#10,
    'implementation'#10'procedure TKunde.Lauf(); begin end;'#10'procedure TKunde.Halt; begin end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('"TKunde.Fehlt" ist deklariert, aber nicht implementiert', mFindings[0].Message);
end;

function Rechnung(const ADeclarations: string): string;
begin
  Result := 'unit Rechnungen;'#10'interface'#10'implementation'#10 +
    'procedure TRechnung.Summieren(Betrag: Currency);'#10 + ADeclarations + 'begin'#10'end;'#10'end.';
end;

procedure TDeclarationOrderRulesTests.DuplicateDeclarationIssueExample;
var
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, Rechnung('var'#10'  Betrag: Currency;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cDuplicateDeclarationRuleId, mFindings[0].RuleId);
  Assert.AreEqual('Betrag ist schon als Parameter deklariert (wie E2004).', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  // Einzige Variable: der var-Abschnitt geht mit.
  Assert.AreEqual('Zweite Deklaration entfernen', mFindings[0].Fixes[0].Title);
  mText := TTextChanges.Apply(Rechnung('var'#10'  Betrag: Currency;'#10), mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Rechnung(''), mText);
  TRuleAssert.Silent(TDuplicateDeclarationRule.Create, mText);
  // Unter mehreren: nur die Zeile bzw. der Name.
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, Rechnung('var'#10'  Summe: Currency;'#10 +
    '  Betrag: Currency;'#10));
  Assert.AreEqual(Rechnung('var'#10'  Summe: Currency;'#10), TTextChanges.Apply(Rechnung('var'#10 +
    '  Summe: Currency;'#10'  Betrag: Currency;'#10), mFindings[0].Fixes[0].Edits));
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, Rechnung('var'#10'  Betrag, Summe: Currency;'#10));
  Assert.AreEqual(Rechnung('var'#10'  Summe: Currency;'#10), TTextChanges.Apply(Rechnung('var'#10 +
    '  Betrag, Summe: Currency;'#10), mFindings[0].Fixes[0].Edits));
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, Rechnung('var'#10'  Summe, Betrag: Currency;'#10));
  Assert.AreEqual(Rechnung('var'#10'  Summe: Currency;'#10), TTextChanges.Apply(Rechnung('var'#10 +
    '  Summe, Betrag: Currency;'#10), mFindings[0].Fixes[0].Edits));
end;

procedure TDeclarationOrderRulesTests.DuplicateDeclarationScopes;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Konstante und Variable, Typ und Label in einer Routine; zwei Parameter.
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, Rechnung('label'#10'  Weiter, Weiter;'#10 +
    'const'#10'  Satz = 19;'#10'type'#10'  TSatz = Integer;'#10'var'#10'  Satz: Integer;'#10'  TSatz: Integer;'#10));
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('Weiter ist schon als Label deklariert (wie E2004).', mFindings[0].Message);
  Assert.AreEqual('Satz ist schon als Konstante deklariert (wie E2004).', mFindings[1].Message);
  Assert.AreEqual('TSatz ist schon als Typ deklariert (wie E2004).', mFindings[2].Message);
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure P(A: Integer; var A: string);'#10'begin'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Felder, Methode und Property eines Typs; varianter Teil eines Records.
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, 'unit U;'#10'interface'#10'type'#10 +
    '  TKunde = class'#10'    FName, FOrt: string;'#10'  private'#10'    FName: string;'#10'    function Ort: string;'#10 +
    '    property Ort: string read FOrt;'#10'  end;'#10'  TForm = record'#10'    Art: Integer;'#10 +
    '    case Integer of'#10'      0: (Art: Byte);'#10'  end;'#10'implementation'#10'end.');
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('FName ist schon als Feld deklariert (wie E2004).', mFindings[0].Message);
  Assert.AreEqual('Ort ist schon als Methode deklariert (wie E2004).', mFindings[1].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[1].Fixes)));
  Assert.AreEqual('Art ist schon als Feld deklariert (wie E2004).', mFindings[2].Message);
  // Überladene Array-Properties übersetzt dcc (#1383, Cm.W1075); eine einfache Property gleichen Namens nicht.
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, 'unit U;'#10'interface'#10'type'#10 +
    '  TListe = class'#10'    function NachZahl(I: Integer): string;'#10'    function NachByte(I: Byte): string;'#10 +
    '    property Eintrag[I: Integer]: string read NachZahl; default;'#10 +
    '    property Eintrag[I: Byte]: string read NachByte; default;'#10 +
    '    property Eintrag: string read NachZahl;'#10'  end;'#10'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Eintrag ist schon als Property deklariert (wie E2004).', mFindings[0].Message);
  Assert.AreEqual(8, mFindings[0].Range.StartPos.Line);
  // Unit: interface und implementation sind ein Bereich.
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, 'unit U;'#10'interface'#10'var'#10 +
    '  Zaehler: Integer;'#10'implementation'#10'type'#10'  Zaehler = Integer;'#10'procedure Zaehler;'#10'begin'#10 +
    'end;'#10'end.');
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('Zaehler ist schon als Variable deklariert (wie E2004).', mFindings[0].Message);
  Assert.AreEqual('Zaehler ist schon als Variable deklariert (wie E2004).', mFindings[1].Message);
end;

procedure TDeclarationOrderRulesTests.DuplicateDeclarationUses;
const
  cSource = 'unit U;'#10'interface'#10'uses'#10'  System.SysUtils, System.Classes, System.SysUtils;'#10 +
    'implementation'#10'uses'#10'  System.Classes;'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, cSource);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('Unit System.SysUtils steht schon in uses (wie E2004).', mFindings[0].Message);
  Assert.AreEqual('Unit System.Classes steht schon im uses des interface (wie E2004).', mFindings[1].Message);
  Assert.AreEqual('Doppelten Eintrag entfernen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual('unit U;'#10'interface'#10'uses'#10'  System.SysUtils, System.Classes;'#10 +
    'implementation'#10'uses'#10'  System.Classes;'#10'end.', TTextChanges.Apply(cSource,
    mFindings[0].Fixes[0].Edits));
  Assert.AreEqual('unit U;'#10'interface'#10'uses'#10'  System.SysUtils, System.Classes, System.SysUtils;'#10 +
    'implementation'#10'end.', TTextChanges.Apply(cSource, mFindings[1].Fixes[0].Edits));
  // checkUses = false schaltet nur diesen Teil ab.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDuplicateDeclarationRule.Create, cSource,
    '{"rules": {"duplicate-declaration": {"checkUses": false}}}', 'U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDuplicateDeclarationRule.Create,
    Rechnung('var'#10'  Betrag: Currency;'#10), '{"rules": {"duplicate-declaration": {"checkUses": false}}}',
    'U.pas'))));
end;

procedure TDeclarationOrderRulesTests.DuplicateDeclarationSilentCases;
begin
  // Überladungen und Rümpfe, Vorwärtsdeklaration, TList neben TList<T>, Feld und gleichnamiger
  // Parameter einer Methode, lokale Variable wie ein Feld, {$IFDEF}/{$ELSE}.
  TRuleAssert.Silent(TDuplicateDeclarationRule.Create, 'unit U;'#10'interface'#10'uses'#10'  System.SysUtils;'#10 +
    'type'#10'  TKunde = class;'#10'  TListe<T> = class'#10'  end;'#10'  TListe = class'#10'  end;'#10 +
    '  TKunde = class'#10'    FName: string;'#10'    procedure Setzen(FName: string); overload;'#10 +
    '    procedure Setzen(A: Integer); overload;'#10'  end;'#10'procedure Global;'#10'implementation'#10 +
    'procedure Global;'#10'begin'#10'end;'#10'procedure TKunde.Setzen(FName: string);'#10'var'#10'  A: Integer;'#10 +
    'begin'#10'end;'#10'procedure TKunde.Setzen(A: Integer);'#10'begin'#10'end;'#10'{$IFDEF DEBUG}'#10'var'#10 +
    '  Stufe: Integer;'#10'{$ELSE}'#10'const'#10'  Stufe = 0;'#10'{$ENDIF}'#10'end.');
end;

procedure TDeclarationOrderRulesTests.DuplicateDeclarationOverloadedDefaultProperty;
const
  cKopf = 'unit U;'#10'interface'#10'type'#10'  TListe = class'#10 +
    '    function GetName(const AName: string): Integer;'#10'    function GetIndex(AIndex: Integer): Integer;'#10;
var
  mFindings: TArray<TRuleFinding>;
begin
  // #1380: default-Properties dürfen unter demselben Namen überladen werden (dcc-Fall DK6).
  TRuleAssert.Silent(TDuplicateDeclarationRule.Create, cKopf +
    '    property Eintrag[const AName: string]: Integer read GetName; default;'#10 +
    '    property Eintrag[AIndex: Integer]: Integer read GetIndex; default;'#10'  end;'#10'implementation'#10'end.');
  // Ohne default bleibt es eine doppelte Property.
  mFindings := TRuleAssert.Findings(TDuplicateDeclarationRule.Create, cKopf +
    '    property Eintrag[const AName: string]: Integer read GetName; default;'#10 +
    '    property Eintrag[AIndex: Integer]: Integer read GetIndex;'#10'  end;'#10'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Line);
end;

procedure TDeclarationOrderRulesTests.DuplicateDeclarationOptions;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDuplicateDeclarationRule.Create,
    Rechnung('var'#10'  Betrag: Currency;'#10), '{"rules": {"duplicate-declaration": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDuplicateDeclarationRule.Create,
    Rechnung('var'#10'  Betrag: Currency;'#10), '{"rules": {"group:compiler": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDuplicateDeclarationRule.Create,
    Rechnung('var'#10'  Betrag: Currency;'#10), '{"rules": {"duplicate-declaration": {"exclude": ["Alt/*.pas"]}}}',
    'Alt/U.pas'))));
  TConfigurationParser.Parse('{"rules": {"duplicate-declaration": {"checkUses": "ja"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

function Wert(const ABranches: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TArt = (waZahl, waText);'#10'  TWert = record'#10 +
    '    case Art: TArt of'#10 + ABranches + '  end;'#10'implementation'#10'end.';
end;

function Typen(const ATypes: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TName = record'#10'    S: string;'#10'  end;'#10 +
    '  TZaehler = record'#10'    N: Integer;'#10'    class operator Initialize(out ADest: TZaehler);'#10'  end;'#10 +
    ATypes + 'implementation'#10'end.';
end;

{ TDeclarationTypeRulesTests }

procedure TDeclarationTypeRulesTests.VariantManagedIssueExample;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mSource := Wert('      waZahl: (Zahl: Double);'#10'      waText: (Text: string);'#10);
  mFindings := TRuleAssert.Findings(TVariantRecordManagedFieldRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('variant-record-managed-field', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('string braucht Finalisierung und ist im varianten Teil nicht erlaubt (wie E2154).',
    mFindings[0].Message);
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(21, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(27, mFindings[0].Range.EndPos.Character);
  Assert.AreEqual(2, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('ShortString verwenden (höchstens 255 Zeichen)', mFindings[0].Fixes[0].Title);
  Assert.AreEqual('Text in den festen Teil verschieben', mFindings[0].Fixes[1].Title);
  Assert.AreEqual(Wert('      waZahl: (Zahl: Double);'#10'      waText: (Text: ShortString);'#10),
    TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits));
  mSource := TTextChanges.Apply(mSource, mFindings[0].Fixes[1].Edits);
  Assert.AreEqual('unit U;'#10'interface'#10'type'#10'  TArt = (waZahl, waText);'#10'  TWert = record'#10 +
    '    Text: string;'#10'    case Art: TArt of'#10'      waZahl: (Zahl: Double);'#10'      waText: ();'#10 +
    '  end;'#10'implementation'#10'end.', mSource);
  mTree := TPascalParser.Parse(mSource);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
  TRuleAssert.Silent(TVariantRecordManagedFieldRule.Create, mSource);
end;

procedure TDeclarationTypeRulesTests.VariantManagedKinds;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TVariantRecordManagedFieldRule.Create, Typen('  TWert = record'#10 +
    '    case Integer of'#10'      0: (A: array of Integer);'#10'      1: (B: TBytes);'#10'      2: (C: IInterface);'#10 +
    '      3: (D: Variant);'#10'      4: (E: TName);'#10'      5: (F: array[0..1] of WideString);'#10 +
    '      6: (G: TZaehler);'#10'  end;'#10));
  Assert.AreEqual(7, Integer(Length(mFindings)));
  Assert.AreEqual('array of Integer braucht Finalisierung und ist im varianten Teil nicht erlaubt (wie E2154).',
    mFindings[0].Message);
  Assert.AreEqual('TName braucht Finalisierung und ist im varianten Teil nicht erlaubt (wie E2154).',
    mFindings[4].Message);
  Assert.AreEqual(1, Integer(Length(mFindings[4].Fixes)));
  Assert.AreEqual('TZaehler braucht Initialisierung und ist im varianten Teil nicht erlaubt (wie E2418).',
    mFindings[6].Message);
end;

procedure TDeclarationTypeRulesTests.VariantManagedMoveFixes;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Letztes Feld eines Zweigs mit Vorgänger, Feld in der Mitte.
  mSource := Wert('      waZahl: (Zahl: Double; Name, Text: string);'#10'      waText: (Wert: string; N: Integer);'#10);
  mFindings := TRuleAssert.Findings(TVariantRecordManagedFieldRule.Create, mSource);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('Name,Text in den festen Teil verschieben', mFindings[0].Fixes[1].Title);
  Assert.AreEqual(Wert('      waZahl: (Zahl: Double);'#10'      waText: (Wert: string; N: Integer);'#10).Replace(
    '    case', '    Name, Text: string;'#10'    case'), TTextChanges.Apply(mSource, mFindings[0].Fixes[1].Edits));
  Assert.AreEqual(Wert('      waZahl: (Zahl: Double; Name, Text: string);'#10'      waText: (N: Integer);'#10).Replace(
    '    case', '    Wert: string;'#10'    case'), TTextChanges.Apply(mSource, mFindings[1].Fixes[1].Edits));
  // Verschachtelter varianter Teil: nur ShortString.
  mFindings := TRuleAssert.Findings(TVariantRecordManagedFieldRule.Create, Wert('      waZahl: (Zahl: Double);'#10 +
    '      waText: (case Boolean of'#10'        True: (Text: string));'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
end;

procedure TDeclarationTypeRulesTests.VariantManagedGenericAndFile;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Typen('  TBox<T> = record'#10'    case Integer of'#10'      0: (Wert: T);'#10'      1: (Zahl: Integer);'#10 +
    '  end;'#10'  TDatei = file of string;'#10'  TZaehlerDatei = file of TZaehler;'#10);
  mFindings := TRuleAssert.Findings(TVariantRecordManagedFieldRule.Create, mSource);
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('Typparameter T kann Finalisierung brauchen und ist im varianten Teil nicht erlaubt; ' +
    'record-Einschränkung verwenden (wie E2569).', mFindings[0].Message);
  Assert.AreEqual('T: record einschränken', mFindings[0].Fixes[1].Title);
  TRuleAssert.Silent(TVariantRecordManagedFieldRule.Create, Typen('  TBox<T: record> = record'#10 +
    '    case Integer of'#10'      0: (Wert: T);'#10'  end;'#10));
  Assert.IsTrue(TTextChanges.Apply(mSource, mFindings[0].Fixes[1].Edits).Contains('TBox<T: record> = record'));
  Assert.AreEqual('string braucht Finalisierung und ist in einem Dateityp nicht erlaubt (wie E2155).',
    mFindings[1].Message);
  Assert.IsTrue(TTextChanges.Apply(mSource, mFindings[1].Fixes[0].Edits).Contains('file of ShortString;'));
  Assert.AreEqual('TZaehler braucht Initialisierung und ist in einem Dateityp nicht erlaubt (wie E2417).',
    mFindings[2].Message);
  // <K, V> ohne Einschränkung: Meldung ohne Korrektur zum Einschränken.
  mFindings := TRuleAssert.Findings(TVariantRecordManagedFieldRule.Create, Typen('  TPaar<K, V> = record'#10 +
    '    case Integer of'#10'      0: (Schluessel: K);'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
end;

procedure TDeclarationTypeRulesTests.VariantManagedFromIndex;
var
  mIndex: ISymbolIndex;
  mFindings: TArray<TRuleFinding>;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Fremd;'#10'interface'#10'type'#10'  TFremd = record'#10 +
    '    Name: string;'#10'  end;'#10'  TFremdZaehler = record'#10'    class operator Finalize(var ADest: TFremdZaehler);'#10 +
    '  end;'#10'  TFremdZahl = record'#10'    N: Integer;'#10'  end;'#10'implementation'#10'end.', 'C:\P\Fremd.pas', nil));
  mFindings := TRuleAssert.IndexFindings(TVariantRecordManagedFieldRule.Create, 'unit U;'#10'interface'#10'uses'#10 +
    '  Fremd;'#10'type'#10'  TWert = record'#10'    case Integer of'#10'      0: (A: TFremd);'#10 +
    '      1: (B: TFremdZaehler);'#10'      2: (C: TFremdZahl);'#10'  end;'#10'implementation'#10'end.', mIndex, '', '');
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Message.StartsWith('TFremd braucht Finalisierung'));
  Assert.IsTrue(mFindings[1].Message.StartsWith('TFremdZaehler braucht Initialisierung'));
end;

procedure TDeclarationTypeRulesTests.VariantManagedSilentCases;
begin
  // Kurze Strings, einfache Typen, Klassen, Zeiger, unbekannte Typen, fester Teil, eingeschränkte Parameter.
  TRuleAssert.Silent(TVariantRecordManagedFieldRule.Create, Typen('  TWert = record'#10'    Name: string;'#10 +
    '    case Integer of'#10'      0: (A: ShortString);'#10'      1: (B: string[20]);'#10'      2: (C: Integer);'#10 +
    '      3: (D: TObject);'#10'      4: (E: PChar);'#10'      5: (F: TUnbekannt);'#10'      6: (G: array[0..3] of Byte);'#10 +
    '      7: (H: ^string);'#10'  end;'#10'  TBox<T: class; U: record> = record'#10'    W: T;'#10 +
    '    case Integer of'#10'      0: (A: T);'#10'      1: (B: U);'#10'  end;'#10'  TDatei = file of Integer;'#10 +
    '  TRoh = file;'#10'  TKurz = file of ShortString;'#10));
end;

procedure TDeclarationTypeRulesTests.VariantManagedOffAndExclude;
var
  mSource: string;
begin
  mSource := Wert('      waText: (Text: string);'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TVariantRecordManagedFieldRule.Create, mSource,
    '{"rules": {"variant-record-managed-field": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TVariantRecordManagedFieldRule.Create, mSource,
    '{"rules": {"variant-record-managed-field": {"exclude": ["Source/*.pas"]}}}', 'Source/U.pas'))));
end;

function Groesse(const ATypes: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10 + ATypes + 'implementation'#10'end.';
end;

procedure TDeclarationTypeRulesTests.TypeTooLargeIssueExample;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, Groesse('  TPuffer = array[0..High(Integer)] of Int64;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('type-too-large', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('TPuffer ist 16 GB groß; erlaubt sind 2 GB (wie E2100).', mFindings[0].Message);
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(9, mFindings[0].Range.EndPos.Character);
  // Korrigierte Form: halber Indexbereich bzw. dynamisches Array.
  TRuleAssert.Silent(TTypeTooLargeRule.Create, Groesse('  TPuffer = array[0..High(Integer) div 16] of Int64;'#10 +
    '  TListe = array of Int64;'#10));
end;

procedure TDeclarationTypeRulesTests.TypeTooLargeRecordsAndNames;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Konstanten, Aufzählung als Index, mehrdimensional, Record aus zwei großen Feldern, Variable, Folgefehler.
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, 'unit U;'#10'interface'#10'const'#10 +
    '  Anzahl = 1 shl 20;'#10'type'#10'  TFarbe = (Rot, Gruen, Blau);'#10 +
    '  TBlock = array[0..Anzahl - 1] of Byte;'#10'  TFlaeche = array[TFarbe, 0..Anzahl - 1, Word] of Byte;'#10 +
    '  TPaar = record'#10'    A, B: array[1..1024] of TBlock;'#10'  end;'#10'  TGross = record'#10 +
    '    Paar: TPaar;'#10'  end;'#10'var'#10'  Feld: array[Integer] of Byte;'#10'implementation'#10'end.');
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('TFlaeche ist 192 GB groß; erlaubt sind 2 GB (wie E2100).', mFindings[0].Message);
  Assert.AreEqual('TPaar ist mindestens 2 GB groß; erlaubt sind 2 GB (wie E2100).', mFindings[1].Message);
  Assert.AreEqual('Feld ist 4 GB groß; erlaubt sind 2 GB (wie E2100).', mFindings[2].Message);
  // Unbekannte Teile zählen 0, Zeiger mindestens 4 Byte.
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, Groesse('  TListe = array[0..$3FFFFFFF] of record'#10 +
    '    Text: string;'#10'    Fremd: TUnbekannt;'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('TListe ist mindestens 4 GB groß; erlaubt sind 2 GB (wie E2100).', mFindings[0].Message);
  // Inneres Feld über der Grenze: dort gemeldet, der Record nicht noch einmal.
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, Groesse('  TDaten = record'#10 +
    '    A, B: array[0..MaxInt] of Int64;'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('A, B ist 16 GB groß; erlaubt sind 2 GB (wie E2100).', mFindings[0].Message);
end;

procedure TDeclarationTypeRulesTests.TypeTooLargeGenericInstance;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TTypeTooLargeRule.Create, Groesse('  TFeld<T> = array[0..$FFFFFFF] of T;'#10 +
    '  TKlein = TFeld<Byte>;'#10'  TGross = TFeld<Int64>;'#10'  THuelle = record'#10'    Werte: TFeld<Double>;'#10 +
    '  end;'#10));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('TFeld<Int64> ist 2 GB groß; erlaubt sind 2 GB (wie E2543).', mFindings[0].Message);
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('TFeld<Double> ist 2 GB groß; erlaubt sind 2 GB (wie E2543).', mFindings[1].Message);
end;

procedure TDeclarationTypeRulesTests.TypeTooLargeSilentCases;
begin
  // Knapp unter 2 GB, dynamische Arrays, Klassen, unbekannte Grenzen, Index aus fremder Unit, typisierte Konstante.
  TRuleAssert.Silent(TTypeTooLargeRule.Create, 'unit U;'#10'interface'#10'const'#10'  Grenze: Integer = MaxInt;'#10 +
    'type'#10'  TFast = array[0..MaxInt - 1] of Byte;'#10'  TDyn = array of array of Int64;'#10 +
    '  TKlasse = class'#10'    Werte: array[0..1000] of Int64;'#10'  end;'#10 +
    '  TFremd = array[0..Fremd.Maximum] of Int64;'#10'  TTypisiert = array[0..Grenze] of Int64;'#10 +
    '  TOffen<T> = array[0..MaxInt] of T;'#10'  TKurz = array[0..$FFFF] of string[200];'#10'implementation'#10'end.');
end;

procedure TDeclarationTypeRulesTests.TypeTooLargeOffAndExclude;
var
  mSource: string;
begin
  mSource := Groesse('  TPuffer = array[0..High(Integer)] of Int64;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TTypeTooLargeRule.Create, mSource,
    '{"rules": {"type-too-large": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TTypeTooLargeRule.Create, mSource,
    '{"rules": {"type-too-large": {"exclude": ["Source/*.pas"]}}}', 'Source/U.pas'))));
end;

const
  cDefaultOn = '{"rules": {"default-parameter": "warning"}}';

function DefaultFindings(const ASource: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TDefaultParameterRule.Create, ASource, cDefaultOn);
end;

/// <summary>Wendet die einzige Korrektur an; das Ergebnis muss fehlerfrei parsen.</summary>
function DefaultFixed(const ASource: string): string;
var
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mFindings := DefaultFindings(ASource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Result := TTextChanges.Apply(ASource, mFindings[0].Fixes[0].Edits);
  mTree := TPascalParser.Parse(Result);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)), Result);
  finally
    mTree.Free;
  end;
end;

procedure TDeclarationTypeRulesTests.DefaultParameterReportedWithFix;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  Assert.IsTrue(TRuleProfiles.IsExperimental((TDefaultParameterRule.Create as IRule).Descriptor.Id), 'Standard aus');
  mSource := 'unit U;'#10'interface'#10'procedure Exportieren(const Datei: string; MitKopf: Boolean = True);'#10 +
    'implementation'#10'procedure Exportieren(const Datei: string; MitKopf: Boolean);'#10'begin'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDefaultParameterRule.Create, mSource))));
  mFindings := DefaultFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Standardparameter; eine Überladung ohne MitKopf hält den Vorgabewert in der Bibliothek.',
    mFindings[0].Message);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('unit U;'#10'interface'#10'procedure Exportieren(const Datei: string); overload;'#10 +
    'procedure Exportieren(const Datei: string; MitKopf: Boolean); overload;'#10'implementation'#10 +
    'procedure Exportieren(const Datei: string);'#10'begin'#10'  Exportieren(Datei, True);'#10'end;'#10#10 +
    'procedure Exportieren(const Datei: string; MitKopf: Boolean);'#10'begin'#10'end;'#10'end.',
    DefaultFixed(mSource));
  // Die korrigierte Form meldet nichts mehr.
  Assert.AreEqual(0, Integer(Length(DefaultFindings(DefaultFixed(mSource)))));
end;

procedure TDeclarationTypeRulesTests.DefaultParameterMethodWithSeveral;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Der Rumpf wiederholt einen Standardwert; er fällt weg.
  mSource := ClassUnit('  public'#10'    function Summe(A: Integer; B: Integer = 1; C: Integer = 2): Integer;',
    'function TRechner.Summe(A: Integer; B: Integer = 1; C: Integer = 2): Integer;'#10'begin'#10 +
    '  Result := A + B + C;'#10'end;', 'TRechner = class');
  mFindings := DefaultFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Standardparameter; Überladungen ohne B und C halten die Vorgabewerte in der Bibliothek.',
    mFindings[0].Message);
  Assert.AreEqual(ClassUnit('  public'#10'    function Summe(A: Integer): Integer; overload;'#10 +
    '    function Summe(A: Integer; B: Integer): Integer; overload;'#10 +
    '    function Summe(A: Integer; B: Integer; C: Integer): Integer; overload;',
    'function TRechner.Summe(A: Integer): Integer;'#10'begin'#10'  Result := Summe(A, 1, 2);'#10'end;'#10#10 +
    'function TRechner.Summe(A: Integer; B: Integer): Integer;'#10'begin'#10'  Result := Summe(A, B, 2);'#10 +
    'end;'#10#10'function TRechner.Summe(A: Integer; B: Integer; C: Integer): Integer;'#10'begin'#10 +
    '  Result := A + B + C;'#10'end;', 'TRechner = class'), DefaultFixed(mSource));
end;

procedure TDeclarationTypeRulesTests.DefaultParameterImplementationOnly;
var
  mSource: string;
begin
  mSource := 'unit U;'#10'interface'#10'implementation'#10'function Teil(const S: string; N: Integer = 3): string;'#10 +
    'begin'#10'  Result := Copy(S, 1, N);'#10'end;'#10'end.';
  // Die Überladung ruft die volle Fassung auf und steht deshalb dahinter (sonst E2034).
  Assert.AreEqual('unit U;'#10'interface'#10'implementation'#10 +
    'function Teil(const S: string; N: Integer): string; overload;'#10'begin'#10'  Result := Copy(S, 1, N);'#10'end;'#10#10 +
    'function Teil(const S: string): string; overload;'#10'begin'#10'  Result := Teil(S, 3);'#10'end;'#10'end.',
    DefaultFixed(mSource));
  mSource := 'program P;'#10'procedure Lauf(A: Integer = 1; B: Integer = 2);'#10'begin'#10'end;'#10#10 +
    'procedure Weiter;'#10'begin'#10'  Lauf;'#10'end;'#10'begin'#10'end.';
  Assert.AreEqual('program P;'#10'procedure Lauf(A: Integer; B: Integer); overload;'#10'begin'#10'end;'#10#10 +
    'procedure Lauf; overload;'#10'begin'#10'  Lauf(1, 2);'#10'end;'#10#10 +
    'procedure Lauf(A: Integer); overload;'#10'begin'#10'  Lauf(A, 2);'#10'end;'#10#10 +
    'procedure Weiter;'#10'begin'#10'  Lauf;'#10'end;'#10'begin'#10'end.', DefaultFixed(mSource));
  // Keine andere Unit sieht Teil: sicher, auch für --fix und die Sammelkorrektur.
  Assert.IsTrue(DefaultFindings(mSource)[0].Fixes[0].Safe);
end;

procedure TDeclarationTypeRulesTests.DefaultParameterSafeOnlyInsideUnit;
var
  mSource: string;
begin
  // interface: Eine andere Unit könnte Exportieren als Methodenzeiger nehmen; nur einzeln anwendbar.
  mSource := 'unit U;'#10'interface'#10'procedure Exportieren(const Datei: string; MitKopf: Boolean = True);'#10 +
    'implementation'#10'procedure Exportieren(const Datei: string; MitKopf: Boolean);'#10'begin'#10'end;'#10'end.';
  Assert.IsFalse(DefaultFindings(mSource)[0].Fixes[0].Safe);
  // Methode einer Klasse aus dem implementation-Teil: unitintern, sicher.
  mSource := 'unit U;'#10'interface'#10'implementation'#10'type'#10'  TRechner = class'#10 +
    '    function Summe(A: Integer; B: Integer = 1): Integer;'#10'  end;'#10 +
    'function TRechner.Summe(A: Integer; B: Integer): Integer;'#10'begin'#10'  Result := A + B;'#10'end;'#10'end.';
  Assert.IsTrue(DefaultFindings(mSource)[0].Fixes[0].Safe);
  // Programmdatei: niemand bindet sie ein.
  mSource := 'program P;'#10'procedure Lauf(N: Integer = 1);'#10'begin'#10'end;'#10'begin'#10'  Lauf;'#10'end.';
  Assert.IsTrue(DefaultFindings(mSource)[0].Fixes[0].Safe);
end;

procedure TDeclarationTypeRulesTests.DefaultParameterWithoutFix;
const
  cCases: array[0..4] of string = (
    // virtual: Nachfahren überschreiben genau diese Signatur.
    'unit U;'#10'interface'#10'type'#10'  TFoo = class'#10'    procedure P(A: Integer = 0); virtual;'#10'  end;'#10 +
    'implementation'#10'procedure TFoo.P(A: Integer);'#10'begin'#10'end;'#10'end.',
    // Interface: jede Klasse müsste beide Überladungen umsetzen.
    'unit U;'#10'interface'#10'type'#10'  IFoo = interface'#10'    procedure P(A: Integer = 0);'#10'  end;'#10 +
    'implementation'#10'end.',
    // Als Wert benutzt: @P wäre mehrdeutig.
    'unit U;'#10'interface'#10'implementation'#10'procedure P(A: Integer = 0);'#10'begin'#10'end;'#10 +
    'procedure Q;'#10'begin'#10'  Zeiger := @P;'#10'end;'#10'end.',
    // Es gibt schon eine Überladung.
    'unit U;'#10'interface'#10'procedure P(A: Integer = 0); overload;'#10'procedure P(const S: string); overload;'#10 +
    'implementation'#10'procedure P(A: Integer);'#10'begin'#10'end;'#10'procedure P(const S: string);'#10'begin'#10 +
    'end;'#10'end.',
    // Bedingte Übersetzung.
    'unit U;'#10'interface'#10'{$IFDEF DEBUG}'#10'procedure P(A: Integer = 0);'#10'{$ENDIF}'#10'implementation'#10 +
    '{$IFDEF DEBUG}'#10'procedure P(A: Integer);'#10'begin'#10'end;'#10'{$ENDIF}'#10'end.');
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  for mSource in cCases do
  begin
    mFindings := DefaultFindings(mSource);
    Assert.AreEqual(1, Integer(Length(mFindings)), mSource);
    Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)), mSource);
  end;
  // Ohne Standardwert keine Meldung; der Rumpf zur Deklaration zählt nicht doppelt.
  Assert.AreEqual(0, Integer(Length(DefaultFindings('unit U;'#10'interface'#10'procedure P(A: Integer);'#10 +
    'implementation'#10'procedure P(A: Integer);'#10'begin'#10'end;'#10'end.'))));
end;

procedure TDeclarationTypeRulesTests.DefaultParameterSwitchedOff;
var
  mSource: string;
begin
  mSource := 'unit U;'#10'interface'#10'implementation'#10'procedure P(A: Integer = 0);'#10'begin'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDefaultParameterRule.Create, mSource,
    '{"rules": {"default-parameter": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDefaultParameterRule.Create, mSource,
    '{"rules": {"default-parameter": {"severity": "warning", "exclude": ["Alt/**"]}}}', 'Alt/U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDefaultParameterRule.Create, mSource,
    '{"rules": {"default-parameter": {"severity": "warning", "exclude": ["Alt/**"]}}}', 'Neu/U.pas'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TDeclarationRulesTests);
  TDUnitX.RegisterTestFixture(TDeclarationOrderRulesTests);
  TDUnitX.RegisterTestFixture(TDeclarationTypeRulesTests);

end.
