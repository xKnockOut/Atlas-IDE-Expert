/// <summary>Modul Designer, Teil der Komposition: die andockbaren Fenster der Designer-Leiste als Einträge der
/// Aktivitätsleisten.</summary>
/// <remarks>
/// Modul Designer, Teil der Komposition: die andockbaren Fenster der Designer-Leiste als Einträge der
/// Aktivitätsleisten (#3055). Atlas.IDE.Designer.Shell.Composition meldet sie über den Scope des Moduls an.
/// - Atlas-Struktur (designer.structure) belegt links dieselbe Stelle wie die Gliederung des Editor-Moduls und ist
///   ohne Wahl des Nutzers nur im Kontext Designer zu sehen: So zeigt der Knopf „Struktur“ im Designer die
///   Atlas-Struktur, im Editor die Gliederung, ohne dass Base eines der Module kennt.
/// - Ereignis-Karte (designer.eventMap) ist in jedem Kontext nur wählbar.
/// Beide laufen über TAtlasIdeDesignerBar: Ohne laufende Designer-Leiste sind sie ausgeblendet und ein Klick tut
/// nichts.</remarks>
unit Atlas.IDE.Designer.Shell.Activity;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Atlas-Struktur und Ereignis-Karte als Einträge der Aktivitätsleisten über AScope anmelden.</summary>
procedure ProvideDesignerActivities(const AScope: IAtlasModuleScope);

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Designer.Forms.Hosting.Bar,
  Atlas.IDE.Designer.Forms.Hosting.Structure,
  Atlas.IDE.Designer.Forms.Hosting.EventMap,
  Atlas.IDE.Designer.Shell.Texts;

const
  /// <summary>Codepunkt „Liste“ in Segoe Fluent Icons / MDL2 Assets, wie die Gliederung (ein Knopf „Struktur“).
  /// </summary>
  cGlyphStructure = $EA37;
  /// <summary>Codepunkt „Blitz“ für Ereignisse.</summary>
  cGlyphEventMap = $E945;
  /// <summary>Stelle der Gliederung (Atlas.IDE.Editor.Shell.Activity).</summary>
  cOrderStructure = 30;
  cOrderEventMap = 40;

/// <summary>Angaben eines Eintrags: Kennung, Text, Zeichen, Seite, Stelle und Kontexte, in denen er nur wählbar
/// ist.</summary>
function ViewInfo(const AId: string; ATextId: TAtlasDesignerShellTextId; AGlyph: Integer; ASide: TAtlasActivitySide;
  AOrder: Integer; AHiddenIn: TAtlasActivityContexts): TAtlasActivityItemInfo;
begin
  Result := TAtlasActivityItem.NewInfo(AId, TAtlasDesignerShellTexts.Text(ATextId), AGlyph, ASide, AOrder);
  Result.HiddenIn := AHiddenIn;
end;

/// <summary>Eintrag AInfo für das andockbare Fenster AViewId der Designer-Leiste.</summary>
function ViewItem(const AViewId: string; const AInfo: TAtlasActivityItemInfo): IAtlasActivityItem;
var
  mParts: TAtlasActivityItemParts;
  mViewId: string;
begin
  mViewId := AViewId;
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := AInfo;
  mParts.IsShown :=
    function: Boolean
    begin
      Result := TAtlasIdeDesignerBar.ViewShown(mViewId);
    end;
  mParts.Show :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DesignerBar,
        procedure
        begin
          TAtlasIdeDesignerBar.Present(mViewId);
        end);
    end;
  mParts.Hide :=
    procedure
    begin
      TAtlasIdeDesignerBar.HideView(mViewId);
    end;
  mParts.DockTo :=
    procedure(ASide: TAtlasActivitySide)
    begin
      TAtlasIdeDesignerBar.DockView(mViewId, ASide);
    end;
  Result := TAtlasActivityItem.Create(mParts);
end;

procedure ProvideDesignerActivities(const AScope: IAtlasModuleScope);
var
  mItem: IAtlasActivityItem;
begin
  mItem := ViewItem(TAtlasIdeStructure.cId,
    ViewInfo('designer.structure', TAtlasDesignerShellTextId.ActivityStructure,
    cGlyphStructure, TAtlasActivitySide.Left, cOrderStructure,
    [TAtlasActivityContext.Editor, TAtlasActivityContext.Debugger]));
  AScope.Provide(IAtlasActivityItem, mItem);
  mItem := ViewItem(TAtlasIdeEventMap.cId,
    ViewInfo('designer.eventMap', TAtlasDesignerShellTextId.ActivityEventMap,
    cGlyphEventMap, TAtlasActivitySide.Right, cOrderEventMap,
    [TAtlasActivityContext.Designer, TAtlasActivityContext.Editor, TAtlasActivityContext.Debugger]));
  AScope.Provide(IAtlasActivityItem, mItem);
end;

end.
