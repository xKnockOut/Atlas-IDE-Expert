/// <summary>Tests der Einstellungen für Tracker, Versionsverwaltung und Willkommensseite.</summary>
unit Atlas.Plugin.Settings.StoreIo.Issues.Tests;

// Tests der Einstellungen für Tracker, Versionsverwaltung und Willkommensseite.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Einstellungen von Tracker, Versionsverwaltung und Willkommensseite.</summary>
  [TestFixture]
  TAtlasIssueSettingsTests = class
  public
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
  Atlas.IDE.Welcome.Page.QuickActions,
  Atlas.IDE.Tracker.Issues.Naming,
  Atlas.IDE.Tracker.Issues.MyIssues,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Scopes,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Welcome.Page.Settings;

{ TAtlasIssueSettingsTests }

procedure TAtlasIssueSettingsTests.IssuesConnectionsGoToGlobalFile;
const
  cList = '[{"name": "Firma", "provider": "youtrack", "url": "https://youtrack.firma.local"}]';
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('[]', mSettings.IssuesConnections);
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.Save(mStore);
  Assert.IsFalse(mRouted.Text.Contains('issues'), 'leere Liste ohne Eintrag: ' + mRouted.Text);
  mSettings.IssuesConnections := cList;
  mSettings.Save(mStore);
  Assert.Contains(mRouted.Text, '"connections": [{"name": "Firma"');
  Assert.AreEqual('', mRegistry.ReadString('IssuesConnections', ''), 'nicht in der Registry');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.IssuesConnections.Contains('"Firma"'), mLoaded.IssuesConnections);
  // Kaputter Text kommt nie in die Datei; der gespeicherte Stand bleibt.
  mStore.WriteString('IssuesConnections', '[{"name": ');
  Assert.Contains(mRouted.Text, '"Firma"');
  // Falsche Art in der Datei (der Server meldet sie): Vorgabe.
  mRouted := TAtlasRoutedSettingsStore.Create(TMemoryStore.Create, '{"issues": {"connections": "Firma"}}');
  mStore := mRouted;
  mLoaded.Load(mStore);
  Assert.AreEqual('[]', mLoaded.IssuesConnections);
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
  Assert.AreEqual('[]', mSettings.IssuesProjects);
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.Save(mStore);
  Assert.IsFalse(mRouted.Text.Contains('projects'), 'leere Liste ohne Eintrag: ' + mRouted.Text);
  mSettings.IssuesProjects := cList;
  mSettings.Save(mStore);
  Assert.Contains(mRouted.Text, '"projects": [{"match": ');
  Assert.AreEqual('', mRegistry.ReadString('IssuesProjects', ''), 'nicht in der Registry');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.IssuesProjects.Contains('"KASSE"'), mLoaded.IssuesProjects);
  mRouted := TAtlasRoutedSettingsStore.Create(TMemoryStore.Create, '{"issues": {"projects": 3}}');
  mStore := mRouted;
  mLoaded.Load(mStore);
  Assert.AreEqual('[]', mLoaded.IssuesProjects, 'falsche Art: Vorgabe');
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
  mSettings.IssuesQueries := cList;
  mSettings.IssuesQueryPicker := False;
  mSettings.Save(mStore);
  Assert.Contains(mRouted.Text, '"queries": [{"name": ');
  Assert.AreEqual('', mRegistry.ReadString('IssuesQueries', ''), 'nicht in der Registry');
  Assert.AreEqual(0, mRegistry.ReadInteger('IssuesQueryPicker', 1), 'Klappliste in der Registry');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.IssuesQueries.Contains('"Sprint"'), mLoaded.IssuesQueries);
  Assert.IsFalse(mLoaded.IssuesQueryPicker);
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
  Assert.IsTrue(mSettings.VcsGeneratedFiles);
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.VcsBranchConfirm := False;
  mSettings.VcsGeneratedFiles := False;
  mSettings.Save(mStore);
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsBranchConfirm', 1));
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsGeneratedFiles', 1));
  Assert.IsFalse(mRouted.Text.Contains('confirm'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.VcsBranchConfirm);
  Assert.IsFalse(mLoaded.VcsGeneratedFiles);
end;

/// <summary>#2586: vcs.branches.show und die einmal gewählte Lage des Fensters bleiben in der Registry.</summary>
procedure VcsBranchesWindow;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.VcsBranchesShow, 'Vorgabe an');
  Assert.IsFalse(mSettings.BranchesWindowPlaced, 'noch nie gelegt');
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.VcsBranchesShow := False;
  mSettings.BranchesWindowPlaced := True;
  mSettings.Save(mStore);
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsBranchesShow', 1));
  Assert.IsFalse(mRouted.Text.Contains('branches'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.VcsBranchesShow);
  Assert.IsTrue(mLoaded.BranchesWindowPlaced);
end;

/// <summary>#2587, #2589: vcs.commitMessage.fillDialog und vcs.commitSplit, ab Werk aus, nur in der Registry.</summary>
procedure VcsCommitSwitches;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(mSettings.VcsCommitMessageFillDialog, 'Vorgabe aus');
  Assert.IsFalse(mSettings.VcsCommitSplit, 'Vorgabe aus');
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.VcsCommitMessageFillDialog := True;
  mSettings.VcsCommitSplit := True;
  mSettings.Save(mStore);
  Assert.AreEqual(1, mRegistry.ReadInteger('VcsCommitMessageFillDialog', 0));
  Assert.AreEqual(1, mRegistry.ReadInteger('VcsCommitSplit', 0));
  Assert.IsFalse(mRouted.Text.Contains('commit'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.VcsCommitMessageFillDialog);
  Assert.IsTrue(mLoaded.VcsCommitSplit);
end;

/// <summary>#2585: vcs.checkChanges.beforeCommit und .changedLinesOnly, ab Werk aus, nur in der Registry.</summary>
procedure VcsCheckChangesSwitches;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(mSettings.VcsCheckChangesBeforeCommit, 'Vorgabe aus');
  Assert.IsFalse(mSettings.VcsCheckChangesChangedLinesOnly, 'Vorgabe aus');
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.VcsCheckChangesBeforeCommit := True;
  mSettings.VcsCheckChangesChangedLinesOnly := True;
  mSettings.Save(mStore);
  Assert.AreEqual(1, mRegistry.ReadInteger('VcsCheckChangesBeforeCommit', 0));
  Assert.AreEqual(1, mRegistry.ReadInteger('VcsCheckChangesChangedLinesOnly', 0));
  Assert.IsFalse(mRouted.Text.Contains('checkChanges'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.VcsCheckChangesBeforeCommit);
  Assert.IsTrue(mLoaded.VcsCheckChangesChangedLinesOnly);
end;

/// <summary>#2055: vcs.structuredDiff und vcs.structuredDiff.hideMoved, ab Werk an, nur in der Registry.</summary>
procedure VcsCompareSwitches;
var
  mRegistry, mStore: IAtlasSettingsStore;
  mRouted: TAtlasRoutedSettingsStore;
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.VcsStructuredDiff, 'Vorgabe an');
  Assert.IsTrue(mSettings.VcsStructuredDiffHideMoved, 'Vorgabe an');
  mRegistry := TMemoryStore.Create;
  mRouted := TAtlasRoutedSettingsStore.Create(mRegistry, '');
  mStore := mRouted;
  mSettings.VcsStructuredDiff := False;
  mSettings.VcsStructuredDiffHideMoved := False;
  mSettings.Save(mStore);
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsStructuredDiff', 1));
  Assert.AreEqual(0, mRegistry.ReadInteger('VcsStructuredDiffHideMoved', 1));
  Assert.IsFalse(mRouted.Text.Contains('structured'), 'nicht in settings.json');
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.VcsStructuredDiff);
  Assert.IsFalse(mLoaded.VcsStructuredDiffHideMoved);
end;

/// <summary>#1290: vcs.branch.svn.* in der Registry, Vorgaben und Normalisierung.</summary>
procedure VcsBranchSvnOptions(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  // #1290: vcs.branch.svn.* ebenfalls persönlich (Registry), mit Vorgaben und Normalisierung.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('{projektwurzel}/branches/{name}', mSettings.VcsBranchSvnLocation);
  Assert.AreEqual('head', mSettings.VcsBranchSvnSource);
  Assert.AreEqual('switch', mSettings.VcsBranchSvnAfter);
  Assert.AreEqual('..\{projekt}-{kennung}', mSettings.VcsBranchSvnCheckoutFolder);
  Assert.AreEqual('{kennung} Branch für {titel}', mSettings.VcsBranchSvnMessage);
  mSettings.VcsBranchSvnLocation := '^/branches/{kennung}';
  mSettings.VcsBranchSvnSource := 'workingCopy';
  mSettings.VcsBranchSvnAfter := 'checkout';
  mSettings.VcsBranchSvnCheckoutFolder := 'D:\Branches\{name}';
  mSettings.VcsBranchSvnMessage := 'Neu: {kennung}';
  mSettings.Save(AStore);
  Assert.AreEqual('checkout', ARegistry.ReadString('VcsBranchSvnAfter', ''));
  Assert.IsFalse(ARouted.Text.Contains('svn": {"location'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.AreEqual('^/branches/{kennung}', mLoaded.VcsBranchSvnLocation);
  Assert.AreEqual('workingCopy', mLoaded.VcsBranchSvnSource);
  Assert.AreEqual('checkout', mLoaded.VcsBranchSvnAfter);
  Assert.AreEqual('D:\Branches\{name}', mLoaded.VcsBranchSvnCheckoutFolder);
  Assert.AreEqual('Neu: {kennung}', mLoaded.VcsBranchSvnMessage);
  ARegistry.WriteString('VcsBranchSvnLocation', 'branches/{name}');
  ARegistry.WriteString('VcsBranchSvnSource', 'gestern');
  ARegistry.WriteString('VcsBranchSvnAfter', '');
  ARegistry.WriteString('VcsBranchSvnCheckoutFolder', '  ');
  ARegistry.WriteString('VcsBranchSvnMessage', '');
  mLoaded.Load(AStore);
  Assert.AreEqual('{projektwurzel}/branches/{name}', mLoaded.VcsBranchSvnLocation, 'ohne {projektwurzel} oder ^/');
  Assert.AreEqual('head', mLoaded.VcsBranchSvnSource);
  Assert.AreEqual('switch', mLoaded.VcsBranchSvnAfter);
  Assert.AreEqual('..\{projekt}-{kennung}', mLoaded.VcsBranchSvnCheckoutFolder);
  Assert.AreEqual('{kennung} Branch für {titel}', mLoaded.VcsBranchSvnMessage);
end;
/// <summary>#1291: vcs.externals.* in der Registry, Vorgaben und Normalisierung.</summary>
procedure VcsExternalsBranchOptions(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  // #1291: vcs.externals.* persönlich (Registry), mit Vorgaben und Normalisierung.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual('pin', mSettings.VcsExternalsOnBranch);
  Assert.AreEqual('modified', mSettings.VcsExternalsSuggestBranch);
  Assert.AreEqual('[]', mSettings.VcsExternalsRules);
  mSettings.VcsExternalsOnBranch := 'ask';
  mSettings.VcsExternalsSuggestBranch := 'always';
  mSettings.VcsExternalsRules := '[{"source": "^/Packages/Basis", "onBranch": "keep"}]';
  mSettings.Save(AStore);
  Assert.AreEqual('ask', ARegistry.ReadString('VcsExternalsOnBranch', ''));
  Assert.IsFalse(ARouted.Text.Contains('externals'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.AreEqual('ask', mLoaded.VcsExternalsOnBranch);
  Assert.AreEqual('always', mLoaded.VcsExternalsSuggestBranch);
  Assert.AreEqual('[{"source": "^/Packages/Basis", "onBranch": "keep"}]', mLoaded.VcsExternalsRules);
  ARegistry.WriteString('VcsExternalsOnBranch', 'branch');
  ARegistry.WriteString('VcsExternalsSuggestBranch', 'KEEP');
  ARegistry.WriteString('VcsExternalsRules', ' ');
  mLoaded.Load(AStore);
  Assert.AreEqual('pin', mLoaded.VcsExternalsOnBranch, 'branch ist keine Vorgabe für alle');
  Assert.AreEqual('modified', mLoaded.VcsExternalsSuggestBranch);
  Assert.AreEqual('[]', mLoaded.VcsExternalsRules);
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
  Assert.IsTrue(mSettings.VcsMergeRisks);
  mSettings.VcsMergeRisks := False;
  mSettings.Save(AStore);
  Assert.AreEqual(0, ARegistry.ReadInteger('VcsMergeRisks', 1));
  Assert.IsFalse(ARouted.Text.Contains('mergeRisks'), 'nicht in settings.json');
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(AStore);
  Assert.IsFalse(mLoaded.VcsMergeRisks);
end;
/// <summary>#4005: vcs.localHistory samt Tagen, Platz und Masken in der Registry; außerhalb der Grenzen gilt die
/// Vorgabe.</summary>
procedure VcsLocalHistoryOptions(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.VcsLocalHistory);
  Assert.AreEqual(7, mSettings.VcsLocalHistoryDays);
  Assert.AreEqual(500, mSettings.VcsLocalHistoryMaxMB);
  Assert.AreEqual('', mSettings.VcsLocalHistoryExclude);
  mSettings.VcsLocalHistory := False;
  mSettings.VcsLocalHistoryDays := 14;
  mSettings.VcsLocalHistoryMaxMB := 2000;
  mSettings.VcsLocalHistoryExclude := ' *.rc;Generated\* ';
  mSettings.Save(AStore);
  Assert.AreEqual(0, ARegistry.ReadInteger('VcsLocalHistory', 1));
  Assert.IsFalse(ARouted.Text.Contains('localHistory'), 'nicht in settings.json');
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(AStore);
  Assert.IsFalse(mLoaded.VcsLocalHistory);
  Assert.AreEqual(14, mLoaded.VcsLocalHistoryDays);
  Assert.AreEqual(2000, mLoaded.VcsLocalHistoryMaxMB);
  Assert.AreEqual('*.rc;Generated\*', mLoaded.VcsLocalHistoryExclude);
  ARegistry.WriteInteger('VcsLocalHistoryDays', 0);
  ARegistry.WriteInteger('VcsLocalHistoryMaxMB', 5);
  mLoaded.Load(AStore);
  Assert.AreEqual(7, mLoaded.VcsLocalHistoryDays, 'unter 1 Tag = Vorgabe');
  Assert.AreEqual(500, mLoaded.VcsLocalHistoryMaxMB, 'unter 10 MB = Vorgabe');
  ARegistry.WriteInteger('VcsLocalHistoryDays', 366);
  ARegistry.WriteInteger('VcsLocalHistoryMaxMB', 100001);
  mLoaded.Load(AStore);
  Assert.AreEqual(7, mLoaded.VcsLocalHistoryDays, 'über 365 Tage = Vorgabe');
  Assert.AreEqual(500, mLoaded.VcsLocalHistoryMaxMB, 'über 100000 MB = Vorgabe');
end;
/// <summary>#3954: vcs.structureView in der Registry.</summary>
procedure VcsStructureViewOption(const ARegistry, AStore: IAtlasSettingsStore; ARouted: TAtlasRoutedSettingsStore);
var
  mSettings, mLoaded: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.VcsStructureView);
  mSettings.VcsStructureView := False;
  mSettings.Save(AStore);
  Assert.AreEqual(0, ARegistry.ReadInteger('VcsStructureView', 1));
  Assert.IsFalse(ARouted.Text.Contains('structureView'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.IsFalse(mLoaded.VcsStructureView);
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
  Assert.IsTrue(mSettings.VcsConflictsEnabled);
  Assert.IsTrue(mSettings.VcsConflictsBlockBuild);
  Assert.AreEqual('ask', mSettings.VcsConflictsMarkResolved);
  mSettings.VcsConflictsEnabled := False;
  mSettings.VcsConflictsBlockBuild := False;
  mSettings.VcsConflictsMarkResolved := 'always';
  mSettings.Save(AStore);
  Assert.IsFalse(ARouted.Text.Contains('conflicts'), 'nicht in settings.json');
  mLoaded := Default(TAtlasPluginSettings);
  mLoaded.Load(AStore);
  Assert.IsFalse(mLoaded.VcsConflictsEnabled);
  Assert.IsFalse(mLoaded.VcsConflictsBlockBuild);
  Assert.AreEqual('always', mLoaded.VcsConflictsMarkResolved);
  ARegistry.WriteString('VcsConflictsMarkResolved', 'vielleicht');
  mLoaded.Load(AStore);
  Assert.AreEqual('ask', mLoaded.VcsConflictsMarkResolved);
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
  Assert.IsFalse(ASettings.IssuesNotify, 'Meldungen (#1271) aus');
  Assert.AreEqual(10, ASettings.IssuesNotifyIntervalMinutes);
  Assert.AreEqual(30, ASettings.IssuesNotifyHistoryDays, 'Verlauf der Meldungen (#3743)');
  Assert.AreEqual('assigned,created,mentioned', ASettings.IssuesNotifyScope);
  Assert.IsTrue(ASettings.IssuesAttach, 'Anhängen (#1276) an');
  Assert.AreEqual('', ASettings.IssuesAttachLogFiles);
  Assert.AreEqual(1920, ASettings.IssuesAttachMaxImageWidth);
  Assert.IsTrue(ASettings.IssuesAttachRaiseProgram, 'Programm nach vorn holen an');
  // Die Einstellungen kennen den Bereich nicht: dieselben Werte wie dort.
  Assert.AreEqual(TAtlasTrackerNaming.cCommitPattern, ASettings.IssuesCommitPattern);
  Assert.AreEqual(TAtlasPluginSettings.cIssuesStartBranch, TAtlasMyIssues.StartName(TAtlasIssueStart.Branch));
  Assert.AreEqual(TAtlasPluginSettings.cIssuesStartRemember,
    TAtlasMyIssues.StartName(TAtlasIssueStart.Remember));
end;
/// <summary>Checkliste samt Tests (#2644) und Prüfung beim Beenden (#2053): Vorgaben.</summary>
procedure AssertIssueChecklistDefaults(const ASettings: TAtlasPluginSettings);
begin
  Assert.IsTrue(ASettings.IssuesPreviewChecklists);
  Assert.IsTrue(ASettings.IssuesChecklistTests, 'Tests zur Checkliste an');
  Assert.IsFalse(ASettings.IssuesChecklistTestsAutoCheck, 'Belegte Punkte nur auf Klick');
  Assert.IsTrue(ASettings.IssuesFinishCheck, 'Prüfung beim Beenden an');
  Assert.IsTrue(ASettings.IssuesFinishCheckTests, 'Abschnitt Tests an');
  Assert.IsTrue(ASettings.IssuesFinishCheckFindings, 'Abschnitt Befunde an');
  Assert.IsTrue(ASettings.IssuesChecklistStatus);
end;

/// <summary>Abfragen (#2438, #2439, #2440), Tags (#3803) und Sammelbefehl (#3804): alle Schalter stehen auf
/// AExpected.</summary>
procedure AssertIssueQueryOptions(const ASettings: TAtlasPluginSettings; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, ASettings.IssuesSavedQueries, 'issues.savedQueries');
  Assert.AreEqual(AExpected, ASettings.IssuesCountsQueries, 'issues.counts.queries');
  Assert.AreEqual(AExpected, ASettings.IssuesCountsEditor, 'issues.counts.editor');
  Assert.AreEqual(AExpected, ASettings.IssuesQueryAssist, 'issues.queryAssist');
  Assert.AreEqual(AExpected, ASettings.IssuesTags, 'issues.tags');
  Assert.AreEqual(AExpected, ASettings.IssuesBulkCommands, 'issues.bulkCommands');
end;

/// <summary>Vorgaben von Board, Ablauf-Karte, Sprint und Versionen.</summary>
procedure AssertIssuesBoardDefaults(const ASettings: TAtlasPluginSettings);
begin
  Assert.IsTrue(ASettings.IssuesBoard, 'Board (#1272) an');
  Assert.IsTrue(ASettings.IssuesBoardConfirmMove, 'Rückfrage beim Ziehen an');
  Assert.IsTrue(ASettings.IssuesBoardOnlyMine, 'Board öffnet mit „Nur meine“');
  Assert.IsTrue(ASettings.IssuesIdeColors, 'Farben des IDE-Themas');
  Assert.IsFalse(ASettings.IssuesFlowMap, 'Ablauf-Karte (#2125) aus');
  Assert.AreEqual(90, ASettings.IssuesFlowMapDays);
  Assert.AreEqual(5, ASettings.IssuesFlowMapStuckDays);
  Assert.IsTrue(ASettings.WelcomePageSprint, 'Sprint-Kachel (#1277) an');
  Assert.IsTrue(ASettings.WelcomePageVersions, 'Versionen-Kachel (#2453) an');
  Assert.IsTrue(ASettings.IssuesSprintBurndown, 'Burndown an');
  Assert.IsTrue(ASettings.IssuesSprintReport, 'Burndown aus dem Bericht des Trackers (#2441) an');
  Assert.IsTrue(ASettings.IssuesSprintCompare, 'Vergleich mit dem Vorsprint an');
end;

/// <summary>Meine Issues (#765): Vorgaben.</summary>
procedure AssertIssuesDefaults(const ASettings: TAtlasPluginSettings);
begin
  AssertIssueQueryOptions(ASettings, True);
  Assert.IsFalse(ASettings.WelcomePageIssues, 'standardmäßig aus: kein Netzzugriff');
  Assert.AreEqual('', ASettings.IssuesTracker, 'aus der .atlas');
  Assert.AreEqual('[]', ASettings.IssuesQueries, 'je Anbieter „Mir zugewiesen“ (#1262)');
  Assert.IsTrue(ASettings.IssuesQueryPicker);
  Assert.IsTrue(ASettings.IssuesProjectPicker, 'Klappliste „Tracker-Projekt“ (#1927) an');
  Assert.AreEqual('', ASettings.IssuesWelcomeProject, 'automatisch');
  Assert.IsTrue(ASettings.IssuesAllProjects, '„Alle Tracker-Projekte“ (#1928) an');
  Assert.IsTrue(ASettings.IssuesAllTogether, '„Alle zusammen“ (#2645) an');
  Assert.AreEqual(5, ASettings.IssuesAllProjectsPerGroup);
  Assert.IsTrue(ASettings.IssuesSuggestPaths, '„Vorschlagen …“ (#1929) an');
  Assert.IsTrue(ASettings.IssuesCreate, '„Issue anlegen …“ an (#1268)');
  Assert.IsTrue(ASettings.IssuesCreateIncludeCode, 'Codeausschnitt vorgeschlagen (#1268)');
  Assert.IsTrue(ASettings.IssuesCreateTemplates, 'GitHub-Issue-Vorlagen an (#2137)');
  Assert.IsTrue(ASettings.IssuesCreateFromCrash, '„Issue anlegen …“ aus Exceptions und Absturzberichten an (#2643)');
  Assert.IsTrue(ASettings.IssuesCreateBugCheck, 'Fehlerberichte vor dem Anlegen prüfen an (#2646)');
  Assert.IsTrue(ASettings.IssuesCreateDuplicates, 'ähnliche Issues beim Anlegen an (#3805)');
  Assert.AreEqual('version={version}; ide={ide}; log={log}', ASettings.IssuesGitHubTemplateFields,
    'passt zu den Vorlagen von Atlas (#2137)');
  Assert.AreEqual(0, ASettings.CreateIssueKey, 'frei belegbar, ohne Vorgabe');
  Assert.AreEqual('branch', ASettings.IssuesStart);
  Assert.AreEqual('', ASettings.IssuesBranchPattern, 'je Versionsverwaltung');
  Assert.AreEqual('', ASettings.IssuesBranchBase);
  Assert.AreEqual('{kennung} ', ASettings.IssuesCommitPattern);
  Assert.IsTrue(ASettings.TrackerLogin);
  Assert.IsTrue(ASettings.IssuesRights, 'Rechte im Tracker (#2437) an');
  Assert.IsTrue(ASettings.IssuesPreview, 'Vorschau (#1264) an');
  Assert.IsTrue(ASettings.IssuesPreviewIssueLinks, 'Links auf Issues (#2645) an');
  Assert.IsTrue(ASettings.IssuesPreviewComments);
  Assert.IsTrue(ASettings.IssuesCodeLinks);
  Assert.IsTrue(ASettings.IssuesBlameLinks);
  Assert.IsTrue(ASettings.IssuesBlamePullRequests);
  Assert.AreEqual(200, ASettings.IssuesBlameMaxRevisions);
  Assert.IsFalse(ASettings.IssuesMentions, 'Issues zur Unit (#2139) aus');
  Assert.IsFalse(ASettings.IssuesMentionsComments);
  Assert.AreEqual('symbol', ASettings.IssuesMentionsMinimumKind);
  AssertIssueChecklistDefaults(ASettings);
  Assert.IsTrue(ASettings.IssuesShareWithAssistants, 'begonnenes Issue für KI-Assistenten (#2051) an');
  Assert.IsTrue(ASettings.IssuesDebugKnownErrors, 'bekannte Fehler beim Exception-Halt (#2460) an');
  Assert.IsTrue(ASettings.IssuesStatusState, 'Zustand im Statusfeld (#2124) an');
  Assert.AreEqual('ask', ASettings.IssuesSprintOnStart, 'Sprint beim Beginnen (#2128): fragen');
  Assert.IsTrue(ASettings.IssuesPreviewLinks, 'Verknüpfungen als Baum (#1279) an');
  Assert.IsTrue(ASettings.IssuesWarnBlocked, 'Warnung beim Beginnen (#1279) an');
  AssertIssuesBoardDefaults(ASettings);
  Assert.IsTrue(ASettings.IssuesPaletteSearch, 'Palettensuche (#1270) an');
  Assert.IsTrue(ASettings.IssuesPreviewDevelopment, 'Reiter „Entwicklung“ (#1269)');
  Assert.IsTrue(ASettings.IssuesAiSummary, 'Zusammenfassen (#2462) an');
  Assert.AreEqual(10, ASettings.IssuesAiSummaryMinComments, 'Knopf ab 10 Kommentaren');
  AssertIssuesNotifyDefaults(ASettings);
end;
/// <summary>Issue zusammenfassen (#2462): Knopf ab 0–1000 Kommentaren.</summary>
procedure NormalizeIssuesAiSummary(var ASettings: TAtlasPluginSettings);
begin
  ASettings.IssuesAiSummaryMinComments := -3;
  ASettings.Normalize;
  Assert.AreEqual(0, ASettings.IssuesAiSummaryMinComments, '0 = immer');
  ASettings.IssuesAiSummaryMinComments := 5000;
  ASettings.Normalize;
  Assert.AreEqual(1000, ASettings.IssuesAiSummaryMinComments, 'höchstens 1000');
end;
/// <summary>Verlauf der Meldungen (#3743): 0 = nur für diese Sitzung, sonst bis zu einem Jahr.</summary>
procedure NormalizeIssuesNotifyHistory(var ASettings: TAtlasPluginSettings);
begin
  ASettings.IssuesNotifyHistoryDays := -1;
  ASettings.Normalize;
  Assert.AreEqual(0, ASettings.IssuesNotifyHistoryDays, 'unter 0: aus');
  ASettings.IssuesNotifyHistoryDays := 100000;
  ASettings.Normalize;
  Assert.AreEqual(365, ASettings.IssuesNotifyHistoryDays, 'höchstens ein Jahr');
end;

/// <summary>Meine Issues (#765, #1271): Normalisieren.</summary>
procedure NormalizeIssuesOptions(var ASettings: TAtlasPluginSettings);
begin
  // Normalisieren.
  ASettings.IssuesTracker := ' YouTrack ';
  ASettings.IssuesQueries := '  ';
  ASettings.IssuesStart := 'REMEMBER';
  ASettings.IssuesBranchPattern := ' bugfix/{kennung} ';
  ASettings.IssuesBranchBase := ' develop ';
  ASettings.IssuesCommitPattern := '[{kennung}] ';
  ASettings.Normalize;
  Assert.AreEqual('youtrack', ASettings.IssuesTracker);
  Assert.AreEqual('[]', ASettings.IssuesQueries, 'leer = keine');
  Assert.AreEqual('remember', ASettings.IssuesStart);
  Assert.AreEqual('bugfix/{kennung}', ASettings.IssuesBranchPattern);
  Assert.AreEqual('develop', ASettings.IssuesBranchBase);
  Assert.AreEqual('[{kennung}] ', ASettings.IssuesCommitPattern, 'Leerzeichen am Ende bleibt');
  ASettings.IssuesTracker := 'jira';
  ASettings.IssuesStart := 'egal';
  ASettings.IssuesCommitPattern := '';
  ASettings.IssuesBlameMaxRevisions := 0;
  ASettings.Normalize;
  Assert.AreEqual(1, ASettings.IssuesBlameMaxRevisions, 'unter 1: 1');
  ASettings.IssuesBlameMaxRevisions := 100000;
  ASettings.Normalize;
  Assert.AreEqual(5000, ASettings.IssuesBlameMaxRevisions, 'über 5000: 5000');
  Assert.AreEqual('', ASettings.IssuesTracker);
  Assert.AreEqual('branch', ASettings.IssuesStart);
  Assert.AreEqual('', ASettings.IssuesCommitPattern, 'leer = aus');
  // #1271: Abstand begrenzt, unbekannter Umfang fällt auf den Standard.
  ASettings.IssuesNotifyIntervalMinutes := 1;
  ASettings.IssuesNotifyScope := ' WATCHED ';
  ASettings.Normalize;
  Assert.AreEqual(2, ASettings.IssuesNotifyIntervalMinutes, 'mindestens 2 Minuten');
  Assert.AreEqual('assigned,created,starred,mentioned', ASettings.IssuesNotifyScope, 'Wert bis 2.5');
  ASettings.IssuesNotifyIntervalMinutes := 100000;
  ASettings.IssuesNotifyScope := 'alles';
  ASettings.Normalize;
  Assert.AreEqual(1440, ASettings.IssuesNotifyIntervalMinutes, 'höchstens ein Tag');
  Assert.AreEqual('assigned,created,mentioned', ASettings.IssuesNotifyScope);
  // #2125: Zeitraum 7–365 Tage, „liegt lange“ 1–90 Tage.
  ASettings.IssuesFlowMapDays := 1;
  ASettings.IssuesFlowMapStuckDays := 0;
  ASettings.Normalize;
  Assert.AreEqual(7, ASettings.IssuesFlowMapDays, 'mindestens eine Woche');
  Assert.AreEqual(1, ASettings.IssuesFlowMapStuckDays, 'mindestens ein Tag');
  ASettings.IssuesFlowMapDays := 1000;
  ASettings.IssuesFlowMapStuckDays := 1000;
  ASettings.Normalize;
  Assert.AreEqual(365, ASettings.IssuesFlowMapDays, 'höchstens ein Jahr');
  Assert.AreEqual(90, ASettings.IssuesFlowMapStuckDays);
  // #1927, #1928: Wahl getrimmt, Zeilen je Gruppe 1–20.
  ASettings.IssuesWelcomeProject := ' KASSE@Firma ';
  ASettings.IssuesAllProjectsPerGroup := 0;
  ASettings.Normalize;
  Assert.AreEqual('KASSE@Firma', ASettings.IssuesWelcomeProject);
  Assert.AreEqual(1, ASettings.IssuesAllProjectsPerGroup, 'mindestens 1');
  ASettings.IssuesAllProjectsPerGroup := 99;
  ASettings.Normalize;
  Assert.AreEqual(20, ASettings.IssuesAllProjectsPerGroup, 'höchstens 20');
end;

/// <summary>Zeilenherkunft: alle Werte von der Vorgabe abweichend setzen.</summary>
procedure SetBlameOptions(var ASettings: TAtlasPluginSettings);
begin
  ASettings.IssuesBlameLinks := False;
  ASettings.IssuesBlamePullRequests := False;
  ASettings.IssuesBlameMaxRevisions := 75;
end;

/// <summary>Zeilenherkunft: gespeicherte Werte gelesen.</summary>
procedure AssertBlameLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsFalse(ALoaded.IssuesBlameLinks);
  Assert.IsFalse(ALoaded.IssuesBlamePullRequests);
  Assert.AreEqual(75, ALoaded.IssuesBlameMaxRevisions);
end;

/// <summary>Fenster Atlas-Issue: alle Werte von der Vorgabe abweichend setzen.</summary>
procedure SetIssueWindowOptions(var ASettings: TAtlasPluginSettings);
begin
  ASettings.IssuesRights := False;
  ASettings.IssuesPreview := False;
  ASettings.IssuesPreviewIssueLinks := False;
  ASettings.IssuesPreviewComments := False;
  ASettings.IssuesCodeLinks := False;
  ASettings.IssuesPreviewChecklists := False;
  ASettings.IssuesChecklistTests := False;
  ASettings.IssuesChecklistTestsAutoCheck := True;
  ASettings.IssuesFinishCheck := False;
  ASettings.IssuesFinishCheckTests := False;
  ASettings.IssuesFinishCheckFindings := False;
  ASettings.IssuesChecklistStatus := False;
  ASettings.IssuesShareWithAssistants := False;
end;

/// <summary>Offene Issues zur Unit (#2139): von der Vorgabe abweichend setzen.</summary>
procedure SetIssueMentionOptions(var ASettings: TAtlasPluginSettings);
begin
  ASettings.IssuesMentions := True;
  ASettings.IssuesMentionsComments := True;
  ASettings.IssuesMentionsMinimumKind := 'LINE';
end;

/// <summary>Abfragen (#2438, #2439, #2440), Tags (#3803) und Sammelbefehl (#3804): alle Schalter auf
/// AValue.</summary>
procedure SetIssueQueryOptions(var ASettings: TAtlasPluginSettings; AValue: Boolean);
begin
  ASettings.IssuesSavedQueries := AValue;
  ASettings.IssuesCountsQueries := AValue;
  ASettings.IssuesCountsEditor := AValue;
  ASettings.IssuesQueryAssist := AValue;
  ASettings.IssuesTags := AValue;
  ASettings.IssuesBulkCommands := AValue;
end;

/// <summary>Meine Issues: alle Werte von der Vorgabe abweichend setzen.</summary>
procedure SetIssuesOptions(var ASettings: TAtlasPluginSettings);
begin
  // Speichern und Laden.
  ASettings.WelcomePageIssues := True;
  ASettings.IssuesTracker := 'github';
  ASettings.IssuesQueries := '[{"name": "Bugs", "query": "label:bug"}]';
  ASettings.IssuesQueryPicker := False;
  ASettings.IssuesProjectPicker := False;
  ASettings.IssuesWelcomeProject := '*';
  ASettings.IssuesAllProjects := False;
  ASettings.IssuesAllTogether := False;
  ASettings.IssuesAllProjectsPerGroup := 8;
  ASettings.IssuesSuggestPaths := False;
  ASettings.IssuesCreate := False;
  ASettings.IssuesCreateIncludeCode := False;
  ASettings.IssuesCreateTemplates := False;
  ASettings.IssuesCreateFromCrash := False;
  ASettings.IssuesCreateBugCheck := False;
  ASettings.IssuesCreateDuplicates := False;
  ASettings.IssuesGitHubTemplateFields := 'steps={code}';
  ASettings.CreateIssueKey := $4049;
  ASettings.IssuesStart := 'remember';
  ASettings.IssuesBranchPattern := 'issue/{nummer}';
  ASettings.IssuesBranchBase := 'trunk';
  ASettings.IssuesCommitPattern := '{kennung}: ';
  ASettings.TrackerLogin := False;
  SetIssueWindowOptions(ASettings);
  SetBlameOptions(ASettings);
  SetIssueMentionOptions(ASettings);
  SetIssueQueryOptions(ASettings, False);
  ASettings.IssuesDebugKnownErrors := False;
  ASettings.IssuesStatusState := False;
  ASettings.IssuesSprintOnStart := 'ALWAYS';
  ASettings.IssuesPreviewLinks := False;
  ASettings.IssuesWarnBlocked := False;
  ASettings.IssuesBoard := False;
  ASettings.IssuesBoardConfirmMove := False;
  ASettings.IssuesBoardOnlyMine := False;
  ASettings.IssuesIdeColors := False;
  ASettings.IssuesFlowMap := True;
  ASettings.IssuesFlowMapDays := 30;
  ASettings.IssuesFlowMapStuckDays := 3;
  ASettings.WelcomePageSprint := False;
  ASettings.WelcomePageVersions := False;
  ASettings.IssuesSprintBurndown := False;
  ASettings.IssuesSprintReport := False;
  ASettings.IssuesSprintCompare := False;
  ASettings.IssuesPaletteSearch := False;
  ASettings.IssuesPreviewDevelopment := False;
  ASettings.IssuesAiSummary := False;
  ASettings.IssuesAiSummaryMinComments := 3;
  ASettings.IssuesNotify := True;
  ASettings.IssuesNotifyIntervalMinutes := 5;
  ASettings.IssuesNotifyHistoryDays := 7;
  ASettings.IssuesNotifyScope := 'starred,mentioned';
  ASettings.IssuesAttach := False;
  ASettings.IssuesAttachLogFiles := '$(ProjectDir)\logs\*.log;C:\Temp\app.log';
  ASettings.IssuesAttachMaxImageWidth := 1280;
  ASettings.IssuesAttachRaiseProgram := False;
end;

/// <summary>Fenster Atlas-Issue: gespeicherte Werte gelesen.</summary>
procedure AssertIssueWindowLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsFalse(ALoaded.IssuesRights);
  Assert.IsFalse(ALoaded.IssuesPreview);
  Assert.IsFalse(ALoaded.IssuesPreviewIssueLinks);
  Assert.IsFalse(ALoaded.IssuesPreviewComments);
  Assert.IsFalse(ALoaded.IssuesCodeLinks);
  Assert.IsFalse(ALoaded.IssuesPreviewChecklists);
  Assert.IsFalse(ALoaded.IssuesChecklistTests);
  Assert.IsTrue(ALoaded.IssuesChecklistTestsAutoCheck);
  Assert.IsFalse(ALoaded.IssuesFinishCheck);
  Assert.IsFalse(ALoaded.IssuesFinishCheckTests);
  Assert.IsFalse(ALoaded.IssuesFinishCheckFindings);
  Assert.IsFalse(ALoaded.IssuesChecklistStatus);
  Assert.IsFalse(ALoaded.IssuesShareWithAssistants);
end;

/// <summary>Offene Issues zur Unit (#2139): gespeicherte Werte gelesen.</summary>
procedure AssertIssueMentionsLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsTrue(ALoaded.IssuesMentions);
  Assert.IsTrue(ALoaded.IssuesMentionsComments);
  Assert.AreEqual('line', ALoaded.IssuesMentionsMinimumKind, 'auf den bekannten Wert gebracht');
end;

/// <summary>Meine Issues: gespeicherte Werte gelesen.</summary>
procedure AssertIssuesLoaded(const ALoaded: TAtlasPluginSettings);
begin
  Assert.IsTrue(ALoaded.WelcomePageIssues);
  Assert.AreEqual('github', ALoaded.IssuesTracker);
  Assert.AreEqual('[{"name": "Bugs", "query": "label:bug"}]', ALoaded.IssuesQueries);
  Assert.IsFalse(ALoaded.IssuesQueryPicker);
  Assert.IsFalse(ALoaded.IssuesProjectPicker);
  Assert.AreEqual('*', ALoaded.IssuesWelcomeProject);
  Assert.IsFalse(ALoaded.IssuesAllProjects);
  Assert.IsFalse(ALoaded.IssuesAllTogether);
  Assert.AreEqual(8, ALoaded.IssuesAllProjectsPerGroup);
  Assert.IsFalse(ALoaded.IssuesSuggestPaths);
  Assert.IsFalse(ALoaded.IssuesCreate);
  Assert.IsFalse(ALoaded.IssuesCreateIncludeCode);
  Assert.IsFalse(ALoaded.IssuesCreateTemplates);
  Assert.IsFalse(ALoaded.IssuesCreateFromCrash);
  Assert.IsFalse(ALoaded.IssuesCreateBugCheck);
  Assert.IsFalse(ALoaded.IssuesCreateDuplicates);
  Assert.AreEqual('steps={code}', ALoaded.IssuesGitHubTemplateFields);
  Assert.AreEqual($4049, ALoaded.CreateIssueKey, 'Strg+I');
  Assert.AreEqual('remember', ALoaded.IssuesStart);
  Assert.AreEqual('issue/{nummer}', ALoaded.IssuesBranchPattern);
  Assert.AreEqual('trunk', ALoaded.IssuesBranchBase);
  Assert.AreEqual('{kennung}: ', ALoaded.IssuesCommitPattern);
  Assert.IsFalse(ALoaded.TrackerLogin);
  AssertIssueWindowLoaded(ALoaded);
  AssertBlameLoaded(ALoaded);
  AssertIssueMentionsLoaded(ALoaded);
  AssertIssueQueryOptions(ALoaded, False);
  Assert.IsFalse(ALoaded.IssuesPaletteSearch);
  Assert.IsFalse(ALoaded.IssuesDebugKnownErrors);
  Assert.IsFalse(ALoaded.IssuesStatusState);
  Assert.AreEqual('always', ALoaded.IssuesSprintOnStart, 'auf den bekannten Wert gebracht');
  Assert.IsFalse(ALoaded.IssuesPreviewLinks);
  Assert.IsFalse(ALoaded.IssuesWarnBlocked);
  Assert.IsFalse(ALoaded.IssuesBoard);
  Assert.IsFalse(ALoaded.IssuesBoardConfirmMove);
  Assert.IsFalse(ALoaded.IssuesBoardOnlyMine);
  Assert.IsFalse(ALoaded.IssuesIdeColors);
  Assert.IsTrue(ALoaded.IssuesFlowMap);
  Assert.AreEqual(30, ALoaded.IssuesFlowMapDays);
  Assert.AreEqual(3, ALoaded.IssuesFlowMapStuckDays);
  Assert.IsFalse(ALoaded.WelcomePageSprint);
  Assert.IsFalse(ALoaded.WelcomePageVersions);
  Assert.IsFalse(ALoaded.IssuesSprintBurndown);
  Assert.IsFalse(ALoaded.IssuesSprintReport);
  Assert.IsFalse(ALoaded.IssuesSprintCompare);
  Assert.IsFalse(ALoaded.IssuesPreviewDevelopment);
  Assert.IsFalse(ALoaded.IssuesAiSummary);
  Assert.AreEqual(3, ALoaded.IssuesAiSummaryMinComments);
  Assert.IsTrue(ALoaded.IssuesNotify);
  Assert.AreEqual(5, ALoaded.IssuesNotifyIntervalMinutes);
  Assert.AreEqual(7, ALoaded.IssuesNotifyHistoryDays);
  Assert.AreEqual('starred,mentioned', ALoaded.IssuesNotifyScope);
  Assert.IsFalse(ALoaded.IssuesAttach);
  Assert.AreEqual('$(ProjectDir)\logs\*.log;C:\Temp\app.log', ALoaded.IssuesAttachLogFiles);
  Assert.AreEqual(1280, ALoaded.IssuesAttachMaxImageWidth);
  Assert.IsFalse(ALoaded.IssuesAttachRaiseProgram);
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
  mSettings.IssuesAttachMaxImageWidth := 50;
  mSettings.Normalize;
  Assert.AreEqual(320, mSettings.IssuesAttachMaxImageWidth);
  mSettings.IssuesAttachMaxImageWidth := 100000;
  mSettings.Normalize;
  Assert.AreEqual(7680, mSettings.IssuesAttachMaxImageWidth);
end;
/// <summary>Vorgaben der Abgleich-Einstellungen für Issues.</summary>
procedure AssertIssuesSyncDefaults(const ASettings: TAtlasPluginSettings);
begin
  Assert.IsTrue(ASettings.IssuesSyncState, 'an: geschrieben wird trotzdem nur nach Senden bzw. Beginnen');
  Assert.AreEqual('State', ASettings.IssuesStateField);
  Assert.AreEqual('Assignee', ASettings.IssuesAssigneeField);
  Assert.AreEqual('', ASettings.IssuesStartState, 'Zustand beim Beginnen nicht ändern');
  Assert.IsFalse(ASettings.IssuesAssignOnStart);
  Assert.AreEqual('', ASettings.IssuesStartComment);
  Assert.AreEqual('', ASettings.IssuesEndStates);
  Assert.AreEqual('', ASettings.IssuesReviewStates);
  Assert.IsTrue(ASettings.IssuesReopened, '#2127: Vorgabe an');
  Assert.IsTrue(ASettings.IssuesReviewBuild, '#2126: Vorgabe an');
  Assert.AreEqual('Geprüft: {build}, {tests}.', ASettings.IssuesReviewComment);
  Assert.AreEqual('Erledigt in {branch}.\n{commits}', ASettings.IssuesEndComment);
  Assert.AreEqual('', ASettings.IssuesEndFields, 'ab Werk keine Felder beim Beenden');
  Assert.IsTrue(ASettings.IssuesEndTime, 'erfasste Zeit beim Beenden anbieten');
end;

procedure TAtlasIssueSettingsTests.IssuesSyncOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  AssertIssuesSyncDefaults(mSettings);
  // Normalisieren: Felder ohne Leerraum außen, leer = Vorgabe; Vorlagen einzeilig mit \n.
  mSettings.IssuesStateField := '  Status ';
  mSettings.IssuesAssigneeField := '';
  mSettings.IssuesStartState := ' In Arbeit ';
  mSettings.IssuesStartComment := 'Beginne {kennung}'#13#10'in {branch}';
  mSettings.IssuesEndStates := ' Zur Prüfung, Erledigt ';
  mSettings.IssuesReviewStates := ' Zur Prüfung ';
  mSettings.IssuesEndComment := StringOfChar('x', TAtlasPluginSettings.cMaxIssuesTemplate + 10);
  mSettings.IssuesReviewComment := 'Geprüft'#13#10'{build}';
  mSettings.Normalize;
  Assert.AreEqual('Geprüft\n{build}', mSettings.IssuesReviewComment, 'einzeilig mit \n');
  mSettings.IssuesEndFields := ' Behoben in Version, Ursache ';
  mSettings.Normalize;
  Assert.AreEqual('Behoben in Version, Ursache', mSettings.IssuesEndFields);
  Assert.AreEqual('Status', mSettings.IssuesStateField);
  Assert.AreEqual('Assignee', mSettings.IssuesAssigneeField, 'leer = Vorgabe');
  Assert.AreEqual('In Arbeit', mSettings.IssuesStartState);
  Assert.AreEqual('Beginne {kennung}\nin {branch}', mSettings.IssuesStartComment);
  Assert.AreEqual('Zur Prüfung, Erledigt', mSettings.IssuesEndStates);
  Assert.AreEqual('Zur Prüfung', mSettings.IssuesReviewStates);
  Assert.AreEqual(TAtlasPluginSettings.cMaxIssuesTemplate, Integer(Length(mSettings.IssuesEndComment)));
  // Speichern und Laden.
  mSettings.IssuesSyncState := False;
  mSettings.IssuesAssignOnStart := True;
  mSettings.IssuesEndComment := 'Fertig: {pr}';
  mSettings.IssuesEndTime := False;
  mSettings.IssuesReopened := False;
  mSettings.IssuesReviewBuild := False;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.IssuesSyncState);
  Assert.AreEqual('Status', mLoaded.IssuesStateField);
  Assert.AreEqual('Assignee', mLoaded.IssuesAssigneeField);
  Assert.AreEqual('In Arbeit', mLoaded.IssuesStartState);
  Assert.IsTrue(mLoaded.IssuesAssignOnStart);
  Assert.AreEqual('Beginne {kennung}\nin {branch}', mLoaded.IssuesStartComment);
  Assert.AreEqual('Zur Prüfung, Erledigt', mLoaded.IssuesEndStates);
  Assert.AreEqual('Zur Prüfung', mLoaded.IssuesReviewStates);
  Assert.IsFalse(mLoaded.IssuesReopened);
  Assert.IsFalse(mLoaded.IssuesReviewBuild);
  Assert.AreEqual('Geprüft\n{build}', mLoaded.IssuesReviewComment);
  Assert.AreEqual('Fertig: {pr}', mLoaded.IssuesEndComment);
  Assert.AreEqual('Behoben in Version, Ursache', mLoaded.IssuesEndFields);
  Assert.IsFalse(mLoaded.IssuesEndTime);
end;

procedure TAtlasIssueSettingsTests.IssuesGitHubStateOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #2134: Zustand bei GitHub im Projektfeld, ohne Projekt und ohne Aufnahme.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual(TAtlasPluginSettings.cIssuesGitHubStateProject, mSettings.IssuesGitHubStateTarget);
  Assert.AreEqual('', mSettings.IssuesGitHubProject);
  Assert.IsFalse(mSettings.IssuesGitHubAddToProject);
  mSettings.IssuesGitHubStateTarget := ' LABEL ';
  mSettings.IssuesGitHubProject := ' beispiel/4 ';
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cIssuesGitHubStateLabel, mSettings.IssuesGitHubStateTarget);
  Assert.AreEqual('beispiel/4', mSettings.IssuesGitHubProject);
  mSettings.IssuesGitHubStateTarget := 'beides';
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cIssuesGitHubStateProject, mSettings.IssuesGitHubStateTarget,
    'unbekannt = Vorgabe');
  mSettings.IssuesGitHubStateTarget := TAtlasPluginSettings.cIssuesGitHubStateLabel;
  mSettings.IssuesGitHubAddToProject := True;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual(TAtlasPluginSettings.cIssuesGitHubStateLabel, mLoaded.IssuesGitHubStateTarget);
  Assert.AreEqual('beispiel/4', mLoaded.IssuesGitHubProject);
  Assert.IsTrue(mLoaded.IssuesGitHubAddToProject);
end;

procedure TAtlasIssueSettingsTests.IssuesGitHubPullRequestOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  // #2136: Pull Request beim Beenden vorab angehakt, Ziel = Standard-Branch, kein Entwurf.
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.IssuesGitHubCreatePr);
  Assert.AreEqual('', mSettings.IssuesGitHubPrBase);
  Assert.AreEqual('{closes}\n\n{commits}', mSettings.IssuesGitHubPrBody);
  Assert.IsFalse(mSettings.IssuesGitHubPrDraft);
  mSettings.IssuesGitHubCreatePr := False;
  mSettings.IssuesGitHubPrBase := 'develop';
  mSettings.IssuesGitHubPrBody := '{closes}';
  mSettings.IssuesGitHubPrDraft := True;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.IssuesGitHubCreatePr);
  Assert.AreEqual('develop', mLoaded.IssuesGitHubPrBase);
  Assert.AreEqual('{closes}', mLoaded.IssuesGitHubPrBody);
  Assert.IsTrue(mLoaded.IssuesGitHubPrDraft);
end;
procedure TAtlasIssueSettingsTests.IssuesFinishCheckTimeout;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.AreEqual(TAtlasPluginSettings.cDefaultIssuesFinishCheckSeconds, mSettings.IssuesFinishCheckTimeoutSeconds);
  mSettings.IssuesFinishCheckTimeoutSeconds := 0;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMinIssuesFinishCheckSeconds, mSettings.IssuesFinishCheckTimeoutSeconds);
  mSettings.IssuesFinishCheckTimeoutSeconds := 500;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMaxIssuesFinishCheckSeconds, mSettings.IssuesFinishCheckTimeoutSeconds);
  mSettings.IssuesFinishCheckTimeoutSeconds := 45;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.AreEqual(45, mLoaded.IssuesFinishCheckTimeoutSeconds);
end;

procedure TAtlasIssueSettingsTests.IssuesTimeOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsFalse(mSettings.IssuesTimeTracking, 'ab Werk aus');
  Assert.AreEqual(10, mSettings.IssuesIdleMinutes);
  Assert.AreEqual(5, mSettings.IssuesTimeRounding);
  Assert.IsTrue(mSettings.IssuesTimeWeek, 'Reiter „Diese Woche“ (#2441) an');
  mSettings.IssuesIdleMinutes := 0;
  mSettings.IssuesTimeRounding := 500;
  mSettings.Normalize;
  Assert.AreEqual(TAtlasPluginSettings.cMinIssuesIdleMinutes, mSettings.IssuesIdleMinutes);
  Assert.AreEqual(TAtlasPluginSettings.cMaxIssuesTimeRounding, mSettings.IssuesTimeRounding);
  mSettings.IssuesTimeTracking := True;
  mSettings.IssuesIdleMinutes := 15;
  mSettings.IssuesTimeRounding := 15;
  mSettings.IssuesTimeWeek := False;
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.IssuesTimeTracking);
  Assert.AreEqual(15, mLoaded.IssuesIdleMinutes);
  Assert.AreEqual(15, mLoaded.IssuesTimeRounding);
  Assert.IsFalse(mLoaded.IssuesTimeWeek);
