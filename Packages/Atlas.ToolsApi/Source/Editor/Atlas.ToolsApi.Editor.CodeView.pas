/// <summary>Erkennt, ob das vorderste Editorfenster gerade Code zeigt, damit Anfragen nur für den Code sonst
/// ruhen.</summary>
/// <remarks>
/// Zeigt das vorderste Editorfenster gerade Code? Im Designer und auf der
/// Willkommensseite der IDE ist der Code nicht zu sehen; Anfragen an den
/// Server, die nur ihm dienen (Inlay-Hints, Code Lens, Gliederung,
/// Diagnosen der offenen Datei, Interface-Kosten), ruhen dann; sonst liefen
/// sie auch im Designer im Takt weiter. Eigene Unit, weil die Prüfung
/// Editorfenster (Editor.Windows) und Designer-Ansicht (Designer.View)
/// verbindet, die einander nicht kennen. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Editor.CodeView;

interface

type
  TAtlasIdeCodeView = class
  public
    /// <summary>Editor des vordersten Editorfensters zeigt Code: sichtbar, nicht von Designer oder
    /// Willkommensseite verdeckt. False ohne Editorfenster.</summary>
    class function InFront: Boolean; static;
  end;

implementation

uses
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Designer.View;

{ TAtlasIdeCodeView }

class function TAtlasIdeCodeView.InFront: Boolean;
begin
  Result := TAtlasIdeDesignerView.CodeInFront(TAtlasIdeEditorWindows.TopEditor);
end;

end.
