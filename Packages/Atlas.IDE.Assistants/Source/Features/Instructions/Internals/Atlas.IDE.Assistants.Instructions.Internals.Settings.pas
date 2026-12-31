/// <summary>Einstellungen zu Anweisungsdateien, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Assistants.Instructions.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Anweisungsdateien.</summary>
  TAtlasInstructionsValues = record
    /// <summary>assistants.instructionsHint (#2615): Hinweis in der Meldungsansicht, wenn nach dem Speichern der
    /// atlas.json der Abschnitt in einer Anweisungsdatei für KI-Assistenten veraltet ist.</summary>
    AssistantsInstructionsHint: Boolean;
  end;

  /// <summary>Zugang zu TAtlasInstructionsValues.</summary>
  TAtlasInstructionsSettings = class(TAtlasModuleSettings<TAtlasInstructionsValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasInstructionsValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasInstructionsSettings }

class procedure TAtlasInstructionsSettings.Exchange(
  var AValues: TAtlasInstructionsValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('AssistantsInstructionsHint', AValues.AssistantsInstructionsHint);
end;

end.
