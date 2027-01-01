unit Atlas.IDE.Editor.Completion.Hosting.SettingsSection.Tests;

// Abschnitt „Vervollständigung“ des Moduls Editor (#1455): Liste, Verzögerung und automatische Breite (#227),
// Listenmodus (#497), Favoriten (#458) und „Verlauf zurücksetzen“ (#418); Laden und Speichern über die Seite.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Editor.Completion.Hosting.SettingsSection,
  Atlas.Plugin.Registration.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TEditorCompletionSectionTests = class
  private
    FSection: TAtlasEditorCompletionSection;
    FSectionRef: IAtlasSettingsSection;
    FRegistration: IAtlasRegistration;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Zeilen, Vorschau und gezogene Breite der Liste im Rundweg.</summary>
    [Test]
    procedure ListRoundTrip;
    /// <summary>Verzögerung und automatische Breite (#227).</summary>
    [Test]
    procedure OpenDelayAndAutoWidth;
    [Test]
    procedure ListModeRoundTrip;
    /// <summary>Favoriten (#458): Schalter, Liste, „Entfernen“ und „Alle entfernen“.</summary>
    [Test]
    procedure FavoritesListAndRemove;
    /// <summary>„Verlauf zurücksetzen“ (#418) ruft den Haken und sperrt sich bis zum nächsten Öffnen.</summary>
    [Test]
    procedure ResetHistoryCallsHook;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.Favorites,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.Editor.Completion.Hosting.Settings;

{ TEditorCompletionSectionTests }

procedure TEditorCompletionSectionTests.Setup;
begin
  FSection := TAtlasEditorCompletionSection.Create;
  FSectionRef := TAtlasSettingsSectionAdapter.Create('atlas.editor', FSection);
  FRegistration := ProvideSection(FSectionRef);
end;

procedure TEditorCompletionSectionTests.TearDown;
begin
  FSection := nil;
  RevokeSection(FRegistration, FSectionRef);
end;

procedure TEditorCompletionSectionTests.ListRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.VisibleRows := 12;
  mSettings.Preview := True;
  PutSetting(mSettings, 'ListWidth', 333);
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    Assert.AreEqual('12', EditOf(mPage, 'VisibleRows').Text);
    Assert.IsFalse(FSection.AutoWidth.Checked, 'gezogene Breite');
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
  finally
    mPage.Free;
  end;
  Assert.AreEqual(12, mSaved.VisibleRows);
  Assert.IsTrue(mSaved.Preview);
  Assert.AreEqual(333, TAtlasCompletionListSettings.From(mSaved).ListWidth);
end;

procedure TEditorCompletionSectionTests.OpenDelayAndAutoWidth;
var
  mCompletion: TAtlasCompletionListValues;
  mPage: TAtlasSettingsPage;
  mSettings, mSaved: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'OpenDelayMs', 300);
  PutSetting(mSettings, 'ListWidth', 400);
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(mSettings);
    Assert.AreEqual('300', EditOf(mPage, 'OpenDelayMs').Text);
    Assert.IsFalse(FSection.AutoWidth.Checked);
    EditOf(mPage, 'OpenDelayMs').Text := '0';
    FSection.AutoWidth.Checked := True;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    mCompletion := TAtlasCompletionListSettings.From(mSaved);
    Assert.AreEqual(0, mCompletion.OpenDelayMs);
    Assert.AreEqual(0, mCompletion.ListWidth, 'automatische Breite');
  finally
    mPage.Free;
  end;
end;

procedure TEditorCompletionSectionTests.ListModeRoundTrip;
var
  mPage: TAtlasSettingsPage;
  mSaved: TAtlasPluginSettings;
begin
  // Listenmodus der Vervollständigung (#497).
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.AreEqual(0, FSection.ListModeChoice.Choice, 'nur Treffer');
    Assert.AreEqual(0, FSection.ListScopeChoice.Choice, 'Mitgliederlisten');
    FSection.ListModeChoice.Choice := 2;
    FSection.ListScopeChoice.Choice := 1;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('rest', TAtlasCompletionListSettings.From(mSaved).CompletionListMode);
    Assert.AreEqual('everywhere', TAtlasCompletionListSettings.From(mSaved).CompletionListScope);
    FSection.ListModeChoice.Choice := 1;
    mPage.SaveTo(mSaved);
    Assert.AreEqual('all', TAtlasCompletionListSettings.From(mSaved).CompletionListMode);
    mPage.LoadFrom(mSaved);
    Assert.AreEqual(1, FSection.ListModeChoice.Choice);
    Assert.AreEqual(1, FSection.ListScopeChoice.Choice);
  finally
    mPage.Free;
  end;
