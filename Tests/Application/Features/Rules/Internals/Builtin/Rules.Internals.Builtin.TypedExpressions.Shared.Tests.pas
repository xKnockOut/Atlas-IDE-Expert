unit Rules.Internals.Builtin.TypedExpressions.Shared.Tests;

// Tests des gemeinsamen Ablaufs: Ohne Baum wird nichts geprüft.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTypedTreeScanTests = class
  public
    [Test]
    procedure WithoutTreeNothingIsVisited;
  end;

implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract,
  Rules.Internals.Builtin.TypedExpressions.Shared;

type
  /// <summary>Zählt die Aufrufe von Visit.</summary>
  TCountingScan = class(TTypedTreeScan)
  protected
    FVisits: Integer;
    /// <inheritdoc/>
    procedure Visit(ARoot: TSyntaxNode); override;
  end;

procedure TCountingScan.Visit(ARoot: TSyntaxNode);
begin
  Inc(FVisits);
end;

{ TTypedTreeScanTests }

procedure TTypedTreeScanTests.WithoutTreeNothingIsVisited;
var
  mScan: TCountingScan;
begin
  mScan := TCountingScan.Create(Default(TRuleContext), nil);
  try
    mScan.Run;
    Assert.AreEqual(0, mScan.FVisits);
  finally
    mScan.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTypedTreeScanTests);

end.
