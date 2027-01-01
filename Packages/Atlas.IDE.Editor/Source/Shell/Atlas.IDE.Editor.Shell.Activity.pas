/// <summary>Das Fenster „Gliederung“ als Eintrag der Aktivitätsleisten, links unter der Struktur.</summary>
/// <remarks>
/// Modul Editor, Teil der Komposition: das Fenster „Gliederung“ (#537) als Eintrag der Aktivitätsleisten (#3055),
/// links unter der Struktur. Atlas.IDE.Editor.Shell.Composition.Start meldet ihn über den Scope des Moduls an. Im
/// Kontext Designer ist er ohne Wahl des Nutzers ausgeblendet: Dort belegt die Atlas-Struktur des Designer-Moduls
/// dieselbe Stelle (Knopf „Struktur“ je Kontext).</remarks>
unit Atlas.IDE.Editor.Shell.Activity;

interface

uses
  Atlas.IDE.Base.Foundation.ActivityBar;

/// <summary>Fenster „Gliederung“ als Eintrag der Aktivitätsleisten.</summary>
function OutlineActivityItem: IAtlasActivityItem;

implementation

uses
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Editor.Outline.Composition,
  Atlas.IDE.Editor.Outline.Hosting.Window,
  Atlas.IDE.Editor.Shell.Texts;

function OutlineActivityItem: IAtlasActivityItem;
const
  cId = 'atlas.outline';
  /// <summary>Codepunkt „Liste“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $EA37;
  /// <summary>Linke Leiste unter Objektinspektor und Struktur.</summary>
  cOrder = 30;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId, TAtlasEditorStrings.Text(TAtlasEditorTextId.ActivityOutline), cGlyph,
    TAtlasActivitySide.Left, cOrder);
  mParts.Info.HiddenIn := [TAtlasActivityContext.Designer];
  mParts.IsShown := TAtlasIdeOutlineWindow.Visible;
  mParts.Show := TAtlasOutlineComposition.Actions.ShowWindow;
  mParts.Hide := TAtlasIdeOutlineWindow.Hide;
  mParts.DockTo := TAtlasIdeOutlineWindow.DockTo;
  Result := TAtlasActivityItem.Create(mParts);
end;

end.
