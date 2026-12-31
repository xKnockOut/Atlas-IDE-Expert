/// <summary>Adapter zwischen Editing und Lsp: Aktionen an Klasse, Anweisung, uses und Deklarationen für
/// textDocument/codeAction.</summary>
/// <remarks>
/// Host-Adapter zwischen Editing und Lsp: textDocument/codeAction zeigt die Aktionen an Klasse, Anweisung, uses und
/// Deklarationen (#42) über ILspSourceActions; erzeugt werden sie über IEditingCodeActions. Erzeugt nur in
/// Shell.*; kennt nur die beiden Contracts und die gemeinsame Stelle TCodeActionSite
/// (Atlas.Common.Semantics.Contract).</remarks>
unit Adapters.Lsp.SourceActions;

interface

uses
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Semantics.Contract,
  Lsp.Contract,
  Editing.Contract.CodeActions;

type
  /// <summary>ILspSourceActions über die API von Editing.</summary>
  TLspSourceActionsAdapter = class(TInterfacedObject, ILspSourceActions)
  private
    FActions: IEditingCodeActions;
  public
    /// <summary>Adapter um die Code-Aktionen AActions von Editing.</summary>
    constructor Create(const AActions: IEditingCodeActions);
    /// <inheritdoc/>
    function Structure(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <inheritdoc/>
    function MissingBodies(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
    /// <inheritdoc/>
    function Statements(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <inheritdoc/>
    function UsesActions(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <inheritdoc/>
    function Declarations(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <inheritdoc/>
    function OrganizeImports(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
    /// <inheritdoc/>
    function Unknowns(const ASite: TCodeActionSite): TArray<TCodeAction>;
    /// <summary>Adapter über AActions; nil ohne.</summary>
    class function Wrap(const AActions: IEditingCodeActions): ILspSourceActions; static;
  end;

implementation

{ TLspSourceActionsAdapter }

constructor TLspSourceActionsAdapter.Create(const AActions: IEditingCodeActions);
begin
  inherited Create;
  FActions := AActions;
end;

function TLspSourceActionsAdapter.Structure(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  Result := FActions.Structure(ASite);
end;

function TLspSourceActionsAdapter.MissingBodies(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
begin
  Result := FActions.MissingBodies(ASite, AAction);
end;

function TLspSourceActionsAdapter.Statements(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  Result := FActions.Statements(ASite);
end;

function TLspSourceActionsAdapter.UsesActions(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  Result := FActions.UsesActions(ASite);
end;

function TLspSourceActionsAdapter.Declarations(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  Result := FActions.Declarations(ASite);
end;

function TLspSourceActionsAdapter.OrganizeImports(const ASite: TCodeActionSite; out AAction: TCodeAction): Boolean;
begin
  Result := FActions.OrganizeImports(ASite, AAction);
end;

function TLspSourceActionsAdapter.Unknowns(const ASite: TCodeActionSite): TArray<TCodeAction>;
begin
  Result := FActions.Unknowns(ASite);
end;

class function TLspSourceActionsAdapter.Wrap(const AActions: IEditingCodeActions): ILspSourceActions;
begin
  Result := nil;
  if AActions <> nil then
  begin
    Result := TLspSourceActionsAdapter.Create(AActions);
  end;
end;

end.
