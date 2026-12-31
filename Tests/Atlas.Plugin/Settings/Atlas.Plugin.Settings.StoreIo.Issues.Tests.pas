/// <summary>Tests der Einstellungen für Tracker, Versionsverwaltung und Willkommensseite.</summary>
unit Atlas.Plugin.Settings.StoreIo.Issues.Tests;

// Tests der Einstellungen für Tracker, Versionsverwaltung und Willkommensseite.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.ModuleRules.TestSupport;

type
  /// <summary>Einstellungen von Tracker, Versionsverwaltung und Willkommensseite.</summary>
  [TestFixture]
  TAtlasIssueSettingsTests = class
  private
    /// <summary>Grenzen aller Module, wie im Plugin.</summary>
    FRules: TAllModuleRules;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>#1260: issues.connections als JSON-Liste in settings.json, nie in der Registry; leere Liste
    /// ohne Eintrag, kaputter Text nie in die Datei.</summary>
    [Test]
    procedure IssuesConnectionsGoToGlobalFile;
    /// <summary>#1261: issues.projects wie die Verbindungen als JSON-Liste in settings.json.</summary>
    [Test]
    procedure IssuesProjectsGoToGlobalFile;
    /// <summary>#1262: issues.queries wie die Verbindungen als JSON-Liste in settings.json; issues.queryPicker
    /// bleibt in der Registry.</summary>
    [Test]
    procedure IssuesQueriesGoToGlobalFile;
    /// <summary>#1285: vcs.provider, vcs.git.path, vcs.svn.path und vcs.timeoutSeconds in settings.json (der
    /// Server liest dieselben Werte), nie in der Registry; ungültige Werte werden zur Vorgabe. #1288:
    /// vcs.branch.confirm nur im Plugin (Registry).</summary>
    [Test]
    procedure VcsSettingsGoToGlobalFile;
    /// <summary>Schnellaktionen der Willkommensseite (#764): Vorgaben, Normalisieren, Speichern und Laden.</summary>
    [Test]
    procedure WelcomeQuickActionOptions;
    /// <summary>Meine Issues (#765): Vorgaben, Normalisieren (Leerzeichen am Ende des Commit-Musters bleibt),
    /// Speichern und Laden.</summary>
    [Test]
    procedure WelcomeIssuesOptions;
    /// <summary>Tracker nachführen (#1266): Vorgaben, Normalisieren und Speichern.</summary>
    [Test]
    procedure IssuesSyncOptions;
    /// <summary>Zeiterfassung (#1267): ab Werk aus, Leerlauf 10, Rundung 5, Grenzen, Speichern und Laden.</summary>
    [Test]
    procedure IssuesGitHubStateOptions;
    [Test]
    procedure IssuesGitHubPullRequestOptions;
    /// <summary>issues.finishCheck.timeoutSeconds (#2053): Vorgabe, Grenzen, Laden und Speichern.</summary>
    [Test]
    procedure IssuesFinishCheckTimeout;
    [Test]
    procedure IssuesTimeOptions;
    /// <summary>Kommentar-Editor (#1278): Schalter und Textbausteine mit Vorgaben, Normalisieren und
    /// Speichern.</summary>
    [Test]
    procedure IssuesCommentOptions;
    /// <summary>Feldleiste und Reiter „Verlauf“ (#2434, #2451): issues.preview.fields, .hiddenFields und .history
    /// mit Vorgaben, Normalisieren und Speichern.</summary>
    [Test]
    procedure IssuesPreviewFieldOptions;
    /// <summary>Textfelder und Akzeptanzkriterien (#3640).</summary>
    [Test]
    procedure IssuesTextFieldOptions;
    /// <summary>issues.avatars (#2455) und issues.reactions (#2457): ab Werk an, beide einzeln abschaltbar.</summary>
    [Test]
    procedure IssuesAvatarAndReactionOptions;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.IDE.Welcome.Page.Internals.QuickActions,
  Atlas.IDE.Tracker.Issues.Internals.Naming,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Scopes,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Tracker.Issues.Contract.Settings;

{ TAtlasIssueSettingsTests }

procedure TAtlasIssueSettingsTests.Setup;
begin
  FRules := TAllModuleRules.Create;
end;

procedure TAtlasIssueSettingsTests.TearDown;
begin
  FreeAndNil(FRules);
end;

procedure TAtlasIssueSettingsTests.IssuesConnectionsGoToGlobalFile;
const
  cList = '[{"name": "Firma", "provider": "youtrack", "url": "https://youtrack.firma.local"}]';
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('[]', TextSetting(mSettings, 'IssuesConnections'));
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.Save(mStore);
  Assert.IsFalse(mRouted.Text.Contains('issues'), 'leere Liste ohne Eintrag: ' + mRouted.Text);
  PutSetting(mSettings, 'IssuesConnections', cList);
  mSettings.Save(mStore);
  Assert.Contains(mRouted.Text, '"connections": [{"name": "Firma"');
  Assert.AreEqual('', mRegistry.ReadString('IssuesConnections', ''), 'nicht in der Registry');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(TextSetting(mLoaded, 'IssuesConnections').Contains('"Firma"'),
    TextSetting(mLoaded, 'IssuesConnections'));
  // Kaputter Text kommt nie in die Datei; der gespeicherte Stand bleibt.
  mStore.WriteString('IssuesConnections', '[{"name": ');
  Assert.Contains(mRouted.Text, '"Firma"');
  // Falsche Art in der Datei (der Server meldet sie): Vorgabe.
  mRouted := TAtlasRoutedSettingsStore.Create(TMemoryStore.Create, '{"issues": {"connections": "Firma"}}');
  mStore := mRouted;
  mLoaded.Load(mStore);
  Assert.AreEqual('[]', TextSetting(mLoaded, 'IssuesConnections'));
  Assert.IsTrue(MatchText('issues.connections', TAtlasSettingsScopes.IdeManagedPaths), 'nicht im Dialog');
end;
procedure TAtlasIssueSettingsTests.IssuesProjectsGoToGlobalFile;
const
  cList = '[{"match": "C:\\Projekte\\Kasse\\Kasse.groupproj", "connection": "Firma", "project": "KASSE"}]';
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('[]', TextSetting(mSettings, 'IssuesProjects'));
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.Save(mStore);
  Assert.IsFalse(mRouted.Text.Contains('projects'), 'leere Liste ohne Eintrag: ' + mRouted.Text);
  PutSetting(mSettings, 'IssuesProjects', cList);
  mSettings.Save(mStore);
  Assert.Contains(mRouted.Text, '"projects": [{"match": ');
  Assert.AreEqual('', mRegistry.ReadString('IssuesProjects', ''), 'nicht in der Registry');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(TextSetting(mLoaded, 'IssuesProjects').Contains('"KASSE"'), TextSetting(mLoaded, 'IssuesProjects'));
  mRouted := TAtlasRoutedSettingsStore.Create(TMemoryStore.Create, '{"issues": {"projects": 3}}');
  mStore := mRouted;
  mLoaded.Load(mStore);
  Assert.AreEqual('[]', TextSetting(mLoaded, 'IssuesProjects'), 'falsche Art: Vorgabe');
  Assert.IsTrue(MatchText('issues.projects', TAtlasSettingsScopes.IdeManagedPaths), 'nicht im Dialog');
end;
procedure TAtlasIssueSettingsTests.IssuesQueriesGoToGlobalFile;
const
  cList = '[{"name": "Sprint", "query": "#{Aktueller Sprint}", "connection": "Firma"}]';
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.Save(mStore);
  Assert.IsFalse(mRouted.Text.Contains('queries'), 'leere Liste ohne Eintrag: ' + mRouted.Text);
  PutSetting(mSettings, 'IssuesQueries', cList);
  PutSetting(mSettings, 'IssuesQueryPicker', False);
  mSettings.Save(mStore);
  Assert.Contains(mRouted.Text, '"queries": [{"name": ');
  Assert.AreEqual('', mRegistry.ReadString('IssuesQueries', ''), 'nicht in der Registry');
  Assert.AreEqual(0, mRegistry.ReadInteger('IssuesQueryPicker', 1), 'Klappliste in der Registry');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(TextSetting(mLoaded, 'IssuesQueries').Contains('"Sprint"'), TextSetting(mLoaded, 'IssuesQueries'));
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesQueryPicker'));
  Assert.IsTrue(MatchText('issues.queries', TAtlasSettingsScopes.IdeManagedPaths), 'nicht im Dialog');
end;
/// <summary>#1285: Art, Werkzeugpfade und Zeitlimit in settings.json, ungültige Werte zur Vorgabe.</summary>
procedure VcsToolSettingsGoToGlobalFile;
const
  cGit = 'D:\Portable\Git\cmd\git.exe';
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('auto', mSettings.VcsProvider);
  Assert.AreEqual('', mSettings.VcsGitPath, 'leer = automatisch suchen');
  Assert.AreEqual('', mSettings.VcsSvnPath);
  Assert.AreEqual(15, mSettings.VcsTimeoutSeconds);
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.VcsProvider := 'svn';
  mSettings.VcsGitPath := cGit;
  mSettings.VcsTimeoutSeconds := 60;
  mSettings.Save(mStore);
  Assert.Contains(mRouted.Text, '"provider": "svn"');
  Assert.Contains(mRouted.Text, '"timeoutSeconds": 60');
  Assert.Contains(mRouted.Text, '"git": {');
  Assert.AreEqual('', mRegistry.ReadString('VcsGitPath', ''), 'nicht in der Registry');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.AreEqual('svn', mLoaded.VcsProvider);
  Assert.AreEqual(cGit, mLoaded.VcsGitPath);
  Assert.AreEqual('', mLoaded.VcsSvnPath);
  Assert.AreEqual(60, mLoaded.VcsTimeoutSeconds);
  mRouted := TAtlasRoutedSettingsStore.Create(TMemoryStore.Create,
    '{"vcs": {"provider": "cvs", "svn": {"path": "  s.exe "}, "timeoutSeconds": 0}}');
  mStore := mRouted;
  mLoaded.Load(mStore);
  Assert.AreEqual('auto', mLoaded.VcsProvider, 'unbekannte Art: Vorgabe');
  Assert.AreEqual('s.exe', mLoaded.VcsSvnPath, 'ohne Leerzeichen');
  Assert.AreEqual(15, mLoaded.VcsTimeoutSeconds, 'außerhalb 1 bis 300: Vorgabe');
