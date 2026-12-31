unit Atlas.IDE.Build.Framework.Projects.Names.Tests;

// Tests für Projekte beim Bauen (TAtlasBuildProjects).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasBuildProjectsTests = class
  public
    [Test]
    procedure TitleIsTheNameWithoutExtension;
    [Test]
    procedure OnlyASavedGroupIsBuilt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Build.Framework.Projects.Names;

{ TAtlasBuildProjectsTests }

procedure TAtlasBuildProjectsTests.TitleIsTheNameWithoutExtension;
begin
  Assert.AreEqual('Atlas.Common', TAtlasBuildProjects.Title('Atlas.Common.dproj'));
  Assert.AreEqual('A', TAtlasBuildProjects.Title(TPath.Combine('Ordner', 'A.dproj')));
end;

procedure TAtlasBuildProjectsTests.OnlyASavedGroupIsBuilt;
var
  mGroup: string;
begin
  mGroup := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString + '.groupproj');
  Assert.AreEqual('A.dproj', TAtlasBuildProjects.ToBuild('', 'A.dproj'));
  Assert.AreEqual('A.dproj', TAtlasBuildProjects.ToBuild('ProjectGroup1', 'A.dproj'),
    'die Vorgabegruppe der IDE hat keine Datei');
  Assert.AreEqual('A.dproj', TAtlasBuildProjects.ToBuild(mGroup, 'A.dproj'), 'noch nie gespeichert');
  TFile.WriteAllText(mGroup, '');
  try
    Assert.AreEqual(mGroup, TAtlasBuildProjects.ToBuild(mGroup, 'A.dproj'));
  finally
    TFile.Delete(mGroup);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuildProjectsTests);

end.
