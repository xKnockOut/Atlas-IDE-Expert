/// <summary>Texte von „Herkunft einer Ausgabe“ auf Deutsch und Englisch.</summary>
/// <remarks>Dialog, Ergebnisliste und Hinweise der Herkunft einer Ausgabe (#2613). Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder
/// Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Search.OutputSource.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasOutputTextId = (
    Title, Hint, Search, Cancel, ListTitle, NoServer, NoHits, NoResults);

  TAtlasOutputStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasOutputTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasOutputTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasOutputTextId] of string = (
    ('Herkunft einer Ausgabe',
     'Ausgabe einfügen, wie ein Programm sie geschrieben hat (Logzeilen, Fehlermeldung). Jede Zeile wird ' +
       'einzeln gesucht, auch in der anderen Sprache der Texttabellen. Strg+Enter sucht.',
     'Suchen',
     'Abbrechen',
     'Herkunft der Ausgabe · %d von %d Zeilen zugeordnet',
     'Herkunft einer Ausgabe: Der Atlas-Server läuft nicht.',
     'Herkunft einer Ausgabe: Kein Muster in %d Units des Projekts erzeugt diese Ausgabe.',
     'Herkunft einer Ausgabe: Das Ergebnisfenster ist nicht verfügbar.'),
    ('Find source of output',
     'Paste output as a program wrote it (log lines, error message). Each line is searched on its own, also in ' +
       'the other language of text tables. Ctrl+Enter searches.',
     'Search',
     'Cancel',
     'Output source · %d of %d lines traced',
     'Find source of output: the Atlas server is not running.',
     'Find source of output: no pattern in %d project units produces this output.',
     'Find source of output: the results window is not available.'));

{ TAtlasOutputStrings }

class function TAtlasOutputStrings.Text(AId: TAtlasOutputTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasOutputStrings.Fmt(AId: TAtlasOutputTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
