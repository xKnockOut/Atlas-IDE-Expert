/// <summary>Meldung und Rückgängig-Name der Schnellbefehle auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt `TAtlasStrings.Language`; jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Editor.SlashCommands.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSlashTextId = (UndoActionSlash, SlashNoAnswer);

  TAtlasSlashTexts = class
  public
    /// <summary>Text AId in der Sprache von Atlas.</summary>
    class function Text(AId: TAtlasSlashTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSlashTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSlashTextId] of string = (
    ('Schnellbefehl',
     'Atlas: Schnellbefehl ohne Antwort des Servers (%s). Enter hinter dem Befehl versucht es erneut.'),
    ('Quick command',
     'Atlas: Quick command got no answer from the server (%s). Press Enter after the command to try again.'));

{ TAtlasSlashTexts }

class function TAtlasSlashTexts.Text(AId: TAtlasSlashTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSlashTexts.Fmt(AId: TAtlasSlashTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
