/// <summary>Editorbefehle des Hauptmenüs als IAtlasEditorMenu für das Menü in Base.</summary>
/// <remarks>
/// Editorbefehle des Hauptmenüs als IAtlasEditorMenu für das Menü in Base (#227, #2935). Die Shell reicht die
/// Befehle (TAtlasEditorMenuActions) als Methodenreferenzen herein und meldet den Adapter mit den Bearbeitungshilfen
/// an und ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.EditorMenu;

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
    /// <summary>Adapter über Ausführen, Beschriftung und Sichtbarkeit aus AParts.</summary>
    constructor Create(const AParts: TAtlasEditorMenuParts);
    /// <inheritdoc/>
    procedure Run(ACommand: TAtlasEditorMenuCommand);
    /// <inheritdoc/>
    function Caption(ACommand: TAtlasEditorMenuCommand): string;
    /// <inheritdoc/>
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
