unit Lsp.Internals.Branches.Tests;

// Tests der Zweigziele (#2617): if, if/else, else-if-Ketten, Blöcke, if ohne else mit Sprung im dann-Zweig, case
// mit und ohne else, while und repeat, Ziele in der Zeile des Kopfes oder einer anderen Seite (nicht eindeutig),
// fremde Anweisungen in der Zeile des Ziels, lokale Routinen und die Namen für das JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBranchesTests = class
  public
    [Test]
    procedure IfWithoutElseHasOnlyThen;
    [Test]
    procedure IfWithElseOnOwnLines;
    [Test]
    procedure SingleLineIfIsNotExclusive;
    [Test]
    procedure ElseOnLineOfThenIsNotExclusive;
    [Test]
    procedure BlockTargetIsFirstStatementInside;
    [Test]
    procedure ElseIfChainIsNested;
    [Test]
    procedure ExitInThenGivesImplicitElse;
    [Test]
    procedure BlockEndingInJumpGivesImplicitElse;
    [Test]
    procedure RaiseCountsAsJump;
    [Test]
    procedure NoImplicitElseWithoutNextStatement;
    [Test]
    procedure NoImplicitElseWhenThenDoesNotEnd;
    [Test]
    procedure CaseWithElse;
    [Test]
    procedure CaseWithoutElseHasNoFallThroughTarget;
    [Test]
    procedure CaseItemsOnOneLineAreNotExclusive;
    [Test]
    procedure WhileBody;
    [Test]
    procedure RepeatBodyIsNeverExclusive;
    [Test]
    procedure ForeignStatementOnTargetLine;
    [Test]
    procedure NestedBranchesAreAllListed;
    [Test]
    procedure LocalRoutinesAreIncluded;
    [Test]
    procedure TryBodyTargetIsFirstStatementInside;
    [Test]
    procedure Names;
    /// <summary>Eine Methode, die wie ein Sprung heißt, beendet den Zweig nicht; System.Exit und SysUtils.Abort
    /// schon.</summary>
    [Test]
    procedure MethodNamedLikeJumpIsNoJump;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Lsp.Internals.Branches;

const
  /// <summary>Der Rumpf steht ab Zeile 5 (0-basiert) in der Routine P.</summary>
  cHead = 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10;
  cFoot = 'end;'#10'end.';

/// <summary>Verzweigungen kurz beschrieben: "if@5[then:6x else:8x]", x = eindeutig, i = implizit, durch
/// Leerzeichen getrennt.</summary>
function Describe(const ABody: string): string;
var
  mTree: TSyntaxTree;
  mPoint: TBranchPoint;
  mTarget: TBranchTarget;
  mParts: TArray<string>;
  mText: string;
begin
  mTree := TSyntaxTreeCache.Parse(cHead + ABody + cFoot);
  try
    mParts := nil;
    for mPoint in TBranches.Collect(mTree) do
    begin
      mText := TBranches.KindName(mPoint.Kind) + '@' + IntToStr(mPoint.Line) + '[';
      for mTarget in mPoint.Targets do
      begin
        if mText[Length(mText)] <> '[' then
        begin
          mText := mText + ' ';
        end;
        mText := mText + TBranches.SideName(mTarget.Side) + ':' + IntToStr(mTarget.Line);
        if mTarget.Exclusive then
        begin
          mText := mText + 'x';
        end;
        if mTarget.Implicit then
        begin
          mText := mText + 'i';
        end;
      end;
      mParts := mParts + [mText + ']'];
    end;
    Result := string.Join(' ', mParts);
  finally
    mTree.Free;
  end;
end;

{ TBranchesTests }

