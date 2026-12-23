unit Atlas.Common.History.ComparedStands.Tests;

// Beide Stände einer Unit: gelesen aus denselben Zweigen, zugeordnet, und welcher nicht lesbar ist.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.ComparedStands;

type
  [TestFixture]
  TComparedStandsTests = class
  private
    FStands: TComparedStands;
    /// <summary>Liest beide Stände mit AOld bzw. ANew hinter implementation.</summary>
    procedure Read(const AOld, ANew: string);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PartsAreMatched;
    /// <summary>Ist nur ein Stand aus allen Zweigen nicht lesbar, gelten für beide die aktiven.</summary>
    [Test]
    procedure BothReadTheSameBranches;
    /// <summary>Der nicht lesbare Stand sagt es; der neue fehlt, wenn es am alten liegt.</summary>
    [Test]
    procedure BrokenStandIsKept;
  end;

implementation

uses
  System.SysUtils;

{ TComparedStandsTests }

procedure TComparedStandsTests.TearDown;
begin
  FreeAndNil(FStands);
end;

procedure TComparedStandsTests.Read(const AOld, ANew: string);
const
  cUnit = 'unit A;'#10'interface'#10'implementation'#10'%s'#10'end.'#10;
begin
  FreeAndNil(FStands);
  FStands := TComparedStands.Create(Format(cUnit, [AOld]), Format(cUnit, [ANew]));
end;

procedure TComparedStandsTests.PartsAreMatched;
begin
  Read('const cA = 1; cB = 2;', 'const cB = 2; cA = 1;');
  Assert.IsTrue(FStands.Parsed);
  Assert.AreEqual(1, FStands.Matching.Matches[0].Old);
  Assert.AreEqual(0, FStands.Matching.Matches[1].Old);
  Assert.AreEqual(0, Integer(Length(FStands.Renames.OnlyRenamed(0))));
end;

procedure TComparedStandsTests.BothReadTheSameBranches;
begin
  Read('{$IFDEF NIE} const cX = 1; {$ENDIF} const cA = 1;',
    '{$IFDEF NIE} const cX = 1; {$ENDIF} const cA {$IFDEF NIE} = 1; {$ELSE} = 2; {$ENDIF}');
  Assert.IsTrue(FStands.Parsed);
  Assert.AreEqual('cA', FStands.Old.Parts[0].Name, 'cX steht nur im inaktiven Zweig');
  Assert.AreEqual('cA', FStands.New.Parts[0].Name);
end;

procedure TComparedStandsTests.BrokenStandIsKept;
begin
  Read('const cA = ;', 'const cA = 1;');
  Assert.IsFalse(FStands.Parsed);
  Assert.IsNull(FStands.New);
  Assert.AreEqual(3, FStands.Old.FailedLine);
  Read('const cA = 1;', 'const cA = ;');
  Assert.IsFalse(FStands.Parsed);
  Assert.IsTrue(FStands.Old.Parsed);
  Assert.IsFalse(FStands.New.Parsed);
end;

initialization
  TDUnitX.RegisterTestFixture(TComparedStandsTests);

end.
