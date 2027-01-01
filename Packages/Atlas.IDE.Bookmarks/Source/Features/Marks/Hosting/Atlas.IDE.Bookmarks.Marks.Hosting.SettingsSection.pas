/// <summary>Abschnitte des Moduls Lesezeichen im Optionsdialog (#1456) auf den Seiten „Editor“ und
/// „Befehle“.</summary>
/// <remarks>
/// - „Editor“: Modulschalter, Notizen an Codezeilen (#545), benannte Lesezeichen (#622) und schnelle Lesezeichen
///   (#1104). Alle Elemente bindet die Seite; die Grenzen der Akkord-Wartezeit setzt Normalize in
///   Atlas.Plugin.Settings.Values.Bookmarks.
/// - „Befehle“: Tasten „Lesezeichen setzen…“ (#622), nächstes/voriges Lesezeichen (#1104) und nächstes offenes der
///   Gruppe (#2557).</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.SettingsSection;

interface

uses
  Atlas.Vcl.Options.Section;

type
  TAtlasBookmarksEditorSection = class(TAtlasOptionsSection)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

  TAtlasBookmarksKeysSection = class(TAtlasOptionsSection)
  protected
    procedure BuildRows; override;
  public
    function AreaId: string; override;
  end;

implementation

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Bookmarks.Marks.Hosting.SettingsTexts;

function PageText(AId: TAtlasMarksSettingsTextId): string;
begin
  Result := TAtlasMarksSettingsTexts.Text(AId);
end;

{ TAtlasBookmarksEditorSection }

procedure TAtlasBookmarksEditorSection.BuildRows;
var
  mScopes: TArray<string>;
  mScope: string;
begin
  ModuleSwitch('bookmarks.enabled');
  Switch('notes.enabled', PageText(TAtlasMarksSettingsTextId.Notes));
  // Erinnerungen an Notizen (#2553).
  Switch('notes.reminders', PageText(TAtlasMarksSettingsTextId.NoteReminders));
  // Weitergeben als TODO, Issue oder Kommentar (#3336).
  Switch('notes.keepAfterHandoff', PageText(TAtlasMarksSettingsTextId.NotesKeepAfterHandoff));
  // Codevorschau beim Überfahren (#2560).
  Switch('bookmarks.hoverPreview', PageText(TAtlasMarksSettingsTextId.HoverPreview));
  // Code-Rundgänge (#2551).
  Switch('bookmarks.tours', PageText(TAtlasMarksSettingsTextId.Tours));
  // Benannte Lesezeichen: Funktion und Ablage für das Team; die Taste steht bei den Befehlen.
  Switch('bookmarks.named', PageText(TAtlasMarksSettingsTextId.BookmarksNamed));
  Switch('bookmarks.shared', PageText(TAtlasMarksSettingsTextId.BookmarksShared));
  // Gruppen aus Suchtreffern (#2557).
  Switch('bookmarks.groups.autoDone', PageText(TAtlasMarksSettingsTextId.BookmarkGroupsAutoDone));
  // Ortsstapel (#2563); die Tasten stehen bei den Befehlen.
  Switch('navHistory.placeStack', PageText(TAtlasMarksSettingsTextId.PlaceStack));
  // Schnelle Lesezeichen: Spalte, Tasten, Akkord-Wartezeit, Sprungbereich, Übernahme der IDE-Lesezeichen.
  Switch('bookmarks.quick', PageText(TAtlasMarksSettingsTextId.QuickBookmarks));
  Switch('bookmarks.quick.gutter', PageText(TAtlasMarksSettingsTextId.QuickBookmarksGutter));
  Switch('bookmarks.quick.gutterClick', PageText(TAtlasMarksSettingsTextId.QuickBookmarksGutterClick));
  Switch('bookmarks.quick.numberedKeys', PageText(TAtlasMarksSettingsTextId.QuickBookmarksNumberedKeys));
  Key('bookmarks.quick.key', TAtlasStrings.Text(TAtlasTextId.QuickBookmarkToggleCommand));
  Number('bookmarks.quick.chordWait', PageText(TAtlasMarksSettingsTextId.QuickBookmarkChordWait));
  // Reihenfolge wie AtlasQuickBookmarkScopes.
  mScopes := nil;
  for mScope in cAtlasQuickBookmarkScopes do
  begin
    mScopes := mScopes + [mScope];
  end;
  Choice('bookmarks.quick.scope', PageText(TAtlasMarksSettingsTextId.QuickBookmarksScope),
    [PageText(TAtlasMarksSettingsTextId.QuickBookmarksScopeProject),
    PageText(TAtlasMarksSettingsTextId.QuickBookmarksScopeFile)], mScopes);
  Switch('bookmarks.quick.importIde', PageText(TAtlasMarksSettingsTextId.QuickBookmarksImportIde));
end;

function TAtlasBookmarksEditorSection.AreaId: string;
begin
  Result := 'Editor';
end;

{ TAtlasBookmarksKeysSection }

procedure TAtlasBookmarksKeysSection.BuildRows;
begin
  Key('bookmarks.key', TAtlasStrings.Text(TAtlasTextId.BookmarksMenuAdd));
  // Nächstes/voriges Lesezeichen, ohne Vorgabe.
  Key('keys.nextBookmark', TAtlasStrings.Text(TAtlasTextId.NextBookmarkCommand));
  Key('keys.previousBookmark', TAtlasStrings.Text(TAtlasTextId.PreviousBookmarkCommand));
  // Nächstes offenes Lesezeichen der Gruppe (#2557).
  Key('keys.bookmarks.nextOpen', TAtlasStrings.Text(TAtlasTextId.BookmarkNextOpenCommand));
  // Ortsstapel (#2563).
  Key('keys.placeStack.push', TAtlasStrings.Text(TAtlasTextId.PlaceStackPushCommand));
  Key('keys.placeStack.pop', TAtlasStrings.Text(TAtlasTextId.PlaceStackPopCommand));
end;

function TAtlasBookmarksKeysSection.AreaId: string;
begin
  Result := 'Befehle';
end;

end.
