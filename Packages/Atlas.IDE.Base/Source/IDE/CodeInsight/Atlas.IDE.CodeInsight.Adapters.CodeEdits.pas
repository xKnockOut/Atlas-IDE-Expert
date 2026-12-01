unit Atlas.IDE.CodeInsight.Adapters.CodeEdits;

// IAtlasCodeEdits (#2929) über TAtlasIdeWorkspaceEdit und TAtlasIdeRename (Abgleich der Puffer, Vorschau):
// So übernehmen die Editor-Funktionen Änderungen des Servers, ohne Atlas.IDE.EditorServices.WorkspaceEdit einzubinden.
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
  Atlas.IDE.EditorServices.WorkspaceEdit,
  Atlas.IDE.EditorServices.Rename;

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
  Result := TAtlasIdeRename.Confirm(ATitle, AHint, AApply, AEdit);
end;

end.
