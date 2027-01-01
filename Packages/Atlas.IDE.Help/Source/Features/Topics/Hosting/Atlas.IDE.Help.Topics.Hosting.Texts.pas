/// <summary>Texte zur Quelle der Hilfe im Optionsdialog (#1886) auf Deutsch und Englisch.</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Help.Topics.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasHelpSourceTextId = (Source, Online, Local);

  TAtlasHelpSourceStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasHelpSourceTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasHelpSourceTextId] of string = (
    ('Quelle der Hilfe',
     'Doku auf GitHub zur installierten Version',
     'Mit Atlas installierte Doku (ohne Netz)'),
    ('Help source',
     'Documentation on GitHub for the installed version',
     'Documentation installed with Atlas (offline)'));

{ TAtlasHelpSourceStrings }

class function TAtlasHelpSourceStrings.Text(AId: TAtlasHelpSourceTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
