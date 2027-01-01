/// <summary>Oberflächentexte des Moduls Hilfe (#1886) auf Deutsch und Englisch (#1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Help.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasHelpTextId = (
    KeyFindingHelp, ModuleName);

  TAtlasHelpStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasHelpTextId): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasHelpTextId] of string = (
    ('Hilfe zum Atlas-Befund (F1)',
     'Hilfe'),
    ('Help for the Atlas finding (F1)',
     'Help'));

{ TAtlasHelpStrings }

class function TAtlasHelpStrings.Text(AId: TAtlasHelpTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
