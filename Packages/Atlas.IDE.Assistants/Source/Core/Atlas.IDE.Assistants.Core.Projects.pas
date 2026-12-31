/// <summary>Projekte für die Aufträge der KI-Assistenten in der IDE öffnen, aktivieren und wieder schließen.</summary>
/// <remarks>
/// Öffnet das Projekt eines Build-Auftrags über die Open Tools API (#1904, #2895), dauerhaft oder nur für den Build
/// (#3932). Eingriffe in die IDE laufen über TAtlasGuard.RunIde. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Core.Projects;

interface

uses
  System.SysUtils;

type
  TAtlasAssistantsProjects = class
  public
    /// <summary>Öffnet AProject, wenn es nicht offen ist (mit AGroup die ganze Projektgruppe, sonst zur aktuellen
    /// Gruppe hinzu), und macht es zum aktiven Projekt der Gruppe.</summary>
    class procedure Open(const AProject, AGroup: string); static;
    /// <summary>Öffnet AProject nur für einen Build; das aktive Projekt bleibt. Liefert die Prozedur, die es danach
    /// ohne Rückfrage schließt; nil, wenn es schon offen war (#3932).</summary>
    class function OpenTemporary(const AProject: string): TProc; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Projects.StartOptions;

/// <summary>Öffnet AProject, wenn es nicht offen ist: mit AGroup die ganze Projektgruppe (dann sind alle ihre
/// Projekte offen), sonst das Projekt zur aktuellen Gruppe hinzu.</summary>
procedure EnsureProjectOpen(const AProject, AGroup: string);
var
  mModules: IOTAModuleServices;
  mActions: IOTAActionServices;
begin
  if Supports(BorlandIDEServices, IOTAModuleServices, mModules) and (mModules.FindModule(AProject) <> nil) then
  begin
    Exit;
  end;
  if not Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    Exit;
  end;
  if (AGroup <> '') and FileExists(AGroup) then
  begin
    TAtlasGuard.RunIde(
      procedure
      begin
        mActions.OpenProject(AGroup, True);
      end);
  end
  else if FileExists(AProject) then
  begin
    TAtlasGuard.RunIde(
      procedure
      begin
        mActions.OpenProject(AProject, False);
      end);
  end;
end;

/// <summary>Schließt AProject ohne Rückfrage; in der offenen Projektgruppe fehlt es danach wieder.</summary>
procedure CloseProject(const AProject: string);
var
  mProject: IOTAProject;
begin
  mProject := TAtlasIdeStartOptions.FindProject(AProject);
  if mProject = nil then
  begin
    Exit;
  end;
  TAtlasGuard.RunIde(
    procedure
    begin
      mProject.CloseModule(True);
    end);
end;

{ TAtlasAssistantsProjects }

class procedure TAtlasAssistantsProjects.Open(const AProject, AGroup: string);
begin
  EnsureProjectOpen(AProject, AGroup);
  TAtlasIdeStartOptions.MakeActive(TAtlasIdeStartOptions.FindProject(AProject));
end;

class function TAtlasAssistantsProjects.OpenTemporary(const AProject: string): TProc;
var
  mActive: IOTAProject;
  mBefore: string;
begin
  Result := nil;
  if TAtlasIdeStartOptions.FindProject(AProject) <> nil then
  begin
    Exit;
  end;
  mBefore := '';
  mActive := TAtlasIdeStartOptions.ActiveProject;
  if mActive <> nil then
  begin
    mBefore := mActive.FileName;
  end;
  EnsureProjectOpen(AProject, '');
  TAtlasIdeStartOptions.MakeActive(TAtlasIdeStartOptions.FindProject(mBefore));
  Result :=
    procedure
    begin
      CloseProject(AProject);
      TAtlasIdeStartOptions.MakeActive(TAtlasIdeStartOptions.FindProject(mBefore));
    end;
end;

end.
