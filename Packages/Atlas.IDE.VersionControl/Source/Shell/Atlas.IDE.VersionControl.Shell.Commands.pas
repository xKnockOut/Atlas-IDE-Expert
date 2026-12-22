/// <summary>Befehle und Menüeinträge des Moduls Versionsverwaltung für das aktive Projekt: „Branch anlegen …“,
/// „Branches anzeigen“, „Arbeitskopien“, „Merge-Risiken prüfen“ und „Hauptbranch zusammenführen“.</summary>
/// <remarks>
/// Befehle des Moduls Versionsverwaltung (#1905): „Branch anlegen …“ (#1288,
/// Atlas.CreateBranch, immer mit Dialog), „Branches anzeigen“ (#2586, Atlas.Branches, sichtbar mit
/// vcs.branches.show; auch im Atlas-Menü und unter Ansicht › Atlas) und „Arbeitskopien“ (#1292, Atlas.WorkingCopies,
/// sichtbar mit vcs.externals.show) für die Arbeitskopie des aktiven Projekts; dazu „Merge-Risiken prüfen“ (#3637,
/// Atlas.CheckMergeRisks, sichtbar mit vcs.mergeRisks) und „Hauptbranch zusammenführen“ (Atlas.MergeMainBranch, mit
/// vcs.mergeRisks nach der Prüfung). Base fragt die Befehle bei jedem Öffnen der Palette bzw. des Menüs
/// (IAtlasCommandSource, IAtlasMenuSource); nach dem Abmelden des Moduls erreicht sie nichts mehr
/// (Regel 3).</remarks>
unit Atlas.IDE.VersionControl.Shell.Commands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Befehle und Menüeinträge des Moduls als Beitrag zur Registry.</summary>
  TAtlasVcsCommands = class(TInterfacedObject, IAtlasCommandSource, IAtlasMenuSource)
  public const
    cCreateBranch = 'Atlas.CreateBranch';
    cWorkingCopies = 'Atlas.WorkingCopies';
    cBranches = 'Atlas.Branches';
    cCheckMergeRisks = 'Atlas.CheckMergeRisks';
    cMergeMainBranch = 'Atlas.MergeMainBranch';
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
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Texts,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Texts,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Flow,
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
  TAtlasIdeBranchOverview.ShowWindow;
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
  TAtlasIdeMergeRisks.Check(MergeRisksProject, '');
end;

/// <summary>„Hauptbranch zusammenführen“ in den ausgecheckten Branch.</summary>
procedure MergeMainBranch;
begin
  TAtlasIdeMergeRisks.Merge(MergeRisksProject);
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
  Result := TAtlasIdeSettings.Current.VcsExternalsShow;
end;

/// <summary>„Merge-Risiken prüfen“ nur mit vcs.mergeRisks.</summary>
function MergeRisksVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.VcsMergeRisks;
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

{ TAtlasVcsCommands }

function TAtlasVcsCommands.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    Command(cCreateBranch, TAtlasVcsShellTextId.VcsBranchCommand, Guarded(CreateBranch), nil),
    Command(cWorkingCopies, TAtlasVcsShellTextId.VcsWorkingCopiesCommand, Guarded(ShowWorkingCopies),
      WorkingCopiesVisible),
    Command(cBranches, TAtlasVcsShellTextId.VcsBranchesCommand, Guarded(ShowBranches), BranchesVisible),
    Command(cCheckMergeRisks, TAtlasVcsShellTextId.VcsCheckMergeRisksCommand, Guarded(CheckMergeRisks),
      MergeRisksVisible),
    Command(cMergeMainBranch, TAtlasVcsShellTextId.VcsMergeMainBranchCommand, Guarded(MergeMainBranch), nil)];
end;

function TAtlasVcsCommands.MenuEntries: TArray<TAtlasMenuEntry>;
var
  mEntry: TAtlasMenuEntry;
begin
  SetLength(Result, 2);
  mEntry := Default(TAtlasMenuEntry);
  mEntry.CommandId := cBranches;
  mEntry.Place := TAtlasMenuPlace.AtlasMenu;
  mEntry.Section := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.ModuleName);
  Result[0] := mEntry;
  mEntry.Section := '';
  mEntry.Place := TAtlasMenuPlace.ViewMenu;
  mEntry.Caption := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchTitle);
  Result[1] := mEntry;
end;

end.
