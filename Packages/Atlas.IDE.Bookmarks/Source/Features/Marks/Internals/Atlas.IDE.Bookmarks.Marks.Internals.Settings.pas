/// <summary>Einstellungen der Lesezeichen und Notizen (bookmarks.*, notes.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Lesezeichen und Notizen.</summary>
  TAtlasMarksValues = record
    /// <summary>Lesezeichen im Repository für das Team speichern (#622, bookmarks.shared): atlas-bookmarks.json
    /// statt der lokalen .atlas-bookmarks.json neben der .dproj.</summary>
    BookmarksShared: Boolean;
    /// <summary>Sprungbereich von Strg+1…9: project oder file (#1104, bookmarks.quick.scope).</summary>
    QuickBookmarksScope: string;
    /// <summary>Vorhandene IDE-Lesezeichen 1–9 übernehmen und dort entfernen (#1104, bookmarks.quick.importIde).
    /// </summary>
    QuickBookmarksImportIde: Boolean;
    /// <summary>Stellen einer Lesezeichengruppe abhaken, an denen der Suchtext nicht mehr steht (#2557,
    /// bookmarks.groups.autoDone).</summary>
    BookmarkGroupsAutoDone: Boolean;
    /// <summary>Erinnerungen an Notizen zu einem Datum oder einer Bedingung (#2553, notes.reminders).</summary>
    NoteReminders: Boolean;
    /// <summary>Notiz nach dem Weitergeben als TODO, Issue oder Kommentar behalten (#3336, notes.keepAfterHandoff).
    /// </summary>
    NotesKeepAfterHandoff: Boolean;
  end;

  /// <summary>Zugang zu TAtlasMarksValues.</summary>
  TAtlasMarksSettings = class(TAtlasModuleSettings<TAtlasMarksValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasMarksValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasMarksValues); override;
  end;

implementation

{ TAtlasMarksSettings }

class procedure TAtlasMarksSettings.Exchange(var AValues: TAtlasMarksValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BookmarksShared', AValues.BookmarksShared);
  AIo.Text('QuickBookmarksScope', AValues.QuickBookmarksScope);
  AIo.Flag('QuickBookmarksImportIde', AValues.QuickBookmarksImportIde);
  AIo.Flag('BookmarkGroupsAutoDone', AValues.BookmarkGroupsAutoDone);
  AIo.Flag('NoteReminders', AValues.NoteReminders);
  AIo.Flag('NotesKeepAfterHandoff', AValues.NotesKeepAfterHandoff);
end;

class procedure TAtlasMarksSettings.Normalize(var AValues: TAtlasMarksValues);
begin
  AValues.QuickBookmarksScope := Choice(AValues.QuickBookmarksScope, cAtlasQuickBookmarkScopes);
end;

end.
