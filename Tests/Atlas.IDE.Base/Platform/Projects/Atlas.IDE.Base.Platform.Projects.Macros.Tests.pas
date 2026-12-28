unit Atlas.IDE.Base.Platform.Projects.Macros.Tests;

// Makros für $(…) ohne laufende IDE: Sie kennen Projekt, Plattform, Konfiguration und die Ordner der
// Delphi-Version und aus dem Installationsordner die BDS-Ordner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeProjectMacrosTests = class
  public
    [Test]
    procedure MacrosKnowProject;
    [Test]
    procedure MacrosKnowFoldersOfVersion;
    [Test]
    procedure RootDirectoryGivesBdsFolders;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathCheck,
  Atlas.IDE.Base.Platform.Projects.Macros;

function DemoContext: TAtlasProjectContext;
begin
  Result := Default(TAtlasProjectContext);
  Result.Project := 'C:\Projekte\Demo\Demo.dproj';
  Result.Platform := 'Win64';
  Result.Configuration := 'Debug';
  Result.BdsVersion := '37.0';
end;

{ TAtlasIdeProjectMacrosTests }

procedure TAtlasIdeProjectMacrosTests.MacrosKnowProject;
var
  mMacros: TAtlasPathMacros;
begin
  mMacros := TAtlasIdeProjectMacros.Read(DemoContext, '', '');
  Assert.AreEqual('Win64', mMacros.Value('Platform'));
  Assert.AreEqual('Debug', mMacros.Value('Config'));
  Assert.AreEqual('Demo', mMacros.Value('ProjectName'));
end;

procedure TAtlasIdeProjectMacrosTests.MacrosKnowFoldersOfVersion;
var
  mMacros: TAtlasPathMacros;
begin
  mMacros := TAtlasIdeProjectMacros.Read(DemoContext, '', '');
  Assert.IsTrue(mMacros.Value('BDSUSERDIR').EndsWith('Embarcadero\Studio\37.0'), mMacros.Value('BDSUSERDIR'));
  Assert.IsTrue(mMacros.Value('BDSCOMMONDIR').EndsWith('Embarcadero\Studio\37.0'), mMacros.Value('BDSCOMMONDIR'));
end;

procedure TAtlasIdeProjectMacrosTests.RootDirectoryGivesBdsFolders;
var
  mMacros: TAtlasPathMacros;
begin
  mMacros := TAtlasIdeProjectMacros.Read(DemoContext, '', 'C:\Studio\37.0\');
  Assert.AreEqual('C:\Studio\37.0\lib', mMacros.Value('BDSLIB'));
  Assert.AreEqual('C:\Studio\37.0\bin', mMacros.Value('BDSBIN'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeProjectMacrosTests);

end.
