unit Editing.Internals.CodeActions.Tests;

// Tests für Code-Aktionen ohne Protokoll (#147): uses aufräumen, Zuweisungen umkehren.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCodeActionTests = class
  public
    [Test]
    procedure OrganizeImportsAsSourceAction;
    /// <summary>Zwischen den Marken eines offenen Merge-Konflikts mischte das Umschreiben beide Fassungen.</summary>
    [Test]
    procedure OrganizeImportsWaitsForMergeConflict;
    [Test]
    procedure SwapAssignmentsIsRewrite;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.CodeActions.Contract,
  Editing.Internals.CodeActions;

const
  cLB = #13#10;

{ TCodeActionTests }

procedure TCodeActionTests.OrganizeImportsAsSourceAction;
var
  mAction: TCodeAction;
begin
  Assert.IsTrue(TCodeActions.OrganizeImports('unit A;' + cLB + 'interface' + cLB + 'uses B, B;' + cLB +
    'implementation' + cLB + 'end.', False, mAction));
  Assert.AreEqual(cOrganizeImportsKind, mAction.Kind);
  Assert.AreEqual('B', mAction.Edits[0].NewText);
  Assert.IsFalse(TCodeActions.OrganizeImports('unit A;' + cLB + 'interface' + cLB + 'uses B, C;' + cLB +
    'implementation' + cLB + 'end.', True, mAction));
end;

procedure TCodeActionTests.OrganizeImportsWaitsForMergeConflict;
const
  cHead = 'unit A;' + cLB + 'interface' + cLB + 'uses' + cLB;
  cTail = 'implementation' + cLB + 'end.';
var
  mAction: TCodeAction;
begin
  Assert.IsFalse(TCodeActions.OrganizeImports(cHead + '<<<<<<< HEAD' + cLB + '  B, C,' + cLB + '=======' + cLB +
    '  B, D,' + cLB + '>>>>>>> feature' + cLB + '  E;' + cLB + cTail, True, mAction), 'offen');
  Assert.IsTrue(TCodeActions.OrganizeImports(cHead + '  C, B,' + cLB + '  E;' + cLB + cTail, True, mAction), 'gelöst');
end;

procedure TCodeActionTests.SwapAssignmentsIsRewrite;
var
  mAction: TCodeAction;
begin
  Assert.IsTrue(TCodeActions.SwapAssignments('  A := B;', TTextRange.Create(0, 0, 0, 0), nil, mAction));
  Assert.AreEqual(cRewriteKind, mAction.Kind);
  Assert.AreEqual('  B := A;', mAction.Edits[0].NewText);
  Assert.IsFalse(TCodeActions.SwapAssignments('  A := F(B);', TTextRange.Create(0, 0, 0, 0), nil, mAction));
end;

initialization
  TDUnitX.RegisterTestFixture(TCodeActionTests);

end.
