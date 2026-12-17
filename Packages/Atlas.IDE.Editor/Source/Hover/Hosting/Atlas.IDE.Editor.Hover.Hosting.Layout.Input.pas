/// <summary>Eingabe des Hover-Satzes: Inhalt, Breite, Farben, Texte und Schalter.</summary>
/// <remarks>
/// Eingabe des Hover-Satzes: Inhalt, Breite, Farben, Texte und Schalter. Den Satz rechnet
/// Atlas.IDE.Editor.Hover.Hosting.Layout; den Mess-Rückruf der Oberfläche (IAtlasHoverMeasure) führt
/// Atlas.IDE.Editor.Hover.Contract.</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.Layout.Input;

interface

uses
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Editor.Hover.Hosting.Items,
  Atlas.IDE.Editor.Hover.Hosting.Texts,
  Atlas.IDE.Editor.Hover.Hosting.View;

type

  TAtlasHoverInput = record
    View: TAtlasHoverView;
    Width: Integer;
    PPI: Integer;
    Colors: TAtlasColors;
    Texts: TAtlasHoverTexts;
    /// <summary>XMLDoc vorhanden und ihre (begrenzte) Höhe.</summary>
    HasDoc: Boolean;
    DocHeight: Integer;
    /// <summary>Markierung in der Doku: Aktion „Auswahl kopieren“ statt „Deklaration kopieren“.</summary>
    HasSelection: Boolean;
    /// <summary>Aktionszeile unter Regelbefunden (hover.problemActions, #909).</summary>
    ProblemActions: Boolean;
    /// <summary>problems.showCompilerCode aus (#1024): Meldungen ohne „(wie E2035)“, Bestätigung ohne Code.</summary>
    HideCompilerCode: Boolean;
    /// <summary>Link „Beispiel zeigen“ in der Aktionszeile (hover.ruleExamples, #145).</summary>
    RuleExamples: Boolean;
    /// <summary>Rollbereich der published-Mitglieder: Zeilen, Grenze und gewünschter Versatz (#1841).</summary>
    Members: TAtlasHoverScrollRequest;
    /// <summary>Rollbereich der Zeilen des aufgeklappten Debug-Werts (#895).</summary>
    DebugRows: TAtlasHoverScrollRequest;
    /// <summary>Gewählte Zeile des aufgeklappten Debug-Werts, 1-basiert; 0 ohne (#895).</summary>
    DebugSelectedRow: Integer;
  end;

implementation

end.
