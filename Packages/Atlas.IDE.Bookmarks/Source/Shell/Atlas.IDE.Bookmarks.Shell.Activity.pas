/// <summary>Fenster „Lesezeichen“ als Eintrag der Aktivitätsleisten.</summary>
/// <remarks>
/// Modul Bookmarks, Teil der Komposition: das Fenster „Lesezeichen“ als Eintrag der Aktivitätsleisten (#3055), links
/// unten. Atlas.IDE.Bookmarks.Shell.Composition meldet ihn über den Scope des Moduls an.</remarks>
unit Atlas.IDE.Bookmarks.Shell.Activity;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Bookmarks.Marks.Contract;

/// <summary>Eintrag „Lesezeichen“ über AScope anmelden; AShow zeigt das Fenster, AIde liefert die laufende
/// Oberfläche mit dem Fenster (nil, solange kein Teil läuft).</summary>
procedure ProvideBookmarksActivity(const AScope: IAtlasModuleScope; const AShow: TProc;
  const AIde: TFunc<IAtlasMarksIde>);

implementation

uses
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Bookmarks.Shell.Texts;

/// <summary>Fenster gerade sichtbar?</summary>
function ShownCall(const AIde: TFunc<IAtlasMarksIde>): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    var
      mIde: IAtlasMarksIde;
    begin
      mIde := AIde();
      Result := (mIde <> nil) and mIde.WindowVisible;
    end;
end;

/// <summary>Fenster verstecken.</summary>
function HideCall(const AIde: TFunc<IAtlasMarksIde>): TProc;
begin
  Result :=
    procedure
    var
      mIde: IAtlasMarksIde;
    begin
      mIde := AIde();
      if mIde <> nil then
      begin
        mIde.HideWindow;
      end;
    end;
end;

/// <summary>Fenster an einer Seite andocken.</summary>
function DockCall(const AIde: TFunc<IAtlasMarksIde>): TProc<TAtlasActivitySide>;
begin
  Result :=
    procedure(ASide: TAtlasActivitySide)
    var
      mIde: IAtlasMarksIde;
    begin
      mIde := AIde();
      if mIde <> nil then
      begin
        mIde.DockWindow(ASide);
      end;
    end;
end;

procedure ProvideBookmarksActivity(const AScope: IAtlasModuleScope; const AShow: TProc;
  const AIde: TFunc<IAtlasMarksIde>);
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
  mParts.IsShown := ShownCall(AIde);
  mParts.Show := AShow;
  mParts.Hide := HideCall(AIde);
  mParts.DockTo := DockCall(AIde);
  mItem := TAtlasActivityItem.Create(mParts);
  AScope.Provide(IAtlasActivityItem, mItem);
end;

end.
