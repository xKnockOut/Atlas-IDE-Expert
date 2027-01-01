/// <summary>Befehle des Moduls Versionsverwaltung: Branch anlegen, Branches, Arbeitskopien, Änderungen prüfen,
/// Commit-Nachricht, Commits aufteilen, Unit nach Methoden vergleichen, Formular vergleichen, Vergleichsbasis wählen,
/// geänderte Blöcke aufklappen, zurücksetzen, stagen und beiseitelegen, lokaler Verlauf mit Marke, Sitzungen je
/// Branch, Merge-Risiken, Sprung und Liste zu Merge-Konflikten, mit ihren Menüeinträgen.</summary>
/// <remarks>
/// Befehle des Moduls Versionsverwaltung (#1905): „Branch anlegen …“ (#1288,
/// Atlas.CreateBranch, immer mit Dialog), „Branches anzeigen“ (#2586, Atlas.Branches, sichtbar mit vcs.branches.show;
/// auch im Atlas-Menü und unter Ansicht › Atlas) und „Arbeitskopien“ (#1292, Atlas.WorkingCopies, sichtbar mit
/// vcs.externals.show) für die Arbeitskopie des aktiven Projekts, ebenso „Commit-Nachricht vorschlagen“ und „… mit
/// KI-Assistent verfeinern …“ (#2587, Atlas.CommitMessage, Atlas.CommitMessageRefine, letzterer nur mit KI-Anbieter;
/// auch im Atlas-Menü) sowie „Änderungen in Commits aufteilen“ (#2589, Atlas.CommitSplit, sichtbar mit vcs.commitSplit;
/// auch im Atlas-Menü und unter Ansicht › Atlas). „Änderungen prüfen“ (#2585, Atlas.CheckChanges) gilt der Arbeitskopie
/// des aktiven Projekts und steht auch im Atlas-Menü; im Kontextmenü der Projektverwaltung gilt er dem gewählten
/// Projekt. „Mit HEAD vergleichen (nach Methoden)“ (#2055, Atlas.CompareUnit,
/// sichtbar mit vcs.structuredDiff; auch im Atlas-Menü) gilt der Unit im Editor, das Fenster dazu (Atlas.UnitCompare)
/// steht unter Ansicht › Atlas. „Formular vergleichen …“ (#2583, Atlas.CompareForm) zeigt das Fenster
/// „Atlas-Formularvergleich“; der Befehl steht auch im Atlas-Menü, unter Ansicht › Atlas und im Kontextmenü des
/// Editors, dort nur in Units mit Formular und in Formulardateien. „Änderungsmarken vergleichen mit …“
/// (#898, Atlas.LineChangesBase, sichtbar mit editor.gitGutter) nennt die jetzige Vergleichsbasis und fragt nach einer
/// anderen; im Kontextmenü des Editors steht er, wenn die Datei Änderungsmarken hat. Für den Block an der Cursorzeile
/// gibt es „Inline-Diff“ (Atlas.InlineDiff, mit editor.gitInlineDiff), „Block zurücksetzen“ (Atlas.RevertChange) und
/// „Block stagen“ (Atlas.StageChange, mit editor.gitStageHunks; alle #898). „Block beiseitelegen“
/// (Atlas.ShelveChange) und „Beiseitegelegte Blöcke“ (Atlas.ShelvedChanges, beide #898) gibt es mit
/// editor.shelveHunks; „Lokalen Verlauf anzeigen“ (#4005, Atlas.LocalHistory; auch im Atlas-Menü und unter Ansicht ›
/// Atlas) bleibt auch bei abgeschaltetem Verlauf sichtbar, das Fenster nennt dann den Grund; „Sitzung des Branchs
/// speichern“ und „… wiederherstellen“ (Atlas.SaveBranchSession, Atlas.RestoreBranchSession, #513) gibt es, solange
/// vcs.sessionPerBranch nicht off ist. „Nächster Merge-Konflikt“
/// (Atlas.NextConflict) und „Merge-Konflikte …“ (Atlas.MergeConflicts, #1892) sind mit vcs.conflicts.enabled sichtbar,
/// „Merge-Risiken prüfen“ (Atlas.CheckMergeRisks, #3637) mit vcs.mergeRisks; „Hauptbranch zusammenführen“
/// (Atlas.MergeMainBranch) prüft damit vorher. „Marke setzen …“ (Atlas.LocalHistoryMark, #4005) setzt eine eigene Marke
/// im lokalen Verlauf, sichtbar mit vcs.localHistory; auch im Atlas-Menü.
/// Base fragt Befehle und Einträge bei jedem Öffnen der Palette bzw. des Menüs (IAtlasCommandSource,
/// IAtlasMenuSource der Modulklasse); nach dem Abmelden des Moduls erreicht sie nichts mehr (Regel 3).
/// </remarks>
unit Atlas.IDE.VersionControl.Shell.Commands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Befehle und Menüeinträge des Moduls Versionsverwaltung.</summary>
  TAtlasVcsCommands = class
  public const
    cCreateBranch = 'Atlas.CreateBranch';
    cWorkingCopies = 'Atlas.WorkingCopies';
    cBranches = 'Atlas.Branches';
    /// <summary>Kennung des Befehls „Änderungen prüfen“.</summary>
    cCheckChanges = 'Atlas.CheckChanges';
    cCommitMessage = 'Atlas.CommitMessage';
    cCommitRefine = 'Atlas.CommitMessageRefine';
    cCommitSplit = 'Atlas.CommitSplit';
    cCompareUnit = 'Atlas.CompareUnit';
    cCompareWindow = 'Atlas.UnitCompare';
    /// <summary>Kennung des Befehls „Merge-Risiken prüfen“.</summary>
    cCheckMergeRisks = 'Atlas.CheckMergeRisks';
    /// <summary>Kennung des Befehls „Hauptbranch zusammenführen“.</summary>
    cMergeMainBranch = 'Atlas.MergeMainBranch';
    cCompareForm = 'Atlas.CompareForm';
    cLineBase = 'Atlas.LineChangesBase';
    cInlineDiff = 'Atlas.InlineDiff';
    cRevert = 'Atlas.RevertChange';
    cStage = 'Atlas.StageChange';
    cShelve = 'Atlas.ShelveChange';
    cShelf = 'Atlas.ShelvedChanges';
    /// <summary>Kennung des Befehls „Lokalen Verlauf anzeigen“.</summary>
    cLocalHistory = 'Atlas.LocalHistory';
    cSaveSession = 'Atlas.SaveBranchSession';
    cRestoreSession = 'Atlas.RestoreBranchSession';
    /// <summary>Kennung des Befehls „Nächster Merge-Konflikt“.</summary>
    cNextConflict = 'Atlas.NextConflict';
    /// <summary>Kennung des Befehls „Merge-Konflikte …“.</summary>
    cMergeConflicts = 'Atlas.MergeConflicts';
    /// <summary>Kennung des Befehls „Marke setzen …“.</summary>
    cLocalHistoryMark = 'Atlas.LocalHistoryMark';
  public
    /// <summary>Befehle für die Palette.</summary>
    class function Commands: TArray<TAtlasModuleCommand>; static;
    /// <summary>Einträge der Menüs.</summary>
    class function MenuEntries: TArray<TAtlasMenuEntry>; static;
  end;

