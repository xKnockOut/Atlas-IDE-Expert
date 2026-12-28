unit Atlas.Plugin.Settings.StoreValues.Tests;

// Werte der Plugin-Einstellungen nach Schlüssel (#1455): Lesen, Schreiben und
// Zurücksetzen über x-key, Wahrheitswerte als 0/1, falsche Art und fremde
// Schlüssel, gespeicherte Schlüssel.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Catalog;

type
  [TestFixture]
  TSettingsStoreValuesTests = class
  private
    FCatalog: TAtlasSettingsCatalog;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsValuesOfSettings;
    [Test]
    procedure WritesThroughToSettings;
    /// <summary>„Notiz nach dem Weitergeben behalten“ (#3336): Vorgabe aus, Schreiben und Lesen.</summary>
    [Test]
    procedure NoteAfterHandoffIsStored;
    [Test]
    procedure ResetRestoresDefault;
    [Test]
    procedure WrongKindAndUnknownKeyRaise;
    [Test]
    procedure StoredKeysAreKeysNotNames;
    /// <summary>Listen (x-key mit JSON, z. B. issues.connections) lesen und schreiben sich als Text.</summary>
    [Test]
    procedure JsonKeysAsText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.StoreValues,
  Atlas.Plugin.Settings.TestSupport;

function ValuesOf(ACatalog: TAtlasSettingsCatalog; const ASettings: TAtlasPluginSettings;
  out AStore: IAtlasMemorySettingsStore): IAtlasSettingsValues;
begin
  AStore := TAtlasMemorySettingsStore.FromSettings(ASettings);
  Result := TAtlasSettingsStoreValues.Create(ACatalog, AStore,
    TAtlasMemorySettingsStore.FromSettings(TAtlasPluginSettings.Defaults));
end;

{ TSettingsStoreValuesTests }

procedure TSettingsStoreValuesTests.Setup;
begin
  FCatalog := TAtlasSettingsCatalog.CreateDefault;
end;

procedure TSettingsStoreValuesTests.TearDown;
begin
  FreeAndNil(FCatalog);
end;

procedure TSettingsStoreValuesTests.ReadsValuesOfSettings;
var
  mSettings: TAtlasPluginSettings;
  mStore: IAtlasMemorySettingsStore;
  mValues: IAtlasSettingsValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesBoardOnlyMine', False);
  PutSetting(mSettings, 'IssuesBlameMaxRevisions', 77);
  PutSetting(mSettings, 'IssuesTracker', 'youtrack');
  mValues := ValuesOf(FCatalog, mSettings, mStore);
  Assert.IsFalse(mValues.ReadBoolean('issues.board.onlyMine'));
  Assert.AreEqual(77, mValues.ReadInteger('issues.blameLinks.maxRevisions'));
  Assert.AreEqual('youtrack', mValues.ReadString('issues.tracker'));
  Assert.IsTrue(mValues.Contains('issues.board.onlyMine'));
end;

procedure TSettingsStoreValuesTests.WritesThroughToSettings;
var
  mSettings: TAtlasPluginSettings;
  mStore: IAtlasMemorySettingsStore;
  mValues: IAtlasSettingsValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mValues := ValuesOf(FCatalog, mSettings, mStore);
  mValues.WriteBoolean('issues.board.onlyMine', False);
  mValues.WriteInteger('issues.blameLinks.maxRevisions', 12);
  mValues.WriteString('issues.tracker', 'github');
  Assert.AreEqual(0, mStore.ReadInteger('IssuesBoardOnlyMine', 1));
  mSettings.Load(mStore);
  Assert.IsFalse(FlagSetting(mSettings, 'IssuesBoardOnlyMine'));
  Assert.AreEqual(12, NumberSetting(mSettings, 'IssuesBlameMaxRevisions'));
  Assert.AreEqual('github', TextSetting(mSettings, 'IssuesTracker'));
end;

