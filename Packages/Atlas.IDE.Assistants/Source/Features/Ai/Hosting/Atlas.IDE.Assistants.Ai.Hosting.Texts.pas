/// <summary>Ansichtstexte des Features Ai (Einstellungen, Seite bei Smart CodeInsight) auf Deutsch und Englisch (#1888,
/// #3093).</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Kerntexte bleiben in
/// `Atlas.Plugin.Localization.Strings`.</remarks>
unit Atlas.IDE.Assistants.Ai.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasAiViewTextId = (
    BridgeNotReady, FrameProvider, FrameToday, FrameOpenAtlas, FrameHint, SettingsInline, SettingsProvider,
    ProviderNone, SettingsModel, SettingsContextLines, SettingsExclude, SettingsDailyLimit, SettingsPrivacy,
    KeyStore, KeyDelete, KeyPresent, KeyMissing, KeyPromptTitle, KeyPromptLabel, SettingsOpenAiUrl,
    SettingsOpenAiModel, SettingsOpenAiTimeout, ModelsButton, ModelsRunning, ProbeButton, ProbeRunning,
    SettingsTextSource, TextSourceIde, TextSourceOwn, TextSourceNone, SettingsIdeProvider, SettingsIdeProviderName,
    IdeProvidersButton, IdeOptionsButton, IdeProvidersNone, IdeProviderLine, IdeProviderActive, IdeProviderOff,
    FeatureChat, FeatureInstruction, FeatureModels, SettingsRegisterInIde, IdeOptionsMissing, SettingsFinishCheck,
    ProviderAnthropic, ProviderOpenAi, KeyNoProvider);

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
     'Anbieter, Modell, Schlüssel und Tagesgrenze stehen auf der Seite Atlas › KI-Assistenten.',
     'KI-Schattentext: nach Enter Vorschläge vom KI-Anbieter, wenn kein gelernter passt',
     'KI-Anbieter',
     'Keiner',
     'Modell (Name beim Anbieter)',
     'Zeilen vor der Schreibmarke, die mitgehen',
     'Nie senden für Dateien (Masken mit * und ?, getrennt durch ;)',
     'Höchstens Anfragen je Tag',
     'Atlas schickt den Ausschnitt um die Schreibmarke und die Köpfe der Klasse an den gewählten Anbieter. ' +
     'Der Schlüssel liegt nur im Anmeldespeicher von Windows.',
     'Schlüssel hinterlegen …',
     'Schlüssel entfernen',
     'Schlüssel für %s hinterlegt',
     'Kein Schlüssel für %s hinterlegt',
     'Schlüssel für %s',
     'API-Schlüssel (wird verdeckt eingegeben)',
     'Adresse des OpenAI-kompatiblen Servers (bis /v1)',
     'Modell beim OpenAI-kompatiblen Server',
     'Zeitlimit je Anfrage in ms (OpenAI-kompatibel)',
     'Modelle abrufen',
     'Modelle werden abgerufen …',
     'Verbindung testen',
     'Verbindung wird getestet …',
     'Quelle für einfache Aufgaben (z. B. Issue zusammenfassen)',
     'Anbieter der IDE, sonst der eigene',
     'Eigener Anbieter, sonst der der IDE',
     'Keine',
     'KI-Anbieter der IDE (Smart CodeInsight) für einfache Aufgaben mitbenutzen',
     'Anbieter der IDE (leer = erster aktive)',
     'Anbieter der IDE …',
     'Smart CodeInsight öffnen',
     'Die IDE meldet keine KI-Anbieter (Smart CodeInsight gibt es ab Delphi 12.2).',
     '%s: %s, %s',
     'aktiv',
     'aus',
     'Chat',
     'Anweisung',
     'Modelle',
     'Eigenen Anbieter bei Smart CodeInsight der IDE anmelden („Atlas (…)“)',
     'Die Optionen der IDE ließen sich nicht öffnen; Tools › Optionen › Smart CodeInsight von Hand wählen.',
     'Checkliste beim Beenden eines Issues einschätzen (Punkte und geänderte Zeilen gehen an den KI-Anbieter)',
     'Anthropic-API',
     'OpenAI-kompatibel (lokal oder eigener Server)',
     'Erst einen KI-Anbieter wählen'),
    ('Atlas: no own AI provider set up (Options › Atlas › AI assistants).',
     'Provider: %s',
     'Today %d of %d requests',
     'Set up in Atlas …',
     'Provider, model, key and daily limit are on the page Atlas › AI assistants.',
     'AI ghost text: suggestions from the AI provider after Enter when no learned one fits',
     'AI provider',
     'None',
     'Model (name at the provider)',
     'Lines before the cursor that are sent',
     'Never send for files (masks with * and ?, separated by ;)',
     'At most requests per day',
     'Atlas sends the code around the cursor and the declarations of the class to the chosen provider. ' +
     'The key is kept only in the Windows credential store.',
     'Store key …',
     'Remove key',
     'Key for %s stored',
     'No key stored for %s',
     'Key for %s',
     'API key (entered hidden)',
     'Address of the OpenAI-compatible server (up to /v1)',
     'Model at the OpenAI-compatible server',
     'Time limit per request in ms (OpenAI-compatible)',
     'Fetch models',
     'Fetching models …',
     'Test connection',
     'Testing connection …',
     'Source for simple tasks (e.g. summarize an issue)',
     'IDE provider, otherwise the own one',
     'Own provider, otherwise the IDE one',
     'None',
     'Use the IDE''s AI provider (Smart CodeInsight) for simple tasks',
     'IDE provider (empty = first active one)',
     'IDE providers …',
     'Open Smart CodeInsight',
     'The IDE reports no AI providers (Smart CodeInsight needs Delphi 12.2 or later).',
     '%s: %s, %s',
     'active',
     'off',
     'Chat',
     'Instruction',
     'Models',
     'Register own provider with the IDE''s Smart CodeInsight ("Atlas (…)")',
     'The IDE options could not be opened; choose Tools › Options › Smart CodeInsight by hand.',
     'Assess the checklist when ending an issue (items and changed lines go to the AI provider)',
     'Anthropic API',
     'OpenAI-compatible (local or own server)',
     'Choose an AI provider first'));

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
