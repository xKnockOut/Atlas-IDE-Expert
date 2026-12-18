/// <summary>Assistenten-Kopplung: Menü des Statusfelds „Assistent verbunden“ mit „Trennen“.</summary>
/// <remarks>
/// Assistenten-Kopplung (#2377): Menü des Statusfelds „Assistent verbunden“ mit „Trennen“. Das Menü lebt so lange
/// wie die Kopplung, die es hält; die Wahl kommt erst nach Popup an (über die Nachrichtenschleife).</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.LinkMenu;

interface

uses
  System.Types,
  System.SysUtils,
  Vcl.Menus,
  Atlas.IDE.Assistants.Access.Contract.Link;

type
  TAtlasLinkStatusMenu = class(TInterfacedObject, IAtlasLinkMenu)
  private
    FMenu: TPopupMenu;
    FOnDisconnect: TProc;
    /// <summary>Menüpunkt „Trennen“ gewählt: an OnDisconnect melden.</summary>
    procedure DisconnectClicked(Sender: TObject);
  public
    /// <summary>Menü mit dem Eintrag „Trennen“.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Popup(const APoint: TPoint; const AOnDisconnect: TProc);
  end;

implementation

uses
  Atlas.IDE.Assistants.Access.Hosting.Texts;

{ TAtlasLinkStatusMenu }

constructor TAtlasLinkStatusMenu.Create;
var
  mItem: TMenuItem;
begin
  inherited Create;
  FMenu := TPopupMenu.Create(nil);
  mItem := TMenuItem.Create(FMenu);
  mItem.Caption := TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LinkDisconnect);
  mItem.OnClick := DisconnectClicked;
  FMenu.Items.Add(mItem);
end;

destructor TAtlasLinkStatusMenu.Destroy;
begin
  FOnDisconnect := nil;
  FMenu.Free;
  inherited Destroy;
end;

procedure TAtlasLinkStatusMenu.Popup(const APoint: TPoint; const AOnDisconnect: TProc);
begin
  FOnDisconnect := AOnDisconnect;
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasLinkStatusMenu.DisconnectClicked(Sender: TObject);
begin
  if Assigned(FOnDisconnect) then
  begin
    FOnDisconnect();
  end;
end;

end.
