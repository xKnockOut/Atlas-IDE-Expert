unit Atlas.Common.Semantics.UnresolvedNames.Tests;

// Tests für nicht auflösbare Bezeichner (#178, MCP check_code); TextFile und
// die alte object-Syntax mit New/Dispose/Fail (#1382).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver;

type
  [TestFixture]
  TUnresolvedNamesTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    function Names(const AText: string): string;
    /// <summary>Wie Names, je Eintrag mit Code und object-Typ: "Anlegen=E2601/TAltObjekt;".</summary>
    function Coded(const AText: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReportsUnknownName;
    [Test]
    procedure KnowsLocalsUsesAndIntrinsics;
    /// <summary>CompilerVersion steht in System.pas nur im Kommentar: auch mit indizierter System bekannt.</summary>
    [Test]
    procedure KnowsCompilerVersion;
    /// <summary>Selbstprüfung von Atlas (DeltaE2000): Record-Parameter A und B mit gleichnamigen Feldern,
    /// Intrinsics für Gleitkomma und Routinen aus einer Unit in uses (wie System.Math).</summary>
    [Test]
    procedure KnowsFloatMathOnRecordParameters;
    /// <summary>#1239: Variable aus for var … in mit begin … end.</summary>
    [Test]
    procedure KnowsForInVariableInBlock;
    [Test]
    procedure SkipsWithAndExceptionVariables;
    /// <summary>Typparameter der Klasse gelten in den Rümpfen ihrer Methoden, auch in class function und als
    /// Argument von TypeInfo, SizeOf und GetTypeKind (TComparer&lt;T&gt; aus System.Generics.Defaults).</summary>
    [Test]
    procedure KnowsTypeParametersInGenericMethodBodies;
    [Test]
    procedure NeedsSystemUnit;
    [Test]
    procedure RuleReportsInEditorOnlyWithIndex;
    [Test]
    procedure KnowsCastsUnitPrefixesAndNestedTypes;
    [Test]
    procedure KnowsMembersOfStrictNestedTypes;
    [Test]
    procedure SkipsNamesWithUnknownAncestor;
    [Test]
    procedure UsesKnownNeedsEveryUnit;
    /// <summary>class(TAlias) mit TAlias = TBasis: Member von TBasis sind geerbt.</summary>
    [Test]
    procedure AncestorThroughAlias;
    /// <summary>Erster uses-Eintrag eines Programms nach einem Kommentar, ohne „in“ (AtlasServer.dpr).</summary>
    [Test]
    procedure FirstUsesEntryOfProgram;
    [Test]
    procedure KnowsTextFile;
    /// <summary>Werte anonymer Aufzählungen (set of (…), Feld und Variable mit (…)) sind in der Unit sichtbar,
    /// in einer anderen auch über uses (jvcl, cnvcl, Alcinoe; dcc 13 übersetzt).</summary>
    [Test]
    procedure KnowsAnonymousEnumValues;
    /// <summary>Intrinsics ohne Deklaration in System.pas: GetDir, VarClear, VarArrayRedim,
    /// AddressOfReturnAddress (dcc 13 übersetzt ohne System.Variants).</summary>
    [Test]
    procedure KnowsDirectoryAndVariantIntrinsics;
    [Test]
    procedure KnowsFileRoutines;
    [Test]
    procedure KnowsOldObjectSyntax;
    [Test]
    procedure ReportsMissingConstructorAndDestructor;
    [Test]
    procedure ReportsFailOutsideConstructor;
    /// <summary>#2309: Mitglied, das der sicher bekannte Typ des Empfängers nicht hat (E2003): Feld eines eigenen
    /// Typs (FFont.Handle), Aufzählungswert mit Typ davor (TSignalKind.None), Interface-Mitglied
    /// (IOTAProcessModule.FileName).</summary>
    [Test]
    procedure ReportsMissingMembers;
    /// <summary>#2309: Gefundene Mitglieder (geerbt, über Helfer, Varianten-Record, Zeiger auf Record) und
    /// Empfänger, deren Typ nicht sicher oder nicht vollständig bekannt ist, bleiben still.</summary>
    [Test]
    procedure KnowsMembersAndUncertainReceivers;
    /// <summary>#2309 (Atlas.IDE.Tests.Testing.ExplorerController, ResultsOfProject): Rümpfe anonymer Methoden werden geprüft;
    /// Parameter, lokale Variablen und Namen der umgebenden Routine sind dort bekannt.</summary>
    [Test]
    procedure ChecksAnonymousMethodBodies;
    /// <summary>Werte einer Aufzählung aus dem type-Abschnitt einer Routine sind dort und in verschachtelten
    /// Routinen bekannt (Fehlalarm in cnwizards/cnvcl).</summary>
    [Test]
    procedure KnowsLocalEnumValues;
    /// <summary>Mit &amp; maskierte Bezeichner (&amp;Type, &amp;Message, &amp;if) als Mitglied und als Routine
    /// (Fehlalarm in Alcinoe und DMVCFramework).</summary>
    [Test]
    procedure KnowsEscapedNames;
    /// <summary>#2811: Ein Parameter vom Typ TPanel meint den eingebetteten TAussen.TPanel der Methodenklasse, nicht
    /// den gleichnamigen Typ aus uses.</summary>
    [Test]
    procedure ParameterUsesNestedTypeOfMethodClass;
    /// <summary>#2811: Ein Feld im interface-Teil wird mit dem uses des interface-Teils aufgelöst, auch wenn ein
    /// Methodenrumpf fragt und das implementation-uses einen gleichnamigen Typ hat.</summary>
    [Test]
    procedure FieldTypeUsesUsesOfItsSection;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.UnresolvedNames,
  Atlas.Common.Configuration.Contract,
  Rules.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Registry,
  Rules.Engine,
  Rules.Internals.Builtin.Unresolved,
  Atlas.Common.Findings.Contract;

const
  cUnitSystem =
    'unit System;'#10 +
    'interface'#10 +
    'type'#10 +
    '  Integer = -2147483648..2147483647;'#10 +
    '  TObject = class'#10 +
    '  end;'#10 +
    '  IInterface = interface'#10 +
    '  end;'#10 +
    '  Exception = class(TObject)'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';
  cUnitBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'procedure Melde(A: Integer);'#10 +
    'implementation'#10 +
    'procedure Melde(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

{ TUnresolvedNamesTests }

function TUnresolvedNamesTests.Names(const AText: string): string;
var
  mTree: TSyntaxTree;
  mName: TUnresolvedName;
begin
  Result := '';
  mTree := TPascalParser.Parse(AText);
  try
    for mName in TUnresolvedNames.Find(FResolver, mTree, 'C:\P\Haupt.pas') do
    begin
      Result := Result + mName.Name + Format('@%d:%d;', [mName.Range.StartPos.Line, mName.Range.StartPos.Character]);
    end;
  finally
    mTree.Free;
  end;
end;

function TUnresolvedNamesTests.Coded(const AText: string): string;
var
  mTree: TSyntaxTree;
  mName: TUnresolvedName;
begin
  Result := '';
  mTree := TPascalParser.Parse(AText);
  try
    for mName in TUnresolvedNames.Find(FResolver, mTree, 'C:\P\Haupt.pas') do
    begin
      Result := Result + Format('%s=%s/%s;', [mName.Name, mName.Code, mName.Owner]);
    end;
  finally
    mTree.Free;
  end;
end;

procedure TUnresolvedNamesTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitSystem, 'C:\Lib\System.pas', nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, 'C:\P\Basis.pas', nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TUnresolvedNamesTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

/// <summary>Unit mit object-Typ wie in den Fällen Cm.E2601/Cm.E2602; ABody steht in der Routine Fall.</summary>
function ObjectUnit(const ABody: string): string;
begin
  Result := 'unit Haupt;'#10'interface'#10'type'#10'  TAltObjekt = object'#10'    Wert: Integer;'#10 +
    '    constructor Init;'#10'    destructor Done;'#10'  end;'#10'  PAltObjekt = ^TAltObjekt;'#10 +
    '  PZahl = ^Integer;'#10'implementation'#10'constructor TAltObjekt.Init;'#10'begin'#10'end;'#10 +
    'destructor TAltObjekt.Done;'#10'begin'#10'end;'#10'procedure Fall;'#10'var'#10'  mObjekt: PAltObjekt;'#10 +
    '  mZahl: PZahl;'#10'begin'#10 + ABody + 'end;'#10'end.';
end;

procedure TUnresolvedNamesTests.ReportsUnknownName;
begin
  Assert.AreEqual('Unbekannt@5:2;', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure P;'#10 +
    'begin'#10 +
    '  Unbekannt(1);'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsLocalsUsesAndIntrinsics;
begin
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'function P(A: Integer): Integer;'#10 +
    'var'#10 +
    '  B: Integer;'#10 +
    'begin'#10 +
    '  B := A;'#10 +
    '  Inc(B);'#10 +
    '  Melde(Length(''x'') + B);'#10 +
    '  Result := B;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsCompilerVersion;
begin
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'function Version: Double;'#10 +
    'begin'#10 +
    '  Result := CompilerVersion;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsFloatMathOnRecordParameters;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(
    'unit Mathe;'#10 +
    'interface'#10 +
    'function Power(const ABase, AExponent: Double): Double; overload;'#10 +
    'function DegToRad(const ADegrees: Double): Double; inline;'#10 +
    'implementation'#10 +
    'end.', 'C:\Lib\Mathe.pas', nil));
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TLab = record'#10 +
    '    L, A, B: Double;'#10 +
    '  end;'#10 +
    '  TFarbe = class'#10 +
    '    class function Abstand(const A, B: TLab): Double; static;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'uses Mathe;'#10 +
    'class function TFarbe.Abstand(const A, B: TLab): Double;'#10 +
    'var'#10 +
    '  mC: Double;'#10 +
    'begin'#10 +
    '  mC := Sqrt(Sqr(A.A) + Sqr(A.B)) + Sqrt(Power(B.A, 7));'#10 +
    '  Result := Abs(B.L - A.L) + mC * Sin(DegToRad(A.B)) + Cos(DegToRad(B.B)) + Exp(-Sqr(A.L / 25));'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsForInVariableInBlock;
