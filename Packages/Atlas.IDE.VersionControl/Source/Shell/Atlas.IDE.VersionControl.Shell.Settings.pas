/// <summary>Einstellungen der Versionsverwaltung, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle. Die Vorgaben stehen im Schema; Tage und Megabyte des lokalen
/// Verlaufs außerhalb der Grenzen setzt Normalize auf die Vorgaben von hier.
/// </remarks>
unit Atlas.IDE.VersionControl.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Versionsverwaltung.</summary>
  TAtlasVersionControlShellValues = record
    /// <summary>Blöcke der Änderungsmarken beiseitelegen, mit der Liste „Beiseitegelegt“ (#898,
    /// editor.shelveHunks).</summary>
    ShelveHunks: Boolean;
    /// <summary>Einzelne Blöcke in den Staging-Bereich von Git aufnehmen (#898, editor.gitStageHunks).</summary>
    GitStageHunks: Boolean;
    /// <summary>Betrachter „Atlas (Struktur)“ im Verlauf der IDE (#3954, vcs.structureView). Persönlich (Registry).
    /// </summary>
    VcsStructureView: Boolean;
    /// <summary>Commit-Dialog der IDE beim Öffnen mit dem Vorschlag der Commit-Nachricht füllen (#2587,
    /// vcs.commitMessage.fillDialog), solange sein Feld leer ist oder nur das Präfix des Issues enthält. Persönlich
    /// (Registry).</summary>
    VcsCommitMessageFillDialog: Boolean;
    /// <summary>Änderungen prüfen, sobald der Commit-Dialog der IDE aufgeht (#2585, vcs.checkChanges.beforeCommit); der
    /// Commit wartet nicht darauf. Persönlich (Registry).</summary>
    VcsCheckChangesBeforeCommit: Boolean;
    /// <summary>„Änderungen prüfen“ meldet nur Befunde in geänderten Zeilen (#2585,
    /// vcs.checkChanges.changedLinesOnly). Persönlich (Registry).</summary>
    VcsCheckChangesChangedLinesOnly: Boolean;
    /// <summary>Git: Fehler suchen, die erst beim Zusammenführen mit dem Hauptbranch entstehen (#3637,
    /// vcs.mergeRisks): vor „Hauptbranch zusammenführen“ und nach dem Beenden eines Issues; aus = zusammenführen
    /// ohne Prüfung. Persönlich (Registry).</summary>
    VcsMergeRisks: Boolean;
    /// <summary>Lokaler Verlauf (#4005, vcs.localHistory): gespeicherte Stände und Marken bei Build, Tests, Umbau und
    /// Befehlen von Git und SVN, nur auf diesem Rechner. Aus = nichts wird festgehalten; der bisherige Verlauf bleibt
    /// liegen. Persönlich (Registry).</summary>
    VcsLocalHistory: Boolean;
    /// <summary>So viele Tage bleibt der lokale Verlauf (#4005, vcs.localHistory.days, 1–365).</summary>
    VcsLocalHistoryDays: Integer;
    /// <summary>So viele Megabyte belegt der Verlauf eines Ordners höchstens (#4005, vcs.localHistory.maxMB,
    /// 10–100000).</summary>
    VcsLocalHistoryMaxMB: Integer;
    /// <summary>Dateien und Ordner außerhalb des Verlaufs (#4005, vcs.localHistory.exclude): Masken mit * und ?, durch
    /// Semikolon getrennt; '' = keine.</summary>
    VcsLocalHistoryExclude: string;
  end;

  /// <summary>Zugang zu TAtlasVersionControlShellValues.</summary>
  TAtlasVersionControlShellSettings = class(TAtlasModuleSettings<TAtlasVersionControlShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasVersionControlShellValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasVersionControlShellValues); override;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Grenzen und Vorgabe von vcs.localHistory.days (#4005).</summary>
  cMinVcsLocalHistoryDays = 1;
  cMaxVcsLocalHistoryDays = 365;
  cDefaultVcsLocalHistoryDays = 7;
  /// <summary>Grenzen und Vorgabe von vcs.localHistory.maxMB (#4005).</summary>
  cMinVcsLocalHistoryMaxMB = 10;
  cMaxVcsLocalHistoryMaxMB = 100000;
  cDefaultVcsLocalHistoryMaxMB = 500;

{ TAtlasVersionControlShellSettings }

class procedure TAtlasVersionControlShellSettings.Exchange(
  var AValues: TAtlasVersionControlShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('ShelveHunks', AValues.ShelveHunks);
  AIo.Flag('GitStageHunks', AValues.GitStageHunks);
  AIo.Flag('VcsStructureView', AValues.VcsStructureView);
  AIo.Flag('VcsCommitMessageFillDialog', AValues.VcsCommitMessageFillDialog);
  AIo.Flag('VcsCheckChangesBeforeCommit', AValues.VcsCheckChangesBeforeCommit);
  AIo.Flag('VcsCheckChangesChangedLinesOnly', AValues.VcsCheckChangesChangedLinesOnly);
  AIo.Flag('VcsMergeRisks', AValues.VcsMergeRisks);
  AIo.Flag('VcsLocalHistory', AValues.VcsLocalHistory);
  AIo.Number('VcsLocalHistoryDays', AValues.VcsLocalHistoryDays);
  AIo.Number('VcsLocalHistoryMaxMB', AValues.VcsLocalHistoryMaxMB);
  AIo.Text('VcsLocalHistoryExclude', AValues.VcsLocalHistoryExclude);
end;

class procedure TAtlasVersionControlShellSettings.Normalize(var AValues: TAtlasVersionControlShellValues);
begin
  if (AValues.VcsLocalHistoryDays < cMinVcsLocalHistoryDays) or
    (AValues.VcsLocalHistoryDays > cMaxVcsLocalHistoryDays) then
  begin
    AValues.VcsLocalHistoryDays := cDefaultVcsLocalHistoryDays;
  end;
  if (AValues.VcsLocalHistoryMaxMB < cMinVcsLocalHistoryMaxMB) or
    (AValues.VcsLocalHistoryMaxMB > cMaxVcsLocalHistoryMaxMB) then
  begin
    AValues.VcsLocalHistoryMaxMB := cDefaultVcsLocalHistoryMaxMB;
  end;
  AValues.VcsLocalHistoryExclude := Trim(AValues.VcsLocalHistoryExclude);
end;

end.
