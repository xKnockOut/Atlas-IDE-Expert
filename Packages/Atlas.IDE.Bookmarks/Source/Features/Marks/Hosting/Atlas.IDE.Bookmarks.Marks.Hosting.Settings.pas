/// <summary>Einstellungen der Anzeige von Lesezeichen (bookmarks.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Anzeige der Lesezeichen.</summary>
  TAtlasMarksViewValues = record
    /// <summary>Codevorschau beim Überfahren von Lesezeichen und Notizen (#2560, bookmarks.hoverPreview).</summary>
    BookmarksHoverPreview: Boolean;
  end;

  /// <summary>Zugang zu TAtlasMarksViewValues.</summary>
  TAtlasMarksViewSettings = class(TAtlasModuleSettings<TAtlasMarksViewValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasMarksViewValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasMarksViewSettings }

class procedure TAtlasMarksViewSettings.Exchange(var AValues: TAtlasMarksViewValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BookmarksHoverPreview', AValues.BookmarksHoverPreview);
end;

end.
