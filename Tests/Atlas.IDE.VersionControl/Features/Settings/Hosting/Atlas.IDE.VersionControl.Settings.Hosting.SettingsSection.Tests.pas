/// <summary>Seite der Versionsverwaltung als Abschnitt des Moduls (#1905).</summary>
unit Atlas.IDE.VersionControl.Settings.Hosting.SettingsSection.Tests;

// Seite der Versionsverwaltung als Abschnitt des Moduls (#1905).

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Seite der Versionsverwaltung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasSettingsPageVcsTests = class
  public
    /// <summary>#1285: Seite Versionsverwaltung als eigener Bereich: Art, Programmpfade mit Fundort ohne
    /// Prozess, „Prüfen“ im Hintergrund, Zeitlimit, aktuelles Projekt beim ersten Zeigen und Links.</summary>
    [Test]
    procedure VcsPageLocatesChecksAndShowsProject;
    /// <summary>#1285: Texte für Fundort, Prüfergebnis und aktuelles Projekt.</summary>
    [Test]
    procedure VcsTexts;
    /// <summary>#1286: Tabelle Projekte der Versionsverwaltung: Zeile aus der .atlas schreibgeschützt, überdeckte
    /// persönliche Zeile markiert, „Aktuelles Projekt“ mit erkannter Art, Ordner über OnTrackerBrowse, Hauptbranch
    /// ohne Leerraum, Entfernen, Speichern nach vcs.projects.</summary>
    [Test]
    procedure VcsProjectsTable;
    /// <summary>#1287: Tabelle „Server“: Zeile je Ordner aus aktuellem Projekt und Tabelle Projekte, Zustand aus
    /// der Sitzung, „Prüfen“ und „Alle prüfen“ über OnVcsServerCheck, „Anmelden …“ nur bei „Anmeldung nötig“.
    /// </summary>
    [Test]
    procedure VcsServersTable;
  end;

implementation

uses
  Atlas.IDE.Base.Settings.Hosting.Page.Tree,
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.IDE.VersionControl.Framework.Projects.Mappings,
  Atlas.IDE.Base.Settings.Hosting.Page,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.ToolCheck,
  System.Generics.Collections,
  Vcl.Forms,
  Vcl.ComCtrls,
  Atlas.IDE.Base.Settings.Hosting.Marks,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Settings,
  Atlas.IDE.VersionControl.Branching.Hosting.Settings,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Settings,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Settings,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Settings,
  Atlas.IDE.VersionControl.Shell.Settings,
  Atlas.IDE.VersionControl.Settings.Hosting.Texts,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.VersionControl.Settings.Contract.Tables,
  Atlas.IDE.VersionControl.Settings.Providers.Tables,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport,
  Atlas.IDE.VersionControl.Settings.Hosting.Kind,
  Atlas.IDE.VersionControl.Settings.Hosting.Project,
  Atlas.IDE.VersionControl.Settings.Hosting.Projects,
  Atlas.IDE.VersionControl.Settings.Hosting.Servers,
  Atlas.IDE.VersionControl.Settings.Hosting.Tools,
  Atlas.IDE.VersionControl.Settings.Hosting.SettingsSection,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Settings,
  Atlas.Plugin.Registration.Contract;

var
  /// <summary>Abschnitt der laufenden Seite; NewPage legt ihn an, FreePage gibt ihn frei.</summary>
  GSection: TAtlasVcsSettingsSection;
  GSectionRef: IAtlasSettingsSection;
  GRegistration: IAtlasRegistration;

/// <summary>Neuer Abschnitt, bei der Registry angemeldet, und eine Seite mit Fenster auf AHost.</summary>
function NewPage(AHost: TForm): TAtlasSettingsPage;
begin
  GSection := TAtlasVcsSettingsSection.Create(TAtlasVcsSettingsTables.Create as IAtlasVcsSettingsTables);
  GSectionRef := TAtlasSettingsSectionAdapter.Create('atlas.vcs', GSection);
  GRegistration := ProvideSection(GSectionRef);
  Result := TAtlasSettingsPage.Create(AHost);
  Result.Parent := AHost;
end;

/// <summary>Abschnitt abmelden und freigeben (nach dem Freigeben der Seite).</summary>
procedure FreePage;
begin
  if GRegistration <> nil then
  begin
    GRegistration.Revoke;
  end;
  GRegistration := nil;
  GSection := nil;
  GSectionRef := nil;
end;

/// <summary>Knoten des Bereichs im Baum, dessen Reiter ASheet ist; nil ohne.</summary>
function AreaNodeOf(APage: TAtlasSettingsPage; ASheet: TTabSheet): TTreeNode;
var
  mNode: TTreeNode;
begin
  for mNode in TopLevelNodes(APage) do
  begin
    APage.Navigation.OnChange(APage.Navigation, mNode);
    if APage.Pages.ActivePage = ASheet then
    begin
      Exit(mNode);
    end;
  end;
  Result := nil;
end;

{ TAtlasSettingsPageVcsTests }

type
  /// <summary>Hält fest, was die Seite „Versionsverwaltung“ über ihre Ereignisse angefragt hat.</summary>
  TVcsPageProbe = class
  public
    FLocated: string;
    FCheckedKind: TAtlasVcsKind;
    FCheckedPath: string;
    FProjectCalls: Integer;
  end;

/// <summary>Werkzeugpfad lokalisieren: leer = bekannter Ordner, sonst fehlt die angegebene Datei.</summary>
function LocateVcsTool(const APath: string): TAtlasVcsToolLocation;
begin
  Result := TAtlasVcsToolLocation.Empty;
  Result.Configured := APath;
  if APath = '' then
  begin
    Result.Executable := 'C:\Program Files\Git\cmd\git.exe';
    Result.Source := TAtlasVcsToolSource.KnownDir;
  end
  else
  begin
    Result.Source := TAtlasVcsToolSource.ConfiguredMissing;
  end;
