/// <summary>Die Suchleiste als Eintrag „Suche“ der Aktivitätsleisten.</summary>
/// <remarks>
/// Modul Search, Teil der Komposition: die Suchleiste als Eintrag „Suche“ der Aktivitätsleisten (#3055). Ein Klick
/// öffnet bzw. schließt die Leiste; sie liegt im Editor und dockt nicht an. Die Plakette zeigt die Treffer der
/// letzten Suche über Dateien. Atlas.IDE.Search.Shell.Composition meldet den Eintrag über den Scope des Moduls
/// an.</remarks>
unit Atlas.IDE.Search.Shell.Activity;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Suchleiste als Eintrag der Aktivitätsleisten über AScope anmelden.</summary>
procedure ProvideSearchActivity(const AScope: IAtlasModuleScope);

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Search.Find.Hosting.Commands,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Shell.Texts;

const
  cId = 'atlas.search';
  /// <summary>Codepunkt „Suchen“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E721;
  /// <summary>Linke Leiste unter Struktur und Gliederung.</summary>
  cOrder = 40;

function BarShown: Boolean;
begin
  Result := TAtlasIdeSearchSession.BarOpen;
end;

/// <summary>Treffer der letzten Suche über Dateien; 0 ohne aktuelle Suche.</summary>
function HitCount: Integer;
begin
  Result := 0;
  if TAtlasIdeSearchSession.FilesCurrent then
  begin
    Result := TAtlasIdeSearchSession.Files.List.HitCount;
  end;
end;

procedure ProvideSearchActivity(const AScope: IAtlasModuleScope);
var
  mParts: TAtlasActivityItemParts;
  mItem: IAtlasActivityItem;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId, TAtlasSearchStrings.Text(TAtlasSearchTextId.ActivitySearch), cGlyph,
    TAtlasActivitySide.Left, cOrder);
  mParts.IsShown := BarShown;
  mParts.Show := TAtlasIdeSearch.Show;
  mParts.Hide := TAtlasIdeSearch.CloseBar;
  mParts.Badge := HitCount;
  mItem := TAtlasActivityItem.Create(mParts);
  AScope.Provide(IAtlasActivityItem, mItem);
end;

end.
