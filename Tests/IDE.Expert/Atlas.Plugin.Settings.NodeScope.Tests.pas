unit Atlas.Plugin.Settings.NodeScope.Tests;

// Optionen je Package (#1903): Besitzer eines Elements und Zusammenführen der Änderungen mehrerer Knoten;
// Speichern einmal für alle Knoten eines Dialogs (#2372).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsNodeScopeTests = class
  public
    [Test]
    procedure BaseTakesElementsWithoutOwner;
    [Test]
    procedure BaseTakesBaseSettings;
    [Test]
    procedure ModuleTakesItsSwitchAndSections;
    [Test]
    procedure ModuleWithoutSwitchTakesOnlySections;
    [Test]
    procedure ModuleOfFollowsMasterSwitch;
    [Test]
    procedure SwitchOfKeyByNameKeyOrPrefix;
    [Test]
    procedure MergeKeepsChangesOfOtherNode;
    [Test]
    procedure MergeWritesNothingWithoutChange;
    [Test]
    procedure BatchWithoutChangeStaysEmpty;
    [Test]
    procedure BatchCollectsChangesOfAllNodes;
    [Test]
    procedure BatchKeepsEmptiedText;
    /// <summary>Zwei Knoten ändern dieselbe Liste (#3807): Verbindung im Tracker umbenannt, Kachel auf der
    /// Willkommensseite angelegt; beides bleibt, in jeder Reihenfolge.</summary>
    [Test]
    procedure BatchMergesListsByEntry;
    /// <summary>Listen ohne "id" und andere Texte überschreibt der spätere Knoten wie bisher.</summary>
    [Test]
    procedure BatchOverwritesOtherTexts;
    [Test]
    procedure BatchClearForgetsChanges;
    /// <summary>Was eine andere IDE gespeichert hat, bleibt; bei demselben Wert gilt der eigene.</summary>
    [Test]
    procedure RebasedKeepsTheOtherIde;
    /// <summary>Zwei IDEs legen je eine Kachel an: Beide bleiben.</summary>
    [Test]
    procedure RebasedMergesTiles;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Groups,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.NodeScope,
  Atlas.Plugin.Settings.TestSupport;

{ TAtlasSettingsNodeScopeTests }

procedure TAtlasSettingsNodeScopeTests.BaseTakesElementsWithoutOwner;
begin
  Assert.IsTrue(TAtlasSettingsNodeScope.Base.Includes(nil, nil));
  Assert.IsFalse(TAtlasSettingsNodeScope.Module('atlas.tests', 'tests').Includes(nil, nil));
end;

procedure TAtlasSettingsNodeScopeTests.BaseTakesBaseSettings;
begin
  Assert.IsTrue(TAtlasSettingsNodeScope.Base.Includes(nil, ['']));
  Assert.IsFalse(TAtlasSettingsNodeScope.Base.Includes(nil, ['tests']));
  Assert.IsFalse(TAtlasSettingsNodeScope.Base.Includes(['atlas.tests'], nil));
  Assert.IsTrue(TAtlasSettingsNodeScope.Base.Includes(nil, ['tests', '']), 'gemischt: in beiden');
end;

procedure TAtlasSettingsNodeScopeTests.ModuleTakesItsSwitchAndSections;
var
  mScope: TAtlasSettingsNodeScope;
begin
  mScope := TAtlasSettingsNodeScope.Module('atlas.tests', 'tests');
  Assert.IsTrue(mScope.Includes(nil, ['TESTS']));
  Assert.IsTrue(mScope.Includes(['atlas.tests'], nil));
  Assert.IsFalse(mScope.Includes(nil, ['debug']));
  Assert.IsFalse(mScope.Includes(nil, ['']));
  // Beitrag eines anderen Moduls: Der Knoten des Abschnitts entscheidet, nicht der Schalter der Einstellung.
  Assert.IsFalse(mScope.Includes(['atlas.vcs'], ['tests']));
  Assert.IsTrue(TAtlasSettingsNodeScope.Module('atlas.vcs', 'vcs').Includes(['atlas.vcs'], ['issues']));
end;

procedure TAtlasSettingsNodeScopeTests.ModuleWithoutSwitchTakesOnlySections;
var
  mScope: TAtlasSettingsNodeScope;
begin
  mScope := TAtlasSettingsNodeScope.Module('atlas.assistants', '');
  Assert.IsFalse(mScope.Includes(nil, ['']));
  Assert.IsTrue(mScope.Includes(['atlas.assistants'], nil));
end;

