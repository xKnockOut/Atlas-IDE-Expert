/// <summary>Fenster „Lesezeichen“ als Eintrag der Aktivitätsleisten.</summary>
/// <remarks>
/// Modul Bookmarks, Teil der Komposition: das Fenster „Lesezeichen“ als Eintrag der Aktivitätsleisten (#3055), links
/// unten. Atlas.IDE.Bookmarks.Shell.Composition meldet ihn über den Scope des Moduls an.</remarks>
unit Atlas.IDE.Bookmarks.Shell.Activity;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Eintrag „Lesezeichen“ über AScope anmelden; AShow zeigt das Fenster.</summary>
procedure ProvideBookmarksActivity(const AScope: IAtlasModuleScope; const AShow: TProc);

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Bookmarks.Marks.Hosting.Window,
  Atlas.IDE.Bookmarks.Shell.Texts;

procedure ProvideBookmarksActivity(const AScope: IAtlasModuleScope; const AShow: TProc);
const
  cId = 'atlas.bookmarks';
  /// <summary>Codepunkt „Lesezeichen“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E8A4;
  /// <summary>Linke Leiste unter „Atlas-Prüfung“.</summary>
  cOrder = 70;
var
  mParts: TAtlasActivityItemParts;
  mItem: IAtlasActivityItem;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId,
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.ActivityBookmarks), cGlyph, TAtlasActivitySide.Left,
    cOrder);
  mParts.IsShown := TAtlasIdeBookmarksWindow.Visible;
  mParts.Show := AShow;
  mParts.Hide := TAtlasIdeBookmarksWindow.Hide;
  mParts.DockTo := TAtlasIdeBookmarksWindow.DockTo;
  mItem := TAtlasActivityItem.Create(mParts);
  AScope.Provide(IAtlasActivityItem, mItem);
end;

end.
