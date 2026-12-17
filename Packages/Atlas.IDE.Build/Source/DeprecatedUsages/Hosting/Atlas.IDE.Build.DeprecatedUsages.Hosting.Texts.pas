/// <summary>Oberflächentexte des Fensters „Veraltete Aufrufe“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Oberflächentexte des Fensters „Veraltete Aufrufe“ (#568) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.DeprecatedUsages.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasDeprecatedTextId = (
    Title, ColumnSymbol, ColumnUses, ColumnReplacement, ColumnState, ColumnPlace, ColumnSource, Replace, JumpTo,
    Close, SourceIndex, SourceBuild, Summary, NoUsages, StateReplaced, StateNoReplacement, StateReplaceable,
    ReplacedNote, CancelledNote, FailedNote, PreviewTitle, PreviewHint, PreviewApply, UndoAction, NoProject,
    NoServer, NoAnswer, NoFiles);

  TAtlasDeprecatedStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasDeprecatedTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasDeprecatedTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasDeprecatedTextId] of string = (
    ('Veraltete Aufrufe: %s',
     'Veraltetes Symbol',
     'Verwendungen',
     'Ersatz',
     'Status',
     'Stelle',
     'Quelle',
     'Alle ersetzen …',
     'Zur Stelle',
     'Schließen',
     'Index',
     'Build',
     '%d Symbole mit %d Verwendungen.',
     'Keine veralteten Aufrufe gefunden.',
     'ersetzt',
     'kein eindeutiger Ersatz',
     'bereit',
     'Ersetzt. Strg+Z in der Datei nimmt nur deren Ersetzungen zurück.',
     'Nichts ersetzt: Vorschau abgelehnt.',
     'Nichts ersetzt: Die Änderung ließ sich nicht anwenden (siehe Meldungsansicht).',
     'Veraltete Aufrufe ersetzen',
     '%s durch %s ersetzen: %d Stellen.',
     'Alle ersetzen',
     'Atlas: Veraltete Aufrufe ersetzen',
     'Veraltete Aufrufe: Es ist kein Projekt geöffnet.',
     'Veraltete Aufrufe: Der Server läuft nicht.',
     'Veraltete Aufrufe: Keine Antwort vom Server.',
     'Veraltete Aufrufe: Das Projekt hat keine Quelltexte.'),
    ('Deprecated calls: %s',
     'Deprecated symbol',
     'Uses',
     'Replacement',
     'State',
     'Place',
     'Source',
     'Replace all…',
     'Go to',
     'Close',
     'index',
     'build',
     '%d symbols with %d uses.',
     'No deprecated calls found.',
     'replaced',
     'no unambiguous replacement',
     'ready',
     'Replaced. Ctrl+Z in a file undoes only that file''s replacements.',
     'Nothing replaced: preview declined.',
     'Nothing replaced: the change could not be applied (see the message view).',
     'Replace deprecated calls',
     'Replace %s with %s: %d places.',
     'Replace all',
     'Atlas: Replace deprecated calls',
     'Deprecated calls: no project is open.',
     'Deprecated calls: the server is not running.',
     'Deprecated calls: no answer from the server.',
     'Deprecated calls: the project has no source files.'));

class function TAtlasDeprecatedStrings.Text(AId: TAtlasDeprecatedTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasDeprecatedStrings.Fmt(AId: TAtlasDeprecatedTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
