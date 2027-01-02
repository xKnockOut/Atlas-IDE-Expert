unit Atlas.IDE.Editor.Refactoring.Internals.MissingUnitAction.Tests;

// „Unit nicht gefunden“: Meldungen beim Ergänzen des Suchpfads (#550, #4624).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TMissingUnitActionTests = class
  public
    /// <summary>Fehlt die Basis, nennt die Meldung „alle Konfigurationen“ statt eines leeren Namens.</summary>
    [Test]
    procedure MissingBaseConfigurationIsNamed;
    /// <summary>Eine genannte Konfiguration steht mit ihrem Namen in der Meldung.</summary>
    [Test]
    procedure MissingConfigurationIsNamed;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Internals.MissingUnitAction,
  Atlas.IDE.Editor.Refactoring.Internals.Texts;

type
  /// <summary>Projektgruppe mit jedem Projekt, aber ohne Konfigurationen.</summary>
  TProjectsWithoutConfigurations = class(TInterfacedObject, IAtlasRefactoringProjects)
  public
    /// <inheritdoc/>
    function ProjectOf(const AFileName: string): string;
    /// <inheritdoc/>
    function HasProject(const AProject: string): Boolean;
    /// <inheritdoc/>
    function HasConfiguration(const AProject, AConfiguration: string): Boolean;
    /// <inheritdoc/>
    function OptionValue(const AProject, AConfiguration, AName: string; AInherited: Boolean): string;
    /// <inheritdoc/>
    procedure SetOption(const AProject, AConfiguration, AName, AValue: string);
    /// <inheritdoc/>
    function ContainsFile(const AProject, AFileName: string): Boolean;
    /// <inheritdoc/>
    procedure AddFile(const AProject, AFileName: string);
  end;

{ TProjectsWithoutConfigurations }

function TProjectsWithoutConfigurations.ProjectOf(const AFileName: string): string;
begin
  Result := '';
end;

function TProjectsWithoutConfigurations.HasProject(const AProject: string): Boolean;
begin
  Result := True;
end;

function TProjectsWithoutConfigurations.HasConfiguration(const AProject, AConfiguration: string): Boolean;
begin
  Result := False;
end;

function TProjectsWithoutConfigurations.OptionValue(const AProject, AConfiguration, AName: string;
  AInherited: Boolean): string;
begin
  Result := '';
end;

procedure TProjectsWithoutConfigurations.SetOption(const AProject, AConfiguration, AName, AValue: string);
begin
  raise EInvalidOp.Create('Ohne Konfiguration wird nichts geschrieben');
end;

function TProjectsWithoutConfigurations.ContainsFile(const AProject, AFileName: string): Boolean;
begin
  Result := False;
end;

procedure TProjectsWithoutConfigurations.AddFile(const AProject, AFileName: string);
begin
  raise EInvalidOp.Create('Der Suchpfad nimmt keine Datei auf');
end;

/// <summary>Meldung von atlas.addSearchPath mit AArguments, wenn dem Projekt die Konfiguration fehlt.</summary>
function MessageFor(const AArguments: string): string;
var
  mServices: TAtlasRefactoringServices;
  mMessage: string;
begin
  mServices := Default(TAtlasRefactoringServices);
  mServices.Projects := TProjectsWithoutConfigurations.Create;
  mMessage := '';
  TAtlasIdeMissingUnit.AddSearchPath(mServices, AArguments,
    procedure(AText: string)
    begin
      mMessage := mMessage + AText;
    end);
  Result := mMessage;
end;

{ TMissingUnitActionTests }

procedure TMissingUnitActionTests.MissingBaseConfigurationIsNamed;
begin
  Assert.AreEqual(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitConfigNotFound,
    [TAtlasRefactoringStrings.Text(TAtlasRefactoringTextId.MissingUnitAllConfigs), 'App.dproj']),
    MessageFor('["App.dproj", "Lib", "Base"]'));
end;

procedure TMissingUnitActionTests.MissingConfigurationIsNamed;
begin
  Assert.AreEqual(TAtlasRefactoringStrings.Fmt(TAtlasRefactoringTextId.MissingUnitConfigNotFound,
    ['Release', 'App.dproj']), MessageFor('["App.dproj", "Lib", "Release"]'));
end;

initialization
  TDUnitX.RegisterTestFixture(TMissingUnitActionTests);

end.
