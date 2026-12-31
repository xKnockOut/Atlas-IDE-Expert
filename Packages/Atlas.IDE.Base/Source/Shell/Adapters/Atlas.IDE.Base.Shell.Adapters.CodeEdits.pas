/// <summary>Änderungen des Servers für die Editor-Funktionen übernehmen, über Puffer und Vorschau der IDE.</summary>
/// <remarks>
/// IAtlasCodeEdits (#2929) über TAtlasIdeWorkspaceEdit und TAtlasIdeRename (Abgleich der Puffer, Vorschau):
/// So übernehmen die Editor-Funktionen Änderungen des Servers, ohne Atlas.ToolsApi.CodeEdits.WorkspaceEdit einzubinden.
/// Erzeugt nur die Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.BaseContracts).</remarks>
unit Atlas.IDE.Base.Shell.Adapters.CodeEdits;

interface

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  TAtlasIdeCodeEdits = class(TInterfacedObject, IAtlasCodeEdits)
  public
    /// <inheritdoc/>
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    /// <inheritdoc/>
    function CurrentText(const AFileName: string): string;
    /// <inheritdoc/>
    procedure SyncOpenBuffers;
    /// <inheritdoc/>
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.CodeEdits.WorkspaceEdit,
  Atlas.ToolsApi.CodeEdits.Rename;

{ TAtlasIdeCodeEdits }

function TAtlasIdeCodeEdits.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  Result := TAtlasIdeWorkspaceEdit.Apply(AEdit, APolicy, AAction);
end;

function TAtlasIdeCodeEdits.CurrentText(const AFileName: string): string;
begin
  Result := TAtlasIdeWorkspaceEdit.CurrentText(AFileName);
end;

procedure TAtlasIdeCodeEdits.SyncOpenBuffers;
var
  mSession: TLspSession;
begin
  mSession := TAtlasIdeHost.ActiveSession;
  if mSession <> nil then
  begin
    TAtlasIdeRename.SyncOpenBuffers(mSession);
  end;
end;

function TAtlasIdeCodeEdits.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := TAtlasIdeRename.Confirm(ATitle, AHint, AApply, AEdit);
end;

end.
