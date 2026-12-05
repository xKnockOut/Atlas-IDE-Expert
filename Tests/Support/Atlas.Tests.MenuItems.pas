unit Atlas.Tests.MenuItems;

// Einträge eines Menüs nach ihrer Beschriftung finden und anklicken (Tests der Kontextmenüs, z. B. „Leiste
// anpassen“, #3546).

interface

uses
  Vcl.Menus;

type
  TAtlasTestMenus = class
  public
    /// <summary>Eintrag mit der Beschriftung ACaption (ohne Kürzelzeichen) unter AParent; nil, wenn er fehlt.</summary>
    class function ItemOf(AParent: TMenuItem; const ACaption: string): TMenuItem; static;
    /// <summary>Eintrag ACaption unter AParent anklicken; fehlt er, schlägt der Test fehl.</summary>
    class procedure Click(AParent: TMenuItem; const ACaption: string); static;
  end;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework;

class function TAtlasTestMenus.ItemOf(AParent: TMenuItem; const ACaption: string): TMenuItem;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AParent.Count - 1 do
  begin
    if SameStr(StripHotkey(AParent.Items[mIndex].Caption), ACaption) then
    begin
      Exit(AParent.Items[mIndex]);
    end;
  end;
  Result := nil;
end;

class procedure TAtlasTestMenus.Click(AParent: TMenuItem; const ACaption: string);
var
  mItem: TMenuItem;
begin
  mItem := ItemOf(AParent, ACaption);
  Assert.IsNotNull(mItem, ACaption);
  mItem.Click;
end;

end.
