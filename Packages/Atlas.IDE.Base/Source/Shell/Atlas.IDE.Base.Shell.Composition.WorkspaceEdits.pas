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
/// <summary>Meldung an die Module und Editorzugriff des Ergebnisfensters zurücknehmen.</summary>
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
begin
  TAtlasIdeWorkspaceEdit.EnvironmentFactory :=
    function(const ATarget: IAtlasUndoTarget): IAtlasEditEnvironment
    begin
      Result := TAtlasIdeEditEnvironment.Create(ATarget);
    end;
  TAtlasIdeWorkspaceEdit.Undo := WorkspaceUndo;
  TAtlasIdeWorkspaceEdit.BeforeApply := AnnounceToModules();
  TAtlasIdeResults.UseEditing(ResultsEditing);
end;

procedure RevokeWorkspaceEdits;
begin
  TAtlasIdeWorkspaceEdit.BeforeApply := nil;
  TAtlasIdeResults.UseEditing(Default(TAtlasResultsEditing));
end;

end.
