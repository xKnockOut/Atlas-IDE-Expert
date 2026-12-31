unit Rules.Internals.Builtin.Unresolved.Shared.Tests;

// Tests der gemeinsamen Teile der Regeln zu fehlenden Namen: Aufzählung der Vorschläge und bedingte Zeilen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TUnresolvedSharedTests = class
  public
    [Test]
    procedure AlternativesReadAsList;
    [Test]
    procedure LinesOutsideTheListAreUnconditional;
    [Test]
    procedure WithoutIdeTypesNothingIsDeclared;
  end;

implementation

uses
  Rules.Internals.Builtin.Unresolved.Shared;

{ TUnresolvedSharedTests }

procedure TUnresolvedSharedTests.AlternativesReadAsList;
begin
  Assert.AreEqual('A', Alternatives(TArray<string>.Create('A')));
  Assert.AreEqual('A oder B', Alternatives(TArray<string>.Create('A', 'B')));
  Assert.AreEqual('A, B oder C', Alternatives(TArray<string>.Create('A', 'B', 'C')));
end;

procedure TUnresolvedSharedTests.LinesOutsideTheListAreUnconditional;
var
  mLines: TArray<Boolean>;
begin
  mLines := TArray<Boolean>.Create(False, True);
  Assert.IsFalse(InCondition(mLines, 0));
  Assert.IsTrue(InCondition(mLines, 1));
  Assert.IsFalse(InCondition(mLines, 2));
end;

procedure TUnresolvedSharedTests.WithoutIdeTypesNothingIsDeclared;
begin
  Assert.IsFalse(IdeDeclares(nil, TArray<string>.Create('TGitter'), TArray<string>.Create('Vendor.Grid'), nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnresolvedSharedTests);

end.
