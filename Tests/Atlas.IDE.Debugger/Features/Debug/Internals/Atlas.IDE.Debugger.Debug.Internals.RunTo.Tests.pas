unit Atlas.IDE.Debugger.Debug.Internals.RunTo.Tests;

// Tests für „Bis hier ausführen“ (#851) ohne IDE:
// Haltepunkte zum Ausschalten, Merken und Wiederherstellen des Zustands, Codezeilen über den
// gemerkten Text.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Internals.RunTo,
  Atlas.IDE.Debugger.Debug.Contract.RunTo;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasRunToTests = class
  public
    /// <summary>Akzeptanzkriterium: nur aktive Haltepunkte außer am Ziel werden ausgeschaltet.</summary>
    [Test]
    procedure ToDisableKeepsTargetAndInactive;
    /// <summary>Akzeptanzkriterium: Zustand merken und wiederherstellen (auch nach Absturz über JSON).</summary>
    [Test]
    procedure StateRoundTrip;
    [Test]
    procedure ForeignJsonIsRejected;
    [Test]
    procedure WithoutDropsRestored;
    [Test]
    procedure RememberedTextKnowsItsCodeLines;
    /// <summary>#4572: Ziel vor dem Ankommen gelöscht; der Vermerk trifft später keinen Haltepunkt des Benutzers.
    /// </summary>
    [Test]
    procedure ArrivedRunForgetsMissing;
    /// <summary>Rest nach einem Absturz: Fehlendes wartet auf die Haltepunkte der IDE.</summary>
    [Test]
    procedure StateFromFileWaitsForMissing;
  end;

implementation

function Place(const AFileName: string; ALine: Integer; AEnabled: Boolean): TAtlasBreakpointState;
begin
  Result := TAtlasBreakpointState.Create(AFileName, ALine, AEnabled);
end;

{ TAtlasRunToTests }

procedure TAtlasRunToTests.ToDisableKeepsTargetAndInactive;
var
  mStates, mDisable: TAtlasBreakpointStates;
begin
  mStates := [Place('C:\P\A.pas', 4, True), Place('C:\P\A.pas', 9, False), Place('c:\p\a.PAS', 18, True),
    Place('C:\P\B.pas', 18, True)];
  mDisable := TAtlasRunTo.ToDisable(mStates, 'C:\P\A.pas', 18);
  Assert.AreEqual(2, Integer(Length(mDisable)));
  Assert.AreEqual(4, mDisable[0].Line);
  Assert.AreEqual('C:\P\B.pas', mDisable[1].FileName);
end;

procedure TAtlasRunToTests.StateRoundTrip;
var
  mState, mRead: TAtlasRunToState;
begin
  mState := Default(TAtlasRunToState);
  mState.FileName := 'C:\P\Kunden ö.pas';
  mState.Line := 18;
  mState.Created := True;
  mState.Changed := [Place('C:\P\A.pas', 4, True), Place('C:\P\Kunden ö.pas', 18, False)];
  Assert.IsTrue(TAtlasRunTo.Parse(TAtlasRunTo.ToJson(mState), mRead));
  Assert.AreEqual(mState.FileName, mRead.FileName);
  Assert.AreEqual(18, mRead.Line);
  Assert.IsTrue(mRead.Created);
  Assert.AreEqual(2, Integer(Length(mRead.Changed)));
  Assert.AreEqual(4, mRead.Changed[0].Line);
  Assert.IsTrue(mRead.Changed[0].Enabled);
  Assert.IsFalse(mRead.Changed[1].Enabled);
end;

procedure TAtlasRunToTests.ForeignJsonIsRejected;
var
  mState: TAtlasRunToState;
begin
  Assert.IsFalse(TAtlasRunTo.Parse('', mState));
  Assert.IsFalse(TAtlasRunTo.Parse('[1]', mState));
  Assert.IsFalse(TAtlasRunTo.Parse('{"format":2,"file":"a.pas","line":1}', mState));
  Assert.IsFalse(TAtlasRunTo.Parse('{"format":1,"line":1}', mState), 'ohne Ziel');
  Assert.IsFalse(mState.Active);
end;

procedure TAtlasRunToTests.WithoutDropsRestored;
var
  mLeft: TAtlasBreakpointStates;
begin
  mLeft := TAtlasRunTo.Without([Place('A.pas', 1, True), Place('B.pas', 2, True), Place('A.pas', 3, False)],
    [Place('a.pas', 1, False), Place('A.pas', 3, True)]);
  Assert.AreEqual(1, Integer(Length(mLeft)));
  Assert.AreEqual('B.pas', mLeft[0].FileName);
end;

procedure TAtlasRunToTests.RememberedTextKnowsItsCodeLines;
var
  mCode: IAtlasRunToCode;
begin
  mCode := TAtlasRunToCode.Create('unit A;'#10'implementation'#10'procedure Tue;'#10'begin'#10'  X := 1;'#10'end;'#10 +
    'end.');
  Assert.IsFalse(mCode.IsCode(2), 'Kopf');
  Assert.IsTrue(mCode.IsCode(3), 'begin');
  Assert.IsTrue(mCode.IsCode(4), 'Zuweisung');
  Assert.IsFalse(mCode.IsCode(6), 'außerhalb');
end;

/// <summary>Lauf mit angelegtem Ziel und zwei ausgeschalteten Haltepunkten.</summary>
function RunState: TAtlasRunToState;
begin
  Result := Default(TAtlasRunToState);
  Result.FileName := 'A.pas';
  Result.Line := 18;
  Result.Created := True;
  Result.Changed := [Place('A.pas', 4, True), Place('B.pas', 2, True)];
end;

procedure TAtlasRunToTests.ArrivedRunForgetsMissing;
begin
  Assert.IsFalse(TAtlasRunTo.AfterRestore(RunState, [Place('A.pas', 4, True)], False).Active);
end;

procedure TAtlasRunToTests.StateFromFileWaitsForMissing;
var
  mState: TAtlasRunToState;
begin
  mState := TAtlasRunTo.AfterRestore(RunState, [Place('A.pas', 4, True)], True);
  Assert.IsTrue(mState.Active);
  Assert.IsTrue(mState.Created);
  Assert.AreEqual(1, Integer(Length(mState.Changed)));
  Assert.AreEqual('B.pas', mState.Changed[0].FileName);
  mState.Created := False;
  mState := TAtlasRunTo.AfterRestore(mState, [Place('B.pas', 2, True)], True);
  Assert.IsFalse(mState.Active, 'alles gefunden');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRunToTests);

end.
