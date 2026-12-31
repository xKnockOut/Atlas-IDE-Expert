/// <summary>Einstellungen zu Anbieter, Modell und Grenzen der Assistenten, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema. Ein leeres Modell und
/// eine leere Adresse ersetzt diese Unit durch ihre Vorgaben.
/// </remarks>
unit Atlas.IDE.Assistants.Ai.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.IDE.Assistants.Ai.Contract.Settings;

type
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
  /// <summary>Grenzen für assistants.contextLines.</summary>
  cMinAssistantsContextLines = 10;
  cMaxAssistantsContextLines = 200;
  /// <summary>Grenzen für assistants.dailyLimit.</summary>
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
