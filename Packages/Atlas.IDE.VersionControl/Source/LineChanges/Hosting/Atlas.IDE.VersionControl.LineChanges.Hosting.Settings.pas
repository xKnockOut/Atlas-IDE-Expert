/// <summary>Einstellungen der Änderungen im Editor, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Änderungen im Editor.</summary>
  TAtlasLineChangesValues = record
    /// <summary>Klick auf eine Änderungsmarke zeigt den alten Stand über dem Code statt in einem kleinen Fenster (#898,
    /// editor.gitInlineDiff).</summary>
    GitInlineDiff: Boolean;
    /// <summary>Zeilenhistorie am Ende der Cursorzeile (#507, editor.gitBlame).</summary>
    GitBlame: Boolean;
  end;

  /// <summary>Zugang zu TAtlasLineChangesValues.</summary>
  TAtlasLineChangesSettings = class(TAtlasModuleSettings<TAtlasLineChangesValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasLineChangesValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasLineChangesSettings }

class procedure TAtlasLineChangesSettings.Exchange(
  var AValues: TAtlasLineChangesValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('GitInlineDiff', AValues.GitInlineDiff);
  AIo.Flag('GitBlame', AValues.GitBlame);
end;

end.
