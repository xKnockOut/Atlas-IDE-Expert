/// <summary>Oberflächentexte der Designer-Werkzeuge mit eigenem Knopf in der Designer-Leiste.</summary>
/// <remarks>
/// Oberflächentexte der Designer-Werkzeuge mit eigenem Knopf in der
/// Designer-Leiste (Abstandsgriffe #734, gemeinsame Größengriffe #737,
/// Schnellleiste #735, Lupe #743) auf Deutsch und Englisch. Die Sprache bestimmt Base (`TAtlasStrings.Language`) wie
/// bei `Atlas.IDE.Designer.Forms.Hosting.Texts`.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.ToolTexts;

interface

uses
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  TAtlasDesignerToolTextId = (
    GapHint, GapShow, GapSetCmd, GapUndo, GapUndone, GapSetTitle, GapSetPrompt, GapInvalid, GapOutsideConfirm,
    GapDone, GapNeeds, ResizeHint, ResizeShow, ResizeUndo, ResizeUndone, ResizeLabel, ResizeLabelBoth, ResizeDone,
    BarHint, BarShow, BarUndo, BarUndone, BarDone, BarPartial, BarFontSmaller, BarFontSize, BarFontLarger, BarBold,
    BarBoldShort, BarItalic, BarItalicShort, BarFontColor, BarColorMore, BarSizeTitle, BarSizePrompt, BarSizeInvalid,
    BarFlag, BarAnchor, BarSameWidth, BarSameHeight, BarAlignLeft, BarAlignCenter, BarAlignRight, BarFitText,
    BarTransfer, BarTransferNeeds, BarTransferOff, MagHint, MagTitle, MagShow, MagFreeze, MagZoom, MagGrid, MagEdges,
    MagCopyColor, MagCopyPos, MagHeader, MagHeaderParent, MagFrozen, MagSystem, MagCopied, MagOutside, FormChanged,
    UndoSkipped);

