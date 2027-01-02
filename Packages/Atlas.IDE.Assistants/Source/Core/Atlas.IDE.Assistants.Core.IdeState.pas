/// <summary>Stand des Editors für die KI-Assistenten: Datei, Methode, Auswahl, aktives Projekt und Reiter.</summary>
/// <remarks>
/// Liest über die Open Tools API und den vorhandenen Gliederungsstand, was get_ide_context (#2050) und das KI-Protokoll
/// zeigen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Core.IdeState;

interface

uses
  Atlas.Text.IdeContext.Contract;

type
  TAtlasAssistantsIdeState = class
  private
    FSelectionRange: string;
    FSelectionText: string;
  public
    /// <summary>Methode an ALine (ab 1) in AFileName, wenn die Datei im oberen Editor steht; sonst ''.</summary>
    class function MethodAt(const AFileName: string; ALine: Integer): string; static;
    /// <summary>Editor, Auswahl, aktives Projekt und Reiter für get_ide_context; den Text einer Auswahl holt es nur
    /// bei geändertem Bereich oder Stand neu. ASelection: Text der Auswahl mitgeben, höchstens AMaxSelection Zeichen.
    /// </summary>
    function ReadContext(ASelection: Boolean; AMaxSelection: Integer): TIdeContext;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Text.IdeContext,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Metrics.Values,
  Atlas.Plugin.StatusBar.Content,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Editor.Tabs,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.ToolsApi.Files.DirtyExport;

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
  if (mSnapshot.Status = TAtlasOutlineStatus.Ready) and TPathKeys.Same(mSnapshot.FileName, AFileName) then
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

{ TAtlasAssistantsIdeState }

class function TAtlasAssistantsIdeState.MethodAt(const AFileName: string; ALine: Integer): string;
var
  mView: IOTAEditView;
begin
  Result := '';
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, AFileName) then
  begin
    Exit;
  end;
  Result := MethodIn(mView, AFileName, ALine - 1);
end;

function TAtlasAssistantsIdeState.ReadContext(ASelection: Boolean; AMaxSelection: Integer): TIdeContext;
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
    // Der Stand gehört dazu: Gleich langer anderer Text an derselben Stelle ändert den Bereich nicht.
    mRange := Format('%s|%d:%d-%d:%d|%d|%d', [Result.Editor.FileName, mBlock.StartingRow, mBlock.StartingColumn,
      mBlock.EndingRow, mBlock.EndingColumn, mBlock.Size, TAtlasEditorSnapshots.Get(mView).Version]);
    if mRange <> FSelectionRange then
    begin
      FSelectionRange := mRange;
      FSelectionText := mBlock.Text;
    end;
    Result.Selection := TIdeContexts.Selected(
      TIdeContexts.Range(mBlock.StartingRow, mBlock.StartingColumn, mBlock.EndingRow, mBlock.EndingColumn),
      FSelectionText, ASelection, AMaxSelection);
  end
  else
  begin
    FSelectionRange := '';
    FSelectionText := '';
  end;
  Result.Project := ProjectOf;
  Result.Tabs := TAtlasEditorTabs.Ordered(TAtlasDirtyExport.OpenFiles);
end;

end.
