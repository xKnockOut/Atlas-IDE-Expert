unit Atlas.Vcl.Controls.BarCustomizer.Tests;

// Leiste anpassen in den Andockfenstern (Baustein TAtlasBarCustomizer): Untermenü mit Häkchen je Element, Ausblenden
// und „Alle zeigen“, leere Leiste verschwindet und kommt an ihre Stelle zurück, gesperrte Elemente, Filter auf
// ihre Vorgabe, Untermenü im Kontextmenü der Liste, Neuladen nach geänderten Einstellungen. Die Einträge stehen,
// ohne dass jemand das Untermenü aufklappt (OnClick): Die gethemten Menüs der IDE rufen es nicht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  TAtlasBarCustomizerTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MenuHidesAndShowsElements;
    [Test]
    procedure EmptyBarDisappearsAndReturnsInPlace;
    [Test]
    procedure UnavailableIsDisabledAndHiddenFilterResets;
    [Test]
    procedure ListMenuGetsTheSameSubMenu;
    [Test]
    procedure ApplyAllReloadsFromTheStore;
    [Test]
    procedure SubMenuIsFilledWithoutOpening;
    [Test]
    procedure ToggleKeepsTheClickedItem;
  end;

implementation

uses
  Atlas.Tests.MenuItems,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Vcl.Controls.BarCustomizer;

type
  /// <summary>Fenster mit zwei Leisten oben, Liste und Statuszeile unten; Speicher im Feld Stored.</summary>
  TBarHost = class
  public
    Form: TForm;
    Bar1, Bar2: TFlowPanel;
    Run, Refresh: TButton;
    Search: TEdit;
    List: TListBox;
    Status: TLabel;
    Menu: TPopupMenu;
    Bars: TAtlasBarCustomizer;
    Stored: string;
    Saves: Integer;
    constructor Create;
    destructor Destroy; override;
  end;

function NewBar(AForm: TForm; ATop: Integer): TFlowPanel;
begin
  Result := TFlowPanel.Create(AForm);
  Result.Top := ATop;
  Result.Height := 30;
  Result.Align := alTop;
  Result.Parent := AForm;
end;

constructor TBarHost.Create;
var
  mStore: TAtlasBarStore;
begin
  inherited Create;
  Form := TForm.CreateNew(nil);
  Form.SetBounds(0, 0, 400, 300);
  Bar1 := NewBar(Form, 0);
  Bar2 := NewBar(Form, 30);
  Run := TButton.Create(Form);
  Run.Caption := 'Aus&führen';
  Run.Parent := Bar1;
  Refresh := TButton.Create(Form);
  Refresh.Parent := Bar1;
  Search := TEdit.Create(Form);
  Search.Parent := Bar2;
  Status := TLabel.Create(Form);
  Status.Align := alBottom;
  Status.Parent := Form;
  List := TListBox.Create(Form);
  List.Align := alClient;
  List.Parent := Form;
  Menu := TPopupMenu.Create(Form);
  Menu.Items.Add(NewItem('Kopieren', 0, False, True, nil, 0, ''));
  Bars := TAtlasBarCustomizer.Create(Form, 'test.window');
  // Beschriftung aus dem Knopf, ohne Kürzelzeichen.
  Bars.AddControl('run', Run);
  Bars.Add('refresh', 'Neu einlesen', [Refresh]);
  Bars.EndGroup;
  Bars.Add('search', 'Suchfeld', [Search]);
  Bars.Add('status', 'Statuszeile', [Status]);
  Bars.AddBars([Bar1, Bar2]);
  Bars.AttachMenu(Status);
  mStore.Load :=
    function: string
    begin
      Result := Stored;
    end;
  mStore.Save :=
    procedure(AText: string)
    begin
      Stored := AText;
      Inc(Saves);
    end;
  Bars.SetStore(mStore);
end;

destructor TBarHost.Destroy;
begin
  Form.Free;
  inherited Destroy;
