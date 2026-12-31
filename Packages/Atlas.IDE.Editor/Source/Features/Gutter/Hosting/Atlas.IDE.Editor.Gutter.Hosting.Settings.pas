/// <summary>Einstellungen der Atlas-Spalte in der Zeilenleiste, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Editor.Gutter.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Atlas-Spalte.</summary>
  TAtlasGutterColumnValues = record
    /// <summary>Problemsymbole in der Spalte (#768, editor.gutterColumn.problems).</summary>
    GutterColumnProblems: Boolean;
    /// <summary>Glühbirne für Code-Aktionen der Cursorzeile (#768, editor.gutterColumn.codeActions).</summary>
    GutterColumnCodeActions: Boolean;
    /// <summary>„überschreibt“/„wird überschrieben“ an Methoden (#768, editor.gutterColumn.overrides).</summary>
    GutterColumnOverrides: Boolean;
  end;

  /// <summary>Zugang zu TAtlasGutterColumnValues.</summary>
  TAtlasGutterColumnSettings = class(TAtlasModuleSettings<TAtlasGutterColumnValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasGutterColumnValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasGutterColumnSettings }

class procedure TAtlasGutterColumnSettings.Exchange(
  var AValues: TAtlasGutterColumnValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('GutterColumnProblems', AValues.GutterColumnProblems);
  AIo.Flag('GutterColumnCodeActions', AValues.GutterColumnCodeActions);
  AIo.Flag('GutterColumnOverrides', AValues.GutterColumnOverrides);
end;

end.