procedure TBranchesTests.IfWithoutElseHasOnlyThen;
begin
  Assert.AreEqual('if@5[then:6x]', Describe('  if A then'#10'    Foo;'#10'  Bar;'#10));
end;

procedure TBranchesTests.IfWithElseOnOwnLines;
begin
  Assert.AreEqual('if@5[then:6x else:8x]', Describe('  if A then'#10'    Foo'#10'  else'#10'    Bar;'#10));
end;

procedure TBranchesTests.SingleLineIfIsNotExclusive;
begin
  // Beide Seiten stehen in der Zeile des Kopfes: aus einem Zeilenbericht nicht abzulesen.
  Assert.AreEqual('if@5[then:5 else:5]', Describe('  if A then Foo else Bar;'#10));
end;

procedure TBranchesTests.ElseOnLineOfThenIsNotExclusive;
begin
  // dann- und else-Zweig teilen sich Zeile 6; ihr Kopf steht darüber.
  Assert.AreEqual('if@5[then:6 else:6]', Describe('  if A then'#10'    Foo else Bar;'#10));
end;

procedure TBranchesTests.BlockTargetIsFirstStatementInside;
begin
  Assert.AreEqual('if@5[then:7x else:11x]', Describe('  if A then'#10'  begin'#10'    Foo;'#10'  end'#10'  else'#10 +
    '  begin'#10'    Bar;'#10'  end;'#10));
end;

procedure TBranchesTests.ElseIfChainIsNested;
begin
  // Der innere if ist der else-Zweig des äußeren: Er ist dessen Ziel und selbst eine Verzweigung.
  Assert.AreEqual('if@5[then:6x else:7x] if@7[then:8x else:10x]',
    Describe('  if A then'#10'    Foo'#10'  else if B then'#10'    Bar'#10'  else'#10'    Baz;'#10));
end;

procedure TBranchesTests.ExitInThenGivesImplicitElse;
begin
  Assert.AreEqual('if@5[then:6x else:7xi]', Describe('  if A then'#10'    Exit;'#10'  Bar;'#10));
end;

procedure TBranchesTests.BlockEndingInJumpGivesImplicitElse;
begin
  Assert.AreEqual('if@5[then:7x else:10xi]', Describe('  if A then'#10'  begin'#10'    Foo;'#10'    Break;'#10 +
    '  end;'#10'  Bar;'#10));
end;

procedure TBranchesTests.RaiseCountsAsJump;
begin
  Assert.AreEqual('if@5[then:6x else:7xi]', Describe('  if A then'#10'    raise EFoo.Create;'#10'  Bar;'#10));
end;

procedure TBranchesTests.NoImplicitElseWithoutNextStatement;
begin
  // Der if ist die letzte Anweisung des Blocks: Es folgt nichts, das „sonst“ bewiese.
  Assert.AreEqual('if@5[then:6x]', Describe('  if A then'#10'    Exit;'#10));
end;

procedure TBranchesTests.NoImplicitElseWhenThenDoesNotEnd;
begin
  // Bar läuft nach dem dann-Zweig ebenso wie nach falscher Bedingung: Es sagt nichts über die Bedingung.
  Assert.AreEqual('if@5[then:6x]', Describe('  if A then'#10'    Foo;'#10'  Bar;'#10));
  // Nur der letzte Befehl des Blocks zählt.
  Assert.AreEqual('if@5[then:7x]', Describe('  if A then'#10'  begin'#10'    Exit;'#10'    Foo;'#10'  end;'#10 +
    '  Bar;'#10));
end;

procedure TBranchesTests.CaseWithElse;
begin
  Assert.AreEqual('case@5[case:6x case:7x caseElse:9x]', Describe('  case K of'#10'    1: Foo;'#10'    2: Bar;'#10 +
    '  else'#10'    Baz;'#10'  end;'#10));
end;

procedure TBranchesTests.CaseWithoutElseHasNoFallThroughTarget;
begin
  Assert.AreEqual('case@5[case:6x case:7x]', Describe('  case K of'#10'    1: Foo;'#10'    2: Bar;'#10'  end;'#10));
end;

procedure TBranchesTests.CaseItemsOnOneLineAreNotExclusive;
begin
  Assert.AreEqual('case@5[case:5 case:5]', Describe('  case K of 1: Foo; 2: Bar; end;'#10));
end;

procedure TBranchesTests.WhileBody;
begin
  Assert.AreEqual('while@5[body:6x]', Describe('  while A do'#10'    Foo;'#10));
  // Im Block zählt die erste Anweisung darin, nicht begin.
  Assert.AreEqual('while@5[body:7x]', Describe('  while A do'#10'  begin'#10'    Foo;'#10'  end;'#10));
end;

procedure TBranchesTests.RepeatBodyIsNeverExclusive;
begin
  Assert.AreEqual('repeat@5[body:6]', Describe('  repeat'#10'    Foo;'#10'  until A;'#10));
end;

procedure TBranchesTests.ForeignStatementOnTargetLine;
begin
  // Bar steht in der Zeile des Ziels, gehört aber nicht zum dann-Zweig.
  Assert.AreEqual('if@5[then:6]', Describe('  if A then'#10'    Foo; Bar;'#10));
end;

procedure TBranchesTests.NestedBranchesAreAllListed;
begin
  Assert.AreEqual('while@5[body:7x] if@7[then:8x]', Describe('  while A do'#10'  begin'#10'    if B then'#10 +
    '      Foo;'#10'  end;'#10));
end;

procedure TBranchesTests.LocalRoutinesAreIncluded;
var
  mText: string;
  mTree: TSyntaxTree;
  mPoints: TArray<TBranchPoint>;
begin
  mText := 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'  procedure Q;'#10'  begin'#10 +
    '    if A then'#10'      Foo;'#10'  end;'#10'begin'#10'  if B then'#10'    Bar;'#10'end;'#10'end.';
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mPoints := TBranches.Collect(mTree);
  finally
    mTree.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mPoints)));
  Assert.AreEqual(6, mPoints[0].Line);
  Assert.AreEqual(10, mPoints[1].Line);
end;

procedure TBranchesTests.TryBodyTargetIsFirstStatementInside;
begin
  Assert.AreEqual('if@5[then:7x]', Describe('  if A then'#10'    try'#10'      Foo;'#10'    finally'#10 +
    '      Bar;'#10'    end;'#10));
end;

procedure TBranchesTests.Names;
begin
  Assert.AreEqual('if', TBranches.KindName(TBranchKind.IfStatement));
  Assert.AreEqual('case', TBranches.KindName(TBranchKind.CaseStatement));
  Assert.AreEqual('while', TBranches.KindName(TBranchKind.WhileLoop));
  Assert.AreEqual('repeat', TBranches.KindName(TBranchKind.RepeatLoop));
  Assert.AreEqual('then', TBranches.SideName(TBranchSide.ThenPart));
  Assert.AreEqual('else', TBranches.SideName(TBranchSide.ElsePart));
  Assert.AreEqual('case', TBranches.SideName(TBranchSide.CasePart));
  Assert.AreEqual('caseElse', TBranches.SideName(TBranchSide.CaseElsePart));
  Assert.AreEqual('body', TBranches.SideName(TBranchSide.BodyPart));
end;

procedure TBranchesTests.MethodNamedLikeJumpIsNoJump;
begin
  Assert.AreEqual('if@5[then:6x]', Describe('  if A then'#10'    FJob.Abort;'#10'  Bar;'#10));
  Assert.AreEqual('if@5[then:6x]', Describe('  if A then'#10'    FJob.Exit(1);'#10'  Bar;'#10));
  Assert.AreEqual('if@5[then:6x]', Describe('  if A then'#10'    Self.Abort;'#10'  Bar;'#10));
  Assert.AreEqual('if@5[then:6x else:7xi]', Describe('  if A then'#10'    System.Halt(1);'#10'  Bar;'#10));
  Assert.AreEqual('if@5[then:6x else:7xi]', Describe('  if A then'#10'    SysUtils.Abort;'#10'  Bar;'#10));
  Assert.AreEqual('if@5[then:6x else:7xi]', Describe('  if A then'#10'    System.SysUtils.Abort;'#10'  Bar;'#10));
  Assert.AreEqual('if@5[then:6x else:7xi]', Describe('  if A then'#10'    Exit(FJob.Value);'#10'  Bar;'#10));
end;

end.
