/// <summary>Symbole der Atlas-Leisten in Editor (#1101) und Formular-Designer (#1442), ohne VCL und OTA.</summary>
/// <remarks>
/// Symbole der Atlas-Leisten in Editor (#1101) und Formular-Designer (#1442),
/// ohne VCL und OTA. Für die Editorleiste ordnet IconOf bekannten Befehlen der
/// Befehlspalette ein Symbol zu; unbekannte zeigen den ersten
/// Buchstaben ihrer Beschriftung (Letter). Die Formen stehen in Atlas.Plugin.Toolbar.Glyphs.
/// </remarks>
unit Atlas.Plugin.Toolbar.Icons;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Symbole der Atlas-Leisten in Editor und Formular-Designer (Atlas.Plugin.Toolbar.Glyphs);
  /// Letter = erster Buchstabe der Beschriftung.</summary>
  TAtlasToolbarIcon = (Letter, InterfacePart, ImplementationPart, UsesClause, Initialization_, Return, Back,
    Forward, Toggle, TestUnit, UnitSearch, FindMethod, QuickOpen, CodeActions, Format, Problems, Outline,
    Palette, More, Gear,
    // Designer-Leiste (#1442).
    ComponentSearch, NonVisual, NonVisualHidden, SelectParent, TabOrder, AlignControls,
    // Eigene Knöpfe der Designer-Ansichten (#605 bis #612).
    MeasureDistances, ResizePreview, ScalePreview, NameSuggest, Structure, DataBindings, ExtractFrame, EventMap,
    // Gleiche auswählen (#738), Anordnen (#730 ff.), Abstandsgriffe (#734), gemeinsame Größengriffe (#737),
    // Schnellleiste (#735), Lupe (#743), Eigenschaften suchen (#524), Verwendungen im Code (#750), Rückgängig im
    // Designer (#1887).
    SelectSimilar, Arrange, GapHandles, MultiResize, SelectionBar, Magnifier, PropertySearch, Usages, DesignerUndo);
{$SCOPEDENUMS OFF}

  TAtlasToolbarIcons = class
  public
    /// <summary>Symbol des Befehls AId; unbekannte Befehle bekommen Letter (erster Buchstabe der
    /// Beschriftung).</summary>
    class function IconOf(const AId: string): TAtlasToolbarIcon; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.ToolbarItems;

{ TAtlasToolbarIcons }

class function TAtlasToolbarIcons.IconOf(const AId: string): TAtlasToolbarIcon;
const
  cIds: array[0..18] of string = (TAtlasToolbarItems.cGotoInterface, TAtlasToolbarItems.cGotoImplementation,
    TAtlasToolbarItems.cGotoUses, TAtlasToolbarItems.cGotoInitialization, TAtlasToolbarItems.cReturnFromSection,
    'Atlas.NavBack', 'Atlas.NavForward', 'Atlas.ToggleMethod', 'Atlas.SwitchTestUnit', 'Atlas.UnitSearch',
    TAtlasToolbarItems.cFindMethod, 'Atlas.QuickOpen', 'Atlas.CodeActions', 'Atlas.FormatCode',
    'Atlas.ProblemsWindow', 'Atlas.Outline', TAtlasToolbarItems.cCommandPalette, TAtlasToolbarItems.cCustomize,
    'Atlas.SymbolSearch');
  cIcons: array[0..18] of TAtlasToolbarIcon = (TAtlasToolbarIcon.InterfacePart,
    TAtlasToolbarIcon.ImplementationPart, TAtlasToolbarIcon.UsesClause, TAtlasToolbarIcon.Initialization_,
    TAtlasToolbarIcon.Return, TAtlasToolbarIcon.Back, TAtlasToolbarIcon.Forward, TAtlasToolbarIcon.Toggle,
    TAtlasToolbarIcon.TestUnit, TAtlasToolbarIcon.UnitSearch, TAtlasToolbarIcon.FindMethod,
    TAtlasToolbarIcon.QuickOpen, TAtlasToolbarIcon.CodeActions, TAtlasToolbarIcon.Format,
    TAtlasToolbarIcon.Problems, TAtlasToolbarIcon.Outline, TAtlasToolbarIcon.Palette, TAtlasToolbarIcon.Gear,
    TAtlasToolbarIcon.FindMethod);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(cIds) do
  begin
    if SameText(cIds[mIndex], AId) then
    begin
      Exit(cIcons[mIndex]);
    end;
  end;
  Result := TAtlasToolbarIcon.Letter;
end;

end.
