unit Rules.Internals.Builtin.RtlTypePatterns.Tests;

// Tests für die typbasierten Regeln zu RTL-Mustern aus #153, Stufe 2, und
// für die deklarierten Typen, auf denen sie aufbauen; zuletzt
// managed-type-raw-memory (#921) mit Records, Aliassen, Zeigern, Index und
// Korrekturen, threadvar-managed (#922), pchar-of-temporary (#923) und
// stringlist-unsorted (#925), writeln-in-gui-app (#926), unchecked-conversion (#932) und
// dictionary-get-without-check (#933), delimited-text-without-strict (#952), unchecked-enum-cast (#954),
// createprocess-readonly-commandline (#955), global-formatsettings-modified (#1089).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRtlTypePatternRulesTests = class
  public
    [Test]
    procedure DeclaredTypesByScope;
    [Test]
    procedure DeclaredTypesThroughFields;
    [Test]
    procedure Int32MulOverflow;
    [Test]
    procedure SizeOfPointer;
    [Test]
    procedure SizeOfRecordWithPointerName;
    [Test]
    procedure CharToPChar;
    [Test]
    procedure FloatEquality;
    [Test]
    procedure FloatEqualityInComparers;
    [Test]
    procedure ConstructorOnInstance;
    /// <summary>Klassenreferenz ohne "Class" im Namen (TFehlerArt = class of EFehler): E.Create legt an.</summary>
    [Test]
    procedure ConstructorOnClassOfWithoutClassSuffix;
    [Test]
    procedure ConstructorOnRecordVariable;
    [Test]
    procedure FormatWithoutSettings;
    [Test]
    procedure FormatWithoutSettingsOwnRoutineInOtherUnit;
    [Test]
    procedure FormatWithoutSettingsOwnRoutineInSameUnit;
    /// <summary>Eigene Unit mit StrToDate, FloatToStr …, die nicht im Index steht (Prüfung im Editor während des
    /// Indexaufbaus, Unit außerhalb der Suchpfade): Steht sie in uses nach System.SysUtils, kann sie die RTL
    /// verdecken, die Regel schweigt.</summary>
    [Test]
    procedure FormatWithoutSettingsUnknownWrapperUnit;
    [Test]
    procedure LocaleSpecifiers;
    [Test]
    procedure ManagedRawMemoryIssueExample;
    [Test]
    procedure ManagedRawMemoryKinds;
    [Test]
    procedure ManagedRawMemoryMoveAndPointers;
    [Test]
    procedure ManagedRawMemorySilentCases;
    [Test]
    procedure ManagedRawMemoryOpenArrayParameter;
    [Test]
    procedure ManagedRawMemoryOffAndExclude;
    [Test]
    procedure PsApiModuleInfoNotReported;
    [Test]
    procedure OwnRecordWithDynArrayStillReported;
    [Test]
    procedure RecordFromUsedUnitStillReported;
    [Test]
    procedure IndirectUnitNotVisible;
    [Test]
    procedure ThreadvarManaged;
    [Test]
    procedure PCharOfTemporaryIssueExample;
    [Test]
    procedure PCharOfTemporaryVariants;
    [Test]
    procedure PCharOfTemporarySilentCases;
    /// <summary>Zeigerarithmetik über Umwandlungen in Zahlen- und Zeigertypen und Funktionen mit Zeigerergebnis
    /// ergibt keinen String (CnPack: PAnsiChar(TCnNativeUInt(P) + SizeOf(T)), PAnsiChar(LocalAlloc(…))).</summary>
    [Test]
    procedure PCharOfPointerArithmeticIsSilent;
    /// <summary>Ergebnistyp über Aliase bzw. Methoden eines Objekts: HLOCAL von LocalAlloc (CnRS232), Pointer von
    /// Image.RvaToVa (JclPeImage) sind keine Strings; ein Alias auf string bleibt temporär.</summary>
    [Test]
    procedure PCharOfAliasedResultType;
    [Test]
    procedure StringListUnsortedIssueExample;
    [Test]
    procedure StringListUnsortedVariants;
    [Test]
    procedure StringListUnsortedSilentCases;
    [Test]
    procedure WritelnInGuiAppIssueExample;
    [Test]
    procedure WritelnInGuiAppVariants;
    [Test]
    procedure WritelnInGuiAppSilentCases;
    [Test]
    procedure WritelnInGuiAppOptions;
    [Test]
    procedure WritelnInGuiAppConsoleGuards;
    /// <summary>inherited Move(…) ruft die geerbte Methode, nicht System.Move.</summary>
    [Test]
    procedure InheritedMoveIsNoRawMemory;
    /// <summary>Ein Bild aus einer Konstanten wird wie das Literal selbst beurteilt.</summary>
    [Test]
    procedure FormatPictureFromConstant;
  end;

  /// <summary>Regeln zu Umwandlungen, Dictionary, DelimitedText, CreateProcess und globalen FormatSettings.</summary>
  [TestFixture]
  TRtlConversionRulesTests = class
  public
    [Test]
    procedure UncheckedConversionIssueExample;
    [Test]
    procedure UncheckedConversionVariants;
    [Test]
    procedure UncheckedConversionSilentCases;
    [Test]
    procedure UncheckedConversionOptions;
    [Test]
    procedure DictionaryGetIssueExample;
    [Test]
    procedure DictionaryGetVariants;
    [Test]
    procedure DictionaryGetSilentCases;
    [Test]
    procedure DictionaryGetAliasInLargeUnit;
    [Test]
    procedure DelimitedTextIssueExample;
    [Test]
    procedure DelimitedTextVariants;
    [Test]
    procedure DelimitedTextSilentCases;
    [Test]
    procedure DelimitedTextStrictFarAway;
    [Test]
    procedure DelimitedTextStrictWithAndCast;
    [Test]
    procedure DelimitedTextUnknownOrigin;
    [Test]
    procedure DelimitedTextOffAndExclude;
    [Test]
    procedure UncheckedEnumCastIssueExample;
    [Test]
    procedure UncheckedEnumCastVariants;
    [Test]
    procedure UncheckedEnumCastSilentCases;
    [Test]
    procedure UncheckedEnumCastOffAndExclude;
    [Test]
    procedure CreateProcessIssueExample;
    [Test]
    procedure CreateProcessVariants;
    [Test]
    procedure CreateProcessSilentCases;
    [Test]
    procedure CreateProcessOffAndExclude;
    [Test]
    procedure GlobalFormatSettingsIssueExample;
    [Test]
    procedure GlobalFormatSettingsVariants;
    [Test]
    procedure GlobalFormatSettingsSilentCases;
    [Test]
    procedure GlobalFormatSettingsOptions;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.DeclaredTypes,
  Rules.Internals.Builtin.RtlTypePatterns,
  Rules.Internals.Builtin.RtlTypePatterns.Memory,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.ThreadvarManaged,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.PCharOfTemporary,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.ManagedTypeRawMemory,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.CreateProcessReadonlyCommandLine,
  Rules.Internals.Builtin.RtlTypePatterns.Collections,
  Rules.Internals.Builtin.RtlTypePatterns.Collections.StringListUnsorted,
  Rules.Internals.Builtin.RtlTypePatterns.Collections.DictionaryGetWithoutCheck,
  Rules.Internals.Builtin.RtlTypePatterns.Collections.DelimitedTextWithoutStrict,
  Rules.Internals.Builtin.RtlTypePatterns.Conversions,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Builtin.RtlTypePatterns.Collections.Shared,
  Atlas.Common.Severity.Contract;

