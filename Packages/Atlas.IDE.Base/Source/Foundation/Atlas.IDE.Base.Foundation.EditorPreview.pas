/// <summary>Vertrag für den gedämpften Vorschautext im Editor.</summary>
/// <remarks>
/// Vertrag für den gedämpften Vorschautext im Editor: der noch fehlende Teil eines Eintrags der Vervollständigung
/// (#434), der Vorschlag von „Muster fortsetzen“ (#671) und der Schattentext (#1890). Base zeichnet ihn über die
/// Zeichenereignisse des Code-Editors (Atlas.IDE.Base.Platform.EditorPreview) und meldet die Fabrik an; jedes Feature
/// holt sich über seine Komposition eine eigene Vorschau. Nur Interfaces; alles im Hauptthread.</remarks>
unit Atlas.IDE.Base.Foundation.EditorPreview;

interface

uses
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Eine Vorschau: höchstens ein Text an einer Stelle.</summary>
  IAtlasEditorPreview = interface
    ['{9A76FC68-91F2-4810-8C72-9ACC78859AA6}']
    /// <summary>AText hinter der Editorspalte AColumn (1-basiert) in Zeile ALine (1-basiert) von AFileName zeigen.
    /// </summary>
    procedure Show(const AFileName: string; ALine, AColumn: Integer; const AText: string);
    /// <summary>Blendet den Vorschautext aus.</summary>
    procedure Clear;
  end;

  /// <summary>Legt Vorschauen an; meldet Base in der Registry an.</summary>
  IAtlasEditorPreviews = interface
    ['{867FDD46-BE2B-4DB7-A1E2-EB6D4059A81C}']
    /// <summary>Neue Vorschau, die sich als AElement meldet (Ausblenden, #628); AFollowCursor: nur zeichnen,
    /// solange der Cursor der Ansicht in der Zeile steht.</summary>
    function NewPreview(AElement: TAtlasDrawnElement; AFollowCursor: Boolean): IAtlasEditorPreview;
  end;

implementation

end.