begin
  // #1239: for var X in … do begin … end; die Variable gilt im ganzen Rumpf.
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure P(const AWerte: TArray<string>);'#10 +
    'begin'#10 +
    '  for var mKunde in AWerte do'#10 +
    '  begin'#10 +
    '    Writeln(mKunde);'#10 +
    '  end;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsAnonymousEnumValues;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(
    'unit Modi;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TDatei = class'#10 +
    '    fMode: (mUnknown, mRead, mWrite);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.', 'C:\P\Modi.pas', nil));
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TUnitFlags = set of (ufImpl, ufDLL);'#10 +
    '  TAufzaehlung = record'#10 +
    '    Art: (raEins, raZwei);'#10 +
    '  end;'#10 +
    'var'#10 +
    '  GStufe: (stAus, stAn);'#10 +
    'implementation'#10 +
    'uses Modi;'#10 +
    'function Q(const AFlags: TUnitFlags; const A: TAufzaehlung; D: TDatei): Boolean;'#10 +
    'begin'#10 +
    '  Result := (ufDLL in AFlags) and (A.Art = raZwei) and (GStufe = stAn) and (D.fMode <> mWrite);'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsDirectoryAndVariantIntrinsics;
begin
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'function Q(var V: Variant): Pointer;'#10 +
    'var'#10 +
    '  S: string;'#10 +
    'begin'#10 +
    '  GetDir(0, S);'#10 +
    '  VarArrayRedim(V, 3);'#10 +
    '  VarClear(V);'#10 +
    '  Result := AddressOfReturnAddress;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.SkipsWithAndExceptionVariables;
