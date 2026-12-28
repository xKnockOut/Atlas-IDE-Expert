/// <summary>Einstellungen für Touren und Aufgabenliste, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Bookmarks.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Touren und Aufgabenliste.</summary>
  TAtlasBookmarksShellValues = record
    /// <summary>Code-Rundgänge (#2551, bookmarks.tours).</summary>
    BookmarksTours: Boolean;
    /// <summary>Befehl „TODOs des Projekts“ (#68, Atlas.TodoList); aus = der Befehl verschwindet.</summary>
    TodoList: Boolean;
  end;

  /// <summary>Zugang zu TAtlasBookmarksShellValues.</summary>
  TAtlasBookmarksShellSettings = class(TAtlasModuleSettings<TAtlasBookmarksShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasBookmarksShellValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasBookmarksShellSettings }

class procedure TAtlasBookmarksShellSettings.Exchange(
  var AValues: TAtlasBookmarksShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BookmarksTours', AValues.BookmarksTours);
  AIo.Flag('TodoList', AValues.TodoList);
end;

end.
