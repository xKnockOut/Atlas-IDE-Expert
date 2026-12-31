/// <summary>Einstellungen der Vorlagen, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Templates.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Vorlagen.</summary>
  TAtlasTemplatesValues = record
    /// <summary>Mitgelieferte Atlas-Vorlagen atodo, atest, afield (#2656, editor.templateScripts.builtins).</summary>
    TemplateBuiltins: Boolean;
  end;

  /// <summary>Zugang zu TAtlasTemplatesValues.</summary>
  TAtlasTemplatesSettings = class(TAtlasModuleSettings<TAtlasTemplatesValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasTemplatesValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasTemplatesSettings }

class procedure TAtlasTemplatesSettings.Exchange(var AValues: TAtlasTemplatesValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('TemplateBuiltins', AValues.TemplateBuiltins);
end;

end.