procedure TAtlasSettingsNodeScopeTests.ModuleOfFollowsMasterSwitch;
var
  mCatalog: TAtlasSettingsCatalog;
  mGroups: TAtlasSettingsGroups;
  mIndex: Integer;
  mSwitch: string;
begin
  mCatalog := TAtlasSettingsCatalog.CreateDefault;
  mGroups := TAtlasSettingsGroups.Create(mCatalog);
  try
    // Ein Modulschalter gehört seinem Modul, „Atlas aktiv“ gehört Base.
    mSwitch := '';
    for mIndex := 0 to mCatalog.Count - 1 do
    begin
      if mCatalog[mIndex].Module = 'tests' then
      begin
        mSwitch := mCatalog[mIndex].Name;
        Break;
      end;
    end;
    Assert.AreNotEqual('', mSwitch, 'Schalter des Moduls Tests im Katalog');
    Assert.AreEqual('tests', TAtlasSettingsNodeScope.ModuleOf(mCatalog, mGroups, mSwitch));
    Assert.AreEqual('', TAtlasSettingsNodeScope.ModuleOf(mCatalog, mGroups, 'Enabled'));
    for mIndex := 0 to mCatalog.Count - 1 do
    begin
      if SameText(mGroups.ParentOf(mCatalog[mIndex].Name), mSwitch) then
      begin
        Assert.AreEqual('tests', TAtlasSettingsNodeScope.ModuleOf(mCatalog, mGroups, mCatalog[mIndex].Name),
          mCatalog[mIndex].Name);
      end;
    end;
  finally
    mGroups.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasSettingsNodeScopeTests.SwitchOfKeyByNameKeyOrPrefix;
var
  mCatalog: TAtlasSettingsCatalog;
  mGroups: TAtlasSettingsGroups;
  mIndex: Integer;
  mKey, mName: string;
begin
  mCatalog := TAtlasSettingsCatalog.CreateDefault;
  mGroups := TAtlasSettingsGroups.Create(mCatalog);
  try
    mKey := '';
    mName := '';
    for mIndex := 0 to mCatalog.Count - 1 do
    begin
      if (mCatalog[mIndex].Module = 'tests') and (mCatalog[mIndex].Key <> '') and
        not SameText(mCatalog[mIndex].Key, mCatalog[mIndex].Name) then
      begin
        mKey := mCatalog[mIndex].Key;
        mName := mCatalog[mIndex].Name;
        Break;
      end;
    end;
    Assert.AreNotEqual('', mKey, 'Schlüssel des Moduls Tests im Katalog');
    Assert.AreEqual('tests', TAtlasSettingsNodeScope.SwitchOfKey(mCatalog, mGroups, mKey));
    Assert.AreEqual('tests', TAtlasSettingsNodeScope.SwitchOfKey(mCatalog, mGroups, mName));
    Assert.AreEqual('', TAtlasSettingsNodeScope.SwitchOfKey(mCatalog, mGroups, 'Enabled'));
    Assert.AreEqual(TAtlasSettingsNodeScope.cVcsSwitch, TAtlasSettingsNodeScope.SwitchOfKey(mCatalog, mGroups,
      'VcsProjects'));
    Assert.AreEqual('', TAtlasSettingsNodeScope.SwitchOfKey(mCatalog, mGroups, 'GibtEsNicht'));
  finally
    mGroups.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasSettingsNodeScopeTests.MergeKeepsChangesOfOtherNode;
var
  mBefore, mAfter, mTarget: IAtlasMemorySettingsStore;
  mNames: TArray<string>;
begin
  mBefore := TAtlasMemorySettingsStore.Create;
  mBefore.WriteInteger('A', 1);
  mBefore.WriteString('B', 'alt');
  mAfter := TAtlasMemorySettingsStore.Create;
  mAfter.WriteInteger('A', 1);
  mAfter.WriteString('B', 'neu');
  // Der gespeicherte Stand hat schon die Änderung eines anderen Knotens an A.
  mTarget := TAtlasMemorySettingsStore.Create;
  mTarget.WriteInteger('A', 5);
  mTarget.WriteString('B', 'alt');
  mNames := TAtlasSettingsMerge.Changes(mBefore, mAfter, mTarget);
  Assert.AreEqual(1, Integer(Length(mNames)));
  Assert.AreEqual(5, mTarget.ReadInteger('A', 0));
  Assert.AreEqual('neu', mTarget.ReadString('B', ''));
end;

procedure TAtlasSettingsNodeScopeTests.MergeWritesNothingWithoutChange;
var
  mBefore, mAfter, mTarget: IAtlasMemorySettingsStore;
