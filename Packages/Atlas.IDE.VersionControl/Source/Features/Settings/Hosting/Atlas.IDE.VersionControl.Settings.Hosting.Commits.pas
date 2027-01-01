/// <summary>Teil der Seite Versionsverwaltung rund um Commit und Vergleich: Commit-Nachricht, „Änderungen prüfen“,
/// Commits aufteilen und „Atlas-Vergleich“.</summary>
/// <remarks>Nur gebundene Schalter mit ihren Hinweisen (vcs.commitMessage.*, vcs.checkChanges.*, vcs.commitSplit,
/// vcs.structuredDiff*); Base lädt und speichert sie.</remarks>
unit Atlas.IDE.VersionControl.Settings.Hosting.Commits;

interface

uses
  Atlas.IDE.VersionControl.Settings.Hosting.Part;

type
  /// <summary>Versionsverwaltung: Schalter für Commit, Prüfung und Vergleich.</summary>
  TAtlasSettingsVcsCommitsPart = class(TAtlasVcsSettingsPart)
  public
    /// <inheritdoc/>
    procedure Build; override;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Settings.Hosting.Texts;

{ TAtlasSettingsVcsCommitsPart }

procedure TAtlasSettingsVcsCommitsPart.Build;
begin
  // Vorschlag der Commit-Nachricht (#2587).
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsCommitTitle);
  Host.AddSwitch('vcs.commitMessage.fillDialog',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCommitFillDialog));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCommitHint));
  // „Änderungen prüfen“ (#2585).
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsCheckChangesTitle);
  Host.AddSwitch('vcs.checkChanges.beforeCommit',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCheckChangesBeforeCommit));
  Host.AddSwitch('vcs.checkChanges.changedLinesOnly',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCheckChangesChangedLines));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCheckChangesHint));
  // Fenster „Atlas-Commits aufteilen“ (#2589, experimentell).
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsCommitSplitTitle);
  Host.AddSwitch('vcs.commitSplit', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCommitSplit));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCommitSplitHint));
  // Fenster „Atlas-Vergleich“ (#2055).
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsCompareTitle);
  Host.AddSwitch('vcs.structuredDiff', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCompare));
  Host.AddSwitch('vcs.structuredDiff.hideMoved',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCompareHideMoved));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsCompareHint));
end;

end.