end;
/// <summary>Hängt die Ereignisse der Seite an AProbe.</summary>
procedure WireVcsPage(AProbe: TVcsPageProbe);
begin
  AProbe.FCheckedKind := TAtlasVcsKind.None;
  GSection.Tools.OnVcsLocate :=
    function(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation
    begin
      AProbe.FLocated := APath;
      Result := LocateVcsTool(APath);
    end;
  GSection.Tools.OnVcsCheck :=
    procedure(AKind: TAtlasVcsKind; const APath: string)
    begin
      AProbe.FCheckedKind := AKind;
      AProbe.FCheckedPath := APath;
    end;
  GSection.Project.OnVcsProject :=
    procedure
    begin
      Inc(AProbe.FProjectCalls);
    end;
end;
/// <summary>Schalter zu „Änderungen prüfen“ (#2585) im Hauptbereich, beide ab Werk aus.</summary>
procedure AssertCheckChangesControls(APage: TAtlasSettingsPage; AVcs: TTabSheet);
begin
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsCheckChangesBeforeCommit')));
  Assert.IsFalse(CheckOf(APage, 'VcsCheckChangesBeforeCommit').Checked);
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsCheckChangesChangedLinesOnly')));
  Assert.IsFalse(CheckOf(APage, 'VcsCheckChangesChangedLinesOnly').Checked);
end;
/// <summary>Steuerelemente der Seite: Lage im Baum und geladene Werte (#1285, #1288, #1290–#1292).</summary>
procedure AssertVcsPageControls(APage: TAtlasSettingsPage; AVcs: TTabSheet);
begin
  AssertCheckChangesControls(APage, AVcs);
  Assert.AreSame(AVcs, SheetOf(GSection.Tools.VcsPath(TAtlasVcsKind.Git)));
  Assert.AreSame(AVcs, SheetOf(GSection.Tools.VcsPath(TAtlasVcsKind.Svn)));
  Assert.AreSame(AVcs, SheetOf(EditOf(APage, 'VcsTimeoutSeconds')));
  // #2587: Commit-Dialog füllen, ab Werk aus.
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsCommitMessageFillDialog')));
  Assert.IsFalse(CheckOf(APage, 'VcsCommitMessageFillDialog').Checked);
  // #2589: Fenster „Atlas-Commits aufteilen“, experimentell, ab Werk aus.
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsCommitSplit')));
  Assert.IsFalse(CheckOf(APage, 'VcsCommitSplit').Checked);
  // #2055: Fenster „Atlas-Vergleich“ und sein Filter, ab Werk an.
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsStructuredDiff')));
  Assert.IsTrue(CheckOf(APage, 'VcsStructuredDiff').Checked);
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsStructuredDiffHideMoved')));
  Assert.IsTrue(CheckOf(APage, 'VcsStructuredDiffHideMoved').Checked);
  Assert.AreSame(AVcs, SheetOf(GSection.Project.VcsProjectInfo));
  Assert.AreEqual(2, GSection.Kind.VcsProviderChoice.Choice, 'svn');
  Assert.AreEqual('D:\Tools\svn.exe', GSection.Tools.VcsPath(TAtlasVcsKind.Svn).Text);
  Assert.AreEqual('45', EditOf(APage, 'VcsTimeoutSeconds').Text);
  // #3954: Betrachter „Atlas (Struktur)“.
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsStructureView')));
  Assert.IsTrue(CheckOf(APage, 'VcsStructureView').Checked);
  // #1288: Dialog „Branch anlegen“ bei „Beginnen“, Unterknoten vcs.branches (Schema).
  Assert.AreSame(APage.NodeSheet('vcs.branches'), SheetOf(CheckOf(APage, 'VcsBranchConfirm')));
  Assert.IsTrue(CheckOf(APage, 'VcsBranchConfirm').Checked);
  // #3855: Leiste über erzeugten Dateien im Hauptbereich.
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsGeneratedFiles')));
  Assert.IsTrue(CheckOf(APage, 'VcsGeneratedFiles').Checked);
  // #2586: Fenster „Atlas-Branches“ auf derselben Seite.
  Assert.AreSame(APage.NodeSheet('vcs.branches'), SheetOf(CheckOf(APage, 'VcsBranchesShow')));
  Assert.IsTrue(CheckOf(APage, 'VcsBranchesShow').Checked);
  // #1290: SVN-Gruppe auf derselben Seite, Vorgaben aus den Einstellungen.
  Assert.AreSame(APage.NodeSheet('vcs.branches'), SheetOf(EditOf(APage, 'VcsBranchSvnLocation')));
  Assert.AreSame(APage.NodeSheet('vcs.branches'), SheetOf(EditOf(APage, 'VcsBranchSvnMessage')));
  Assert.AreEqual('{projektwurzel}/branches/{name}', EditOf(APage, 'VcsBranchSvnLocation').Text);
  Assert.AreEqual(0, GSection.Branch.VcsBranchSvnSource.Choice, 'head');
  Assert.AreEqual(0, GSection.Branch.VcsBranchSvnAfter.Choice, 'switch');
  Assert.AreEqual('..\{projekt}-{kennung}', EditOf(APage, 'VcsBranchSvnCheckoutFolder').Text);
  // #1291: Gruppe „Externals“ auf derselben Seite, Regeln als Zeilen; ungültige Zeile mit Hinweis.
  Assert.AreSame(APage.NodeSheet('vcs.externals'), SheetOf(GSection.Branch.VcsExternalsRules));
  Assert.AreEqual(0, GSection.Branch.VcsExternalsOnBranch.Choice, 'pin');
  Assert.AreEqual(0, GSection.Branch.VcsExternalsSuggest.Choice, 'modified');
  Assert.AreEqual('', GSection.Branch.VcsExternalsRules.Text);
  GSection.Branch.VcsExternalsRules.Text := '^/Packages/Basis = fragen';
  GSection.Branch.VcsExternalsRules.OnChange(GSection.Branch.VcsExternalsRules);
  Assert.Contains(GSection.Branch.VcsExternalsRulesError.Caption, '^/Packages/Basis = fragen');
  GSection.Branch.VcsExternalsRules.Text := '^/Packages/Basis = keep';
  GSection.Branch.VcsExternalsRules.OnChange(GSection.Branch.VcsExternalsRules);
  Assert.AreEqual('', GSection.Branch.VcsExternalsRulesError.Caption);
  // #1292: Arbeitskopien und Aktualisieren auf derselben Seite.
  Assert.AreSame(APage.NodeSheet('vcs.externals'), SheetOf(CheckOf(APage, 'VcsExternalsShow')));
  Assert.IsTrue(CheckOf(APage, 'VcsExternalsShow').Checked);
  Assert.AreEqual(0, GSection.Branch.VcsExternalsUpdate.Choice, 'with');
  // #3637: Merge-Risiken in der Gruppe „Git“ der Branches.
  Assert.AreSame(APage.NodeSheet('vcs.branches'), SheetOf(CheckOf(APage, 'VcsMergeRisks')));
  Assert.IsTrue(CheckOf(APage, 'VcsMergeRisks').Checked);
  // #4005: Gruppe „Lokaler Verlauf“ auf der Hauptseite.
  Assert.AreSame(AVcs, SheetOf(CheckOf(APage, 'VcsLocalHistory')));
  Assert.IsTrue(CheckOf(APage, 'VcsLocalHistory').Checked);
  Assert.AreEqual('7', EditOf(APage, 'VcsLocalHistoryDays').Text);
  Assert.AreEqual('500', EditOf(APage, 'VcsLocalHistoryMaxMB').Text);
  Assert.AreEqual('', EditOf(APage, 'VcsLocalHistoryExclude').Text);
  // #1892: Unterpunkt „Merge-Konflikte“.
  Assert.AreSame(APage.NodeSheet('vcs.conflicts'), SheetOf(CheckOf(APage, 'VcsConflictsEnabled')));
  Assert.AreSame(APage.NodeSheet('vcs.conflicts'), SheetOf(GSection.Conflicts.MarkResolved));
  Assert.IsTrue(CheckOf(APage, 'VcsConflictsEnabled').Checked);
  Assert.IsTrue(CheckOf(APage, 'VcsConflictsBlockBuild').Checked);
  Assert.AreEqual(0, GSection.Conflicts.MarkResolved.Choice, 'ask');
end;
/// <summary>Pfad ändern prüft nur die Datei; „Prüfen“ fragt im Hintergrund und sperrt den Knopf bis zum
/// Ergebnis.</summary>
procedure AssertVcsToolChecks(AProbe: TVcsPageProbe);
var
  mCheck: TAtlasVcsToolCheck;
begin
  GSection.Tools.VcsPath(TAtlasVcsKind.Git).Text := 'X:\fehlt\git.exe';
  GSection.Tools.VcsPath(TAtlasVcsKind.Git).OnChange(GSection.Tools.VcsPath(TAtlasVcsKind.Git));
  Assert.AreEqual('X:\fehlt\git.exe', AProbe.FLocated);
  Assert.Contains(GSection.Tools.VcsState(TAtlasVcsKind.Git).Caption, 'X:\fehlt\git.exe');
  Assert.AreEqual<TAtlasVcsKind>(TAtlasVcsKind.None, AProbe.FCheckedKind, 'Prüfen erst auf Klick');
  GSection.Tools.VcsPath(TAtlasVcsKind.Git).Text := '';
  GSection.Tools.VcsPath(TAtlasVcsKind.Git).OnChange(GSection.Tools.VcsPath(TAtlasVcsKind.Git));
  Assert.Contains(GSection.Tools.VcsState(TAtlasVcsKind.Git).Caption, 'C:\Program Files\Git\cmd\git.exe');
  GSection.Tools.VcsCheckButton(TAtlasVcsKind.Svn).Click;
  Assert.AreEqual<TAtlasVcsKind>(TAtlasVcsKind.Svn, AProbe.FCheckedKind);
  Assert.AreEqual('D:\Tools\svn.exe', AProbe.FCheckedPath);
  Assert.IsFalse(GSection.Tools.VcsCheckButton(TAtlasVcsKind.Svn).Enabled);
  mCheck := TAtlasVcsToolChecks.Missing(TAtlasVcsKind.Svn, TAtlasVcsToolLocation.Empty);
  mCheck.State := TAtlasVcsToolState.Found;
  mCheck.Version := 'svn 1.14.3';
  mCheck.Location.Executable := 'D:\Tools\svn.exe';
  mCheck.Location.Source := TAtlasVcsToolSource.Configured;
  GSection.Tools.VcsCheckDone(mCheck);
  Assert.IsTrue(GSection.Tools.VcsCheckButton(TAtlasVcsKind.Svn).Enabled);
  Assert.Contains(GSection.Tools.VcsState(TAtlasVcsKind.Svn).Caption, 'svn 1.14.3');
end;
/// <summary>Aktuelles Projekt: einmal beim ersten Zeigen der Seite; Links auf die steuernden Seiten.</summary>
procedure AssertVcsProjectAndLinks(APage: TAtlasSettingsPage; AProbe: TVcsPageProbe; AVcsNode, AOther: TTreeNode);
var
  mVcs: TTabSheet;
  mState: TAtlasVcsProjectState;
begin
  mVcs := SheetOf(GSection.Kind.VcsProviderChoice);
  APage.Navigation.OnChange(APage.Navigation, AOther);
  GSection.Project.CheckShown;
  Assert.AreEqual(0, AProbe.FProjectCalls, 'anderer Reiter: keine Abfrage');
  APage.Navigation.OnChange(APage.Navigation, AVcsNode);
  Assert.AreSame(mVcs, APage.Pages.ActivePage);
  GSection.Project.CheckShown;
  Assert.AreEqual(1, AProbe.FProjectCalls);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProjectQuerying),
    GSection.Project.VcsProjectInfo.Caption);
  APage.Navigation.OnChange(APage.Navigation, AOther);
  APage.Navigation.OnChange(APage.Navigation, AVcsNode);
  GSection.Project.CheckShown;
  Assert.AreEqual(1, AProbe.FProjectCalls, 'nur einmal je Öffnen');
  mState := TAtlasVcsProjectState.Empty;
  mState.ProjectFile := 'C:\Projekte\Kasse\Kasse.dproj';
  mState.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  GSection.Project.VcsProjectDone(mState);
  Assert.Contains(GSection.Project.VcsProjectInfo.Caption, 'Kasse.dproj');
  // Ohne die Module Willkommensseite und Tracker keine Links auf ihre Seiten (#1456).
  Assert.IsFalse(GSection.Kind.VcsLinkWelcome.Visible, 'Willkommensseite fehlt');
  Assert.IsFalse(GSection.Kind.VcsLinkIssues.Visible, 'Tracker fehlt');
  GSection.Kind.VcsLinkWelcome.Click;
  Assert.AreSame(mVcs, APage.Pages.ActivePage, 'ohne Ziel bleibt die Seite');
  GSection.Kind.VcsLinkEditor.Click;
  Assert.AreNotSame(mVcs, APage.Pages.ActivePage, 'Editor-Seite mit Git-Rand');
