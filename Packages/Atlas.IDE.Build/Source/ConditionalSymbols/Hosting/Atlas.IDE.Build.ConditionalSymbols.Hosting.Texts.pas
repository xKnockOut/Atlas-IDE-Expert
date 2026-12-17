/// <summary>Oberflächentexte des Fensters „Bedingte Symbole“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Bedingte Symbole“ (#572) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.ConditionalSymbols.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasConditionalTextId = (
    Title, ColumnSymbol, ColumnStatus, ColumnQueries, ColumnSetBy, StatusOk, StatusUnknown, StatusUnused,
    SetByCompiler, SetByOptionsAll, SetByOptionsSome, SetByDefine, SetByExternal, SetByNothing, JumpQuery,
    JumpDefinition, Refresh, ShowAll, Close, Summary, SummaryNone, Uncertain, Reading, NoProject, NoServer, NoAnswer,
    NoPlace);

  TAtlasConditionalStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasConditionalTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasConditionalTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasConditionalTextId] of string = (
    ('Bedingte Symbole: %s',
     'Symbol',
     'Befund',
     'Abfragen',
     'Gesetzt durch',
     'in Ordnung',
     'unbekannt',
     'nie abgefragt',
     'Compiler',
     'Projektoptionen (alle Konfigurationen)',
     'Projektoptionen (%d von %d Konfigurationen)',
     '{$DEFINE} (%d)',
     'conditionals.external',
     '–',
     'Zur ersten Abfrage',
     'Zur Definition',
     'Aktualisieren',
     'Auch Symbole ohne Befund',
     'Schließen',
     '%d Auffälligkeiten in %d Dateien.',
     'Keine Auffälligkeiten in %d Dateien.',
     'Unsicher: Eine Include-Datei war nicht lesbar; Symbole darin sind unbekannt und werden dort nicht gemeldet.',
     'Lese die bedingten Symbole des Projekts …',
     'Bedingte Symbole: Es ist kein Projekt geöffnet.',
     'Bedingte Symbole: Der Server läuft nicht.',
     'Bedingte Symbole: Keine Antwort vom Server.',
     'Zu diesem Symbol gibt es keine Stelle im Quelltext (nur in den Projektoptionen oder von außen).'),
    ('Conditional symbols: %s',
     'Symbol',
     'Finding',
     'Tests',
     'Set by',
     'ok',
     'unknown',
     'never tested',
     'compiler',
     'project options (all configurations)',
     'project options (%d of %d configurations)',
     '{$DEFINE} (%d)',
     'conditionals.external',
     '–',
     'Go to first test',
     'Go to definition',
     'Refresh',
     'Also symbols without a finding',
     'Close',
     '%d findings in %d files.',
     'No findings in %d files.',
     'Uncertain: an include file could not be read; symbols in it are unknown and are not reported there.',
     'Reading the conditional symbols of the project…',
     'Conditional symbols: no project is open.',
     'Conditional symbols: the server is not running.',
     'Conditional symbols: no answer from the server.',
     'This symbol has no place in the source code (only in the project options or from outside).'));

class function TAtlasConditionalStrings.Text(AId: TAtlasConditionalTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasConditionalStrings.Fmt(AId: TAtlasConditionalTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
