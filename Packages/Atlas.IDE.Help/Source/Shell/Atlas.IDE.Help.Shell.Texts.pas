/// <summary>Oberflächentexte des Moduls Hilfe (#1886) auf Deutsch und Englisch (#1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Help.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasHelpTextId = (
    SettingsHelpSource, SettingsHelpOnline, SettingsHelpLocal, KeyFindingHelp, ModuleName);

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
    ('Quelle der Hilfe',
     'Doku auf GitHub zur installierten Version',
     'Mit Atlas installierte Doku (ohne Netz)',
     'Hilfe zum Atlas-Befund (F1)',
     'Hilfe'),
    ('Help source',
     'Documentation on GitHub for the installed version',
     'Documentation installed with Atlas (offline)',
     'Help for the Atlas finding (F1)',
     'Help'));

{ TAtlasHelpStrings }

class function TAtlasHelpStrings.Text(AId: TAtlasHelpTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

end.
