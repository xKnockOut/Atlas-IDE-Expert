unit Atlas.IDE.Base.Core.Projects.Context.Tests;

// Projektkontext ohne laufende IDE: Ohne Projekt bleibt alles leer, die Makros kennen Projekt, Plattform,
// Konfiguration und die Ordner der Delphi-Version.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeProjectContextTests = class
  public
    [Test]
    procedure ReadWithoutProjectIsEmpty;
    [Test]
    procedure GroupWithoutIdeIsEmpty;
    [Test]
    procedure NoProjectHasNoConfigurations;
    [Test]
    procedure MacrosKnowProject;
    [Test]
    procedure MacrosKnowFoldersOfVersion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathCheck,
  Atlas.IDE.Base.Core.Projects.Context;

function DemoContext: TAtlasProjectContext;
begin
  Result := Default(TAtlasProjectContext);
  Result.Project := 'C:\Projekte\Demo\Demo.dproj';
  Result.Platform := 'Win64';
  Result.Configuration := 'Debug';
  Result.BdsVersion := '37.0';
end;

{ TAtlasIdeProjectContextTests }

procedure TAtlasIdeProjectContextTests.ReadWithoutProjectIsEmpty;
begin
  Assert.AreEqual('', TAtlasIdeProjectContext.Read(nil).Project);
end;

procedure TAtlasIdeProjectContextTests.GroupWithoutIdeIsEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIdeProjectContext.Group)));
end;

procedure TAtlasIdeProjectContextTests.NoProjectHasNoConfigurations;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIdeProjectContext.Configurations(nil))));
  Assert.IsFalse(TAtlasIdeProjectContext.HasConfiguration(nil, 'Debug'));
  Assert.IsTrue(TAtlasIdeProjectContext.BuildConfiguration(nil, 'Debug') = nil);
  Assert.AreEqual('', TAtlasIdeProjectContext.ConfigurationValue(nil, 'Debug', 'Win64', 'DCC_Define'));
  Assert.AreEqual('', TAtlasIdeProjectContext.Version(nil, 'Debug', 'Win64'));
end;

procedure TAtlasIdeProjectContextTests.MacrosKnowProject;
var
  mMacros: TAtlasPathMacros;
begin
  mMacros := TAtlasIdeProjectContext.Macros(DemoContext);
  Assert.AreEqual('Win64', mMacros.Value('Platform'));
  Assert.AreEqual('Debug', mMacros.Value('Config'));
  Assert.AreEqual('Demo', mMacros.Value('ProjectName'));
end;

procedure TAtlasIdeProjectContextTests.MacrosKnowFoldersOfVersion;
var
  mMacros: TAtlasPathMacros;
begin
  mMacros := TAtlasIdeProjectContext.Macros(DemoContext);
  Assert.IsTrue(mMacros.Value('BDSUSERDIR').EndsWith('Embarcadero\Studio\37.0'), mMacros.Value('BDSUSERDIR'));
  Assert.IsTrue(mMacros.Value('BDSCOMMONDIR').EndsWith('Embarcadero\Studio\37.0'), mMacros.Value('BDSCOMMONDIR'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeProjectContextTests);

end.
