/// <summary>Vertrag zwischen dem Hauptmenü „Atlas“ in Base und den Editorbefehlen.</summary>
/// <remarks>
/// Vertrag zwischen dem Hauptmenü „Atlas“ in Base (TAtlasMainMenu, #227) und den Editorbefehlen (#2935): Base baut
/// das Menü und hält die Einträge, die Editorbefehle führen sie aus und nennen Text und Sichtbarkeit der Einträge,
/// deren Texte und Schalter ihnen gehören (Regionen und Blöcke falten, Methodenreihenfolge). Das Menü fragt
/// IAtlasEditorMenu über die Registry bei jedem Klick und jedem Aktualisieren. Umgekehrt stellt Base mit
/// IAtlasEditorMenuState die Lage beim Öffnen des Kontextmenüs, die Tastenkürzel-Tipps und das Erzeugen-Menü
/// für die Editor-Funktionen bereit (#2929). Nur Typen und Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.EditorMenu;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
{$SCOPEDENUMS ON}
  /// <summary>Editorbefehle im Hauptmenü: Code-Aktionen (#399), Auswahl, Typdefinition, qualifizierter Name,
  /// Methodenwechsel, Testunit, Erzeugen (#719), Formatieren (#43), Methodenreihenfolge (#660), Regionen (#1814) und
  /// Blöcke (#2795) falten, Abschnittssprünge, Rücksprung und „Methode suchen“ der Editorleiste (#1101),
  /// Gliederungsfenster (#537).</summary>
  TAtlasEditorMenuCommand = (CodeActions, ExpandSelection, ShrinkSelection, TypeDefinition, CopyQualified,
    CopyQualifiedParams, MethodToggle, TestUnit, Generate, Format, MethodOrder, CollapseRegions, ExpandRegions,
    FoldBlock, FoldLargeBlocks, UnfoldBlocks, GotoInterface, GotoImplementation, GotoUses, GotoInitialization,
    ReturnFromSection, FindMethod, Outline);
{$SCOPEDENUMS OFF}

  /// <summary>Führt die Editorbefehle des Hauptmenüs aus. Nur im Hauptthread der IDE.</summary>
  IAtlasEditorMenu = interface
    ['{4F98B61F-C68C-4B6D-9714-CCC2E17E5810}']
    /// <summary>Befehl ACommand ausführen, als Aufruf per Menü (Tastenkürzel-Tipps, #600).</summary>
    procedure Run(ACommand: TAtlasEditorMenuCommand);
    /// <summary>Text des Eintrags; '' = Base nimmt seinen eigenen.</summary>
    function Caption(ACommand: TAtlasEditorMenuCommand): string;
    /// <summary>Ist der Eintrag nach den Einstellungen sichtbar?</summary>
    function Shown(ACommand: TAtlasEditorMenuCommand): Boolean;
  end;

  /// <summary>Stellt Base bereit: Lage beim Öffnen des Kontextmenüs (TAtlasIdeMenuContext), Tastenkürzel-Tipps
  /// (#600) und Erzeugen-Menü (#719). Nur im Hauptthread der IDE.</summary>
  IAtlasEditorMenuState = interface
    ['{CCA84997-A30A-47EB-A0CC-3EC63A030C8B}']
    /// <summary>Lage aus der IDE neu lesen (beim Öffnen des Menüs).</summary>
    procedure Refresh;
    /// <summary>Passt AWhen zur zuletzt gelesenen Lage (nach commands.editorContextMenu.contextual)?</summary>
    function Applies(const AWhen: TAtlasMenuWhen): Boolean;
    /// <summary>Wird das Untermenü AKey gezeigt (commands.editorContextMenu.groups)?</summary>
    function GroupShown(const AKey: string): Boolean;
    /// <summary>Zahl der Befunde der Datei für das Untermenü; 0 unbekannt.</summary>
    function ProblemCount: Integer;
    /// <summary>Befehl AId lief per Menü oder Palette (Tastenkürzel-Tipps).</summary>
    procedure CommandInvoked(const AId: string);
    /// <summary>Erzeugen-Menü an der Cursorposition öffnen.</summary>
    procedure ShowGenerate;
  end;

implementation

end.
