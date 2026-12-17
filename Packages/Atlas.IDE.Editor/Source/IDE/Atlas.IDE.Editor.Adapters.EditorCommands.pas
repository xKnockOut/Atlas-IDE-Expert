/// <summary>Befehle am oberen Editor als IAtlasEditorCommands für andere Module.</summary>
/// <remarks>
/// Befehle am oberen Editor als IAtlasEditorCommands für andere Module (#2929). Die Shell reicht die Befehle
/// (TAtlasIdeEditorCommands) als Methodenreferenzen herein und meldet den Adapter an. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.EditorCommands;

interface

uses
  Atlas.IDE.Base.Foundation.EditorCommands;

type
  TAtlasQualifiedNameFunc = reference to function(out AName: string): Boolean;
  TAtlasFindSelectionFunc = reference to function(ABackward: Boolean): Boolean;
  TAtlasOpenTestUnitProc = reference to procedure(const AFileName: string);

  /// <summary>Befehle, die der Adapter weiterreicht.</summary>
  TAtlasEditorCommandsActions = record
    QualifiedNameHere: TAtlasQualifiedNameFunc;
    TryFindSelection: TAtlasFindSelectionFunc;
    OpenTestUnitFor: TAtlasOpenTestUnitProc;
  end;

  TAtlasEditorCommandsAdapter = class(TInterfacedObject, IAtlasEditorCommands)
  private
    FActions: TAtlasEditorCommandsActions;
  public
    /// <summary>Adapter über die Befehle AActions, die die Shell einsetzt.</summary>
    constructor Create(const AActions: TAtlasEditorCommandsActions);
    /// <inheritdoc/>
    function QualifiedNameHere(out AName: string): Boolean;
    /// <inheritdoc/>
    function TryFindSelection(ABackward: Boolean): Boolean;
    /// <inheritdoc/>
    procedure OpenTestUnitFor(const AFileName: string);
  end;

implementation

constructor TAtlasEditorCommandsAdapter.Create(const AActions: TAtlasEditorCommandsActions);
begin
  inherited Create;
  FActions := AActions;
end;

function TAtlasEditorCommandsAdapter.QualifiedNameHere(out AName: string): Boolean;
begin
  Result := FActions.QualifiedNameHere(AName);
end;

function TAtlasEditorCommandsAdapter.TryFindSelection(ABackward: Boolean): Boolean;
begin
  Result := FActions.TryFindSelection(ABackward);
end;

procedure TAtlasEditorCommandsAdapter.OpenTestUnitFor(const AFileName: string);
begin
  FActions.OpenTestUnitFor(AFileName);
end;

end.
