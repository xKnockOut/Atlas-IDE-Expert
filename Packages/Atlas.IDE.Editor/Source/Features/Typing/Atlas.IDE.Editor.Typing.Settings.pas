/// <summary>Einstellungen der Vorschläge beim Tippen (suggestions.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Typing.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Vorschläge beim Tippen.</summary>
  TAtlasSuggestionsValues = record
    /// <summary>Absicherung nach .Create als Schattentext nach Enter (suggestions.guard, #3254).</summary>
    SuggestionsGuard: Boolean;
    /// <summary>Mindestanteil der Folge an allen Folgen des Auslösers in % (suggestions.minShare).</summary>
    SuggestionsMinShare: Integer;
    /// <summary>Mindestzahl der Stellen im Projekt (suggestions.minCount).</summary>
    SuggestionsMinCount: Integer;
  end;

  /// <summary>Zugang zu TAtlasSuggestionsValues.</summary>
  TAtlasSuggestionsSettings = class(TAtlasModuleSettings<TAtlasSuggestionsValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasSuggestionsValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasSuggestionsValues); override;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Mindestwert für suggestions.minShare.</summary>
  cMinSuggestionShare = 50;
  cMaxSuggestionShare = 100;
  /// <summary>Mindestwert für suggestions.minCount.</summary>
  cMinSuggestionCount = 2;
  cMaxSuggestionCount = 100;

{ TAtlasSuggestionsSettings }

class procedure TAtlasSuggestionsSettings.Exchange(
  var AValues: TAtlasSuggestionsValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('SuggestionsGuard', AValues.SuggestionsGuard);
  AIo.Number('SuggestionsMinShare', AValues.SuggestionsMinShare);
  AIo.Number('SuggestionsMinCount', AValues.SuggestionsMinCount);
end;

class procedure TAtlasSuggestionsSettings.Normalize(var AValues: TAtlasSuggestionsValues);
begin
  AValues.SuggestionsMinShare := EnsureRange(AValues.SuggestionsMinShare, cMinSuggestionShare, cMaxSuggestionShare);
  AValues.SuggestionsMinCount := EnsureRange(AValues.SuggestionsMinCount, cMinSuggestionCount, cMaxSuggestionCount);
end;

end.
