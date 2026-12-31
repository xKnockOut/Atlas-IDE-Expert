/// <summary>Einstellungen zum Zugang der Assistenten, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Assistants.Access.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Zugang der Assistenten.</summary>
  TAtlasAssistantsAccessValues = record
    /// <summary>assistants.link.shareSelection (#2377): Auswahl im Editor laufend an den Assistenten melden.
    /// </summary>
    AssistantsLinkShareSelection: Boolean;
    /// <summary>assistants.link.diffPreview (#2377): Vorschläge des Assistenten als Vergleich zeigen und erst nach
    /// der Entscheidung antworten; aus = openDiff wird nicht angeboten.</summary>
    AssistantsLinkDiffPreview: Boolean;
    /// <summary>assistants.editHoldModified (#2605): Änderungen von KI-Assistenten an ungespeichert geänderten
    /// Dateien zurückhalten, bis der Benutzer entscheidet; aus = ablehnen wie bisher.</summary>
    AssistantsEditHoldModified: Boolean;
  end;

  /// <summary>Zugang zu TAtlasAssistantsAccessValues.</summary>
  TAtlasAssistantsAccessSettings = class(TAtlasModuleSettings<TAtlasAssistantsAccessValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasAssistantsAccessValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasAssistantsAccessSettings }

class procedure TAtlasAssistantsAccessSettings.Exchange(
  var AValues: TAtlasAssistantsAccessValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('AssistantsLinkShareSelection', AValues.AssistantsLinkShareSelection);
  AIo.Flag('AssistantsLinkDiffPreview', AValues.AssistantsLinkDiffPreview);
  AIo.Flag('AssistantsEditHoldModified', AValues.AssistantsEditHoldModified);
end;

end.
