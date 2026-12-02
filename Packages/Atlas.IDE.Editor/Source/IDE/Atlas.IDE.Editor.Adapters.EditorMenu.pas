unit Atlas.IDE.Editor.Adapters.EditorMenu;

// Editorbefehle des Hauptmenüs als IAtlasEditorMenu für das Menü in Base (#227, #2935). Die Shell reicht die
// Befehle (TAtlasEditorMenuActions) als Methodenreferenzen herein und meldet den Adapter mit den Bearbeitungshilfen
// an und ab. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Base.Foundation.EditorMenu;

type
  TAtlasEditorMenuRunProc = reference to procedure(ACommand: TAtlasEditorMenuCommand);
  TAtlasEditorMenuCaptionFunc = reference to function(ACommand: TAtlasEditorMenuCommand): string;
  TAtlasEditorMenuShownFunc = reference to function(ACommand: TAtlasEditorMenuCommand): Boolean;

  /// <summary>Befehle, die der Adapter weiterreicht.</summary>
  TAtlasEditorMenuParts = record
    Run: TAtlasEditorMenuRunProc;
    Caption: TAtlasEditorMenuCaptionFunc;
    Shown: TAtlasEditorMenuShownFunc;
  end;

  TAtlasEditorMenuAdapter = class(TInterfacedObject, IAtlasEditorMenu)
  private
    FParts: TAtlasEditorMenuParts;
  public
    constructor Create(const AParts: TAtlasEditorMenuParts);
    procedure Run(ACommand: TAtlasEditorMenuCommand);
    function Caption(ACommand: TAtlasEditorMenuCommand): string;
    function Shown(ACommand: TAtlasEditorMenuCommand): Boolean;
  end;

implementation

constructor TAtlasEditorMenuAdapter.Create(const AParts: TAtlasEditorMenuParts);
begin
  inherited Create;
  FParts := AParts;
end;

procedure TAtlasEditorMenuAdapter.Run(ACommand: TAtlasEditorMenuCommand);
begin
  FParts.Run(ACommand);
end;

function TAtlasEditorMenuAdapter.Caption(ACommand: TAtlasEditorMenuCommand): string;
begin
  Result := FParts.Caption(ACommand);
end;

function TAtlasEditorMenuAdapter.Shown(ACommand: TAtlasEditorMenuCommand): Boolean;
begin
  Result := FParts.Shown(ACommand);
end;

end.
