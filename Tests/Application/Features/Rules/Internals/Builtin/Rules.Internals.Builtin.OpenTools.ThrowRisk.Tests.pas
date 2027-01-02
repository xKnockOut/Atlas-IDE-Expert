unit Rules.Internals.Builtin.OpenTools.ThrowRisk.Tests;

// Tests für die gemeinsame Bewertung "kann werfen" (#4011, ota-entry-without-guard und windows-hook-unsafe): Name
// der Schutzroutine, Risiko Aufruf mit Ziel, raise und as, sichere Aufrufe und Umwandlungen, try … except als
// Grenze, erneutes Auslösen, Schutzroutine, Routinen der Unit und Rümpfe nur aus Zuweisungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TThrowRiskTests = class
  public
    [Test]
    procedure GuardNameCutsArguments;
    [Test]
    procedure RisksOfRoutines;
    /// <summary>Zusätzliche sichere Aufrufe gelten nur ohne oder mit der Unit Windows davor.</summary>
    [Test]
    procedure SafeCallsAreRoutinesOfWindows;
    [Test]
    procedure SafeBodiesHaveNoRisk;
    /// <summary>#4622: Ein Zwischenergebnis aus der Rekursion zählt nicht für spätere Aufrufer.</summary>
    [Test]
    procedure MutualRecursionKeepsTheRisk;
    /// <summary>#4335: Eingebaute Routinen gelten nur ohne Empfänger oder mit ihrer Unit als sicher.</summary>
    [Test]
    procedure BuiltinNamesAreNoMethods;
    /// <summary>#4335: Was nur wegen der Tiefenbegrenzung als werfend gilt, zählt nicht für spätere Aufrufer.</summary>
    [Test]
    procedure DepthLimitIsNoFinalResult;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Tests.RuleAssert,
  Rules.Contract,
  Rules.Internals.Derived,
  Rules.Internals.Builtin.Flow.Shared,
  Rules.Internals.Builtin.OpenTools.ThrowRisk,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Testregel: meldet für jede Routine der Unit "Name=Risiko:Ziel" aus TThrowRiskScan.</summary>
  TThrowRiskProbe = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

const
  cRiskNames: array[TThrowRisk] of string = ('none', 'call', 'raise', 'as');

function TThrowRiskProbe.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('throw-risk-probe', TRuleSeverity.Warning, 'probe');
end;

procedure TThrowRiskProbe.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mRoutines: TArray<TSyntaxNode>;
  mRoutine: TSyntaxNode;
  mAncestry: TAncestry;
  mScan: TThrowRiskScan;
begin
  mRoutines := TRuleDerived.Routines(TRuleDerived.Open(AContext), AContext);
  mAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(AContext), AContext));
  mScan := TThrowRiskScan.Create(AContext, mRoutines, mAncestry,
    TArray<string>.Create('TAtlasGuard.Run(TAtlasFeature.Tracker, '), TArray<string>.Create('SafeCall'));
  try
    for mRoutine in mRoutines do
    begin
      if (mRoutine.Parent <> nil) and (mRoutine.Parent.Kind = TSyntaxKind.ImplementationSection) then
      begin
        mScan.Escaping(mRoutine);
        AReport.Add(NodeRange(mRoutine), mRoutine.Name + '=' + cRiskNames[mScan.Risk] + ':' + mScan.RiskText);
      end;
    end;
  finally
    mScan.Free;
    mAncestry.Free;
  end;
end;

/// <summary>Meldungen der Testregel für die Routinen ABody (hinter implementation), mit "; " verbunden.</summary>
function Risks(const ABody: string): string;
var
  mFinding: TRuleFinding;
