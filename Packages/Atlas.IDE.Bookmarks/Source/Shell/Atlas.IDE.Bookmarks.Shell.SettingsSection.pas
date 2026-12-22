/// <summary>Abschnitte des Moduls Lesezeichen im Optionsdialog auf den Seiten „Editor“ und „Befehle“.</summary>
/// <remarks>
/// Abschnitte des Moduls Lesezeichen im Optionsdialog (#1456) auf den
/// Seiten „Editor“ und „Befehle“.
/// - „Editor“: Modulschalter, Notizen an Codezeilen (#545), benannte Lesezeichen (#622) und schnelle Lesezeichen
///   (#1104). Alle Elemente bindet die Seite; die Grenzen der Akkord-Wartezeit setzt TAtlasPluginSettings.Normalize.
/// - „Befehle“: Tasten „Lesezeichen setzen…“ (#622), nächstes/voriges Lesezeichen (#1104) und nächstes offenes der
///   Gruppe (#2557).</remarks>
unit Atlas.IDE.Bookmarks.Shell.SettingsSection;

interface

uses
  Atlas.IDE.Base.Core.SettingsSection;

type
  TAtlasBookmarksEditorSection = class(TAtlasSettingsSection)
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

  TAtlasBookmarksKeysSection = class(TAtlasSettingsSection)
  protected
    procedure BuildRows; override;
  public
    function OwnerId: string; override;
    function AreaId: string; override;
  end;

const
  cBookmarksSettingsOwner = 'atlas.bookmarks';

implementation

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Bookmarks.Shell.Texts;

{ TAtlasBookmarksEditorSection }

procedure TAtlasBookmarksEditorSection.BuildRows;
var
  mScopes: TArray<string>;
  mScope: string;
begin
  ModuleSwitch('bookmarks.enabled');
  Switch('notes.enabled', TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsNotes));
  // Erinnerungen an Notizen (#2553).
  Switch('notes.reminders', TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsNoteReminders));
  // Weitergeben als TODO, Issue oder Kommentar (#3336).
  Switch('notes.keepAfterHandoff',
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsNotesKeepAfterHandoff));
  // Codevorschau beim Überfahren (#2560).
  Switch('bookmarks.hoverPreview', TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsHoverPreview));
  // Code-Rundgänge (#2551).
  Switch('bookmarks.tours', TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsTours));
  // Benannte Lesezeichen: Funktion und Ablage für das Team; die Taste steht bei den Befehlen.
  Switch('bookmarks.named', TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsBookmarksNamed));
  Switch('bookmarks.shared', TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsBookmarksShared));
  // Gruppen aus Suchtreffern (#2557).
  Switch('bookmarks.groups.autoDone',
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsBookmarkGroupsAutoDone));
  // Ortsstapel (#2563); die Tasten stehen bei den Befehlen.
  Switch('navHistory.placeStack', TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsPlaceStack));
  // Schnelle Lesezeichen: Spalte, Tasten, Akkord-Wartezeit, Sprungbereich, Übernahme der IDE-Lesezeichen.
  Switch('bookmarks.quick', TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarks));
  Switch('bookmarks.quick.gutter',
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarksGutter));
  Switch('bookmarks.quick.gutterClick',
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarksGutterClick));
  Switch('bookmarks.quick.numberedKeys',
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarksNumberedKeys));
  Key('bookmarks.quick.key', TAtlasStrings.Text(TAtlasTextId.QuickBookmarkToggleCommand));
  Number('bookmarks.quick.chordWait',
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarkChordWait));
  // Reihenfolge wie AtlasQuickBookmarkScopes.
  mScopes := nil;
  for mScope in cAtlasQuickBookmarkScopes do
  begin
    mScopes := mScopes + [mScope];
  end;
  Choice('bookmarks.quick.scope',
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarksScope),
    [TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarksScopeProject),
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarksScopeFile)], mScopes);
  Switch('bookmarks.quick.importIde',
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.SettingsQuickBookmarksImportIde));
end;

function TAtlasBookmarksEditorSection.OwnerId: string;
begin
  Result := cBookmarksSettingsOwner;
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

function TAtlasBookmarksKeysSection.OwnerId: string;
begin
  Result := cBookmarksSettingsOwner;
end;

function TAtlasBookmarksKeysSection.AreaId: string;
begin
  Result := 'Befehle';
end;

end.