end;
/// <summary>Alle Werte der Seite ändern.</summary>
procedure EditVcsPage(APage: TAtlasSettingsPage);
begin
  GSection.Kind.VcsProviderChoice.Choice := 1;
  GSection.Tools.VcsPath(TAtlasVcsKind.Git).Text := '  D:\Git\git.exe ';
  EditOf(APage, 'VcsTimeoutSeconds').Text := '120';
  CheckOf(APage, 'VcsStructureView').Checked := False;
  CheckOf(APage, 'VcsBranchConfirm').Checked := False;
  CheckOf(APage, 'VcsGeneratedFiles').Checked := False;
  CheckOf(APage, 'VcsBranchesShow').Checked := False;
  CheckOf(APage, 'VcsCommitMessageFillDialog').Checked := True;
  CheckOf(APage, 'VcsCheckChangesBeforeCommit').Checked := True;
  CheckOf(APage, 'VcsCheckChangesChangedLinesOnly').Checked := True;
  CheckOf(APage, 'VcsCommitSplit').Checked := True;
  CheckOf(APage, 'VcsStructuredDiff').Checked := False;
  CheckOf(APage, 'VcsStructuredDiffHideMoved').Checked := False;
  EditOf(APage, 'VcsBranchSvnLocation').Text := '^/branches/{kennung}';
  GSection.Branch.VcsBranchSvnSource.Choice := 1;
  GSection.Branch.VcsBranchSvnAfter.Choice := 1;
  EditOf(APage, 'VcsBranchSvnCheckoutFolder').Text := 'D:\Branches\{name}';
  EditOf(APage, 'VcsBranchSvnMessage').Text := 'Neu: {kennung}';
  GSection.Branch.VcsExternalsOnBranch.Choice := 2;
  GSection.Branch.VcsExternalsSuggest.Choice := 2;
  CheckOf(APage, 'VcsExternalsShow').Checked := False;
  GSection.Branch.VcsExternalsUpdate.Choice := 1;
  CheckOf(APage, 'VcsMergeRisks').Checked := False;
  CheckOf(APage, 'VcsLocalHistory').Checked := False;
  EditOf(APage, 'VcsLocalHistoryDays').Text := '30';
  EditOf(APage, 'VcsLocalHistoryMaxMB').Text := '1000';
  EditOf(APage, 'VcsLocalHistoryExclude').Text := ' *.rc ';
  CheckOf(APage, 'VcsConflictsBlockBuild').Checked := False;
  GSection.Conflicts.MarkResolved.Choice := 2;
