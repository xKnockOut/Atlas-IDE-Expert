/// <summary>Texte des Features Ai (KI-Anbieter, Schattentext, Fehler) auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte des Features Ai (KI-Anbieter, Schattentext, Fehler) auf Deutsch und Englisch (#1888, #3093).
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Ai.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasAiTextId = (
    ProviderAnthropic, KeyNoProvider, GhostStatus, GhostHint, GhostNoKey, GhostLimit, GhostFailed, AiErrorNoKey,
    AiErrorUnreachable, AiErrorTimeout, AiErrorUnauthorized, AiErrorModelMissing, AiErrorRateLimited,
    AiErrorServerError, AiErrorBadAnswer, AiErrorCancelled, AiErrorRefused, AiErrorRejected, ProviderOpenAi,
    ModelsFound, ModelsFailed, ProbeOk, ProbeSlow, ProbeFailed);

  TAtlasAiStrings = class
  public
    /// <summary>Text AId in der Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasAiTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasAiTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasAiTextId] of string = (
    ('Anthropic-API',
     'Erst einen KI-Anbieter wählen',
     'KI-Vorschlag',
     'Vorschlag vom KI-Anbieter (%s), gegen den Index geprüft; Anfragen heute: %d',
     'KI-Schattentext: Für %s ist kein Schlüssel hinterlegt (Optionen > KI-Assistenten).',
     'KI-Schattentext: Tagesgrenze von %d Anfragen erreicht.',
     'KI-Schattentext: %s',
     'kein Schlüssel hinterlegt',
     'Anbieter nicht erreichbar',
     'keine Antwort in der Zeitgrenze',
     'Schlüssel abgelehnt',
     'Modell beim Anbieter unbekannt',
     'Anbieter ausgelastet oder Grenze erreicht',
     'Fehler beim Anbieter',
     'Antwort nicht lesbar',
     'abgebrochen',
     'Anbieter hat die Antwort verweigert',
     'Anfrage vom Anbieter abgelehnt',
     'OpenAI-kompatibel (lokal oder eigener Server)',
     '%d Modelle gefunden; eins auswählen',
     'Keine Modellliste (%s); Namen von Hand eintragen',
     'Antwort in %s s, Modell %s',
     'Antwort in %s s, Modell %s; langsamer als die Tipppause (%d ms)',
     'Keine Antwort: %s'),
    ('Anthropic API',
     'Choose an AI provider first',
     'AI suggestion',
     'Suggestion from the AI provider (%s), checked against the index; requests today: %d',
     'AI ghost text: no key stored for %s (Options > AI assistants).',
     'AI ghost text: daily limit of %d requests reached.',
     'AI ghost text: %s',
     'no key stored',
     'provider not reachable',
     'no answer within the time limit',
     'key rejected',
     'model unknown at the provider',
     'provider busy or limit reached',
     'error at the provider',
     'answer not readable',
     'cancelled',
     'provider refused to answer',
     'request rejected by the provider',
     'OpenAI-compatible (local or own server)',
     '%d models found; pick one',
     'No model list (%s); enter the name by hand',
     'Answer in %s s, model %s',
     'Answer in %s s, model %s; slower than the typing pause (%d ms)',
     'No answer: %s'));

{ TAtlasAiStrings }

class function TAtlasAiStrings.Text(AId: TAtlasAiTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasAiStrings.Fmt(AId: TAtlasAiTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

end.
