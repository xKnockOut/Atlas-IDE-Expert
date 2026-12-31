/// <summary>Eigene Kachel „Links“: Knöpfe zu Webseiten und Befehlen.</summary>
/// <remarks>
/// Ansicht der Art Links (#3807): die Knöpfe in ihrer Reihenfolge, umbrechend. Ein Befehl, den die Befehlspalette
/// nicht (mehr) kennt, ist gesperrt und nennt den Grund im Hinweis; sein Modul kann später noch kommen.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Links;

interface

uses
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Panel;

type
  /// <summary>Knöpfe mit Zielen.</summary>
  TAtlasOwnTileLinksPanel = class(TAtlasOwnTilePanel)
  protected
    procedure ReadSource; override;
    procedure ButtonPressed(AIndex: Integer); override;
  public
    function TitleNote: string; override;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts,
  Atlas.Plugin.OwnTiles.Contract;

{ TAtlasOwnTileLinksPanel }

procedure TAtlasOwnTileLinksPanel.ReadSource;
var
  mButtons: TArray<TAtlasOwnTileButtonInfo>;
  mIndex: Integer;
begin
  mButtons := Source.Buttons;
  for mIndex := 0 to High(mButtons) do
  begin
    if not mButtons[mIndex].Known then
    begin
      mButtons[mIndex].Target := TAtlasOwnTileStrings.Fmt(TAtlasOwnTileTextId.UnknownCommand,
        [mButtons[mIndex].Target]);
    end;
  end;
  SetMessage(TAtlasOwnTileLines.Hint(''));
  if mButtons = nil then
  begin
    SetMessage(TAtlasOwnTileLines.Hint(TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.NoButtons)));
  end;
  SetButtons(mButtons);
end;

procedure TAtlasOwnTileLinksPanel.ButtonPressed(AIndex: Integer);
begin
  Source.PressButton(AIndex);
end;

function TAtlasOwnTileLinksPanel.TitleNote: string;
begin
  Result := TAtlasOwnTileLines.KindText(TAtlasOwnTileKind.Links);
end;

end.