implementation

uses
  Atlas.Plugin.Commands.ProjectSelection,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Shell.BranchOverview,
  Atlas.IDE.VersionControl.Shell.ChangesCheck,
  Atlas.IDE.VersionControl.Shell.Commits,
  Atlas.IDE.VersionControl.Shell.EditorFeatures,
  Atlas.IDE.VersionControl.Shell.FormCompare,
  Atlas.IDE.VersionControl.Shell.LineComparison,
  Atlas.IDE.VersionControl.Shell.LocalHistory,
  Atlas.IDE.VersionControl.Shell.LocalHistoryWindow,
  Atlas.IDE.VersionControl.Shell.MergeRisks,
  Atlas.IDE.VersionControl.Shell.Sessions,
  Atlas.IDE.VersionControl.Shell.Settings,
  Atlas.IDE.VersionControl.Shell.Shelf,
  Atlas.IDE.VersionControl.Shell.Texts,
  Atlas.IDE.VersionControl.Shell.UnitCompare,
  Atlas.IDE.VersionControl.Branching.Hosting.Texts,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Flow,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Flow,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Texts,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Texts,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Actions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Markers,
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

/// <summary>„Branch anlegen …“ für das aktive Projekt.</summary>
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

/// <summary>„Arbeitskopien“ für das aktive Projekt.</summary>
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
  TAtlasVcsShellBranchOverview.ShowWindow;
