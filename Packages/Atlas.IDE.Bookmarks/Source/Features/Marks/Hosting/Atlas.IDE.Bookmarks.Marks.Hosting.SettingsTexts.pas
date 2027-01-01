/// <summary>Texte der Lesezeichen im Optionsdialog auf Deutsch und Englisch.</summary>
/// <remarks>Für Atlas.IDE.Bookmarks.Marks.Hosting.SettingsSection. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.SettingsTexts;

interface

type
  TAtlasMarksSettingsTextId = (
    Notes, BookmarksNamed, BookmarksShared, QuickBookmarks, QuickBookmarksGutter, QuickBookmarksGutterClick,
    QuickBookmarksNumberedKeys, QuickBookmarkChordWait, QuickBookmarksScope, QuickBookmarksScopeProject,
    QuickBookmarksScopeFile, QuickBookmarksImportIde, BookmarkGroupsAutoDone, PlaceStack, NoteReminders,
    HoverPreview, Tours, NotesKeepAfterHandoff);

  TAtlasMarksSettingsTexts = class
  public
    /// <summary>Text AId in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasMarksSettingsTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasMarksSettingsTextId] of string = (
    ('Persönliche Notizen an Codezeilen (Symbol in der Rinne, nicht im Quelltext)',
     'Benannte Lesezeichen (Seitenfenster, Symbol in der Rinne)',
     'Lesezeichen im Repository für das Team speichern (atlas-bookmarks.json statt .atlas-bookmarks.json)',
     'Schnelle Lesezeichen (nummeriert 1–9 und unnummeriert) mit Spalte links der Zeilennummern',
     'Spalte links der Zeilennummern mit den Markern',
     'Linksklick in die Spalte setzt und entfernt Lesezeichen',
     'Strg+Umschalt+1…9 und Strg+1…9 von der IDE übernehmen',
     'Wartezeit auf Faltungsakkorde in ms (0 = Strg+Umschalt+K bleibt bei der IDE):',
     'Strg+1…9 springt:',
     'projektweit',
     'nur in der aktuellen Datei',
     'IDE-Lesezeichen 1–9 beim ersten Öffnen übernehmen und dort entfernen',
     'Stellen einer Gruppe abhaken, an denen der Suchtext nicht mehr steht',
     'Ortsstapel: Stellen merken und gezielt zurückkehren (höchstens 20, nur für die Sitzung)',
     'Erinnerungen an Notizen (Tag, Issue geschlossen, Branch gemergt)',
     'Codevorschau beim Überfahren von Lesezeichen und Notizen',
     'Code-Rundgänge (Stellen mit Erklärtext aufnehmen und abspielen)',
     'Notiz nach dem Weitergeben behalten (als TODO, Issue oder Kommentar)'),
    ('Personal notes on code lines (gutter icon, not in the source)',
     'Named bookmarks (side window, gutter icon)',
     'Store bookmarks in the repository for the team (atlas-bookmarks.json instead of .atlas-bookmarks.json)',
     'Quick bookmarks (numbered 1–9 and unnumbered) with a column left of the line numbers',
     'Column left of the line numbers with the markers',
     'Left click in the column sets and removes bookmarks',
     'Take over Ctrl+Shift+1…9 and Ctrl+1…9 from the IDE',
     'Wait for folding chords in ms (0 = Ctrl+Shift+K stays with the IDE):',
     'Ctrl+1…9 jumps:',
     'project-wide',
     'only in the current file',
     'Take over IDE bookmarks 1–9 on first open and remove them there',
     'Tick off group places where the search text is gone',
     'Place stack: save places and return to them on purpose (up to 20, this session only)',
     'Note reminders (day, issue closed, branch merged)',
     'Code preview when hovering bookmarks and notes',
     'Code tours (record and play places with explanations)',
     'Keep note after handing it over (as TODO, issue or comment)'));

{ TAtlasMarksSettingsTexts }

class function TAtlasMarksSettingsTexts.Text(AId: TAtlasMarksSettingsTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