end;
procedure TAtlasIssueSettingsTests.IssuesCommentOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.IssuesCommentEditor, 'Kommentar-Editor ist vorgegeben an');
  Assert.AreEqual(TAtlasPluginSettings.cDefaultIssuesCommentSnippets, mSettings.IssuesCommentSnippets, 'zwei Vorgabe-Bausteine');
  // Normalisieren: leer = keine Bausteine, nicht die Vorgabe.
  mSettings.IssuesCommentSnippets := '   ';
  mSettings.Normalize;
  Assert.AreEqual('[]', mSettings.IssuesCommentSnippets);
  // Speichern und Laden.
  mSettings.IssuesCommentEditor := False;
  mSettings.IssuesCommentSnippets := '[{"name":"Danke","text":"Danke!"}]';
  mStore := TMemoryStore.Create;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.IssuesCommentEditor);
  Assert.AreEqual('[{"name":"Danke","text":"Danke!"}]', mLoaded.IssuesCommentSnippets);
end;

procedure TAtlasIssueSettingsTests.IssuesPreviewFieldOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.IssuesPreviewFields, 'Feldleiste (#2434) an');
  Assert.AreEqual('', mSettings.IssuesPreviewHiddenFields, 'ab Werk alle Felder zeigen');
  Assert.IsTrue(mSettings.IssuesPreviewHistory, 'Reiter „Verlauf“ (#2451) an');
  // Normalisieren: Leerraum außen und Steuerzeichen weg, die Feldnamen bleiben, wie sie dastehen.
  mSettings.IssuesPreviewHiddenFields := '  Geschätzter Aufwand,'#9'Behoben in  ';
  mSettings.Normalize;
  Assert.AreEqual('Geschätzter Aufwand, Behoben in', mSettings.IssuesPreviewHiddenFields);
  // Speichern und Laden; fehlt ein Wert in der Ablage, gilt die Vorgabe.
  mStore := TMemoryStore.Create;
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.IssuesPreviewFields);
  Assert.AreEqual('', mLoaded.IssuesPreviewHiddenFields);
  Assert.IsTrue(mLoaded.IssuesPreviewHistory);
  mSettings.IssuesPreviewFields := False;
  mSettings.IssuesPreviewHistory := False;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.IssuesPreviewFields);
  Assert.AreEqual('Geschätzter Aufwand, Behoben in', mLoaded.IssuesPreviewHiddenFields);
  Assert.IsFalse(mLoaded.IssuesPreviewHistory);
