/// <summary>Texte der Hilfeseiten (#1886) auf Deutsch und Englisch.</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Help.Topics.Internals.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasHelpTopicTextId = (LocalDocsMissing);

  TAtlasHelpTopicStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base, Platzhalter wie Format.</summary>
    class function Fmt(AId: TAtlasHelpTopicTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasHelpTopicTextId] of string = (
    ('Die installierte Doku fehlt (%s); Atlas öffnet die Doku auf GitHub.'),
    ('The installed documentation is missing (%s); Atlas opens the documentation on GitHub.'));

{ TAtlasHelpTopicStrings }

class function TAtlasHelpTopicStrings.Fmt(AId: TAtlasHelpTopicTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
