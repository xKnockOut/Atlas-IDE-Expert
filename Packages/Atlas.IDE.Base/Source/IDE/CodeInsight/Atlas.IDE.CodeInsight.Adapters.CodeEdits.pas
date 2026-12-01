unit Atlas.IDE.CodeInsight.Adapters.CodeEdits;

// IAtlasCodeEdits (#2929) über TAtlasIdeWorkspaceEdit, TAtlasIdeRename und die Vorschau von TAtlasIdeServerEdit:
// So übernehmen die Editor-Funktionen Änderungen des Servers, ohne Atlas.IDE.Editor.WorkspaceEdit einzubinden.
// Erzeugt nur die Kompositionswurzel (Atlas.IDE.CodeInsight.Composition.BaseContracts).

interface

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  TAtlasIdeCodeEdits = class(TInterfacedObject, IAtlasCodeEdits)
  public
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    function CurrentText(const AFileName: string): string;
    procedure SyncOpenBuffers(ASession: TLspSession);
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

implementation

uses
  Atlas.IDE.Editor.WorkspaceEdit,
  Atlas.IDE.Editor.ServerEdit,
  Atlas.IDE.Editor.Rename;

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

procedure TAtlasIdeCodeEdits.SyncOpenBuffers(ASession: TLspSession);
begin
  TAtlasIdeRename.SyncOpenBuffers(ASession);
end;

function TAtlasIdeCodeEdits.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := TAtlasIdeServerEdit.Confirm(ATitle, AHint, AApply, AEdit);
end;

end.
