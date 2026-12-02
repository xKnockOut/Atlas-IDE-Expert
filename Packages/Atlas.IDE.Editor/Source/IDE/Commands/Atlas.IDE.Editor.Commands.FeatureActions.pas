unit Atlas.IDE.Editor.Commands.FeatureActions;

// Befehle der Features des Moduls für Menü, Tasten und Befehlspalette (#3093): Die Befehle erreichen das Hosting
// eines Features nie direkt, sondern über den Record seines Contracts. Die Composition des Moduls setzt ihn beim
// Start aus der Composition des Features und leert ihn beim Stop; ohne laufendes Feature sind alle Einträge leer.

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Folds.Contract,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Outline.Contract,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  TAtlasEditorFeatureActions = record
  private class var
    FFolds: TAtlasRegionFoldActions;
    FHide: TAtlasHideActions;
    FOutline: TAtlasOutlineActions;
    FToolbar: TAtlasToolbarActions;
  public
    /// <summary>Ruft AAction (einen Eintrag der Befehls-Records), wenn gesetzt.</summary>
    class procedure Run(const AAction: TProc); static;
    /// <summary>Regionen zu- und aufklappen (#1814).</summary>
    class property Folds: TAtlasRegionFoldActions read FFolds write FFolds;
    /// <summary>Ausblenden am Element (#628).</summary>
    class property Hide: TAtlasHideActions read FHide write FHide;
    /// <summary>Gliederungsfenster (#537).</summary>
    class property Outline: TAtlasOutlineActions read FOutline write FOutline;
    /// <summary>Folds.ViewActivated, wenn gesetzt (aus EditorViewActivated).</summary>
    class procedure FoldsViewActivated; static;
    /// <summary>Editorleiste (#1101).</summary>
    class property Toolbar: TAtlasToolbarActions read FToolbar write FToolbar;
    /// <summary>Befehle der Editorleiste, wenn gesetzt; für Menü, Tasten und Palette, die eine Prozedur
    /// brauchen.</summary>
    class procedure ToolbarGotoInterface; static;
    class procedure ToolbarGotoImplementation; static;
    class procedure ToolbarGotoUses; static;
    class procedure ToolbarGotoInitialization; static;
    class procedure ToolbarReturnFromSection; static;
    class procedure ToolbarFindMethod; static;
    class procedure ToolbarCustomize; static;
  end;

implementation

{ TAtlasEditorFeatureActions }

class procedure TAtlasEditorFeatureActions.Run(const AAction: TProc);
begin
  if Assigned(AAction) then
  begin
    AAction();
  end;
end;

class procedure TAtlasEditorFeatureActions.FoldsViewActivated;
begin
  Run(FFolds.ViewActivated);
end;

class procedure TAtlasEditorFeatureActions.ToolbarGotoInterface;
begin
  Run(FToolbar.GotoInterface);
end;

class procedure TAtlasEditorFeatureActions.ToolbarGotoImplementation;
begin
  Run(FToolbar.GotoImplementation);
end;

class procedure TAtlasEditorFeatureActions.ToolbarGotoUses;
begin
  Run(FToolbar.GotoUses);
end;

class procedure TAtlasEditorFeatureActions.ToolbarGotoInitialization;
begin
  Run(FToolbar.GotoInitialization);
end;

class procedure TAtlasEditorFeatureActions.ToolbarReturnFromSection;
begin
  Run(FToolbar.ReturnFromSection);
end;

class procedure TAtlasEditorFeatureActions.ToolbarFindMethod;
begin
  Run(FToolbar.FindMethod);
end;

class procedure TAtlasEditorFeatureActions.ToolbarCustomize;
begin
  Run(FToolbar.Customize);
end;

end.
