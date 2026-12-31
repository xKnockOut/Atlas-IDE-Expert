/// <summary>Projekte beim Bauen: Anzeigename und das Projekt, das ein Lauf baut.</summary>
/// <remarks>Rechnung ohne Open Tools API für die Shell und die Features des Moduls (Bau-Zwilling #2303).</remarks>
unit Atlas.IDE.Build.Framework.Projects.Names;

interface

type
  TAtlasBuildProjects = class
  public
    /// <summary>Name des Projekts AProjectFile ohne Pfad und Endung.</summary>
    class function Title(const AProjectFile: string): string; static;
    /// <summary>Was ein Lauf baut: die offene Gruppe AGroup, wenn sie als Datei gespeichert ist (die Vorgabegruppe der
    /// IDE hat nur einen Namen), sonst das aktive Projekt AActive.</summary>
    class function ToBuild(const AGroup, AActive: string): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasBuildProjects }

class function TAtlasBuildProjects.Title(const AProjectFile: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AProjectFile), '');
end;

class function TAtlasBuildProjects.ToBuild(const AGroup, AActive: string): string;
begin
  Result := AActive;
  if SameText(ExtractFileExt(AGroup), '.groupproj') and FileExists(AGroup) then
  begin
    Result := AGroup;
  end;
end;

end.
