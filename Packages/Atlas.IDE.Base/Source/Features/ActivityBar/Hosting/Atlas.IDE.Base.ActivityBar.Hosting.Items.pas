/// <summary>Einträge der Aktivitätsleisten für die IDE-eigenen Fenster wie Projekte, Struktur und
/// Objektinspektor.</summary>
/// <remarks>
/// Einträge der Aktivitätsleisten (#3055) für die Fenster der IDE (Atlas-Fenster bauen Base und Module mit
/// TAtlasActivityItem aus Atlas.IDE.Base.Core.Modules.ActivityItem):
/// - TAtlasIdeWindowItem ist ein Fenster der IDE (Projekte, Struktur, Objektinspektor, Tool-Palette). Gezeigt wird
///   es über die Aktion der IDE (ViewPrjMgrCommand …), wie im Menü Ansicht: Sie legt das Fenster an, klappt
///   eingeklappte Reiter aus und holt es nach vorn. Zustand und Ausblenden laufen über die Form (Name aus der Probe
///   im Issue) und ihre Gastgeberkette: Ein Gastgeber unsichtbar oder die Form ohne Fläche (eingeklappt in
///   LeftDockTabSet/RightTabDock) zählt als ausgeblendet. Form und Aktion werden bei jedem Aufruf neu gesucht, weil
///   die IDE Fenster beim Desktop-Wechsel neu anlegt. DockTo legt die Form in den Dockbereich der Seite
///   (TAtlasIdeSideDock), wenn sie nicht schon dort liegt.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.ActivityBar.Hosting.Items;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ActivityBar;

type
  TAtlasIdeWindowItem = class(TInterfacedObject, IAtlasActivityItem)
  public const
    cProjectsId = 'ide.projects';
    cStructureId = 'ide.structure';
    cObjectInspectorId = 'ide.objectInspector';
    cToolPaletteId = 'ide.toolPalette';
  private
    FInfo: TAtlasActivityItemInfo;
    FFormName: string;
    FActionName: string;
  public
    /// <summary>Eintrag AInfo für die IDE-Form AFormName, gezeigt über die IDE-Aktion AActionName.</summary>
    constructor Create(const AInfo: TAtlasActivityItemInfo; const AFormName, AActionName: string);
    /// <inheritdoc/>
    function Info: TAtlasActivityItemInfo;
    /// <inheritdoc/>
    function IsShown: Boolean;
    /// <inheritdoc/>
    procedure Show;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <inheritdoc/>
    function Badge: Integer;
    /// <summary>Die vier Fenster der IDE aus der Vorgabe des Issues: links Objektinspektor und Struktur, rechts
    /// Projekte und Tool-Palette. Die Struktur der IDE ist in jedem Kontext nur wählbar: Den Knopf „Struktur“
    /// belegen die Module (Atlas-Struktur im Designer, Gliederung im Editor).</summary>
    class function All: TArray<IAtlasActivityItem>; static;
    /// <summary>Aktion AName der IDE ausführen (z. B. ToolsOptionsCommand); False, wenn es sie nicht gibt.</summary>
    class function RunIdeAction(const AName: string): Boolean; static;
  end;

implementation

uses
  System.Actions,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ActnList,
  Vcl.Menus,
  ToolsAPI,
  Atlas.ToolsApi.Windows.SideDock,
  Atlas.IDE.Base.ActivityBar.Hosting.Texts;

const
  // Codepunkte in Segoe Fluent Icons / Segoe MDL2 Assets.
  cGlyphProjects = $E8B7;
  cGlyphStructure = $E8FD;
  cGlyphObjectInspector = $E946;
  cGlyphToolPalette = $E790;
  /// <summary>Reihenfolge in der Vorgabe-Leiste; Lücken lassen Platz für Module.</summary>
  cOrderFirst = 10;
  cOrderSecond = 20;

{ TAtlasIdeWindowItem }

function FindIdeForm(const AName: string): TCustomForm;
var
  mIndex: Integer;
begin
  for mIndex := 0 to Screen.CustomFormCount - 1 do
  begin
    if SameText(Screen.CustomForms[mIndex].Name, AName) then
    begin
      Exit(Screen.CustomForms[mIndex]);
    end;
  end;
  Result := nil;
end;

function FindIdeAction(const AName: string): TContainedAction;
var
  mServices: INTAServices;
  mIndex: Integer;
