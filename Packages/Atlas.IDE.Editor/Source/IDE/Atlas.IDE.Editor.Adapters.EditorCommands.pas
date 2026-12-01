unit Atlas.IDE.Editor.Adapters.EditorCommands;

// Befehle am oberen Editor (TAtlasIdeEditorCommands) als IAtlasEditorCommands für andere Module (#2929).
// Composition.Editor meldet den Adapter an. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.EditorCommands;

type
  TAtlasEditorCommandsAdapter = class(TInterfacedObject, IAtlasEditorCommands)
  public
    function QualifiedNameHere(out AName: string): Boolean;
    function TryFindSelection(ABackward: Boolean): Boolean;
    procedure OpenTestUnitFor(const AFileName: string);
  end;

implementation

uses
  Atlas.IDE.Editor.Commands.Editor;

function TAtlasEditorCommandsAdapter.QualifiedNameHere(out AName: string): Boolean;
begin
  Result := TAtlasIdeEditorCommands.QualifiedNameHere(AName);
end;

function TAtlasEditorCommandsAdapter.TryFindSelection(ABackward: Boolean): Boolean;
begin
  Result := TAtlasIdeEditorCommands.TryFindSelection(ABackward);
end;

procedure TAtlasEditorCommandsAdapter.OpenTestUnitFor(const AFileName: string);
begin
  TAtlasIdeEditorCommands.TestUnitFor(AFileName);
end;

end.