end;

/// <summary>„Änderungen prüfen“ für die Arbeitskopie des in der Projektverwaltung gewählten, sonst des aktiven
/// Projekts; ohne Projekt meldet das der Ablauf.</summary>
procedure CheckChanges;
var
  mProject: string;
begin
  mProject := TAtlasProjectMenuContext.Current.ProjectFile;
  if mProject = '' then
  begin
    mProject := TAtlasIdeFiles.ActiveProjectFile;
  end;
  TAtlasVcsShellChangesCheck.Check(TAtlasIdeProjectSummaries.ProjectFileOf(mProject));
end;

procedure SuggestCommitMessage;
begin
  TAtlasVcsShellCommits.SuggestMessage;
end;

procedure RefineCommitMessage;
begin
  TAtlasVcsShellCommits.RefineMessage;
end;

procedure SplitChanges;
begin
  TAtlasVcsShellCommits.ShowSplit;
end;

function SplitVisible: Boolean;
begin
  Result := TAtlasIdeCommitSplit.Enabled;
end;

procedure CompareUnit;
begin
  TAtlasVcsShellUnitCompare.CompareActive;
end;

procedure ShowCompare;
begin
  TAtlasVcsShellUnitCompare.ShowWindow;
end;

function CompareVisible: Boolean;
begin
  Result := TAtlasIdeUnitCompare.Enabled;
end;

procedure ShowLocalHistory;
begin
  TAtlasVcsShellLocalHistoryWindow.ShowWindow;
end;

function LocalHistoryWindowVisible: Boolean;
begin
  Result := TAtlasVcsShellLocalHistoryWindow.Enabled;
end;

/// <summary>Verfeinern nur mit eingerichtetem KI-Anbieter.</summary>
function RefineVisible: Boolean;
begin
  Result := TAtlasVcsShellCommits.CanRefine;
end;

function BranchesVisible: Boolean;
begin
  Result := TAtlasIdeBranchOverview.Enabled;
end;

/// <summary>Projekt für die Merge-Risiken; '' mit Meldung, wenn es keins gibt.</summary>
function MergeRisksProject: string;
begin
  Result := VcsProject(TAtlasMergeRisksTexts.Text(TAtlasMergeRisksTextId.NoWorkingCopy));
end;

/// <summary>„Merge-Risiken prüfen“ für den ausgecheckten Branch.</summary>
procedure CheckMergeRisks;
begin
  TAtlasVcsMergeRisksPart.Check(MergeRisksProject, '');
end;

/// <summary>„Hauptbranch zusammenführen“ in den ausgecheckten Branch.</summary>
procedure MergeMainBranch;
begin
  TAtlasVcsMergeRisksPart.Merge(MergeRisksProject);
end;

/// <summary>AProc unter TAtlasGuard: Eine Ausnahme landet im Protokoll statt in der IDE.</summary>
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

