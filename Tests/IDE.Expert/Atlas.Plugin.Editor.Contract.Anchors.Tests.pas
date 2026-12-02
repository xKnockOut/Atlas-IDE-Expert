unit Atlas.Plugin.Editor.Contract.Anchors.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasAnchorsContractTests = class
  public
    [Test]
    procedure LineAnchorSameNeedsSameContext;
    [Test]
    procedure MethodAnchorSameNeedsSameMethod;
  end;

implementation

uses
  Atlas.Plugin.Editor.Contract.Anchors;

function Anchor(ALine: Integer; const AText, ABefore: string): TAtlasLineAnchor;
begin
  Result := Default(TAtlasLineAnchor);
  Result.Line := ALine;
  Result.Text := AText;
  Result.Before := TArray<string>.Create(ABefore);
end;

{ TAtlasAnchorsContractTests }

procedure TAtlasAnchorsContractTests.LineAnchorSameNeedsSameContext;
begin
  Assert.IsTrue(Anchor(3, 'x := 1;', 'begin').SameAs(Anchor(3, 'x := 1;', 'begin')));
  Assert.IsFalse(Anchor(3, 'x := 1;', 'begin').SameAs(Anchor(3, 'x := 1;', 'var')));
  Assert.IsFalse(Anchor(3, 'x := 1;', 'begin').SameAs(Anchor(4, 'x := 1;', 'begin')));
end;

procedure TAtlasAnchorsContractTests.MethodAnchorSameNeedsSameMethod;
var
  mA, mB: TAtlasMethodAnchor;
begin
  mA := Default(TAtlasMethodAnchor);
  mA.Method := 'TKunde.Laden';
  mA.Anchor := Anchor(7, 'Exit;', 'begin');
  mB := mA;
  Assert.IsTrue(mA.SameAs(mB));
  Assert.AreEqual<Integer>(7, mB.Line);
  mB.Method := 'TKunde.Speichern';
  Assert.IsFalse(mA.SameAs(mB));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAnchorsContractTests);

end.
