/// <summary>Tests von Core.ProjectInstallation: Delphi-Installation zu einer Projektdatei (#3932).</summary>
unit Core.ProjectInstallation.Tests;

interface

uses
  DUnitX.TestFramework,
  Core.Workspace.Setup;

type
  /// <summary>Tests von TProjectInstallation mit einem Projekt auf der Platte und erfundenen Installationen.</summary>
  [TestFixture]
  TProjectInstallationTests = class
  private
    /// <summary>Temporärer Ordner.</summary>
    FFolder: string;
    /// <summary>Projekt mit der ProjectVersion von Delphi 12.</summary>
    FProject: string;
    /// <summary>Installierte Versionen AVersions; mit AUnreadable löst das Lesen der Installation EProjectError aus.
    /// </summary>
    function Factories(const AVersions: TArray<string>; AUnreadable: Boolean): TCoreWorkspaceFactories;
  public
    /// <summary>Schreibt das Projekt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht den Ordner.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>delphiVersion geht vor, sonst zählt die ProjectVersion; die Pfade kommen von dieser Version.</summary>
    [Test]
    [TestCase('Konfiguriert', '22.0,22.0')]
    [TestCase('Projekt', ',23.0')]
    procedure ChoosesConfiguredThenProjectVersion(const AConfigured, AExpected: string);
    /// <summary>Ohne Installation bleibt die erwartete Version; Pfade und Wurzel fehlen.</summary>
    [Test]
    procedure WithoutInstallationNamesVersionOnly;
    /// <summary>Fehlt die Projektdatei (Eintrag einer Gruppe), gilt die neueste Installation.</summary>
    [Test]
    procedure MissingProjectTakesTheNewest;
    /// <summary>Eine unlesbare Installation zählt wie keine.</summary>
    [Test]
    procedure UnreadableInstallationHasNoPaths;
    /// <summary>ReadProject setzt die Variablen der Installation ein.</summary>
    [Test]
    procedure ReadProjectUsesVariables;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Tests.TempFolder,
  Core.ProjectInstallation;

type
  /// <summary>Installation, deren $(BDS) die Version nennt.</summary>
  TVersionInstallation = class(TInterfacedObject, ILibraryPathProvider)
  private
    /// <summary>Version der Installation.</summary>
    FVersion: string;
  public
    /// <summary>Installation der Version AVersion.</summary>
    constructor Create(const AVersion: string);
    /// <summary>Keine Suchpfade.</summary>
    function LibraryPaths(const APlatform: string): TArray<string>;
    /// <summary>Keine Quellpfade.</summary>
    function BrowsingPaths(const APlatform: string): TArray<string>;
    /// <summary>$(BDS) als „bds-Version“.</summary>
    function Variables: TArray<TPair<string, string>>;
  end;

constructor TVersionInstallation.Create(const AVersion: string);
begin
  inherited Create;
  FVersion := AVersion;
end;

function TVersionInstallation.LibraryPaths(const APlatform: string): TArray<string>;
begin
  Result := nil;
end;

function TVersionInstallation.BrowsingPaths(const APlatform: string): TArray<string>;
begin
  Result := nil;
end;

function TVersionInstallation.Variables: TArray<TPair<string, string>>;
begin
  Result := [TPair<string, string>.Create('BDS', 'bds-' + FVersion)];
end;

{ TProjectInstallationTests }

procedure TProjectInstallationTests.Setup;
const
  /// <summary>Kleine Projektdatei.</summary>
  cProject = '<Project><PropertyGroup><ProjectVersion>20.1</ProjectVersion><MainSource>App.dpr</MainSource>' +
    '<DCC_UnitSearchPath>$(BDS)/quellen</DCC_UnitSearchPath></PropertyGroup></Project>';
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-installation-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(FFolder);
  FProject := TPath.Combine(FFolder, 'App.dproj');
  TFile.WriteAllText(FProject, cProject);
end;

procedure TProjectInstallationTests.TearDown;
begin
  FProject := '';
  TTestTempFolder.Remove(FFolder);
end;

function TProjectInstallationTests.Factories(const AVersions: TArray<string>;
  AUnreadable: Boolean): TCoreWorkspaceFactories;
begin
  Result := Default(TCoreWorkspaceFactories);
  Result.InstalledVersions :=
    function: TArray<string>
    begin
      Result := AVersions;
    end;
  Result.Installation :=
    function(const AVersion: string): ILibraryPathProvider
    begin
      if AUnreadable then
      begin
        raise EProjectError.Create('nicht lesbar');
      end;
      Result := TVersionInstallation.Create(AVersion);
    end;
end;

procedure TProjectInstallationTests.ChoosesConfiguredThenProjectVersion(const AConfigured, AExpected: string);
var
  mFound: TProjectInstallation;
begin
  mFound := TProjectInstallation.Choose(FProject, AConfigured, Factories(['22.0', '23.0', '37.0'], False));
  Assert.AreEqual(AExpected, mFound.Version);
  Assert.AreEqual('bds-' + AExpected, mFound.BdsRoot);
end;

procedure TProjectInstallationTests.WithoutInstallationNamesVersionOnly;
var
  mFound: TProjectInstallation;
begin
  mFound := TProjectInstallation.Choose(FProject, '', Factories(nil, False));
  Assert.AreEqual('23.0', mFound.Version);
  Assert.IsTrue(mFound.Paths = nil);
  Assert.AreEqual('', mFound.BdsRoot);
  Assert.AreEqual('App.dpr', ExtractFileName(mFound.ReadProject(FProject, '', '').MainSource));
end;

procedure TProjectInstallationTests.MissingProjectTakesTheNewest;
var
  mInstallation: TProjectInstallation;
begin
  mInstallation := TProjectInstallation.Choose(FProject + '.weg', '', Factories(['22.0', '23.0'], False));
  Assert.AreEqual('23.0', mInstallation.Version);
  Assert.IsTrue(mInstallation.Paths <> nil);
end;

procedure TProjectInstallationTests.UnreadableInstallationHasNoPaths;
var
  mFound: TProjectInstallation;
begin
  mFound := TProjectInstallation.Choose(FProject, '', Factories(['23.0'], True));
  Assert.AreEqual('23.0', mFound.Version);
  Assert.IsTrue(mFound.Paths = nil);
end;

procedure TProjectInstallationTests.ReadProjectUsesVariables;
var
  mPaths: string;
begin
  mPaths := string.Join(';', TProjectInstallation.Choose(FProject, '', Factories(['23.0'], False)).ReadProject(
    FProject, '', '').SearchPaths);
  Assert.Contains(mPaths, 'bds-23.0');
end;

initialization
  TDUnitX.RegisterTestFixture(TProjectInstallationTests);

end.