end;
/// <summary>#1286 vcs.projects in settings.json, #1288 vcs.branch.confirm in der Registry.</summary>
procedure VcsProjectsAndBranchConfirm;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  // #1286: vcs.projects als JSON-Liste wie issues.projects.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('[]', mSettings.VcsProjects);
  mRouted := TAtlasRoutedSettingsStore.Create(TMemoryStore.Create, '');
  mStore := mRouted;
  mSettings.VcsProjects := '[{"match": "C:\\Kasse", "provider": "svn", "mainBranch": "trunk"}]';
  mSettings.Save(mStore);
  Assert.Contains(mRouted.Text, '"projects": [{"match": ');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.VcsProjects.Contains('"trunk"'), mLoaded.VcsProjects);
  // #1288: vcs.branch.confirm betrifft nur das Plugin und bleibt in der Registry; Vorgabe: Dialog zeigen.
  Assert.IsTrue(mSettings.VcsBranchConfirm);
  // #3855: Leiste über erzeugten Dateien, ebenfalls nur im Plugin; Vorgabe an.
  Assert.IsTrue(FlagSetting(mSettings, 'VcsGeneratedFiles'));
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.VcsBranchConfirm := False;
  PutSetting(mSettings, 'VcsGeneratedFiles', False);
  mSettings.Save(mStore);
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsBranchConfirm', 1));
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsGeneratedFiles', 1));
  Assert.IsFalse(mRouted.Text.Contains('confirm'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.VcsBranchConfirm);
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsGeneratedFiles'));
end;

/// <summary>#2586: vcs.branches.show und die einmal gewählte Lage des Fensters bleiben in der Registry.</summary>
procedure VcsBranchesWindow;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'VcsBranchesShow'), 'Vorgabe an');
  Assert.IsFalse(FlagSetting(mSettings, 'BranchesWindowPlaced'), 'noch nie gelegt');
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  PutSetting(mSettings, 'VcsBranchesShow', False);
  PutSetting(mSettings, 'BranchesWindowPlaced', True);
  mSettings.Save(mStore);
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsBranchesShow', 1));
  Assert.IsFalse(mRouted.Text.Contains('branches'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsBranchesShow'));
  Assert.IsTrue(FlagSetting(mLoaded, 'BranchesWindowPlaced'));
end;

/// <summary>#2587, #2589: vcs.commitMessage.fillDialog und vcs.commitSplit, ab Werk aus, nur in der Registry.</summary>
procedure VcsCommitSwitches;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(FlagSetting(mSettings, 'VcsCommitMessageFillDialog'), 'Vorgabe aus');
  Assert.IsFalse(FlagSetting(mSettings, 'VcsCommitSplit'), 'Vorgabe aus');
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  PutSetting(mSettings, 'VcsCommitMessageFillDialog', True);
  PutSetting(mSettings, 'VcsCommitSplit', True);
  mSettings.Save(mStore);
  Assert.AreEqual(1, mRegistry.ReadInteger('VcsCommitMessageFillDialog', 0));
  Assert.AreEqual(1, mRegistry.ReadInteger('VcsCommitSplit', 0));
  Assert.IsFalse(mRouted.Text.Contains('commit'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'VcsCommitMessageFillDialog'));
  Assert.IsTrue(FlagSetting(mLoaded, 'VcsCommitSplit'));
end;

/// <summary>#2585: vcs.checkChanges.beforeCommit und .changedLinesOnly, ab Werk aus, nur in der Registry.</summary>
procedure VcsCheckChangesSwitches;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(FlagSetting(mSettings, 'VcsCheckChangesBeforeCommit'), 'Vorgabe aus');
  Assert.IsFalse(FlagSetting(mSettings, 'VcsCheckChangesChangedLinesOnly'), 'Vorgabe aus');
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  PutSetting(mSettings, 'VcsCheckChangesBeforeCommit', True);
  PutSetting(mSettings, 'VcsCheckChangesChangedLinesOnly', True);
  mSettings.Save(mStore);
  Assert.AreEqual(1, mRegistry.ReadInteger('VcsCheckChangesBeforeCommit', 0));
  Assert.AreEqual(1, mRegistry.ReadInteger('VcsCheckChangesChangedLinesOnly', 0));
  Assert.IsFalse(mRouted.Text.Contains('checkChanges'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'VcsCheckChangesBeforeCommit'));
  Assert.IsTrue(FlagSetting(mLoaded, 'VcsCheckChangesChangedLinesOnly'));
end;

/// <summary>#2055: vcs.structuredDiff und vcs.structuredDiff.hideMoved, ab Werk an, nur in der Registry.</summary>
procedure VcsCompareSwitches;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'VcsStructuredDiff'), 'Vorgabe an');
  Assert.IsTrue(FlagSetting(mSettings, 'VcsStructuredDiffHideMoved'), 'Vorgabe an');
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  PutSetting(mSettings, 'VcsStructuredDiff', False);
  PutSetting(mSettings, 'VcsStructuredDiffHideMoved', False);
  mSettings.Save(mStore);
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsStructuredDiff', 1));
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsStructuredDiffHideMoved', 1));
  Assert.IsFalse(mRouted.Text.Contains('structured'), 'nicht in settings.json');
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsStructuredDiff'));
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsStructuredDiffHideMoved'));
end;

