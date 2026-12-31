unit Atlas.IDE.Designer.Forms.Internals.GridSnap.Tests;

// Tests für das Einrasten am Raster des Designers.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasGridSnapTests = class
  public
    [Test]
    procedure RoundsToNearestMultiple;
    [Test]
    procedure WithoutGridUnchanged;
    [Test]
    procedure SnapsForHosting;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Internals.GridSnap,
  Atlas.IDE.Designer.Forms.Contract.GridSnap;

/// <summary>Prüfling als IAtlasGridSnap.</summary>
function GridSnapLogic: IAtlasGridSnap;
begin
  Result := TAtlasGridSnap.Create;
end;

{ TAtlasGridSnapTests }

procedure TAtlasGridSnapTests.RoundsToNearestMultiple;
begin
  Assert.AreEqual(32, GridSnapLogic.Snap(30, 8));
  Assert.AreEqual(24, GridSnapLogic.Snap(26, 8));
  Assert.AreEqual(-8, GridSnapLogic.Snap(-7, 8), 'negativ');
end;

procedure TAtlasGridSnapTests.WithoutGridUnchanged;
begin
  Assert.AreEqual(30, GridSnapLogic.Snap(30, 1));
  Assert.AreEqual(30, GridSnapLogic.Snap(30, 0));
end;

procedure TAtlasGridSnapTests.SnapsForHosting;
var
  mSnap: IAtlasGridSnap;
begin
  mSnap := TAtlasGridSnap.Create;
  Assert.AreEqual(32, mSnap.Snap(30, 8));
  Assert.AreEqual(30, mSnap.Snap(30, 1));
  Assert.AreEqual(25, mSnap.Snap(23, 5));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGridSnapTests);

end.
