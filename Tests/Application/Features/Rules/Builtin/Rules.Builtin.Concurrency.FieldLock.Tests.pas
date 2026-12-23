unit Rules.Builtin.Concurrency.FieldLock.Tests;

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
    /// <summary>Große Klassen: ohne Sperre endet die Regel sofort, mit Sperre schlägt sie Felder und Methoden nach.
    /// </summary>
    [Test]
    [Category('Benchmark')]
    procedure LargeClassStaysCheap;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Rules.Builtin.Concurrency.FieldLock,
  Atlas.Tests.Benchmark,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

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
    Assert.AreEqual(Ord(mLocked), Count(mSource));
    mBenchmark := TTestBenchmark.Measure(cBudgetMs, 3,
      procedure
      begin
        Count(mSource);
      end);
    Assert.IsTrue(mBenchmark.Within(cBudgetMs), mBenchmark.Describe('field-lock-inconsistent, Sperre ' +
      BoolToStr(mLocked, True), cBudgetMs));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFieldLockInconsistentRuleTests);

end.