function InRoutine(const AVars, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'var'#10 + AVars + #10'begin'#10 +
    ABody + #10'end;'#10'end.';
end;

{ TRtlTypePatternRulesTests }

procedure TRtlTypePatternRulesTests.DeclaredTypesByScope;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TFoo = class'#10'  private'#10'    FCount: Int64;'#10 +
    '    procedure Run(A: Integer; const S: string);'#10'  end;'#10'var'#10'  Global: Double;'#10 +
    'implementation'#10'procedure TFoo.Run(A: Integer; const S: string);'#10'var'#10'  L: TArray<Byte>;'#10 +
    'begin'#10'  var C: Char := ''x'';'#10'  FCount := A;'#10'end;'#10'end.';
var
  mTree: TSyntaxTree;
  mTypes: TDeclaredTypes;
  mAt: TTextPosition;
begin
  mTree := TPascalParser.Parse(cSource);
  mTypes := TDeclaredTypes.Create(mTree, cSource);
  try
    mAt := TTextPosition.Create(16, 4);
    Assert.AreEqual('Integer', mTypes.DeclaredType('A', mAt));
    Assert.AreEqual('string', mTypes.DeclaredType('s', mAt));
    Assert.AreEqual('TArray<Byte>', mTypes.DeclaredType('L', mAt));
    Assert.AreEqual('Char', mTypes.DeclaredType('C', mAt));
    Assert.AreEqual('Int64', mTypes.DeclaredType('FCount', mAt));
    Assert.AreEqual('Double', mTypes.DeclaredType('Global', mAt));
    Assert.AreEqual('', mTypes.DeclaredType('Unbekannt', mAt));
    // Vor der Inline-Deklaration ist C nicht bekannt.
    Assert.AreEqual('', mTypes.DeclaredType('C', TTextPosition.Create(14, 0)));
  finally
    mTypes.Free;
    mTree.Free;
  end;
end;

procedure TRtlTypePatternRulesTests.DeclaredTypesThroughFields;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TTeile = record'#10'    Menu: TPopupMenu;'#10'  end;'#10 +
    '  TFoo = class'#10'    FTeile: TTeile;'#10'    procedure Run;'#10'  end;'#10'implementation'#10 +
    'procedure TFoo.Run;'#10'begin'#10'  FTeile.Menu.Items.Clear;'#10'end;'#10'end.';
var
  mTree: TSyntaxTree;
  mTypes: TDeclaredTypes;
  mAt: TTextPosition;
  mMember: string;
begin
  mTree := TPascalParser.Parse(cSource);
  mTypes := TDeclaredTypes.Create(mTree, cSource);
  try
    mAt := TTextPosition.Create(13, 4);
    Assert.IsTrue(mTypes.FieldType('TTeile', 'menu', mMember));
    Assert.AreEqual('TPopupMenu', mMember);
    Assert.IsFalse(mTypes.FieldType('TTeile', 'Fehlt', mMember));
    Assert.AreEqual('TPopupMenu', mTypes.ChainType('FTeile.Menu', mAt));
    Assert.AreEqual('TPopupMenu', mTypes.ChainType('Self.FTeile.Menu', mAt));
    Assert.AreEqual('TTeile', mTypes.ChainType('FTeile', mAt));
    Assert.AreEqual('', mTypes.ChainType('FTeile.Menu.Items', mAt), 'TPopupMenu ist nicht in der Datei deklariert');
  finally
    mTypes.Free;
    mTree.Free;
  end;
end;

procedure TRtlTypePatternRulesTests.Int32MulOverflow;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TInt32MulOverflowRule.Create, InRoutine('  Total: Int64;'#10 +
    '  Width, Height: Integer;', '  Total := Width * Height;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Int64(Width)', mFindings[0].Fixes[0].Edits[0].NewText);
  TRuleAssert.Reports(TInt32MulOverflowRule.Create, InRoutine('  Total: Int64;'#10'  N: Cardinal;',
    '  Total := N * 1000;'));
  TRuleAssert.Silent(TInt32MulOverflowRule.Create, InRoutine('  Total: Int64;'#10'  Width: Int64;'#10 +
    '  Height: Integer;'#10'  Area: Integer;', '  Total := Width * Height;'#10'  Area := Height * Height;'#10 +
    '  Total := Int64(Height) * Height;'));
end;

procedure TRtlTypePatternRulesTests.SizeOfPointer;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TSizeOfPointerRule.Create, InRoutine('  Buffer: TBytes;'#10'  P: PByte;',
    '  FillChar(Buffer[0], SizeOf(Buffer), 0);'#10'  Move(P^, Buffer[0], SizeOf(P));'));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  TRuleAssert.Silent(TSizeOfPointerRule.Create, InRoutine('  R: TPoint;'#10'  A: array[0..9] of Byte;',
    '  FillChar(R, SizeOf(R), 0);'#10'  FillChar(A, SizeOf(A), 0);'#10'  FillChar(R, SizeOf(TPoint), 0);'));
end;

procedure TRtlTypePatternRulesTests.SizeOfRecordWithPointerName;
const
  cUnit = 'unit U;'#10'interface'#10'type'#10'  PROCESS_INFO = record'#10'    Id: Cardinal;'#10'  end;'#10 +
    '  PPROCESS_INFO = ^PROCESS_INFO;'#10'implementation'#10'procedure Leeren;'#10'var'#10 +
    '  Info: PROCESS_INFO;'#10'  Zeiger: PPROCESS_INFO;'#10'begin'#10'  FillChar(Info, SizeOf(Info), 0);'#10 +
    '  FillChar(Zeiger^, SizeOf(Zeiger), 0);'#10'end;'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Ein hier als record deklarierter Typ zählt trotz P-Präfix nicht als Zeiger; der echte Zeigertyp schon.
  mFindings := TRuleAssert.Findings(TSizeOfPointerRule.Create, cUnit);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(14, mFindings[0].Range.StartPos.Line);
end;

procedure TRtlTypePatternRulesTests.CharToPChar;
begin
  TRuleAssert.Reports(TCharToPCharRule.Create, InRoutine('  C: Char;', '  ShowMessage(PChar(C));'));
  TRuleAssert.Silent(TCharToPCharRule.Create, InRoutine('  S: string;'#10'  C: Char;',
    '  ShowMessage(PChar(S));'#10'  ShowMessage(PChar(string(C)));'));
end;

procedure TRtlTypePatternRulesTests.FloatEquality;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFloatEqualityRule.Create, InRoutine('  A, B: Double;',
    '  if A = B then Save;'#10'  if A <> 1.5 then Save;'));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('SameValue(A, B)', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual('not SameValue(A, 1.5)', mFindings[1].Fixes[0].Edits[0].NewText);
  TRuleAssert.Silent(TFloatEqualityRule.Create, InRoutine('  A: Double;'#10'  N, M: Integer;',
    '  if A = 0 then Save;'#10'  if N = M then Save;'#10'  if A <> 0.0 then Save;'));
  // Zeitstempel werden absichtlich exakt verglichen (#647).
  TRuleAssert.Silent(TFloatEqualityRule.Create, InRoutine('  T, U: TDateTime;',
    '  if T <> U then Save;'));
  // Größter Wert aus Max: genau einer der Operanden (#1109).
  TRuleAssert.Silent(TFloatEqualityRule.Create, InRoutine('  R, G, B, M: Double;',
    '  M := Max(R, Max(G, B));'#10'  if M = R then Save'#10'  else if G = M then Save;'));
  TRuleAssert.Reports(TFloatEqualityRule.Create, InRoutine('  R, G, B, M: Double;',
    '  M := Max(G, B);'#10'  if M = R then Save;'));
end;

procedure TRtlTypePatternRulesTests.FloatEqualityInComparers;
const
  // Wie System.Generics.Defaults: Equals muss zu GetHashCode passen, also exakt.
  cComparers = 'unit U;'#10'interface'#10'type'#10'  TPunkt = record'#10'    X: Double;'#10 +
    '    class operator Equal(const A, B: TPunkt): Boolean;'#10'  end;'#10'implementation'#10 +
    'function Equals_Double(Inst: Pointer; const Left, Right: Double): Boolean;'#10'begin'#10 +
    '  Result := Left = Right;'#10'end;'#10 +
    'class operator TPunkt.Equal(const A, B: TPunkt): Boolean;'#10'var'#10'  L, R: Double;'#10'begin'#10 +
    '  L := A.X;'#10'  R := B.X;'#10'  Result := L = R;'#10'end;'#10'end.';
  cOther = 'unit U;'#10'interface'#10'implementation'#10 +
    'function Pruefe(const Left, Right: Double): Boolean;'#10'begin'#10'  Result := Left = Right;'#10'end;'#10 +
    'end.';
begin
  TRuleAssert.Silent(TFloatEqualityRule.Create, cComparers);
  TRuleAssert.Reports(TFloatEqualityRule.Create, cOther);
end;

procedure TRtlTypePatternRulesTests.ConstructorOnInstance;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TConstructorOnInstanceRule.Create, InRoutine('  List: TStringList;',
    '  List.Create;'#10'  try'#10'  finally'#10'    List.Free;'#10'  end;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('TStringList', mFindings[0].Fixes[0].Edits[0].NewText);
  TRuleAssert.Silent(TConstructorOnInstanceRule.Create, InRoutine('  List: TStringList;'#10 +
    '  Kind: TComponentClass;'#10'  C: TComponent;', '  List := TStringList.Create;'#10 +
    '  C := Kind.Create(nil);'#10'  inherited Create;'));
end;

procedure TRtlTypePatternRulesTests.ConstructorOnRecordVariable;
var
  mIndex: ISymbolIndex;
begin
  // Konstruktor eines Records oder object-Typs auf der Variablen initialisiert sie an Ort und Stelle: in der Datei,
  // über einen Alias und über einen Alias auf einen Record einer anderen Unit (Header-Übersetzungen).
  TRuleAssert.Silent(TConstructorOnInstanceRule.Create, 'unit U;'#10'interface'#10'type'#10'  TDesc = record'#10 +
    '    N: Integer;'#10'    constructor Create(A: Integer);'#10'  end;'#10'  TAlias = TDesc;'#10 +
    '  TAlt = object'#10'    N: Integer;'#10'    constructor Create;'#10'  end;'#10'implementation'#10 +
    'constructor TDesc.Create(A: Integer);'#10'begin'#10'  N := A;'#10'end;'#10 +
    'constructor TAlt.Create;'#10'begin'#10'  N := 0;'#10'end;'#10'procedure P;'#10'var'#10'  D: TDesc;'#10 +
    '  E: TAlias;'#10'  O: TAlt;'#10'begin'#10'  D.Create(1);'#10'  E.Create(2);'#10'  O.Create;'#10'end;'#10'end.');
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Fremd;'#10'interface'#10'type'#10'  TFremdDesc = record'#10 +
    '    N: Integer;'#10'    constructor Create(A: Integer);'#10'  end;'#10'implementation'#10 +
    'constructor TFremdDesc.Create(A: Integer);'#10'begin'#10'end;'#10'end.', 'C:\P\Fremd.pas', nil));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TConstructorOnInstanceRule.Create,
    'unit U;'#10'interface'#10'uses'#10'  Fremd;'#10'type'#10'  TDesc = TFremdDesc;'#10'implementation'#10 +
    'procedure P;'#10'var'#10'  D: TDesc;'#10'begin'#10'  D.Create(1);'#10'end;'#10'end.', mIndex, '', 'U.pas'))));
  // Eine Klasse der Datei bleibt ein Befund.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TConstructorOnInstanceRule.Create, 'unit U;'#10 +
    'interface'#10'type'#10'  TListe = class'#10'  end;'#10'implementation'#10'procedure P;'#10'var'#10 +
    '  L: TListe;'#10'begin'#10'  L.Create;'#10'end;'#10'end.'))));
end;

procedure TRtlTypePatternRulesTests.ConstructorOnClassOfWithoutClassSuffix;
const
  cSource = 'unit U;'#10'interface'#10'uses SysUtils;'#10'type'#10'  EFehler = class(Exception);'#10 +
    '  TFehlerArt = class of EFehler;'#10'  TFehler = EFehler;'#10'implementation'#10 +
    'procedure Pruefe(Ok: Boolean; E: TFehlerArt; F: TFehler);'#10'begin'#10'  if not Ok then'#10 +
    '    raise E.Create(''kaputt'');'#10'  F.Create(''neu'');'#10'end;'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Gegentest im selben Fall: F ist eine Instanz (Alias auf die Klasse), F.Create bleibt ein Treffer.
  mFindings := TRuleAssert.Findings(TConstructorOnInstanceRule.Create, cSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('TFehler', mFindings[0].Fixes[0].Edits[0].NewText);
end;

procedure TRtlTypePatternRulesTests.FormatWithoutSettings;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFormatWithoutSettingsRule.Create, InRoutine('  X: Double;',
    '  S := Format(''%.2f'', [X]);'#10'  S := FloatToStr(X);'#10'  D := StrToDate(S);'));
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual(', FormatSettings', mFindings[0].Fixes[0].Edits[0].NewText);
  TRuleAssert.Silent(TFormatWithoutSettingsRule.Create, InRoutine('  N: Integer;',
    '  S := Format(''%d'', [N]);'#10'  S := Format(''%.2f'', [X], FS);'#10'  S := FloatToStr(X, FS);'#10 +
    '  S := Writer.Format(''%f'', [X]);'));
  // Festes Bild ohne Trennzeichen bzw. ausdrücklich im Format des Gebietsschemas (#1109).
  TRuleAssert.Silent(TFormatWithoutSettingsRule.Create, InRoutine('  X: Double;',
    '  S := FormatDateTime(''yyyy"-"mm"-"dd'', Now);'#10'  S := FormatDateTime(''ddddd t'', Now);'#10 +
    '  S := FormatFloat(''000'', X);'));
  Assert.AreEqual(2, Integer(Length(TRuleAssert.Findings(TFormatWithoutSettingsRule.Create, InRoutine('  X: Double;',
    '  S := FormatDateTime(''hh:nn'', Now);'#10'  S := FormatFloat(''0.0'', X);')))));
end;

/// <summary>Unit Fall mit AUses, die in einer Routine Format('%.2f', [X]) aufruft.</summary>
function FormatCaller(const AUses, ACall: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'implementation'#10'uses'#10'  ' + AUses + ';'#10 +
    'procedure Zeigen(X: Double);'#10'var'#10'  S: string;'#10'begin'#10'  S := ' + ACall + ';'#10'end;'#10'end.';
end;

/// <summary>Index mit der Unit Werkzeuge (eigenes Format und FloatToStr mit TFormatSettings im Rumpf) und, mit
/// AWithSysUtils, einem Ausschnitt von System.SysUtils.</summary>
function ToolsIndex(AWithSysUtils: Boolean): ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText('unit Werkzeuge;'#10'interface'#10'uses'#10'  System.SysUtils;'#10 +
    'function Format(const AFormat: string; const AArgs: array of const): string;'#10 +
    'function FloatToStr(AValue: Extended): string;'#10'implementation'#10'end.', 'C:\Projekt\Werkzeuge.pas', nil));
  if AWithSysUtils then
  begin
    Result.AddUnit(TIndexExtractor.ExtractText('unit System.SysUtils;'#10'interface'#10 +
      'function Format(const AFormat: string; const AArgs: array of const): string;'#10 +
      'function FloatToStr(AValue: Extended): string;'#10'implementation'#10'end.',
      'C:\BDS\source\rtl\sys\System.SysUtils.pas', nil));
  end;
end;

procedure TRtlTypePatternRulesTests.FormatWithoutSettingsOwnRoutineInOtherUnit;
var
  mIndex: ISymbolIndex;
begin
  // Fall aus der Praxis: eigene Routine Format in einer anderen Unit, die TFormatSettings selbst übergibt. Sie
  // steht in uses nach System.SysUtils und verdeckt damit die RTL.
  mIndex := ToolsIndex(True);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TFormatWithoutSettingsRule.Create,
    FormatCaller('System.SysUtils, Werkzeuge', 'Format(''%.2f'', [X])'), mIndex, '', 'Fall.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TFormatWithoutSettingsRule.Create,
    FormatCaller('System.SysUtils, Werkzeuge', 'FloatToStr(X)'), mIndex, '', 'Fall.pas'))));
  // Steht System.SysUtils danach, ruft der Compiler die RTL: mit und ohne System.SysUtils im Index.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFormatWithoutSettingsRule.Create,
    FormatCaller('Werkzeuge, System.SysUtils', 'Format(''%.2f'', [X])'), mIndex, '', 'Fall.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFormatWithoutSettingsRule.Create,
    FormatCaller('Werkzeuge, SysUtils', 'Format(''%.2f'', [X])'), ToolsIndex(False), '', 'Fall.pas'))));
  // Ausdrücklich die RTL.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFormatWithoutSettingsRule.Create,
    FormatCaller('System.SysUtils, Werkzeuge', 'System.SysUtils.Format(''%.2f'', [X])'), mIndex, '', 'Fall.pas'))));
  // Ohne Werkzeuge bleibt es die RTL.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFormatWithoutSettingsRule.Create,
    FormatCaller('System.SysUtils', 'Format(''%.2f'', [X])'), mIndex, '', 'Fall.pas'))));
end;

procedure TRtlTypePatternRulesTests.FormatWithoutSettingsOwnRoutineInSameUnit;
begin
  // Routine der eigenen Unit und Methode der eigenen Klasse verdecken die RTL auch ohne Index.
  TRuleAssert.Silent(TFormatWithoutSettingsRule.Create, 'unit U;'#10'interface'#10'uses'#10'  System.SysUtils;'#10 +
    'function Format(const AFormat: string; const AArgs: array of const): string;'#10'implementation'#10 +
    'function Format(const AFormat: string; const AArgs: array of const): string;'#10'begin'#10 +
    '  Result := System.SysUtils.Format(AFormat, AArgs, TFormatSettings.Invariant);'#10'end;'#10 +
    'procedure P(X: Double);'#10'begin'#10'  Format(''%.2f'', [X]);'#10'end;'#10'end.');
  TRuleAssert.Silent(TFormatWithoutSettingsRule.Create, 'unit U;'#10'interface'#10'type'#10'  TBericht = class'#10 +
    '    function Format(const AFormat: string; const AArgs: array of const): string;'#10 +
    '    procedure Schreiben(X: Double);'#10'  end;'#10'implementation'#10 +
    'function TBericht.Format(const AFormat: string; const AArgs: array of const): string;'#10'begin'#10 +
    '  Result := AFormat;'#10'end;'#10'procedure TBericht.Schreiben(X: Double);'#10'begin'#10 +
    '  Format(''%.2f'', [X]);'#10'end;'#10'end.');
end;

procedure TRtlTypePatternRulesTests.FormatWithoutSettingsUnknownWrapperUnit;
var
  mIndex: ISymbolIndex;
begin
  // Ohne Index: Werkzeuge nach System.SysUtils ist unbekannt und kann StrToDate deklarieren.
  TRuleAssert.Silent(TFormatWithoutSettingsRule.Create, FormatCaller('System.SysUtils, System.DateUtils, Werkzeuge',
    'DateToStr(StrToDate(''1.1.2020''))'));
  TRuleAssert.Silent(TFormatWithoutSettingsRule.Create, FormatCaller('Werkzeuge', 'FloatToStr(X)'));
  // Steht Werkzeuge davor oder folgen nur Units von Embarcadero, ruft der Compiler die RTL.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TFormatWithoutSettingsRule.Create,
    FormatCaller('Werkzeuge, System.SysUtils', 'FloatToStr(X)')))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TFormatWithoutSettingsRule.Create,
    FormatCaller('SysUtils, System.Classes, Vcl.Forms, Math', 'FloatToStr(X)')))));
  // Steht die Unit im Index, deklariert sie den Namen nicht (sonst hätte der Resolver sie gefunden).
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Andere;'#10'interface'#10'procedure Leer;'#10'implementation'#10 +
    'end.', 'C:\Projekt\Andere.pas', nil));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFormatWithoutSettingsRule.Create,
    FormatCaller('System.SysUtils, Andere', 'FloatToStr(X)'), mIndex, '', 'Fall.pas'))));
  mIndex := nil;