/// <summary>„Arbeitskopien“ nur mit vcs.externals.show.</summary>
function WorkingCopiesVisible: Boolean;
begin
  Result := TAtlasVersionControlShellSettings.Shared.VcsExternalsShow;
end;

/// <summary>„Merge-Risiken prüfen“ nur mit vcs.mergeRisks.</summary>
function MergeRisksVisible: Boolean;
begin
  Result := TAtlasVersionControlShellSettings.Current.VcsMergeRisks;
end;

/// <summary>Das Fenster gibt es, solange der Teil „Vcs“ läuft.</summary>
function FormCompareVisible: Boolean;
begin
  Result := TAtlasVcsShellFormCompare.Started;
end;

/// <summary>Die Basis lässt sich wählen, solange die Änderungsmarken eingeschaltet sind.</summary>
function LineBaseVisible: Boolean;
begin
  Result := TAtlasVcsShellLineComparison.Enabled;
end;

/// <summary>Beiseitelegen lässt sich nur, was die Änderungsmarken zeigen.</summary>
function ShelveVisible: Boolean;
begin
  Result := TAtlasVcsShellShelf.Started and TAtlasIdeLineChanges.Enabled;
end;

/// <summary>Der Inline-Diff zeigt, was die Änderungsmarken gefunden haben.</summary>
function InlineDiffVisible: Boolean;
begin
  Result := LineBaseVisible and TAtlasIdeLineChanges.InlineDiffWanted;
end;

/// <summary>Stagen lässt sich nur, was die Änderungsmarken zeigen, und nur unter Git.</summary>
function StageVisible: Boolean;
begin
  Result := TAtlasLineActions.StageOffered(LineBaseVisible, TAtlasVersionControlShellSettings.Current.GitStageHunks,
    TAtlasVcsShellLineComparison.VcsKind);
end;

/// <summary>„Block zurücksetzen“ an der Cursorzeile.</summary>
procedure RevertBlock;
begin
  TAtlasVcsShellLineComparison.RunAtCursor(TAtlasLineAction.Revert);
end;

/// <summary>„Block stagen“ an der Cursorzeile.</summary>
procedure StageBlock;
begin
  TAtlasVcsShellLineComparison.RunAtCursor(TAtlasLineAction.Stage);
end;

/// <summary>„Block beiseitelegen“ an der Cursorzeile.</summary>
procedure ShelveBlock;
begin
  TAtlasVcsShellLineComparison.RunAtCursor(TAtlasLineAction.Shelve);
end;

/// <summary>Zum nächsten Konfliktblock.</summary>
procedure GoToNextConflict;
begin
  TAtlasVcsShellEditorFeatures.GoToNextConflict;
end;

/// <summary>Liste der Dateien mit Konflikt zeigen.</summary>
procedure ShowConflicts;
begin
  TAtlasVcsShellEditorFeatures.ShowConflicts;
end;

/// <summary>Sind die Befehle zu Merge-Konflikten sichtbar?</summary>
function ConflictsVisible: Boolean;
begin
  Result := TAtlasVcsShellEditorFeatures.ConflictsEnabled;
end;

/// <summary>Eigene Marke im lokalen Verlauf.</summary>
procedure SetLocalHistoryMark;
begin
  TAtlasVcsShellLocalHistory.AskForMark;
end;

/// <summary>Marken gibt es, solange der lokale Verlauf eingeschaltet ist.</summary>
function LocalHistoryVisible: Boolean;
begin
  Result := TAtlasVcsShellLocalHistory.Enabled;
end;

