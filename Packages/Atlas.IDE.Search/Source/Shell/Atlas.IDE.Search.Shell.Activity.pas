/// <summary>Die Suchleiste als Eintrag „Suche“ der Aktivitätsleisten.</summary>
/// <remarks>
/// Modul Search, Teil der Komposition: die Suchleiste als Eintrag „Suche“ der Aktivitätsleisten (#3055). Ein Klick
/// öffnet bzw. schließt die Leiste; sie liegt im Editor und dockt nicht an. Die Plakette zeigt die Treffer der
/// letzten Suche über Dateien. Atlas.IDE.Search.Shell.Composition meldet den Eintrag über den Scope des Moduls
/// an.</remarks>
unit Atlas.IDE.Search.Shell.Activity;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Search.Find.Hosting.Commands;

/// <summary>Suchleiste als Eintrag der Aktivitätsleisten über AScope anmelden; ASearchOf liefert die laufende Suche,
/// nil vor dem Start und nach dem Stopp.</summary>
procedure ProvideSearchActivity(const AScope: IAtlasModuleScope; const ASearchOf: TFunc<TAtlasIdeSearch>);

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Search.Shell.Texts;

const
  cId = 'atlas.search';
  /// <summary>Codepunkt „Suchen“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E721;
  /// <summary>Linke Leiste unter Struktur und Gliederung.</summary>
  cOrder = 40;

/// <summary>Ist die Suchleiste offen?</summary>
function BarShown(ASearch: TAtlasIdeSearch): Boolean;
begin
  Result := (ASearch <> nil) and ASearch.Session.BarOpen;
end;

/// <summary>Treffer der letzten Suche über Dateien; 0 ohne aktuelle Suche.</summary>
function HitCount(ASearch: TAtlasIdeSearch): Integer;
begin
  Result := 0;
  if (ASearch <> nil) and ASearch.Session.FilesCurrent then
  begin
    Result := ASearch.Session.Files.List.HitCount;
  end;
end;

/// <summary>Öffnet bzw. schließt die Suchleiste; nichts ohne laufende Suche.</summary>
procedure ShowBar(ASearch: TAtlasIdeSearch; AShow: Boolean);
begin
  if ASearch = nil then
  begin
    Exit;
  end;
  if AShow then
  begin
    ASearch.Show;
  end
  else
  begin
    ASearch.CloseBar;
  end;
end;

procedure ProvideSearchActivity(const AScope: IAtlasModuleScope; const ASearchOf: TFunc<TAtlasIdeSearch>);
var
  mParts: TAtlasActivityItemParts;
  mItem: IAtlasActivityItem;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId, TAtlasSearchStrings.Text(TAtlasSearchTextId.ActivitySearch), cGlyph,
    TAtlasActivitySide.Left, cOrder);
  mParts.IsShown :=
    function: Boolean
    begin
      Result := BarShown(ASearchOf());
    end;
  mParts.Show :=
    procedure
    begin
      ShowBar(ASearchOf(), True);
    end;
  mParts.Hide :=
    procedure
    begin
      ShowBar(ASearchOf(), False);
    end;
  mParts.Badge :=
    function: Integer
    begin
      Result := HitCount(ASearchOf());
    end;
  mItem := TAtlasActivityItem.Create(mParts);
  AScope.Provide(IAtlasActivityItem, mItem);
end;

end.
