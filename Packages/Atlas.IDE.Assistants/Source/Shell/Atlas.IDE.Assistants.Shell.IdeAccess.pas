/// <summary>Zugriffe der Shell auf die IDE für die KI-Assistenten über die Open Tools API und Base.</summary>
/// <remarks>
/// Zugriffe der Shell auf die IDE für die KI-Assistenten (#3093): Was die Features nur als Methodenreferenz kennen,
/// liest bzw. tut die Shell hier über die Open Tools API und Base: die Methode an einer Zeile aus dem vorhandenen
/// Gliederungsstand (KI-Protokoll, get_ide_context), den Stand des Editors für get_ide_context (#2050) und das Öffnen
/// des Projekts eines Build-Auftrags (#1904, #2895). Dazu die Dienste-Records der Features: TAtlasAccessServices
/// (Meldungen, Statusfeld, Editorpuffer, Änderungen, Projekte), TAtlasLinkHost (Editor, Vergleichsfenster und Menü der
/// Kopplung) und TAtlasInstructionsServices (Serverbefehl der Anweisungsdateien).</remarks>
unit Atlas.IDE.Assistants.Shell.IdeAccess;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Text.IdeContext,
  Atlas.IDE.Assistants.Access.Services,
  Atlas.IDE.Assistants.Access.Contract.Link,
  Atlas.IDE.Assistants.Instructions.Adapters.Command;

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
    /// <summary>Öffnet AProject nur für einen Build; das aktive Projekt bleibt. Liefert die Prozedur, die es danach
    /// ohne Rückfrage schließt; nil, wenn es schon offen war (#3932).</summary>
    class function OpenTemporary(const AProject: string): TProc; static;
    /// <summary>Editor, Auswahl, aktives Projekt und Reiter für get_ide_context; den Text einer Auswahl holt es nur
    /// bei geändertem Bereich neu.</summary>
    function ReadContext: TIdeContext;
    /// <summary>Bereich für Hinweise am Rand: das Hauptfenster der IDE, sonst der Arbeitsbereich.</summary>
    class function NoticeArea: TRect; static;
    /// <summary>Dienste der IDE für Eingänge, Protokoll und Kopplung.</summary>
    class function Services: TAtlasAccessServices; static;
    /// <summary>Wie Services, Meldungen aber als Warnung (Eingang der Änderungen).</summary>
    class function EditServices: TAtlasAccessServices; static;
    /// <summary>Editor, Vergleichsfenster und Menü für die Kopplung (neu je Start).</summary>
    class function LinkHost: TAtlasLinkHost; static;
    /// <summary>Meldungen und Serverbefehle für die Anweisungsdateien.</summary>
    class function InstructionsServices: TAtlasInstructionsServices; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Metrics.Values,
  Atlas.Plugin.StatusBar.Content,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Tabs,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.Base.Platform.StartOptions,
  Vcl.Forms,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.WorkspaceEdit,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Assistants.Access.ContextState,
  Atlas.IDE.Assistants.Access.Hosting.LinkEditor,
  Atlas.IDE.Assistants.Access.Hosting.LinkDiffView,
  Atlas.IDE.Assistants.Access.Hosting.LinkMenu,
  Atlas.IDE.Assistants.Shell.Settings,
  Atlas.IDE.Base.Foundation.Modules;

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

{ TAtlasAssistantsIdeAccess }

class function TAtlasAssistantsIdeAccess.MethodAt(const AFileName: string; ALine: Integer): string;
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

class procedure TAtlasAssistantsIdeAccess.OpenProject(const AProject, AGroup: string);
begin
  EnsureProjectOpen(AProject, AGroup);
  TAtlasIdeStartOptions.MakeActive(TAtlasIdeStartOptions.FindProject(AProject));
end;

class function TAtlasAssistantsIdeAccess.OpenTemporary(const AProject: string): TProc;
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
      FSelectionText, TAtlasAssistantsShellSettings.Current.AssistantsContextSelection,
      TAtlasAssistantsShellSettings.Current.AssistantsContextSelectionMax);
  end;
  Result.Project := ProjectOf;
  Result.Tabs := TAtlasEditorTabs.Ordered(TAtlasDirtyExport.OpenFiles);
end;

{ Dienste }

class function TAtlasAssistantsIdeAccess.NoticeArea: TRect;
begin
  Result := Screen.WorkAreaRect;
  if Application.MainForm <> nil then
  begin
    Result := Application.MainForm.BoundsRect;
  end;
end;

function ApplyEdit(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy; const AUndoName: string): string;
begin
  Result := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy, AUndoName).Error;
end;

class function TAtlasAssistantsIdeAccess.Services: TAtlasAccessServices;
begin
  Result := Default(TAtlasAccessServices);
  Result.Message := TAtlasIdeHost.Messages();
  Result.Warning := TAtlasIdeHost.Warnings();
  Result.StatusItem := TAtlasIdeHost.SetStatusItem;
  Result.Files := TAtlasIdeHost.EditorFiles;
  Result.ApplyEdit := ApplyEdit;
  Result.OpenProject := OpenProject;
  Result.OpenTemporary := OpenTemporary;
  Result.NoticeArea := NoticeArea;
end;

class function TAtlasAssistantsIdeAccess.EditServices: TAtlasAccessServices;
begin
  Result := Services;
  Result.Message := TAtlasIdeHost.Warnings();
end;

function OpenFiles: TArray<string>;
begin
  Result := TAtlasDirtyExport.OpenFiles;
end;

function ModifiedFiles: TArray<string>;
begin
  Result := TAtlasDirtyExport.ModifiedFiles;
end;

function Problems: TAtlasProblemStore;
begin
  Result := TAtlasProblemsController.Current;
end;

function CurrentText(AFileName: string): string;
begin
  Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
end;

class function TAtlasAssistantsIdeAccess.LinkHost: TAtlasLinkHost;
var
  mEditor: TAtlasLinkEditorServices;
begin
  mEditor := Default(TAtlasLinkEditorServices);
  mEditor.Files := TAtlasIdeHost.EditorFiles;
  mEditor.OpenFiles := OpenFiles;
  mEditor.ModifiedFiles := ModifiedFiles;
  mEditor.Problems := Problems;
  mEditor.CurrentText := CurrentText;
  Result := Default(TAtlasLinkHost);
  Result.Editor := TAtlasIdeLinkEditor.Create(mEditor);
  Result.NewDiff := TAtlasLinkDiffWindow.Factory();
  Result.Menu := TAtlasLinkStatusMenu.Create;
end;

function SessionRunning: Boolean;
begin
  Result := TAtlasIdeHost.ActiveSession <> nil;
end;

function RunInstructionsCommand(const AScope: IAtlasModuleScope; const ACommand, AArgumentsJson: string;
  ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasIdeHost.RunServerCommandAsync(AScope, TAtlasFeature.Server, ACommand, AArgumentsJson, ATimeoutMs,
    ADone);
end;

class function TAtlasAssistantsIdeAccess.InstructionsServices: TAtlasInstructionsServices;
begin
  Result := Default(TAtlasInstructionsServices);
  Result.Message := TAtlasIdeHost.Messages();
  Result.SessionRunning := SessionRunning;
  Result.RunCommand := RunInstructionsCommand;
end;

end.
