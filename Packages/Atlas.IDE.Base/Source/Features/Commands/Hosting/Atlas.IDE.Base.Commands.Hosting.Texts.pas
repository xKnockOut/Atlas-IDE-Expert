/// <summary>Oberflächentexte des Features Befehle auf Deutsch und Englisch.</summary>
/// <remarks>
/// Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu. Eigene Unit, damit ein neuer Text des
/// Features nicht `Atlas.Plugin.Localization.Strings` ändert, die fast der ganze Kern verwendet; dort bleiben
/// gemeinsame Texte.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasCommandsTextId = (
    ProjectSettingsMenu, MenuOptions, MenuEnableAll,
    KeyMapTitle, KeyMapSearchHint, KeyMapOnlyConflicts, KeyMapSummary,
    KeyMapSummaryFiltered, KeyMapColumnKey, KeyMapColumnCommand, KeyMapColumnOrigin, KeyMapColumnContext,
    KeyMapColumnHint, KeyMapOriginIde, KeyMapOriginAtlas, KeyMapOriginPlugin, KeyMapContextGlobal,
    KeyMapContextEditor, KeyMapContextDesigner, KeyMapContextWelcome, KeyMapWins, KeyMapLoses, KeyMapNoneActive,
    KeyMapReasonAtlasPriority, KeyMapReasonAtlasYields, KeyMapReasonEditorBinding, KeyMapReasonLastBinding,
    KeyMapReasonFirstAction, KeyMapReasonOwnWindow, KeyMapExport, KeyMapConflictsButton, KeyMapRefresh, KeyMapClose,
    KeyMapPrint, KeyMapCreated, KeyMapFilter, KeyMapEditorBinding, KeyMapStartConflict, KeyMapNobody,
    KeyMapExportFailed, ShortcutTipLabel, ShortcutTipCommand, ShortcutTipNever, ShortcutTipAllKeys,
    ShortcutTipSpoken, AccessShortcutTip, KeyMapColumnRarely, KeyMapRarely, NotificationsTipTitle,
    NotificationsTipText, QuickOpenPrompt, QuickOpenOriginProject,
    QuickOpenOriginSearchPath, QuickOpenOriginLibrary, QuickOpenLine, QuickOpenLineHint, QuickOpenBuilding,
    QuickOpenNoEditor, QuickOpenPromptSignature, QuickOpenSignatureNone, ProblemsViewMenuAtlas,
    ProblemsViewMenuWindow, ProjectMenuCheck,
    // Untermenü „Code“ im Hauptmenü Atlas (Erzeugen, Methodenreihenfolge).
    MenuGroupCode,
    // Fenster von Base unter Ansicht › Atlas (neben „Prüfung“).
    ViewMenuResults, ViewMenuOutline, ViewMenuServer,
    // Tasten der Palettenbefehle zuweisen (#2938).
    KeyMapWithoutKey, KeyMapAssign, KeyMapNotAssignable, KeyAssignTitle, KeyAssignPrompt, KeyAssignFree,
    KeyAssignTaken, KeyAssignRemove, KeyAssignOk, KeyAssignCancel, KeyMapNoKey,
    // Kontext der Tasten der Atlas-Suchleiste (#2292).
    KeyMapContextSearchBar,
    // Zusätzliche Tasten für Befehle der IDE (#3759).
    KeyMapAssignedInAtlas, KeyAssignIdeHint,
    // Taste aus der Tastaturbelegung des Editors, die keine Zeile der Übersicht hat (#4345).
    KeyAssignIdeEditor);

  TAtlasCommandsStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasCommandsTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasCommandsTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasCommandsTextId] of string = (
    ('Projekt-Einstellungen (atlas.json)…',
     'Optionen…',
     'Abgeschaltete Funktionen einschalten (%s)',
     'Atlas – Tastenkürzel',
     'Taste oder Befehl suchen, z. B. Strg+Umschalt+P',
     'Nur Konflikte',
     '%d Kürzel, %d Konflikte',
     '%d von %d Kürzeln, %d Konflikte',
     'Taste',
     'Befehl',
     'Herkunft',
     'Kontext',
     'Hinweis',
     'IDE',
     'Atlas',
     'Erweiterung %s',
     'global',
     'Editor',
     'Designer',
     'Willkommensseite',
     'gewinnt: %s',
     'unterliegt „%s“ (%s): %s',
     'doppelt belegt, keine Belegung aktiv',
     'Atlas hat Vorrang (Tastenkonflikte)',
     'Atlas überlässt die Taste (Tastenkonflikte)',
     'im Editor geht die Tastaturbelegung dem Menübefehl vor',
     'zuletzt angemeldete Tastaturbelegung',
     'erste Aktion in der Liste der IDE',
     'nur auf der Willkommensseite, dort gewinnt Atlas',
     'Als HTML exportieren',
     'Tastenkonflikte…',
     'Aktualisieren',
     'Schließen',
     'Drucken',
     'Stand: %s · %s',
     'Filter: %s',
     'Tastaturbelegung des Editors',
     'Atlas: %0:s ist doppelt belegt – %1:s (Atlas) und %2:s; es gewinnt %3:s. ' +
       'Übersicht: Atlas > Tastenkürzel-Übersicht; Entscheidung unter Tools > Optionen > Drittanbieter > Atlas > ' +
       'Tastenkonflikte.',
     'keine der beiden',
     'Atlas: Tastenkürzel-Übersicht konnte nicht exportiert werden (%s).',
     'Tipp:',
     'für „%s“',
     'Nicht mehr zeigen',
     'Alle Kürzel',
     'Tipp: %s für %s',
     'Tastenkürzel-Tipp',
     'Selten per Tastatur',
     '%d× Maus, %d× Tastatur',
     'Tastenkürzel: %s',
     '„%s“ geht auch mit %s.',
     'Datei suchen · @ Symbol der Datei · # Symbol im Projekt · : Zeile',
     'Projekt',
     'Suchpfad',
     'Bibliothek',
     'Zeile %d',
     'Zeilennummer eingeben',
     'Dateiliste wird aufgebaut …',
     'Keine Datei im Editor',
     'Datei suchen · @ Symbol der Datei · # Symbol im Projekt · fn( Signatur · : Zeile',
     'Keine Routine mit dieser Signatur. Muster: fn(Typ, *, ...): Ergebnis',
     'Atlas',
     'Prüfung',
     'Mit Atlas prüfen',
     'Code',
     'Ergebnisse',
     'Gliederung',
     'Atlas-Server',
     'Auch Befehle ohne Taste',
     'Zuweisen …',
     'Nur Befehle von Atlas und der IDE lassen sich hier belegen.',
     'Tastenkürzel für „%s“',
     'Taste drücken:',
     'Die Taste ist frei.',
     'Belegt von %s.',
     'Entfernen',
     'OK',
     'Abbrechen',
     '(keine)',
     'Atlas-Suchleiste',
     'in Atlas zugewiesen',
     'Zusätzliche Taste. Die eingebaute Taste der IDE bleibt.',
     'Editor der IDE'),
    ('Project settings (atlas.json)…',
     'Options…',
     'Re-enable switched-off features (%s)',
     'Atlas – Keyboard shortcuts',
     'Search key or command, e.g. Ctrl+Shift+P',
     'Conflicts only',
     '%d shortcuts, %d conflicts',
     '%d of %d shortcuts, %d conflicts',
     'Key',
     'Command',
     'Origin',
     'Context',
     'Note',
     'IDE',
     'Atlas',
     'Extension %s',
     'global',
     'Editor',
     'Designer',
     'Welcome page',
     'wins: %s',
     'loses to "%s" (%s): %s',
     'assigned twice, none active',
     'Atlas has priority (key conflicts)',
     'Atlas leaves the key (key conflicts)',
     'in the editor the key binding comes before the menu command',
     'key binding registered last',
     'first action in the IDE list',
     'only on the welcome page, where Atlas wins',
     'Export as HTML',
     'Key conflicts…',
     'Refresh',
     'Close',
     'Print',
     'As of %s · %s',
     'Filter: %s',
     'Editor key binding',
     'Atlas: %0:s is assigned twice – %1:s (Atlas) and %2:s; %3:s wins. ' +
       'Overview: Atlas > Keyboard shortcuts; decide under Tools > Options > Third Party > Atlas > Key conflicts.',
     'neither',
     'Atlas: Could not export the keyboard shortcuts (%s).',
     'Tip:',
     'for “%s”',
     'Don''t show again',
     'All shortcuts',
     'Tip: %s for %s',
     'Keyboard shortcut tip',
     'Rarely by keyboard',
     '%d× mouse, %d× keyboard',
     'Shortcut: %s',
     '“%s” also works with %s.',
     'Search files · @ symbol in file · # symbol in project · : line',
     'Project',
     'Search path',
     'Library',
     'Line %d',
     'Enter a line number',
     'Building the file list …',
     'No file in the editor',
     'Search files · @ symbol in file · # symbol in project · fn( signature · : line',
     'No routine with this signature. Pattern: fn(type, *, ...): result',
     'Atlas',
     'Findings',
     'Check with Atlas',
     'Code',
     'Results',
     'Outline',
     'Atlas server',
     'Also commands without a key',
     'Assign …',
     'Only commands of Atlas and the IDE can be assigned here.',
     'Keyboard shortcut for “%s”',
     'Press a key:',
     'The key is free.',
     'Taken by %s.',
     'Remove',
     'OK',
     'Cancel',
     '(none)',
     'Atlas search bar',
     'assigned in Atlas',
     'Additional key. The built-in key of the IDE stays.',
     'IDE editor'));

{ TAtlasCommandsStrings }

class function TAtlasCommandsStrings.Text(AId: TAtlasCommandsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasCommandsStrings.Fmt(AId: TAtlasCommandsTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