{$SCOPEDENUMS OFF}

  TAtlasDesignerToolStrings = class
  public
    /// <summary>Text zu AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasDesignerToolTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasDesignerToolTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasDesignerToolTextId] of string = (
    ('Abstandsgriffe bei Mehrfachauswahl in Reihe oder Spalte ein- oder ausblenden',
     'Abstandsgriffe zeigen',
     'Abstände setzen …',
     'Abstände rückgängig',
     'Abstände zurückgesetzt.',
     'Abstände setzen',
     'Abstand in Pixeln:',
     'Abstand „%s“ ungültig: erlaubt sind 0 bis %d Pixel.',
     'Mindestens ein Steuerelement ragt dann aus seinem Elternelement (rot umrandet). Trotzdem übernehmen?',
     'Abstände: %d × %d px.',
     'Abstände: Mindestens zwei Steuerelemente im selben Elternelement in einer Reihe oder Spalte markieren.',
     'Gemeinsame Größengriffe bei Mehrfachauswahl ein- oder ausblenden',
     'Gemeinsame Größengriffe zeigen',
     'Größen rückgängig',
     'Größen zurückgesetzt.',
     '%d → %d px (%d×)',
     '%d×%d → %d×%d px (%d×)',
     'Größe von %d Steuerelementen geändert.',
     'Schnellleiste über einer Mehrfachauswahl ein- oder ausblenden',
     'Schnellleiste zeigen',
     'Letzte Änderung der Schnellleiste rückgängig',
     'Schnellleiste: Änderung zurückgenommen.',
     'Schnellleiste: %s bei %d Steuerelementen.',
     '%s (für %d von %d)',
     'Schrift kleiner (alle um einen Punkt)',
     'Schriftgröße; Klick: für alle eingeben',
     'Schrift größer (alle um einen Punkt)',
     'Fett',
     'F',
     'Kursiv',
     'K',
     'Schriftfarbe',
     'Weitere Farben …',
     'Schriftgröße',
     'Größe in Punkt:',
     'Schriftgröße „%s“ ungültig: erlaubt sind %d bis %d.',
     '%s ein/aus',
     'Anchors: %s ein/aus',
     'Gleiche Breite wie %s',
     'Gleiche Höhe wie %s',
     'Text links (Alignment)',
     'Text mittig (Alignment)',
     'Text rechts (Alignment)',
     'Breite nach Text',
     'Eigenschaften übertragen (Format-Pinsel, Strg+Umschalt+V)',
     'Eigenschaften übertragen: zuerst an der Quelle mit Strg+Umschalt+C aufnehmen',
     'Eigenschaften übertragen: Format-Pinsel ist ausgeschaltet (designer.propertyPainter)',
     'Lupe ein- oder ausblenden',
     'Lupe',
     'Lupe zeigen',
     'Ausschnitt einfrieren',
     '%d×',
     'Pixelraster',
     'Kanten der Auswahl und Nachbarn',
     'Farbwert kopieren',
     'Koordinaten kopieren',
     '%d×   X %d, Y %d',
     '   ·   %d, %d in %s',
     '   ·   fest',
     '%s (Systemfarbe)',
     'Lupe: „%s“ kopiert.',
     'außerhalb des Formulars',
     'Formular inzwischen geändert (neu geladen oder Komponente gelöscht); nichts übernommen.',
     'Nicht zurückgesetzt, weil seitdem geändert: %d.'),
    ('Show or hide gap handles for a multiple selection in a row or column',
     'Show gap handles',
     'Set gaps …',
     'Undo gaps',
     'Gaps restored.',
     'Set gaps',
     'Gap in pixels:',
     'Gap “%s” is invalid: 0 to %d pixels are allowed.',
     'At least one control would stick out of its parent (red frame). Apply anyway?',
     'Gaps: %d × %d px.',
     'Gaps: select at least two controls with the same parent in a row or column.',
     'Show or hide shared resize handles for a multiple selection',
     'Show shared resize handles',
     'Undo sizes',
     'Sizes restored.',
     '%d → %d px (%d×)',
     '%d×%d → %d×%d px (%d×)',
     'Resized %d controls.',
     'Show or hide the quick bar for a multiple selection',
     'Show quick bar',
     'Undo last quick bar change',
     'Quick bar: change undone.',
     'Quick bar: %s on %d controls.',
     '%s (for %d of %d)',
     'Smaller font (all by one point)',
     'Font size; click: enter for all',
     'Larger font (all by one point)',
     'Bold',
     'B',
     'Italic',
     'I',
     'Font colour',
     'More colours …',
     'Font size',
     'Size in points:',
     'Font size “%s” is invalid: %d to %d are allowed.',
     'Toggle %s',
     'Toggle anchor %s',
     'Same width as %s',
     'Same height as %s',
     'Align text left (Alignment)',
     'Centre text (Alignment)',
     'Align text right (Alignment)',
     'Width to text',
     'Transfer properties (format painter, Ctrl+Shift+V)',
     'Transfer properties: pick them up from the source with Ctrl+Shift+C first',
     'Transfer properties: the format painter is switched off (designer.propertyPainter)',
     'Show or hide the magnifier',
     'Magnifier',
     'Show magnifier',
     'Freeze view',
     '%d×',
     'Pixel grid',
     'Edges of the selection and its neighbours',
     'Copy colour value',
     'Copy coordinates',
     '%d×   X %d, Y %d',
     '   ·   %d, %d in %s',
     '   ·   frozen',
     '%s (system colour)',
     'Magnifier: copied “%s”.',
     'outside the form',
     'Form changed in the meantime (reloaded or component deleted); nothing applied.',
     'Not restored because changed since: %d.'));

{ TAtlasDesignerToolStrings }

class function TAtlasDesignerToolStrings.Text(AId: TAtlasDesignerToolTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasDesignerToolStrings.Fmt(AId: TAtlasDesignerToolTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
