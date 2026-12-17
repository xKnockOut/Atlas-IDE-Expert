/// <summary>Oberflächentexte der Editor-Dienste von Base auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte der Editor-Dienste von Base auf Deutsch und Englisch. Die Sprache bestimmt
/// `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Eigene Unit, damit ein neuer Text des Features nicht
/// `Atlas.Plugin.Localization.Strings` ändert, die fast der ganze Kern verwendet; dort bleiben gemeinsame Texte.
/// </remarks>
unit Atlas.IDE.Base.Platform.EditorStrings;

interface

{$SCOPEDENUMS ON}

type
  TAtlasEditorServiceTextId = (
    RenameTitle, RenamePrompt, RenameNothing, RenameFailed, RenameDone, RenamePreviewTitle, RenamePreviewHint,
    UndoActionRename, NavListPrompt, NavKindBack, NavKindAhead, NavKindEdit, NavEmpty, UnitRenameNotice,
    UnitRenameNoticeOne, UnitRenameGroupCount, UnitRenameProject, UnitRenameGroup, UnitRenamePreviewHint,
    UnitRenameApply, UnitRenameDone, UnitRenameNothing, UnitRenameReport, ExitPointsOne, ExitPointsCount,
    ExitPointsResultMissing, UnitRenameFailed, RenameUnchanged);

  TAtlasEditorServiceStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasEditorServiceTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasEditorServiceTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasEditorServiceTextId] of string = (
    ('Atlas: Umbenennen',
     'Neuer Name für „%s“:',
     'Atlas: An dieser Stelle lässt sich nichts umbenennen.',
     'Atlas: Umbenennen nicht möglich: %s',
     'Atlas: „%s“ in „%s“ umbenannt: %d Stellen in %d Dateien.',
     'Atlas: „%s“ in „%s“ umbenennen',
     '%d Stellen in %d Dateien werden geändert. Doppelklick zeigt die Stelle.',
     'Umbenennen: %s → %s',
     'Verlauf filtern',
     'zurück',
     'vor',
     'Änderung',
     'Noch kein Verlauf',
     '%d Units verwenden noch %s. Anpassen?',
     'Eine Unit verwendet noch %s. Anpassen?',
     'In der Projektgruppe: %d Units.',
     'Im Projekt anpassen …',
     'In der Projektgruppe anpassen …',
     '%s → %s: %d Änderungen in %d Dateien',
     'Anpassen',
     'Nach dem Umbenennen von %s in %s nachgezogen: %d Änderungen in %d Dateien.',
     'Keine Unit verwendet noch %s.',
     '%s in %s umbenannt: noch verwendet im Projekt von %d, in der Projektgruppe von %d Units.',
     '1 Austritt',
     '%d Austritte',
     'Result fehlt auf einem Weg',
     'uses nachziehen fehlgeschlagen: %s',
     'Atlas: Name unverändert, nichts umbenannt.'),
    ('Atlas: Rename',
     'New name for “%s”:',
     'Atlas: nothing to rename here.',
     'Atlas: cannot rename: %s',
     'Atlas: renamed “%s” to “%s”: %d places in %d files.',
     'Atlas: Rename “%s” to “%s”',
     '%d places in %d files will change. Double-click shows the place.',
     'Rename: %s → %s',
     'Filter history',
     'back',
     'forward',
     'edit',
     'No history yet',
     '%d units still use %s. Update them?',
     'One unit still uses %s. Update it?',
     'In the project group: %d units.',
     'Update in project …',
     'Update in project group …',
     '%s → %s: %d changes in %d files',
     'Update',
     'Updated after renaming %s to %s: %d changes in %d files.',
     'No unit uses %s anymore.',
     '%s renamed to %s: still used by %d units in the project, %d in the project group.',
     '1 exit',
     '%d exits',
     'Result missing on a path',
     'Updating uses failed: %s',
     'Atlas: name unchanged, nothing renamed.'));

{ TAtlasEditorServiceStrings }

class function TAtlasEditorServiceStrings.Text(AId: TAtlasEditorServiceTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasEditorServiceStrings.Fmt(AId: TAtlasEditorServiceTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