procedure TSettingsStoreValuesTests.NoteAfterHandoffIsStored;
var
  mSettings: TAtlasPluginSettings;
  mStore: IAtlasMemorySettingsStore;
  mValues: IAtlasSettingsValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mValues := ValuesOf(FCatalog, mSettings, mStore);
  Assert.IsFalse(mValues.ReadBoolean('notes.keepAfterHandoff'), 'Vorgabe: Notiz löschen');
  mValues.WriteBoolean('notes.keepAfterHandoff', True);
  mSettings.Load(mStore);
  Assert.IsTrue(FlagSetting(mSettings, 'NotesKeepAfterHandoff'));
end;

procedure TSettingsStoreValuesTests.ResetRestoresDefault;
var
  mSettings: TAtlasPluginSettings;
  mStore: IAtlasMemorySettingsStore;
  mValues: IAtlasSettingsValues;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesBoardOnlyMine', not FlagSetting(TAtlasPluginSettings.Defaults, 'IssuesBoardOnlyMine'));
  PutSetting(mSettings, 'IssuesTracker', 'github');
  mValues := ValuesOf(FCatalog, mSettings, mStore);
  mValues.Reset('issues.board.onlyMine');
  mValues.Reset('issues.tracker');
  Assert.AreEqual(FlagSetting(TAtlasPluginSettings.Defaults, 'IssuesBoardOnlyMine'),
    mValues.ReadBoolean('issues.board.onlyMine'));
  Assert.AreEqual(TextSetting(TAtlasPluginSettings.Defaults, 'IssuesTracker'), mValues.ReadString('issues.tracker'));
end;

procedure TSettingsStoreValuesTests.WrongKindAndUnknownKeyRaise;
var
  mStore: IAtlasMemorySettingsStore;
  mValues: IAtlasSettingsValues;
begin
  mValues := ValuesOf(FCatalog, TAtlasPluginSettings.Defaults, mStore);
  Assert.WillRaise(
    procedure
    begin
      mValues.ReadInteger('issues.board.onlyMine');
    end, EAtlasSettingsKey);
  Assert.WillRaise(
    procedure
    begin
      mValues.ReadBoolean('gibt.es.nicht');
    end, EAtlasSettingsKey);
  Assert.IsFalse(mValues.Contains('gibt.es.nicht'));
  Assert.AreEqual('', TAtlasSettingsStoreValues.PluginName(FCatalog, 'gibt.es.nicht'));
  Assert.AreEqual('IssuesBoardOnlyMine', TAtlasSettingsStoreValues.PluginName(FCatalog, 'issues.board.onlyMine'));
end;

procedure TSettingsStoreValuesTests.StoredKeysAreKeysNotNames;
var
  mStore: IAtlasMemorySettingsStore;
  mValues: IAtlasSettingsValues;
  mKeys: TArray<string>;
  mKey: string;
  mFound: Boolean;
begin
  mValues := ValuesOf(FCatalog, TAtlasPluginSettings.Defaults, mStore);
  mKeys := mValues.StoredKeys;
  mFound := False;
  for mKey in mKeys do
  begin
    Assert.AreNotEqual('IssuesBoardOnlyMine', mKey);
    if mKey = 'issues.board.onlyMine' then
    begin
      mFound := True;
    end;
  end;
  Assert.IsTrue(mFound, 'issues.board.onlyMine fehlt');
end;

procedure TSettingsStoreValuesTests.JsonKeysAsText;
var
  mSettings: TAtlasPluginSettings;
  mStore: IAtlasMemorySettingsStore;
  mValues: IAtlasSettingsValues;
  mJson: string;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mValues := ValuesOf(FCatalog, mSettings, mStore);
  Assert.AreEqual('[]', mValues.ReadString('issues.connections'));
  mJson := '[{"name":"Firma","provider":"youtrack","url":"https://youtrack.example.com"}]';
  mValues.WriteString('issues.connections', mJson);
  mSettings.Load(mStore);
  Assert.AreEqual(mJson, TextSetting(mSettings, 'IssuesConnections'));
  Assert.WillRaise(
    procedure
    begin
      mValues.ReadInteger('issues.connections');
    end, EAtlasSettingsKey);
end;

initialization
  TDUnitX.RegisterTestFixture(TSettingsStoreValuesTests);

end.
