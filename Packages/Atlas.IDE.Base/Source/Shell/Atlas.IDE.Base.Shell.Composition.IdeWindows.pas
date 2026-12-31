/// <summary>Fenster der IDE als Einträge der Aktivitätsleisten: Objektinspektor, Struktur, Projekte und
/// Tool-Palette.</summary>
/// <remarks>
/// Kennungen, Texte, Symbole, Seiten und Reihenfolge der Fenster aus der Vorgabe von #3055; das Zeigen und Andocken
/// übernimmt TAtlasIdeWindowItem.</remarks>
unit Atlas.IDE.Base.Shell.Composition.IdeWindows;

interface

uses
  Atlas.IDE.Base.Foundation.ActivityBar;

/// <summary>Die vier Fenster der IDE: links Objektinspektor und Struktur, rechts Projekte und Tool-Palette. Die
/// Struktur der IDE ist in jedem Kontext nur wählbar: Den Knopf „Struktur“ belegen die Module
/// (Atlas-Struktur im Designer, Gliederung im Editor).</summary>
function IdeWindowItems: TArray<IAtlasActivityItem>;

implementation

uses
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Base.Adapters.IdeWindowItem,
  Atlas.IDE.Base.ActivityBar.Hosting.Texts;

const
  cProjectsId = 'ide.projects';
  cStructureId = 'ide.structure';
  cObjectInspectorId = 'ide.objectInspector';
  cToolPaletteId = 'ide.toolPalette';
  // Codepunkte in Segoe Fluent Icons / Segoe MDL2 Assets.
  cGlyphProjects = $E8B7;
  cGlyphStructure = $E8FD;
  cGlyphObjectInspector = $E946;
  cGlyphToolPalette = $E790;
  /// <summary>Reihenfolge in der Vorgabe-Leiste; Lücken lassen Platz für Module.</summary>
  cOrderFirst = 10;
  cOrderSecond = 20;

function NewInfo(const AId: string; ATextId: TAtlasActivityBarTextId; AGlyph: Integer; ASide: TAtlasActivitySide;
  AOrder: Integer): TAtlasActivityItemInfo;
begin
  Result := TAtlasActivityItem.NewInfo(AId, TAtlasActivityBarStrings.Text(ATextId), AGlyph, ASide, AOrder);
end;

function IdeWindowItems: TArray<IAtlasActivityItem>;
const
  cLeft = TAtlasActivitySide.Left;
  cRight = TAtlasActivitySide.Right;
var
  mStructure: TAtlasActivityItemInfo;
begin
  mStructure := NewInfo(cStructureId, TAtlasActivityBarTextId.ItemStructure, cGlyphStructure, cLeft, cOrderSecond);
  mStructure.HiddenIn := [TAtlasActivityContext.Designer, TAtlasActivityContext.Editor,
    TAtlasActivityContext.Debugger];
  Result := TArray<IAtlasActivityItem>.Create(
    TAtlasIdeWindowItem.Create(NewInfo(cObjectInspectorId, TAtlasActivityBarTextId.ItemObjectInspector,
      cGlyphObjectInspector, cLeft, cOrderFirst), 'PropertyInspector', 'ViewObjInspCommand'),
    TAtlasIdeWindowItem.Create(mStructure, 'StructureViewForm', 'ViewStructureCmd'),
    TAtlasIdeWindowItem.Create(NewInfo(cProjectsId, TAtlasActivityBarTextId.ItemProjects, cGlyphProjects, cRight,
      cOrderFirst), 'ProjectManagerForm', 'ViewPrjMgrCommand'),
    TAtlasIdeWindowItem.Create(NewInfo(cToolPaletteId, TAtlasActivityBarTextId.ItemToolPalette, cGlyphToolPalette,
      cRight, cOrderSecond), 'ToolForm', 'ViewToolPaletteCommand'));
end;

end.