end;

procedure TRtlTypePatternRulesTests.LocaleSpecifiers;
begin
  Assert.IsTrue(TFormatWithoutSettingsRule.HasLocaleSpecifier('%.2f'));
  Assert.IsTrue(TFormatWithoutSettingsRule.HasLocaleSpecifier('Summe: %0:-10.2n'));
  Assert.IsTrue(TFormatWithoutSettingsRule.HasLocaleSpecifier('%m'));
  Assert.IsFalse(TFormatWithoutSettingsRule.HasLocaleSpecifier('%d %s %x'));
  Assert.IsFalse(TFormatWithoutSettingsRule.HasLocaleSpecifier('100%% fertig'));
  // Bilder von FormatDateTime und FormatFloat: nur Trennzeichen außerhalb von Anführungszeichen (#1109).
  Assert.IsTrue(TFormatWithoutSettingsRule.PictureDependsOnLocale('FormatDateTime', 'hh:nn:ss'));
  Assert.IsTrue(TFormatWithoutSettingsRule.PictureDependsOnLocale('FormatDateTime', 'dd/mm/yyyy'));
  Assert.IsFalse(TFormatWithoutSettingsRule.PictureDependsOnLocale('FormatDateTime', 'yyyy"-"mm"-"dd hh":"nn'));
  Assert.IsFalse(TFormatWithoutSettingsRule.PictureDependsOnLocale('FormatDateTime', 'yyyymmdd'));
  Assert.IsFalse(TFormatWithoutSettingsRule.PictureDependsOnLocale('FormatDateTime', 'ddddd t'));
  Assert.IsFalse(TFormatWithoutSettingsRule.PictureDependsOnLocale('FormatDateTime', 'hh''.''nn'));
  Assert.IsTrue(TFormatWithoutSettingsRule.PictureDependsOnLocale('FormatFloat', '0.00'));
  Assert.IsFalse(TFormatWithoutSettingsRule.PictureDependsOnLocale('FormatFloat', '000'));
end;

function WithTypes(const ATypes, AVars, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10 + ATypes + #10'implementation'#10'procedure P;'#10'var'#10 +
    AVars + #10'begin'#10 + ABody + #10'end;'#10'end.';
end;

const
  cAdresse = '  TAdresse = record'#10'    Strasse: string;'#10'    Ort: string;'#10'  end;'#10 +
    '  PAdresse = ^TAdresse;'#10'  TPunkt = record'#10'    X, Y: Integer;'#10'  end;';

procedure TRtlTypePatternRulesTests.ManagedRawMemoryIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := WithTypes(cAdresse, '  Adresse: TAdresse;', '  FillChar(Adresse, SizeOf(Adresse), 0);');
  mFindings := TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('TAdresse enthält Strings; FillChar überschreibt die Referenzen ohne Freigabe (Leck, ' +
    'ggf. Zugriffsverletzung).', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Adresse := Default(TAdresse)', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(WithTypes(cAdresse, '  Adresse: TAdresse;', '  Adresse := Default(TAdresse);'), mFixed);
  TRuleAssert.Silent(TManagedTypeRawMemoryRule.Create, mFixed);
  // Record ohne verwaltete Felder: FillChar ist in Ordnung.
  TRuleAssert.Silent(TManagedTypeRawMemoryRule.Create, WithTypes(cAdresse, '  Punkt: TPunkt;',
    '  FillChar(Punkt, SizeOf(Punkt), 0);'));
end;

procedure TRtlTypePatternRulesTests.ManagedRawMemoryKinds;
const
  cTypes = '  IKunde = interface'#10'  end;'#10'  TMitInterface = record'#10'    Kunde: IKunde;'#10'  end;'#10 +
    '  TMitArray = record'#10'    Werte: array of Integer;'#10'  end;'#10'  TMitVariant = record'#10 +
    '    Wert: Variant;'#10'  end;'#10'  TInnen = record'#10'    Name: string;'#10'  end;'#10 +
    '  TAussen = record'#10'    Innen: array[0..1] of TInnen;'#10'  end;'#10'  TAlias = TAussen;';

  function Message(const AVar, AType: string): string;
  var
    mFindings: TArray<TRuleFinding>;
  begin
    mFindings := TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, WithTypes(cTypes, '  ' + AVar + ': ' + AType +
      ';', '  ZeroMemory(@' + AVar + ', SizeOf(' + AVar + '));'));
    Result := '';
    if Length(mFindings) = 1 then
    begin
      Result := mFindings[0].Message;
    end;
  end;

begin
  Assert.StartsWith('TMitInterface enthält Interfaces; ZeroMemory', Message('A', 'TMitInterface'));
  Assert.StartsWith('TMitArray enthält dynamische Arrays;', Message('B', 'TMitArray'));
  Assert.StartsWith('TMitVariant enthält Variants;', Message('C', 'TMitVariant'));
  Assert.StartsWith('TAussen enthält Strings;', Message('D', 'TAussen'), 'statisches Array verschachtelter Records');
  Assert.StartsWith('TAlias enthält Strings;', Message('E', 'TAlias'), 'Alias');
  Assert.StartsWith('string ist ein verwalteter Typ;', Message('F', 'string'));
  Assert.StartsWith('TFormatSettings enthält Strings;', Message('G', 'TFormatSettings'), 'bekannter RTL-Record');
  Assert.AreEqual('', Message('H', 'Integer'));
  Assert.AreEqual('', Message('I', 'TUnbekannt'), 'unbekannter Typ: keine Aussage');
end;

procedure TRtlTypePatternRulesTests.ManagedRawMemoryMoveAndPointers;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := WithTypes(cAdresse, '  A, B: TAdresse;', '  Move(A, B, SizeOf(TAdresse));');
  mFindings := TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('TAdresse enthält Strings; Move kopiert die Referenzen ohne Referenzzählung (doppelte Freigabe, ' +
    'ggf. Zugriffsverletzung).', mFindings[0].Message);
  Assert.AreEqual(WithTypes(cAdresse, '  A, B: TAdresse;', '  B := A;'),
    TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits));
  // GetMem und FreeMem über einen Zeiger auf den Record.
  mSource := WithTypes(cAdresse, '  P: PAdresse;', '  GetMem(P, SizeOf(TAdresse));'#10'  FreeMem(P);');
  mFindings := TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, mSource);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('TAdresse enthält Strings; GetMem lässt die Referenzen uninitialisiert (Zugriffsverletzung beim ' +
    'ersten Zuweisen); New oder Initialize verwenden.', mFindings[0].Message);
  Assert.AreEqual('TAdresse enthält Strings; FreeMem gibt die Referenzen nicht frei (Leck); Dispose oder Finalize ' +
    'verwenden.', mFindings[1].Message);
  Assert.AreEqual(WithTypes(cAdresse, '  P: PAdresse;', '  New(P);'#10'  FreeMem(P);'),
    TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits));
  Assert.AreEqual(WithTypes(cAdresse, '  P: PAdresse;', '  GetMem(P, SizeOf(TAdresse));'#10'  Dispose(P);'),
    TTextChanges.Apply(mSource, mFindings[1].Fixes[0].Edits));
  // Dereferenzierter Zeiger: FillChar(P^, …) ohne Korrektur.
  mFindings := TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, WithTypes(cAdresse, '  P: ^TAdresse;',
    '  FillChar(P^, SizeOf(TAdresse), 0);'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TRtlTypePatternRulesTests.ManagedRawMemorySilentCases;
begin
  // Element eines Arrays, Puffer aus Bytes, Methode eines Objekts.
  TRuleAssert.Silent(TManagedTypeRawMemoryRule.Create, WithTypes(cAdresse,
    '  S: string;'#10'  Puffer: array[0..15] of Byte;'#10'  Liste: TListe;',
    '  FillChar(S[1], Length(S) * SizeOf(Char), '' '');'#10'  FillChar(Puffer, SizeOf(Puffer), 0);'#10 +
    '  Liste.Move(0, 1);'));
  // Nullen direkt nach New bzw. GetMem füllt frischen Speicher.
  TRuleAssert.Silent(TManagedTypeRawMemoryRule.Create, WithTypes(cAdresse, '  P, Q: PAdresse;',
    '  New(P);'#10'  FillChar(P^, SizeOf(TAdresse), 0);'#10'  GetMem(Q, SizeOf(TAdresse));'#10 +
    '  FillChar(Q^, SizeOf(TAdresse), 0);'#10'  Dispose(P);'#10'  Dispose(Q);'));
  // Ein anderer Zeiger oder ein anderer Füllwert bleibt ein Treffer.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, WithTypes(cAdresse,
    '  P, Q: PAdresse;', '  New(P);'#10'  FillChar(Q^, SizeOf(TAdresse), 0);'#10'  Dispose(P);')))));
end;

procedure TRtlTypePatternRulesTests.ManagedRawMemoryOpenArrayParameter;
const
  cUnit = 'unit U;'#10'interface'#10'implementation'#10'procedure Leeren(var Daten: array of %s);'#10 +
    'var'#10'  Liste: array of %0:s;'#10'begin'#10'  %s(%s, SizeOf(Byte), 0);'#10'end;'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Offener Array-Parameter: FillChar trifft die Elemente, keine Referenz eines dynamischen Arrays (DES-Routinen
  // mit "var outData: array of Byte").
  TRuleAssert.Silent(TManagedTypeRawMemoryRule.Create, Format(cUnit, ['Byte', 'FillChar', 'Daten']));
  // Elemente verwaltet: bleibt ein Treffer, ohne Korrektur über Default.
  mFindings := TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, Format(cUnit, ['string', 'FillChar', 'Daten']));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Die gleich geschriebene lokale Variable ist ein dynamisches Array.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create,
    Format(cUnit, ['Byte', 'FillChar', 'Liste'])))));
  // TWin32FindData hat nur statische Zeichen-Arrays, TSearchRec einen String.
  TRuleAssert.Silent(TManagedTypeRawMemoryRule.Create, WithTypes('', '  Daten: TWin32FindData;',
    '  FillChar(Daten, SizeOf(Daten), 0);'));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, WithTypes('',
    '  Suche: TSearchRec;', '  FillChar(Suche, SizeOf(Suche), 0);')))));
end;

procedure TRtlTypePatternRulesTests.ManagedRawMemoryOffAndExclude;
var
  mSource: string;
begin
  mSource := WithTypes(cAdresse, '  Adresse: TAdresse;', '  FillChar(Adresse, SizeOf(Adresse), 0);');
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, mSource,
    '{"rules": {"managed-type-raw-memory": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, mSource,
    '{"rules": {"managed-type-raw-memory": {"exclude": ["Alt/*.pas"]}}}', 'Alt/U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, mSource,
    '{"rules": {"managed-type-raw-memory": {"exclude": ["Alt/*.pas"]}}}', 'Neu/U.pas'))));
end;

/// <summary>Index mit einer Unit Fremd, die einen eigenen TModuleInfo mit dynamischem Array deklariert (der echte
/// TModuleInfo aus Winapi.PsAPI hat keine verwalteten Felder), und einer Unit Mittler, die Fremd einbindet.</summary>
function ModuleInfoIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText('unit Fremd;'#10'interface'#10'type'#10'  TModuleInfo = record'#10 +
    '    Namen: TArray<string>;'#10'  end;'#10'implementation'#10'end.', 'C:\P\Fremd.pas', nil));
  Result.AddUnit(TIndexExtractor.ExtractText('unit Mittler;'#10'interface'#10'uses'#10'  Fremd;'#10 +
    'implementation'#10'end.', 'C:\P\Mittler.pas', nil));
end;

function ModuleInfoProbe(const AUses: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'uses'#10'  ' + AUses + ';'#10'procedure P;'#10'var'#10 +
    '  mInfo: TModuleInfo;'#10'begin'#10'  FillChar(mInfo, SizeOf(mInfo), 0);'#10'end;'#10'end.';
end;

procedure TRtlTypePatternRulesTests.PsApiModuleInfoNotReported;
begin
  // TModuleInfo ist hier Winapi.PsAPI.TModuleInfo: Der gleichnamige Typ der Unit Fremd, die U nicht einbindet,
  // gilt nicht, auch wenn der Index ihn kennt.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TManagedTypeRawMemoryRule.Create,
    ModuleInfoProbe('Winapi.PsAPI'), ModuleInfoIndex, '', 'U.pas'))));
  // Ohne Index dasselbe.
  TRuleAssert.Silent(TManagedTypeRawMemoryRule.Create, ModuleInfoProbe('Winapi.PsAPI'));
end;

procedure TRtlTypePatternRulesTests.OwnRecordWithDynArrayStillReported;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TModuleInfo = record'#10'    Namen: TArray<string>;'#10'  end;'#10 +
    'implementation'#10'uses'#10'  Winapi.PsAPI;'#10'procedure P;'#10'var'#10'  mInfo: TModuleInfo;'#10'begin'#10 +
    '  FillChar(mInfo, SizeOf(mInfo), 0);'#10'end;'#10'end.';