/// <summary>Befehl mit dem Text ACaption; AVisible nil = immer sichtbar.</summary>
function Command(const AId: string; ACaption: TAtlasVcsShellTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasVcsShellTexts.Text(ACaption);
  Result.Run := ARun;
  Result.Visible := AVisible;
end;

/// <summary>„Änderungsmarken vergleichen mit: … “ mit der jetzigen Basis im Text.</summary>
function LineBaseCommand: TAtlasModuleCommand;
begin
  Result := Command(TAtlasVcsCommands.cLineBase, TAtlasVcsShellTextId.LineBaseCommand,
    Guarded(TAtlasVcsShellLineComparison.ChooseBase), LineBaseVisible);
  Result.Caption := TAtlasVcsShellTexts.Fmt(TAtlasVcsShellTextId.LineBaseCommand,
    [TAtlasVcsShellLineComparison.BaseText]);
end;

{ TAtlasVcsCommands }

class function TAtlasVcsCommands.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := TArray<TAtlasModuleCommand>.Create(
    Command(cCreateBranch, TAtlasVcsShellTextId.VcsBranchCommand, Guarded(CreateBranch), nil),
    Command(cWorkingCopies, TAtlasVcsShellTextId.VcsWorkingCopiesCommand, Guarded(ShowWorkingCopies),
    WorkingCopiesVisible),
    Command(cBranches, TAtlasVcsShellTextId.VcsBranchesCommand, Guarded(ShowBranches), BranchesVisible),
    Command(cCheckChanges, TAtlasVcsShellTextId.VcsCheckChangesCommand, Guarded(CheckChanges), nil),
    Command(cCommitMessage, TAtlasVcsShellTextId.VcsCommitMessageCommand, Guarded(SuggestCommitMessage), nil),
    Command(cCommitRefine, TAtlasVcsShellTextId.VcsCommitRefineCommand, Guarded(RefineCommitMessage),
      RefineVisible),
    Command(cCommitSplit, TAtlasVcsShellTextId.VcsCommitSplitCommand, Guarded(SplitChanges), SplitVisible),
    Command(cCompareUnit, TAtlasVcsShellTextId.VcsCompareCommand, Guarded(CompareUnit), CompareVisible),
    Command(cCompareWindow, TAtlasVcsShellTextId.SettingsVcsCompareTitle, Guarded(ShowCompare), CompareVisible),
    Command(cCheckMergeRisks, TAtlasVcsShellTextId.VcsCheckMergeRisksCommand, Guarded(CheckMergeRisks),
      MergeRisksVisible),
    Command(cMergeMainBranch, TAtlasVcsShellTextId.VcsMergeMainBranchCommand, Guarded(MergeMainBranch), nil),
    Command(cCompareForm, TAtlasVcsShellTextId.CompareFormCommand, Guarded(TAtlasVcsShellFormCompare.ShowWindow),
    FormCompareVisible),
    LineBaseCommand(),
    Command(cInlineDiff, TAtlasVcsShellTextId.InlineDiffCommand, Guarded(TAtlasVcsShellLineComparison.ToggleInlineDiff),
    InlineDiffVisible),
    Command(cRevert, TAtlasVcsShellTextId.RevertCommand, Guarded(RevertBlock), LineBaseVisible),
    Command(cStage, TAtlasVcsShellTextId.StageCommand, Guarded(StageBlock), StageVisible),
    Command(cShelve, TAtlasVcsShellTextId.ShelveCommand, Guarded(ShelveBlock), ShelveVisible),
    Command(cShelf, TAtlasVcsShellTextId.ShelfCommand, Guarded(TAtlasVcsShellShelf.ShowWindow),
      TAtlasVcsShellShelf.Started),
    Command(cLocalHistory, TAtlasVcsShellTextId.VcsLocalHistoryCommand, Guarded(ShowLocalHistory),
      LocalHistoryWindowVisible),
    Command(cSaveSession, TAtlasVcsShellTextId.SaveSessionCommand, Guarded(TAtlasVcsShellSessions.SaveNow),
    TAtlasVcsShellSessions.Started),
    Command(cRestoreSession, TAtlasVcsShellTextId.RestoreSessionCommand, Guarded(TAtlasVcsShellSessions.RestoreNow),
    TAtlasVcsShellSessions.Started),
    Command(cNextConflict, TAtlasVcsShellTextId.VcsNextConflictCommand, Guarded(GoToNextConflict), ConflictsVisible),
    Command(cMergeConflicts, TAtlasVcsShellTextId.VcsConflictFilesCommand, Guarded(ShowConflicts), ConflictsVisible),
    Command(cLocalHistoryMark, TAtlasVcsShellTextId.VcsLocalHistoryMarkCommand, Guarded(SetLocalHistoryMark),
    LocalHistoryVisible));
end;

/// <summary>Unit mit Formular oder die Formulardatei selbst.</summary>
function HasFormFile(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := AContext.HasForm or TAtlasIdeFiles.IsFormFile(AContext.FileName);
end;

/// <summary>Hat die Datei Änderungsmarken?</summary>
function HasChangeMarks(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := TAtlasVcsShellLineComparison.HasChanges(AContext.FileName);
end;

/// <summary>Steht der Cursor in einem geänderten Block?</summary>
function CursorOnChange(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := TAtlasVcsShellLineComparison.CursorOnChange;
end;

/// <summary>Steht der Cursor in einem geänderten Block einer Datei unter Git?</summary>
function CursorOnGitChange(const AContext: TAtlasMenuContext): Boolean;
begin
  Result := CursorOnChange(AContext) and (TAtlasVcsShellLineComparison.VcsKind = TAtlasVcsKind.Git);
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

/// <summary>Eintrag im Atlas-Menü unter „Versionsverwaltung“.</summary>
function AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.ModuleName);
end;

/// <summary>Eintrag im Kontextmenü des Editors, nur wenn AWhen passt.</summary>
function ContextEntry(const ACommandId: string; const AWhen: TAtlasMenuWhen): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.EditorContext);
  Result.When := AWhen;
end;

/// <summary>Eintrag unter Ansicht › Atlas mit der Beschriftung ACaption, kürzer als der Befehl.</summary>
function ViewEntry(const ACommandId: string; ACaption: TAtlasVcsShellTextId): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.ViewMenu);
  Result.Caption := TAtlasVcsShellTexts.Text(ACaption);
end;

class function TAtlasVcsCommands.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := TArray<TAtlasMenuEntry>.Create(AtlasEntry(cBranches), AtlasEntry(cCheckChanges),
    AtlasEntry(cCommitMessage), AtlasEntry(cCommitRefine), AtlasEntry(cCommitSplit), AtlasEntry(cCompareUnit),
    AtlasEntry(cCompareForm), AtlasEntry(cLocalHistory), AtlasEntry(cLineBase),
    AtlasEntry(cInlineDiff), AtlasEntry(cShelve), AtlasEntry(cShelf), AtlasEntry(cSaveSession),
    AtlasEntry(cRestoreSession), AtlasEntry(cLocalHistoryMark),
    ViewEntry(cBranches, TAtlasVcsShellTextId.SettingsVcsBranchTitle),
    ViewEntry(cCommitSplit, TAtlasVcsShellTextId.SettingsVcsCommitSplitTitle),
    ViewEntry(cCompareWindow, TAtlasVcsShellTextId.SettingsVcsCompareTitle),
    MenuEntry(cCompareForm, TAtlasMenuPlace.ViewMenu), MenuEntry(cShelf, TAtlasMenuPlace.ViewMenu),
    ViewEntry(cLocalHistory, TAtlasVcsShellTextId.VcsLocalHistoryWindow),
    ContextEntry(cCompareForm, HasFormFile),
    ContextEntry(cLineBase, HasChangeMarks), ContextEntry(cInlineDiff, CursorOnChange),
    ContextEntry(cStage, CursorOnGitChange), ContextEntry(cShelve, CursorOnChange),
    MenuEntry('-', TAtlasMenuPlace.ProjectContext), MenuEntry(cCheckChanges, TAtlasMenuPlace.ProjectContext));
end;

end.
