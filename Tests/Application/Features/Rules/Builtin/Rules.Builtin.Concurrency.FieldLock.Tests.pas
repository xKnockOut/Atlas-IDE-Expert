unit Rules.Builtin.Concurrency.FieldLock.Tests;

// Tests für field-lock-inconsistent (#3920): Feld an zwei Stellen unter einer Sperre und einmal ohne geschrieben,
// die Sperrarten samt try/finally, Mindestzahl, Konstruktor und Destruktor, "lock-free:", private Methoden, die nur
// unter der Sperre aufgerufen werden, sowie Gegenbeispiele.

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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Rules.Builtin.Concurrency.FieldLock,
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

initialization
  TDUnitX.RegisterTestFixture(TFieldLockInconsistentRuleTests);

end.
