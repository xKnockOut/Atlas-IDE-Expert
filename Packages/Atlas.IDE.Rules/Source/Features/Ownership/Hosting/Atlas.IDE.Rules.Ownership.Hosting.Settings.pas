/// <summary>Einstellungen der Besitzhinweise, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Rules.Ownership.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Besitzhinweise.</summary>
  TAtlasOwnershipValues = record
    /// <summary>Marke „Wer gibt das frei?“ am Zeilenende jeder Erzeugung T.Create(…) (#1877,
    /// editor.ownershipHints); Vorgabe aus, aus = keine Anfrage an den Server.</summary>
    OwnershipHints: Boolean;
    /// <summary>Nur gelbe und rote Marken „Wer gibt das frei?“ (#1877, editor.ownershipHints.onlyProblems).</summary>
    OwnershipHintsOnlyProblems: Boolean;
  end;

  /// <summary>Zugang zu TAtlasOwnershipValues.</summary>
  TAtlasOwnershipSettings = class(TAtlasModuleSettings<TAtlasOwnershipValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasOwnershipValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasOwnershipSettings }

class procedure TAtlasOwnershipSettings.Exchange(var AValues: TAtlasOwnershipValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('OwnershipHints', AValues.OwnershipHints);
  AIo.Flag('OwnershipHintsOnlyProblems', AValues.OwnershipHintsOnlyProblems);
end;

end.
