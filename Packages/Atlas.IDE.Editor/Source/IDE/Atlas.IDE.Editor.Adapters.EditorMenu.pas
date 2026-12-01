unit Atlas.IDE.Editor.Adapters.EditorMenu;

// Editorbefehle des Hauptmenüs (TAtlasEditorMenuActions) als IAtlasEditorMenu für das Menü in Base (#227, #2935).
// Composition.EditorCommands meldet sie mit den Bearbeitungshilfen an und ab. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.EditorMenu;

type
  TAtlasEditorMenuAdapter = class(TInterfacedObject, IAtlasEditorMenu)
  public
    procedure Run(ACommand: TAtlasEditorMenuCommand);
    function Caption(ACommand: TAtlasEditorMenuCommand): string;
    function Shown(ACommand: TAtlasEditorMenuCommand): Boolean;
  end;

implementation

uses
  Atlas.IDE.Editor.Commands.EditorMenuActions;

procedure TAtlasEditorMenuAdapter.Run(ACommand: TAtlasEditorMenuCommand);
begin
  TAtlasEditorMenuActions.Run(ACommand);
end;

function TAtlasEditorMenuAdapter.Caption(ACommand: TAtlasEditorMenuCommand): string;
begin
  Result := TAtlasEditorMenuActions.Caption(ACommand);
end;

function TAtlasEditorMenuAdapter.Shown(ACommand: TAtlasEditorMenuCommand): Boolean;
begin
  Result := TAtlasEditorMenuActions.Shown(ACommand);
end;

end.
