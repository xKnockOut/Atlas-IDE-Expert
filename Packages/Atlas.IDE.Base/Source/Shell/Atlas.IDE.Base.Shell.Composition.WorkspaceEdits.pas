/// <summary>Verdrahtung der Änderungen des Servers im Editor (TAtlasIdeWorkspaceEdit, Ergebnisfenster).</summary>
/// <remarks>
/// Verdrahtung der Änderungen des Servers im Editor: Umgebung und Änderungsprotokoll für TAtlasIdeWorkspaceEdit,
/// Editorstand und Abgleich der Puffer für die Befehle des Ergebnisfensters (TAtlasIdeResults.UseEditing).</remarks>
unit Atlas.IDE.Base.Shell.Composition.WorkspaceEdits;

interface

/// <summary>Umgebung, Änderungsprotokoll und Editorzugriff des Ergebnisfensters einsetzen.</summary>
procedure InstallWorkspaceEdits;
/// <summary>Den Editorzugriff des Ergebnisfensters zurücknehmen.</summary>
procedure RevokeWorkspaceEdits;

implementation

uses
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Adapters.EditEnvironment,
  Atlas.IDE.Base.Platform.Undo.Changes,
  Atlas.IDE.Base.Platform.WorkspaceEdit,
  Atlas.IDE.Base.Platform.Rename,
  Atlas.IDE.Base.Platform.Results.Commands;

/// <summary>Änderungsprotokoll von Base für das Anwenden von Änderungen des Servers.</summary>
function WorkspaceUndo: TAtlasWorkspaceUndo;
begin
  Result.NewTarget :=
    function: IAtlasUndoTarget
    begin
      Result := TAtlasIdeUndo.NewTarget;
    end;
  Result.Add :=
    procedure(const AAction: string; const AFiles: TArray<TAtlasFileChange>)
    begin
      TAtlasIdeUndo.Add(AAction, AFiles);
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
begin
  TAtlasIdeWorkspaceEdit.EnvironmentFactory :=
    function(const ATarget: IAtlasUndoTarget): IAtlasEditEnvironment
    begin
      Result := TAtlasIdeEditEnvironment.Create(ATarget);
    end;
  TAtlasIdeWorkspaceEdit.Undo := WorkspaceUndo;
  TAtlasIdeResults.UseEditing(ResultsEditing);
end;

procedure RevokeWorkspaceEdits;
begin
  TAtlasIdeResults.UseEditing(Default(TAtlasResultsEditing));
end;

end.
