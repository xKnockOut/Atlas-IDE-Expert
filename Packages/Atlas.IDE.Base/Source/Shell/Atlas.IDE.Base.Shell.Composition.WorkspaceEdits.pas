/// <summary>Verdrahtung der Änderungen des Servers im Editor (TAtlasIdeWorkspaceEdit, Ergebnisfenster).</summary>
/// <remarks>
/// Verdrahtung der Änderungen des Servers im Editor: Umgebung, Änderungsprotokoll und Meldung an die Module vor jedem
/// Umbau (IAtlasCodeEditsListener, #4005) für TAtlasIdeWorkspaceEdit, Editorstand und Abgleich der Puffer für die
/// Befehle des Ergebnisfensters (TAtlasIdeResults.UseEditing).</remarks>
unit Atlas.IDE.Base.Shell.Composition.WorkspaceEdits;

interface

/// <summary>Umgebung, Änderungsprotokoll, Meldung an die Module und Editorzugriff des Ergebnisfensters einsetzen.
/// </summary>
procedure InstallWorkspaceEdits;
/// <summary>Alles aus InstallWorkspaceEdits zurücknehmen.</summary>
procedure RevokeWorkspaceEdits;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Adapters.EditEnvironment,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.ToolsApi.CodeEdits.Rename,
  Atlas.ToolsApi.Results.Commands,
  Atlas.IDE.Base.Shell.Composition.HostAdapters,
  Atlas.IDE.Base.Shell.Composition.Undo;

/// <summary>Änderungsprotokoll von Base für das Anwenden von Änderungen des Servers.</summary>
function WorkspaceUndo: TAtlasWorkspaceUndo;
begin
  Result.NewTarget :=
    function: IAtlasUndoTarget
    begin
      Result := NewUndoTarget;
    end;
  Result.Add :=
    procedure(const AAction: string; const AFiles: TArray<TAtlasFileChange>)
    begin
      RecordChange(AAction, AFiles);
    end;
end;

/// <summary>Meldet einen Umbau vor der ersten Änderung an die Module.</summary>
function AnnounceToModules: TAtlasWorkspaceChangesProc;
begin
  Result :=
    procedure(const AAction: string; const AFiles: TArray<TAtlasFileChange>)
    var
      mFailure: string;
    begin
      for mFailure in TAtlasModuleContributions.BeforeCodeEdits(AtlasModuleRegistry, AAction, AFiles) do
      begin
        TAtlasGuard.Log('Umbau im Modul nicht verarbeitet: ' + mFailure); // german-ok: Protokollzeile
      end;
    end;
end;

/// <summary>Text und Abgleich der Puffer für die Befehle des Ergebnisfensters (TAtlasIdeResults.UseEditing).
/// </summary>
function ResultsEditing: TAtlasResultsEditing;
begin
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
    end;
  Result.SyncOpenBuffers :=
    procedure(ASession: TLspSession)
    begin
      TAtlasIdeRename.SyncOpenBuffers(ASession);
    end;
end;

procedure InstallWorkspaceEdits;
var
  mParts: TAtlasWorkspaceEditParts;
begin
  mParts.NewEnvironment :=
    function(const ATarget: IAtlasUndoTarget): IAtlasEditEnvironment
    begin
      Result := TAtlasIdeEditEnvironment.Create(ATarget);
    end;
  mParts.Undo := WorkspaceUndo;
  mParts.BeforeApply := AnnounceToModules();
  TAtlasIdeWorkspaceEdit.Connect(mParts);
  TAtlasIdeResults.UseEditing(ResultsEditing);
end;

procedure RevokeWorkspaceEdits;
begin
  TAtlasIdeWorkspaceEdit.Connect(Default(TAtlasWorkspaceEditParts));
  TAtlasIdeResults.UseEditing(Default(TAtlasResultsEditing));
end;

end.