end;
/// <summary>Speichern; eine ungültige Regelzeile lässt die bisherigen Regeln stehen.</summary>
procedure AssertVcsPageSaved(APage: TAtlasSettingsPage; var ASaved: TAtlasPluginSettings);
begin
  APage.SaveTo(ASaved);
  Assert.IsFalse(ASaved.VcsExternalsShow);
  Assert.AreEqual('without', ASaved.VcsExternalsUpdate);
  Assert.IsTrue(TAtlasConflictsSettings.From(ASaved).VcsConflictsEnabled);
  Assert.IsFalse(TAtlasConflictsSettings.From(ASaved).VcsConflictsBlockBuild);
  Assert.AreEqual('always', TAtlasConflictsSettings.From(ASaved).VcsConflictsMarkResolved);
  Assert.AreEqual('ask', TAtlasBranchingSettings.From(ASaved).VcsExternalsOnBranch);
  Assert.AreEqual('always', TAtlasBranchingSettings.From(ASaved).VcsExternalsSuggestBranch);
  // FPC schreibt JSON mit Leerzeichen nach ':' und ',', Delphi ohne: ohne Leerzeichen vergleichen.
  Assert.AreEqual('[{"source":"^/Packages/Basis","onBranch":"keep"}]',
    TAtlasBranchingSettings.From(ASaved).VcsExternalsRules.Replace(' ', ''));
  GSection.Branch.VcsExternalsRules.Text := '^/Packages/Basis = keep'#13#10'kaputt';
  APage.SaveTo(ASaved);
  Assert.AreEqual('[{"source":"^/Packages/Basis","onBranch":"keep"}]',
    TAtlasBranchingSettings.From(ASaved).VcsExternalsRules.Replace(' ', ''));
  APage.LoadFrom(ASaved);
  Assert.AreEqual('^/Packages/Basis = keep', GSection.Branch.VcsExternalsRules.Text);
  Assert.AreEqual(2, GSection.Branch.VcsExternalsOnBranch.Choice);
  APage.SaveTo(ASaved);
  Assert.IsFalse(ASaved.VcsBranchConfirm);
  Assert.IsFalse(TAtlasVersionControlShellSettings.From(ASaved).VcsMergeRisks);
  Assert.IsFalse(TAtlasVersionControlShellSettings.From(ASaved).VcsLocalHistory);
  Assert.AreEqual(30, TAtlasVersionControlShellSettings.From(ASaved).VcsLocalHistoryDays);
  Assert.AreEqual(1000, TAtlasVersionControlShellSettings.From(ASaved).VcsLocalHistoryMaxMB);
  Assert.AreEqual('*.rc', TAtlasVersionControlShellSettings.From(ASaved).VcsLocalHistoryExclude);
  Assert.IsFalse(TAtlasGeneratedFilesSettings.From(ASaved).VcsGeneratedFiles);
  Assert.IsFalse(TAtlasBranchOverviewSettings.From(ASaved).VcsBranchesShow);
  Assert.IsTrue(TAtlasVersionControlShellSettings.From(ASaved).VcsCommitMessageFillDialog);
  Assert.IsTrue(TAtlasVersionControlShellSettings.From(ASaved).VcsCheckChangesBeforeCommit);
  Assert.IsTrue(TAtlasVersionControlShellSettings.From(ASaved).VcsCheckChangesChangedLinesOnly);
  Assert.IsTrue(TAtlasCommitSplitSettings.From(ASaved).VcsCommitSplit);
  Assert.IsFalse(TAtlasUnitCompareSettings.From(ASaved).VcsStructuredDiff);
  Assert.IsFalse(TAtlasUnitCompareSettings.From(ASaved).VcsStructuredDiffHideMoved);
  Assert.AreEqual('^/branches/{kennung}', TAtlasBranchingSettings.From(ASaved).VcsBranchSvnLocation);
  Assert.AreEqual('workingCopy', TAtlasBranchingSettings.From(ASaved).VcsBranchSvnSource);
  Assert.AreEqual('checkout', TAtlasBranchingSettings.From(ASaved).VcsBranchSvnAfter);
  Assert.AreEqual('D:\Branches\{name}', TAtlasBranchingSettings.From(ASaved).VcsBranchSvnCheckoutFolder);
  Assert.AreEqual('Neu: {kennung}', TAtlasBranchingSettings.From(ASaved).VcsBranchSvnMessage);
  Assert.AreEqual('git', ASaved.VcsProvider);
  Assert.AreEqual('D:\Git\git.exe', ASaved.VcsGitPath);
  Assert.AreEqual('D:\Tools\svn.exe', ASaved.VcsSvnPath);
  Assert.AreEqual(120, ASaved.VcsTimeoutSeconds);
  Assert.IsFalse(TAtlasVersionControlShellSettings.From(ASaved).VcsStructureView);
