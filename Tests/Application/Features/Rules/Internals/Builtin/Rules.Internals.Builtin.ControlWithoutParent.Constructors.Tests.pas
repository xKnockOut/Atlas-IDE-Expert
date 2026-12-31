unit Rules.Internals.Builtin.ControlWithoutParent.Constructors.Tests;

// Tests des zweiten Falls der Regel control-without-parent (#3390): CreateParams in der Unit erkennen. Die Zugriffe im
// Konstruktor selbst prüft Rules.Internals.Builtin.ControlWithoutParent.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConstructorScanTests = class
  public
    [Test]
    procedure FindsCreateParamsOfTheClass;
    [Test]
    procedure OtherClassesAndUnknownNamesHaveNone;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.ControlWithoutParent.Constructors;

const
  cSource = 'unit Rahmen;'#10'interface'#10'type'#10'  TMitParams = class(TFrame)'#10'  protected'#10 +
    '    procedure CreateParams(var AParams: TCreateParams); override;'#10'  end;'#10'  TOhneParams = class(TFrame)'#10 +
    '  public'#10'    constructor Create(AOwner: TComponent); override;'#10'  end;'#10'implementation'#10'end.';

/// <summary>Ob die Klasse AClassName in cSource CreateParams überschreibt.</summary>
function Overrides(const AClassName: string): Boolean;
var
  mTree: TSyntaxTree;
  mContext: TRuleContext;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mContext := TRuleAssert.EmptyContext;
    mContext.Tree := mTree;
    Result := TConstructorScan.OverridesCreateParams(mContext, AClassName);
  finally
    mTree.Free;
  end;
end;

{ TConstructorScanTests }

procedure TConstructorScanTests.FindsCreateParamsOfTheClass;
begin
  Assert.IsTrue(Overrides('TMitParams'));
  Assert.IsTrue(Overrides('tmitparams'));
end;

procedure TConstructorScanTests.OtherClassesAndUnknownNamesHaveNone;
begin
  Assert.IsFalse(Overrides('TOhneParams'));
  Assert.IsFalse(Overrides('TGibtEsNicht'));
end;

initialization
  TDUnitX.RegisterTestFixture(TConstructorScanTests);

end.
