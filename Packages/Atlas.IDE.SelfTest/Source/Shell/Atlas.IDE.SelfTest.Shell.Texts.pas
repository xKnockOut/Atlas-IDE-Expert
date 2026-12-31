/// <summary>Oberflächentexte des Moduls Selbsttest (#3638) auf Deutsch und Englisch (#1455).</summary>
/// <remarks>
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu, ein Sprachwechsel braucht daher
/// keine eigene Meldung. Kerntexte bleiben in `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.SelfTest.Shell.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasSelfTestTextId = (
    ModuleName, CommandShow, CommandShowHint);

  TAtlasSelfTestStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche (bei jedem Aufruf neu gelesen).</summary>
    class function Text(AId: TAtlasSelfTestTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasSelfTestTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasSelfTestTextId] of string = (
    ('Selbsttest',
     'Selbsttest',
     'Zeigt das Fenster Atlas-Selbsttest: Szenarien, die die IDE bedienen und prüfen, was Atlas anzeigt.'),
    ('Self-test',
     'Self-test',
     'Shows the Atlas Self-test window: scenarios that drive the IDE and check what Atlas shows.'));

{ TAtlasSelfTestStrings }

class function TAtlasSelfTestStrings.Text(AId: TAtlasSelfTestTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasSelfTestStrings.Fmt(AId: TAtlasSelfTestTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
