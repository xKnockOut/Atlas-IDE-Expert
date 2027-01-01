/// <summary>Einstellungen des Features Ai: Anbieter, Modell und Grenzen, mit ihren festen Werten.</summary>
/// <remarks>Gelesen und geprüft in Atlas.IDE.Assistants.Ai.Internals.Settings; außerhalb des Features erreichbar über
/// IAtlasAiServices.Settings.</remarks>
unit Atlas.IDE.Assistants.Ai.Contract.Settings;

interface

const
  /// <summary>Werte für assistants.provider; der erste heißt „keiner“.</summary>
  cAssistantsProviderNames: array[0..2] of string = ('none', 'anthropic', 'openai-compatible');
  /// <summary>Werte für assistants.textSource (#2744); der erste ist die Vorgabe.</summary>
  cAssistantsTextSources: array[0..2] of string = ('ide', 'own', 'none');
  /// <summary>Höchstwert für assistants.openaiCompatible.timeoutMs.</summary>
  cMaxAssistantsOpenAiTimeoutMs = 30000;
  /// <summary>Vorgabe für assistants.openaiCompatible.timeoutMs.</summary>
  cDefaultAssistantsOpenAiTimeoutMs = 3000;

type
  /// <summary>Einstellungen: Anbieter, Modell und Grenzen.</summary>
  TAtlasAiValues = record
    /// <summary>Schattentext-Vorschläge über einen KI-Anbieter (assistants.inlineSuggestions); aus = kein
    /// Netzverkehr.</summary>
    AssistantsInlineSuggestions: Boolean;
    /// <summary>Anbieter (assistants.provider), einer aus cAssistantsProviderNames.</summary>
    AssistantsProvider: string;
    /// <summary>Modell des Anbieters (assistants.model).</summary>
    AssistantsModel: string;
    /// <summary>Zeilen um die Schreibmarke, die an den Anbieter gehen (assistants.contextLines).</summary>
    AssistantsContextLines: Integer;
    /// <summary>Muster für Dateien, aus denen nichts gesendet wird (assistants.exclude), durch Semikolon getrennt.
    /// </summary>
    AssistantsExclude: string;
    /// <summary>Höchstzahl der Anfragen je Tag (assistants.dailyLimit).</summary>
    AssistantsDailyLimit: Integer;
    /// <summary>Adresse des OpenAI-kompatiblen Servers (assistants.openaiCompatible.url, #2056).</summary>
    AssistantsOpenAiUrl: string;
    /// <summary>Modell beim OpenAI-kompatiblen Server (assistants.openaiCompatible.model); leer = keine Anfrage.
    /// </summary>
    AssistantsOpenAiModel: string;
    /// <summary>Zeitlimit je Anfrage an den OpenAI-kompatiblen Server (assistants.openaiCompatible.timeoutMs).
    /// </summary>
    AssistantsOpenAiTimeoutMs: Integer;
  end;

implementation

end.