end;
procedure TAtlasSettingsPageVcsTests.VcsPageLocatesChecksAndShowsProject;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mVcsNode: TTreeNode;
  mVcs: TTabSheet;
  mSettings, mSaved: TAtlasPluginSettings;
  mProbe: TVcsPageProbe;
begin
  TAtlasSettingsPageTree.ForgetTreeState;
  mProbe := TVcsPageProbe.Create;
  mHost := TForm.CreateNew(nil);
  try
    mPage := NewPage(mHost);
    mPage.HandleNeeded;
    WireVcsPage(mProbe);
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.VcsProvider := 'svn';
    mSettings.VcsSvnPath := 'D:\Tools\svn.exe';
    mSettings.VcsTimeoutSeconds := 45;
    mPage.LoadFrom(mSettings);
    mVcs := SheetOf(GSection.Kind.VcsProviderChoice);
    Assert.IsNotNull(mVcs);
    mVcsNode := AreaNodeOf(mPage, mVcs);
    Assert.IsNotNull(mVcsNode, 'eigener Bereich');
    // Mit Punkt: svn, Pfad und Zeitlimit weichen von der Vorgabe ab.
    Assert.IsTrue(mVcsNode.Text.StartsWith(TAtlasSettingsMarks.cDot), mVcsNode.Text);
    AssertVcsPageControls(mPage, mVcs);
    Assert.AreEqual(0, mProbe.FProjectCalls, 'kein Prozess ohne CheckShown');
    AssertVcsToolChecks(mProbe);
    AssertVcsProjectAndLinks(mPage, mProbe, mVcsNode, TopLevelNodes(mPage)[0]);
    EditVcsPage(mPage);
    mSaved := mSettings;
    AssertVcsPageSaved(mPage, mSaved);
  finally
    mHost.Free;
    FreePage;
    mProbe.Free;
  end;
end;
/// <summary>Texte zu Fundort und Prüfung des Werkzeugs.</summary>
procedure AssertVcsToolTexts;
var
  mLocation: TAtlasVcsToolLocation;
  mCheck: TAtlasVcsToolCheck;
  mText: string;
begin
  mLocation := TAtlasVcsToolLocation.Empty;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsToolMissing),
    TAtlasSettingsVcsToolsPart.VcsLocationText(mLocation));
  mLocation.Source := TAtlasVcsToolSource.ConfiguredMissing;
  mLocation.Configured := 'X:\git.exe';
  Assert.Contains(TAtlasSettingsVcsToolsPart.VcsLocationText(mLocation), 'X:\git.exe');
  mLocation.Source := TAtlasVcsToolSource.Path;
  mLocation.Executable := 'C:\Git\cmd\git.exe';
  mText := TAtlasSettingsVcsToolsPart.VcsLocationText(mLocation);
  Assert.Contains(mText, 'C:\Git\cmd\git.exe');
  Assert.Contains(mText, TAtlasSettingsVcsToolsPart.VcsSourceText(TAtlasVcsToolSource.Path));
  mCheck := TAtlasVcsToolChecks.Missing(TAtlasVcsKind.Git, mLocation);
  mCheck.State := TAtlasVcsToolState.StartFailed;
  mCheck.ExitCode := 128;
  Assert.Contains(TAtlasSettingsVcsToolsPart.VcsCheckText(mCheck), '128');
  mCheck.State := TAtlasVcsToolState.NoAnswer;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsToolNoAnswer),
    TAtlasSettingsVcsToolsPart.VcsCheckText(mCheck));
  mCheck.State := TAtlasVcsToolState.Found;
  mCheck.Version := 'git version 2.47.1';
  mText := TAtlasSettingsVcsToolsPart.VcsCheckText(mCheck);
  Assert.Contains(mText, 'git version 2.47.1');
  Assert.Contains(mText, 'C:\Git\cmd\git.exe');
end;
/// <summary>#1287: Zustände der Tabelle „Server“.</summary>
procedure AssertVcsServerTexts;
var
  mServer: TAtlasVcsServerCheck;
