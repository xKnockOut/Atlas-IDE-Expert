/// <summary>Oberflächentexte des Moduls Prüfregeln zur Baseline des Projekts auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Moduls Prüfregeln auf Deutsch und Englisch (#1455): Baseline des Projekts (#97, #530).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Rules.Baseline.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasRulesBaselineTextId = (
    BaselineUpdateNoProject, BaselineUpdateFailed, BaselineUpdateRunning, BaselineUpdateBusy, BaselineUpdateDone,
    BaselineUpdateCompleted, BaselineUpdateSetAside, BaselineUpdateOrphans, BaselineUpdateOrphanLine,
    BaselineUpdateOrphansMore, BaselineUpdateConfirm, BaselineUpdateElsewhere, WelcomeSetupBaselineElsewhere,
    CompilerBaselineNone, CompilerBaselineDone, CompilerBaselineSkipped, CompilerBaselineFailed,
    CompilerBaselineNoProject, ServerPageBaselineCount, ServerPageBaselineNone, ServerPageSuppressionRow,
    ServerPageSuppressionsNone);

  TAtlasRulesBaselineStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasRulesBaselineTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasRulesBaselineTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasRulesBaselineTextId] of string = (
    ('Baseline aktualisieren: kein aktives Projekt.',
     'Baseline aktualisieren: Der Atlas-Server hat keine Baseline geschrieben (Projekt noch nicht geladen, ' +
     'Server nicht bereit oder Zeitlimit überschritten).',
     'Baseline wird aktualisiert: Atlas prüft alle Dateien des Projekts …',
     'Baseline aktualisieren: Der Atlas-Server ist gerade beschäftigt; bitte gleich noch einmal versuchen.',
     'Baseline geschrieben: %s (%d Treffer, %d Dateien geprüft; %d neu, %d entfernt, %d unverändert)',
     'Baseline: %d Einträge der älteren Baseline um die Routine ergänzt.',
     'Baseline: Die bisherige Datei war unbrauchbar und liegt jetzt als %s daneben.',
     'Baseline: %d Einträge ohne Datei entfernt (umbenannt, verschoben oder gelöscht):',
     '  %s (%d Treffer)',
     '  … und %d weitere',
     'Die Baseline enthält %d Einträge ohne Datei (umbenannt, verschoben oder gelöscht):%sBeim Aktualisieren ' +
     'fallen sie heraus; die Treffer unter dem neuen Pfad nimmt die Baseline neu auf. Jetzt aktualisieren?',
     'Atlas: Der Server hat die Baseline in %0:s geschrieben, nicht im Projektordner %1:s (das Projekt ist dort ' +
     'wohl noch nicht als Arbeitsbereich bekannt). Projektverlauf und Einrichtung lesen die Baseline im ' +
     'Projektordner; bitte nach dem nächsten Build erneut aktualisieren.',
     'Die Baseline liegt nicht im Projektordner (Details in der Meldungsansicht).',
     'Keine Warnungen oder Hinweise aus dem letzten Build von %s für die Basislinie.',
     'Compilermeldungen in die Basislinie übernommen: %s (%d Compilermeldungen; %d neu, %d entfernt, %d unverändert)',
     '%d Meldungen nicht übernommen: Datei nicht lesbar oder außerhalb des Projektordners.',
     'Compilermeldungen nicht in die Basislinie übernommen (Server nicht erreichbar oder Basislinie nicht lesbar).',
     'Kein aktives Projekt für die Basislinie.',
     '%d Treffer in %d Einträgen',
     'Keine Baseline im aktiven Projekt',
     '%s: %d (ungenutzt %d, in %d Dateien)',
     'Keine Unterdrückungen'),
    ('Update baseline: no active project.',
     'Update baseline: the Atlas server wrote no baseline (project not loaded yet, server not ready or ' +
     'time limit exceeded).',
     'Updating baseline: Atlas is checking all files of the project …',
     'Update baseline: the Atlas server is busy right now; please try again shortly.',
     'Baseline written: %s (%d findings in %d files; %d added, %d removed, %d unchanged)',
     'Baseline: %d entries of the older baseline completed with their routine.',
     'Baseline: the previous file was unusable and has been set aside as %s.',
     'Baseline: removed %d entries without a file (renamed, moved or deleted):',
     '  %s (%d findings)',
     '  … and %d more',
     'The baseline contains %d entries without a file (renamed, moved or deleted):%sUpdating removes them; ' +
     'findings under the new path are added again. Update now?',
     'Atlas: The server wrote the baseline to %0:s, not to the project folder %1:s (it probably does not know ' +
     'the project as a workspace yet). Project history and setup read the baseline in the project folder; please ' +
     'update again after the next build.',
     'The baseline is not in the project folder (details in the Messages view).',
     'No warnings or hints from the last build of %s for the baseline.',
     'Compiler messages added to the baseline: %s (%d compiler messages; %d new, %d removed, %d unchanged)',
     '%d messages not added: file not readable or outside the project folder.',
     'Compiler messages not added to the baseline (server not reachable or baseline not readable).',
     'No active project for the baseline.',
     '%d findings in %d entries',
     'No baseline in the active project',
     '%s: %d (unused %d, in %d files)',
     'No suppressions'));

{ TAtlasRulesBaselineStrings }

class function TAtlasRulesBaselineStrings.Text(AId: TAtlasRulesBaselineTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasRulesBaselineStrings.Fmt(AId: TAtlasRulesBaselineTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
