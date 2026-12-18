/// <summary>Ansichtstexte des Features Ai (Seite bei Smart CodeInsight) auf Deutsch und Englisch.</summary>
/// <remarks>
/// Ansichtstexte des Features Ai (Seite bei Smart CodeInsight) auf Deutsch und Englisch (#1888, #3093).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Ai.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasAiViewTextId = (
    BridgeNotReady, FrameProvider, FrameToday, FrameOpenAtlas, FrameHint);

  TAtlasAiViewStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasAiViewTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAiViewTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasAiViewTextId] of string = (
    ('Atlas: Kein eigener KI-Anbieter eingerichtet (Optionen › Atlas › KI-Assistenten).',
     'Anbieter: %s',
     'Heute %d von %d Anfragen',
     'In Atlas einrichten …',
     'Anbieter, Modell, Schlüssel und Tagesgrenze stehen auf der Seite Atlas › KI-Assistenten.'),
    ('Atlas: no own AI provider set up (Options › Atlas › AI assistants).',
     'Provider: %s',
     'Today %d of %d requests',
     'Set up in Atlas …',
     'Provider, model, key and daily limit are on the page Atlas › AI assistants.'));

{ TAtlasAiViewStrings }

class function TAtlasAiViewStrings.Text(AId: TAtlasAiViewTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAiViewStrings.Fmt(AId: TAtlasAiViewTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