begin
  // #1287: Zustände der Tabelle „Server“.
  mServer := TAtlasVcsServerCheck.Empty;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerUnknown),
    TAtlasSettingsVcsServersPart.VcsServerStateText(mServer, False));
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerChecking),
    TAtlasSettingsVcsServersPart.VcsServerStateText(mServer, True));
  mServer.State := TAtlasVcsServerState.Reachable;
  mServer.CheckedAt := EncodeTime(14, 5, 0, 0);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsServerReachable, ['14:05']),
    TAtlasSettingsVcsServersPart.VcsServerStateText(mServer, False));
  mServer.State := TAtlasVcsServerState.LoginNeeded;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerLoginNeeded),
    TAtlasSettingsVcsServersPart.VcsServerStateText(mServer, False));
  mServer.State := TAtlasVcsServerState.Unreachable;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerUnreachable),
    TAtlasSettingsVcsServersPart.VcsServerStateText(mServer, False));
  // #3410: Ordner ohne Arbeitskopie (übergeordneter Ordner einer Zeile) ist kein fehlender Server.
  mServer.State := TAtlasVcsServerState.NoServer;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerNoWorkingCopy),
    TAtlasSettingsVcsServersPart.VcsServerStateText(mServer, False));
  mServer.Kind := TAtlasVcsKind.Svn;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerNoServer),
    TAtlasSettingsVcsServersPart.VcsServerStateText(mServer, False));
  mServer.State := TAtlasVcsServerState.ToolMissing;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerToolMissing),
    TAtlasSettingsVcsServersPart.VcsServerStateText(mServer, False));
end;
procedure TAtlasSettingsPageVcsTests.VcsTexts;
var
  mState: TAtlasVcsProjectState;
  mText: string;
begin
  AssertVcsToolTexts;
  mState := TAtlasVcsProjectState.Empty;
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProjectNone),
    TAtlasSettingsVcsProjectPart.VcsProjectText(mState));
  mState.ProjectFile := 'C:\Projekte\Kasse\Kasse.dproj';
  mState.Outcome := TAtlasVcsOutcome.Ok;
  mState.WorkingCopy.Kind := TAtlasVcsKind.Git;
  mState.WorkingCopy.Root := 'C:\Projekte\Kasse';
  mState.Head.Branch := 'feature/42-kasse';
  mState.Head.Revision := '1979e3d795214220705682d5b0b63c8f3b7e66d7';
  mState.Head.Upstream := 'origin/feature/42-kasse';
  mText := TAtlasSettingsVcsProjectPart.VcsProjectText(mState);
  Assert.Contains(mText, 'Kasse.dproj');
  Assert.Contains(mText, 'C:\Projekte\Kasse');
  Assert.Contains(mText, 'feature/42-kasse');
  Assert.Contains(mText, 'origin/feature/42-kasse');
  Assert.Contains(mText, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsSourceSetting),
    'Herkunft der Art');
  mState.Source := TAtlasVcsProviderSource.Project;
  mState.SourceMatch := 'C:\Projekte\Kasse\Kasse.groupproj';
  Assert.Contains(TAtlasSettingsVcsProjectPart.VcsProjectText(mState), 'Kasse.groupproj');
  // #1286: Hauptbranch aus Zeile oder .atlas.
  Assert.DoesNotContain(TAtlasSettingsVcsProjectPart.VcsProjectText(mState),
    TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectMainBranch, ['develop']));
  mState.MainBranch := 'develop';
  Assert.Contains(TAtlasSettingsVcsProjectPart.VcsProjectText(mState),
    TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectMainBranch, ['develop']));
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProviderSvn),
    TAtlasSettingsVcsPart.VcsProviderCaption('SVN'));
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProviderAuto),
    TAtlasSettingsVcsPart.VcsProviderCaption(''));
  AssertVcsServerTexts;
end;
/// <summary>Kontext: Projekt und Gruppe Kasse, eine Zeile aus der .atlas.</summary>
procedure WireKasseTeamContext;
begin
  GSection.Projects.OnVcsContext :=
    function: TAtlasVcsProjectContext
    begin
      Result := TAtlasVcsProjectContext.Empty;
      Result.ProjectFile := 'C:\Projekte\Kasse\Kasse.dproj';
      Result.GroupFile := 'C:\Projekte\Kasse\Kasse.groupproj';
      Result.Team := [TAtlasVcsProjects.TeamMapping('C:\Projekte\Kasse\Kasse.dproj', '', 'develop')];
    end;
end;
/// <summary>Persönliche Zeile vor der aus der .atlas; diese nur ansehen.</summary>
procedure AssertVcsProjectRows(AList: TListView);
begin
  // Persönliche Zeile vor der aus der .atlas; die .atlas gewinnt für Kasse.
  Assert.AreEqual(2, Integer(AList.Items.Count));
  Assert.AreEqual('C:\Projekte', AList.Items[0].Caption);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProviderSvn),
    AList.Items[0].SubItems[0]);
  Assert.AreEqual('trunk', AList.Items[0].SubItems[1]);
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectCovered), AList.Items[0].SubItems[2]);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProviderAuto),
    AList.Items[1].SubItems[0]);
  Assert.AreEqual('develop', AList.Items[1].SubItems[1]);
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectTeam), AList.Items[1].SubItems[2]);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProjectsCoveredHint),
    GSection.Projects.VcsProjectNote.Caption);
  Assert.IsTrue(GSection.Projects.VcsProjectMatch.Enabled);
  // Zeile aus der .atlas: nur ansehen.
  AList.Items[1].Selected := True;
  Assert.IsFalse(GSection.Projects.VcsProjectMatch.Enabled);
  Assert.IsFalse(GSection.Projects.VcsProjectProvider.Enabled);
  Assert.IsFalse(GSection.Projects.VcsProjectRemove.Enabled);
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectReadOnly),
    GSection.Projects.VcsProjectNote.Caption);
end;
/// <summary>Aktuelles Projekt übernehmen, Hauptbranch prüfen, doppelten Pfad abweisen.</summary>
procedure EditVcsProjectRows(AList: TListView);
var
  mState: TAtlasVcsProjectState;
