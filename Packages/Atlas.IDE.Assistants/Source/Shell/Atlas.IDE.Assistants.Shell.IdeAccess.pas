/// <summary>Zugriffe der Shell auf die IDE für die KI-Assistenten über die Open Tools API und Base.</summary>
/// <remarks>
/// Zugriffe der Shell auf die IDE für die KI-Assistenten (#3093): Was die Features nur als Methodenreferenz kennen,
/// setzt die Shell hier zu ihren Dienste-Records zusammen: TAtlasAccessServices (Meldungen, Statusfeld, Editorpuffer,
/// Änderungen, Projekte), TAtlasLinkHost (Editor, Vergleichsfenster und Menü der Kopplung) und
/// TAtlasInstructionsServices (Serverbefehl der Anweisungsdateien). Den Stand des Editors liest
/// Atlas.IDE.Assistants.Core.IdeState, Projekte öffnet Atlas.IDE.Assistants.Core.Projects.</remarks>
unit Atlas.IDE.Assistants.Shell.IdeAccess;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Assistants.Access.Contract.Services,
  Atlas.IDE.Assistants.Access.Contract.Link,
  Atlas.IDE.Assistants.Instructions.Adapters.Command;

type
  TAtlasAssistantsIdeAccess = class
  public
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
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Files.DirtyExport,
  Vcl.Forms,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Problems.Store,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.ToolsApi.Problems.Controller,
  Atlas.IDE.Assistants.Core.Projects,
  Atlas.IDE.Assistants.Access.Hosting.LinkEditor,
  Atlas.IDE.Assistants.Access.Hosting.LinkDiffView,
  Atlas.IDE.Assistants.Access.Hosting.LinkMenu,
  Atlas.IDE.Base.Foundation.Modules;

{ TAtlasAssistantsIdeAccess }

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
  Result.OpenProject := TAtlasAssistantsProjects.Open;
  Result.OpenTemporary := TAtlasAssistantsProjects.OpenTemporary;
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