begin
  // Der eigene Record der Unit geht vor, auch mit dem fremden TModuleInfo im Index.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TManagedTypeRawMemoryRule.Create, cSource,
    ModuleInfoIndex, '', 'U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TManagedTypeRawMemoryRule.Create, cSource))));
end;

procedure TRtlTypePatternRulesTests.RecordFromUsedUnitStillReported;
begin
  // Der Typ aus einer direkt eingebundenen Unit bleibt ein Treffer.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TManagedTypeRawMemoryRule.Create,
    ModuleInfoProbe('Fremd'), ModuleInfoIndex, '', 'U.pas'))));
end;

procedure TRtlTypePatternRulesTests.IndirectUnitNotVisible;
var
  mIndex: ISymbolIndex;
begin
  // U -> Mittler -> Fremd: Fremd ist mittelbar eingebunden und nicht sichtbar.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TManagedTypeRawMemoryRule.Create,
    ModuleInfoProbe('Mittler, Winapi.PsAPI'), ModuleInfoIndex, '', 'U.pas'))));
  // Winapi.PsAPI im Index (TModuleInfo = _MODULEINFO): spätere uses-Einträge gehen vor.
  mIndex := ModuleInfoIndex;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Winapi.PsAPI;'#10'interface'#10'type'#10 +
    '  _MODULEINFO = record'#10'    lpBaseOfDll: Pointer;'#10'  end;'#10'  TModuleInfo = _MODULEINFO;'#10 +
    'implementation'#10'end.', 'C:\P\Winapi.PsAPI.pas', nil));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TManagedTypeRawMemoryRule.Create,
    ModuleInfoProbe('Fremd, Winapi.PsAPI'), mIndex, '', 'U.pas'))));
end;

procedure TRtlTypePatternRulesTests.ThreadvarManaged;
const
  cHead = 'unit U;'#10'interface'#10'type'#10'  TMeldung = record'#10'    Text: string;'#10'  end;'#10 +
    'implementation'#10;
var
  mFindings: TArray<TRuleFinding>;
  mSource: string;
begin
  mSource := cHead + 'threadvar'#10'  LetzteMeldung: string;'#10'  Zaehler: Integer;'#10 +
    '  Meldung, Vorige: TMeldung;'#10'end.';
  mFindings := TRuleAssert.Findings(TThreadvarManagedRule.Create, mSource);
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('threadvar mit string wird beim Thread-Ende nicht finalisiert (Leck je Thread).',
    mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(8, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual('threadvar mit TMeldung (enthält Strings) wird beim Thread-Ende nicht finalisiert (Leck je ' +
    'Thread).', mFindings[1].Message);
  Assert.AreEqual(10, mFindings[2].Range.StartPos.Line);
  Assert.AreEqual(11, mFindings[2].Range.StartPos.Character);
  // Korrigiert: Zeiger auf einen Puffer bzw. normale var mit string.
  TRuleAssert.Silent(TThreadvarManagedRule.Create, cHead + 'threadvar'#10'  LetzteMeldung: PChar;'#10 +
    'var'#10'  Global: string;'#10'end.');
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TThreadvarManagedRule.Create, mSource,
    '{"rules": {"threadvar-managed": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TThreadvarManagedRule.Create, mSource,
    '{"rules": {"threadvar-managed": {"exclude": ["Alt/*.pas"]}}}', 'Alt/U.pas'))));
  Assert.AreEqual(3, Integer(Length(TRuleAssert.Findings(TThreadvarManagedRule.Create, mSource,
    '{"rules": {"threadvar-managed": {"exclude": ["Alt/*.pas"]}}}', 'Neu/U.pas'))));
end;

function Copier(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure Sichern(const Pfad: string; N: Integer);'#10 +
    'var'#10'  Ziel: PChar;'#10'begin'#10 + ABody + #10'end;'#10'end.';
end;

procedure TRtlTypePatternRulesTests.PCharOfTemporaryIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Copier('  Ziel := PChar(Pfad + ''.bak'');'#10'  CopyFile(PChar(Pfad), Ziel, False);');
  mFindings := TRuleAssert.Findings(TPCharOfTemporaryRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Der Ausdruck Pfad + ''.bak'' ist temporär; Ziel zeigt nach dieser Zeile auf freigegebenen ' +
    'Speicher.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Zwischenergebnis in ZielText ablegen', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Copier('  var ZielText: string := Pfad + ''.bak'';'#10'  Ziel := PChar(ZielText);'#10 +
    '  CopyFile(PChar(Pfad), Ziel, False);'), mFixed);
  TRuleAssert.Silent(TPCharOfTemporaryRule.Create, mFixed);
end;

procedure TRtlTypePatternRulesTests.PCharOfTemporaryVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Funktionsergebnis, Feld ohne Korrektur, PostMessage hinter LPARAM.
  mFindings := TRuleAssert.Findings(TPCharOfTemporaryRule.Create, Copier('  Ziel := PChar(IntToStr(N));'#10 +
    '  FName := PChar(Format(''%d'', [N]));'#10'  PostMessage(Handle, WM_USER, 0, LPARAM(PChar(Pfad + ''x'')));'));
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('Der Ausdruck IntToStr(N) ist temporär; Ziel zeigt nach dieser Zeile auf freigegebenen Speicher.',
    mFindings[0].Message);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[1].Fixes)), 'Feld: keine Korrektur');
  Assert.AreEqual('Der Ausdruck Pfad + ''x'' ist temporär; PostMessage liest den Zeiger erst später aus ' +
    'freigegebenem Speicher.', mFindings[2].Message);
  // Name schon vergeben: ZielText2.
  mFindings := TRuleAssert.Findings(TPCharOfTemporaryRule.Create, Copier('  ZielText := 1;'#10 +
    '  Ziel := PChar(Pfad + ''.bak'');'));
  Assert.AreEqual('Zwischenergebnis in ZielText2 ablegen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TPCharOfTemporaryRule.Create,
    Copier('  Ziel := PChar(IntToStr(N));'), '{"rules": {"pchar-of-temporary": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TPCharOfTemporaryRule.Create,
    Copier('  Ziel := PChar(IntToStr(N));'), '{"rules": {"pchar-of-temporary": {"exclude": ["Alt/*.pas"]}}}',
    'Alt/U.pas'))));
end;

procedure TRtlTypePatternRulesTests.PCharOfTemporarySilentCases;
begin
  // Variable, Konstante, Aufruf mit temporärem Argument, SendMessage (synchron), Zeigerarithmetik.
  TRuleAssert.Silent(TPCharOfTemporaryRule.Create, Copier('  Ziel := PChar(Pfad);'#10 +
    '  Ziel := PChar(''a'' + ''b'');'#10'  CopyFile(PChar(Pfad + ''.bak''), Ziel, False);'#10 +
    '  SendMessage(Handle, WM_USER, 0, LPARAM(PChar(Pfad + ''x'')));'#10'  Ziel := PChar(Ziel + 1);'));
end;

procedure TRtlTypePatternRulesTests.PCharOfPointerArithmeticIsSilent;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TAdresse = NativeUInt;'#10'function Hole(N: Integer): Pointer;'#10 +
    'implementation'#10'function Hole(N: Integer): Pointer;'#10'begin'#10'  Result := nil;'#10'end;'#10 +
    'procedure P(Q: PAnsiChar);'#10'var'#10'  Z: PAnsiChar;'#10'begin'#10'%s'#10'  if Z = nil then'#10 +
    '    Exit;'#10'end;'#10'end.';
var
  mIndex: ISymbolIndex;
  mSource: string;
begin
  TRuleAssert.Silent(TPCharOfTemporaryRule.Create, Format(cSource, ['  Z := PAnsiChar(PByte(Q) + SizeOf(Integer));'#10 +
    '  Z := PAnsiChar(NativeUInt(Q) + SizeOf(Integer));']));
  mSource := Format(cSource, ['  Z := PAnsiChar(TAdresse(Q) + 1);'#10'  Z := PAnsiChar(Hole(4));']);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(mSource, 'C:\P\U.pas', nil));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TPCharOfTemporaryRule.Create, mSource, mIndex, '',
    'U.pas'))));
  // Eine Funktion mit String-Ergebnis bleibt temporär.
  mSource := Format(cSource, ['  Z := PAnsiChar(AnsiString(IntToStr(4)));']);
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TPCharOfTemporaryRule.Create, mSource, mIndex, '',
    'U.pas'))));
end;

procedure TRtlTypePatternRulesTests.PCharOfAliasedResultType;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  THandle = NativeUInt;'#10'  HLOCAL = THandle;'#10 +
    '  TText = string;'#10'  TImage = class'#10'    function RvaToVa(N: Cardinal): Pointer;'#10'  end;'#10 +
    'function LocalAlloc(F, N: Cardinal): HLOCAL;'#10'function Lies: TText;'#10 +
    'implementation'#10'function TImage.RvaToVa(N: Cardinal): Pointer;'#10'begin'#10'  Result := nil;'#10'end;'#10 +
    'function LocalAlloc(F, N: Cardinal): HLOCAL;'#10'begin'#10'  Result := 0;'#10'end;'#10 +
    'function Lies: TText;'#10'begin'#10'  Result := '''';'#10'end;'#10 +
    'procedure P(Image: TImage);'#10'var'#10'  Z: PAnsiChar;'#10'begin'#10'%s'#10'  if Z = nil then'#10 +
    '    Exit;'#10'end;'#10'end.';
var
  mIndex: ISymbolIndex;
  mSource: string;
begin
  mSource := Format(cSource, ['  Z := PAnsiChar(LocalAlloc(0, 10));'#10'  Z := PAnsiChar(Image.RvaToVa(4));']);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(mSource, 'C:\P\U.pas', nil));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TPCharOfTemporaryRule.Create, mSource, mIndex, '',
    'U.pas'))));
  mSource := Format(cSource, ['  Z := PAnsiChar(AnsiString(Lies()));']);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(mSource, 'C:\P\U.pas', nil));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TPCharOfTemporaryRule.Create, mSource, mIndex, '',
    'U.pas'))));
end;

