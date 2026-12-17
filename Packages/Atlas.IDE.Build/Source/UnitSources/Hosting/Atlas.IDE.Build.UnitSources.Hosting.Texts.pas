/// <summary>Oberflächentexte des Fensters „Suchpfad-Doktor“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Suchpfad-Doktor“ (#2624) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.UnitSources.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasUnitSourcesTextId = (
    Title, ColumnUnit, ColumnFolder, ColumnSource, ColumnCompiled, ColumnRole, ColumnNote, RoleWins, RoleAlso,
    RoleNone, IssueMultiple, IssueCompiledWithoutSource, IssueCompiledOlder, OriginProjectFile, OriginProjectFolder,
    OriginSearchPath, OriginDcuOutput, OriginLibrary, OpenFolder, RemoveFromPath, MoveFirst, MoveLast, DeleteCompiled,
    Refresh, ShowAll, Close, Summary, SummaryNone, Uncertain, Reading, NoProject, NoServer, NoAnswer, PathDone,
    PathNotFound, PathFailed, NotInSearchPath, ConfirmRemove, ConfirmDelete, Deleted, DeleteFailed, ReportOutdated);

  TAtlasUnitSourcesStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasUnitSourcesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasUnitSourcesTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasUnitSourcesTextId] of string = (
    ('Suchpfad-Doktor: %s',
     'Unit',
     'Ordner',
     '.pas',
     '.dcu',
     'Rolle',
     'Hinweis',
     'gewinnt',
     'außerdem',
     'nicht gefunden',
     'liegt mehrfach auf den Pfaden',
     '.dcu ohne .pas im Pfad',
     '.dcu ist älter als eine später gefundene .pas',
     'Projektdatei',
     'Projektordner',
     'Suchpfad',
     'DCU-Ausgabe',
     'Bibliothekspfad',
     'Ordner öffnen',
     'Aus dem Suchpfad nehmen',
     'Nach vorn',
     'Nach hinten',
     '.dcu löschen …',
     'Aktualisieren',
     'Auch Units ohne Auffälligkeit',
     'Schließen',
     '%d Auffälligkeiten in %d untersuchten Units.',
     'Keine Auffälligkeiten in %d untersuchten Units.',
     'Unsicher: %d Ordner mit offenem Makro wurden nicht gelesen.',
     'Lese die Fundorte der Units …',
     'Suchpfad-Doktor: Es ist kein Projekt geöffnet.',
     'Suchpfad-Doktor: Der Server läuft nicht.',
     'Suchpfad-Doktor: Keine Antwort vom Server (Projekt noch nicht geladen?).',
     'Suchpfad geändert. Das Projekt ist noch nicht gespeichert; danach „Aktualisieren“.',
     'Der Ordner steht nicht im Suchpfad des Projekts.',
     'Der Suchpfad ließ sich nicht ändern.',
     'Dieser Fund kommt nicht über den Suchpfad des Projekts.',
     'Den Ordner %s aus dem Suchpfad des Projekts nehmen?',
     'Die Datei %s löschen? Der Compiler erzeugt sie beim nächsten Build neu.',
     'Gelöscht: %s',
     'Die Datei ließ sich nicht löschen: %s',
     'Der Bericht ist nicht mehr aktuell; „Aktualisieren“ liest ihn neu.'),
    ('Search path doctor: %s',
     'Unit',
     'Folder',
     '.pas',
     '.dcu',
     'Role',
     'Note',
     'wins',
     'also',
     'not found',
     'found more than once on the paths',
     '.dcu without .pas on the path',
     '.dcu is older than a .pas found later',
     'Project file',
     'Project folder',
     'Search path',
     'DCU output',
     'Library path',
     'Open folder',
     'Remove from search path',
     'Move to front',
     'Move to back',
     'Delete .dcu…',
     'Refresh',
     'Also units without findings',
     'Close',
     '%d findings in %d examined units.',
     'No findings in %d examined units.',
     'Uncertain: %d folders with an open macro were not read.',
     'Reading where the units are found…',
     'Search path doctor: no project is open.',
     'Search path doctor: the server is not running.',
     'Search path doctor: no answer from the server (project not loaded yet?).',
     'Search path changed. The project is not saved yet; then "Refresh".',
     'The folder is not in the search path of the project.',
     'The search path could not be changed.',
     'This find does not come from the search path of the project.',
     'Remove the folder %s from the search path of the project?',
     'Delete the file %s? The compiler creates it again on the next build.',
     'Deleted: %s',
     'The file could not be deleted: %s',
     'The report is out of date; "Refresh" reads it again.'));

class function TAtlasUnitSourcesStrings.Text(AId: TAtlasUnitSourcesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasUnitSourcesStrings.Fmt(AId: TAtlasUnitSourcesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
