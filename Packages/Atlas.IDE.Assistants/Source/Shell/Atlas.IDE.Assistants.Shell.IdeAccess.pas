unit Atlas.IDE.Assistants.Shell.IdeAccess;

// Zugriffe der Shell auf die IDE für die KI-Assistenten (#3093): Was die Features nur als Methodenreferenz kennen,
// liest bzw. tut die Shell hier über die Open Tools API und Base: die Methode an einer Zeile aus dem vorhandenen
// Gliederungsstand (KI-Protokoll, get_ide_context), den Stand des Editors für get_ide_context (#2050) und das Öffnen
// des Projekts eines Build-Auftrags (#1904, #2895).

interface

uses
  Atlas.Text.IdeContext;

type
  TAtlasAssistantsIdeAccess = class
  private
    FSelectionRange: string;
    FSelectionText: string;
  public
    /// <summary>Methode an ALine (ab 1) in AFileName, wenn die Datei im oberen Editor steht; sonst ''.</summary>
    class function MethodAt(const AFileName: string; ALine: Integer): string; static;
    /// <summary>Öffnet AProject, wenn es nicht offen ist (mit AGroup die ganze Projektgruppe, sonst zur aktuellen
    /// Gruppe hinzu), und macht es zum aktiven Projekt der Gruppe.</summary>
    class procedure OpenProject(const AProject, AGroup: string); static;
    /// <summary>Editor, Auswahl, aktives Projekt und Reiter für get_ide_context; den Text einer Auswahl holt es nur
    /// bei geändertem Bereich neu.</summary>
    function ReadContext: TIdeContext;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Core.EditorServices.Metrics,
  Atlas.Core.StatusBar.Content,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Tabs,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Files.DirtyExport,
  Atlas.IDE.Foundation.StartOptions,
  Atlas.IDE.Assistants.Access.ContextState;

/// <summary>Qualifizierter Name der Methode an ALine (0-basiert) aus dem Gliederungsstand von AView; '' ohne.
/// </summary>
function MethodIn(const AView: IOTAEditView; const AFileName: string; ALine: Integer): string;
var
  mSnapshot: TAtlasOutlineSnapshot;
  mMethod: TAtlasStatusMethod;
begin
  Result := '';
  if not TAtlasIdeOutlineCache.IsPascal(AFileName) then
  begin
    Exit;
  end;
  mSnapshot := TAtlasIdeOutlineCache.Refresh(AView);
  if (mSnapshot.Status = TAtlasOutlineStatus.Ready) and SameText(mSnapshot.FileName, AFileName) then
  begin
    mMethod := TAtlasStatusBarContent.MethodAt(mSnapshot.Nodes, ALine, Default(TAtlasFileMetrics), False);
    if mMethod.Found then
    begin
      Result := mMethod.Name;
    end;
  end;
end;

function EditorOf(const AView: IOTAEditView): TIdeContextEditor;
begin
  Result := Default(TIdeContextEditor);
  if (AView = nil) or (AView.Buffer = nil) or (AView.Buffer.FileName = '') then
  begin
    Exit;
  end;
  Result.Known := True;
  Result.FileName := AView.Buffer.FileName;
  Result.Line := AView.CursorPos.Line;
  Result.Column := AView.CursorPos.Col;
  Result.Modified := AView.Buffer.IsModified;
  Result.Method := MethodIn(AView, Result.FileName, Result.Line - 1);
end;

function ProjectOf: TIdeContextProject;
var
  mModules: IOTAModuleServices;
  mProject: IOTAProject;
  mGroup: IOTAProjectGroup;
begin
  Result := Default(TIdeContextProject);
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mProject := mModules.GetActiveProject;
  if mProject <> nil then
  begin
    Result.FileName := mProject.FileName;
    Result.Configuration := mProject.CurrentConfiguration;
    Result.Platform := mProject.CurrentPlatform;
  end;
  mGroup := mModules.MainProjectGroup;
  if mGroup <> nil then
  begin
    Result.Group := mGroup.FileName;
  end;
end;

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

{ TAtlasAssistantsIdeAccess }

class function TAtlasAssistantsIdeAccess.MethodAt(const AFileName: string; ALine: Integer): string;
var
  mView: IOTAEditView;
begin
  Result := '';
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or not SameText(mView.Buffer.FileName, AFileName) then
  begin
    Exit;
  end;
  Result := MethodIn(mView, AFileName, ALine - 1);
end;

class procedure TAtlasAssistantsIdeAccess.OpenProject(const AProject, AGroup: string);
begin
  EnsureProjectOpen(AProject, AGroup);
  TAtlasIdeStartOptions.MakeActive(TAtlasIdeStartOptions.FindProject(AProject));
end;

function TAtlasAssistantsIdeAccess.ReadContext: TIdeContext;
var
  mView: IOTAEditView;
  mBlock: IOTAEditBlock;
  mRange: string;
begin
  Result := Default(TIdeContext);
  mView := TAtlasEditorBuffer.ActiveView;
  Result.Editor := EditorOf(mView);
  mBlock := nil;
  if mView <> nil then
  begin
    mBlock := mView.Block;
  end;
  if (mBlock <> nil) and mBlock.IsValid and (mBlock.Size > 0) then
  begin
    // Text nur bei geändertem Bereich neu holen: Große Auswahlen kosten sonst bei jedem Takt.
    mRange := Format('%s|%d:%d-%d:%d|%d', [Result.Editor.FileName, mBlock.StartingRow, mBlock.StartingColumn,
      mBlock.EndingRow, mBlock.EndingColumn, mBlock.Size]);
    if mRange <> FSelectionRange then
    begin
      FSelectionRange := mRange;
      FSelectionText := mBlock.Text;
    end;
    Result.Selection := TAtlasAssistantContext.Selection(
      TAtlasAssistantContext.Range(mBlock.StartingRow, mBlock.StartingColumn, mBlock.EndingRow, mBlock.EndingColumn),
      FSelectionText, TAtlasSettings.Current.AssistantsContextSelection,
      TAtlasSettings.Current.AssistantsContextSelectionMax);
  end;
  Result.Project := ProjectOf;
  Result.Tabs := TAtlasEditorTabs.Ordered(TAtlasDirtyExport.OpenFiles);
end;

end.
