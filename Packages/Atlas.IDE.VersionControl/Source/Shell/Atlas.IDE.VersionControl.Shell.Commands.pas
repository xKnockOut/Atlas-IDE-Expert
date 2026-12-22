/// <summary>Befehle und Menüeinträge des Moduls Versionsverwaltung: „Branch anlegen …“, „Branches anzeigen“,
/// „Arbeitskopien“, „Commit-Nachricht vorschlagen“, „Änderungen in Commits aufteilen“ und „Mit HEAD vergleichen (nach
/// Methoden)“, Sprung und Liste zu Merge-Konflikten.</summary>
/// <remarks>
/// Befehle des Moduls Versionsverwaltung (#1905): „Branch anlegen …“ (#1288,
/// Atlas.CreateBranch, immer mit Dialog), „Branches anzeigen“ (#2586, Atlas.Branches, sichtbar mit
/// vcs.branches.show; auch im Atlas-Menü und unter Ansicht › Atlas), „Arbeitskopien“ (#1292, Atlas.WorkingCopies,
/// sichtbar mit vcs.externals.show), „Commit-Nachricht vorschlagen“ und „… mit KI-Assistent verfeinern …“ (#2587,
/// Atlas.CommitMessage, Atlas.CommitMessageRefine, letzterer nur mit KI-Anbieter; auch im Atlas-Menü) sowie
/// „Änderungen in Commits aufteilen“ (#2589, Atlas.CommitSplit, sichtbar mit vcs.commitSplit; auch im Atlas-Menü und
/// unter Ansicht › Atlas) für die Arbeitskopie des aktiven Projekts, dazu „Nächster Merge-Konflikt“
/// (Atlas.NextConflict) und „Merge-Konflikte …“ (Atlas.MergeConflicts, #1892), sichtbar mit vcs.conflicts.enabled. „Mit
/// HEAD vergleichen (nach Methoden)“ (#2055, Atlas.CompareUnit, sichtbar mit vcs.structuredDiff; auch im Atlas-Menü)
/// gilt der Unit im Editor, das Fenster dazu (Atlas.UnitCompare) steht unter Ansicht › Atlas. Base fragt die Befehle
/// bei jedem Öffnen der Palette bzw. des Menüs (IAtlasCommandSource, IAtlasMenuSource); nach dem Abmelden des Moduls
/// erreicht sie nichts mehr (Regel 3).</remarks>
unit Atlas.IDE.VersionControl.Shell.Commands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasVcsCommands = class(TInterfacedObject, IAtlasCommandSource, IAtlasMenuSource)
  public const
    cCreateBranch = 'Atlas.CreateBranch';
    cWorkingCopies = 'Atlas.WorkingCopies';
    cBranches = 'Atlas.Branches';
    cCommitMessage = 'Atlas.CommitMessage';
    cCommitRefine = 'Atlas.CommitMessageRefine';
    cCommitSplit = 'Atlas.CommitSplit';
    cCompareUnit = 'Atlas.CompareUnit';
    cCompareWindow = 'Atlas.UnitCompare';
    /// <summary>Kennung des Befehls „Nächster Merge-Konflikt“.</summary>
    cNextConflict = 'Atlas.NextConflict';
    /// <summary>Kennung des Befehls „Merge-Konflikte …“.</summary>
    cMergeConflicts = 'Atlas.MergeConflicts';
  public
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.Shell.Texts,
  Atlas.IDE.VersionControl.Branching.Hosting.Texts,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Flow,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Flow,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Texts,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Markers,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.ToolsApi.Files.Service;

/// <summary>Projektdatei des aktiven Projekts mit Versionsverwaltung; '' ohne, dann die Meldung ANoVcs.</summary>
function VcsProject(const ANoVcs: string): string;
begin
  Result := TAtlasIdeProjectSummaries.ProjectFileOf(TAtlasIdeFiles.ActiveProjectFile);
  if Result = '' then
  begin
    TAtlasIdeVcs.Report(ANoVcs);
  end;
end;

/// <summary>Zusammenfassung des Projekts nach einer Änderung der Arbeitskopie neu lesen.</summary>
function RefreshSummary(const AProject: string): TProc;
var
  mProject: string;
begin
  mProject := AProject;
  Result :=
    procedure
    begin
      if TAtlasIdeProjectSummaries.Current <> nil then
      begin
        TAtlasIdeProjectSummaries.Current.Refresh(mProject);
      end;
    end;
end;

procedure CreateBranch;
var
  mProject: string;
begin
  mProject := VcsProject(TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchNoVcs));
  if mProject <> '' then
  begin
    TAtlasIdeVcs.Dialogs.CreateBranchFor(mProject, RefreshSummary(mProject));
  end;
end;

procedure ShowWorkingCopies;
var
  mProject: string;
begin
  mProject := VcsProject(
    TAtlasVcsWorkingCopiesTexts.Text(TAtlasVcsWorkingCopiesTextId.VcsWorkingCopiesNoVcs));
  if mProject <> '' then
  begin
    TAtlasIdeVcs.Dialogs.ShowWorkingCopies(mProject, RefreshSummary(mProject));
  end;