begin
  Result := '';
  for mFinding in TRuleAssert.Findings(TThrowRiskProbe.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'uses'#10'  System.SysUtils, System.Classes;'#10'var'#10'  GValue: Integer;'#10 + ABody + 'end.') do
  begin
    Result := Result + mFinding.Message + '; ';
  end;
end;

procedure TThrowRiskTests.GuardNameCutsArguments;
begin
  Assert.AreEqual('TAtlasGuard.Run', GuardName('TAtlasGuard.Run(TAtlasFeature.Menu, '));
  Assert.AreEqual('TAtlasGuard.Run', GuardName('TAtlasGuard . Run'));
  Assert.AreEqual('', GuardName(''));
end;

procedure TThrowRiskTests.RisksOfRoutines;
begin
  Assert.AreEqual('CallsUnknown=call:DoWork; ', Risks('procedure CallsUnknown;'#10'begin'#10'  DoWork(1);'#10 +
    'end;'#10));
  Assert.AreEqual('Raises=raise:; ', Risks('procedure Raises;'#10'begin'#10'  raise EAbort.Create(''x'');'#10 +
    'end;'#10));
  Assert.AreEqual('Casts=as:; ', Risks('procedure Casts(AObj: TObject);'#10'begin'#10 +
    '  GValue := (AObj as TComponent).Tag;'#10'end;'#10));
  // Ein except, das wieder auslöst, ist keine Grenze.
  Assert.StartsWith('Reraises=', Risks('procedure Reraises;'#10'begin'#10'  try'#10'    DoWork(1);'#10 +
    '  except'#10'    raise;'#10'  end;'#10'end;'#10));
  Assert.DoesNotContain(Risks('procedure Reraises;'#10'begin'#10'  try'#10'    DoWork(1);'#10'  except'#10 +
    '    raise;'#10'  end;'#10'end;'#10), '=none');
  // Routinen der Unit: das Risiko liegt beim Aufruf der werfenden Routine.
  Assert.AreEqual('Thrower=call:DoWork; CallsThrower=call:Thrower; ', Risks('procedure Thrower;'#10'begin'#10 +
    '  DoWork(1);'#10'end;'#10'procedure CallsThrower;'#10'begin'#10'  Thrower;'#10'end;'#10));
end;

procedure TThrowRiskTests.SafeCallsAreRoutinesOfWindows;
const
  cBody = 'procedure Calls;'#10'begin'#10'  %s(1);'#10'end;'#10;
begin
  Assert.AreEqual('Calls=none:; ', Risks(Format(cBody, ['SafeCall'])));
  Assert.AreEqual('Calls=none:; ', Risks(Format(cBody, ['Winapi.Windows.SafeCall'])));
  Assert.AreEqual('Calls=none:; ', Risks(Format(cBody, ['Windows.SafeCall'])));
  // Eine Methode oder eine eigene Routine heißt nur so.
  Assert.AreEqual('Calls=call:GObject.SafeCall; ', Risks(Format(cBody, ['GObject.SafeCall'])));
  Assert.StartsWith('SafeCall=call:DoWork; Calls=call:SafeCall; ', Risks('procedure SafeCall(AValue: Integer);'#10 +
    'begin'#10'  DoWork(1);'#10'end;'#10 + Format(cBody, ['SafeCall'])));
end;

procedure TThrowRiskTests.SafeBodiesHaveNoRisk;
begin
  // Eingebaute Routinen, übergebene sichere Aufrufe und Umwandlungen (auch Zeigertypen wie PCWPStruct).
  Assert.AreEqual('OnlySafe=none:; ', Risks('procedure OnlySafe;'#10'var'#10'  mPtr: Pointer;'#10'begin'#10 +
    '  GValue := Length(''ab'');'#10'  mPtr := PCWPStruct(nil);'#10'  mPtr := TObject(mPtr);'#10'  SafeCall;'#10 +
    'end;'#10));
  Assert.AreEqual('Caught=none:; ', Risks('procedure Caught;'#10'begin'#10'  try'#10'    DoWork(1);'#10 +
    '  except'#10'  end;'#10'end;'#10));
  Assert.AreEqual('Guarded=none:; ', Risks('procedure Guarded;'#10'begin'#10 +
    '  TAtlasGuard.Run(TAtlasFeature.Tracker,'#10'    procedure'#10'    begin'#10'      DoWork(1);'#10 +
    '    end);'#10'end;'#10));
  Assert.AreEqual('Helper=none:; CallsHelper=none:; ', Risks('procedure Helper;'#10'begin'#10'end;'#10 +
    'procedure CallsHelper;'#10'begin'#10'  Helper;'#10'end;'#10));
  // Rumpf nur aus Zuweisungen: Aufrufe zählen nicht, nur raise und as (Risk danach wieder None); mit einer
  // weiteren Anweisung zählt der Aufruf.
  Assert.AreEqual('Assigns=none:; ', Risks('function Assigns: Integer;'#10'begin'#10'  Result := Compute(1);'#10 +
    'end;'#10));
  Assert.AreEqual('AssignsAndCalls=call:Compute; ', Risks('procedure AssignsAndCalls;'#10'begin'#10 +
    '  GValue := Compute(1);'#10'  SafeCall;'#10'end;'#10));
end;

procedure TThrowRiskTests.MutualRecursionKeepsTheRisk;
const
  cMutual = 'procedure TX.Start;'#10'begin'#10'  A;'#10'end;'#10'procedure TX.A;'#10'begin'#10'  B;'#10'  %s;'#10 +
    'end;'#10'procedure TX.B;'#10'begin'#10'  A;'#10'end;'#10'procedure TX.Later;'#10'begin'#10'  B;'#10'end;'#10;
begin
  // Start fragt A, A fragt B, B fragt das noch offene A: B darf deshalb nicht als sicher gelten.
  Assert.AreEqual('TX.Start=call:A; TX.A=call:B; TX.B=call:A; TX.Later=call:B; ',
    Risks(Format(cMutual, ['DoWork(1)'])));
  Assert.AreEqual('TX.Start=none:; TX.A=none:; TX.B=none:; TX.Later=none:; ', Risks(Format(cMutual, ['SafeCall'])));
end;

procedure TThrowRiskTests.BuiltinNamesAreNoMethods;
const
  cBody = 'procedure Calls;'#10'begin'#10'  %s(''a'', ''b'');'#10'  GValue := 1;'#10'end;'#10;
begin
  Assert.AreEqual('Calls=call:TFile.Copy; ', Risks(Format(cBody, ['TFile.Copy'])));
  Assert.AreEqual('Calls=none:; ', Risks(Format(cBody, ['Copy'])));
  Assert.AreEqual('Calls=none:; ', Risks(Format(cBody, ['System.Copy'])));
  Assert.AreEqual('Calls=none:; ', Risks(Format(cBody, ['System.SysUtils.SameText'])));
  Assert.AreEqual('Calls=none:; ', Risks(Format(cBody, ['StrUtils.StartsText'])));
  // Eine eigene Routine gleichen Namens verdeckt die eingebaute.
  Assert.EndsWith('Calls=call:Copy; ', Risks('procedure Copy(const A, B: string);'#10'begin'#10'  DoWork(1);'#10 +
    'end;'#10 + Format(cBody, ['Copy'])));
end;

procedure TThrowRiskTests.DepthLimitIsNoFinalResult;
var
  mBody: string;
  mLevel: Integer;
begin
  // R1 ruft R2 … R6, R6 ruft nichts: Von R1 aus endet die Suche vor R6, von R3 aus nicht.
  mBody := 'procedure R6;'#10'begin'#10'end;'#10;
  for mLevel := 5 downto 1 do
  begin
    mBody := Format('procedure R%d;'#10'begin'#10'  R%d;'#10'end;'#10, [mLevel, mLevel + 1]) + mBody;
  end;
  Assert.AreEqual('R1=call:R2; R2=none:; R3=none:; R4=none:; R5=none:; R6=none:; ', Risks(mBody));
end;

initialization
  TDUnitX.RegisterTestFixture(TThrowRiskTests);

end.
