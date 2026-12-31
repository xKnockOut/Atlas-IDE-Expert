/// <summary>Einstellungen zu Anbieter, Modell und Grenzen der Assistenten, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Assistants.Ai.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

const
  /// <summary>Werte für assistants.provider; der erste heißt „keiner“.</summary>
  cAssistantsProviderNames: array[0..2] of string = ('none', 'anthropic', 'openai-compatible');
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

  /// <summary>Zugang zu TAtlasAiValues.</summary>
  TAtlasAiSettings = class(TAtlasModuleSettings<TAtlasAiValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasAiValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasAiValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils;

const
  /// <summary>Grenzen und Vorgabe für assistants.contextLines.</summary>
  cMinAssistantsContextLines = 10;
  cMaxAssistantsContextLines = 200;
  /// <summary>Grenzen und Vorgabe für assistants.dailyLimit.</summary>
  cMinAssistantsDailyLimit = 1;
  cMaxAssistantsDailyLimit = 100000;
  /// <summary>Vorgabe für assistants.model: kleines, schnelles Modell des ersten Anbieters.</summary>
  cDefaultAssistantsModel = 'claude-haiku-5-5';
  /// <summary>Vorgabe für assistants.openaiCompatible.url: lokaler Server auf dem üblichen Port.</summary>
  cDefaultAssistantsOpenAiUrl = 'http://localhost:1234/v1';
  /// <summary>Mindestwert für assistants.openaiCompatible.timeoutMs.</summary>
  cMinAssistantsOpenAiTimeoutMs = 500;

{ TAtlasAiSettings }

class procedure TAtlasAiSettings.Exchange(var AValues: TAtlasAiValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('AssistantsInlineSuggestions', AValues.AssistantsInlineSuggestions);
  AIo.Text('AssistantsProvider', AValues.AssistantsProvider);
  AIo.Text('AssistantsModel', AValues.AssistantsModel);
  AIo.Number('AssistantsContextLines', AValues.AssistantsContextLines);
  AIo.Text('AssistantsExclude', AValues.AssistantsExclude);
  AIo.Number('AssistantsDailyLimit', AValues.AssistantsDailyLimit);
  AIo.Text('AssistantsOpenAiUrl', AValues.AssistantsOpenAiUrl);
  AIo.Text('AssistantsOpenAiModel', AValues.AssistantsOpenAiModel);
  AIo.Number('AssistantsOpenAiTimeoutMs', AValues.AssistantsOpenAiTimeoutMs);
end;

class procedure TAtlasAiSettings.Normalize(var AValues: TAtlasAiValues);
begin
  AValues.AssistantsProvider := Choice(AValues.AssistantsProvider, cAssistantsProviderNames);
  AValues.AssistantsModel := Trim(AValues.AssistantsModel);
  if AValues.AssistantsModel = '' then
  begin
    AValues.AssistantsModel := cDefaultAssistantsModel;
  end;
  AValues.AssistantsContextLines := EnsureRange(AValues.AssistantsContextLines, cMinAssistantsContextLines,
    cMaxAssistantsContextLines);
  AValues.AssistantsExclude := Trim(AValues.AssistantsExclude);
  AValues.AssistantsDailyLimit := EnsureRange(AValues.AssistantsDailyLimit, cMinAssistantsDailyLimit,
    cMaxAssistantsDailyLimit);
  AValues.AssistantsOpenAiUrl := Trim(AValues.AssistantsOpenAiUrl);
  if AValues.AssistantsOpenAiUrl = '' then
  begin
    AValues.AssistantsOpenAiUrl := cDefaultAssistantsOpenAiUrl;
  end;
  AValues.AssistantsOpenAiModel := Trim(AValues.AssistantsOpenAiModel);
  AValues.AssistantsOpenAiTimeoutMs := EnsureRange(AValues.AssistantsOpenAiTimeoutMs, cMinAssistantsOpenAiTimeoutMs,
    cMaxAssistantsOpenAiTimeoutMs);
end;

end.