function Lister(const AVars, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure Suchen(const Datei, Suche: string);'#10 +
    'var'#10'  Namen: TStringList;'#10'  Index: Integer;'#10 + AVars + 'begin'#10 + ABody + #10'end;'#10'end.';
end;

procedure TRtlTypePatternRulesTests.StringListUnsortedIssueExample;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Lister('', '  Namen := TStringList.Create;'#10'  Namen.LoadFromFile(Datei);'#10 +
    '  if Namen.Find(Suche, Index) then'#10'    Namen.Delete(Index);'#10'  Namen.Free;');
  mFindings := TRuleAssert.Findings(TStringListUnsortedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Find setzt eine sortierte Liste voraus; Namen ist nicht sortiert.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(2, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('Sorted := True nach dem Erzeugen ergänzen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(Lister('', '  Namen := TStringList.Create;'#10'  Namen.Sorted := True;'#10 +
    '  Namen.LoadFromFile(Datei);'#10'  if Namen.Find(Suche, Index) then'#10'    Namen.Delete(Index);'#10 +
    '  Namen.Free;'), TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits));
  TRuleAssert.Silent(TStringListUnsortedRule.Create, TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits));
  Assert.AreEqual('IndexOf statt Find verwenden', mFindings[0].Fixes[1].Title);
  Assert.AreEqual(Lister('', '  Namen := TStringList.Create;'#10'  Namen.LoadFromFile(Datei);'#10 +
    '  Index := Namen.IndexOf(Suche);'#10'  if Index >= 0 then'#10'    Namen.Delete(Index);'#10'  Namen.Free;'),
    TTextChanges.Apply(mSource, mFindings[0].Fixes[1].Edits));
  TRuleAssert.Silent(TStringListUnsortedRule.Create, TTextChanges.Apply(mSource, mFindings[0].Fixes[1].Edits));
end;

procedure TRtlTypePatternRulesTests.StringListUnsortedVariants;
var
  mFindings: TArray<TRuleFinding>;
  mSource: string;
begin
  // Duplicates ohne Sorted, Find in while ohne IndexOf-Korrektur.
  mFindings := TRuleAssert.Findings(TStringListUnsortedRule.Create, Lister('', '  Namen := TStringList.Create;'#10 +
    '  Namen.Duplicates := dupIgnore;'#10'  while Namen.Find(Suche, Index) do'#10'    Namen.Delete(Index);'));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('Duplicates wirkt nur bei sortierten Listen; Namen ist nicht sortiert.', mFindings[0].Message);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(1, Integer(Length(mFindings[1].Fixes)), 'while: nur Sorted');
  // Insert verträgt kein Sorted: nur IndexOf.
  mFindings := TRuleAssert.Findings(TStringListUnsortedRule.Create, Lister('', '  Namen := TStringList.Create;'#10 +
    '  Namen.Insert(0, Suche);'#10'  if Namen.Find(Suche, Index) then'#10'    Exit;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('IndexOf statt Find verwenden', mFindings[0].Fixes[0].Title);
  // Inline-Variable und Feld, das im Konstruktor erzeugt wird.
  mFindings := TRuleAssert.Findings(TStringListUnsortedRule.Create, Lister('',
    '  var Liste := TStringList.Create;'#10'  if Liste.Find(Suche, Index) then'#10'    Exit;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Find setzt eine sortierte Liste voraus; Liste ist nicht sortiert.', mFindings[0].Message);
  mSource := 'unit U;'#10'interface'#10'type'#10'  TCache = class'#10'    FNamen: TStringList;'#10 +
    '    constructor Create;'#10'    function Hat(const S: string): Boolean;'#10'  end;'#10'implementation'#10 +
    'constructor TCache.Create;'#10'begin'#10'  FNamen := TStringList.Create;'#10'end;'#10 +
    'function TCache.Hat(const S: string): Boolean;'#10'var'#10'  I: Integer;'#10'begin'#10 +
    '  Result := Self.FNamen.Find(S, I);'#10'end;'#10'end.';
  mFindings := TRuleAssert.Findings(TStringListUnsortedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Find setzt eine sortierte Liste voraus; FNamen ist nicht sortiert.', mFindings[0].Message);
  // Eine gleichnamige sortierte Variable in einer anderen Routine zählt nicht.
  mFindings := TRuleAssert.Findings(TStringListUnsortedRule.Create, Lister('',
    '  Namen := TStringList.Create;'#10'  if Namen.Find(Suche, Index) then'#10'    Exit;'#10'end;'#10 +
    'procedure Andere;'#10'var'#10'  Namen: TStringList;'#10'begin'#10'  Namen := TStringList.Create;'#10 +
    '  Namen.Sorted := True;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TStringListUnsortedRule.Create,
    Lister('', '  Namen := TStringList.Create;'#10'  Namen.Find(Suche, Index);'),
    '{"rules": {"stringlist-unsorted": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TStringListUnsortedRule.Create,
    Lister('', '  Namen := TStringList.Create;'#10'  Namen.Find(Suche, Index);'),
    '{"rules": {"stringlist-unsorted": {"exclude": ["Alt/*.pas"]}}}', 'Alt/U.pas'))));
end;

procedure TRtlTypePatternRulesTests.StringListUnsortedSilentCases;
begin
  // Sorted, sortierender Konstruktor, Sort, Weitergabe, with, Parameter ohne Erzeugen, dupAccept.
  TRuleAssert.Silent(TStringListUnsortedRule.Create, Lister('', '  Namen := TStringList.Create;'#10 +
    '  Namen.Sorted := True;'#10'  Namen.Find(Suche, Index);'));
  TRuleAssert.Silent(TStringListUnsortedRule.Create, Lister('',
    '  Namen := TStringList.Create(dupIgnore, True, False);'#10'  Namen.Find(Suche, Index);'));
  TRuleAssert.Silent(TStringListUnsortedRule.Create, Lister('', '  Namen := TStringList.Create;'#10 +
    '  Namen.Sort;'#10'  Namen.Find(Suche, Index);'));
  TRuleAssert.Silent(TStringListUnsortedRule.Create, Lister('', '  Namen := TStringList.Create;'#10 +
    '  Fuellen(Namen);'#10'  Namen.Find(Suche, Index);'));
  TRuleAssert.Silent(TStringListUnsortedRule.Create, Lister('', '  Namen := TStringList.Create;'#10 +
    '  with Namen do'#10'    Sorted := True;'#10'  Namen.Find(Suche, Index);'));
  TRuleAssert.Silent(TStringListUnsortedRule.Create, Lister('', '  Namen.Find(Suche, Index);'));
  TRuleAssert.Silent(TStringListUnsortedRule.Create, Lister('', '  Namen := TStringList.Create;'#10 +
    '  Namen.Duplicates := dupAccept;'#10'  Index := Namen.IndexOf(Suche);'));
end;

function GuiUnit(const ABody: string): string;
begin
  Result := 'unit Haupt;'#10'interface'#10'uses'#10'  Vcl.Forms;'#10'type'#10'  TfrmHaupt = class(TForm)'#10 +
    '    procedure btnStartClick(Sender: TObject);'#10'  end;'#10'implementation'#10'uses'#10 +
    '  System.SysUtils;'#10'procedure TfrmHaupt.btnStartClick(Sender: TObject);'#10'begin'#10 + ABody + #10 +
    'end;'#10'end.';
end;

function GuiProgram(const AVars, ABody: string): string;
begin
  Result := 'program Werkzeug;'#10'uses'#10'  Vcl.Forms;'#10 + AVars + 'begin'#10 + ABody + #10'end.';
end;

procedure TRtlTypePatternRulesTests.WritelnInGuiAppIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := GuiUnit('  Writeln(''Start: '', TimeToStr(Now));');
  mFindings := TRuleAssert.ApplicationFindings(TWritelnInGuiAppRule.Create, mSource, TApplicationKind.Gui);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Das Projekt hat keine Konsole; Writeln löst zur Laufzeit E/A-Fehler 105 aus.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Durch OutputDebugString ersetzen', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.IsTrue(Pos('  OutputDebugString(PChar(''Start: '' + TimeToStr(Now)));', mFixed) > 0, mFixed);
  Assert.IsTrue(Pos('Winapi.Windows', mFixed) > 0, 'uses ergänzt: ' + mFixed);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.ApplicationFindings(TWritelnInGuiAppRule.Create, mFixed,
    TApplicationKind.Gui))));
  // Konsolenprojekt und Unit ohne Projekt: keine Meldung.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.ApplicationFindings(TWritelnInGuiAppRule.Create, mSource,
    TApplicationKind.Console))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.ApplicationFindings(TWritelnInGuiAppRule.Create, mSource,
    TApplicationKind.Unknown))));
end;

procedure TRtlTypePatternRulesTests.WritelnInGuiAppVariants;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Die .dpr selbst ohne Projekt; Readln ohne Korrektur, Output fällt weg, Zahl über IntToStr.
  mSource := GuiProgram('var'#10'  Anzahl: Integer;'#10, '  Writeln(Output, ''Anzahl: '', Anzahl);'#10 +
    '  Readln;'#10'  Write(Anzahl:5);');
  mFindings := TRuleAssert.Findings(TWritelnInGuiAppRule.Create, mSource);
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.IsTrue(Pos('OutputDebugString(PChar(''Anzahl: '' + IntToStr(Anzahl)))',
    TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits)) > 0);
  Assert.IsTrue(Pos('System.SysUtils', TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits)) > 0,
    'IntToStr braucht SysUtils');
  Assert.AreEqual('Das Projekt hat keine Konsole; Readln löst zur Laufzeit E/A-Fehler 104 aus.', mFindings[1].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[1].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[2].Fixes)), 'Breitenangabe: keine Korrektur');
  // Unbekannter Typ: Meldung ohne Korrektur.
  mFindings := TRuleAssert.Findings(TWritelnInGuiAppRule.Create, GuiProgram('', '  Writeln(Fremd);'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TRtlTypePatternRulesTests.WritelnInGuiAppSilentCases;
begin
  // Konsolenprogramm, Textdatei, IsConsole, eigene Routine Writeln, Write als Methode, Stream.Read.
  TRuleAssert.Silent(TWritelnInGuiAppRule.Create, 'program P;'#10'{$APPTYPE CONSOLE}'#10'begin'#10 +
    '  Writeln(''x'');'#10'end.');
  TRuleAssert.Silent(TWritelnInGuiAppRule.Create, GuiProgram('var'#10'  F: TextFile;'#10,
    '  Writeln(F, ''x'');'#10'  Writeln(F);'));
  TRuleAssert.Silent(TWritelnInGuiAppRule.Create, GuiProgram('', '  if IsConsole then'#10'    Writeln(''x'');'));
  TRuleAssert.Silent(TWritelnInGuiAppRule.Create, GuiProgram('procedure Writeln(const S: string);'#10'begin'#10 +
    'end;'#10, '  Writeln(''x'');'));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.ApplicationFindings(TWritelnInGuiAppRule.Create,
    GuiUnit('  Write(Buffer, 4);'#10'  Stream.Read(Buffer, 4);'#10'  Log.Writeln(''x'');'),
    TApplicationKind.Gui))));
  TRuleAssert.Silent(TWritelnInGuiAppRule.Create, 'library L;'#10'begin'#10'  Writeln(''x'');'#10'end.');
end;

procedure TRtlTypePatternRulesTests.WritelnInGuiAppConsoleGuards;
const
  cOut = 'procedure Aus(const S: string);'#10'begin'#10'  if not IsConsole then'#10'    Exit;'#10 +
    '  Writeln(S);'#10'end;'#10;
begin
  // Früher Ausstieg ohne Konsole und ein Programm, das sich selbst eine Konsole anlegt.
  TRuleAssert.Silent(TWritelnInGuiAppRule.Create, GuiProgram(cOut, '  Aus(''x'');'));
  TRuleAssert.Silent(TWritelnInGuiAppRule.Create, GuiProgram('', '  if not AttachConsole(DWORD(-1)) then'#10 +
    '    AllocConsole;'#10'  Writeln(''x'');'));
  // Der Ausstieg steht hinter der Ausgabe bzw. prüft etwas anderes: weiter gemeldet.
  TRuleAssert.Reports(TWritelnInGuiAppRule.Create, GuiProgram('procedure Aus(const S: string);'#10'begin'#10 +
    '  Writeln(S);'#10'  if not IsConsole then'#10'    Exit;'#10'end;'#10, '  Aus(''x'');'));
  TRuleAssert.Reports(TWritelnInGuiAppRule.Create, GuiProgram('procedure Aus(const S: string);'#10'begin'#10 +
    '  if S = '''' then'#10'    Exit;'#10'  Writeln(S);'#10'end;'#10, '  Aus(''x'');'));
  // Mit "or" steigt sie ohne Konsole immer aus; mit "and" nur, wenn auch der zweite Teil gilt.
  TRuleAssert.Silent(TWritelnInGuiAppRule.Create, GuiProgram('procedure Aus(const S: string);'#10'begin'#10 +
    '  if (S = '''') or (not IsConsole) then'#10'    Exit;'#10'  Writeln(S);'#10'end;'#10, '  Aus(''x'');'));
  TRuleAssert.Reports(TWritelnInGuiAppRule.Create, GuiProgram('procedure Aus(const S: string);'#10'begin'#10 +
    '  if not IsConsole and not Dump then'#10'    Exit;'#10'  Writeln(S);'#10'end;'#10, '  Aus(''x'');'));
end;

procedure TRtlTypePatternRulesTests.WritelnInGuiAppOptions;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := GuiProgram('', '  Writeln(''Start'');');
  mFindings := TRuleAssert.Findings(TWritelnInGuiAppRule.Create, mSource,
    '{"rules": {"writeln-in-gui-app": {"replacement": "Log.Info"}}}', 'Werkzeug.dpr');
  Assert.AreEqual('Durch Log.Info ersetzen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(GuiProgram('', '  Log.Info(''Start'');'), TTextChanges.Apply(mSource,
    mFindings[0].Fixes[0].Edits));
  mFindings := TRuleAssert.Findings(TWritelnInGuiAppRule.Create, mSource,
    '{"rules": {"writeln-in-gui-app": {"replacement": "Logger.Log(TLogLevel.Info, %s)"}}}', 'Werkzeug.dpr');
  Assert.AreEqual('Durch Logger.Log ersetzen', mFindings[0].Fixes[0].Title);
  Assert.AreEqual(GuiProgram('', '  Logger.Log(TLogLevel.Info, ''Start'');'), TTextChanges.Apply(mSource,
    mFindings[0].Fixes[0].Edits));
  Assert.AreEqual('OutputDebugString', TWritelnInGuiAppRule.Replacement(''));
  Assert.AreEqual('OutputDebugString', TWritelnInGuiAppRule.Replacement('{"replacement": " "}'));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TWritelnInGuiAppRule.Create, mSource,
    '{"rules": {"writeln-in-gui-app": "off"}}', 'Werkzeug.dpr'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TWritelnInGuiAppRule.Create, mSource,
    '{"rules": {"writeln-in-gui-app": {"exclude": ["Alt/*.dpr"]}}}', 'Alt/Werkzeug.dpr'))));
  TConfigurationParser.Parse('{"rules": {"writeln-in-gui-app": {"replacement": ["Log.Info"]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"replacement" muss ein Text sein', mIssues[0].Message);
end;

function Eingabe(const AVars, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TfrmBestellung = class(TForm)'#10'    edtMenge: TEdit;'#10 +
    '    FAnzahl: Integer;'#10'  end;'#10'implementation'#10'procedure TfrmBestellung.btnOkClick(Sender: TObject);'#10 +
    'var'#10'  Menge: Integer;'#10 + AVars + 'begin'#10 + ABody + #10'end;'#10'end.';
end;

{ TRtlConversionRulesTests }

procedure TRtlConversionRulesTests.UncheckedConversionIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Eingabe('', '  Menge := StrToInt(edtMenge.Text);');
  mFindings := TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Eingabe aus edtMenge.Text ohne Prüfung umgewandelt; eine Fehleingabe löst EConvertError aus.',
    mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('In TryStrToInt mit Fehlerzweig umschreiben', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Eingabe('', '  if not TryStrToInt(edtMenge.Text, Menge) then'#10 +
    '    raise EConvertError.Create(''Menge ist keine Zahl'');'), mFixed);
  TRuleAssert.Silent(TUncheckedConversionRule.Create, mFixed);
end;

procedure TRtlConversionRulesTests.UncheckedConversionVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TUncheckedConversionRule.Create, Eingabe('  Preis: Double;'#10'  Am: TDateTime;'#10 +
    '  Summe: Integer;'#10, '  Preis := StrToFloat(Trim(Grid.Cells[1, Zeile]));'#10 +
    '  Am := SysUtils.StrToDate(Memo.Lines[0]);'#10'  FAnzahl := StrToInt(edtMenge.Text);'#10 +
    '  Summe := Summe + StrToInt(edtMenge.Text);'#10'  if Pruefen then'#10'    Menge := StrToInt(edtMenge.Text)'#10 +
    '  else'#10'    Menge := 0;'#10'  Preis := StrToInt(edtMenge.Text);'));
  Assert.AreEqual(6, Integer(Length(mFindings)));
  Assert.AreEqual('Eingabe aus Grid.Cells[1, Zeile] ohne Prüfung umgewandelt; eine Fehleingabe löst EConvertError ' +
    'aus.', mFindings[0].Message);
  Assert.AreEqual('if not TryStrToFloat(Trim(Grid.Cells[1, Zeile]), Preis) then'#10 +
    '    raise EConvertError.Create(''Preis ist keine Zahl'')', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual('Eingabe aus Memo.Lines[0] ohne Prüfung umgewandelt; eine Fehleingabe löst EConvertError aus.',
    mFindings[1].Message);
  Assert.AreEqual('In TryStrToDate mit Fehlerzweig umschreiben', mFindings[1].Fixes[0].Title);
  // Feld: Korrektur; Ausdruck, then-Zweig ohne begin und unpassender Typ: ohne Korrektur.
  Assert.AreEqual(1, Integer(Length(mFindings[2].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[3].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[4].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[5].Fixes)));
end;

procedure TRtlConversionRulesTests.UncheckedConversionSilentCases;
begin
  // Im try/except, Konstante, Variable statt Eingabe, IntToStr, StrToIntDef.
  TRuleAssert.Silent(TUncheckedConversionRule.Create, Eingabe('', '  try'#10 +
    '    Menge := StrToInt(edtMenge.Text);'#10'  except'#10'    on EConvertError do'#10'      Menge := 0;'#10 +
    '  end;'#10'  Menge := StrToInt(''42'');'#10'  Menge := StrToInt(Zeile);'#10 +
    '  edtMenge.Text := IntToStr(Menge);'#10'  Menge := StrToIntDef(edtMenge.Text, 0);'));
  // try/finally schützt nicht.
  TRuleAssert.Reports(TUncheckedConversionRule.Create, Eingabe('', '  try'#10 +
    '    Menge := StrToInt(edtMenge.Text);'#10'  finally'#10'    Fertig;'#10'  end;'));
end;

procedure TRtlConversionRulesTests.UncheckedConversionOptions;
var
  mSource: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := Eingabe('', '  Menge := StrToInt(edtMenge.Text);'#10'  Menge := StrToInt(Query.Params[0].AsString);'#10 +
    '  Menge := StrToUInt(edtMenge.Text);');
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource))));
  Assert.AreEqual(2, Integer(Length(TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource,
    '{"rules": {"unchecked-conversion": {"sources": ["Text", "AsString"]}}}', 'U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource,
    '{"rules": {"unchecked-conversion": {"functions": ["StrToUInt"]}}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource,
    '{"rules": {"unchecked-conversion": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TUncheckedConversionRule.Create, mSource,
    '{"rules": {"unchecked-conversion": {"exclude": ["Alt/*.pas"]}}}', 'Alt/U.pas'))));
  TConfigurationParser.Parse('{"rules": {"unchecked-conversion": {"functions": "StrToInt", "sources": [1]}}}', mIssues);
  Assert.AreEqual(2, Integer(Length(mIssues)));
end;

function Preisliste(const AVars, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TPreisMap = TObjectDictionary<string, TArtikel>;'#10 +
    '  TKasse = class'#10'    FPreise: TDictionary<string, Double>;'#10'  end;'#10'implementation'#10 +
    'procedure TKasse.Buchen(Artikel: TArtikel);'#10'var'#10'  Preis: Double;'#10'  Preise: TDictionary<string, Double>;'#10 +
    AVars + 'begin'#10 + ABody + #10'end;'#10'end.';
end;

procedure TRtlConversionRulesTests.DictionaryGetIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := Preisliste('', '  Preis := Preise[Artikel.Nummer];');
  mFindings := TRuleAssert.Findings(TDictionaryGetWithoutCheckRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Schlüssel wird nicht geprüft; fehlt er, löst der Zugriff EListError aus.', mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('In TryGetValue umschreiben', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Preisliste('', '  if not Preise.TryGetValue(Artikel.Nummer, Preis) then'#10'    Preis := 0;'), mFixed);
  TRuleAssert.Silent(TDictionaryGetWithoutCheckRule.Create, mFixed);
end;

procedure TRtlConversionRulesTests.DictionaryGetVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Feld, Items[…], Alias auf TObjectDictionary, Ausdruck, anderer Schlüssel geprüft.
  mFindings := TRuleAssert.Findings(TDictionaryGetWithoutCheckRule.Create, Preisliste('  Lager: TPreisMap;'#10 +
    '  Teil: TArtikel;'#10, '  Preis := Self.FPreise.Items[Artikel.Nummer];'#10'  Teil := Lager[''A1''];'#10 +
    '  Anzeigen(Preise[''B2''] * 2);'#10'  if Preise.ContainsKey(''X'') then'#10'    Preis := Preise[''Y''];'));
  Assert.AreEqual(4, Integer(Length(mFindings)));
  Assert.AreEqual('if not Self.FPreise.TryGetValue(Artikel.Nummer, Preis) then'#10'    Preis := 0',
    mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual('if not Lager.TryGetValue(''A1'', Teil) then'#10'    Teil := Default(TArtikel)',
    mFindings[1].Fixes[0].Edits[0].NewText);
  Assert.AreEqual(0, Integer(Length(mFindings[2].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[3].Fixes)));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDictionaryGetWithoutCheckRule.Create,
    Preisliste('', '  Preis := Preise[''A''];'), '{"rules": {"dictionary-get-without-check": "off"}}', 'U.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDictionaryGetWithoutCheckRule.Create,
    Preisliste('', '  Preis := Preise[''A''];'), '{"rules": {"dictionary-get-without-check": {"exclude": ' +
    '["Alt/*.pas"]}}}', 'Alt/U.pas'))));
end;

procedure TRtlConversionRulesTests.DictionaryGetSilentCases;
begin
  // ContainsKey davor, TryGetValue, Add, Schreiben, for in Keys, kein Dictionary.
  TRuleAssert.Silent(TDictionaryGetWithoutCheckRule.Create, Preisliste('  Namen: TStringList;'#10 +
    '  Werte: TArray<Double>;'#10, '  if Preise.ContainsKey(Artikel.Nummer) then'#10 +
    '    Preis := Preise[Artikel.Nummer];'#10'  if not Preise.ContainsKey(''A'') then'#10'    Exit;'#10 +
    '  Preis := Preise[''A''];'#10'  Preise.Add(''B'', 1);'#10'  Anzeigen(Preise[''B'']);'#10 +
    '  Preise[''C''] := 2;'#10'  Preis := Preise[''C''];'#10'  for var Name in Preise.Keys do'#10 +
    '    Anzeigen(Preise[Name]);'#10'  Preis := Werte[0];'#10'  Anzeigen(Namen[0]);'));
  // Schlüssel aus Keys bzw. aus den Paaren, Dictionary in der Routine gefüllt.
  TRuleAssert.Silent(TDictionaryGetWithoutCheckRule.Create, Preisliste('  Liste: TArray<string>;'#10 +
    '  Erster: string;'#10, '  Liste := Preise.Keys.ToArray;'#10'  for var I := 0 to High(Liste) do'#10 +
    '    Anzeigen(Preise[Liste[I]]);'#10'  for var Paar in Preise do'#10'    Erster := Paar.Key;'#10 +
    '  Preis := Preise[Erster];'#10'  FPreise.AddOrSetValue(''A'', 1);'#10'  Preis := FPreise[''B''];'));
  // An eine Routine übergeben, die es füllen kann; Merktabelle in Nachordnung, gefüllt im selben Durchlauf (#1109).
  TRuleAssert.Silent(TDictionaryGetWithoutCheckRule.Create, Preisliste('',
    '  Einlesen(Datei, Preise);'#10'  Preis := Preise[''A''];'));
  TRuleAssert.Silent(TDictionaryGetWithoutCheckRule.Create, Preisliste('',
    '  while Offen do'#10'  begin'#10'    if Fertig then'#10'      Preis := Preise[Artikel.Nummer];'#10 +
    '    Preise.AddOrSetValue(Artikel.Nummer, Preis);'#10'  end;'));
  // Gefüllt im äußeren Durchlauf, gelesen in einer inneren for-Schleife (#1109).
  TRuleAssert.Silent(TDictionaryGetWithoutCheckRule.Create, Preisliste('  I: Integer;'#10,
    '  while Offen do'#10'  begin'#10'    for I := 0 to 2 do'#10'      Anzeigen(Preise[Teile[I]]);'#10 +
    '    Preise.AddOrSetValue(Artikel.Nummer, Preis);'#10'  end;'));
  // Feld, das eine andere Methode der Unit füllt: Die Klasse sichert ihre Schlüssel selbst (#1109).
  TRuleAssert.Silent(TDictionaryGetWithoutCheckRule.Create, StringReplace(Preisliste('',
    '  Preis := FPreise[Artikel.Nummer];'), 'implementation'#10, 'implementation'#10 +
    'procedure TKasse.Merken(Artikel: TArtikel);'#10'begin'#10'  FPreise.Add(Artikel.Nummer, 1);'#10'end;'#10, []));
end;

procedure TRtlConversionRulesTests.DictionaryGetAliasInLargeUnit;
var
  mSource, mBody: string;
  mIndex: Integer;
  mFindings: TArray<TRuleFinding>;
begin
  // Viele Typen und Indexzugriffe (Header-Übersetzung): Der Alias hinter allen Typen wird gefunden, die
  // Typtabelle entsteht einmal je Datei statt je Zugriff (vorher quadratisch).
  mSource := 'unit U;'#10'interface'#10'type'#10;
  for mIndex := 0 to 1999 do
  begin
    mSource := mSource + Format('  T%d = record X: Integer; end;'#10, [mIndex]);
  end;
  mBody := '';
  for mIndex := 0 to 1999 do
  begin
    mBody := mBody + '  Anzeigen(FTabelle[0].X);'#10;
  end;
  mSource := mSource + '  TPreisMap = TDictionary<string, Double>;'#10'  TKasse = class'#10 +
    '    FTabelle: array of T5;'#10'    FPreise: TPreisMap;'#10'  end;'#10'implementation'#10 +
    'procedure TKasse.Buchen;'#10'var'#10'  Preis: Double;'#10'begin'#10 + mBody + '  Preis := FPreise[''A''];'#10 +
    'end;'#10'end.';
  mFindings := TRuleAssert.Findings(TDictionaryGetWithoutCheckRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('In TryGetValue umschreiben', mFindings[0].Fixes[0].Title);
  mSource := '';
  mBody := '';
end;

function Teilen(const ABody: string): string;
begin
  Result := 'unit Import;'#10'interface'#10'implementation'#10'procedure Zerlegen(const Zeile: string);'#10'var'#10 +
    '  Teile: TStringList;'#10'begin'#10'  Teile := TStringList.Create;'#10'  try'#10 + ABody +
    '  finally'#10'    Teile.Free;'#10'  end;'#10'end;'#10'end.';
end;

procedure TRtlConversionRulesTests.DelimitedTextIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
  mEdit: TTextEdit;
  mTree: TSyntaxTree;
begin
  mSource := Teilen('    Teile.Delimiter := '';'';'#10'    Teile.DelimitedText := Zeile;'#10);
  mFindings := TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('delimited-text-without-strict', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Ohne StrictDelimiter trennt DelimitedText auch an Leerzeichen: ''Max Muster'' wird zu zwei ' +
    'Einträgen.', mFindings[0].Message);
  Assert.AreEqual(10, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(10, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('StrictDelimiter := True; einfügen', mFindings[0].Fixes[0].Title);
  mEdit := mFindings[0].Fixes[0].Edits[0];
  mFixed := Copy(mSource, 1, Pos('    Teile.DelimitedText', mSource) + 3) + mEdit.NewText +
    Copy(mSource, Pos('    Teile.DelimitedText', mSource) + 4, MaxInt);
  Assert.AreEqual(Teilen('    Teile.Delimiter := '';'';'#10'    Teile.StrictDelimiter := True;'#10 +
    '    Teile.DelimitedText := Zeile;'#10), mFixed);
  mTree := TPascalParser.Parse(mFixed);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, mFixed);
end;

procedure TRtlConversionRulesTests.DelimitedTextVariants;
const
  cFeld =
    'unit Import;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TImport = class'#10 +
    '    FTeile: TStringList;'#10 +
    '    constructor Create;'#10 +
    '    procedure Lesen(const Zeile: string);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'constructor TImport.Create;'#10 +
    'begin'#10 +
    '  FTeile := TStringList.Create;'#10 +
    '  FTeile.StrictDelimiter := True;'#10 +
    'end;'#10 +
    'procedure TImport.Lesen(const Zeile: string);'#10 +
    'begin'#10 +
    '  Self.FTeile.Delimiter := #9;'#10 +
    '  Self.FTeile.DelimitedText := Zeile;'#10 +
    'end;'#10 +
    'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Feld: StrictDelimiter im Konstruktor genügt.
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, cFeld);
  mFindings := TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create,
    StringReplace(cFeld, '  FTeile.StrictDelimiter := True;'#10, '', []));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Self.FTeile.StrictDelimiter := True;'#10'  ', mFindings[0].Fixes[0].Edits[0].NewText);
  // Nach then keine Korrektur.
  mFindings := TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create,
    Teilen('    Teile.Delimiter := '';'';'#10'    if Zeile <> '''' then Teile.DelimitedText := Zeile;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TRtlConversionRulesTests.DelimitedTextSilentCases;
begin
  // Ohne eigenen Delimiter, mit StrictDelimiter := False (bewusst) oder beim Lesen.
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    Teile.DelimitedText := Zeile;'#10));
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    Teile.Delimiter := '';'';'#10 +
    '    Teile.StrictDelimiter := False;'#10'    Teile.DelimitedText := Zeile;'#10));
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    Teile.Delimiter := '';'';'#10 +
    '    Writeln(Teile.DelimitedText);'#10));
  // Delimiter einer anderen Liste.
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    Andere.Delimiter := '';'';'#10 +
    '    Teile.DelimitedText := Zeile;'#10));
  // Leerzeichen als Delimiter: Trennen an Leerzeichen ist gewollt.
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    Teile.Delimiter := '' '';'#10 +
    '    Teile.DelimitedText := Zeile;'#10));
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    Teile.Delimiter := #32;'#10 +
    '    Teile.DelimitedText := Zeile;'#10));
end;

procedure TRtlConversionRulesTests.DelimitedTextStrictFarAway;
const
  cSource =
    'unit Import;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure Zerlegen(const Zeile: string);'#10 +
    'var'#10 +
    '  Teile: TStringList;'#10 +
    '  Index: Integer;'#10 +
    'begin'#10 +
    '  Teile := TStringList.Create;'#10 +
    '  Teile.Delimiter := '';'';'#10 +
    '  Teile.StrictDelimiter := True;'#10 +
    '  try'#10 +
    '    for Index := 0 to 3 do'#10 +
    '    begin'#10 +
    '      if Index > 1 then'#10 +
    '      begin'#10 +
    '        Teile.Clear;'#10 +
    '      end;'#10 +
    '    end;'#10 +
    '    Teile.DelimitedText := Zeile;'#10 +
    '  finally'#10 +
    '    Teile.Free;'#10 +
    '  end;'#10 +
    'end;'#10 +
    'end.';
begin
  // Delimiter und StrictDelimiter gleich nach dem Create, DelimitedText weit danach: still.
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, cSource);
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, StringReplace(cSource, '  Teile := TStringList.Create;',
    '  Teile := TStringList.Create(True);', []));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create,
    StringReplace(cSource, '  Teile.StrictDelimiter := True;'#10, '', [])))));
end;

procedure TRtlConversionRulesTests.DelimitedTextStrictWithAndCast;
begin
  // StrictDelimiter in with Liste do bzw. über eine Typumwandlung.
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    with Teile do'#10'    begin'#10 +
    '      Delimiter := '';'';'#10'      StrictDelimiter := True;'#10'    end;'#10 +
    '    Teile.Delimiter := '','';'#10'    Teile.DelimitedText := Zeile;'#10));
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    Teile.Delimiter := '';'';'#10 +
    '    TStringList(Teile).StrictDelimiter := True;'#10'    Teile.DelimitedText := Zeile;'#10));
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, Teilen('    Teile.Delimiter := '';'';'#10 +
    '    (Teile as TStringList).StrictDelimiter := True;'#10'    Teile.DelimitedText := Zeile;'#10));
  // with einer anderen Liste bzw. eines Mitglieds der Liste zählt nicht.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create,
    Teilen('    with Andere do'#10'      StrictDelimiter := True;'#10'    Teile.Delimiter := '';'';'#10 +
    '    Teile.DelimitedText := Zeile;'#10)))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create,
    Teilen('    with Teile.Objects[0] as TStringList do'#10'      StrictDelimiter := True;'#10 +
    '    Teile.Delimiter := '';'';'#10'    Teile.DelimitedText := Zeile;'#10)))));
  // with-Block, der nur den Delimiter setzt.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create,
    Teilen('    with Teile do'#10'      Delimiter := '';'';'#10'    Teile.DelimitedText := Zeile;'#10)))));
end;

procedure TRtlConversionRulesTests.DelimitedTextUnknownOrigin;
const
  cParameter =
    'unit Import;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure Fuellen(Teile: TStrings; const Zeile: string);'#10 +
    'begin'#10 +
    '  Teile.Delimiter := '';'';'#10 +
    '  Teile.DelimitedText := Zeile;'#10 +
    'end;'#10 +
    'procedure Lesen(const Zeile: string);'#10 +
    'var'#10 +
    '  Liste: TStringList;'#10 +
    'begin'#10 +
    '  Liste := TStringList.Create;'#10 +
    '  Liste.StrictDelimiter := True;'#10 +
    '  Fuellen(Liste, Zeile);'#10 +
    '  Liste.Free;'#10 +
    'end;'#10 +
    'end.';
begin
  // Parameter: StrictDelimiter setzt der Aufrufer.
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, cParameter);
  // Liste aus einer Funktion: Die setzt StrictDelimiter.
  TRuleAssert.Silent(TDelimitedTextWithoutStrictRule.Create, StringReplace(Teilen('    Teile.Delimiter := '';'';'#10 +
    '    Teile.DelimitedText := Zeile;'#10), '  Teile := TStringList.Create;', '  Teile := NeueListe;', []));
end;

procedure TRtlConversionRulesTests.DelimitedTextOffAndExclude;
var
  mSource: string;
begin
  mSource := Teilen('    Teile.Delimiter := '';'';'#10'    Teile.DelimitedText := Zeile;'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create, mSource,
    '{"rules": {"delimited-text-without-strict": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TDelimitedTextWithoutStrictRule.Create, mSource,
    '{"rules": {"delimited-text-without-strict": {"exclude": ["Source/*.pas"]}}}', 'Source/Import.pas'))));
end;

function Auftrag(const AUses, AVars, ABody: string): string;
begin
  Result := 'unit Auftrag;'#10'interface'#10'type'#10'  TStatus = (stNeu, stOffen, stFertig, stStorniert);'#10 +
    '  TStufe = (sfEins = 1, sfZwei = 2);'#10'implementation'#10 + AUses +
    'procedure Laden(qry: TDataSet; Ini: TIniFile; var Status: TStatus; var Stufe: TStufe);'#10 + AVars +
    'begin'#10 + ABody + 'end;'#10'end.';
end;

procedure TRtlConversionRulesTests.UncheckedEnumCastIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mSource := Auftrag('uses System.SysUtils, Data.DB;'#10, '',
    '  Status := TStatus(qry.FieldByName(''Status'').AsInteger);'#10);
  mFindings := TRuleAssert.Findings(TUncheckedEnumCastRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('unchecked-enum-cast', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Wert aus der Datenbank ungeprüft nach TStatus umgewandelt; Werte außerhalb 0..3 ergeben keinen ' +
    'gültigen TStatus-Wert.', mFindings[0].Message);
  Assert.AreEqual(9, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(12, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('Prüfung mit InRange davorsetzen', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Auftrag('uses System.SysUtils, Data.DB, System.Math;'#10, 'var'#10'  Wert: Integer;'#10,
    '  Wert := qry.FieldByName(''Status'').AsInteger;'#10 +
    '  if not InRange(Wert, Ord(Low(TStatus)), Ord(High(TStatus))) then'#10 +
    '    raise EConvertError.CreateFmt(''Ungültiger Wert %d für TStatus'', [Wert]);'#10 +
    '  Status := TStatus(Wert);'#10), mFixed);
  mTree := TPascalParser.Parse(mFixed);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
  TRuleAssert.Silent(TUncheckedEnumCastRule.Create, mFixed);
end;

procedure TRtlConversionRulesTests.UncheckedEnumCastVariants;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Über eine Variable: Meldung ohne Korrektur.
  mFindings := TRuleAssert.Findings(TUncheckedEnumCastRule.Create, Auftrag('', 'var'#10'  N: Integer;'#10,
    '  N := Ini.ReadInteger(''Auftrag'', ''Status'', 0);'#10'  Status := TStatus(N);'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Wert aus der Registry bzw. INI-Datei ungeprüft nach TStatus umgewandelt; Werte außerhalb 0..3 ' +
    'ergeben keinen gültigen TStatus-Wert.', mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Eigene Ordinalwerte: Bereich über Low/High; in case ohne Korrektur.
  mFindings := TRuleAssert.Findings(TUncheckedEnumCastRule.Create, Auftrag('', '',
    '  case TStufe(StrToInt(Zeile)) of'#10'    sfEins: Exit;'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Wert aus einem Text ungeprüft nach TStufe umgewandelt; Werte außerhalb Ord(Low(TStufe))..' +
    'Ord(High(TStufe)) ergeben keinen gültigen TStufe-Wert.', mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Option sources: eigene Quellen.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TUncheckedEnumCastRule.Create,
    Auftrag('', '', '  Status := TStatus(qry.FieldByName(''Status'').AsInteger);'#10),
    '{"rules": {"unchecked-enum-cast": {"sources": ["LeseZahl"]}}}'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TUncheckedEnumCastRule.Create,
    Auftrag('', '', '  Status := TStatus(LeseZahl);'#10),
    '{"rules": {"unchecked-enum-cast": {"sources": ["LeseZahl"]}}}'))));
end;

procedure TRtlConversionRulesTests.UncheckedEnumCastSilentCases;
begin
  // Geprüfte Variable, EnsureRange, Konstanten, unbekannte Typen und Klassen-Casts.
  TRuleAssert.Silent(TUncheckedEnumCastRule.Create, Auftrag('', 'var'#10'  N: Integer;'#10,
    '  N := qry.FieldByName(''Status'').AsInteger;'#10 +
    '  if (N < 0) or (N > Ord(High(TStatus))) then Exit;'#10'  Status := TStatus(N);'#10 +
    '  Status := TStatus(EnsureRange(qry.FieldByName(''Status'').AsInteger, 0, 3));'#10 +
    '  Status := TStatus(2);'#10'  Status := TStatus(N + 1);'#10 +
    '  TUnbekannt(qry.FieldByName(''X'').AsInteger).Free;'#10 +
    '  TDataSet(qry.FieldByName(''X'').AsInteger).Close;'#10));
  Assert.AreEqual('aus der Datenbank', TUncheckedEnumCastRule.Origin('AsInteger'));
  Assert.AreEqual('von außen', TUncheckedEnumCastRule.Origin('LeseZahl'));
end;

procedure TRtlConversionRulesTests.UncheckedEnumCastOffAndExclude;
var
  mSource: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := Auftrag('', '', '  Status := TStatus(qry.FieldByName(''Status'').AsInteger);'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TUncheckedEnumCastRule.Create, mSource,
    '{"rules": {"unchecked-enum-cast": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TUncheckedEnumCastRule.Create, mSource,
    '{"rules": {"unchecked-enum-cast": {"exclude": ["Source/*.pas"]}}}', 'Source/Auftrag.pas'))));
  TConfigurationParser.Parse('{"rules": {"unchecked-enum-cast": {"sources": "LeseZahl"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
end;

function Starten(const AVars, ABody: string): string;
begin
  Result := 'unit Start;'#10'interface'#10'implementation'#10'uses Winapi.Windows;'#10'const'#10 +
    '  Editor = ''notepad.exe'';'#10'procedure Oeffnen(const Datei: string);'#10'var'#10 +
    '  SI: TStartupInfo;'#10'  PI: TProcessInformation;'#10 + AVars + 'begin'#10 + ABody + 'end;'#10'end.';
end;

procedure TRtlConversionRulesTests.CreateProcessIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mSource := Starten('', '  CreateProcess(nil, PChar(''notepad.exe '' + Datei), nil, nil, False, 0, nil, nil, SI, PI);'#10);
  mFindings := TRuleAssert.Findings(TCreateProcessReadonlyCommandLineRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('createprocess-readonly-commandline', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('CreateProcess schreibt in die Befehlszeile; ist der andere Teil leer, liefert die Verkettung ' +
    'das konstante Literal, das nicht beschreibbar ist.', mFindings[0].Message);
  Assert.AreEqual(11, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(27, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual('Befehlszeile in eine lokale Variable kopieren und UniqueString aufrufen', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Starten('  Befehl: string;'#10, '  Befehl := ''notepad.exe '' + Datei;'#10 +
    '  UniqueString(Befehl);'#10 +
    '  CreateProcess(nil, PChar(Befehl), nil, nil, False, 0, nil, nil, SI, PI);'#10), mFixed);
  mTree := TPascalParser.Parse(mFixed);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
  TRuleAssert.Silent(TCreateProcessReadonlyCommandLineRule.Create, mFixed);
end;

procedure TRtlConversionRulesTests.CreateProcessVariants;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Literal, Konstante, in if-Bedingung.
  mFindings := TRuleAssert.Findings(TCreateProcessReadonlyCommandLineRule.Create, Starten('',
    '  CreateProcess(nil, PChar(''notepad.exe''), nil, nil, False, 0, nil, nil, SI, PI);'#10 +
    '  if not CreateProcessW(nil, PWideChar(Editor), nil, nil, False, 0, nil, nil, SI, PI) then'#10 +
    '    RaiseLastOSError;'#10));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual('CreateProcess schreibt in die Befehlszeile; ein konstanter String ist nicht beschreibbar.',
    mFindings[0].Message);
  Assert.AreEqual(1, Integer(Length(mFindings[1].Fixes)));
  // Variable mit Literal: UniqueString davor.
  mSource := Starten('  Befehl: string;'#10, '  Befehl := Editor;'#10 +
    '  CreateProcess(nil, PChar(Befehl), nil, nil, False, 0, nil, nil, SI, PI);'#10);
  mFindings := TRuleAssert.Findings(TCreateProcessReadonlyCommandLineRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('CreateProcess schreibt in die Befehlszeile; Befehl kann auf einen konstanten String verweisen ' +
    'und ist ohne UniqueString nicht beschreibbar.', mFindings[0].Message);
  Assert.AreEqual(Starten('  Befehl: string;'#10, '  Befehl := Editor;'#10'  UniqueString(Befehl);'#10 +
    '  CreateProcess(nil, PChar(Befehl), nil, nil, False, 0, nil, nil, SI, PI);'#10),
    TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits));
  // Parameter: mittlere Konfidenz; CreateProcessAsUser an dritter Stelle.
  mFindings := TRuleAssert.Findings(TCreateProcessReadonlyCommandLineRule.Create, Starten('',
    '  CreateProcessAsUser(0, nil, PChar(Datei), nil, nil, False, 0, nil, nil, SI, PI);'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  // In einer Schleifenbedingung keine Korrektur.
  mFindings := TRuleAssert.Findings(TCreateProcessReadonlyCommandLineRule.Create, Starten('',
    '  while not CreateProcess(nil, PChar(''x''), nil, nil, False, 0, nil, nil, SI, PI) do Sleep(10);'#10));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TRtlConversionRulesTests.CreateProcessSilentCases;
begin
  // Beschreibbare Puffer: UniqueString, Funktionsergebnis, mehrteilige Verkettung, Ansi-Fassung, nil.
  TRuleAssert.Silent(TCreateProcessReadonlyCommandLineRule.Create, Starten('  Befehl: string;'#10,
    '  Befehl := Editor;'#10'  UniqueString(Befehl);'#10 +
    '  CreateProcess(nil, PChar(Befehl), nil, nil, False, 0, nil, nil, SI, PI);'#10 +
    '  CreateProcess(nil, PChar(Format(''%s %s'', [Editor, Datei])), nil, nil, False, 0, nil, nil, SI, PI);'#10 +
    '  CreateProcess(nil, PChar(''"'' + Datei + ''"''), nil, nil, False, 0, nil, nil, SI, PI);'#10 +
    '  CreateProcessA(nil, PAnsiChar(''notepad.exe''), nil, nil, False, 0, nil, nil, SI, PI);'#10 +
    '  CreateProcess(PChar(Editor), nil, nil, nil, False, 0, nil, nil, SI, PI);'#10 +
    '  ShellExecute(0, nil, PChar(Editor), nil, nil, 0);'#10));
  Assert.AreEqual(1, TCreateProcessReadonlyCommandLineRule.CommandLineIndex('CreateProcessW'));
  Assert.AreEqual(2, TCreateProcessReadonlyCommandLineRule.CommandLineIndex('CreateProcessAsUser'));
  Assert.AreEqual(-1, TCreateProcessReadonlyCommandLineRule.CommandLineIndex('CreateProcessA'));
end;

procedure TRtlConversionRulesTests.CreateProcessOffAndExclude;
var
  mSource: string;
begin
  mSource := Starten('', '  CreateProcess(nil, PChar(Editor), nil, nil, False, 0, nil, nil, SI, PI);'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCreateProcessReadonlyCommandLineRule.Create, mSource,
    '{"rules": {"createprocess-readonly-commandline": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TCreateProcessReadonlyCommandLineRule.Create, mSource,
    '{"rules": {"createprocess-readonly-commandline": {"exclude": ["Source/*.pas"]}}}', 'Source/Start.pas'))));
end;

function Export(const AVars, ABody: string): string; overload;
begin
  Result := 'unit Export;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'type'#10'  TExport = class'#10 +
    '  private'#10'    FBetrag: Double;'#10'    FZeile: string;'#10'  public'#10'    procedure Schreiben;'#10 +
    '  end;'#10'implementation'#10'procedure TExport.Schreiben;'#10 + AVars + 'begin'#10 + ABody + 'end;'#10'end.';
end;

/// <summary>Freie Prozedur mit uses AUses im implementation-Teil.</summary>
function Export(const AUses, AVars, ABody: string): string; overload;
begin
  Result := 'unit Export;'#10'interface'#10'implementation'#10 + AUses + 'procedure Schreiben(Betrag: Double);'#10 +
    AVars + 'begin'#10 + ABody + 'end;'#10'end.';
end;

procedure TRtlConversionRulesTests.GlobalFormatSettingsIssueExample;
var
  mSource, mFixed: string;
  mFindings: TArray<TRuleFinding>;
  mTree: TSyntaxTree;
begin
  mSource := Export('', '  FormatSettings.DecimalSeparator := ''.'';'#10'  FZeile := FloatToStr(FBetrag);'#10);
  mFindings := TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('global-formatsettings-modified', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual('Ändert den Dezimaltrenner für die ganze Anwendung und alle Threads; eine lokale ' +
    'TFormatSettings verwenden.', mFindings[0].Message);
  Assert.AreEqual(15, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('Lokale TFormatSettings anlegen und übergeben', mFindings[0].Fixes[0].Title);
  mFixed := TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits);
  Assert.AreEqual(Export('var'#10'  FS: TFormatSettings;'#10, '  FS := TFormatSettings.Invariant;'#10 +
    '  FZeile := FloatToStr(FBetrag, FS);'#10), mFixed);
  mTree := TPascalParser.Parse(mFixed);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)));
  finally
    mTree.Free;
  end;
  TRuleAssert.Silent(TGlobalFormatSettingsModifiedRule.Create, mFixed);
end;

procedure TRtlConversionRulesTests.GlobalFormatSettingsVariants;
const
  cFormular = 'unit Haupt;'#10'interface'#10'uses'#10'  System.SysUtils, Vcl.Forms;'#10'type'#10 +
    '  THaupt = class(TForm)'#10'    procedure FormCreate(Sender: TObject);'#10'  end;'#10'implementation'#10 +
    'procedure THaupt.FormCreate(Sender: TObject);'#10'begin'#10'  FormatSettings.ShortDateFormat := ''dd.mm.yyyy'';'#10 +
    'end;'#10'end.';
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
  mIndex: Integer;
begin
  // Veraltete globale Variable mit anderem Wert: Kopie der FormatSettings mit dem geänderten Feld.
  mSource := Export('uses SysUtils;'#10, 'var'#10'  Zeile: string;'#10, '  DecimalSeparator := '','';'#10 +
    '  Zeile := Format(''%.2f'', [Betrag]);'#10'  Zeile := Zeile + IntToStr(1);'#10);
  mFindings := TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Ändert den Dezimaltrenner für die ganze Anwendung und alle Threads; eine lokale ' +
    'TFormatSettings verwenden.', mFindings[0].Message);
  Assert.AreEqual(Export('uses SysUtils;'#10, 'var'#10'  Zeile: string;'#10'  FS: TFormatSettings;'#10,
    '  FS := FormatSettings;'#10'  FS.DecimalSeparator := '','';'#10'  Zeile := Format(''%.2f'', [Betrag], FS);'#10 +
    '  Zeile := Zeile + IntToStr(1);'#10), TTextChanges.Apply(mSource, mFindings[0].Fixes[0].Edits));
  // Mit Unit-Namen, ganze FormatSettings, Feld mit Index, Methode eines Formulars (TForm ist bekannt).
  mFindings := TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, Export('uses System.SysUtils;'#10, '',
    '  System.SysUtils.FormatSettings.ShortDateFormat := ''dd.mm.yyyy'';'#10 +
    '  FormatSettings := TFormatSettings.Create(''en-US'');'#10'  FormatSettings.ShortMonthNames[1] := ''Jan'';'#10));
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual('Ändert das kurze Datumsformat für die ganze Anwendung und alle Threads; eine lokale ' +
    'TFormatSettings verwenden.', mFindings[0].Message);
  Assert.Contains(mFindings[1].Message, 'Ändert alle Formateinstellungen');
  Assert.Contains(mFindings[2].Message, 'Ändert die kurzen Monatsnamen');
  // Mehrere Änderungen in der Routine (Zurücksetzen im finally) bzw. kein Aufruf danach: ohne Korrektur.
  for mIndex := 0 to High(mFindings) do
  begin
    Assert.AreEqual(0, Integer(Length(mFindings[mIndex].Fixes)));
  end;
  mFindings := TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, Export('uses System.SysUtils;'#10,
    'var'#10'  Alt: Char;'#10, '  Alt := FormatSettings.DecimalSeparator;'#10 +
    '  FormatSettings.DecimalSeparator := ''.'';'#10'  try'#10'    Writeln(FloatToStr(Betrag));'#10'  finally'#10 +
    '    FormatSettings.DecimalSeparator := Alt;'#10'  end;'#10));
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(0, Integer(Length(mFindings[1].Fixes)));
  mFindings := TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, cFormular);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  // Im initialization-Abschnitt.
  mFindings := TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, 'unit Start;'#10'interface'#10 +
    'implementation'#10'uses System.SysUtils;'#10'initialization'#10'  FormatSettings.DecimalSeparator := ''.'';'#10 +
    'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('das Listentrennzeichen', TGlobalFormatSettingsModifiedRule.Subject('ListSeparator'));
  Assert.AreEqual('die Formateinstellung NormalizedLocaleName',
    TGlobalFormatSettingsModifiedRule.Subject('NormalizedLocaleName'));
end;

procedure TRtlConversionRulesTests.GlobalFormatSettingsSilentCases;
const
  cEigene = 'unit Eigene;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'type'#10'  TZahlFeld = class'#10 +
    '  private'#10'    DecimalSeparator: Char;'#10'    procedure Setzen;'#10'  end;'#10 +
    '  TFremd = class(TCustomMaskEdit)'#10'    procedure Setzen;'#10'  end;'#10'implementation'#10 +
    'procedure TZahlFeld.Setzen;'#10'begin'#10'  DecimalSeparator := ''.'';'#10'end;'#10 +
    'procedure TFremd.Setzen;'#10'begin'#10'  DecimalSeparator := ''.'';'#10 +
    '  FormatSettings.DecimalSeparator := ''.'';'#10'end;'#10'end.';
begin
  // Lokale Namen verdecken die globale Variable; Lesen ist erlaubt.
  TRuleAssert.Silent(TGlobalFormatSettingsModifiedRule.Create, Export('uses System.SysUtils;'#10,
    'var'#10'  FormatSettings, FS: TFormatSettings;'#10'  DecimalSeparator: Char;'#10,
    '  FormatSettings.DecimalSeparator := ''.'';'#10'  FS.DecimalSeparator := ''.'';'#10 +
    '  DecimalSeparator := System.SysUtils.FormatSettings.DecimalSeparator;'#10));
  // Feld der eigenen Klasse; unbekannter Vorfahr kann gleichnamige Mitglieder haben.
  TRuleAssert.Silent(TGlobalFormatSettingsModifiedRule.Create, cEigene);
  // Ohne System.SysUtils in uses ist es nicht die globale Variable; in with unklar.
  TRuleAssert.Silent(TGlobalFormatSettingsModifiedRule.Create, Export('', '',
    '  FormatSettings.DecimalSeparator := ''.'';'#10));
  TRuleAssert.Silent(TGlobalFormatSettingsModifiedRule.Create, Export('uses System.SysUtils;'#10, '',
    '  with Feld do'#10'    DecimalSeparator := ''.'';'#10));
end;

procedure TRtlConversionRulesTests.GlobalFormatSettingsOptions;
const
  cProgramm = 'program Start;'#10'uses'#10'  System.SysUtils;'#10'begin'#10 +
    '  FormatSettings.DecimalSeparator := ''.'';'#10'end.';
var
  mSource: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := Export('', '  FormatSettings.DecimalSeparator := ''.'';'#10);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, mSource,
    '{"rules": {"global-formatsettings-modified": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, mSource,
    '{"rules": {"global-formatsettings-modified": {"exclude": ["Source/*.pas"]}}}', 'Source/Export.pas'))));
  // allowInProgram gilt nur für die .dpr.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, cProgramm))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, cProgramm,
    '{"rules": {"global-formatsettings-modified": {"allowInProgram": true}}}', 'Start.dpr'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TGlobalFormatSettingsModifiedRule.Create, mSource,
    '{"rules": {"global-formatsettings-modified": {"allowInProgram": true}}}', 'Export.pas'))));
  TConfigurationParser.Parse('{"rules": {"global-formatsettings-modified": {"allowInProgram": "ja"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  TConfigurationParser.Parse('{"rules": {"global-formatsettings-modified": {"allowInProgram": true}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;

procedure TRtlTypePatternRulesTests.InheritedMoveIsNoRawMemory;
begin
  TRuleAssert.Silent(TManagedTypeRawMemoryRule.Create, WithTypes(cAdresse, '  A, B: TAdresse;',
    '  inherited Move(A, B, SizeOf(TAdresse));'));
end;

procedure TRtlTypePatternRulesTests.FormatPictureFromConstant;
const
  cSource = 'unit U;'#10'interface'#10'implementation'#10'uses'#10'  System.SysUtils;'#10'const'#10 +
    '  cMaske: string = %s;'#10'function Zeit(D: TDateTime): string;'#10'const'#10'  cBild = %s;'#10'begin'#10 +
    '  Result := FormatDateTime(cBild, D);'#10'  Result := FormatDateTime(cMaske, D);'#10'end;'#10'end.';
begin
  TRuleAssert.Silent(TFormatWithoutSettingsRule.Create, Format(cSource, ['''hh":"nn''', '''yyyy"-"mm''']));
  Assert.AreEqual(2, Integer(Length(TRuleAssert.Findings(TFormatWithoutSettingsRule.Create,
    Format(cSource, ['''hh:nn''', '''dd/mm'''])))));
end;

initialization
  TDUnitX.RegisterTestFixture(TRtlTypePatternRulesTests);
  TDUnitX.RegisterTestFixture(TRtlConversionRulesTests);

end.
