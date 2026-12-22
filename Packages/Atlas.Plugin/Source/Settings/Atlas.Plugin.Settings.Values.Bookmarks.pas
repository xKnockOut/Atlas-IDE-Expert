/// <summary>Einstellungen des Plugins, Bereich Lesezeichen (bookmarks.*).</summary>
/// <remarks>
/// Einstellungen des IDE-Plugins, Bereich Lesezeichen (bookmarks.*) (#227):
/// Felder, Vorgaben, Grenzen, Lesen und Schreiben. TAtlasPluginSettings (Atlas.Plugin.Settings.StoreIo)
/// fasst die Bereiche zusammen und reicht die Felder als Eigenschaften durch.
/// </remarks>
unit Atlas.Plugin.Settings.Values.Bookmarks;

interface

uses
  Atlas.Plugin.Settings.Exchange;

const
  /// <summary>Höchste Wartezeit in ms auf den zweiten Teil der Faltungsakkorde (#1104,
  /// bookmarks.quick.chordWait).</summary>
  cMaxQuickChordWait = 5000;
  /// <summary>Vorgabe für bookmarks.quick.chordWait in ms.</summary>
  cDefaultQuickChordWait = 800;

type
  /// <summary>Plugin-Einstellungen: Lesezeichen und Schnell-Lesezeichen.</summary>
  TAtlasPluginBookmarksSettings = record
    /// <summary>Benannte Lesezeichen (#622, bookmarks.named): Befehle, Seitenfenster „Lesezeichen“ und Symbol in der
    /// Rinne; aus = die Funktion ruht, die nummerierten Lesezeichen der IDE bleiben unberührt.</summary>
    BookmarksNamed: Boolean;
    /// <summary>Lesezeichen im Repository für das Team speichern (#622, bookmarks.shared): atlas-bookmarks.json
    /// statt der lokalen .atlas-bookmarks.json neben der .dproj.</summary>
    BookmarksShared: Boolean;
    /// <summary>Schnelle Lesezeichen, nummeriert und unnummeriert (#1104, bookmarks.quick); Hauptschalter.</summary>
    QuickBookmarks: Boolean;
    /// <summary>Spalte links der Zeilennummern mit den Markern (#1104, bookmarks.quick.gutter).</summary>
    QuickBookmarksGutter: Boolean;
    /// <summary>Linksklick in die Spalte setzt und entfernt Lesezeichen (#1104, bookmarks.quick.gutterClick).
    /// </summary>
    QuickBookmarksGutterClick: Boolean;
    /// <summary>Tasten für Nummern 1–9 von der IDE übernehmen (#1104, bookmarks.quick.numberedKeys).</summary>
    QuickBookmarksNumberedKeys: Boolean;
    /// <summary>Taste für unnummerierte Lesezeichen (#1104, bookmarks.quick.key); 0 = keine.</summary>
    QuickBookmarkKey: Integer;
    /// <summary>Wartezeit in ms auf den zweiten Faltungsakkordteil, 0 bis MaxQuickChordWait; 0 = die Taste bleibt
    /// bei der IDE (#1104, bookmarks.quick.chordWait).</summary>
    QuickBookmarkChordWait: Integer;
    /// <summary>Sprungbereich von Strg+1…9: project oder file (#1104, bookmarks.quick.scope).</summary>
    QuickBookmarksScope: string;
    /// <summary>Vorhandene IDE-Lesezeichen 1–9 übernehmen und dort entfernen (#1104, bookmarks.quick.importIde).
    /// </summary>
    QuickBookmarksImportIde: Boolean;
    /// <summary>Modul-Schalter bookmarks.enabled (#1454): Lesezeichen und Notizen; aus = die wirksamen Werte aller
    /// Einstellungen des Moduls sind
    /// „aus“ (TAtlasModuleSwitches), gespeichert bleiben sie.</summary>
    BookmarksEnabled: Boolean;
    /// <summary>Stellen einer Lesezeichengruppe abhaken, an denen der Suchtext nicht mehr steht (#2557,
    /// bookmarks.groups.autoDone).</summary>
    BookmarkGroupsAutoDone: Boolean;
    /// <summary>Ortsstapel: Stellen merken und gezielt zurückkehren (#2563, navHistory.placeStack).</summary>
    PlaceStack: Boolean;
    /// <summary>Erinnerungen an Notizen zu einem Datum oder einer Bedingung (#2553, notes.reminders).</summary>
    NoteReminders: Boolean;
    /// <summary>Notiz nach dem Weitergeben als TODO, Issue oder Kommentar behalten (#3336, notes.keepAfterHandoff).
    /// </summary>
    NotesKeepAfterHandoff: Boolean;
    /// <summary>Codevorschau beim Überfahren von Lesezeichen und Notizen (#2560, bookmarks.hoverPreview).</summary>
    BookmarksHoverPreview: Boolean;
    /// <summary>Code-Rundgänge (#2551, bookmarks.tours).</summary>
    BookmarksTours: Boolean;
    /// <summary>Vorgaben.</summary>
    class function Defaults: TAtlasPluginBookmarksSettings; static;
    /// <summary>Werte in ihre Grenzen bringen.</summary>
    procedure Normalize;
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Namen.</summary>
    procedure Exchange(const AIo: TAtlasSettingsExchange);
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Settings.KeyCodes;