begin
  // „Aktuelles Projekt“: die geöffnete Gruppe, Art aus der letzten Abfrage.
  mState := TAtlasVcsProjectState.Empty;
  mState.ProjectFile := 'C:\Projekte\Kasse\Kasse.dproj';
  mState.Outcome := TAtlasVcsOutcome.Ok;
  mState.WorkingCopy.Kind := TAtlasVcsKind.Svn;
  GSection.Project.VcsProjectDone(mState);
  GSection.ProjectAdd.AddCurrentButton.Click;
  Assert.AreEqual(2, Integer(Length(GSection.Projects.VcsProjects)));
  Assert.AreEqual('C:\Projekte\Kasse\Kasse.groupproj', GSection.Projects.VcsProjects[1].Match);
  Assert.AreEqual('svn', GSection.Projects.VcsProjects[1].Provider);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProjectsGuess),
    AList.Items[1].SubItems[1]);
  // Hauptbranch: Leerraum wird abgewiesen.
  GSection.Projects.VcsProjectMainBranch.Text := 'release 1';
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProjectsBranchInvalid),
    GSection.Projects.VcsProjectNote.Caption);
  Assert.AreEqual('', GSection.Projects.VcsProjects[1].MainBranch);
  GSection.Projects.VcsProjectMainBranch.Text := 'branches/develop';
  Assert.AreEqual('branches/develop', GSection.Projects.VcsProjects[1].MainBranch);
  Assert.AreEqual('branches/develop', AList.Items[1].SubItems[1]);
  // Derselbe Pfad zweimal wird nicht übernommen.
  GSection.Projects.VcsProjectMatch.Text := 'c:\projekte';
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectMatchTaken),
    GSection.Projects.VcsProjectNote.Caption);
  Assert.AreEqual('C:\Projekte\Kasse\Kasse.groupproj', GSection.Projects.VcsProjects[1].Match);
end;
/// <summary>Nur persönliche Zeilen landen in vcs.projects.</summary>
procedure AssertVcsProjectsSaved(APage: TAtlasSettingsPage; const ASettings: TAtlasPluginSettings);
var
  mSaved: TAtlasPluginSettings;
  mMappings: TArray<TAtlasVcsProjectMapping>;
begin
  mSaved := ASettings;
  APage.SaveTo(mSaved);
  mMappings := TAtlasVcsProjects.Read(mSaved.VcsProjects);
  Assert.AreEqual(2, Integer(Length(mMappings)), mSaved.VcsProjects);
  Assert.AreEqual('C:\Projekte\Kasse\Kasse.groupproj', mMappings[0].Match);
  Assert.AreEqual('branches/develop', mMappings[0].MainBranch);
  Assert.AreEqual('git', mMappings[1].Provider);
  Assert.IsFalse(mSaved.VcsProjects.Contains('Kasse.dproj'), 'Zeile aus der .atlas bleibt dort');
end;
procedure TAtlasSettingsPageVcsTests.VcsProjectsTable;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings: TAtlasPluginSettings;
  mList: TListView;
  mBrowsed: string;
begin
  mBrowsed := '';
  mHost := TForm.CreateNew(nil);
  try
    mPage := NewPage(mHost);
    mPage.HandleNeeded;
    WireKasseTeamContext;
    GSection.ProjectAdd.OnBrowseProject :=
      function(AFolder: Boolean; out APath: string): Boolean
      begin
        mBrowsed := BoolToStr(AFolder, True);
        APath := 'C:\Projekte\Kasse\Pakete\Basis';
        Result := True;
      end;
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.VcsProjects := '[{"match": "C:\\Projekte", "provider": "svn", "mainBranch": "trunk"}]';
    mPage.LoadFrom(mSettings);
    mList := GSection.Projects.VcsProjectList;
    AssertVcsProjectRows(mList);
    EditVcsProjectRows(mList);
    // Paketordner aus SVN-Externals über die Ordnerauswahl, dann Art Git.
    GSection.ProjectAdd.AddMenu.Items[1].Click;
    Assert.AreEqual('True', mBrowsed);
    Assert.AreEqual(3, Integer(Length(GSection.Projects.VcsProjects)));
    Assert.AreEqual('C:\Projekte\Kasse\Pakete\Basis', GSection.Projects.VcsProjects[2].Match);
    Assert.AreEqual('auto', GSection.Projects.VcsProjects[2].Provider);
    // Zuweisen löst kein OnChange aus (wie bei der Auswahl mit der Maus erst über das Ereignis).
    GSection.Projects.VcsProjectProvider.Choice := 1;
    GSection.Projects.VcsProjectProvider.OnChange(GSection.Projects.VcsProjectProvider);
    Assert.AreEqual('git', GSection.Projects.VcsProjects[2].Provider);
    Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProviderGit),
      mList.Items[2].SubItems[0]);
    // Entfernen, dann speichern: nur persönliche Zeilen landen in vcs.projects.
    mList.Items[0].Selected := True;
    GSection.Projects.VcsProjectRemove.Click;
    Assert.AreEqual(2, Integer(Length(GSection.Projects.VcsProjects)));
    AssertVcsProjectsSaved(mPage, mSettings);
  finally
    mHost.Free;
    FreePage;
  end;
  mBrowsed := '';
end;
/// <summary>Projekt und Gruppe teilen den Ordner: eine Zeile; dazu der Paketordner (SVN-Externals).</summary>
procedure AssertVcsServerRows(AList: TListView);
begin
  // Aktuelles Projekt und Gruppe teilen den Ordner: eine Zeile; dazu der Paketordner (SVN-Externals).
  Assert.AreEqual(2, Integer(AList.Items.Count));
  Assert.AreEqual('Kasse.groupproj', AList.Items[0].Caption);
  Assert.AreEqual('–', AList.Items[0].SubItems[0]);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerUnknown),
    AList.Items[0].SubItems[1]);
  Assert.AreEqual('Basis', AList.Items[1].Caption);
  Assert.AreEqual('https://svn.firma.local/basis', AList.Items[1].SubItems[0]);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsServerReachable, ['09:30']),
    AList.Items[1].SubItems[1]);
end;
/// <summary>Prüfergebnis: Git-Server von Kasse verlangt eine Anmeldung.</summary>
function KasseLoginNeeded: TAtlasVcsServerCheck;
begin
  Result := TAtlasVcsServerCheck.Empty;
  Result.Kind := TAtlasVcsKind.Git;
  Result.Root := 'C:\Projekte\Kasse';
  Result.Remote := 'origin';
  Result.Url := 'https://git.firma.local/kasse.git';
  Result.State := TAtlasVcsServerState.LoginNeeded;