end;

procedure ShowBranches;
begin
  TAtlasIdeBranchOverview.ShowWindow;
end;

procedure SuggestCommitMessage;
begin
  TAtlasIdeCommitMessage.Suggest;
end;

procedure RefineCommitMessage;
begin
  TAtlasIdeCommitMessage.Refine;
end;

procedure SplitChanges;
begin
  TAtlasIdeCommitSplit.ShowWindow;
end;

function SplitVisible: Boolean;
begin
  Result := TAtlasIdeCommitSplit.Enabled;
end;

procedure CompareUnit;
begin
  TAtlasIdeUnitCompare.CompareActive;
end;

procedure ShowCompare;
begin
  TAtlasIdeUnitCompare.ShowWindow;
end;

function CompareVisible: Boolean;
begin
  Result := TAtlasIdeUnitCompare.Enabled;
end;

/// <summary>Verfeinern nur mit eingerichtetem KI-Anbieter.</summary>
function RefineVisible: Boolean;
begin
  Result := TAtlasIdeCommitMessage.CanRefine;
end;

function BranchesVisible: Boolean;
begin
  Result := TAtlasIdeBranchOverview.Enabled;
end;

function Guarded(const AProc: TProc): TProc;
var
  mProc: TProc;
begin
  mProc := AProc;
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Palette, mProc);
    end;
end;

function WorkingCopiesVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.VcsExternalsShow;
end;

/// <summary>Zum nächsten Konfliktblock.</summary>
procedure GoToNextConflict;
begin
  TAtlasIdeConflicts.GoToNext;
end;

/// <summary>Liste der Dateien mit Konflikt zeigen.</summary>
procedure ShowConflicts;
begin
  TAtlasIdeConflicts.ShowList;
end;

/// <summary>Sind die Befehle zu Merge-Konflikten sichtbar?</summary>
function ConflictsVisible: Boolean;
begin
  Result := TAtlasIdeConflicts.Enabled;
end;

function Command(const AId: string; ACaption: TAtlasVcsShellTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasVcsShellTexts.Text(ACaption);
  Result.Run := ARun;
  Result.Visible := AVisible;
end;

/// <summary>Befehl AId unter Ansicht › Atlas mit der Beschriftung ACaption.</summary>
function ViewMenuEntry(const AId: string; ACaption: TAtlasVcsShellTextId): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := AId;
  Result.Place := TAtlasMenuPlace.ViewMenu;
  Result.Caption := TAtlasVcsShellTexts.Text(ACaption);
end;

/// <summary>Befehl AId im Atlas-Menü, Abschnitt des Moduls.</summary>
function AtlasMenuEntry(const AId: string): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := AId;
  Result.Place := TAtlasMenuPlace.AtlasMenu;
  Result.Section := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.ModuleName);
end;

{ TAtlasVcsCommands }

function TAtlasVcsCommands.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    Command(cCreateBranch, TAtlasVcsShellTextId.VcsBranchCommand, Guarded(CreateBranch), nil),
    Command(cWorkingCopies, TAtlasVcsShellTextId.VcsWorkingCopiesCommand, Guarded(ShowWorkingCopies),
      WorkingCopiesVisible),
    Command(cBranches, TAtlasVcsShellTextId.VcsBranchesCommand, Guarded(ShowBranches), BranchesVisible),
    Command(cCommitMessage, TAtlasVcsShellTextId.VcsCommitMessageCommand, Guarded(SuggestCommitMessage), nil),
    Command(cCommitRefine, TAtlasVcsShellTextId.VcsCommitRefineCommand, Guarded(RefineCommitMessage),
      RefineVisible),
    Command(cCommitSplit, TAtlasVcsShellTextId.VcsCommitSplitCommand, Guarded(SplitChanges), SplitVisible),
    Command(cCompareUnit, TAtlasVcsShellTextId.VcsCompareCommand, Guarded(CompareUnit), CompareVisible),
    Command(cCompareWindow, TAtlasVcsShellTextId.SettingsVcsCompareTitle, Guarded(ShowCompare), CompareVisible),
    Command(cNextConflict, TAtlasVcsShellTextId.VcsNextConflictCommand, Guarded(GoToNextConflict), ConflictsVisible),
    Command(cMergeConflicts, TAtlasVcsShellTextId.VcsConflictFilesCommand, Guarded(ShowConflicts), ConflictsVisible)];
end;

function TAtlasVcsCommands.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := [AtlasMenuEntry(cBranches), AtlasMenuEntry(cCommitMessage), AtlasMenuEntry(cCommitRefine),
    AtlasMenuEntry(cCommitSplit), AtlasMenuEntry(cCompareUnit),
    ViewMenuEntry(cBranches, TAtlasVcsShellTextId.SettingsVcsBranchTitle),
    ViewMenuEntry(cCommitSplit, TAtlasVcsShellTextId.SettingsVcsCommitSplitTitle),
    ViewMenuEntry(cCompareWindow, TAtlasVcsShellTextId.SettingsVcsCompareTitle)];
end;

end.
