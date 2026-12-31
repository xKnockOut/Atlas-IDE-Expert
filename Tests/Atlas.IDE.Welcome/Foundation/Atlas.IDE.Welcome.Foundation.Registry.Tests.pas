unit Atlas.IDE.Welcome.Foundation.Registry.Tests;

// Vergleich von Registry-Werten, ohne Windows.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasRegValueTests = class
  public
    [Test]
    procedure RegValuesCompareNameWithoutCase;
    [Test]
    procedure RegValuesCompareLines;
  end;

implementation

uses
  Atlas.IDE.Welcome.Foundation.Registry;

{ TAtlasRegValueTests }

procedure TAtlasRegValueTests.RegValuesCompareNameWithoutCase;
var
  mLeft, mRight: TAtlasRegValue;
begin
  mLeft := TAtlasRegValue.Create('Columns', TAtlasRegKind.Number, '2');
  mRight := TAtlasRegValue.Create('COLUMNS', TAtlasRegKind.Number, '2');
  Assert.IsTrue(TAtlasRegValue.Same(mLeft, mRight));
  mRight.Kind := TAtlasRegKind.Text;
  Assert.IsFalse(TAtlasRegValue.Same(mLeft, mRight));
end;

procedure TAtlasRegValueTests.RegValuesCompareLines;
var
  mLeft, mRight: TAtlasRegValue;
begin
  mLeft := TAtlasRegValue.Create('Plugins', TAtlasRegKind.MultiText, '');
  mLeft.Lines := ['a', 'b'];
  mRight := mLeft;
  mRight.Lines := ['a', 'c'];
  Assert.IsFalse(TAtlasRegValue.Same(mLeft, mRight));
  mRight.Lines := ['a', 'b'];
  Assert.IsTrue(TAtlasRegValue.Same(mLeft, mRight));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRegValueTests);

end.