end;

procedure TAtlasIssueSettingsTests.IssuesTextFieldOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.IssuesPreviewTextFields, 'Textfelder zeigen');
  Assert.AreEqual('', mSettings.IssuesPreviewHiddenTextFields, 'ab Werk alle zeigen');
  Assert.AreEqual('Akzeptanzkriterien, Acceptance criteria', mSettings.IssuesAcceptanceFields);
  mSettings.IssuesPreviewTextFields := False;
  mSettings.IssuesPreviewHiddenTextFields := '  Notiz,'#9'Intern  ';
  mSettings.IssuesAcceptanceFields := ' Fertig wenn'#13#10;
  mSettings.Normalize;
  Assert.AreEqual('Notiz, Intern', mSettings.IssuesPreviewHiddenTextFields);
  Assert.AreEqual('Fertig wenn', mSettings.IssuesAcceptanceFields, 'kein Zeilenende im Namen');
  mStore := TMemoryStore.Create;
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.IssuesPreviewTextFields);
  Assert.AreEqual('Akzeptanzkriterien, Acceptance criteria', mLoaded.IssuesAcceptanceFields);
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.IssuesPreviewTextFields);
  Assert.AreEqual('Notiz, Intern', mLoaded.IssuesPreviewHiddenTextFields);
  Assert.AreEqual('Fertig wenn', mLoaded.IssuesAcceptanceFields);
  // Leer heißt: kein Feld ist ein Akzeptanzfeld.
  mSettings.IssuesAcceptanceFields := '';
  mSettings.Save(mStore);
  mLoaded.Load(mStore);
  Assert.AreEqual('', mLoaded.IssuesAcceptanceFields);
