/// <summary>Steuerelemente des Seitenfensters „Gliederung“: Felder der Leiste, Liste, Menüs und Maße.</summary>
/// <remarks>
/// Steuerelemente des Seitenfensters „Gliederung“ (#537, #3096): Felder der
/// Leiste, Liste und Menüs, Maße; Grundlage der Kette bis TAtlasOutlineFrame.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Frame.Parts;

interface

uses
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.Forms,
  Atlas.Plugin.Outline.Model;

type
  /// <summary>Steuerelemente des Seitenfensters „Gliederung“; Grundlage von TAtlasOutlineFrame.</summary>
  TAtlasOutlineFrameParts = class(TFrame)
  protected const
    /// <summary>Höhe der Knöpfe der Leiste bei 96 dpi.</summary>
    cButtonHeight = 24;
  protected
    FTop: TFlowPanel;
    FSearch: TEdit;
    FVisibilityButton: TButton;
    FKindButton: TButton;
    FSortButton: TButton;
    FList: TListBox;
    FMessage: TLabel;
    FVisibilityMenu: TPopupMenu;
    FKindMenu: TPopupMenu;
    /// <summary>Menü des Knopfs „Ordnung“ (#2580).</summary>
    FSortMenu: TPopupMenu;
    FListMenu: TPopupMenu;
    FFollowItem: TMenuItem;
    FBodyItem: TMenuItem;
    FAllBodiesItem: TMenuItem;
    /// <summary>Unter der Liste: alle fehlenden Rümpfe des Typs am Cursor anlegen (#2577).</summary>
    FBodiesButton: TButton;
    /// <summary>„Geerbte zeigen“ im Menü „Art“ und „Überschreiben“ im Kontextmenü (#2581).</summary>
    FInheritedItem: TMenuItem;
    /// <summary>„Nur geänderte“ im Menü „Art“; nur sichtbar, solange es einen Vergleichsstand gibt (#2576).</summary>
    FOnlyChangedItem: TMenuItem;
    FOverrideItem: TMenuItem;
    /// <summary>Neuer Knopf in der Leiste, AWidth in Pixeln bei 96 DPI.</summary>
    function NewButton(AWidth: Integer): TButton;
    /// <summary>AValue von 96 DPI auf die aktuelle Auflösung umgerechnet.</summary>
    function Scale(AValue: Integer): Integer;
    /// <summary>Die Liste hat ein Fenster oder kann eins bekommen (Formular darüber).</summary>
    function ListCanHaveHandle: Boolean;
    /// <summary>Text der Ordnung ASort im Menü und auf dem Knopf „Ordnung“.</summary>
    class function SortCaption(ASort: TAtlasOutlineSort): string; static;
    /// <summary>Art zum Eintrag ATag des Menüs „Art“ (Reihenfolge wie die Texte des Menüs).</summary>
    class function KindCategory(ATag: Integer): TAtlasOutlineCategory; static;
  public
    /// <summary>Suchfeld.</summary>
    property Search: TEdit read FSearch;
    /// <summary>Liste der Gliederung.</summary>
    property List: TListBox read FList;
    /// <summary>Hinweis an Stelle der leeren Liste.</summary>
    property MessageLabel: TLabel read FMessage;
    /// <summary>Menü des Knopfs „Sichtbarkeit“.</summary>
    property VisibilityMenu: TPopupMenu read FVisibilityMenu;
    /// <summary>Menü des Knopfs „Art“.</summary>
    property KindMenu: TPopupMenu read FKindMenu;
    /// <summary>Menü des Knopfs für die Ordnung.</summary>
    property SortMenu: TPopupMenu read FSortMenu;
    /// <summary>Kontextmenü der Liste.</summary>
    property ListMenu: TPopupMenu read FListMenu;
    /// <summary>Knopf zum Anlegen fehlender Rümpfe.</summary>
    property BodiesButton: TButton read FBodiesButton;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.IDE.Editor.Outline.Hosting.Texts;

const
  cSortTexts: array[TAtlasOutlineSort] of TAtlasOutlineWindowTextId = (TAtlasOutlineWindowTextId.OutlineSortSource,
    TAtlasOutlineWindowTextId.OutlineSortAlphabetical, TAtlasOutlineWindowTextId.OutlineSortCalls);
  cKindCategories: array[0..7] of TAtlasOutlineCategory = (TAtlasOutlineCategory.TypeDecl,
    TAtlasOutlineCategory.Field, TAtlasOutlineCategory.Method, TAtlasOutlineCategory.PropertyDecl,
    TAtlasOutlineCategory.Constant, TAtlasOutlineCategory.Variable, TAtlasOutlineCategory.Routine,
    TAtlasOutlineCategory.EnumMember);

function TAtlasOutlineFrameParts.NewButton(AWidth: Integer): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := FTop;
  Result.AlignWithMargins := True;
  Result.Width := Scale(AWidth);
  Result.Height := Scale(cButtonHeight);
end;

function TAtlasOutlineFrameParts.Scale(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

function TAtlasOutlineFrameParts.ListCanHaveHandle: Boolean;
begin
  Result := FList.HandleAllocated or (GetParentForm(FList) <> nil);
end;

class function TAtlasOutlineFrameParts.SortCaption(ASort: TAtlasOutlineSort): string;
begin
  Result := TAtlasOutlineWindowStrings.Text(cSortTexts[ASort]);
end;

class function TAtlasOutlineFrameParts.KindCategory(ATag: Integer): TAtlasOutlineCategory;
begin
  Result := cKindCategories[ATag];
end;

end.
