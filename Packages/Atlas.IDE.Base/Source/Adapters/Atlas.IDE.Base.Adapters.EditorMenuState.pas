/// <summary>Lage beim Öffnen des Editormenüs, Tastenkürzel-Tipps und Erzeugen-Menü für die Editor-Funktionen.</summary>
/// <remarks>
/// IAtlasEditorMenuState (#2929): Lage und Tipps führt das Hosting der Befehle; die Shell reicht seine Aufrufe als
/// TAtlasEditorMenuStateHooks herein. Das Erzeugen-Menü kommt direkt aus Atlas.ToolsApi.Generate.Commands.</remarks>
unit Atlas.IDE.Base.Adapters.EditorMenuState;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.EditorMenu;

type
  /// <summary>Passt AWhen zur zuletzt gelesenen Lage?</summary>
  TAtlasMenuAppliesFunc = reference to function(const AWhen: TAtlasMenuWhen): Boolean;
  /// <summary>Wird das Untermenü AKey gezeigt?</summary>
  TAtlasMenuGroupFunc = reference to function(const AKey: string): Boolean;
  /// <summary>Befehl AId lief per Menü oder Palette.</summary>
  TAtlasCommandInvokedProc = reference to procedure(const AId: string);

  /// <summary>Abläufe hinter IAtlasEditorMenuState; alle Felder sind gesetzt.</summary>
  TAtlasEditorMenuStateHooks = record
    Refresh: TProc;
    Applies: TAtlasMenuAppliesFunc;
    GroupShown: TAtlasMenuGroupFunc;
    ProblemCount: TFunc<Integer>;
    CommandInvoked: TAtlasCommandInvokedProc;
  end;

  TAtlasIdeEditorMenuState = class(TInterfacedObject, IAtlasEditorMenuState)
  private
    FHooks: TAtlasEditorMenuStateHooks;
  public
    /// <summary>Menülage über die Abläufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasEditorMenuStateHooks);
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    function Applies(const AWhen: TAtlasMenuWhen): Boolean;
    /// <inheritdoc/>
    function GroupShown(const AKey: string): Boolean;
    /// <inheritdoc/>
    function ProblemCount: Integer;
    /// <inheritdoc/>
    procedure CommandInvoked(const AId: string);
    /// <inheritdoc/>
    procedure ShowGenerate;
  end;

implementation

uses
  Atlas.ToolsApi.Generate.Commands;

{ TAtlasIdeEditorMenuState }

constructor TAtlasIdeEditorMenuState.Create(const AHooks: TAtlasEditorMenuStateHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasIdeEditorMenuState.Refresh;
begin
  FHooks.Refresh();
end;

function TAtlasIdeEditorMenuState.Applies(const AWhen: TAtlasMenuWhen): Boolean;
begin
  Result := FHooks.Applies(AWhen);
end;

function TAtlasIdeEditorMenuState.GroupShown(const AKey: string): Boolean;
begin
  Result := FHooks.GroupShown(AKey);
end;

function TAtlasIdeEditorMenuState.ProblemCount: Integer;
begin
  Result := FHooks.ProblemCount();
end;

procedure TAtlasIdeEditorMenuState.CommandInvoked(const AId: string);
begin
  FHooks.CommandInvoked(AId);
end;

procedure TAtlasIdeEditorMenuState.ShowGenerate;
begin
  TAtlasIdeGenerate.Show;
end;

end.
