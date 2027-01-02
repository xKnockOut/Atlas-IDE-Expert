/// <summary>Ansichtstexte der Merge-Konflikte auf Deutsch und Englisch.</summary>
/// <remarks>
/// Ansichtstexte der Merge-Konflikte im Editor (#1892): Knöpfe über den Blöcken, Statusfeld, Liste der Dateien,
/// Rückfrage, Build-Sperre und Vergleich. Die Sprache bestimmt Base (TAtlasStrings.Language); jeder Aufruf liest sie
/// neu.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasConflictTextId = (
    ButtonMine, ButtonTheirs, ButtonBoth, ButtonCompare, ResolveAction, StatusOne, StatusMany,
    StatusUnmarkedOne, StatusUnmarkedMany, StatusHint, ListTitle, ListPrompt, ListEntry, ListUnmarked,
    NoConflicts, AskResolved, Resolved, ResolveFailed, SaveFailed, FormAsText, FormReady, BuildReason,
    BuildBlock, CompareTitle, CompareSide, CompareBase, CompareSummaryOne, CompareSummaryMany, TakeMine,
    TakeTheirs, TakeBoth, CompareClose, AskUnmarked, StrayMarker, ChangedMeanwhile, FormNotText, BuildGroup,
    EditorOutdated, StillMarkers, ProjectFile);

  /// <summary>Texte der Merge-Konflikte in der Sprache der Oberfläche.</summary>
  TAtlasConflictTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasConflictTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasConflictTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  /// <summary>Texte je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasConflictTextId] of string = (
    ('Meine',
     'Andere',
     'Beide',
     'Vergleichen',
     'Merge-Konflikt auflösen',
     '1 Konflikt',
     '%d Konflikte',
     '1 Datei noch nicht als gelöst markiert',
     '%d Dateien noch nicht als gelöst markiert',
     'Klick: zum nächsten Merge-Konflikt'#10'Rechtsklick: alle Dateien mit Konflikt',
     'Merge-Konflikte',
     'Datei mit Merge-Konflikt suchen und öffnen:',
     '%s · %s · %s',
     'noch nicht als gelöst markiert',
     'Keine Merge-Konflikte in den Arbeitskopien der Projektgruppe.',
     '„%s“ enthält keine Konfliktmarken mehr.'#10#10'Datei speichern und in der Versionsverwaltung als ' +
       'gelöst markieren?',
     '„%s“ ist als gelöst markiert.',
     '„%s“ ließ sich nicht als gelöst markieren. Bitte in der Versionsverwaltung nachsehen.',
     '„%s“ ließ sich nicht speichern und ist deshalb nicht als gelöst markiert.',
     'Das Formular „%s“ enthält Merge-Konflikte. Atlas zeigt es als Text, damit sie sich auflösen lassen.',
     'Das Formular „%s“ enthält keine Konfliktmarken mehr. Ist es vollständig, zeigt Alt+F12 es im Designer.',
     '%s im Projekt. Erst auflösen, dann kompilieren.',
     'Merge-Konflikt noch nicht aufgelöst (vcs.conflicts.blockBuild)',
     'Merge-Konflikt vergleichen – %s',
     '%s · %s',
     'Basis',
     '1 Zeile weicht ab.',
     '%d Zeilen weichen ab.',
     'Meine übernehmen',
     'Andere übernehmen',
     'Beide übernehmen',
     'Schließen',
     '„%s“ steht im Konflikt, enthält aber keine Konfliktmarken: schon aufgelöst, eine Binärdatei oder auf einer ' +
       'Seite gelöscht.'#10#10'Den jetzigen Stand in der Versionsverwaltung als gelöst markieren?',
     '„%s“ enthält in Zeile %d noch eine einzelne Konfliktmarke. Bitte von Hand entfernen; so lange gilt die Datei ' +
       'nicht als gelöst.',
     '„%s“ hat sich geändert, während der Vergleich offen war. Bitte noch einmal wählen.',
     'Das Formular „%s“ enthält Merge-Konflikte, die IDE öffnet es aber nicht als Text. Bitte das Formular ' +
       'schließen und die Datei über „Datei > Öffnen“ als Text öffnen.',
     'Atlas: Merge-Konflikte',
     '„%s“ hat auf der Platte Merge-Konflikte, der Editor zeigt aber die Fassung von vorher. Bitte die Datei neu ' +
       'laden; Speichern würde die andere Fassung überschreiben.',
     '„%s“ ist nicht als gelöst markiert: Auf der Platte stehen noch Konfliktmarken, oder die Datei ist nicht ' +
       'lesbar.',
     'Die Projektdatei „%s“ enthält ab Zeile %d einen Merge-Konflikt. Die IDE zeigt sie nicht als Text: Bitte in ' +
       'einem anderen Editor auflösen und das Projekt danach neu laden.'),
    ('Mine',
     'Theirs',
     'Both',
     'Compare',
     'Resolve merge conflict',
     '1 conflict',
     '%d conflicts',
     '1 file not marked as resolved',
     '%d files not marked as resolved',
     'Click: next merge conflict'#10'Right-click: all files with conflicts',
     'Merge conflicts',
     'Find and open a file with a merge conflict:',
     '%s · %s · %s',
     'not marked as resolved',
     'No merge conflicts in the working copies of the project group.',
     '“%s” contains no more conflict markers.'#10#10'Save the file and mark it as resolved in version control?',
     '“%s” is marked as resolved.',
     '“%s” could not be marked as resolved. Please check in version control.',
     '“%s” could not be saved and is therefore not marked as resolved.',
     'The form “%s” contains merge conflicts. Atlas shows it as text so that they can be resolved.',
     'The form “%s” contains no more conflict markers. If it is complete, Alt+F12 shows it in the designer.',
     '%s in the project. Resolve first, then compile.',
     'Merge conflict not resolved yet (vcs.conflicts.blockBuild)',
     'Compare merge conflict – %s',
     '%s · %s',
     'Base',
     '1 line differs.',
     '%d lines differ.',
     'Use mine',
     'Use theirs',
     'Use both',
     'Close',
     '“%s” is in conflict but contains no conflict markers: already resolved, a binary file or deleted on one side.' +
       #10#10'Mark its current state as resolved in version control?',
     '“%s” still contains a single conflict marker in line %d. Please remove it by hand; until then the file does ' +
       'not count as resolved.',
     '“%s” changed while the comparison was open. Please choose again.',
     'The form “%s” contains merge conflicts, but the IDE does not open it as text. Please close the form and open ' +
       'the file as text with “File > Open”.',
     'Atlas: Merge conflicts',
     '“%s” has merge conflicts on disk, but the editor shows the version from before. Please reload the file; ' +
       'saving would overwrite the other version.',
     '“%s” is not marked as resolved: the file on disk still contains conflict markers or cannot be read.',
     'The project file “%s” contains a merge conflict starting in line %d. The IDE does not show it as text: please ' +
       'resolve it in another editor and reload the project afterwards.'));

{ TAtlasConflictTexts }

class function TAtlasConflictTexts.Text(AId: TAtlasConflictTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasConflictTexts.Fmt(AId: TAtlasConflictTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