end;

/// <summary>Untermenü „Leiste anpassen“ in AMenu, ohne es aufzuklappen.</summary>
function OpenSub(AMenu: TPopupMenu): TMenuItem;
begin
  Result := TAtlasTestMenus.ItemOf(AMenu.Items, 'Leiste anpassen');
  Assert.IsNotNull(Result);
end;

{ TAtlasBarCustomizerTests }

procedure TAtlasBarCustomizerTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBarCustomizerTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBarCustomizerTests.MenuHidesAndShowsElements;
var
  mHost: TBarHost;
  mSub: TMenuItem;
begin
  mHost := TBarHost.Create;
  try
    mHost.Bars.Load;
    Assert.AreSame(mHost.Bars.BarMenu, mHost.Bar1.PopupMenu, 'Rechtsklick auf die Leiste');
    Assert.AreSame(mHost.Bars.BarMenu, mHost.Status.PopupMenu, 'Rechtsklick auf die Statuszeile');
    mSub := OpenSub(mHost.Bars.BarMenu);
    Assert.IsTrue(TAtlasTestMenus.ItemOf(mSub, 'Neu einlesen').Checked);
    TAtlasTestMenus.Click(mSub, 'Statuszeile');
    mSub := OpenSub(mHost.Bars.BarMenu);
    TAtlasTestMenus.Click(mSub, 'Neu einlesen');
    Assert.IsFalse(mHost.Refresh.Visible);
    Assert.IsTrue(mHost.Run.Visible);
    Assert.IsFalse(mHost.Status.Visible);
    Assert.AreEqual('refresh,status', mHost.Stored, 'in der Reihenfolge der Leiste');
    Assert.AreEqual(2, mHost.Saves);
    mSub := OpenSub(mHost.Bars.BarMenu);
    Assert.IsFalse(TAtlasTestMenus.ItemOf(mSub, 'Neu einlesen').Checked);
    TAtlasTestMenus.Click(mSub, 'Alle zeigen');
    Assert.AreEqual('', mHost.Stored);
    Assert.IsTrue(mHost.Refresh.Visible);
    Assert.IsTrue(mHost.Status.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasBarCustomizerTests.EmptyBarDisappearsAndReturnsInPlace;
var
  mHost: TBarHost;
begin
  mHost := TBarHost.Create;
  try
    mHost.Stored := 'run,refresh';
    mHost.Bars.Load;
    Assert.IsFalse(mHost.Bar1.Visible, 'nichts mehr sichtbar');
    Assert.IsTrue(mHost.Bar2.Visible);
    mHost.Bars.SetHidden(nil);
    Assert.IsTrue(mHost.Bar1.Visible);
    Assert.IsTrue(mHost.Bar1.Top < mHost.Bar2.Top, 'wieder über der zweiten Leiste');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasBarCustomizerTests.UnavailableIsDisabledAndHiddenFilterResets;
var
  mHost: TBarHost;
  mResets: Integer;
  mSub: TMenuItem;
begin
  mHost := TBarHost.Create;
  try
    mResets := 0;
    mHost.Search.Text := 'abc';
    mHost.Bars.SetOnHide('search',
      procedure
      begin
        mHost.Search.Text := '';
        Inc(mResets);
      end);
    mHost.Bars.SetAvailable('run',
      function: Boolean
      begin
        Result := False;
      end);
    mHost.Stored := 'search';
    mHost.Bars.Load;
    Assert.AreEqual('', mHost.Search.Text, 'ausgeblendeter Filter steht auf seiner Vorgabe');
    Assert.AreEqual(1, mResets);
    Assert.IsFalse(mHost.Run.Visible, 'nicht verfügbar');
    mSub := OpenSub(mHost.Bars.BarMenu);
    Assert.IsFalse(TAtlasTestMenus.ItemOf(mSub, 'Ausführen').Enabled);
    Assert.IsTrue(TAtlasTestMenus.ItemOf(mSub, 'Ausführen').Checked, 'nicht ausgeblendet, nur gerade nicht da');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasBarCustomizerTests.ListMenuGetsTheSameSubMenu;
var
  mHost: TBarHost;
  mSub: TMenuItem;
begin
  mHost := TBarHost.Create;
  try
    mHost.Bars.Load;
    mSub := mHost.Bars.AddToMenu(mHost.Menu, 1);
    Assert.AreEqual(1, mHost.Menu.Items.IndexOf(mSub));
    TAtlasTestMenus.Click(mSub, 'Suchfeld');
    Assert.IsFalse(mHost.Search.Visible);
    Assert.AreEqual('search', mHost.Stored);
    Assert.AreNotSame(mHost.Bars.BarMenu, mHost.List.PopupMenu, 'fremde Menüs bleiben');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasBarCustomizerTests.ApplyAllReloadsFromTheStore;
var
  mHost: TBarHost;
begin
  mHost := TBarHost.Create;
  try
    mHost.Bars.Load;
    mHost.Stored := 'status';
    TAtlasBarCustomizer.ApplyAll;
    Assert.IsFalse(mHost.Status.Visible);
    Assert.AreEqual(0, mHost.Saves, 'Neuladen schreibt nichts');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasBarCustomizerTests.SubMenuIsFilledWithoutOpening;
var
  mHost: TBarHost;
  mSub: TMenuItem;
  mAvailable: Boolean;
begin
  mHost := TBarHost.Create;
  try
    mAvailable := True;
    mHost.Bars.SetAvailable('search',
      function: Boolean
      begin
        Result := mAvailable;
      end);
    mSub := mHost.Bars.AddToMenu(mHost.Menu, -1);
    // Nach dem Untermenü angemeldet: steht trotzdem darin.
    mHost.Bars.Add('later', 'Später', [mHost.List]);
    mHost.Stored := 'refresh';
    mHost.Bars.Load;
    Assert.IsNotNull(TAtlasTestMenus.ItemOf(mSub, 'Später'), 'später angemeldet');
    Assert.IsFalse(TAtlasTestMenus.ItemOf(mSub, 'Neu einlesen').Checked, 'geladen ausgeblendet');
    Assert.IsTrue(TAtlasTestMenus.ItemOf(mSub, 'Ausführen').Checked);
    Assert.IsNotNull(TAtlasTestMenus.ItemOf(OpenSub(mHost.Bars.BarMenu), 'Alle zeigen'), 'Menü der Leiste');
    mHost.Bars.SetHidden(TArray<string>.Create('run'));
    Assert.IsFalse(TAtlasTestMenus.ItemOf(mSub, 'Ausführen').Checked, 'Häkchen ohne Aufklappen');
    Assert.IsTrue(TAtlasTestMenus.ItemOf(mSub, 'Neu einlesen').Checked);
    mAvailable := False;
    mHost.Bars.Apply;
    Assert.IsFalse(TAtlasTestMenus.ItemOf(mSub, 'Suchfeld').Enabled, 'Sperre nach Apply');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasBarCustomizerTests.ToggleKeepsTheClickedItem;
var
  mHost: TBarHost;
  mSub, mItem: TMenuItem;
begin
  mHost := TBarHost.Create;
  try
    mHost.Bars.Load;
    mSub := OpenSub(mHost.Bars.BarMenu);
    mItem := TAtlasTestMenus.ItemOf(mSub, 'Suchfeld');
    mItem.Click;
    // Der Klick läuft noch im Eintrag: Er darf dabei nicht freigegeben und neu angelegt werden.
    Assert.AreSame(mItem, TAtlasTestMenus.ItemOf(mSub, 'Suchfeld'));
    Assert.IsFalse(mItem.Checked);
    Assert.IsFalse(mHost.Search.Visible);
  finally
    mHost.Free;
  end;
end;

end.
