unit Atlas.IDE.Assistants.Access.Hosting.LinkMenu;

// Assistenten-Kopplung (#2377): Menü des Statusfelds „Assistent verbunden“ mit „Trennen“. Das Menü lebt so lange
// wie die Kopplung, die es hält; die Wahl kommt erst nach Popup an (über die Nachrichtenschleife).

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
    procedure DisconnectClicked(Sender: TObject);
  public
    constructor Create;
    destructor Destroy; override;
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
