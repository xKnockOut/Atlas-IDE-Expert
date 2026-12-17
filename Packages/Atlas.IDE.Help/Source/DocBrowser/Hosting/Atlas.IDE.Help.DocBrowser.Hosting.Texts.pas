/// <summary>Oberflächentexte des Fensters „Atlas-Doku“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Atlas-Doku“ (#2430) auf Deutsch und Englisch: Fenster, Befehle, Menüeinträge und
/// Einstellungen. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasDocBrowserTextId = (
    Caption, BackHint, ForwardHint, SearchHint, OnlyUndocumented, GoToSource, CreateDoc, OpenInBrowser,
    LinkWithEditor, Status, Loading, NoProject, NoServer, Failed, NoPage, Empty, SearchResults, SearchMore, NoHits,
    NoBrowser, DocCreated, DocNotCreated, HeadingAncestors, HeadingInterfaces, HeadingDescendants, HeadingMembers,
    HeadingTypes, HeadingRoutines, HeadingOverloads, InheritedFrom, Undocumented, KeysLine, CommandShow,
    CommandShowHere, CommandDescription, ViewMenu, SettingsDocBrowser, SettingsLinkWithEditor, SettingsVisibility,
    VisibilityPublished, VisibilityPublic, VisibilityProtected, VisibilityAll, ClearSearch, ByFolder, ByFolderHint,
    NoFolder, UnknownProject);

  TAtlasDocBrowserStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasDocBrowserTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasDocBrowserTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasDocBrowserTextId] of string = (
    ('Atlas-Doku',
     'Zurück (Alt+←)',
     'Vor (Alt+→)',
     'Namen und Doku durchsuchen',
     'Nur undokumentiert',
     'Zur Quelle',
     'Doku anlegen',
     'Im Browser öffnen',
     'Mit Editor verknüpfen',
     '%d Units · %d Deklarationen · %s %% dokumentiert',
     'Doku wird geladen …',
     'Kein Projekt geöffnet.',
     'Der Atlas-Server läuft nicht.',
     'Die Doku ließ sich nicht laden.',
     'Zu dieser Stelle gibt es keine Seite.',
     'Links eine Unit, einen Typ oder ein Mitglied wählen.',
     'Treffer für „%s“',
     'Es gibt weitere Treffer; die Suche genauer fassen.',
     'Keine Treffer.',
     'Die Doku-Webseite ließ sich nicht starten.',
     'Doku-Gerüst eingefügt: %s',
     'Das Doku-Gerüst ließ sich nicht einfügen: %s',
     'VORFAHREN',
     'INTERFACES',
     'NACHFAHREN',
     'MITGLIEDER',
     'TYPEN',
     'ROUTINEN',
     'ÜBERLADUNGEN',
     'Doku geerbt von %s',
     'nicht dokumentiert',
     'Enter Seite · Doppelklick Quelle · Alt+←/→ Verlauf',
     'Atlas-Doku',
     'In Atlas-Doku zeigen',
     'XMLDoc des Projekts als Baum mit Abdeckung, Suche und Verlauf',
     'Atlas-Doku',
     'Fenster „Atlas-Doku“',
     'Mit dem Editor verknüpfen',
     'Sichtbarkeit',
     'nur published',
     'public und published',
     'auch protected',
     'alle (auch private)',
     'Suche leeren (Esc)',
     'Nach Ordnern',
     'Baum nach Ordnern der Dateien statt flach nach Projekt',
     '(ohne Ordner)',
     'Das Projekt %s ist dem Atlas-Server nicht bekannt (nicht geladen, SUBST-/UNC-Pfad oder Verknüpfung?). ' +
       'Atlas fragt weiter nach.'),
    ('Atlas Docs',
     'Back (Alt+←)',
     'Forward (Alt+→)',
     'Search names and docs',
     'Only undocumented',
     'Go to source',
     'Create docs',
     'Open in browser',
     'Link with editor',
     '%d units · %d declarations · %s%% documented',
     'Loading docs …',
     'No project open.',
     'The Atlas server is not running.',
     'The docs could not be loaded.',
     'There is no page for this place.',
     'Select a unit, type or member on the left.',
     'Results for “%s”',
     'There are more results; narrow the search.',
     'No results.',
     'The docs web page could not be started.',
     'Doc skeleton inserted: %s',
     'The doc skeleton could not be inserted: %s',
     'ANCESTORS',
     'INTERFACES',
     'DESCENDANTS',
     'MEMBERS',
     'TYPES',
     'ROUTINES',
     'OVERLOADS',
     'Docs inherited from %s',
     'not documented',
     'Enter page · double-click source · Alt+←/→ history',
     'Atlas Docs',
     'Show in Atlas Docs',
     'XMLDoc of the project as a tree with coverage, search and history',
     'Atlas Docs',
     'Window “Atlas Docs”',
     'Link with the editor',
     'Visibility',
     'published only',
     'public and published',
     'including protected',
     'all (including private)',
     'Clear search (Esc)',
     'By folder',
     'Tree by the folders of the files instead of flat by project',
     '(no folder)',
     'The Atlas server does not know the project %s (not loaded, SUBST/UNC path or link?). ' +
       'Atlas keeps asking.'));


{ TAtlasDocBrowserStrings }

class function TAtlasDocBrowserStrings.Text(AId: TAtlasDocBrowserTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasDocBrowserStrings.Fmt(AId: TAtlasDocBrowserTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
