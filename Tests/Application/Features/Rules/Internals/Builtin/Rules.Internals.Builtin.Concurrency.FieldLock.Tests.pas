unit Rules.Internals.Builtin.Concurrency.FieldLock.Tests;

// Tests für field-lock-inconsistent (#3920): Feld an zwei Stellen unter einer Sperre und einmal ohne geschrieben,
// die Sperrarten samt try/finally, Mindestzahl, Konstruktor und Destruktor, "lock-free:", private Methoden, die nur
// unter der Sperre aufgerufen werden, sowie Gegenbeispiele; weitere Sperrpaare über die Option lockPairs und
// ungeschützte Lesestellen von Feldern mit Referenztyp, auch in Methoden, die nur (über weitere Methoden) unter der
// Sperre aufgerufen werden.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFieldLockInconsistentRuleTests = class
  public
    [Test]
    procedure IssueExampleReports;
    [Test]
    procedure AllWritesLockedIsSilent;
    [Test]
    procedure SingleLockedWriteIsSilent;
    [Test]
    procedure LockKinds;
    [Test]
    procedure LockInsideTryAndReleaseInFinally;
    [Test]
    procedure WriteAfterReleaseReports;
    [Test]
    procedure LifetimeMethodsAreIgnored;
    [Test]
    procedure LockFreeCommentSilences;
    [Test]
    procedure PrivateMethodCalledUnderLockCountsAsLocked;
    [Test]
    procedure PublicOrUnlockedCalledMethodReports;
    [Test]
    procedure LocalVariableAndAnonymousMethodAreSilent;
    [Test]
    procedure TryEnterWithExitCountsAsLocked;
    [Test]
    procedure ConfiguredLockPairCounts;
    [Test]
    procedure ConfiguredLockPairAsRoutine;
    [Test]
    procedure InvalidLockPairsAreReported;
    [Test]
    procedure UnguardedReadOfReferenceFieldReports;
    [Test]
    procedure UnguardedReadOfDeclaredClassReports;
    [Test]
    procedure UnguardedReadOfValueFieldIsSilent;
    [Test]
    procedure ReadInUnguardedWriteReportsOnce;
    [Test]
    procedure GuardedReadAndLockFreeReadAreSilent;
    [Test]
    procedure ReadInMethodsCalledOnlyUnderLockIsSilent;
    [Test]
    procedure ReadInMethodAlsoCalledWithoutLockReports;
    /// <summary>SetLength, Include, Exclude, FreeAndNil, Insert und Delete ändern das Feld wie eine Zuweisung.
    /// </summary>
    [Test]
    procedure IntrinsicsThatChangeTheFieldAreWrites;
    /// <summary>Eine eigene Methode Delete oder Insert ändert ihr Argument nicht.</summary>
    [Test]
    procedure OwnMethodsNamedLikeIntrinsicsAreNoWrites;
    /// <summary>Nach dem Lösen einer inneren Sperre gilt die äußere weiter, mit und ohne try.</summary>
    [Test]
    procedure InnerLockKeepsTheOuterLock;
    /// <summary>Eine Stelle unter zwei Sperren zählt für beide; ohne jede Sperre wird weiter gemeldet.</summary>
    [Test]
    procedure WriteUnderTwoLocksCountsForBoth;
    /// <summary>Sperren in repeat … until und im else eines case gelten; nach der Freigabe dort nicht mehr.</summary>
    [Test]
    procedure LockInRepeatAndCaseElse;
    /// <summary>"if X.TryEnter then …" schützt den then-Teil.</summary>
    [Test]
    procedure TryEnterGuardsTheThenBranch;
    /// <summary>else-Teil, Anweisung danach und eine mit or verknüpfte Bedingung sind nicht geschützt.</summary>
    [Test]
    procedure TryEnterGuardsNothingElse;
    /// <summary>Private Methoden, die nur Konstruktor oder Destruktor aufrufen, auch über weitere.</summary>
    [Test]
    procedure PrivateMethodOnlyCalledByLifetimeMethodsIsSilent;
    /// <summary>Weitere Wege in die Methode: Aufruf ohne Sperre, Ereignis, anonyme Methode, Property, öffentliche
    /// Überladung.</summary>
    [Test]
    procedure PrivateMethodReachableAfterConstructionReports;
    /// <summary>Ein Aufruf im Konstruktor nimmt einer sonst gesperrt aufgerufenen Methode die Sperre nicht.</summary>
    [Test]
    procedure LifetimeCallKeepsTheInheritedLock;
    /// <summary>Aufrufe aus lokalen Routinen: Die einer gewöhnlichen Methode laufen nach dem Erzeugen, die des
    /// Konstruktors gehören zu ihm. An einer geerbten Sperre ändern sie nichts.</summary>
    [Test]
    procedure CallsInLocalRoutinesCount;
    /// <summary>Ein im Konstruktor gestarteter Thread hält die Sperre nicht, unter der eine andere Methode aufruft.
    /// </summary>
    [Test]
    procedure ThreadStartedInConstructorBreaksTheInheritedLock;
    /// <summary>Selbstaufrufe entscheiden nichts, der Aufruf von außen schon.</summary>
    [Test]
    procedure RecursivePrivateMethodInheritsTheLock;
    /// <summary>Große Klassen: ohne Sperre endet die Regel sofort, mit Sperre schlägt sie Felder und Methoden nach.
    /// </summary>
    [Test]
    [Category('Benchmark')]
    procedure LargeClassStaysCheap;
    /// <summary>Canvas.Lock schützt das Gerät der Zeichenfläche, keine Felder der Klasse.</summary>
    [Test]
    procedure CanvasLockGuardsNoField;
    /// <summary>#4621: Ein Setter hinter einer öffentlichen Property erbt keine Sperre.</summary>
    [Test]
    procedure PublicPropertySetterInheritsNoLock;
    /// <summary>#4335: Ein Parameter der Methode verdeckt das Feld, der einer anonymen Methode darin nicht.</summary>
    [Test]
    procedure ParameterHidesTheField;
    /// <summary>#4335: Methoden, die nur X.Enter bzw. X.Leave aufrufen, sperren X; auch mit TMonitor und über Self.
    /// </summary>
    [Test]
    procedure OwnLockMethodsCountAsTheirLock;
    /// <summary>#4335: Ohne diese Form ist Lock ohne Empfänger dasselbe wie Self.Lock, auch aus lockPairs.</summary>
    [Test]
    procedure BareLockCallCountsLikeSelf;
    /// <summary>#4335: Eine öffentliche Überladung erbt die Sperre der Aufrufer nicht.</summary>
    [Test]
    procedure PublicOverloadInheritsNoLock;
    /// <summary>#4335: Methoden verschachtelter Klassen gehören zu ihrer Klasse, auch bei gleichem Namen.</summary>
    [Test]
    procedure NestedClassIsChecked;
    /// <summary>#4354: message, override und Umsetzungen eines Interfaces ruft auch jemand außerhalb der Klasse.
    /// </summary>
    [Test]
    procedure MethodsCalledFromOutsideAreReachable;
    /// <summary>#4354: Interfaces aus anderen Units findet die Regel über den Index, auch über Vorfahren.</summary>
    [Test]
    procedure InterfaceOfOtherUnitMakesReachable;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Rules.Internals.Builtin.Concurrency.FieldLock,
  Atlas.Tests.Benchmark,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Severity.Contract;