end;
/// <summary>Nach der Anmeldung wartet die Zeile auf die neue Prüfung und wird erreichbar.</summary>
procedure AssertVcsLoginRechecked(AList: TListView; const ACheck: TAtlasVcsServerCheck);
var
  mCheck: TAtlasVcsServerCheck;
begin
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerLoginOpen),
    GSection.Servers.VcsServerNote.Caption);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerChecking),
    AList.Items[0].SubItems[1]);
  mCheck := ACheck;
  mCheck.State := TAtlasVcsServerState.Reachable;
  mCheck.CheckedAt := EncodeTime(10, 0, 0, 0);
  GSection.Servers.VcsServerDone('C:\Projekte\Kasse', mCheck);
  Assert.AreEqual(TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsServerReachable, ['10:00']),
    AList.Items[0].SubItems[1]);
  Assert.IsFalse(GSection.Servers.VcsServerLogin.Enabled);
end;

type
  /// <summary>Hält fest, welche Ordner die Tabelle „Server“ prüfen und anmelden ließ.</summary>
  TVcsServerProbe = class
  public
    FChecked: TArray<string>;
    FLogins: TArray<string>;
  end;

/// <summary>Kontext Kasse, bekannter Zustand des Paketordners, Prüfen und Anmelden über AProbe.</summary>
procedure WireVcsServers(AProbe: TVcsServerProbe);
begin
  GSection.Projects.OnVcsContext :=
    function: TAtlasVcsProjectContext
    begin
      Result := TAtlasVcsProjectContext.Empty;
      Result.ProjectFile := 'C:\Projekte\Kasse\Kasse.dproj';
      Result.GroupFile := 'C:\Projekte\Kasse\Kasse.groupproj';
    end;
  GSection.Servers.OnVcsServerState :=
    function(AFolder: string): TAtlasVcsServerCheck
    begin
      Result := TAtlasVcsServerCheck.Empty;
      // Aus der Sitzung: das Paket war schon erreichbar.
      if SameText(AFolder, 'C:\Projekte\Pakete\Basis') then
      begin
        Result.Kind := TAtlasVcsKind.Svn;
        Result.Url := 'https://svn.firma.local/basis';
        Result.State := TAtlasVcsServerState.Reachable;
        Result.CheckedAt := EncodeTime(9, 30, 0, 0);
      end;
    end;
  GSection.Servers.OnVcsServerCheck :=
    procedure(const AFolder: string)
    begin
      AProbe.FChecked := AProbe.FChecked + [AFolder];
    end;
  GSection.Servers.OnVcsServerLogin :=
    function(const AFolder: string; const ACheck: TAtlasVcsServerCheck): Boolean
    begin
      AProbe.FLogins := AProbe.FLogins + [AFolder + '|' + ACheck.Remote];
      Result := True;
    end;
end;
procedure TAtlasSettingsPageVcsTests.VcsServersTable;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mSettings: TAtlasPluginSettings;
  mList: TListView;
  mCheck: TAtlasVcsServerCheck;
  mProbe: TVcsServerProbe;
begin
  mProbe := TVcsServerProbe.Create;
  mHost := TForm.CreateNew(nil);
  try
    mPage := NewPage(mHost);
    mPage.HandleNeeded;
    WireVcsServers(mProbe);
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.VcsProjects := '[{"match": "C:\\Projekte\\Kasse\\Kasse.groupproj", "provider": "svn"},' +
      ' {"match": "C:\\Projekte\\Pakete\\Basis", "provider": "svn"}]';
    mPage.LoadFrom(mSettings);
    mList := GSection.Servers.VcsServerList;
    AssertVcsServerRows(mList);
    Assert.AreEqual(0, Integer(Length(mProbe.FChecked)), 'ohne Klick kein Netzzugriff');
    Assert.IsFalse(GSection.Servers.VcsServerLogin.Enabled);
    // Prüfen der gewählten Zeile.
    GSection.Servers.VcsServerCheck.Click;
    Assert.AreEqual(1, Integer(Length(mProbe.FChecked)));
    Assert.AreEqual('C:\Projekte\Kasse', mProbe.FChecked[0]);
    Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerChecking),
      mList.Items[0].SubItems[1]);
    Assert.IsFalse(GSection.Servers.VcsServerCheck.Enabled, 'läuft schon');
    mCheck := KasseLoginNeeded;
    GSection.Servers.VcsServerDone('c:\projekte\kasse', mCheck);
    Assert.AreEqual('origin · git.firma.local', mList.Items[0].SubItems[0]);
    Assert.AreEqual(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerLoginNeeded),
      mList.Items[0].SubItems[1]);
    Assert.IsTrue(GSection.Servers.VcsServerLogin.Enabled, 'Anmelden bei „Anmeldung nötig“');
    // „Anmelden …“: Konsole offen, die Zeile wartet auf die neue Prüfung.
    GSection.Servers.VcsServerLogin.Click;
    Assert.AreEqual(1, Integer(Length(mProbe.FLogins)));
    Assert.AreEqual('C:\Projekte\Kasse|origin', mProbe.FLogins[0]);
    AssertVcsLoginRechecked(mList, mCheck);
    // „Alle prüfen“.
    mProbe.FChecked := nil;
    GSection.Servers.VcsServerCheckAll.Click;
    Assert.AreEqual(2, Integer(Length(mProbe.FChecked)));
    Assert.AreEqual('C:\Projekte\Pakete\Basis', mProbe.FChecked[1]);
    // „prüfen …“ der Willkommensseite für einen Ordner ohne Zeile: Zeile kommt dazu und wird geprüft.
    mProbe.FChecked := nil;
    GSection.Servers.RevealVcsServer('C:\Projekte\Lager\');
    Assert.AreEqual(3, Integer(mList.Items.Count));
    Assert.AreEqual('Lager', mList.Items[2].Caption);
    Assert.AreEqual(1, Integer(Length(mProbe.FChecked)));
    Assert.AreEqual('C:\Projekte\Lager', mProbe.FChecked[0]);
  finally
    mHost.Free;
    FreePage;
    mProbe.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsPageVcsTests);

end.