{ TAtlasPluginBookmarksSettings }

class function TAtlasPluginBookmarksSettings.Defaults: TAtlasPluginBookmarksSettings;
begin
  Result.BookmarksNamed := True;
  Result.BookmarksShared := False;
  Result.QuickBookmarks := True;
  Result.QuickBookmarksGutter := True;
  Result.QuickBookmarksGutterClick := True;
  Result.QuickBookmarksNumberedKeys := True;
  Result.QuickBookmarkKey := cKeyShift + cKeyCtrl + Ord('K'); // Strg+Umschalt+K
  Result.QuickBookmarkChordWait := cDefaultQuickChordWait;
  Result.QuickBookmarksScope := 'project';
  Result.QuickBookmarksImportIde := True;
  Result.BookmarksEnabled := True;
  Result.BookmarkGroupsAutoDone := False;
  Result.PlaceStack := True;
  Result.NoteReminders := True;
  Result.NotesKeepAfterHandoff := False;
  Result.BookmarksHoverPreview := True;
  Result.BookmarksTours := True;
end;

procedure TAtlasPluginBookmarksSettings.Normalize;
begin
  QuickBookmarkKey := EnsureRange(QuickBookmarkKey, 0, $FFFF);
  QuickBookmarkChordWait := EnsureRange(QuickBookmarkChordWait, 0, cMaxQuickChordWait);
  QuickBookmarksScope := Choice(QuickBookmarksScope, cAtlasQuickBookmarkScopes);
end;

procedure TAtlasPluginBookmarksSettings.Exchange(const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('BookmarksNamed', BookmarksNamed);
  AIo.Flag('BookmarksShared', BookmarksShared);
  AIo.Flag('QuickBookmarks', QuickBookmarks);
  AIo.Flag('QuickBookmarksGutter', QuickBookmarksGutter);
  AIo.Flag('QuickBookmarksGutterClick', QuickBookmarksGutterClick);
  AIo.Flag('QuickBookmarksNumberedKeys', QuickBookmarksNumberedKeys);
  AIo.Number('QuickBookmarkKey', QuickBookmarkKey);
  AIo.Number('QuickBookmarkChordWait', QuickBookmarkChordWait);
  AIo.Text('QuickBookmarksScope', QuickBookmarksScope);
  AIo.Flag('QuickBookmarksImportIde', QuickBookmarksImportIde);
  AIo.Flag('BookmarksEnabled', BookmarksEnabled);
  AIo.Flag('BookmarkGroupsAutoDone', BookmarkGroupsAutoDone);
  AIo.Flag('PlaceStack', PlaceStack);
  AIo.Flag('NoteReminders', NoteReminders);
  AIo.Flag('NotesKeepAfterHandoff', NotesKeepAfterHandoff);
  AIo.Flag('BookmarksHoverPreview', BookmarksHoverPreview);
  AIo.Flag('BookmarksTours', BookmarksTours);
end;

end.