begin
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure P(O: TObject);'#10 +
    'begin'#10 +
    '  with O do'#10 +
    '    Feld := 1;'#10 +
    '  try'#10 +
    '  except'#10 +
    '    on E: Exception do'#10 +
    '      raise E;'#10 +
    '  end;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsTypeParametersInGenericMethodBodies;
begin
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  IComparer<T> = interface'#10 +
    '    function Compare(const Left, Right: T): Integer;'#10 +
    '  end;'#10 +
    '  TComparer<T> = class(TObject, IComparer<T>)'#10 +
    '  protected'#10 +
    '    class function TryUseRecEqualityOperator: Pointer;'#10 +
    '    class function _Default: Pointer;'#10 +
    '  public'#10 +
    '    function Compare(const Left, Right: T): Integer; virtual; abstract;'#10 +
    '  end;'#10 +
    '  TPaar<TKey, TValue> = class'#10 +
    '    procedure Lauf;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'class function TComparer<T>.TryUseRecEqualityOperator: Pointer;'#10 +
    'var'#10 +
    '  pEQ: Pointer;'#10 +
    'begin'#10 +
    '  pEQ := TypeInfo(T);'#10 +
    '  if pEQ <> nil then'#10 +
    '    Result := Pointer(SizeOf(T))'#10 +
    '  else'#10 +
    '    Result := nil;'#10 +
    'end;'#10 +
    'class function TComparer<T>._Default: Pointer;'#10 +
    'begin'#10 +
    '  if (GetTypeKind(T) = GetTypeKind(Integer)) and (TypeInfo(T) <> nil) then'#10 +
    '    Exit(TryUseRecEqualityOperator);'#10 +
    '  Result := Pointer(SizeOf(T));'#10 +
    'end;'#10 +
    'procedure TPaar<TKey, TValue>.Lauf;'#10 +
    'var'#10 +
    '  mSchluessel: TKey;'#10 +
    'begin'#10 +
    '  mSchluessel := Default(TKey);'#10 +
    '  if SizeOf(TValue) = SizeOf(TKey) then'#10 +
    '    mSchluessel := TKey(nil);'#10 +
    'end;'#10 +
    'end.'));
  // Ein Name, der kein Typparameter ist, bleibt unbekannt.
  Assert.AreEqual('U@9:19;', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBox<T> = class'#10 +
    '    class function Groesse: Integer;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'class function TBox<T>.Groesse: Integer;'#10 +
    'begin'#10 +
    '  Result := SizeOf(U);'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.NeedsSystemUnit;
var
  mEmpty: ISymbolIndex;
begin
  Assert.IsTrue(TUnresolvedNames.Available(FIndex));
  mEmpty := TSymbolIndex.Create;
  Assert.IsFalse(TUnresolvedNames.Available(mEmpty));
  Assert.IsTrue(TUnresolvedNames.IsIntrinsic('writeln'));
  // Aus TSystemIntrinsics (#880), früher als „nicht deklariert“ gemeldet.
  Assert.IsTrue(TUnresolvedNames.IsIntrinsic('Sqr'));
  Assert.IsTrue(TUnresolvedNames.IsIntrinsic('Pi'));
  Assert.IsFalse(TUnresolvedNames.IsIntrinsic('GibtEsNicht'));
end;

procedure TUnresolvedNamesTests.RuleReportsInEditorOnlyWithIndex;
const
  cText =
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure P;'#10 +
    'begin'#10 +
    '  fdsfds.Create;'#10 +
    'end;'#10 +
    'end.';
var
  mRegistry: TRuleRegistry;
  mContext: TRuleContext;
  mTree: TSyntaxTree;
  mFindings: TArray<TRuleFinding>;
begin
  mRegistry := TRuleRegistry.Create;
  mTree := TPascalParser.Parse(cText);
  try
    RegisterUnresolvedRules(mRegistry);
    mContext := Default(TRuleContext);
    mContext.RelativePath := 'Haupt.pas';
    mContext.Text := cText;
    mContext.Tree := mTree;
    // Ohne Index (Linter): keine Aussage.
    mFindings := TRuleEngine.Run(mRegistry.Rules, TServerSettings.Default, mContext);
    Assert.AreEqual(0, Integer(Length(mFindings)));
    mContext.Index := FIndex;
    mFindings := TRuleEngine.Run(mRegistry.Rules, TServerSettings.Default, mContext);
    Assert.AreEqual(1, Integer(Length(mFindings)));
    Assert.AreEqual('unresolved-identifier', mFindings[0].RuleId);
    Assert.AreEqual(5, mFindings[0].Range.StartPos.Line);
    Assert.Contains(mFindings[0].Message, 'fdsfds');
  finally
    mTree.Free;
    mRegistry.Free;
  end;
end;

procedure TUnresolvedNamesTests.KnowsCastsUnitPrefixesAndNestedTypes;
begin
  // Fehlalarme aus der Problemliste zu Atlas selbst (#647).
  FIndex.AddUnit(TIndexExtractor.ExtractText(
    'unit Werk.Hilfe;'#10 +
    'interface'#10 +
    'procedure Hilf;'#10 +
    'implementation'#10 +
    'procedure Hilf;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.', 'C:\P\Werk.Hilfe.pas', nil));
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TAussen = class'#10 +
    '  type'#10 +
    '    TInnen = class'#10 +
    '    private'#10 +
    '      FWert: Integer;'#10 +
    '      procedure Lauf;'#10 +
    '    end;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'uses Werk.Hilfe;'#10 +
    'procedure TAussen.TInnen.Lauf;'#10 +
    'var'#10 +
    '  P: PChar;'#10 +
    'begin'#10 +
    '  FWert := Integer(MaxInt);'#10 +
    '  P := PChar(''x'');'#10 +
    '  AtomicIncrement(FWert);'#10 +
    '  Werk.Hilfe.Hilf;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsMembersOfStrictNestedTypes;
begin
  // Der Kopf TAussen.TInnen.Lauf wurde mit den Sichtbarkeitsregeln des Rumpfs aufgelöst;
  // für TInnen in strict private fragte IsVisible nach der Klasse der Methode, die gerade ermittelt wurde,
  // und die Rekursion lief bis zum Stapelüberlauf. Jetzt gilt der Pfad im Kopf unabhängig von der
  // Sichtbarkeit, und die strict-Mitglieder sind im eigenen Rumpf bekannt.
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TAussen = class'#10 +
    '  strict private'#10 +
    '    type'#10 +
    '      TInnen = class'#10 +
    '      strict private'#10 +
    '        FWert: Integer;'#10 +
    '        procedure Lauf;'#10 +
    '      end;'#10 +
    '  strict protected'#10 +
    '    type'#10 +
    '      TGeschuetzt = class'#10 +
    '      strict protected'#10 +
    '        FZahl: Integer;'#10 +
    '        procedure Zaehle;'#10 +
    '      end;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TAussen.TInnen.Lauf;'#10 +
    'begin'#10 +
    '  FWert := 1;'#10 +
    '  Lauf;'#10 +
    'end;'#10 +
    'procedure TAussen.TGeschuetzt.Zaehle;'#10 +
    'begin'#10 +
    '  FZahl := FZahl + 1;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.SkipsNamesWithUnknownAncestor;
const
  cText =
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFenster = class(TFremd)'#10 +
    '    procedure Male;'#10 +
    '  end;'#10 +
    '  TEigen = class'#10 +
    '    procedure Male;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'procedure TFenster.Male;'#10 +
    'begin'#10 +
    '  Melde(ClientWidth);'#10 +
    'end;'#10 +
    'procedure TEigen.Male;'#10 +
    'begin'#10 +
    '  Melde(ClientWidth);'#10 +
    'end;'#10 +
    'end.';
begin
  // TFremd steht nicht im Index: ClientWidth kann geerbt sein (#647). In TEigen ist es sicher unbekannt.
  Assert.AreEqual('ClientWidth@17:8;', Names(cText));
end;

procedure TUnresolvedNamesTests.UsesKnownNeedsEveryUnit;
var
  mAsked: string;
begin
  // Für unresolved-attribute und xmldoc-mismatch (#979): auch über Namespaces und nachgeladene Units.
  Assert.IsTrue(TUnresolvedNames.UsesKnown(FIndex, ['System', 'Basis'], nil, nil));
  Assert.IsFalse(TUnresolvedNames.UsesKnown(FIndex, ['Basis', 'Fremd'], nil, nil));
  Assert.IsTrue(TUnresolvedNames.UsesKnown(FIndex, ['Fremd'], nil,
    function(const AUnitName: string): Boolean
    begin
      mAsked := AUnitName;
      Result := True;
    end));
  Assert.AreEqual('Fremd', mAsked);
  Assert.IsFalse(TUnresolvedNames.UsesKnown(FIndex, ['Lib'], ['Fremd'], nil));
  mAsked := '';
end;

procedure TUnresolvedNamesTests.AncestorThroughAlias;
begin
  Assert.AreEqual('', Names('unit Haupt;'#10'interface'#10'type'#10'  TBasis = class'#10 +
    '    procedure Zeichnen;'#10'  end;'#10'  TAlias = TBasis;'#10'  TKind = class(TAlias)'#10 +
    '    procedure Lauf;'#10'  end;'#10'implementation'#10'procedure TBasis.Zeichnen;'#10'begin'#10'end;'#10 +
    'procedure TKind.Lauf;'#10'begin'#10'  Zeichnen;'#10'end;'#10'end.'));
end;

procedure TUnresolvedNamesTests.FirstUsesEntryOfProgram;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText('unit Leck;'#10'interface'#10'type'#10'  TLeck = record'#10 +
    '    class procedure Los; static;'#10'  end;'#10'implementation'#10'class procedure TLeck.Los;'#10'begin'#10 +
    'end;'#10'end.', 'C:Peck.pas', nil));
  assert.areequal('', names('program haupt;'#10'uses'#10'  // muss als erste unit stehen.'#10'  leck;'#10 +
    'procedure melden;'#10'begin'#10'  tleck.los;'#10'end;'#10'begin'#10'  {$ifdef debug}'#10'  tleck.los;'#10 +
    '  {$endif}'#10'end.'));
end;

procedure tunresolvednamestests.knowstextfile;
begin
  // Fälle Cm.E2002, Cm.E2071, Cm.E2538: TextFile kommt vom Compiler, nicht aus System.pas.
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure P;'#10 +
    'var'#10 +
    '  mDatei: TextFile;'#10 +
    'begin'#10 +
    '  mDatei := Default(TextFile);'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsFileRoutines;
begin
  // AssignFile, Append, CloseFile & Co. kommen wie TextFile vom Compiler, nicht aus System.pas (#1382).
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure AppendToLog(const AText: string);'#10 +
    'var'#10 +
    '  FileName: string;'#10 +
    '  Log: TextFile;'#10 +
    '  Daten: file;'#10 +
    'begin'#10 +
    '  AssignFile(Log, FileName);'#10 +
    '  {$I-}'#10 +
    '  Append(Log);'#10 +
    '  {$I+}'#10 +
    '  if IOResult <> 0 then'#10 +
    '    Exit;'#10 +
    '  try'#10 +
    '    Writeln(Log, AText);'#10 +
    '    Flush(Log);'#10 +
    '  finally'#10 +
    '    CloseFile(Log);'#10 +
    '  end;'#10 +
    '  Assign(Daten, FileName);'#10 +
    '  Reset(Daten, 1);'#10 +
    '  Seek(Daten, FileSize(Daten) - FilePos(Daten));'#10 +
    '  Truncate(Daten);'#10 +
    '  Close(Daten);'#10 +
    '  Rewrite(Log);'#10 +
    '  if Eof(Log) or Eoln(Log) or SeekEof(Log) or SeekEoln(Log) then'#10 +
    '    Erase(Daten);'#10 +
    '  Rename(Daten, AText);'#10 +
    'end;'#10 +
    'procedure Speicher;'#10 +
    'var'#10 +
    '  P: Pointer;'#10 +
    '  V: OleVariant;'#10 +
    'begin'#10 +
    '  GetMem(P, 16);'#10 +
    '  ReallocMem(P, 32);'#10 +
    '  FreeMem(P);'#10 +
    '  if Sqrt(Int(2.5)) + Frac(1.5) + Sin(0) + Cos(0) + ArcTan(1) + Ln(1) + Exp(0) < 0 then'#10 +
    '    RunError(1);'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsOldObjectSyntax;
begin
  // New(P, Init) und Dispose(P, Done): Konstruktor und Destruktor sind keine eigenen Bezeichner (Cm.E2602).
  Assert.AreEqual('', Coded(ObjectUnit('  New(mObjekt, Init);'#10'  Dispose(mObjekt, Done);'#10 +
    '  mObjekt := New(PAltObjekt, Init);'#10)));
  // Kein object-Typ hinter dem Zeiger (Cm.E2079, Cm.E2080): das melden andere Regeln (E2467, E2019).
  Assert.AreEqual('', Coded(ObjectUnit('  New(mZahl, Init);'#10'  Dispose(mZahl, Done);'#10)));
  // Fail im Konstruktor.
  Assert.AreEqual('', Coded('unit Haupt;'#10'interface'#10'type'#10'  TAltObjekt = object'#10 +
    '    constructor Init;'#10'  end;'#10'implementation'#10'constructor TAltObjekt.Init;'#10'begin'#10'  Fail;'#10 +
    'end;'#10'end.'));
end;

procedure TUnresolvedNamesTests.ReportsMissingConstructorAndDestructor;
begin
  // Fälle Cm.E2601 und Cm.E2602: Delphi 13 meldet E2601 bzw. E2602, nicht E2003.
  Assert.AreEqual('Anlegen=E2601/TAltObjekt;', Coded(ObjectUnit('  New(mObjekt, Anlegen);'#10)));
  Assert.AreEqual('Abbauen=E2602/TAltObjekt;', Coded(ObjectUnit('  New(mObjekt, Init);'#10 +
    '  Dispose(mObjekt, Abbauen);'#10)));
end;

procedure TUnresolvedNamesTests.ReportsFailOutsideConstructor;
var
  mTree: TSyntaxTree;
  mFound: TArray<TUnresolvedName>;
begin
  // Fall Cm.E2078.
  mTree := TPascalParser.Parse('unit Haupt;'#10'interface'#10'implementation'#10'procedure Fall;'#10'begin'#10 +
    '  Fail;'#10'end;'#10'end.');
  try
    mFound := TUnresolvedNames.Find(FResolver, mTree, 'C:\P\Haupt.pas');
    Assert.AreEqual(1, Integer(Length(mFound)));
    Assert.AreEqual('E2078', mFound[0].Code);
    Assert.AreEqual('Fail ist nur im Konstruktor eines object-Typs erlaubt (wie E2078).',
      TUnresolvedNames.Describe(mFound[0]));
    Assert.AreEqual(5, mFound[0].Range.StartPos.Line);
  finally
    mTree.Free;
    mFound := nil;
  end;
end;

const
  cUnitWerkzeug =
    'unit Werkzeug;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TSignalKind = (skInfo, skWarnung);'#10 +
    '  {$SCOPEDENUMS ON}'#10 +
    '  TStufe = (Leicht, Schwer);'#10 +
    '  {$SCOPEDENUMS OFF}'#10 +
    '  TSignalKindHelfer = record helper for TSignalKind'#10 +
    '    function Text: string;'#10 +
    '  end;'#10 +
    '  TEditorFont = class'#10 +
    '  public'#10 +
    '    Size: Integer;'#10 +
    '    const cStandard = 10;'#10 +
    '    type TArt = (faNormal, faFett);'#10 +
    '    function Font: TObject;'#10 +
    '    property Groesse: Integer read Size;'#10 +
    '  end;'#10 +
    '  TEditorFontHelfer = class helper for TEditorFont'#10 +
    '    function Breite: Integer;'#10 +
    '  end;'#10 +
    '  TBreitFont = class(TEditorFont)'#10 +
    '    Breit: Boolean;'#10 +
    '  end;'#10 +
    '  IOTAModuleBase = interface(IInterface)'#10 +
    '    function GetModuleFileName: string;'#10 +
    '  end;'#10 +
    '  IOTAProcessModule = interface(IOTAModuleBase)'#10 +
    '    function GetModuleName: string;'#10 +
    '  end;'#10 +
    '  TPunkt = record'#10 +
    '    X: Integer;'#10 +
    '    case Integer of'#10 +
    '      0: (Y: Integer);'#10 +
    '      1: (Z: Double);'#10 +
    '  end;'#10 +
    '  PPunkt = ^TPunkt;'#10 +
    '  TEditorFontClass = class of TEditorFont;'#10 +
    '  TListe<T> = class'#10 +
    '    procedure Add(const AItem: T);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';

/// <summary>Unit Haupt mit uses Werkzeug; AVars als lokale Variablen, ABody im Rumpf der Methode TBesitzer.Lauf.
/// </summary>
function MemberUnit(const AVars, ABody: string): string;
begin
  Result := 'unit Haupt;'#10'interface'#10'uses'#10'  Werkzeug;'#10'type'#10'  TBesitzer = class'#10 +
    '  private'#10'    FFont: TEditorFont;'#10'  public'#10'    procedure Lauf;'#10'  end;'#10 +
    'implementation'#10'procedure TBesitzer.Lauf;'#10'var'#10'  mZahl: Integer;'#10 + AVars + 'begin'#10 + ABody +
    'end;'#10'end.';
end;

procedure TUnresolvedNamesTests.ReportsMissingMembers;
var
  mTree: TSyntaxTree;
  mFound: TArray<TUnresolvedName>;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitWerkzeug, 'C:\P\Werkzeug.pas', nil));
  // Atlas.UI.Debug.InlineValuePainter: FFont ist TAtlasEditorFont, nicht TFont.
  Assert.AreEqual('Handle=E2003/TEditorFont;', Coded(MemberUnit('', '  mZahl := FFont.Handle;'#10)));
  // Atlas.UI.Debug.LogpointDialog: TAtlasSignalKind.None gibt es nicht.
  Assert.AreEqual('None=E2003/TSignalKind;', Coded(MemberUnit('  mArt: TSignalKind;'#10,
    '  mArt := TSignalKind.None;'#10)));
  Assert.AreEqual('Mittel=E2003/TStufe;', Coded(MemberUnit('  mStufe: TStufe;'#10,
    '  mStufe := TStufe.Mittel;'#10)));
  // Atlas.IDE.Debug.EventLog: IOTAProcessModule hat kein FileName (nur GetModuleFileName des Vorfahren).
  Assert.AreEqual('FileName=E2003/IOTAProcessModule;', Coded(MemberUnit('  mModul: IOTAProcessModule;'#10 +
    '  mText: string;'#10, '  mText := mModul.GetModuleFileName + mModul.FileName;'#10)));
  // Geerbter Typ, Kette über ein Mitglied: nur das erste fehlende Glied, nicht die Folgen.
  Assert.AreEqual('Hoehe=E2003/TBreitFont;', Coded(MemberUnit('  mBreit: TBreitFont;'#10,
    '  mZahl := mBreit.Hoehe.Wert;'#10)));
  mTree := TPascalParser.Parse(MemberUnit('', '  mZahl := FFont.Handle;'#10));
  try
    mFound := TUnresolvedNames.Find(FResolver, mTree, 'C:\P\Haupt.pas');
    Assert.AreEqual(1, Integer(Length(mFound)));
    Assert.AreEqual('"Handle" ist kein Mitglied von TEditorFont (wie E2003).', TUnresolvedNames.Describe(mFound[0]));
    Assert.AreEqual(16, mFound[0].Range.StartPos.Line);
    Assert.AreEqual(17, mFound[0].Range.StartPos.Character);
    Assert.AreEqual(23, mFound[0].Range.EndPos.Character);
  finally
    mTree.Free;
    mFound := nil;
  end;
end;

procedure TUnresolvedNamesTests.KnowsLocalEnumValues;
begin
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure P;'#10 +
    'type'#10 +
    '  TArt = (taEins, taZwei);'#10 +
    'var'#10 +
    '  A: TArt;'#10 +
    '  procedure Innen;'#10 +
    '  begin'#10 +
    '    A := taEins;'#10 +
    '  end;'#10 +
    'begin'#10 +
    '  A := taZwei;'#10 +
    '  Innen;'#10 +
    'end;'#10 +
    'end.'));
  // Außerhalb der Routine gilt der lokale Typ nicht.
  Assert.AreEqual('taZwei@12:8;', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses'#10 +
    '  Basis;'#10 +
    'implementation'#10 +
    'procedure P;'#10 +
    'type'#10 +
    '  TArt = (taEins, taZwei);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Q;'#10 +
    'begin'#10 +
    '  Melde(taZwei);'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsEscapedNames;
begin
  Assert.AreEqual('', Coded(
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TParam = class'#10 +
    '    &Type: Integer;'#10 +
    '    procedure &Message;'#10 +
    '  end;'#10 +
    'procedure &if(A: Integer);'#10 +
    'implementation'#10 +
    'procedure TParam.&Message;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure &if(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure P;'#10 +
    'var'#10 +
    '  mParam: TParam;'#10 +
    'begin'#10 +
    '  mParam := nil;'#10 +
    '  mParam.&Type := 1;'#10 +
    '  &if(mParam.&Type);'#10 +
    '  mParam.&Message;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.KnowsMembersAndUncertainReceivers;
begin
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitWerkzeug, 'C:\P\Werkzeug.pas', nil));
  // Eigene, geerbte, über Helfer sichtbare Mitglieder; Konstante, verschachtelter Typ, Property.
  Assert.AreEqual('', Coded(MemberUnit('  mBreit: TBreitFont;'#10'  mArt: TEditorFont.TArt;'#10,
    '  mZahl := FFont.Size + FFont.Groesse + FFont.Breite + TEditorFont.cStandard + mBreit.Size;'#10 +
    '  mArt := TEditorFont.TArt.faFett;'#10'  FFont.Font;'#10'  Self.FFont.Size := 1;'#10)));
  // Aufzählungswerte mit Typ davor, Helfer einer Aufzählung.
  Assert.AreEqual('', Coded(MemberUnit('  mArt: TSignalKind;'#10'  mStufe: TStufe;'#10'  mText: string;'#10,
    '  mArt := TSignalKind.skInfo;'#10'  mStufe := TStufe.Schwer;'#10'  mText := mArt.Text;'#10)));
  // Interface: Mitglieder des Vorfahren.
  Assert.AreEqual('', Coded(MemberUnit('  mModul: IOTAProcessModule;'#10'  mText: string;'#10,
    '  mText := mModul.GetModuleFileName + mModul.GetModuleName;'#10)));
  // Varianten-Record, Zeiger auf Record, Klassenreferenz, generischer Typ.
  Assert.AreEqual('', Coded(MemberUnit('  mPunkt: TPunkt;'#10'  mZeiger: PPunkt;'#10 +
    '  mKlasse: TEditorFontClass;'#10'  mListe: TListe<Integer>;'#10,
    '  mPunkt.Z := mPunkt.Y + mPunkt.X;'#10'  mZahl := mZeiger.Unbekannt;'#10 +
    '  mZahl := mKlasse.Unbekannt;'#10'  mKlasse.Create;'#10'  mListe.Add(1);'#10'  mListe.Unbekannt;'#10)));
  // Unbekannter Vorfahr, unbekannter Typ des Empfängers, Unit davor, with.
  FIndex.AddUnit(TIndexExtractor.ExtractText('unit Fremd;'#10'interface'#10'uses'#10'  Weg;'#10'type'#10 +
    '  TFremd = class(TUnbekannt)'#10'  end;'#10'implementation'#10'end.', 'C:\P\Fremd.pas', nil));
  Assert.AreEqual('', Coded('unit Haupt;'#10'interface'#10'implementation'#10'uses'#10'  Fremd, Werkzeug;'#10 +
    'procedure Lauf(AFremd: TFremd; AFont: TEditorFont);'#10'var'#10'  mZahl: Integer;'#10'begin'#10 +
    '  mZahl := AFremd.Irgendwas;'#10'  Werkzeug.TEditorFont.cStandard;'#10'  with AFont do'#10 +
    '    mZahl := Size;'#10'end;'#10'end.'));
end;

procedure TUnresolvedNamesTests.ChecksAnonymousMethodBodies;
const
  cKopf = 'unit Haupt;'#10'interface'#10'type'#10'  TPruefen = reference to function(AWert: Integer): Integer;'#10 +
    '  TKunde = class'#10'  private'#10'    FZahl: Integer;'#10'  public'#10'    procedure Lauf;'#10'  end;'#10 +
    'implementation'#10'uses'#10'  Basis;'#10'procedure Nimm(const AFunk: TPruefen);'#10'begin'#10'end;'#10;
begin
  Assert.AreEqual('ResultsOfProject@27:16;', Names(cKopf + 'procedure TKunde.Lauf;'#10'var'#10'  mAussen: Integer;'#10 +
    'begin'#10'  Nimm('#10'    function(AWert: Integer): Integer'#10'    var'#10'      mInnen: Integer;'#10 +
    '    begin'#10'      mInnen := AWert + mAussen + FZahl;'#10'      Melde(mInnen);'#10 +
    '      Result := ResultsOfProject;'#10'    end);'#10'end;'#10'end.'));
end;

procedure TUnresolvedNamesTests.ParameterUsesNestedTypeOfMethodClass;
begin
  // Wie Atlas.IDE.Editor.Gutter.Hosting.Column: TAtlasIdeGutterColumn.TPanel neben Vcl.ExtCtrls.TPanel.
  FIndex.AddUnit(TIndexExtractor.ExtractText(
    'unit Fremd;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TPanel = record'#10 +
    '    Caption: string;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.', 'C:\Lib\Fremd.pas', nil));
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Fremd;'#10 +
    'type'#10 +
    '  TSpalte = class'#10 +
    '  public type'#10 +
    '    TPanel = record'#10 +
    '      Title: string;'#10 +
    '    end;'#10 +
    '  public'#10 +
    '    procedure Fill(var APanel: TPanel);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TSpalte.Fill(var APanel: TPanel);'#10 +
    'var'#10 +
    '  mPanel: TPanel;'#10 +
    'begin'#10 +
    '  APanel.Title := ''Titel'';'#10 +
    '  mPanel.Title := APanel.Title;'#10 +
    'end;'#10 +
    'end.'));
end;

procedure TUnresolvedNamesTests.FieldTypeUsesUsesOfItsSection;
begin
  // Wie Atlas.IDE.Editor.Overview.Hosting.MinimapLayers: FBitmap: TBitmap im interface-Teil mit Vcl.Graphics, Winapi.Windows (TBitmap =
  // tagBITMAP) nur im implementation-uses.
  FIndex.AddUnit(TIndexExtractor.ExtractText(
    'unit Grafik;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBild = record'#10 +
    '    Width: Integer;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.', 'C:\Lib\Grafik.pas', nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(
    'unit Fenster;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBild = record'#10 +
    '    bmType: Integer;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.', 'C:\Lib\Fenster.pas', nil));
  Assert.AreEqual('', Names(
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses Grafik;'#10 +
    'type'#10 +
    '  TAnsicht = class'#10 +
    '  private'#10 +
    '    FBild: TBild;'#10 +
    '  public'#10 +
    '    procedure Zeige;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'uses Fenster;'#10 +
    'procedure TAnsicht.Zeige;'#10 +
    'begin'#10 +
    '  FBild.Width := 1;'#10 +
    'end;'#10 +
    'end.'));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnresolvedNamesTests);

end.
