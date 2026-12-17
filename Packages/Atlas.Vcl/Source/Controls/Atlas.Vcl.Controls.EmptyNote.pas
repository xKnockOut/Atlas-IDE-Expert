/// <summary>Grauer, umbrechender Leerhinweis an Stelle einer leeren Liste („Keine Probleme“), der sich je nach
/// Zeilenzahl selbst ein- und ausblendet.</summary>
/// <remarks>
/// Leerhinweis an Stelle einer Liste („Keine Probleme“, „Noch keine Einträge“). Frames legten ihn je selbst an: TLabel
/// mit alClient, Rand, ohne Kürzel-Zeichen, grau über UseFontColor, zunächst unsichtbar, und schalteten ihn je nach
/// Zeilenzahl ein. Dabei fehlte mal der Umbruch (langer Text lief rechts hinaus), mal war WordWrap am TLabel gesetzt,
/// dessen Höhe nur bei neuem Text neu gerechnet wird.
/// - Erbt von TAtlasWrapLabel: Der Text bricht bei jeder Breite um.
/// - Grau folgt dem Thema (TAtlasUiTheme.UseFontColor mit clGrayText), auch nach einem Themenwechsel.
/// - ShowIf(AEmpty) blendet ein oder aus; ist List gesetzt, wird die Liste gegengleich geschaltet (für Frames, die
///   die Liste beim Leerhinweis verbergen). Ohne List bleibt die Liste, wie sie ist.</remarks>
unit Atlas.Vcl.Controls.EmptyNote;

interface

uses
  System.Classes,
  Vcl.Controls,
  Atlas.Vcl.Controls.WrapLabel;

type
  TAtlasEmptyNote = class(TAtlasWrapLabel)
  private
    FList: TControl;
    /// <summary>Setzt die vertretene Liste und meldet sich für ihre Freigabe an, damit kein Verweis auf eine
    /// freigegebene Liste bleibt.</summary>
    procedure SetList(AValue: TControl);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    /// <summary>Legt den Hinweis mit alClient, Rand und grauer Schrift an, zunächst unsichtbar.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt den Hinweis bei AEmpty, sonst nicht; eine gesetzte List gegengleich.</summary>
    procedure ShowIf(AEmpty: Boolean);
    /// <summary>Liste, die der Hinweis vertritt (optional).</summary>
    property List: TControl read FList write SetList;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Theme.Service;

{ TAtlasEmptyNote }

constructor TAtlasEmptyNote.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Align := alClient;
  AlignWithMargins := True;
  TAtlasUiTheme.UseFontColor(Self, clGrayText);
  Visible := False;
end;

procedure TAtlasEmptyNote.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  TAtlasControls.ForgetRemoved<TControl>(FList, AComponent, Operation);
end;

procedure TAtlasEmptyNote.SetList(AValue: TControl);
begin
  if FList <> nil then
  begin
    FList.RemoveFreeNotification(Self);
  end;
  FList := AValue;
  if FList <> nil then
  begin
    FList.FreeNotification(Self);
  end;
end;

procedure TAtlasEmptyNote.ShowIf(AEmpty: Boolean);
begin
  Visible := AEmpty;
  if FList <> nil then
  begin
    FList.Visible := not AEmpty;
  end;
end;

end.