begin
  Result := nil;
  if (AName = '') or not Supports(BorlandIDEServices, INTAServices, mServices) or
    (mServices.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
  begin
    if SameText(mServices.ActionList.Actions[mIndex].Name, AName) then
    begin
      Exit(mServices.ActionList.Actions[mIndex]);
    end;
  end;
end;

/// <summary>Tastenkürzel der Aktion als Text; '' ohne.</summary>
function ShortcutOf(const AActionName: string): string;
var
  mAction: TContainedAction;
begin
  Result := '';
  mAction := FindIdeAction(AActionName);
  if (mAction is TCustomAction) and (TCustomAction(mAction).ShortCut <> 0) then
  begin
    Result := ShortCutToText(TCustomAction(mAction).ShortCut);
  end;
end;

function NewInfo(const AId: string; ATextId: TAtlasActivityBarTextId; AGlyph: Integer; ASide: TAtlasActivitySide;
  AOrder: Integer; const AActionName: string): TAtlasActivityItemInfo;
begin
  Result := Default(TAtlasActivityItemInfo);
  Result.Id := AId;
  Result.Caption := TAtlasActivityBarStrings.Text(ATextId);
  Result.Glyph := AGlyph;
  Result.DefaultSide := ASide;
  Result.Order := AOrder;
  Result.Shortcut := ShortcutOf(AActionName);
end;

constructor TAtlasIdeWindowItem.Create(const AInfo: TAtlasActivityItemInfo; const AFormName, AActionName: string);
begin
  inherited Create;
  FInfo := AInfo;
  FFormName := AFormName;
  FActionName := AActionName;
end;

class function TAtlasIdeWindowItem.All: TArray<IAtlasActivityItem>;
const
  cLeft = TAtlasActivitySide.Left;
  cRight = TAtlasActivitySide.Right;
var
  mStructure: TAtlasActivityItemInfo;
begin
  mStructure := NewInfo(cStructureId, TAtlasActivityBarTextId.ItemStructure, cGlyphStructure, cLeft, cOrderSecond,
    'ViewStructureCmd');
  mStructure.HiddenIn := [TAtlasActivityContext.Designer, TAtlasActivityContext.Editor,
    TAtlasActivityContext.Debugger];
  Result := TArray<IAtlasActivityItem>.Create(
    TAtlasIdeWindowItem.Create(NewInfo(cObjectInspectorId, TAtlasActivityBarTextId.ItemObjectInspector,
      cGlyphObjectInspector, cLeft, cOrderFirst, 'ViewObjInspCommand'), 'PropertyInspector', 'ViewObjInspCommand'),
    TAtlasIdeWindowItem.Create(mStructure, 'StructureViewForm', 'ViewStructureCmd'),
    TAtlasIdeWindowItem.Create(NewInfo(cProjectsId, TAtlasActivityBarTextId.ItemProjects, cGlyphProjects, cRight,
      cOrderFirst, 'ViewPrjMgrCommand'), 'ProjectManagerForm', 'ViewPrjMgrCommand'),
    TAtlasIdeWindowItem.Create(NewInfo(cToolPaletteId, TAtlasActivityBarTextId.ItemToolPalette, cGlyphToolPalette,
      cRight, cOrderSecond, 'ViewToolPaletteCommand'), 'ToolForm', 'ViewToolPaletteCommand'));
end;

class function TAtlasIdeWindowItem.RunIdeAction(const AName: string): Boolean;
var
  mAction: TContainedAction;
begin
  mAction := FindIdeAction(AName);
  Result := mAction <> nil;
  if Result then
  begin
    mAction.Execute;
  end;
end;

function TAtlasIdeWindowItem.Info: TAtlasActivityItemInfo;
begin
  Result := FInfo;
end;

function TAtlasIdeWindowItem.IsShown: Boolean;
var
  mForm: TCustomForm;
  mHost: TWinControl;
begin
  Result := False;
  mForm := FindIdeForm(FFormName);
  if (mForm = nil) or not mForm.Visible then
  begin
    Exit;
  end;
  mHost := mForm.Parent;
  while mHost <> nil do
  begin
    if not mHost.Visible then
    begin
      Exit;
    end;
    mHost := mHost.Parent;
  end;
  // Eingeklappt (Reiter am Rand) zählt nicht: Breite bzw. Höhe 0.
  Result := (mForm.Width > 0) and (mForm.Height > 0);
end;

procedure TAtlasIdeWindowItem.Show;
var
  mAction: TContainedAction;
begin
  mAction := FindIdeAction(FActionName);
  if mAction <> nil then
  begin
    mAction.Execute;
  end;
end;

procedure TAtlasIdeWindowItem.Hide;
var
  mForm: TCustomForm;
begin
  mForm := FindIdeForm(FFormName);
  if mForm <> nil then
  begin
    mForm.Hide;
  end;
end;

procedure TAtlasIdeWindowItem.DockTo(ASide: TAtlasActivitySide);
begin
  TAtlasIdeSideDock.DockTo(FindIdeForm(FFormName), ASide);
end;

function TAtlasIdeWindowItem.Badge: Integer;
begin
  Result := 0;
end;

end.
