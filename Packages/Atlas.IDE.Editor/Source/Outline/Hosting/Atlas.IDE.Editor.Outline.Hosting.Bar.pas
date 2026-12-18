/// <summary>Leiste anpassen im Fenster „Atlas-Gliederung“: Suchfeld, Sichtbarkeit, Art und Sortierung einzeln
/// ausblenden.</summary>
/// <remarks>
/// Leiste anpassen im Fenster „Atlas-Gliederung“ (#3546): Suchfeld, Sichtbarkeit, Art und Sortierung einzeln
/// ausblenden; das Untermenü steht auch im Kontextmenü der Liste. Sichtbarkeit, Art und Sortierung behalten ihre
/// Wahl, das ausgeblendete Suchfeld wird geleert. Eigene Unit, weil der Frame an seiner Längengrenze steht.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Bar;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.Vcl.Controls.BarCustomizer;

type
  TAtlasOutlineBar = class
  public
    /// <summary>Leiste der Knöpfe ist das Elternfenster von AVisibility; ASearch liegt in einer Filterleiste
    /// (TAtlasFilterBar), die mit ausgeblendet wird; der Customizer gehört AOwner.</summary>
    class function Customize(AOwner: TComponent; ASearch: TEdit; AVisibility, AKind, ASort: TControl;
      AListMenu: TPopupMenu): TAtlasBarCustomizer; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Hosting.Texts;

class function TAtlasOutlineBar.Customize(AOwner: TComponent; ASearch: TEdit; AVisibility, AKind, ASort: TControl;
  AListMenu: TPopupMenu): TAtlasBarCustomizer;
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AOwner, 'editor.outline');
  // Die Filterleiste um das Feld ein- und ausblenden.
  mBars.Add('search', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [ASearch.Parent]);
  mBars.SetOnHide('search',
    procedure
    begin
      ASearch.Text := '';
    end);
  mBars.EndGroup;
  mBars.Add('visibility', TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineVisibilityButton),
    [AVisibility]);
  mBars.Add('kind', TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineKindButton), [AKind]);
  mBars.Add('sort', TAtlasBarCustomizer.Text(TAtlasBarTextId.Sorting), [ASort]);
  mBars.AddBars([AVisibility.Parent]);
  mBars.AddToMenu(AListMenu, -1);
  mBars.Load;
  Result := mBars;
end;

end.
