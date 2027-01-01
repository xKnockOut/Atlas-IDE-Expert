/// <summary>Texte des Fensters „Atlas-Abfrage“ auf Deutsch und Englisch (#1351, #1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Search.Query.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasQueryTextId = (
    QueryCaption, QueryRun, QueryCancel, QuerySaveRule, QueryCopyCsv, QuerySavedHint, QueryInputHint, QueryHelp,
    QueryHelpIntro, QueryHelpEntities, QueryRunning, QueryStatus, QueryStatusTruncated, QueryStatusInferred,
    QueryError, QuerySuggestion, QueryNoProject, QueryNoServer, QueryFailed, QueryDisabled, QueryCancelled,
    QueryInferred, QueryCopied, QueryRuleTitle, QueryRuleName, QueryRuleDescription, QueryRuleMessage,
    QueryRuleSaved, QueryRuleBadName, QueryRuleNoProject, QueryColumnFile, QueryEmpty, QueryMoreMembers,
    SettingsQuery);

  TAtlasQueryStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache.</summary>
    class function Text(AId: TAtlasQueryTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasQueryTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasQueryTextId] of string = (
    ('Atlas-Abfrage',
     'Ausführen',
     'Abbrechen',
     'Als Regel speichern …',
     'Als CSV kopieren',
     'Gespeicherte Abfragen (queries in atlas.json)',
     'z. B. classes where inherits TForm and methods > 40 order by methods desc',
     'Hilfe',
     'So ist eine Abfrage aufgebaut:'#13#10 +
       '  <Menge> where <Bedingung> [group by <Feld>] [order by <Feld> [asc|desc]] [limit n]'#13#10#13#10 +
       'Beispiele:'#13#10'  classes where inherits TForm and methods > 40 order by methods desc limit 5'#13#10 +
       '  methods where params > 3 or complexity > 10 and callers = 0'#13#10'  units where uses System.SysUtils'#13#10 +
       '  classes where name like ''T*Frame'''#13#10 +
       '  usages where symbol = TStringList group by pattern order by count desc'#13#10#13#10 +
       'Bedingungen verknüpfen and, or und not; Vergleiche: = != < <= > >= like (mit * als Platzhalter).'#13#10 +
       'Strg+Leer zeigt passende Mengen, Felder und Namen. Enter führt aus, Doppelklick auf einen Treffer springt ' +
       'hin. Nach group by klappt der Pfeil vor einer Zeile (oder Pfeil rechts und links) ihre Stellen auf und zu. ' +
       '„Als Regel speichern …“ macht jeden Treffer zum Befund im Editor.',
     'Mengen und ihre Felder:',
     'Abfrage läuft …',
     '%d Treffer in %d ms',
     '%d von %d Treffern in %d ms',
     ', %d davon erschlossen',
     'Spalte %d: %s',
     'Vorschlag: %s',
     'Kein Projekt geöffnet.',
     'Der Atlas-Server läuft nicht.',
     'Die Abfrage ließ sich nicht ausführen.',
     'Code-Abfragen sind ausgeschaltet (query.enabled).',
     'Abgebrochen.',
     'erschlossen',
     '%d Zeilen als CSV in die Zwischenablage kopiert.',
     'Als Regel speichern',
     'Name (Regel query:<Name>)',
     'Beschreibung',
     'Meldung je Treffer, z. B. {name} hat {methods} Methoden',
     'In %s als Regel query:%s gespeichert.',
     'Der Name besteht aus Buchstaben, Ziffern, „-“, „_“ und „.“.',
     'Kein Projekt: atlas.json lässt sich nicht schreiben.',
     'Datei',
     'Keine Treffer.',
     '… und %d weitere Stellen',
     'Code-Abfragen (Fenster „Atlas-Abfrage“, MCP query_code, AtlasServer --query)'),
    ('Atlas Query',
     'Run',
     'Cancel',
     'Save as rule …',
     'Copy as CSV',
     'Saved queries (queries in atlas.json)',
     'e.g. classes where inherits TForm and methods > 40 order by methods desc',
     'Help',
     'How a query is built:'#13#10 +
       '  <set> where <condition> [group by <field>] [order by <field> [asc|desc]] [limit n]'#13#10#13#10 +
       'Examples:'#13#10'  classes where inherits TForm and methods > 40 order by methods desc limit 5'#13#10 +
       '  methods where params > 3 or complexity > 10 and callers = 0'#13#10'  units where uses System.SysUtils'#13#10 +
       '  classes where name like ''T*Frame'''#13#10 +
       '  usages where symbol = TStringList group by pattern order by count desc'#13#10#13#10 +
       'Combine conditions with and, or and not; comparisons: = != < <= > >= like (* as wildcard).'#13#10 +
       'Ctrl+Space shows matching sets, fields and names. Enter runs the query, double-clicking a match jumps ' +
       'there. After group by, the arrow in front of a row (or the right and left arrow keys) expands and collapses ' +
       'its places. “Save as rule …” turns every match into a finding in the editor.',
     'Sets and their fields:',
     'Running query …',
     '%d matches in %d ms',
     '%d of %d matches in %d ms',
     ', %d of them inferred',
     'Column %d: %s',
     'Suggestion: %s',
     'No project open.',
     'The Atlas server is not running.',
     'The query could not be run.',
     'Code queries are switched off (query.enabled).',
     'Cancelled.',
     'inferred',
     'Copied %d rows as CSV to the clipboard.',
     'Save as rule',
     'Name (rule query:<name>)',
     'Description',
     'Message per match, e.g. {name} has {methods} methods',
     'Saved in %s as rule query:%s.',
     'The name consists of letters, digits, “-”, “_” and “.”.',
     'No project: atlas.json cannot be written.',
     'File',
     'No matches.',
     '… and %d more places',
     'Code queries (window “Atlas Query”, MCP query_code, AtlasServer --query)'));

{ TAtlasQueryStrings }

class function TAtlasQueryStrings.Text(AId: TAtlasQueryTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasQueryStrings.Fmt(AId: TAtlasQueryTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