begin
  mBefore := TAtlasMemorySettingsStore.Create;
  mBefore.WriteInteger('A', 1);
  mAfter := TAtlasMemorySettingsStore.Create;
  mAfter.WriteInteger('A', 1);
  mTarget := TAtlasMemorySettingsStore.Create;
  mTarget.WriteInteger('A', 7);
  Assert.AreEqual(0, Integer(Length(TAtlasSettingsMerge.Changes(mBefore, mAfter, mTarget))));
  Assert.AreEqual(7, mTarget.ReadInteger('A', 0));
end;

procedure TAtlasSettingsNodeScopeTests.BatchWithoutChangeStaysEmpty;
var
  mBatch: TAtlasSettingsBatch;
  mBase, mResult: TAtlasPluginSettings;
begin
  // Nur angesehene Knoten speichern nichts und melden nichts (#2372).
  mBatch := Default(TAtlasSettingsBatch);
  Assert.AreEqual(0, Integer(Length(mBatch.Add(TAtlasPluginSettings.Defaults, TAtlasPluginSettings.Defaults))));
  Assert.IsFalse(mBatch.HasChanges);
  mBase := TAtlasPluginSettings.Defaults;
  mBase.VisibleRows := 12;
  mResult := mBatch.ApplyTo(mBase);
  Assert.AreEqual(12, mResult.VisibleRows);
end;

procedure TAtlasSettingsNodeScopeTests.BatchCollectsChangesOfAllNodes;
var
  mBatch: TAtlasSettingsBatch;
  mLoaded, mFirst, mSecond, mStored, mResult: TAtlasPluginSettings;
begin
  mBatch := Default(TAtlasSettingsBatch);
  mLoaded := TAtlasPluginSettings.Defaults;
  mFirst := mLoaded;
  mFirst.VisibleRows := 14;
  mSecond := mLoaded;
  PutSetting(mSecond, 'CompletionListMode', 'all');
  Assert.AreEqual(1, Integer(Length(mBatch.Add(mLoaded, mFirst))));
  Assert.AreEqual(1, Integer(Length(mBatch.Add(mLoaded, mSecond))));
  Assert.IsTrue(mBatch.HasChanges);
  // Seit dem Öffnen anderswo gespeichert (gezogene Breite): bleibt erhalten.
  mStored := TAtlasPluginSettings.Defaults;
  PutSetting(mStored, 'PanelWidth', 400);
  mResult := mBatch.ApplyTo(mStored);
  Assert.AreEqual(14, mResult.VisibleRows);
  Assert.AreEqual('all', TextSetting(mResult, 'CompletionListMode'));
  Assert.AreEqual(400, NumberSetting(mResult, 'PanelWidth'));
end;

procedure TAtlasSettingsNodeScopeTests.BatchKeepsEmptiedText;
var
  mBatch: TAtlasSettingsBatch;
  mLoaded, mAfter, mStored: TAtlasPluginSettings;
begin
  mBatch := Default(TAtlasSettingsBatch);
  mLoaded := TAtlasPluginSettings.Defaults;
  PutSetting(mLoaded, 'ContinueCommentsBlockPrefix', '* ');
  mAfter := mLoaded;
  PutSetting(mAfter, 'ContinueCommentsBlockPrefix', '');
  mBatch.Add(mLoaded, mAfter);
  mStored := mLoaded;
  Assert.AreEqual('', TextSetting(mBatch.ApplyTo(mStored), 'ContinueCommentsBlockPrefix'));
end;

/// <summary>Kacheln nach OK: Der Knoten mit AFirst schließt zuerst, dann der mit ASecond; geladen haben beide ALoaded.
/// </summary>
function TilesAfter(const ALoaded, AFirst, ASecond: string): string;
var
  mBatch: TAtlasSettingsBatch;
  mLoaded, mNode: TAtlasPluginSettings;
begin
  mBatch := Default(TAtlasSettingsBatch);
  mLoaded := TAtlasPluginSettings.Defaults;
  PutSetting(mLoaded, 'WelcomePageWidgetsItems', ALoaded);
  mNode := mLoaded;
  PutSetting(mNode, 'WelcomePageWidgetsItems', AFirst);
  mBatch.Add(mLoaded, mNode);
  PutSetting(mNode, 'WelcomePageWidgetsItems', ASecond);
  mBatch.Add(mLoaded, mNode);
  Result := TextSetting(mBatch.ApplyTo(mLoaded), 'WelcomePageWidgetsItems');
end;