const
  // Experimentell (nur Profil strict): eingeschaltet über die Konfiguration.
  cOn = '{"rules": {"field-lock-inconsistent": "warning"}}';

function Count(const ASource: string): Integer;
begin
  Result := Length(TRuleAssert.Findings(TFieldLockInconsistentRule.Create, ASource, cOn));
end;

function CacheUnit(const AMembers, AMethods: string): string;
begin
  Result := 'unit U;'#10'interface'#10'type'#10'  TCache = class'#10'  private'#10'    FLock: TObject;'#10 +
    '    FCount: Integer;'#10 + AMembers + '  public'#10'    procedure Add;'#10'    procedure Remove;'#10 +
    '    procedure Reset;'#10'  end;'#10'implementation'#10 + AMethods + 'end.';
end;

const
  // Zusammengesetzt: Die Aufbereitung für FPC kürzt "System.TMonitor" im Quelltext zu "TMonitor".
  cMonitor = 'System' + '.TMonitor';

function Locked(const AMethod, AStatement: string): string;
begin
  Result := 'procedure TCache.' + AMethod + ';'#10'begin'#10'  ' + cMonitor + '.Enter(FLock);'#10 +
    '  try'#10'    ' + AStatement + #10'  finally'#10'    ' + cMonitor + '.Exit(FLock);'#10'  end;'#10'end;'#10;
end;

function Plain(const AMethod, AStatement: string): string;
begin
  Result := 'procedure TCache.' + AMethod + ';'#10'begin'#10'  ' + AStatement + #10'end;'#10;
end;

function GuardedTwice: string;
begin
  Result := Locked('Add', 'Inc(FCount);') + Locked('Remove', 'Dec(FCount);');
end;

{ TFieldLockInconsistentRuleTests }