/// <summary>#1290: vcs.branch.svn.* in der Registry, Vorgaben und Normalisierung.</summary>
procedure VcsBranchSvnOptions(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  // #1290: vcs.branch.svn.* ebenfalls persönlich (Registry), mit Vorgaben und Normalisierung.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('{projektwurzel}/branches/{name}', TextSetting(mSettings, 'VcsBranchSvnLocation'));
  Assert.AreEqual('head', TextSetting(mSettings, 'VcsBranchSvnSource'));
  Assert.AreEqual('switch', TextSetting(mSettings, 'VcsBranchSvnAfter'));
  Assert.AreEqual('..\{projekt}-{kennung}', TextSetting(mSettings, 'VcsBranchSvnCheckoutFolder'));
  Assert.AreEqual('{kennung} Branch für {titel}', TextSetting(mSettings, 'VcsBranchSvnMessage'));
  PutSetting(mSettings, 'VcsBranchSvnLocation', '^/branches/{kennung}');
  PutSetting(mSettings, 'VcsBranchSvnSource', 'workingCopy');
  PutSetting(mSettings, 'VcsBranchSvnAfter', 'checkout');
  PutSetting(mSettings, 'VcsBranchSvnCheckoutFolder', 'D:\Branches\{name}');
  PutSetting(mSettings, 'VcsBranchSvnMessage', 'Neu: {kennung}');
  mSettings.Save(AStore);
  Assert.AreEqual('checkout', ARegistry.ReadString('VcsBranchSvnAfter', ''));
  Assert.IsFalse(ARouted.Text.Contains('svn": {"location'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.AreEqual('^/branches/{kennung}', TextSetting(mLoaded, 'VcsBranchSvnLocation'));
  Assert.AreEqual('workingCopy', TextSetting(mLoaded, 'VcsBranchSvnSource'));
  Assert.AreEqual('checkout', TextSetting(mLoaded, 'VcsBranchSvnAfter'));
  Assert.AreEqual('D:\Branches\{name}', TextSetting(mLoaded, 'VcsBranchSvnCheckoutFolder'));
  Assert.AreEqual('Neu: {kennung}', TextSetting(mLoaded, 'VcsBranchSvnMessage'));
  ARegistry.WriteString('VcsBranchSvnLocation', 'branches/{name}');
  ARegistry.WriteString('VcsBranchSvnSource', 'gestern');
  ARegistry.WriteString('VcsBranchSvnAfter', '');
  ARegistry.WriteString('VcsBranchSvnCheckoutFolder', '  ');
  ARegistry.WriteString('VcsBranchSvnMessage', '');
  mLoaded.Load(AStore);
  Assert.AreEqual('{projektwurzel}/branches/{name}', TextSetting(mLoaded, 'VcsBranchSvnLocation'),
    'ohne {projektwurzel} oder ^/');
  Assert.AreEqual('head', TextSetting(mLoaded, 'VcsBranchSvnSource'));
  Assert.AreEqual('switch', TextSetting(mLoaded, 'VcsBranchSvnAfter'));
  Assert.AreEqual('..\{projekt}-{kennung}', TextSetting(mLoaded, 'VcsBranchSvnCheckoutFolder'));
  Assert.AreEqual('{kennung} Branch für {titel}', TextSetting(mLoaded, 'VcsBranchSvnMessage'));
end;
/// <summary>#1291: vcs.externals.* in der Registry, Vorgaben und Normalisierung.</summary>
procedure VcsExternalsBranchOptions(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  // #1291: vcs.externals.* persönlich (Registry), mit Vorgaben und Normalisierung.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('pin', TextSetting(mSettings, 'VcsExternalsOnBranch'));
  Assert.AreEqual('modified', TextSetting(mSettings, 'VcsExternalsSuggestBranch'));
  Assert.AreEqual('[]', TextSetting(mSettings, 'VcsExternalsRules'));
  PutSetting(mSettings, 'VcsExternalsOnBranch', 'ask');
  PutSetting(mSettings, 'VcsExternalsSuggestBranch', 'always');
  PutSetting(mSettings, 'VcsExternalsRules', '[{"source": "^/Packages/Basis", "onBranch": "keep"}]');
  mSettings.Save(AStore);
  Assert.AreEqual('ask', ARegistry.ReadString('VcsExternalsOnBranch', ''));
  Assert.IsFalse(ARouted.Text.Contains('externals'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.AreEqual('ask', TextSetting(mLoaded, 'VcsExternalsOnBranch'));
  Assert.AreEqual('always', TextSetting(mLoaded, 'VcsExternalsSuggestBranch'));
  Assert.AreEqual('[{"source": "^/Packages/Basis", "onBranch": "keep"}]', TextSetting(mLoaded, 'VcsExternalsRules'));
  ARegistry.WriteString('VcsExternalsOnBranch', 'branch');
  ARegistry.WriteString('VcsExternalsSuggestBranch', 'KEEP');
  ARegistry.WriteString('VcsExternalsRules', ' ');
  mLoaded.Load(AStore);
  Assert.AreEqual('pin', TextSetting(mLoaded, 'VcsExternalsOnBranch'), 'branch ist keine Vorgabe für alle');
  Assert.AreEqual('modified', TextSetting(mLoaded, 'VcsExternalsSuggestBranch'));
  Assert.AreEqual('[]', TextSetting(mLoaded, 'VcsExternalsRules'));
end;
/// <summary>#1292: vcs.externals.show und .update in der Registry.</summary>
procedure VcsExternalsShowOptions(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  // #1292: vcs.externals.show und .update ebenfalls persönlich.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.VcsExternalsShow);
  Assert.AreEqual('with', mSettings.VcsExternalsUpdate);
  mSettings.VcsExternalsShow := False;
  mSettings.VcsExternalsUpdate := 'ask';
  mSettings.Save(AStore);
  Assert.AreEqual(0, ARegistry.ReadInteger('VcsExternalsShow', 1));
  Assert.AreEqual('ask', ARegistry.ReadString('VcsExternalsUpdate', ''));
  Assert.IsFalse(ARouted.Text.Contains('externals'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.IsFalse(mLoaded.VcsExternalsShow);
  Assert.AreEqual('ask', mLoaded.VcsExternalsUpdate);
  ARegistry.WriteString('VcsExternalsUpdate', 'immer');
  mLoaded.Load(AStore);
  Assert.AreEqual('with', mLoaded.VcsExternalsUpdate);
end;
/// <summary>#3637: vcs.mergeRisks in der Registry, Vorgabe an.</summary>
procedure VcsMergeRisksOption(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'VcsMergeRisks'));
  PutSetting(mSettings, 'VcsMergeRisks', False);
  mSettings.Save(AStore);
  Assert.AreEqual(0, ARegistry.ReadInteger('VcsMergeRisks', 1));
  Assert.IsFalse(ARouted.Text.Contains('mergeRisks'), 'nicht in settings.json');
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(AStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsMergeRisks'));
end;
/// <summary>#4005: vcs.localHistory samt Tagen, Platz und Masken in der Registry; außerhalb der Grenzen gilt die
/// Vorgabe.</summary>
procedure VcsLocalHistoryOptions(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'VcsLocalHistory'));
  Assert.AreEqual(7, NumberSetting(mSettings, 'VcsLocalHistoryDays'));
  Assert.AreEqual(500, NumberSetting(mSettings, 'VcsLocalHistoryMaxMB'));
  Assert.AreEqual('', TextSetting(mSettings, 'VcsLocalHistoryExclude'));
  PutSetting(mSettings, 'VcsLocalHistory', False);
  PutSetting(mSettings, 'VcsLocalHistoryDays', 14);
  PutSetting(mSettings, 'VcsLocalHistoryMaxMB', 2000);
  PutSetting(mSettings, 'VcsLocalHistoryExclude', ' *.rc;Generated\* ');
  mSettings.Save(AStore);
  Assert.AreEqual(0, ARegistry.ReadInteger('VcsLocalHistory', 1));
  Assert.IsFalse(ARouted.Text.Contains('localHistory'), 'nicht in settings.json');
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(AStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsLocalHistory'));
  Assert.AreEqual(14, NumberSetting(mLoaded, 'VcsLocalHistoryDays'));
  Assert.AreEqual(2000, NumberSetting(mLoaded, 'VcsLocalHistoryMaxMB'));
  Assert.AreEqual('*.rc;Generated\*', TextSetting(mLoaded, 'VcsLocalHistoryExclude'));
  ARegistry.WriteInteger('VcsLocalHistoryDays', 0);
  ARegistry.WriteInteger('VcsLocalHistoryMaxMB', 5);
  mLoaded.Load(AStore);
  Assert.AreEqual(7, NumberSetting(mLoaded, 'VcsLocalHistoryDays'), 'unter 1 Tag = Vorgabe');
  Assert.AreEqual(500, NumberSetting(mLoaded, 'VcsLocalHistoryMaxMB'), 'unter 10 MB = Vorgabe');
  ARegistry.WriteInteger('VcsLocalHistoryDays', 366);
  ARegistry.WriteInteger('VcsLocalHistoryMaxMB', 100001);
  mLoaded.Load(AStore);
  Assert.AreEqual(7, NumberSetting(mLoaded, 'VcsLocalHistoryDays'), 'über 365 Tage = Vorgabe');
  Assert.AreEqual(500, NumberSetting(mLoaded, 'VcsLocalHistoryMaxMB'), 'über 100000 MB = Vorgabe');
end;
/// <summary>#3954: vcs.structureView in der Registry.</summary>
procedure VcsStructureViewOption(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'VcsStructureView'));
  PutSetting(mSettings, 'VcsStructureView', False);
  mSettings.Save(AStore);
  Assert.AreEqual(0, ARegistry.ReadInteger('VcsStructureView', 1));
  Assert.IsFalse(ARouted.Text.Contains('structureView'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsStructureView'));
end;

/// <summary>#513: vcs.sessionPerBranch in der Registry, Vorgabe ask, Unbekanntes wird zur Vorgabe.</summary>
procedure VcsSessionPerBranchOption(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('ask', mSettings.VcsSessionPerBranch);
  mSettings.VcsSessionPerBranch := 'auto';
  mSettings.Save(AStore);
  Assert.AreEqual('auto', ARegistry.ReadString('VcsSessionPerBranch', ''));
  Assert.IsFalse(ARouted.Text.Contains('sessionPerBranch'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.AreEqual('auto', mLoaded.VcsSessionPerBranch);
  ARegistry.WriteString('VcsSessionPerBranch', ' OFF ');
  mLoaded.Load(AStore);
  Assert.AreEqual('off', mLoaded.VcsSessionPerBranch);
  ARegistry.WriteString('VcsSessionPerBranch', 'immer');
  mLoaded.Load(AStore);
  Assert.AreEqual('ask', mLoaded.VcsSessionPerBranch, 'unbekannt = Vorgabe');
end;

/// <summary>vcs.conflicts.* (#1892): Vorgaben, Speichern in der Registry und ein unbekannter Wert.</summary>
procedure VcsConflictOptions(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'VcsConflictsEnabled'));
  Assert.IsTrue(FlagSetting(mSettings, 'VcsConflictsBlockBuild'));
  Assert.AreEqual('ask', TextSetting(mSettings, 'VcsConflictsMarkResolved'));
  PutSetting(mSettings, 'VcsConflictsEnabled', False);
  PutSetting(mSettings, 'VcsConflictsBlockBuild', False);
  PutSetting(mSettings, 'VcsConflictsMarkResolved', 'always');
  mSettings.Save(AStore);
  Assert.IsFalse(ARouted.Text.Contains('conflicts'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsConflictsEnabled'));
  Assert.IsFalse(FlagSetting(mLoaded, 'VcsConflictsBlockBuild'));
  Assert.AreEqual('always', TextSetting(mLoaded, 'VcsConflictsMarkResolved'));
  ARegistry.WriteString('VcsConflictsMarkResolved', 'vielleicht');
  mLoaded.Load(AStore);
  Assert.AreEqual('ask', TextSetting(mLoaded, 'VcsConflictsMarkResolved'));
end;
procedure TAtlasIssueSettingsTests.VcsSettingsGoToGlobalFile;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
begin
  VcsToolSettingsGoToGlobalFile;
  VcsProjectsAndBranchConfirm;
  VcsBranchesWindow;
  VcsCommitSwitches;
  VcsCheckChangesSwitches;
  VcsCompareSwitches;
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  VcsBranchSvnOptions(mRegistry, mStore, mRouted);
  VcsExternalsBranchOptions(mRegistry, mStore, mRouted);
  VcsExternalsShowOptions(mRegistry, mStore, mRouted);
  VcsMergeRisksOption(mRegistry, mStore, mRouted);
  VcsLocalHistoryOptions(mRegistry, mStore, mRouted);
  VcsStructureViewOption(mRegistry, mStore, mRouted);
  VcsSessionPerBranchOption(mRegistry, mStore, mRouted);
  VcsConflictOptions(mRegistry, mStore, mRouted);
end;
/// <summary>Meine Issues (#765): Vorgaben für Meldungen, Anhängen und die Namen des Beginnens.</summary>
procedure AssertIssuesNotifyDefaults(const ASettings: TAtlasPluginSettings);
begin
  Assert.IsFalse(FlagSetting(ASettings, 'IssuesNotify'), 'Meldungen (#1271) aus');
  Assert.AreEqual(10, NumberSetting(ASettings, 'IssuesNotifyIntervalMinutes'));
  Assert.AreEqual(30, NumberSetting(ASettings, 'IssuesNotifyHistoryDays'), 'Verlauf der Meldungen (#3743)');
  Assert.AreEqual('assigned,created,mentioned', TextSetting(ASettings, 'IssuesNotifyScope'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesAttach'), 'Anhängen (#1276) an');
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesAttachLogFiles'));
  Assert.AreEqual(1920, NumberSetting(ASettings, 'IssuesAttachMaxImageWidth'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesAttachRaiseProgram'), 'Programm nach vorn holen an');
  // Die Einstellungen kennen den Bereich nicht: dieselben Werte wie dort.
  Assert.AreEqual(TAtlasTrackerNaming.cCommitPattern, TextSetting(ASettings, 'IssuesCommitPattern'));
  Assert.AreEqual(TAtlasIssuesOptionNames.cIssuesStartBranch, TAtlasMyIssues.StartName(TAtlasIssueStart.Branch));
  Assert.AreEqual(TAtlasIssuesOptionNames.cIssuesStartRemember,
    TAtlasMyIssues.StartName(TAtlasIssueStart.Remember));
end;
/// <summary>Checkliste samt Tests (#2644) und Prüfung beim Beenden (#2053): Vorgaben.</summary>
procedure AssertIssueChecklistDefaults(const ASettings: TAtlasPluginSettings);
begin
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesPreviewChecklists'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesChecklistTests'), 'Tests zur Checkliste an');
  Assert.IsFalse(FlagSetting(ASettings, 'IssuesChecklistTestsAutoCheck'), 'Belegte Punkte nur auf Klick');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesFinishCheck'), 'Prüfung beim Beenden an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesFinishCheckTests'), 'Abschnitt Tests an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesFinishCheckFindings'), 'Abschnitt Befunde an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesChecklistStatus'));
end;

/// <summary>Abfragen (#2438, #2439, #2440), Tags (#3803) und Sammelbefehl (#3804): alle Schalter stehen auf
/// AExpected.</summary>
procedure AssertIssueQueryOptions(const ASettings: TAtlasPluginSettings; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, FlagSetting(ASettings, 'IssuesSavedQueries'), 'issues.savedQueries');
  Assert.AreEqual(AExpected, FlagSetting(ASettings, 'IssuesCountsQueries'), 'issues.counts.queries');
  Assert.AreEqual(AExpected, FlagSetting(ASettings, 'IssuesCountsEditor'), 'issues.counts.editor');
  Assert.AreEqual(AExpected, FlagSetting(ASettings, 'IssuesQueryAssist'), 'issues.queryAssist');
  Assert.AreEqual(AExpected, ASettings.IssuesTags, 'issues.tags');
  Assert.AreEqual(AExpected, FlagSetting(ASettings, 'IssuesBulkCommands'), 'issues.bulkCommands');
end;

/// <summary>Vorgaben von Board, Ablauf-Karte, Sprint und Versionen.</summary>
procedure AssertIssuesBoardDefaults(const ASettings: TAtlasPluginSettings);
begin
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesBoard'), 'Board (#1272) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesBoardConfirmMove'), 'Rückfrage beim Ziehen an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesBoardOnlyMine'), 'Board öffnet mit „Nur meine“');
  Assert.IsTrue(ASettings.IssuesIdeColors, 'Farben des IDE-Themas');
  Assert.IsFalse(FlagSetting(ASettings, 'IssuesFlowMap'), 'Ablauf-Karte (#2125) aus');
  Assert.AreEqual(90, NumberSetting(ASettings, 'IssuesFlowMapDays'));
  Assert.AreEqual(5, NumberSetting(ASettings, 'IssuesFlowMapStuckDays'));
  Assert.IsTrue(FlagSetting(ASettings, 'WelcomePageSprint'), 'Sprint-Kachel (#1277) an');
  Assert.IsTrue(FlagSetting(ASettings, 'WelcomePageVersions'), 'Versionen-Kachel (#2453) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesSprintBurndown'), 'Burndown an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesSprintReport'), 'Burndown aus dem Bericht des Trackers (#2441) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesSprintCompare'), 'Vergleich mit dem Vorsprint an');
end;

/// <summary>Meine Issues (#765): Vorgaben.</summary>
procedure AssertIssuesDefaults(const ASettings: TAtlasPluginSettings);
begin
  AssertIssueQueryOptions(ASettings, True);
  Assert.IsFalse(ASettings.WelcomePageIssues, 'standardmäßig aus: kein Netzzugriff');
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesTracker'), 'aus der .atlas');
  Assert.AreEqual('[]', TextSetting(ASettings, 'IssuesQueries'), 'je Anbieter „Mir zugewiesen“ (#1262)');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesQueryPicker'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesProjectPicker'), 'Klappliste „Tracker-Projekt“ (#1927) an');
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesWelcomeProject'), 'automatisch');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesAllProjects'), '„Alle Tracker-Projekte“ (#1928) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesAllTogether'), '„Alle zusammen“ (#2645) an');
  Assert.AreEqual(5, NumberSetting(ASettings, 'IssuesAllProjectsPerGroup'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesSuggestPaths'), '„Vorschlagen …“ (#1929) an');
  Assert.IsTrue(ASettings.IssuesCreate, '„Issue anlegen …“ an (#1268)');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesCreateIncludeCode'), 'Codeausschnitt vorgeschlagen (#1268)');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesCreateTemplates'), 'GitHub-Issue-Vorlagen an (#2137)');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesCreateFromCrash'),
    '„Issue anlegen …“ aus Exceptions und Absturzberichten an (#2643)');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesCreateBugCheck'), 'Fehlerberichte vor dem Anlegen prüfen an (#2646)');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesCreateDuplicates'), 'ähnliche Issues beim Anlegen an (#3805)');
  Assert.AreEqual('version={version}; ide={ide}; log={log}', TextSetting(ASettings, 'IssuesGitHubTemplateFields'),
    'passt zu den Vorlagen von Atlas (#2137)');
  Assert.AreEqual(0, ASettings.CreateIssueKey, 'frei belegbar, ohne Vorgabe');
  Assert.AreEqual('branch', TextSetting(ASettings, 'IssuesStart'));
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesBranchPattern'), 'je Versionsverwaltung');
  Assert.AreEqual('', ASettings.IssuesBranchBase);
  Assert.AreEqual('{kennung} ', TextSetting(ASettings, 'IssuesCommitPattern'));
  Assert.IsTrue(FlagSetting(ASettings, 'TrackerLogin'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesRights'), 'Rechte im Tracker (#2437) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesPreview'), 'Vorschau (#1264) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesPreviewIssueLinks'), 'Links auf Issues (#2645) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesPreviewComments'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesCodeLinks'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesBlameLinks'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesBlamePullRequests'));
  Assert.AreEqual(200, NumberSetting(ASettings, 'IssuesBlameMaxRevisions'));
  Assert.IsFalse(FlagSetting(ASettings, 'IssuesMentions'), 'Issues zur Unit (#2139) aus');
  Assert.IsFalse(FlagSetting(ASettings, 'IssuesMentionsComments'));
  Assert.AreEqual('symbol', TextSetting(ASettings, 'IssuesMentionsMinimumKind'));
  AssertIssueChecklistDefaults(ASettings);
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesShareWithAssistants'), 'begonnenes Issue für KI-Assistenten (#2051) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesDebugKnownErrors'), 'bekannte Fehler beim Exception-Halt (#2460) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesStatusState'), 'Zustand im Statusfeld (#2124) an');
  Assert.AreEqual('ask', TextSetting(ASettings, 'IssuesSprintOnStart'), 'Sprint beim Beginnen (#2128): fragen');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesPreviewLinks'), 'Verknüpfungen als Baum (#1279) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesWarnBlocked'), 'Warnung beim Beginnen (#1279) an');
  AssertIssuesBoardDefaults(ASettings);
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesPaletteSearch'), 'Palettensuche (#1270) an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesPreviewDevelopment'), 'Reiter „Entwicklung“ (#1269)');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesAiSummary'), 'Zusammenfassen (#2462) an');
  Assert.AreEqual(10, NumberSetting(ASettings, 'IssuesAiSummaryMinComments'), 'Knopf ab 10 Kommentaren');
  AssertIssuesNotifyDefaults(ASettings);
end;
/// <summary>Issue zusammenfassen (#2462): Knopf ab 0–1000 Kommentaren.</summary>
procedure NormalizeIssuesAiSummary(var ASettings: TAtlasPluginSettings);
begin
  PutSetting(ASettings, 'IssuesAiSummaryMinComments', -3);
  ASettings.Normalize;
  Assert.AreEqual(0, NumberSetting(ASettings, 'IssuesAiSummaryMinComments'), '0 = immer');
  PutSetting(ASettings, 'IssuesAiSummaryMinComments', 5000);
  ASettings.Normalize;
  Assert.AreEqual(1000, NumberSetting(ASettings, 'IssuesAiSummaryMinComments'), 'höchstens 1000');
end;
/// <summary>Verlauf der Meldungen (#3743): 0 = nur für diese Sitzung, sonst bis zu einem Jahr.</summary>
procedure NormalizeIssuesNotifyHistory(var ASettings: TAtlasPluginSettings);
begin
  PutSetting(ASettings, 'IssuesNotifyHistoryDays', -1);
  ASettings.Normalize;
  Assert.AreEqual(0, NumberSetting(ASettings, 'IssuesNotifyHistoryDays'), 'unter 0: aus');
  PutSetting(ASettings, 'IssuesNotifyHistoryDays', 100000);
  ASettings.Normalize;
  Assert.AreEqual(365, NumberSetting(ASettings, 'IssuesNotifyHistoryDays'), 'höchstens ein Jahr');
end;

/// <summary>Meine Issues (#765, #1271): Normalisieren.</summary>
procedure NormalizeIssuesOptions(var ASettings: TAtlasPluginSettings);
begin
  // Normalisieren.
  PutSetting(ASettings, 'IssuesTracker', ' YouTrack ');
  PutSetting(ASettings, 'IssuesQueries', '  ');
  PutSetting(ASettings, 'IssuesStart', 'REMEMBER');
  PutSetting(ASettings, 'IssuesBranchPattern', ' bugfix/{kennung} ');
  ASettings.IssuesBranchBase := ' develop ';
  PutSetting(ASettings, 'IssuesCommitPattern', '[{kennung}] ');
  ASettings.Normalize;
  Assert.AreEqual('youtrack', TextSetting(ASettings, 'IssuesTracker'));
  Assert.AreEqual('[]', TextSetting(ASettings, 'IssuesQueries'), 'leer = keine');
  Assert.AreEqual('remember', TextSetting(ASettings, 'IssuesStart'));
  Assert.AreEqual('bugfix/{kennung}', TextSetting(ASettings, 'IssuesBranchPattern'));
  Assert.AreEqual('develop', ASettings.IssuesBranchBase);
  Assert.AreEqual('[{kennung}] ', TextSetting(ASettings, 'IssuesCommitPattern'), 'Leerzeichen am Ende bleibt');
  PutSetting(ASettings, 'IssuesTracker', 'jira');
  PutSetting(ASettings, 'IssuesStart', 'egal');
  PutSetting(ASettings, 'IssuesCommitPattern', '');
  PutSetting(ASettings, 'IssuesBlameMaxRevisions', 0);
  ASettings.Normalize;
  Assert.AreEqual(1, NumberSetting(ASettings, 'IssuesBlameMaxRevisions'), 'unter 1: 1');
  PutSetting(ASettings, 'IssuesBlameMaxRevisions', 100000);
  ASettings.Normalize;
  Assert.AreEqual(5000, NumberSetting(ASettings, 'IssuesBlameMaxRevisions'), 'über 5000: 5000');
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesTracker'));
  Assert.AreEqual('branch', TextSetting(ASettings, 'IssuesStart'));
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesCommitPattern'), 'leer = aus');
  // #1271: Abstand begrenzt, unbekannter Umfang fällt auf den Standard.
  PutSetting(ASettings, 'IssuesNotifyIntervalMinutes', 1);
  PutSetting(ASettings, 'IssuesNotifyScope', ' WATCHED ');
  ASettings.Normalize;
  Assert.AreEqual(2, NumberSetting(ASettings, 'IssuesNotifyIntervalMinutes'), 'mindestens 2 Minuten');
  Assert.AreEqual('assigned,created,starred,mentioned', TextSetting(ASettings, 'IssuesNotifyScope'), 'Wert bis 2.5');
  PutSetting(ASettings, 'IssuesNotifyIntervalMinutes', 100000);
  PutSetting(ASettings, 'IssuesNotifyScope', 'alles');
  ASettings.Normalize;
  Assert.AreEqual(1440, NumberSetting(ASettings, 'IssuesNotifyIntervalMinutes'), 'höchstens ein Tag');
  Assert.AreEqual('assigned,created,mentioned', TextSetting(ASettings, 'IssuesNotifyScope'));
  // #2125: Zeitraum 7–365 Tage, „liegt lange“ 1–90 Tage.
  PutSetting(ASettings, 'IssuesFlowMapDays', 1);
  PutSetting(ASettings, 'IssuesFlowMapStuckDays', 0);
  ASettings.Normalize;
  Assert.AreEqual(7, NumberSetting(ASettings, 'IssuesFlowMapDays'), 'mindestens eine Woche');
  Assert.AreEqual(1, NumberSetting(ASettings, 'IssuesFlowMapStuckDays'), 'mindestens ein Tag');
  PutSetting(ASettings, 'IssuesFlowMapDays', 1000);
  PutSetting(ASettings, 'IssuesFlowMapStuckDays', 1000);
  ASettings.Normalize;
  Assert.AreEqual(365, NumberSetting(ASettings, 'IssuesFlowMapDays'), 'höchstens ein Jahr');
  Assert.AreEqual(90, NumberSetting(ASettings, 'IssuesFlowMapStuckDays'));
  // #1927, #1928: Wahl getrimmt, Zeilen je Gruppe 1–20.
  PutSetting(ASettings, 'IssuesWelcomeProject', ' KASSE@Firma ');
  PutSetting(ASettings, 'IssuesAllProjectsPerGroup', 0);
  ASettings.Normalize;
  Assert.AreEqual('KASSE@Firma', TextSetting(ASettings, 'IssuesWelcomeProject'));
  Assert.AreEqual(1, NumberSetting(ASettings, 'IssuesAllProjectsPerGroup'), 'mindestens 1');
  PutSetting(ASettings, 'IssuesAllProjectsPerGroup', 99);
  ASettings.Normalize;
  Assert.AreEqual(20, NumberSetting(ASettings, 'IssuesAllProjectsPerGroup'), 'höchstens 20');
end;

/// <summary>Zeilenherkunft: alle Werte von der Vorgabe abweichend setzen.</summary>
procedure SetBlameOptions(var ASettings: TAtlasPluginSettings);
begin
  PutSetting(ASettings, 'IssuesBlameLinks', False);
  PutSetting(ASettings, 'IssuesBlamePullRequests', False);
  PutSetting(ASettings, 'IssuesBlameMaxRevisions', 75);
end;

/// <summary>Zeilenherkunft: gespeicherte Werte gelesen.</summary>
procedure AssertBlameLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesBlameLinks'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesBlamePullRequests'));
  Assert.AreEqual(75, NumberSetting(ALoaded, 'IssuesBlameMaxRevisions'));
end;

/// <summary>Fenster Atlas-Issue: alle Werte von der Vorgabe abweichend setzen.</summary>
procedure SetIssueWindowOptions(var ASettings: TAtlasPluginSettings);
begin
  PutSetting(ASettings, 'IssuesRights', False);
  PutSetting(ASettings, 'IssuesPreview', False);
  PutSetting(ASettings, 'IssuesPreviewIssueLinks', False);
  PutSetting(ASettings, 'IssuesPreviewComments', False);
  PutSetting(ASettings, 'IssuesCodeLinks', False);
  PutSetting(ASettings, 'IssuesPreviewChecklists', False);
  PutSetting(ASettings, 'IssuesChecklistTests', False);
  PutSetting(ASettings, 'IssuesChecklistTestsAutoCheck', True);
  PutSetting(ASettings, 'IssuesFinishCheck', False);
  PutSetting(ASettings, 'IssuesFinishCheckTests', False);
  PutSetting(ASettings, 'IssuesFinishCheckFindings', False);
  PutSetting(ASettings, 'IssuesChecklistStatus', False);
  PutSetting(ASettings, 'IssuesShareWithAssistants', False);
end;

/// <summary>Offene Issues zur Unit (#2139): von der Vorgabe abweichend setzen.</summary>
procedure SetIssueMentionOptions(var ASettings: TAtlasPluginSettings);
begin
  PutSetting(ASettings, 'IssuesMentions', True);
  PutSetting(ASettings, 'IssuesMentionsComments', True);
  PutSetting(ASettings, 'IssuesMentionsMinimumKind', 'LINE');
end;

/// <summary>Abfragen (#2438, #2439, #2440), Tags (#3803) und Sammelbefehl (#3804): alle Schalter auf
/// AValue.</summary>
procedure SetIssueQueryOptions(var ASettings: TAtlasPluginSettings; AValue: Boolean);
begin
  PutSetting(ASettings, 'IssuesSavedQueries', AValue);
  PutSetting(ASettings, 'IssuesCountsQueries', AValue);
  PutSetting(ASettings, 'IssuesCountsEditor', AValue);
  PutSetting(ASettings, 'IssuesQueryAssist', AValue);
  ASettings.IssuesTags := AValue;
  PutSetting(ASettings, 'IssuesBulkCommands', AValue);
end;

/// <summary>Meine Issues: alle Werte von der Vorgabe abweichend setzen.</summary>
procedure SetIssuesOptions(var ASettings: TAtlasPluginSettings);
begin
  // Speichern und Laden.
  ASettings.WelcomePageIssues := True;
  PutSetting(ASettings, 'IssuesTracker', 'github');
  PutSetting(ASettings, 'IssuesQueries', '[{"name": "Bugs", "query": "label:bug"}]');
  PutSetting(ASettings, 'IssuesQueryPicker', False);
  PutSetting(ASettings, 'IssuesProjectPicker', False);
  PutSetting(ASettings, 'IssuesWelcomeProject', '*');
  PutSetting(ASettings, 'IssuesAllProjects', False);
  PutSetting(ASettings, 'IssuesAllTogether', False);
  PutSetting(ASettings, 'IssuesAllProjectsPerGroup', 8);
  PutSetting(ASettings, 'IssuesSuggestPaths', False);
  ASettings.IssuesCreate := False;
  PutSetting(ASettings, 'IssuesCreateIncludeCode', False);
  PutSetting(ASettings, 'IssuesCreateTemplates', False);
  PutSetting(ASettings, 'IssuesCreateFromCrash', False);
  PutSetting(ASettings, 'IssuesCreateBugCheck', False);
  PutSetting(ASettings, 'IssuesCreateDuplicates', False);
  PutSetting(ASettings, 'IssuesGitHubTemplateFields', 'steps={code}');
  ASettings.CreateIssueKey := $4049;
  PutSetting(ASettings, 'IssuesStart', 'remember');
  PutSetting(ASettings, 'IssuesBranchPattern', 'issue/{nummer}');
  ASettings.IssuesBranchBase := 'trunk';
  PutSetting(ASettings, 'IssuesCommitPattern', '{kennung}: ');
  PutSetting(ASettings, 'TrackerLogin', False);
  SetIssueWindowOptions(ASettings);
  SetBlameOptions(ASettings);
  SetIssueMentionOptions(ASettings);
  SetIssueQueryOptions(ASettings, False);
  PutSetting(ASettings, 'IssuesDebugKnownErrors', False);
  PutSetting(ASettings, 'IssuesStatusState', False);
  PutSetting(ASettings, 'IssuesSprintOnStart', 'ALWAYS');
  PutSetting(ASettings, 'IssuesPreviewLinks', False);
  PutSetting(ASettings, 'IssuesWarnBlocked', False);
  PutSetting(ASettings, 'IssuesBoard', False);
  PutSetting(ASettings, 'IssuesBoardConfirmMove', False);
  PutSetting(ASettings, 'IssuesBoardOnlyMine', False);
  ASettings.IssuesIdeColors := False;
  PutSetting(ASettings, 'IssuesFlowMap', True);
  PutSetting(ASettings, 'IssuesFlowMapDays', 30);
  PutSetting(ASettings, 'IssuesFlowMapStuckDays', 3);
  PutSetting(ASettings, 'WelcomePageSprint', False);
  PutSetting(ASettings, 'WelcomePageVersions', False);
  PutSetting(ASettings, 'IssuesSprintBurndown', False);
  PutSetting(ASettings, 'IssuesSprintReport', False);
  PutSetting(ASettings, 'IssuesSprintCompare', False);
  PutSetting(ASettings, 'IssuesPaletteSearch', False);
  PutSetting(ASettings, 'IssuesPreviewDevelopment', False);
  PutSetting(ASettings, 'IssuesAiSummary', False);
  PutSetting(ASettings, 'IssuesAiSummaryMinComments', 3);
  PutSetting(ASettings, 'IssuesNotify', True);
  PutSetting(ASettings, 'IssuesNotifyIntervalMinutes', 5);
  PutSetting(ASettings, 'IssuesNotifyHistoryDays', 7);
  PutSetting(ASettings, 'IssuesNotifyScope', 'starred,mentioned');
  PutSetting(ASettings, 'IssuesAttach', False);
  PutSetting(ASettings, 'IssuesAttachLogFiles', '$(ProjectDir)\logs\*.log;C:\Temp\app.log');
  PutSetting(ASettings, 'IssuesAttachMaxImageWidth', 1280);
  PutSetting(ASettings, 'IssuesAttachRaiseProgram', False);
end;

/// <summary>Fenster Atlas-Issue: gespeicherte Werte gelesen.</summary>
procedure AssertIssueWindowLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesRights'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesPreview'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesPreviewIssueLinks'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesPreviewComments'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesCodeLinks'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesPreviewChecklists'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesChecklistTests'));
  Assert.IsTrue(FlagSetting(ALoaded, 'IssuesChecklistTestsAutoCheck'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesFinishCheck'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesFinishCheckTests'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesFinishCheckFindings'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesChecklistStatus'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesShareWithAssistants'));
end;

/// <summary>Offene Issues zur Unit (#2139): gespeicherte Werte gelesen.</summary>
procedure AssertIssueMentionsLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsTrue(FlagSetting(ALoaded, 'IssuesMentions'));
  Assert.IsTrue(FlagSetting(ALoaded, 'IssuesMentionsComments'));
  Assert.AreEqual('line', TextSetting(ALoaded, 'IssuesMentionsMinimumKind'), 'auf den bekannten Wert gebracht');
end;

/// <summary>Meine Issues: gespeicherte Werte gelesen.</summary>
procedure AssertIssuesLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsTrue(ALoaded.WelcomePageIssues);
  Assert.AreEqual('github', TextSetting(ALoaded, 'IssuesTracker'));
  Assert.AreEqual('[{"name": "Bugs", "query": "label:bug"}]', TextSetting(ALoaded, 'IssuesQueries'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesQueryPicker'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesProjectPicker'));
  Assert.AreEqual('*', TextSetting(ALoaded, 'IssuesWelcomeProject'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesAllProjects'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesAllTogether'));
  Assert.AreEqual(8, NumberSetting(ALoaded, 'IssuesAllProjectsPerGroup'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesSuggestPaths'));
  Assert.IsFalse(ALoaded.IssuesCreate);
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesCreateIncludeCode'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesCreateTemplates'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesCreateFromCrash'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesCreateBugCheck'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesCreateDuplicates'));
  Assert.AreEqual('steps={code}', TextSetting(ALoaded, 'IssuesGitHubTemplateFields'));
  Assert.AreEqual($4049, ALoaded.CreateIssueKey, 'Strg+I');
  Assert.AreEqual('remember', TextSetting(ALoaded, 'IssuesStart'));
  Assert.AreEqual('issue/{nummer}', TextSetting(ALoaded, 'IssuesBranchPattern'));
  Assert.AreEqual('trunk', ALoaded.IssuesBranchBase);
  Assert.AreEqual('{kennung}: ', TextSetting(ALoaded, 'IssuesCommitPattern'));
  Assert.IsFalse(FlagSetting(ALoaded, 'TrackerLogin'));
  AssertIssueWindowLoaded(ALoaded);
  AssertBlameLoaded(ALoaded);
  AssertIssueMentionsLoaded(ALoaded);
  AssertIssueQueryOptions(ALoaded, False);
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesPaletteSearch'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesDebugKnownErrors'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesStatusState'));
  Assert.AreEqual('always', TextSetting(ALoaded, 'IssuesSprintOnStart'), 'auf den bekannten Wert gebracht');
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesPreviewLinks'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesWarnBlocked'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesBoard'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesBoardConfirmMove'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesBoardOnlyMine'));
  Assert.IsFalse(ALoaded.IssuesIdeColors);
  Assert.IsTrue(FlagSetting(ALoaded, 'IssuesFlowMap'));
  Assert.AreEqual(30, NumberSetting(ALoaded, 'IssuesFlowMapDays'));
  Assert.AreEqual(3, NumberSetting(ALoaded, 'IssuesFlowMapStuckDays'));
  Assert.IsFalse(FlagSetting(ALoaded, 'WelcomePageSprint'));
  Assert.IsFalse(FlagSetting(ALoaded, 'WelcomePageVersions'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesSprintBurndown'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesSprintReport'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesSprintCompare'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesPreviewDevelopment'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesAiSummary'));
  Assert.AreEqual(3, NumberSetting(ALoaded, 'IssuesAiSummaryMinComments'));
  Assert.IsTrue(FlagSetting(ALoaded, 'IssuesNotify'));
  Assert.AreEqual(5, NumberSetting(ALoaded, 'IssuesNotifyIntervalMinutes'));
  Assert.AreEqual(7, NumberSetting(ALoaded, 'IssuesNotifyHistoryDays'));
  Assert.AreEqual('starred,mentioned', TextSetting(ALoaded, 'IssuesNotifyScope'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesAttach'));
  Assert.AreEqual('$(ProjectDir)\logs\*.log;C:\Temp\app.log', TextSetting(ALoaded, 'IssuesAttachLogFiles'));
  Assert.AreEqual(1280, NumberSetting(ALoaded, 'IssuesAttachMaxImageWidth'));
  Assert.IsFalse(FlagSetting(ALoaded, 'IssuesAttachRaiseProgram'));
end;
procedure TAtlasIssueSettingsTests.WelcomeQuickActionOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.WelcomePageQuickActions, 'standardmäßig an');
  Assert.AreEqual('build,tests,run,pull,folder,console,tasks',
    TAtlasWelcomeSettings.From(mSettings).WelcomePageQuickActionsItems);
  Assert.AreEqual('wt.exe', TAtlasWelcomeSettings.From(mSettings).WelcomePageQuickActionsConsole);
  Assert.AreEqual($4042, mSettings.WelcomePageQuickActionsBuildKey, 'Strg+B');
  Assert.AreEqual($4054, mSettings.WelcomePageQuickActionsTestKey, 'Strg+T');
  // Die Einstellungen kennen die Willkommensseite nicht: dieselben Vorgaben und Namen wie dort.
  Assert.AreEqual(TAtlasWelcomeQuickActions.cDefaultItems,
    TAtlasWelcomeSettings.From(mSettings).WelcomePageQuickActionsItems);
  Assert.AreEqual(TAtlasWelcomeQuickActions.cDefaultConsole,
    TAtlasWelcomeSettings.From(mSettings).WelcomePageQuickActionsConsole);
  Assert.AreEqual(TAtlasWelcomeQuickActions.cDefaultBuildKey, mSettings.WelcomePageQuickActionsBuildKey);
  Assert.AreEqual(TAtlasWelcomeQuickActions.cDefaultTestKey, mSettings.WelcomePageQuickActionsTestKey);
  PutSetting(mSettings, 'WelcomePageQuickActionsItems', 'folder,unbekannt;RUN tests console pull build');
  mSettings.Normalize;
  Assert.AreEqual(TAtlasWelcomeQuickActions.NormalizedItems('folder,unbekannt;RUN tests console pull build'),
    TAtlasWelcomeSettings.From(mSettings).WelcomePageQuickActionsItems);
  // Normalisieren: bekannte Namen in fester Reihenfolge, leeres Programm = wt.exe, Tasten als Word.
  PutSetting(mSettings, 'WelcomePageQuickActionsItems', ' Console; BUILD pull, unbekannt, build ');
  PutSetting(mSettings, 'WelcomePageQuickActionsConsole', '   ');
  mSettings.WelcomePageQuickActionsBuildKey := -5;
  mSettings.WelcomePageQuickActionsTestKey := $1FFFF;
  mSettings.Normalize;
  Assert.AreEqual('build,pull,console', TAtlasWelcomeSettings.From(mSettings).WelcomePageQuickActionsItems);
  Assert.AreEqual(TAtlasWelcomeQuickActions.cDefaultConsole,
    TAtlasWelcomeSettings.From(mSettings).WelcomePageQuickActionsConsole);
  Assert.AreEqual(0, mSettings.WelcomePageQuickActionsBuildKey);
  Assert.AreEqual($FFFF, mSettings.WelcomePageQuickActionsTestKey);
  // Leere Liste bleibt leer (kein Knopf).
  PutSetting(mSettings, 'WelcomePageQuickActionsItems', '');
  mSettings.Normalize;
  Assert.AreEqual('', TAtlasWelcomeSettings.From(mSettings).WelcomePageQuickActionsItems);
  // Speichern und Laden.
  mSettings.WelcomePageQuickActions := False;
  PutSetting(mSettings, 'WelcomePageQuickActionsItems', 'tests,folder');
  PutSetting(mSettings, 'WelcomePageQuickActionsConsole', 'pwsh.exe');
  mSettings.WelcomePageQuickActionsBuildKey := $C042;
  mSettings.WelcomePageQuickActionsTestKey := 0;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.WelcomePageQuickActions);
  Assert.AreEqual('tests,folder', TAtlasWelcomeSettings.From(mLoaded).WelcomePageQuickActionsItems);
  Assert.AreEqual('pwsh.exe', TAtlasWelcomeSettings.From(mLoaded).WelcomePageQuickActionsConsole);
  Assert.AreEqual($C042, mLoaded.WelcomePageQuickActionsBuildKey);
  Assert.AreEqual(0, mLoaded.WelcomePageQuickActionsTestKey);
end;
procedure TAtlasIssueSettingsTests.WelcomeIssuesOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  AssertIssuesDefaults(mSettings);
  NormalizeIssuesOptions(mSettings);
  NormalizeIssuesNotifyHistory(mSettings);
  NormalizeIssuesAiSummary(mSettings);
  SetIssuesOptions(mSettings);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  AssertIssuesLoaded(mLoaded);
  // Bildbreite außerhalb 320–7680 wird begrenzt.
  PutSetting(mSettings, 'IssuesAttachMaxImageWidth', 50);
  mSettings.Normalize;
  Assert.AreEqual(320, NumberSetting(mSettings, 'IssuesAttachMaxImageWidth'));
  PutSetting(mSettings, 'IssuesAttachMaxImageWidth', 100000);
  mSettings.Normalize;
  Assert.AreEqual(7680, NumberSetting(mSettings, 'IssuesAttachMaxImageWidth'));
end;
/// <summary>Vorgaben der Abgleich-Einstellungen für Issues.</summary>
procedure AssertIssuesSyncDefaults(const ASettings: TAtlasPluginSettings);
begin
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesSyncState'),
    'an: geschrieben wird trotzdem nur nach Senden bzw. Beginnen');
  Assert.AreEqual('State', TextSetting(ASettings, 'IssuesStateField'));
  Assert.AreEqual('Assignee', TextSetting(ASettings, 'IssuesAssigneeField'));
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesStartState'), 'Zustand beim Beginnen nicht ändern');
  Assert.IsFalse(FlagSetting(ASettings, 'IssuesAssignOnStart'));
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesStartComment'));
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesEndStates'));
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesReviewStates'));
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesReopened'), '#2127: Vorgabe an');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesReviewBuild'), '#2126: Vorgabe an');
  Assert.AreEqual('Geprüft: {build}, {tests}.', TextSetting(ASettings, 'IssuesReviewComment'));
  Assert.AreEqual('Erledigt in {branch}.\n{commits}', TextSetting(ASettings, 'IssuesEndComment'));
  Assert.AreEqual('', TextSetting(ASettings, 'IssuesEndFields'), 'ab Werk keine Felder beim Beenden');
  Assert.IsTrue(FlagSetting(ASettings, 'IssuesEndTime'), 'erfasste Zeit beim Beenden anbieten');
end;

procedure TAtlasIssueSettingsTests.IssuesSyncOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  AssertIssuesSyncDefaults(mSettings);
  // Normalisieren: Felder ohne Leerraum außen, leer = Vorgabe; Vorlagen einzeilig mit \n.
  PutSetting(mSettings, 'IssuesStateField', '  Status ');
  PutSetting(mSettings, 'IssuesAssigneeField', '');
  PutSetting(mSettings, 'IssuesStartState', ' In Arbeit ');
  PutSetting(mSettings, 'IssuesStartComment', 'Beginne {kennung}'#13#10'in {branch}');
  PutSetting(mSettings, 'IssuesEndStates', ' Zur Prüfung, Erledigt ');
  PutSetting(mSettings, 'IssuesReviewStates', ' Zur Prüfung ');
  PutSetting(mSettings, 'IssuesEndComment', StringOfChar('x', TAtlasTrackerIssuesSettings.cMaxIssuesTemplate + 10));
  PutSetting(mSettings, 'IssuesReviewComment', 'Geprüft'#13#10'{build}');
  mSettings.Normalize;
  Assert.AreEqual('Geprüft\n{build}', TextSetting(mSettings, 'IssuesReviewComment'), 'einzeilig mit \n');
  PutSetting(mSettings, 'IssuesEndFields', ' Behoben in Version, Ursache ');
  mSettings.Normalize;
  Assert.AreEqual('Behoben in Version, Ursache', TextSetting(mSettings, 'IssuesEndFields'));
  Assert.AreEqual('Status', TextSetting(mSettings, 'IssuesStateField'));
  Assert.AreEqual('Assignee', TextSetting(mSettings, 'IssuesAssigneeField'), 'leer = Vorgabe');
  Assert.AreEqual('In Arbeit', TextSetting(mSettings, 'IssuesStartState'));
  Assert.AreEqual('Beginne {kennung}\nin {branch}', TextSetting(mSettings, 'IssuesStartComment'));
  Assert.AreEqual('Zur Prüfung, Erledigt', TextSetting(mSettings, 'IssuesEndStates'));
  Assert.AreEqual('Zur Prüfung', TextSetting(mSettings, 'IssuesReviewStates'));
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cMaxIssuesTemplate, Integer(Length(TextSetting(mSettings,
    'IssuesEndComment'))));
  // Speichern und Laden.
  PutSetting(mSettings, 'IssuesSyncState', False);
  PutSetting(mSettings, 'IssuesAssignOnStart', True);
  PutSetting(mSettings, 'IssuesEndComment', 'Fertig: {pr}');
  PutSetting(mSettings, 'IssuesEndTime', False);
  PutSetting(mSettings, 'IssuesReopened', False);
  PutSetting(mSettings, 'IssuesReviewBuild', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesSyncState'));
  Assert.AreEqual('Status', TextSetting(mLoaded, 'IssuesStateField'));
  Assert.AreEqual('Assignee', TextSetting(mLoaded, 'IssuesAssigneeField'));
  Assert.AreEqual('In Arbeit', TextSetting(mLoaded, 'IssuesStartState'));
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesAssignOnStart'));
  Assert.AreEqual('Beginne {kennung}\nin {branch}', TextSetting(mLoaded, 'IssuesStartComment'));
  Assert.AreEqual('Zur Prüfung, Erledigt', TextSetting(mLoaded, 'IssuesEndStates'));
  Assert.AreEqual('Zur Prüfung', TextSetting(mLoaded, 'IssuesReviewStates'));
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesReopened'));
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesReviewBuild'));
  Assert.AreEqual('Geprüft\n{build}', TextSetting(mLoaded, 'IssuesReviewComment'));
  Assert.AreEqual('Fertig: {pr}', TextSetting(mLoaded, 'IssuesEndComment'));
  Assert.AreEqual('Behoben in Version, Ursache', TextSetting(mLoaded, 'IssuesEndFields'));
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesEndTime'));
end;

procedure TAtlasIssueSettingsTests.IssuesGitHubStateOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #2134: Zustand bei GitHub im Projektfeld, ohne Projekt und ohne Aufnahme.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cIssuesGitHubStateProject, TextSetting(mSettings,
    'IssuesGitHubStateTarget'));
  Assert.AreEqual('', TextSetting(mSettings, 'IssuesGitHubProject'));
  Assert.IsFalse(FlagSetting(mSettings, 'IssuesGitHubAddToProject'));
  PutSetting(mSettings, 'IssuesGitHubStateTarget', ' LABEL ');
  PutSetting(mSettings, 'IssuesGitHubProject', ' beispiel/4 ');
  mSettings.Normalize;
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cIssuesGitHubStateLabel, TextSetting(mSettings,
    'IssuesGitHubStateTarget'));
  Assert.AreEqual('beispiel/4', TextSetting(mSettings, 'IssuesGitHubProject'));
  PutSetting(mSettings, 'IssuesGitHubStateTarget', 'beides');
  mSettings.Normalize;
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cIssuesGitHubStateProject, TextSetting(mSettings,
    'IssuesGitHubStateTarget'),
    'unbekannt = Vorgabe');
  PutSetting(mSettings, 'IssuesGitHubStateTarget', TAtlasTrackerIssuesSettings.cIssuesGitHubStateLabel);
  PutSetting(mSettings, 'IssuesGitHubAddToProject', True);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cIssuesGitHubStateLabel, TextSetting(mLoaded, 'IssuesGitHubStateTarget'));
  Assert.AreEqual('beispiel/4', TextSetting(mLoaded, 'IssuesGitHubProject'));
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesGitHubAddToProject'));
end;

procedure TAtlasIssueSettingsTests.IssuesGitHubPullRequestOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #2136: Pull Request beim Beenden vorab angehakt, Ziel = Standard-Branch, kein Entwurf.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'IssuesGitHubCreatePr'));
  Assert.AreEqual('', TextSetting(mSettings, 'IssuesGitHubPrBase'));
  Assert.AreEqual('{closes}\n\n{commits}', TextSetting(mSettings, 'IssuesGitHubPrBody'));
  Assert.IsFalse(FlagSetting(mSettings, 'IssuesGitHubPrDraft'));
  PutSetting(mSettings, 'IssuesGitHubCreatePr', False);
  PutSetting(mSettings, 'IssuesGitHubPrBase', 'develop');
  PutSetting(mSettings, 'IssuesGitHubPrBody', '{closes}');
  PutSetting(mSettings, 'IssuesGitHubPrDraft', True);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesGitHubCreatePr'));
  Assert.AreEqual('develop', TextSetting(mLoaded, 'IssuesGitHubPrBase'));
  Assert.AreEqual('{closes}', TextSetting(mLoaded, 'IssuesGitHubPrBody'));
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesGitHubPrDraft'));
end;
procedure TAtlasIssueSettingsTests.IssuesFinishCheckTimeout;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual(TAtlasTrackerIssuesSettings.Defaults.IssuesFinishCheckTimeoutSeconds,
    NumberSetting(mSettings, 'IssuesFinishCheckTimeoutSeconds'));
  PutSetting(mSettings, 'IssuesFinishCheckTimeoutSeconds', 0);
  mSettings.Normalize;
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cMinIssuesFinishCheckSeconds,
    NumberSetting(mSettings, 'IssuesFinishCheckTimeoutSeconds'));
  PutSetting(mSettings, 'IssuesFinishCheckTimeoutSeconds', 500);
  mSettings.Normalize;
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cMaxIssuesFinishCheckSeconds,
    NumberSetting(mSettings, 'IssuesFinishCheckTimeoutSeconds'));
  PutSetting(mSettings, 'IssuesFinishCheckTimeoutSeconds', 45);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual(45, NumberSetting(mLoaded, 'IssuesFinishCheckTimeoutSeconds'));
end;

procedure TAtlasIssueSettingsTests.IssuesTimeOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(FlagSetting(mSettings, 'IssuesTimeTracking'), 'ab Werk aus');
  Assert.AreEqual(10, NumberSetting(mSettings, 'IssuesIdleMinutes'));
  Assert.AreEqual(5, NumberSetting(mSettings, 'IssuesTimeRounding'));
  Assert.IsTrue(FlagSetting(mSettings, 'IssuesTimeWeek'), 'Reiter „Diese Woche“ (#2441) an');
  PutSetting(mSettings, 'IssuesIdleMinutes', 0);
  PutSetting(mSettings, 'IssuesTimeRounding', 500);
  mSettings.Normalize;
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cMinIssuesIdleMinutes, NumberSetting(mSettings, 'IssuesIdleMinutes'));
  Assert.AreEqual(TAtlasTrackerIssuesSettings.cMaxIssuesTimeRounding, NumberSetting(mSettings, 'IssuesTimeRounding'));
  PutSetting(mSettings, 'IssuesTimeTracking', True);
  PutSetting(mSettings, 'IssuesIdleMinutes', 15);
  PutSetting(mSettings, 'IssuesTimeRounding', 15);
  PutSetting(mSettings, 'IssuesTimeWeek', False);
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesTimeTracking'));
  Assert.AreEqual(15, NumberSetting(mLoaded, 'IssuesIdleMinutes'));
  Assert.AreEqual(15, NumberSetting(mLoaded, 'IssuesTimeRounding'));
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesTimeWeek'));
end;
procedure TAtlasIssueSettingsTests.IssuesCommentOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'IssuesCommentEditor'), 'Kommentar-Editor ist vorgegeben an');
  Assert.AreEqual(TAtlasTrackerIssuesSettings.Defaults.IssuesCommentSnippets,
    TextSetting(mSettings, 'IssuesCommentSnippets'),
    'zwei Vorgabe-Bausteine');
  // Normalisieren: leer = keine Bausteine, nicht die Vorgabe.
  PutSetting(mSettings, 'IssuesCommentSnippets', '   ');
  mSettings.Normalize;
  Assert.AreEqual('[]', TextSetting(mSettings, 'IssuesCommentSnippets'));
  // Speichern und Laden.
  PutSetting(mSettings, 'IssuesCommentEditor', False);
  PutSetting(mSettings, 'IssuesCommentSnippets', '[{"name":"Danke","text":"Danke!"}]');
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesCommentEditor'));
  Assert.AreEqual('[{"name":"Danke","text":"Danke!"}]', TextSetting(mLoaded, 'IssuesCommentSnippets'));
end;

procedure TAtlasIssueSettingsTests.IssuesPreviewFieldOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'IssuesPreviewFields'), 'Feldleiste (#2434) an');
  Assert.AreEqual('', TextSetting(mSettings, 'IssuesPreviewHiddenFields'), 'ab Werk alle Felder zeigen');
  Assert.IsTrue(FlagSetting(mSettings, 'IssuesPreviewHistory'), 'Reiter „Verlauf“ (#2451) an');
  // Normalisieren: Leerraum außen und Steuerzeichen weg, die Feldnamen bleiben, wie sie dastehen.
  PutSetting(mSettings, 'IssuesPreviewHiddenFields', '  Geschätzter Aufwand,'#9'Behoben in  ');
  mSettings.Normalize;
  Assert.AreEqual('Geschätzter Aufwand, Behoben in', TextSetting(mSettings, 'IssuesPreviewHiddenFields'));
  // Speichern und Laden; fehlt ein Wert in der Ablage, gilt die Vorgabe.
  mStore := TMemoryStore.Create;
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesPreviewFields'));
  Assert.AreEqual('', TextSetting(mLoaded, 'IssuesPreviewHiddenFields'));
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesPreviewHistory'));
  PutSetting(mSettings, 'IssuesPreviewFields', False);
  PutSetting(mSettings, 'IssuesPreviewHistory', False);
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesPreviewFields'));
  Assert.AreEqual('Geschätzter Aufwand, Behoben in', TextSetting(mLoaded, 'IssuesPreviewHiddenFields'));
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesPreviewHistory'));
end;

procedure TAtlasIssueSettingsTests.IssuesTextFieldOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'IssuesPreviewTextFields'), 'Textfelder zeigen');
  Assert.AreEqual('', TextSetting(mSettings, 'IssuesPreviewHiddenTextFields'), 'ab Werk alle zeigen');
  Assert.AreEqual('Akzeptanzkriterien, Acceptance criteria', TextSetting(mSettings, 'IssuesAcceptanceFields'));
  PutSetting(mSettings, 'IssuesPreviewTextFields', False);
  PutSetting(mSettings, 'IssuesPreviewHiddenTextFields', '  Notiz,'#9'Intern  ');
  PutSetting(mSettings, 'IssuesAcceptanceFields', ' Fertig wenn'#13#10);
  mSettings.Normalize;
  Assert.AreEqual('Notiz, Intern', TextSetting(mSettings, 'IssuesPreviewHiddenTextFields'));
  Assert.AreEqual('Fertig wenn', TextSetting(mSettings, 'IssuesAcceptanceFields'), 'kein Zeilenende im Namen');
  mStore := TMemoryStore.Create;
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesPreviewTextFields'));
  Assert.AreEqual('Akzeptanzkriterien, Acceptance criteria', TextSetting(mLoaded, 'IssuesAcceptanceFields'));
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesPreviewTextFields'));
  Assert.AreEqual('Notiz, Intern', TextSetting(mLoaded, 'IssuesPreviewHiddenTextFields'));
  Assert.AreEqual('Fertig wenn', TextSetting(mLoaded, 'IssuesAcceptanceFields'));
  // Leer heißt: kein Feld ist ein Akzeptanzfeld.
  PutSetting(mSettings, 'IssuesAcceptanceFields', '');
  mSettings.Save(mStore);
  mLoaded.Load(mStore);
  Assert.AreEqual('', TextSetting(mLoaded, 'IssuesAcceptanceFields'));
end;

procedure TAtlasIssueSettingsTests.IssuesAvatarAndReactionOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(FlagSetting(mSettings, 'IssuesAvatars'), 'Bilder der Personen (#2455) an');
  Assert.IsTrue(FlagSetting(mSettings, 'IssuesReactions'), 'Stimmen und Reaktionen (#2457) an');
  // Fehlt ein Wert in der Ablage, gilt die Vorgabe.
  mStore := TMemoryStore.Create;
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesAvatars'));
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesReactions'));
  PutSetting(mSettings, 'IssuesAvatars', False);
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesAvatars'));
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesReactions'), 'unabhängig von den Bildern');
  PutSetting(mSettings, 'IssuesAvatars', True);
  PutSetting(mSettings, 'IssuesReactions', False);
  mSettings.Save(mStore);
  mLoaded.Load(mStore);
  Assert.IsTrue(FlagSetting(mLoaded, 'IssuesAvatars'));
  Assert.IsFalse(FlagSetting(mLoaded, 'IssuesReactions'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueSettingsTests);

end.
