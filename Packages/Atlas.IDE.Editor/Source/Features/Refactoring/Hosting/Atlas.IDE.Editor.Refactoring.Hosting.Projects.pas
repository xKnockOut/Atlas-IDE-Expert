/// <summary>Projekte der offenen Gruppe für die Refactorings über die Open Tools API: Optionen und Dateien.</summary>
/// <remarks>
/// Projekte der offenen Gruppe für die Refactorings (#3093) über die Open Tools API: Optionen der Konfigurationen
/// lesen und setzen, Dateien aufnehmen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Hosting.Projects;

interface

uses
  Atlas.IDE.Editor.Refactoring.Contract;

type
  TAtlasRefactoringProjectsHost = record
  public
    /// <summary>Neuer Zugang zu den Projekten der IDE.</summary>
    class function New: IAtlasRefactoringProjects; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.ToolsApi.Files.Service;

type
  TRefactoringProjects = class(TInterfacedObject, IAtlasRefactoringProjects)
  private
    /// <summary>Projekt AProject der Gruppe; wirft, wenn es fehlt.</summary>
    class function ProjectNamed(const AProject: string): IOTAProject; static;
    /// <summary>Konfiguration AConfiguration ('' = Basis) von AProject; nil, wenn es sie nicht gibt.</summary>
    class function ConfigurationOf(const AProject: IOTAProject; const AConfiguration: string):
      IOTABuildConfiguration; static;
    /// <summary>Wie ConfigurationOf; wirft, wenn Projekt oder Konfiguration fehlen.</summary>
    class function ExistingConfiguration(const AProject, AConfiguration: string): IOTABuildConfiguration; static;
  public
    function ProjectOf(const AFileName: string): string;
    function HasProject(const AProject: string): Boolean;
    function HasConfiguration(const AProject, AConfiguration: string): Boolean;
    function OptionValue(const AProject, AConfiguration, AName: string; AInherited: Boolean): string;
    procedure SetOption(const AProject, AConfiguration, AName, AValue: string);
    function ContainsFile(const AProject, AFileName: string): Boolean;
    procedure AddFile(const AProject, AFileName: string);
  end;

{ TRefactoringProjects }

class function TRefactoringProjects.ProjectNamed(const AProject: string): IOTAProject;
begin
  Result := TAtlasIdeFiles.GroupProject(AProject);
  if Result = nil then
  begin
    raise EArgumentException.CreateFmt('%s', [ExtractFileName(AProject)]);
  end;
end;

class function TRefactoringProjects.ConfigurationOf(const AProject: IOTAProject; const AConfiguration: string):
  IOTABuildConfiguration;
var
  mConfigurations: IOTAProjectOptionsConfigurations;
  mIndex: Integer;
begin
  Result := nil;
  if not Supports(AProject.ProjectOptions, IOTAProjectOptionsConfigurations, mConfigurations) then
  begin
    Exit;
  end;
  if AConfiguration = '' then
  begin
    Result := mConfigurations.BaseConfiguration;
    Exit;
  end;
  for mIndex := 0 to mConfigurations.ConfigurationCount - 1 do
  begin
    if SameText(mConfigurations.Configurations[mIndex].Name, AConfiguration) then
    begin
      Result := mConfigurations.Configurations[mIndex];
      Exit;
    end;
  end;
end;

class function TRefactoringProjects.ExistingConfiguration(const AProject, AConfiguration: string):
  IOTABuildConfiguration;
begin
  Result := ConfigurationOf(ProjectNamed(AProject), AConfiguration);
  if Result = nil then
  begin
    raise EArgumentException.CreateFmt('%s: %s', [ExtractFileName(AProject), AConfiguration]);
  end;
end;

function TRefactoringProjects.ProjectOf(const AFileName: string): string;
var
  mProject: IOTAProject;
begin
  Result := '';
  mProject := TAtlasIdeFiles.GroupProject(TAtlasIdeFiles.ProjectOfFile(AFileName));
  if mProject <> nil then
  begin
    Result := mProject.FileName;
  end;
end;

function TRefactoringProjects.HasProject(const AProject: string): Boolean;
begin
  Result := TAtlasIdeFiles.GroupProject(AProject) <> nil;
end;

function TRefactoringProjects.HasConfiguration(const AProject, AConfiguration: string): Boolean;
var
  mProject: IOTAProject;
begin
  mProject := TAtlasIdeFiles.GroupProject(AProject);
  Result := (mProject <> nil) and (ConfigurationOf(mProject, AConfiguration) <> nil);
end;

function TRefactoringProjects.OptionValue(const AProject, AConfiguration, AName: string;
  AInherited: Boolean): string;
begin
  Result := ExistingConfiguration(AProject, AConfiguration).GetValue(AName, AInherited);
end;

procedure TRefactoringProjects.SetOption(const AProject, AConfiguration, AName, AValue: string);
begin
  ExistingConfiguration(AProject, AConfiguration).SetValue(AName, AValue);
  ProjectNamed(AProject).MarkModified;
end;

function TRefactoringProjects.ContainsFile(const AProject, AFileName: string): Boolean;
var
  mProject: IOTAProject;
begin
  mProject := TAtlasIdeFiles.GroupProject(AProject);
  Result := (mProject <> nil) and (mProject.FindModuleInfo(AFileName) <> nil);
end;

procedure TRefactoringProjects.AddFile(const AProject, AFileName: string);
begin
  ProjectNamed(AProject).AddFile(AFileName, True);
end;

{ TAtlasRefactoringProjectsHost }

class function TAtlasRefactoringProjectsHost.New: IAtlasRefactoringProjects;
begin
  Result := TRefactoringProjects.Create;
end;

end.
