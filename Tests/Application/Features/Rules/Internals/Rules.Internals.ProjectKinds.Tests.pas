unit Rules.Internals.ProjectKinds.Tests;

// Tests der Namen der Projektarten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectKindsTests = class
  public
    [Test]
    procedure ProjectKindKeys;
  end;

implementation

uses
  Atlas.Common.Projects.Contract.Group,
  Rules.Internals.ProjectKinds;

{ TProjectKindsTests }

procedure TProjectKindsTests.ProjectKindKeys;
begin
  Assert.AreEqual('application', ProjectKindKey(TGroupProjectKind.Application));
  Assert.AreEqual('package', ProjectKindKey(TGroupProjectKind.Package));
  Assert.AreEqual('library', ProjectKindKey(TGroupProjectKind.Library_));
  Assert.AreEqual('', ProjectKindKey(TGroupProjectKind.Unknown));
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectKindsTests);

end.
