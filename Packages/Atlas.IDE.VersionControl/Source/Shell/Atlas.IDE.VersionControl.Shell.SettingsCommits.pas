/// <summary>Teil der Seite Versionsverwaltung rund um Commit und Vergleich: Commit-Nachricht, „Änderungen prüfen“,
/// Commits aufteilen und „Atlas-Vergleich“.</summary>
/// <remarks>Nur gebundene Schalter mit ihren Hinweisen (vcs.commitMessage.*, vcs.checkChanges.*, vcs.commitSplit,
/// vcs.structuredDiff*); Base lädt und speichert sie.</remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsCommits;

interface

uses
  Atlas.IDE.VersionControl.Shell.SettingsPart;

type
  /// <summary>Versionsverwaltung: Schalter für Commit, Prüfung und Vergleich.</summary>
  TAtlasSettingsVcsCommitsPart = class(TAtlasVcsSettingsPart)
  public
    /// <inheritdoc/>
    procedure Build; override;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Shell.Texts;

{ TAtlasSettingsVcsCommitsPart }

procedure TAtlasSettingsVcsCommitsPart.Build;
begin
  // Vorschlag der Commit-Nachricht (#2587).
  AddTitle(TAtlasVcsShellTextId.SettingsVcsCommitTitle);
  Host.AddSwitch('vcs.commitMessage.fillDialog',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCommitFillDialog));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCommitHint));
  // „Änderungen prüfen“ (#2585).
  AddTitle(TAtlasVcsShellTextId.VcsCheckChangesCommand);
  Host.AddSwitch('vcs.checkChanges.beforeCommit',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCheckChangesBeforeCommit));
  Host.AddSwitch('vcs.checkChanges.changedLinesOnly',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCheckChangesChangedLines));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCheckChangesHint));
  // Fenster „Atlas-Commits aufteilen“ (#2589, experimentell).
  AddTitle(TAtlasVcsShellTextId.SettingsVcsCommitSplitTitle);
  Host.AddSwitch('vcs.commitSplit', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCommitSplit));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCommitSplitHint));
  // Fenster „Atlas-Vergleich“ (#2055).
  AddTitle(TAtlasVcsShellTextId.SettingsVcsCompareTitle);
  Host.AddSwitch('vcs.structuredDiff', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCompare));
  Host.AddSwitch('vcs.structuredDiff.hideMoved',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCompareHideMoved));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCompareHint));
end;

end.