procedure TFieldLockInconsistentRuleTests.IssueExampleReports;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFieldLockInconsistentRule.Create,
    CacheUnit('', GuardedTwice + Plain('Reset', 'FCount := 0;')), cOn);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TFieldLockInconsistentRule.Create,
    CacheUnit('', GuardedTwice + Plain('Reset', 'FCount := 0;'))))), 'Standard aus');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('field-lock-inconsistent', mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('FCount wird an 2 Stellen unter FLock geschrieben (Add, Remove), hier ohne Sperre. Andere ' +
    'Threads können den Wert gleichzeitig ändern.', mFindings[0].Message);
  Assert.AreEqual(33, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
end;

procedure TFieldLockInconsistentRuleTests.AllWritesLockedIsSilent;
begin
  Assert.AreEqual(0, Count(CacheUnit('', GuardedTwice + Locked('Reset', 'FCount := 0;'))));
end;

procedure TFieldLockInconsistentRuleTests.SingleLockedWriteIsSilent;
begin
  // Mindestens zwei geschützte Stellen: eine einzelne kann Zufall sein.
  Assert.AreEqual(0, Count(CacheUnit('', Locked('Add', 'Inc(FCount);') + Plain('Remove', 'Dec(FCount);') +
    Plain('Reset', 'FCount := 0;'))));
end;

procedure TFieldLockInconsistentRuleTests.LockKinds;
const
  cPairs: array[0..5, 0..1] of string = (('FLock.Enter;', 'FLock.Leave;'), ('FLock.Acquire;', 'FLock.Release;'),
    ('FLock.BeginWrite;', 'FLock.EndWrite;'), ('FLock.Enter;', 'FLock.Exit;'),
    ('EnterCriticalSection(FLock);', 'LeaveCriticalSection(FLock);'), ('TMonitor.Enter(Self.FLock);',
    'TMonitor.Exit(Self.FLock);'));
var
  mIndex: Integer;
  mMethods: string;
begin
  for mIndex := Low(cPairs) to High(cPairs) do
  begin
    mMethods := 'procedure TCache.Add;'#10'begin'#10'  ' + cPairs[mIndex, 0] + #10'  try'#10'    Inc(FCount);'#10 +
      '  finally'#10'    ' + cPairs[mIndex, 1] + #10'  end;'#10'end;'#10 +
      'procedure TCache.Remove;'#10'begin'#10'  ' + cPairs[mIndex, 0] + #10'  Self.FCount := FCount - 1;'#10'  ' +
      cPairs[mIndex, 1] + #10'end;'#10 + Plain('Reset', 'FCount := 0;');
    Assert.AreEqual(1, Count(CacheUnit('', mMethods)),
      cPairs[mIndex, 0]);
  end;
end;

procedure TFieldLockInconsistentRuleTests.LockInsideTryAndReleaseInFinally;
const
  cInside = 'procedure TCache.Add;'#10'begin'#10'  try'#10'    FLock.Acquire;'#10'    Inc(FCount);'#10 +
    '  finally'#10'    FLock.Release;'#10'  end;'#10'end;'#10;
begin
  Assert.AreEqual(1, Count(CacheUnit('', cInside + Locked('Remove', 'Dec(FCount);') +
    Plain('Reset', 'FCount := 0;'))));
end;

procedure TFieldLockInconsistentRuleTests.WriteAfterReleaseReports;
const
  cAfter = 'procedure TCache.Reset;'#10'begin'#10'  TMonitor.Enter(FLock);'#10'  try'#10 +
    '    Inc(FCount);'#10'  finally'#10'    TMonitor.Exit(FLock);'#10'  end;'#10'  FCount := 0;'#10'end;'#10;
begin
  Assert.AreEqual(1, Count(CacheUnit('', GuardedTwice + cAfter)));
end;

procedure TFieldLockInconsistentRuleTests.LifetimeMethodsAreIgnored;
const
  cMembers = '    constructor Create;'#10'    destructor Destroy; override;'#10 +
    '    procedure AfterConstruction; override;'#10;
  cLifetime = 'constructor TCache.Create;'#10'begin'#10'  FCount := 0;'#10'end;'#10 +
    'destructor TCache.Destroy;'#10'begin'#10'  FCount := 0;'#10'end;'#10 +
    'procedure TCache.AfterConstruction;'#10'begin'#10'  FCount := 1;'#10'end;'#10;
begin
  Assert.AreEqual(0, Count(CacheUnit(cMembers, GuardedTwice + cLifetime)));
end;

procedure TFieldLockInconsistentRuleTests.LockFreeCommentSilences;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TCache = class'#10'  private'#10'    FLock: TObject;'#10 +
    '    FCount: Integer; // lock-free: nur Hauptthread'#10'  public'#10'    procedure Add;'#10 +
    '    procedure Remove;'#10'    procedure Reset;'#10'  end;'#10'implementation'#10;
begin
  Assert.AreEqual(0, Count(cSource + GuardedTwice + Plain('Reset', 'FCount := 0;') +
    'end.'));
end;

procedure TFieldLockInconsistentRuleTests.PrivateMethodCalledUnderLockCountsAsLocked;
const
  cMembers = '    procedure DoReset;'#10;
  cMethods = 'procedure TCache.DoReset;'#10'begin'#10'  FCount := 0;'#10'end;'#10;
begin
  Assert.AreEqual(0, Count(CacheUnit(cMembers, GuardedTwice + Locked('Reset', 'DoReset;') +
    cMethods)));
  Assert.AreEqual(0, Count(CacheUnit(cMembers, GuardedTwice +
    Locked('Reset', 'Self.DoReset();') + cMethods)));
end;

procedure TFieldLockInconsistentRuleTests.PublicOrUnlockedCalledMethodReports;
const
  cPrivate = '    procedure DoReset;'#10;
  cPublic = '  public'#10'    procedure DoReset;'#10;
  cMethods = 'procedure TCache.DoReset;'#10'begin'#10'  FCount := 0;'#10'end;'#10;
begin
  // Ein Aufruf ohne Sperre genügt, ebenso eine öffentliche Methode (Aufrufer außerhalb der Klasse).
  Assert.AreEqual(1, Count(CacheUnit(cPrivate, GuardedTwice + Locked('Reset', 'DoReset;') +
    Plain('Clear', 'DoReset;') + cMethods)));
  Assert.AreEqual(1, Count(CacheUnit(cPublic, GuardedTwice + Locked('Reset', 'DoReset;') +
    cMethods)));
end;

procedure TFieldLockInconsistentRuleTests.LocalVariableAndAnonymousMethodAreSilent;
const
  cLocal = 'procedure TCache.Reset;'#10'var'#10'  FCount: Integer;'#10'begin'#10'  FCount := 0;'#10'end;'#10;
  cAnonymous = 'procedure TCache.Reset;'#10'begin'#10 +
    '  Run(procedure begin FCount := 0; end);'#10'end;'#10;
begin
  Assert.AreEqual(0, Count(CacheUnit('', GuardedTwice + cLocal)));
  Assert.AreEqual(0, Count(CacheUnit('', GuardedTwice + cAnonymous)));
end;

procedure TFieldLockInconsistentRuleTests.TryEnterWithExitCountsAsLocked;
const
  // Fehlalarm aus dem Lauf über Atlas (UsesService): Sperre über "if not TryEnter then Exit".
  cTry = 'procedure TCache.Reset;'#10'begin'#10'  if not TMonitor.TryEnter(FLock) then'#10'  begin'#10 +
    '    Exit;'#10'  end;'#10'  try'#10'    if FCount > 0 then'#10'      FCount := 0;'#10'  finally'#10 +
    '    TMonitor.Exit(FLock);'#10'  end;'#10'end;'#10;
begin
  Assert.AreEqual(0, Count(CacheUnit('', GuardedTwice + cTry)));
end;

procedure TFieldLockInconsistentRuleTests.ConfiguredLockPairCounts;
const
  cPairs = '{"rules": {"field-lock-inconsistent": {"severity": "warning", "lockPairs": [["Grab", "Drop"]]}}}';
var
  mSource: string;
begin
  mSource := CacheUnit('', 'procedure TCache.Add;'#10'begin'#10'  FLock.Grab;'#10'  try'#10'    Inc(FCount);'#10 +
    '  finally'#10'    FLock.Drop;'#10'  end;'#10'end;'#10 + 'procedure TCache.Remove;'#10'begin'#10 +
    '  FLock.Grab;'#10'  Dec(FCount);'#10'  FLock.Drop;'#10'end;'#10 + Plain('Reset', 'FCount := 0;'));
  // Ohne die Option ist Grab keine Sperre: keine zwei geschützten Stellen.
  Assert.AreEqual(0, Count(mSource));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TFieldLockInconsistentRule.Create, mSource, cPairs))));
end;

procedure TFieldLockInconsistentRuleTests.ConfiguredLockPairAsRoutine;
const
  cPairs = '{"rules": {"field-lock-inconsistent": {"severity": "warning", "lockPairs": [["EnterGuard", ' +
    '"LeaveGuard"]]}}}';
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Hilfsroutine mit der Sperre als Argument, wie EnterCriticalSection.
  mSource := CacheUnit('', 'procedure TCache.Add;'#10'begin'#10'  EnterGuard(FLock);'#10'  Inc(FCount);'#10 +
    '  LeaveGuard(FLock);'#10'end;'#10 + 'procedure TCache.Remove;'#10'begin'#10'  EnterGuard(FLock);'#10 +
    '  Dec(FCount);'#10'  LeaveGuard(FLock);'#10'end;'#10 + Plain('Reset', 'FCount := 0;'));
  mFindings := TRuleAssert.Findings(TFieldLockInconsistentRule.Create, mSource, cPairs);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'unter FLock');
end;

