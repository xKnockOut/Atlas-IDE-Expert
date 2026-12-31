unit Atlas.Common.Index.Visibility.Tests;

// Tests der Schlüsselwörter der Sichtbarkeit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIndexVisibilityTests = class
  public
    /// <summary>Jede Sichtbarkeit erscheint wie im Quelltext.</summary>
    [Test]
    procedure KeywordPerVisibility;
  end;

implementation

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Visibility;

{ TIndexVisibilityTests }

procedure TIndexVisibilityTests.KeywordPerVisibility;
begin
  Assert.AreEqual('public', VisibilityKeyword(TIndexVisibility.Public));
  Assert.AreEqual('published', VisibilityKeyword(TIndexVisibility.Published));
  Assert.AreEqual('protected', VisibilityKeyword(TIndexVisibility.Protected));
  Assert.AreEqual('strict protected', VisibilityKeyword(TIndexVisibility.StrictProtected));
  Assert.AreEqual('private', VisibilityKeyword(TIndexVisibility.Private));
  Assert.AreEqual('strict private', VisibilityKeyword(TIndexVisibility.StrictPrivate));
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexVisibilityTests);

end.
