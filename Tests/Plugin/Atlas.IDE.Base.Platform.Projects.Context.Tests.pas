unit Atlas.IDE.Base.Platform.Projects.Context.Tests;

// Projektkontext aus der laufenden IDE (Atlas.IDE.Base.Platform.Projects.Context, #396, #3536): Das Testprogramm läuft
// ohne IDE (BorlandIDEServices = nil) und ohne Projekt; geprüft werden die Antworten ohne Projekt und ohne
// Projektgruppe sowie die Werte für $(…) in Pfaden, die sich aus Kontext, Umgebung und den Ordnern der IDE ergeben.
// Konfigurationen und Optionen eines echten Projekts liefert nur die IDE und bleiben dem Handtest.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TIdeProjectContextTests = class
  public
    [Test]
    procedure ReadWithoutProjectIsTheDefaultContext;
    [Test]
    procedure GroupWithoutIdeIsEmpty;
    [Test]
    procedure ConfigurationValueWithoutProjectIsEmpty;
    [Test]
    procedure ConfigurationsWithoutProjectAreEmpty;
    [Test]
    procedure HasConfigurationWithoutProjectIsFalse;
    [Test]
    procedure BuildConfigurationWithoutProjectIsNil;
    [Test]
    procedure VersionWithoutProjectIsEmpty;
    [Test]
    procedure MacrosCarryProjectPlatformAndConfiguration;
    [Test]
    procedure MacrosOfAnEmptyContextKnowNoProject;
    [Test]
    procedure MacrosFallBackToTheProcessEnvironment;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathCheck,
  Atlas.IDE.Base.Platform.Projects.Context;

{ TIdeProjectContextTests }

procedure TIdeProjectContextTests.ReadWithoutProjectIsTheDefaultContext;
var
  mContext: TAtlasProjectContext;
begin
  mContext := TAtlasIdeProjectContext.Read(nil);
  Assert.AreEqual('', mContext.Project);
  Assert.AreEqual('', mContext.Configuration);
  Assert.AreEqual('', mContext.Platform);
  Assert.AreEqual(0, Integer(Length(mContext.Defines)));
  Assert.AreEqual(0, Integer(Length(mContext.SearchPaths)));
  Assert.AreEqual(0, Integer(Length(mContext.LibraryPaths)));
end;

procedure TIdeProjectContextTests.GroupWithoutIdeIsEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIdeProjectContext.Group)));
end;

procedure TIdeProjectContextTests.ConfigurationValueWithoutProjectIsEmpty;
begin
  Assert.AreEqual('', TAtlasIdeProjectContext.ConfigurationValue(nil, '', '', 'DCC_Define'));
  Assert.AreEqual('', TAtlasIdeProjectContext.ConfigurationValue(nil, 'Release', 'Win64', 'DCC_UnitSearchPath'));
end;

procedure TIdeProjectContextTests.ConfigurationsWithoutProjectAreEmpty;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIdeProjectContext.Configurations(nil))));
end;

procedure TIdeProjectContextTests.HasConfigurationWithoutProjectIsFalse;
begin
  Assert.IsFalse(TAtlasIdeProjectContext.HasConfiguration(nil, 'Debug'));
  Assert.IsFalse(TAtlasIdeProjectContext.HasConfiguration(nil, ''));
end;

procedure TIdeProjectContextTests.BuildConfigurationWithoutProjectIsNil;
begin
  Assert.IsTrue(TAtlasIdeProjectContext.BuildConfiguration(nil, '') = nil);
  Assert.IsTrue(TAtlasIdeProjectContext.BuildConfiguration(nil, 'Release') = nil);
end;

procedure TIdeProjectContextTests.VersionWithoutProjectIsEmpty;
begin
  Assert.AreEqual('', TAtlasIdeProjectContext.Version(nil, '', ''));
  Assert.AreEqual('', TAtlasIdeProjectContext.Version(nil, 'Release', 'Win64'));
end;

procedure TIdeProjectContextTests.MacrosCarryProjectPlatformAndConfiguration;
var
  mContext: TAtlasProjectContext;
  mMacros: TAtlasPathMacros;
begin
  mContext := Default(TAtlasProjectContext);
  mContext.Project := 'C:\Work\App\App.dproj';
  mContext.Platform := 'Win64';
  mContext.Configuration := 'Release';
  mMacros := TAtlasIdeProjectContext.Macros(mContext);
  Assert.AreEqual('Win64', mMacros.Value('Platform'));
  Assert.AreEqual('Release', mMacros.Value('Config'));
  Assert.AreEqual('App', mMacros.Value('ProjectName'));
  Assert.AreEqual('C:\Work\App', ExcludeTrailingPathDelimiter(mMacros.Value('ProjectDir')));
end;

procedure TIdeProjectContextTests.MacrosOfAnEmptyContextKnowNoProject;
begin
  Assert.AreEqual('', TAtlasIdeProjectContext.Macros(Default(TAtlasProjectContext)).Value('ProjectName'));
end;

procedure TIdeProjectContextTests.MacrosFallBackToTheProcessEnvironment;
var
  mName: string;
begin
  mName := 'SystemRoot';
  Assert.AreEqual(GetEnvironmentVariable(mName),
    TAtlasIdeProjectContext.Macros(Default(TAtlasProjectContext)).Value(mName));
end;

end.
