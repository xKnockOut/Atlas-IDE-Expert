unit Atlas.IDE.Base.Foundation.EditorElements;

// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): gezeichnete Elemente im Editor (#628).
// Base stellt IAtlasEditorElements ab der Unit-Initialisierung bereit (TAtlasIdeElements); jeder Zeichner meldet
// darüber, was er wo gezeichnet hat, und fragt vorher, ob das Element ausgeblendet ist. Ohne laufende Elemente
// meldet Hidden/FileHidden False und Painted tut nichts. Nur Interfaces, kein Code.

interface

uses
  System.Types,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Editor.Hide;

type
  /// <summary>Rechtsklick auf überlagerte Elemente (Code Lens, Inlay-Hint, Blockende-Beschriftung): die Elemente
  /// und die Mausposition (Bildschirm).</summary>
  TAtlasOverlayMenuProc = reference to procedure(const ATargets: TArray<TAtlasHideTarget>; const AScreen: TPoint);

  /// <summary>Stellt Base bereit: gezeichnete Elemente des Editors und ihr Ausblenden per .atlas. Nur im
  /// Hauptthread.</summary>
  IAtlasEditorElements = interface
    ['{CA1CAB72-B27A-4A2D-8F04-091926935468}']
    /// <summary>ATarget mit ARect (Koordinaten des Editors) gezeichnet; ATopRow die oberste Zeile der Ansicht,
    /// ALineHeight die Zeilenhöhe in Pixeln.</summary>
    procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
    /// <summary>Element an AAnchor (Rohtext, wird normalisiert) per .atlas ausgeblendet?</summary>
    function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
    /// <summary>Element in der ganzen Datei per .atlas ausgeblendet?</summary>
    function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
    /// <summary>Zuletzt an ALine (0-basiert) gezeichnete Elemente, je Element einmal.</summary>
    function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
    /// <summary>Elemente des letzten Rechtsklicks in AFileName (kurz zurückliegend); vergisst ihn.</summary>
    function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
    /// <summary>Alle Treffer vergessen und den Editor neu zeichnen lassen (nach dem Ausblenden).</summary>
    procedure Reset;
    /// <summary>Ziel für den Rechtsklick auf überlagerte Elemente setzen; nil nimmt es zurück.</summary>
    procedure SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
  end;

implementation

end.