procedure TFieldLockInconsistentRuleTests.InvalidLockPairsAreReported;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  TConfigurationParser.Parse('{"rules": {"field-lock-inconsistent": {"lockPairs": [["Grab"]]}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"lockPairs" muss eine Liste von Paaren ["Sperren", "Freigeben"] sein', mIssues[0].Message);
  TConfigurationParser.Parse('{"rules": {"field-lock-inconsistent": {"lockPairs": "Grab"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  TConfigurationParser.Parse('{"rules": {"field-lock-inconsistent": {"lockPairs": [["Grab", "Drop"]]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;

function ItemsUnit(const AFieldType, AMethods: string): string;
begin
  Result := CacheUnit('    FItems: ' + AFieldType + ';'#10, Locked('Add', 'FItems := Combine(FItems);') +
    Locked('Remove', 'FItems := nil;') + AMethods);
end;

procedure TFieldLockInconsistentRuleTests.UnguardedReadOfReferenceFieldReports;
var
  mFindings: TArray<TRuleFinding>;
  mType: string;
begin
  for mType in TArray<string>.Create('TArray<string>', 'IItems', 'string', 'TList<Integer>') do
  begin
    mFindings := TRuleAssert.Findings(TFieldLockInconsistentRule.Create,
      ItemsUnit(mType, Plain('Reset', 'Show(FItems);')), cOn);
    Assert.AreEqual(1, Integer(Length(mFindings)), mType);
  end;
  Assert.AreEqual('FItems wird an 2 Stellen unter FLock geschrieben (Add, Remove), hier ohne Sperre gelesen. Ein ' +
    'anderer Thread kann den Wert gleichzeitig ersetzen oder freigeben.', mFindings[0].Message);
  Assert.AreEqual(34, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(7, mFindings[0].Range.StartPos.Character);
  // Auch als Empfänger und über Self.
  Assert.AreEqual(1, Count(ItemsUnit('TList<Integer>', Plain('Reset', 'Self.FItems.Clear;'))));
end;

procedure TFieldLockInconsistentRuleTests.UnguardedReadOfDeclaredClassReports;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TItem = class'#10'  end;'#10'  TRec = record'#10'  end;'#10 +
    '  TCache = class'#10'  private'#10'    FLock: TObject;'#10'    FCount: Integer;'#10'    FItems: %s;'#10 +
    '  public'#10'    procedure Add;'#10'    procedure Remove;'#10'    procedure Reset;'#10'  end;'#10 +
    'implementation'#10;
var
  mMethods: string;
begin
  mMethods := Locked('Add', 'FItems := Combine(FItems);') + Locked('Remove', 'FItems := Default(TItem);') +
    Plain('Reset', 'Show(FItems);') + 'end.';
  Assert.AreEqual(1, Count(Format(cSource, ['TItem']) + mMethods), 'Klasse der Unit');
  Assert.AreEqual(0, Count(Format(cSource, ['TRec']) + mMethods), 'Record der Unit');
end;

procedure TFieldLockInconsistentRuleTests.UnguardedReadOfValueFieldIsSilent;
begin
  // Werttypen und unbekannte Typen: nur ungeschützte Schreibstellen zählen.
  Assert.AreEqual(0, Count(CacheUnit('', GuardedTwice + Plain('Reset', 'Show(FCount);'))));
  Assert.AreEqual(0, Count(ItemsUnit('TPoint', Plain('Reset', 'Show(FItems);'))));
end;

procedure TFieldLockInconsistentRuleTests.ReadInUnguardedWriteReportsOnce;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFieldLockInconsistentRule.Create,
    ItemsUnit('TArray<string>', Plain('Reset', 'FItems := Combine(FItems);')), cOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'hier ohne Sperre. Andere');
end;

procedure TFieldLockInconsistentRuleTests.GuardedReadAndLockFreeReadAreSilent;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TCache = class'#10'  private'#10'    FLock: TObject;'#10 +
    '    FCount: Integer;'#10'    FItems: TArray<string>; // lock-free: nur Hauptthread'#10'  public'#10 +
    '    procedure Add;'#10'    procedure Remove;'#10'    procedure Reset;'#10'  end;'#10'implementation'#10;
begin
  Assert.AreEqual(0, Count(ItemsUnit('TArray<string>', Locked('Reset', 'Show(FItems);'))));
  Assert.AreEqual(0, Count(cSource + Locked('Add', 'FItems := Combine(FItems);') +
    Locked('Remove', 'FItems := nil;') + Plain('Reset', 'Show(FItems);') + 'end.'));
end;

const
  // Fehlalarm aus Atlas.Plugin.Diagnostics.Guard (TAtlasRotatingLog): Add ruft unter FLock die Funktion AppendLine im
  // Ausdruck auf, AppendLine im try die Methode WriteLocked, die FItems liest.
  cChainMembers = '    function AppendLine(const A: string): string;'#10'    procedure WriteLocked;'#10;
  cChainMethods = 'function TCache.AppendLine(const A: string): string;'#10'begin'#10'  try'#10 +
    '    Self.WriteLocked;'#10'  finally'#10'    Result := A;'#10'  end;'#10'end;'#10 +
    'procedure TCache.WriteLocked;'#10'begin'#10'  Show(FItems);'#10'end;'#10;

function ChainUnit(const AVisibility, AMethods: string): string;
begin
  Result := CacheUnit('    FItems: TArray<string>;'#10 + AVisibility + cChainMembers,
    Locked('Add', 'FItems := Combine(FItems);') + Locked('Remove', 'FItems := nil;') +
    Locked('Reset', 'Show(AppendLine(''x''));') + cChainMethods + AMethods);
end;

procedure TFieldLockInconsistentRuleTests.ReadInMethodsCalledOnlyUnderLockIsSilent;
begin
  Assert.AreEqual(0, Count(ChainUnit('', '')), 'private');
  Assert.AreEqual(0, Count(ChainUnit('  protected'#10, '')), 'protected');
end;

procedure TFieldLockInconsistentRuleTests.ReadInMethodAlsoCalledWithoutLockReports;
begin
  // Ein einziger Aufruf ohne Sperre genügt, auch über die Kette, aus einer anonymen Methode oder öffentlich.
  Assert.AreEqual(1, Count(ChainUnit('', Plain('Clear', 'Show(AppendLine(''y''));'))), 'Kette');
  Assert.AreEqual(1, Count(ChainUnit('', Plain('Clear', 'WriteLocked;'))), 'direkt');
  Assert.AreEqual(1, Count(ChainUnit('', Locked('Clear', 'Run(procedure begin WriteLocked; end);'))), 'anonym');
  Assert.AreEqual(1, Count(ChainUnit('  public'#10, '')), 'public');
end;

procedure TFieldLockInconsistentRuleTests.IntrinsicsThatChangeTheFieldAreWrites;

  function MessageOf(const AType, AStatement: string): string;
  var
    mFindings: TArray<TRuleFinding>;
  begin
    mFindings := TRuleAssert.Findings(TFieldLockInconsistentRule.Create, CacheUnit('    FItem: ' + AType + ';'#10,
      Locked('Add', AStatement) + Locked('Remove', AStatement) + Plain('Reset', AStatement)), cOn);
    Assert.AreEqual(1, Integer(Length(mFindings)), AStatement);
    Result := mFindings[0].Message;
  end;

const
  // Als Schreibstelle gemeldet, nicht als Lesestelle.
  cWritten = 'FItem wird an 2 Stellen unter FLock geschrieben (Add, Remove), hier ohne Sperre. Andere';
begin
  Assert.StartsWith(cWritten, MessageOf('TArray<string>', 'SetLength(FItem, 5);'));
  Assert.StartsWith(cWritten, MessageOf('TStates', 'Include(FItem, stA);'));
  Assert.StartsWith(cWritten, MessageOf('TStates', 'Exclude(FItem, stA);'));
  Assert.StartsWith(cWritten, MessageOf('TStringList', 'FreeAndNil(FItem);'));
  Assert.StartsWith(cWritten, MessageOf('string', 'Insert(''x'', FItem, 1);'));
  Assert.StartsWith(cWritten, MessageOf('string', 'Delete(FItem, 1, 1);'));
end;

procedure TFieldLockInconsistentRuleTests.OwnMethodsNamedLikeIntrinsicsAreNoWrites;
const
  cMembers = '    FIndex: Integer;'#10;
  cOwn = '    procedure Exclude(AIndex, AKind: Integer);'#10;
begin
  // Listenklassen: Delete(Index) und Insert(Index, Eintrag) sind Methoden (auch geerbte), nicht die der System-Unit.
  Assert.AreEqual(0, Count(CacheUnit(cMembers, Locked('Add', 'FIndex := 1;') + Locked('Remove', 'FIndex := 2;') +
    Plain('Reset', 'Delete(FIndex); Insert(0, FIndex);'))), 'Anzahl der Argumente');
  Assert.AreEqual(0, Count(CacheUnit(cMembers + cOwn, Locked('Add', 'FIndex := 1;') + Locked('Remove',
    'FIndex := 2;') + Plain('Reset', 'Exclude(FIndex, 1);'))), 'in der Klasse deklariert');
end;

/// <summary>Klasse mit AFields Feldern und AMethods Methoden, die je fünf Felder schreiben und die vorige Methode
/// aufrufen; ALocked setzt vorn eine Methode mit Sperre dazu.</summary>
function LargeUnit(AFields, AMethods: Integer; ALocked: Boolean): string;
var
  mText: TStringBuilder;
  mMembers: string;
  mIndex, mWrite: Integer;
begin
  mMembers := '';
  mText := TStringBuilder.Create;
  try
    for mIndex := 0 to AFields - 1 do
    begin
      mMembers := mMembers + Format('    FValue%d: string;'#10, [mIndex]);
    end;
    for mIndex := 0 to AMethods - 1 do
    begin
      mMembers := mMembers + Format('    procedure Step%d;'#10, [mIndex]);
      mText.Append(Format('procedure TCache.Step%d;'#10'begin'#10, [mIndex]));
      for mWrite := 0 to 4 do
      begin
        mText.Append(Format('  FValue%d := Trim(FValue%d);'#10, [(mIndex + mWrite) mod AFields,
          (mIndex * 7 + mWrite) mod AFields]));
      end;
      mText.Append(Format('  Step%d;'#10'end;'#10, [(mIndex + AMethods - 1) mod AMethods]));
    end;
    if ALocked then
    begin
      mText.Append(GuardedTwice + Plain('Reset', 'FCount := 0;'));
    end;
    Result := CacheUnit(mMembers, mText.ToString);
  finally
    mText.Free;
  end;
end;

procedure TFieldLockInconsistentRuleTests.LargeClassStaysCheap;
const
  cBudgetMs = 2500;
var
  mSource: string;
  mLocked: Boolean;
  mBenchmark: TTestBenchmark;
begin
  for mLocked := False to True do
  begin
    mSource := LargeUnit(300, 1500, mLocked);
    Assert.AreEqual(Integer(Ord(mLocked)), Count(mSource));
    mBenchmark := TTestBenchmark.Measure(cBudgetMs, 3,
      procedure
      begin
        Count(mSource);
      end);
    Assert.IsTrue(mBenchmark.Within(cBudgetMs), mBenchmark.Describe('field-lock-inconsistent, Sperre ' +
      BoolToStr(mLocked, True), cBudgetMs));
  end;
end;

/// <summary>Meldungen für eine Klasse mit zwei gesperrten Schreibstellen und AMethods; AMembers sind private
/// Mitglieder.</summary>
function Guarded(const AMembers, AMethods: string): string;
begin
  Result := TRuleAssert.LineMessages(TRuleAssert.Findings(TFieldLockInconsistentRule.Create,
    CacheUnit(AMembers, GuardedTwice + AMethods), cOn));
end;

procedure TFieldLockInconsistentRuleTests.InnerLockKeepsTheOuterLock;
const
  cInnerTry = 'FLock.Enter;'#10'  try'#10'    FListLock.Enter;'#10'    try'#10'      Work;'#10'    finally'#10 +
    '      FListLock.Leave;'#10'    end;'#10'    FCount := 0;'#10'  finally'#10'    FLock.Leave;'#10'  end;';
  cInnerPlain = 'FLock.Enter;'#10'  FListLock.Enter;'#10'  Work;'#10'  FListLock.Leave;'#10'  FCount := 0;'#10 +
    '  FLock.Leave;';
begin
  Assert.AreEqual('', Guarded('', Plain('Reset', cInnerTry)), 'try');
  Assert.AreEqual('', Guarded('', Plain('Reset', cInnerPlain)), 'ohne try');
  Assert.AreNotEqual('', Guarded('', Plain('Reset', cInnerTry + #10'  FCount := 1;')), 'nach beiden, try');
  Assert.AreNotEqual('', Guarded('', Plain('Reset', cInnerPlain + #10'  FCount := 1;')), 'nach beiden, ohne try');
end;

procedure TFieldLockInconsistentRuleTests.WriteUnderTwoLocksCountsForBoth;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TFieldLockInconsistentRule.Create, CacheUnit('', Locked('Add', 'Inc(FCount);') +
    Locked('Remove', 'FListLock.Enter;'#10'    Dec(FCount);'#10'    FListLock.Leave;') +
    Plain('Reset', 'FCount := 0;')), cOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, '2 Stellen unter FLock geschrieben (Add, Remove)');
end;

procedure TFieldLockInconsistentRuleTests.LockInRepeatAndCaseElse;
const
  cInner = '    FLock.Enter;'#10'    try'#10'      FCount := 0;'#10'    finally'#10'      FLock.Leave;'#10 +
    '    end;'#10;
  cAfter = '    FCount := 1;'#10;
begin
  Assert.AreEqual('', Guarded('', Plain('Reset', 'repeat'#10 + cInner + '  until Done;')), 'repeat');
  Assert.AreEqual('', Guarded('', Plain('Reset', 'case Kind of'#10'    1: Work;'#10'  else'#10 + cInner + '  end;')),
    'case else');
  Assert.AreNotEqual('', Guarded('', Plain('Reset', 'repeat'#10 + cInner + cAfter + '  until Done;')),
    'repeat, nach der Freigabe');
  Assert.AreNotEqual('', Guarded('', Plain('Reset', 'case Kind of'#10'    1: Work;'#10'  else'#10 + cInner + cAfter +
    '  end;')), 'case else, nach der Freigabe');
end;

procedure TFieldLockInconsistentRuleTests.TryEnterGuardsTheThenBranch;
const
  cConditions: array[0..6] of string = ('FLock.TryEnter', 'FLock.TryEnter()', 'Self.FLock.TryAcquire',
    'TMonitor.TryEnter(FLock)', 'TMonitor.Enter(FLock, 100)', 'Ready and (Open and FLock.TryEnter)',
    '(FLock.TryEnter) and Ready');
  cBody = '  try'#10'    FCount := 0;'#10'  finally'#10'    FLock.Leave;'#10'  end';
var
  mCondition: string;
begin
  for mCondition in cConditions do
  begin
    Assert.AreEqual('', Guarded('', Plain('Reset', 'if ' + mCondition + ' then'#10 + cBody + ';')), mCondition);
    Assert.AreEqual('', Guarded('', Plain('Reset', 'if ' + mCondition + ' then'#10'  begin'#10 + cBody +
      ';'#10'  end;')), mCondition + ' mit begin');
  end;
end;

procedure TFieldLockInconsistentRuleTests.TryEnterGuardsNothingElse;
begin
  Assert.AreNotEqual('', Guarded('', Plain('Reset', 'if FLock.TryEnter then'#10'    FLock.Leave'#10'  else'#10 +
    '    FCount := 0;')), 'else');
  Assert.AreNotEqual('', Guarded('', Plain('Reset', 'if FLock.TryEnter then'#10'    FLock.Leave;'#10 +
    '  FCount := 0;')), 'danach');
  Assert.AreNotEqual('', Guarded('', Plain('Reset', 'if Ready or FLock.TryEnter then'#10'    FCount := 0;')), 'or');
  Assert.AreNotEqual('', Guarded('', Plain('Reset', 'if FQueue.Enter(FLock, 1) then'#10'    FCount := 0;')),
    'kein TMonitor');
end;

const
  cInitMembers = '    procedure Init;'#10;
  cInitMethod = 'procedure TCache.Init;'#10'begin'#10'  FCount := 1;'#10'end;'#10;

function Creates(const AStatement: string): string;
begin
  Result := 'constructor TCache.Create;'#10'begin'#10'  ' + AStatement + #10'end;'#10;
end;

procedure TFieldLockInconsistentRuleTests.PrivateMethodOnlyCalledByLifetimeMethodsIsSilent;
begin
  Assert.AreEqual('', Guarded(cInitMembers, Creates('Init;') + cInitMethod), 'Konstruktor');
  Assert.AreEqual('', Guarded(cInitMembers, 'destructor TCache.Destroy;'#10'begin'#10'  Self.Init();'#10'end;'#10 +
    cInitMethod), 'Destruktor');
  Assert.AreEqual('', Guarded(cInitMembers + '    procedure Prepare;'#10, Creates('Prepare;') +
    Plain('Prepare', 'Init;') + cInitMethod), 'über eine weitere Methode');
  Assert.AreEqual('', Guarded('    function Init: Integer;'#10, Creates('FSize := Init;') +
    'function TCache.Init: Integer;'#10'begin'#10'  FCount := 1;'#10'end;'#10), 'Funktion ohne Klammern');
end;

procedure TFieldLockInconsistentRuleTests.PrivateMethodReachableAfterConstructionReports;
begin
  Assert.AreNotEqual('', Guarded(cInitMembers, cInitMethod), 'ohne bekannten Aufruf');
  Assert.AreNotEqual('', Guarded(cInitMembers, Creates('Init;') + Plain('Reset', 'Init;') + cInitMethod),
    'auch ohne Sperre aufgerufen');
  Assert.AreNotEqual('', Guarded(cInitMembers, Creates('FTimer.OnTimer := Init;') + cInitMethod), 'Ereignis');
  Assert.AreNotEqual('', Guarded(cInitMembers, Creates('Run(Init);') + cInitMethod), 'Methode als Argument');
  Assert.AreNotEqual('', Guarded(cInitMembers + '    procedure Prepare;'#10, Creates('Prepare;') +
    Plain('Prepare', 'FTimer.OnTimer := Init;') + cInitMethod), 'Ereignis über eine weitere Methode');
  Assert.AreNotEqual('', Guarded(cInitMembers, Creates('Run(procedure begin Init; end);') + cInitMethod),
    'anonyme Methode');
  Assert.AreNotEqual('', Guarded('    procedure SetCount(AValue: Integer);'#10 +
    '  public'#10'    property Count: Integer read FCount write SetCount;'#10, Creates('SetCount(1);') +
    Plain('SetCount(AValue: Integer)', 'FCount := AValue;')), 'Property');
  Assert.AreNotEqual('', Guarded('    procedure Init(A: Integer); overload;'#10'  public'#10 +
    '    procedure Init; overload;'#10, Creates('Init;') + cInitMethod), 'öffentliche Überladung');
end;

procedure TFieldLockInconsistentRuleTests.LifetimeCallKeepsTheInheritedLock;
begin
  Assert.AreEqual('', Guarded(cInitMembers + '    procedure Prepare;'#10, Creates('Init;'#10'  Prepare;') +
    Plain('Prepare', 'Init;') + Locked('Reset', 'Init;') + cInitMethod));
end;

/// <summary>Methode oder Konstruktor AHeader, dessen lokale Routine Step AStatement ausführt und die er aufruft.
/// </summary>
function WithLocal(const AHeader, AStatement: string): string;
begin
  Result := AHeader + ';'#10'  procedure Step;'#10'  begin'#10'    ' + AStatement + #10'  end;'#10'begin'#10 +
    '  Step;'#10'end;'#10;
end;

procedure TFieldLockInconsistentRuleTests.CallsInLocalRoutinesCount;
begin
  Assert.AreNotEqual('', Guarded(cInitMembers, Creates('Init;') + WithLocal('procedure TCache.Reset', 'Init;') +
    cInitMethod), 'lokale Routine einer Methode');
  Assert.AreEqual('', Guarded(cInitMembers, WithLocal('constructor TCache.Create', 'Init;') + cInitMethod),
    'lokale Routine des Konstruktors');
  Assert.AreEqual('', Guarded(cInitMembers, Locked('Clear', 'Init;') + WithLocal('procedure TCache.Reset', 'Init;') +
    cInitMethod), 'sonst unter der Sperre aufgerufen');
end;

procedure TFieldLockInconsistentRuleTests.ThreadStartedInConstructorBreaksTheInheritedLock;
begin
  Assert.AreNotEqual('', Guarded(cInitMembers, Creates('Run(procedure begin Init; end);') + Locked('Reset', 'Init;') +
    cInitMethod));
end;

procedure TFieldLockInconsistentRuleTests.RecursivePrivateMethodInheritsTheLock;
const
  cMembers = '    procedure Walk(ALevel: Integer);'#10;
  cWalk = 'procedure TCache.Walk(ALevel: Integer);'#10'begin'#10'  FCount := ALevel;'#10'  if ALevel > 0 then'#10 +
    '    Walk(ALevel - 1);'#10'end;'#10;
begin
  Assert.AreEqual('', Guarded(cMembers, Locked('Reset', 'Walk(3);') + cWalk), 'Eintritt unter Sperre');
  Assert.AreEqual('', Guarded(cMembers, Creates('Walk(3);') + cWalk), 'Eintritt im Konstruktor');
  Assert.AreNotEqual('', Guarded(cMembers, Plain('Reset', 'Walk(3);') + cWalk), 'Eintritt ohne Sperre');
  Assert.AreNotEqual('', Guarded(cMembers, cWalk), 'nur Selbstaufruf');
end;

procedure TFieldLockInconsistentRuleTests.CanvasLockGuardsNoField;
  function Painted(const AMethod: string): string;
  begin
    Result := 'procedure TCache.' + AMethod + ';'#10'var'#10'  C: TCanvas;'#10'begin'#10'  C.Lock;'#10'  try'#10 +
      '    FCount := 1;'#10'  finally'#10'    C.Unlock;'#10'  end;'#10'end;'#10;
  end;

var
  mSource: string;
begin
  mSource := CacheUnit('', Painted('Add') + Painted('Remove') + Plain('Reset', 'FCount := 0;'));
  Assert.AreEqual(0, Count(mSource));
  Assert.AreEqual(0, Count(mSource.Replace('C.', 'FBild.Canvas.')));
  Assert.AreEqual(1, Count(mSource.Replace('C: TCanvas', 'C: TCriticalSection')));
end;

procedure TFieldLockInconsistentRuleTests.PublicPropertySetterInheritsNoLock;
const
  cSetter = '    procedure SetCount(AValue: Integer);'#10;
  cProperty = '    property Count: Integer read FCount write SetCount;'#10;
var
  mMethods: string;
begin
  mMethods := GuardedTwice + Locked('Reset', 'SetCount(0);') + Plain('SetCount(AValue: Integer)', 'FCount := AValue;');
  Assert.AreEqual(1, Count(CacheUnit(cSetter + '  public'#10 + cProperty, mMethods)));
  // Über eine private oder geschützte Property kommt von außen niemand an den Setter.
  Assert.AreEqual(0, Count(CacheUnit(cSetter + cProperty, mMethods)));
  Assert.AreEqual(0, Count(CacheUnit(cSetter + '  protected'#10 + cProperty, mMethods)));
end;

procedure TFieldLockInconsistentRuleTests.ParameterHidesTheField;
begin
  Assert.AreEqual('', Guarded('', Plain('Reset(FCount: Integer)', 'FCount := 1;')), 'Parameter');
  Assert.AreEqual('', Guarded('', Plain('Reset(A, FCount: Integer)', 'FCount := 1;')), 'mehrere Namen');
  Assert.AreNotEqual('', Guarded('', Plain('Reset', 'FCount := 0;'#10 +
    '  Run(procedure(FCount: Integer) begin end);')), 'Parameter einer anonymen Methode');
end;

const
  cLockMembers = '    procedure Lock;'#10'    procedure Unlock;'#10;

/// <summary>Methode AMethod, die AStatement zwischen ALock und AUnlock ausführt.</summary>
function Between(const AMethod, ALock, AStatement, AUnlock: string): string;
begin
  Result := Plain(AMethod, ALock + ';'#10'  try'#10'    ' + AStatement + #10'  finally'#10'    ' + AUnlock +
    ';'#10'  end;');
end;

procedure TFieldLockInconsistentRuleTests.OwnLockMethodsCountAsTheirLock;
var
  mLocks, mFound: string;
begin
  mLocks := Plain('Lock', 'FLock.Enter;') + Plain('Unlock', 'FLock.Leave;');
  mFound := TRuleAssert.LineMessages(TRuleAssert.Findings(TFieldLockInconsistentRule.Create, CacheUnit(cLockMembers,
    mLocks + Between('Add', 'Lock', 'Inc(FCount);', 'Unlock') + Between('Remove', 'Self.Lock()', 'Dec(FCount);',
    'Self.Unlock') + Plain('Reset', 'FCount := 0;')), cOn));
  Assert.Contains(mFound, '2 Stellen unter FLock geschrieben (Add, Remove)');
  // Dieselbe Sperre wie TMonitor.Enter(FLock) in den übrigen Methoden.
  Assert.AreEqual('', Guarded(cLockMembers, mLocks + Between('Reset', 'Lock', 'FCount := 0;', 'Unlock')), 'Enter');
  Assert.AreEqual('', Guarded(cLockMembers, Plain('Lock', cMonitor + '.Enter(FLock);') + Plain('Unlock', cMonitor +
    '.Exit(FLock);') + Between('Reset', 'Lock', 'FCount := 0;', 'Unlock')), 'TMonitor');
  // Nach der Freigabe gilt sie nicht mehr.
  Assert.AreNotEqual('', Guarded(cLockMembers, mLocks + Plain('Reset', 'Lock;'#10'  Unlock;'#10'  FCount := 0;')),
    'nach der Freigabe');
  // Ein anderer Name als in den Sperrpaaren zählt ebenso, wenn der Rumpf nur sperrt.
  Assert.AreEqual('', Guarded('    procedure Begin_;'#10'    procedure End_;'#10, Plain('Begin_', 'FLock.Enter;') +
    Plain('End_', 'FLock.Leave;') + Between('Reset', 'Begin_', 'FCount := 0;', 'End_')), 'freier Name');
end;

procedure TFieldLockInconsistentRuleTests.BareLockCallCountsLikeSelf;
const
  cPairs = '{"rules": {"field-lock-inconsistent": {"severity": "warning", "lockPairs": [["Grab", "Drop"]]}}}';

  function Source(const ALock, AUnlock: string): string;
  begin
    Result := CacheUnit('', Between('Add', ALock, 'Inc(FCount);', AUnlock) + Between('Remove', 'Self.' + ALock,
      'Dec(FCount);', 'Self.' + AUnlock) + Plain('Reset', 'FCount := 0;'));
  end;

begin
  Assert.AreEqual(1, Count(Source('Lock', 'Unlock')));
  Assert.AreEqual(0, Count(Source('Grab', 'Drop')));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TFieldLockInconsistentRule.Create, Source('Grab', 'Drop'),
    cPairs))));
end;

procedure TFieldLockInconsistentRuleTests.PublicOverloadInheritsNoLock;
const
  cOverload = '    procedure Reset(AValue: Integer); overload;'#10;
begin
  Assert.AreEqual(1, Count(CacheUnit(cOverload, Locked('Add', 'Inc(FCount);') + Locked('Remove', 'Reset(1);'#10 +
    '    Dec(FCount);') + Plain('Reset', 'FCount := 0;'))));
end;

procedure TFieldLockInconsistentRuleTests.NestedClassIsChecked;
const
  cHead = 'unit U;'#10'interface'#10'type'#10'  TOuter = class'#10'  public type'#10'    TInner = class'#10 +
    '    private'#10'      FLock: TObject;'#10'      FCount: Integer;'#10'    public'#10'      procedure Add;'#10 +
    '      procedure Remove;'#10'      procedure Reset;'#10'    end;'#10'  end;'#10 +
    '  TInner = class'#10'  public'#10'    procedure Reset;'#10'  end;'#10'implementation'#10;
var
  mMethods: string;
begin
  mMethods := GuardedTwice + Plain('Reset', 'FCount := 0;');
  Assert.AreEqual(1, Count(cHead + mMethods.Replace('TCache.', 'TOuter.TInner.') + 'end.'));
  // Die gleichnamige Klasse der Unit hat kein solches Feld.
  Assert.AreEqual(0, Count(cHead + GuardedTwice.Replace('TCache.', 'TOuter.TInner.') +
    Plain('Reset', 'FCount := 0;').Replace('TCache.', 'TInner.') + 'end.'));
end;

/// <summary>Unit wie CacheUnit mit zwei gesperrten Schreibstellen, deren Klasse die Vorfahren AAncestors hat; davor
/// stehen die Typen ATypes.</summary>
function DerivedUnit(const ATypes, AAncestors, AMembers, AMethods: string): string;
begin
  Result := CacheUnit(AMembers, GuardedTwice + AMethods).Replace('  TCache = class'#10, ATypes + '  TCache = class(' +
    AAncestors + ')'#10);
end;

const
  cInitInterface = '  IInit = interface'#10'    procedure Init;'#10'  end;'#10;

procedure TFieldLockInconsistentRuleTests.MethodsCalledFromOutsideAreReachable;
begin
  Assert.AreNotEqual('', Guarded('    procedure Init(var A: TMessage); message WM_USER;'#10, Creates('Init(M);') +
    Plain('Init(var A: TMessage)', 'FCount := 1;')), 'message');
  Assert.AreNotEqual('', Guarded('    procedure Init; override;'#10, Creates('Init;') + cInitMethod), 'override');
  Assert.AreNotEqual(0, Count(DerivedUnit(cInitInterface, 'TObject, IInit', cInitMembers, Creates('Init;') +
    cInitMethod)), 'Interface');
  Assert.AreNotEqual(0, Count(DerivedUnit(cInitInterface, 'TObject, IInit', '    procedure IInit.Init = Start;'#10 +
    '    procedure Start;'#10, Creates('Start;') + Plain('Start', 'FCount := 1;'))), 'Methodenzuordnung');
  // Auch die Sperre der eigenen Aufrufer gilt für den Aufruf von außen nicht.
  Assert.AreNotEqual(0, Count(DerivedUnit(cInitInterface, 'TObject, IInit', cInitMembers, Locked('Reset', 'Init;') +
    cInitMethod)), 'Interface, sonst unter der Sperre aufgerufen');
  // Eine andere Methode des Interfaces ändert nichts; virtual allein ruft noch niemand von außen auf.
  Assert.AreEqual(0, Count(DerivedUnit(cInitInterface.Replace('Init;', 'Other;'), 'TObject, IInit', cInitMembers,
    Creates('Init;') + cInitMethod)), 'nicht im Interface');
  Assert.AreEqual('', Guarded('    procedure Init; virtual;'#10, Creates('Init;') + cInitMethod), 'virtual');
end;

procedure TFieldLockInconsistentRuleTests.InterfaceOfOtherUnitMakesReachable;
var
  mIndex: ISymbolIndex;
  mSource: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Vertrag;'#10'interface'#10'type'#10 + cInitInterface +
    '  IMore = interface(IInit)'#10'  end;'#10'implementation'#10'end.', 'Vertrag.pas', nil, nil, True));
  mSource := DerivedUnit('', 'TObject, IMore', cInitMembers, Creates('Init;') + cInitMethod).Replace('interface'#10,
    'interface'#10'uses'#10'  Vertrag;'#10);
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TFieldLockInconsistentRule.Create, mSource, mIndex, cOn,
    'U.pas'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TFieldLockInconsistentRuleTests);

end.