procedure TAtlasSettingsNodeScopeTests.BatchMergesListsByEntry;
const
  cLoaded = '[{"id":"a","type":"query","query":"Q","connection":"Firma"}]';
  cRenamed = '[{"id":"a","type":"query","query":"Q","connection":"Lager"}]';
  cAdded = '[{"id":"a","type":"query","query":"Q","connection":"Firma"},{"id":"n","type":"numbers"}]';
  cBoth = '[{"id":"a","type":"query","query":"Q","connection":"Lager"},{"id":"n","type":"numbers"}]';
begin
  Assert.AreEqual(cBoth, TilesAfter(cLoaded, cRenamed, cAdded), 'Tracker zuerst');
  Assert.AreEqual(cBoth, TilesAfter(cLoaded, cAdded, cRenamed), 'Willkommensseite zuerst');
  Assert.AreEqual(cRenamed, TilesAfter(cLoaded, cRenamed, cLoaded), 'nur angesehen');
end;

procedure TAtlasSettingsNodeScopeTests.BatchOverwritesOtherTexts;
var
  mBatch: TAtlasSettingsBatch;
  mLoaded, mFirst, mSecond, mResult: TAtlasPluginSettings;
begin
  mBatch := Default(TAtlasSettingsBatch);
  mLoaded := TAtlasPluginSettings.Defaults;
  PutSetting(mLoaded, 'IssuesQueries', '[{"name":"A","query":"a"}]');
  mFirst := mLoaded;
  PutSetting(mFirst, 'IssuesQueries', '[{"name":"A","query":"b"}]');
  PutSetting(mFirst, 'CompletionListMode', 'all');
  mSecond := mLoaded;
  PutSetting(mSecond, 'IssuesQueries', '[{"name":"A","query":"a"},{"name":"B","query":"c"}]');
  mBatch.Add(mLoaded, mFirst);
  mBatch.Add(mLoaded, mSecond);
  mResult := mBatch.ApplyTo(mLoaded);
  Assert.AreEqual(TextSetting(mSecond, 'IssuesQueries'), TextSetting(mResult, 'IssuesQueries'));
  Assert.AreEqual('all', TextSetting(mResult, 'CompletionListMode'));
end;

procedure TAtlasSettingsNodeScopeTests.BatchClearForgetsChanges;
var
  mBatch: TAtlasSettingsBatch;
  mLoaded, mAfter: TAtlasPluginSettings;
begin
  mBatch := Default(TAtlasSettingsBatch);
  mLoaded := TAtlasPluginSettings.Defaults;
  mAfter := mLoaded;
  mAfter.VisibleRows := 14;
  mBatch.Add(mLoaded, mAfter);
  mBatch.Clear;
  Assert.IsFalse(mBatch.HasChanges);
  Assert.AreEqual(mLoaded.VisibleRows, mBatch.ApplyTo(mLoaded).VisibleRows);
end;

procedure TAtlasSettingsNodeScopeTests.RebasedKeepsTheOtherIde;
var
  mBefore, mOwn, mForeign, mResult: TAtlasPluginSettings;
begin
  mBefore := TAtlasPluginSettings.Defaults;
  mOwn := mBefore;
  mOwn.VisibleRows := 14;
  Assert.AreEqual(14, TAtlasSettingsMerge.Rebased(mBefore, mOwn, mBefore).VisibleRows, 'nichts Fremdes');
  mForeign := mBefore;
  mForeign.VisibleRows := 9;
  PutSetting(mForeign, 'PanelWidth', 400);
  mResult := TAtlasSettingsMerge.Rebased(mBefore, mOwn, mForeign);
  Assert.AreEqual(14, mResult.VisibleRows);
  Assert.AreEqual(400, NumberSetting(mResult, 'PanelWidth'));
end;

procedure TAtlasSettingsNodeScopeTests.RebasedMergesTiles;
var
  mBefore, mOwn, mForeign: TAtlasPluginSettings;
begin
  mBefore := TAtlasPluginSettings.Defaults;
  mOwn := mBefore;
  PutSetting(mOwn, 'WelcomePageWidgetsItems', '[{"id":"a","type":"numbers"}]');
  mForeign := mBefore;
  PutSetting(mForeign, 'WelcomePageWidgetsItems', '[{"id":"b","type":"note"}]');
  mOwn := TAtlasSettingsMerge.Rebased(mBefore, mOwn, mForeign);
  Assert.Contains(TextSetting(mOwn, 'WelcomePageWidgetsItems'), '"id":"a"');
  Assert.Contains(TextSetting(mOwn, 'WelcomePageWidgetsItems'), '"id":"b"');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsNodeScopeTests);

end.