end;

procedure TAtlasIssueSettingsTests.IssuesAvatarAndReactionOptions;
var
  mSettings, mLoaded: TAtlasPluginSettings;
  mStore: IAtlasSettingsStore;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  Assert.IsTrue(mSettings.IssuesAvatars, 'Bilder der Personen (#2455) an');
  Assert.IsTrue(mSettings.IssuesReactions, 'Stimmen und Reaktionen (#2457) an');
  // Fehlt ein Wert in der Ablage, gilt die Vorgabe.
  mStore := TMemoryStore.Create;
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.IssuesAvatars);
  Assert.IsTrue(mLoaded.IssuesReactions);
  mSettings.IssuesAvatars := False;
  mSettings.Save(mStore);
  mLoaded := TAtlasPluginSettings.Defaults;
  mLoaded.Load(mStore);
  Assert.IsFalse(mLoaded.IssuesAvatars);
  Assert.IsTrue(mLoaded.IssuesReactions, 'unabhängig von den Bildern');
  mSettings.IssuesAvatars := True;
  mSettings.IssuesReactions := False;
  mSettings.Save(mStore);
  mLoaded.Load(mStore);
  Assert.IsTrue(mLoaded.IssuesAvatars);
  Assert.IsFalse(mLoaded.IssuesReactions);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueSettingsTests);

end.
