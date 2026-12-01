unit Atlas.IDE.Editor.Commands.FeatureActions;

// Befehle der Features des Moduls für Menü, Tasten und Befehlspalette (#3093): Die Befehle erreichen das Hosting
// eines Features nie direkt, sondern über den Record seines Contracts. Die Composition des Moduls setzt ihn beim
// Start aus der Composition des Features und leert ihn beim Stop; ohne laufendes Feature sind alle Einträge leer.

interface

uses
  Atlas.IDE.Editor.Folds.Contract,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Outline.Contract;

type
  TAtlasEditorFeatureActions = record
  private class var
    FFolds: TAtlasRegionFoldActions;
    FHide: TAtlasHideActions;
    FOutline: TAtlasOutlineActions;
  public
    /// <summary>Regionen zu- und aufklappen (#1814).</summary>
    class property Folds: TAtlasRegionFoldActions read FFolds write FFolds;
    /// <summary>Ausblenden am Element (#628).</summary>
    class property Hide: TAtlasHideActions read FHide write FHide;
    /// <summary>Gliederungsfenster (#537).</summary>
    class property Outline: TAtlasOutlineActions read FOutline write FOutline;
    /// <summary>Folds.ViewActivated, wenn gesetzt (aus EditorViewActivated).</summary>
    class procedure FoldsViewActivated; static;
  end;

implementation

{ TAtlasEditorFeatureActions }

class procedure TAtlasEditorFeatureActions.FoldsViewActivated;
begin
  TAtlasRegionFoldActions.Run(FFolds.ViewActivated);
end;

end.
