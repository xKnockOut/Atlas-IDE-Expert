unit Atlas.IDE.Base.Shell.Adapters.CodeEdits;

// IAtlasCodeEdits (#2929) über TAtlasIdeWorkspaceEdit und TAtlasIdeRename (Abgleich der Puffer, Vorschau):
// So übernehmen die Editor-Funktionen Änderungen des Servers, ohne Atlas.IDE.EditorServices.WorkspaceEdit einzubinden.
// Erzeugt nur die Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.BaseContracts).

interface

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Foundation.CodeEdits;

type
  TAtlasIdeCodeEdits = class(TInterfacedObject, IAtlasCodeEdits)
  public
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    function CurrentText(const AFileName: string): string;
    procedure SyncOpenBuffers;
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Foundation.Host,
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