end;

/// <summary>ASection liest und löst Favoriten über AFavorites.</summary>
procedure WireFavorites(ASection: TAtlasEditorCompletionSection; AFavorites: TAtlasFavorites);
begin
  ASection.Favorites.OnRemove :=
    procedure(AKeys: TArray<string>)
    var
      mKey: string;
    begin
      for mKey in AKeys do
      begin
        AFavorites.Remove(mKey);
      end;
    end;
  ASection.Favorites.OnFavorites :=
    function: TArray<TAtlasFavorite>
    begin
      Result := AFavorites.Items;
    end;
end;

/// <summary>Drei Favoriten von TDataSet: Open, Close, ParamByName.</summary>
procedure AddFavorites(AFavorites: TAtlasFavorites);
var
  mItem: TAtlasCompletionItem;
  mName: string;
begin
  for mName in TArray<string>.Create('Open', 'Close', 'ParamByName') do
  begin
    mItem := Default(TAtlasCompletionItem);
    mItem.Name := mName;
    mItem.DeclaringClass := 'TDataSet';
    AFavorites.Toggle(mItem);
  end;
end;

procedure TEditorCompletionSectionTests.FavoritesListAndRemove;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mFavorites: TAtlasFavorites;
  mSaved: TAtlasPluginSettings;
begin
  mFavorites := TAtlasFavorites.Create;
  mHost := TForm.CreateNew(nil);
  try
    AddFavorites(mFavorites);
    WireFavorites(FSection, mFavorites);
    // Die Liste braucht ein Fenster, wie in der IDE.
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(FSection.FavoritesCheck.Checked);
    FSection.FavoritesCheck.Checked := False;
    mSaved := TAtlasPluginSettings.Defaults;
    mPage.SaveTo(mSaved);
    Assert.IsFalse(mSaved.Favorites, 'abschaltbar');
    Assert.IsFalse(FSection.Favorites.Remove.Enabled, 'Liste gehört zum Schalter (#890)');
    FSection.FavoritesCheck.Checked := True;
    Assert.AreEqual(3, Integer(FSection.Favorites.List.Items.Count));
    Assert.AreEqual('TDataSet.Open', FSection.Favorites.List.Items[0]);
    FSection.Favorites.List.Selected[1] := True;
    FSection.Favorites.Remove.Click;
    Assert.AreEqual(2, Integer(mFavorites.Count), 'Close gelöst');
    Assert.AreEqual('TDataSet.ParamByName', FSection.Favorites.List.Items[1]);
    FSection.Favorites.RemoveAll.Click;
    Assert.AreEqual(0, Integer(mFavorites.Count));
    Assert.AreEqual(1, Integer(FSection.Favorites.List.Items.Count), 'nur der Hinweis „keine“');
    Assert.IsFalse(FSection.Favorites.RemoveAll.Enabled);
  finally
    mHost.Free;
    mFavorites.Free;
  end;
end;

procedure TEditorCompletionSectionTests.ResetHistoryCallsHook;
var
  mPage: TAtlasSettingsPage;
  mCalls: Integer;
begin
  mCalls := 0;
  FSection.OnResetHistory :=
    procedure
    begin
      Inc(mCalls);
    end;
  mPage := TAtlasSettingsPage.Create(nil);
  try
    mPage.LoadFrom(TAtlasPluginSettings.Defaults);
    Assert.IsTrue(FSection.ResetHistoryButton.Enabled);
    FSection.ResetHistoryButton.Click;
    Assert.AreEqual(1, mCalls);
    Assert.IsFalse(FSection.ResetHistoryButton.Enabled, 'einmal je Öffnen');
  finally
    mPage.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditorCompletionSectionTests);

end.
