unit Atlas.IDE.Search.UnitSearch.Hosting.Window.Tests;

// Tests für das Aktionsmenü des Fensters „Units suchen“: Die Tasten am Eintrag sind die, die das Fenster im
// jeweiligen Modus verarbeitet.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Search.UnitSearch.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasUnitSearchWindowTests = class
  private
    /// <summary>Tasten der Aktionen Open, OpenForm und AddUses im Menü des Modus AMode, mit | getrennt.</summary>
    function KeysOf(AMode: TAtlasUnitSearchMode): string;
  public
    /// <summary>Enter steht an der Aktion, die Enter im Modus ausführt, Umschalt+Enter an der anderen.</summary>
    [Test]
    procedure MenuShowsTheKeysOfTheMode;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Menus,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Search.UnitSearch.Hosting.Data,
  Atlas.IDE.Search.UnitSearch.Hosting.Window,
  Atlas.IDE.Search.UnitSearch.Providers.Logic;

/// <summary>Taste hinter dem Tabulator in ACaption; '' ohne.</summary>
function KeyOf(const ACaption: string): string;
var
  mTab: Integer;
begin
  Result := '';
  mTab := Pos(#9, ACaption);
  if mTab > 0 then
  begin
    Result := Copy(ACaption, mTab + 1, MaxInt);
  end;
end;

{ TAtlasUnitSearchWindowTests }

function TAtlasUnitSearchWindowTests.KeysOf(AMode: TAtlasUnitSearchMode): string;
var
  mOptions: TAtlasUnitSearchOptions;
  mWindow: TAtlasUnitSearchWindow;
  mMenu: TMenuItem;
  mIndex: Integer;
begin
  mOptions := Default(TAtlasUnitSearchOptions);
  mOptions.Logic := TAtlasUnitSearchLogic.Create;
  mOptions.Mode := AMode;
  mOptions.AddUses := True;
  Result := '';
  mWindow := TAtlasUnitSearchWindow.CreateSearch(nil, mOptions, mOptions.Logic.NewState, Default(TAtlasColors));
  try
    mMenu := nil;
    for mIndex := 0 to mWindow.ComponentCount - 1 do
    begin
      if mWindow.Components[mIndex] is TPopupMenu then
      begin
        mMenu := TPopupMenu(mWindow.Components[mIndex]).Items;
      end;
    end;
    Assert.IsNotNull(mMenu);
    for mIndex := 0 to mMenu.Count - 1 do
    begin
      if mMenu.Items[mIndex].Tag <= Ord(TAtlasUnitSearchAction.AddUses) then
      begin
        Result := Result + KeyOf(mMenu.Items[mIndex].Caption) + '|';
      end;
    end;
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasUnitSearchWindowTests.MenuShowsTheKeysOfTheMode;
begin
  Assert.AreEqual('Enter|Shift+Enter|Alt+Enter|', KeysOf(TAtlasUnitSearchMode.Search));
  Assert.AreEqual('Shift+Enter|Enter|Alt+Enter|', KeysOf(TAtlasUnitSearchMode.Forms));
  Assert.AreEqual('||Enter|', KeysOf(TAtlasUnitSearchMode.UseUnit));
end;

end.
