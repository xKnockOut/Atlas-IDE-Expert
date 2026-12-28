/// <summary>Befehle, Menüeinträge, Tasten, Einstellungen, Thema und Übersichtsleiste des Moduls Lesezeichen.</summary>
/// <remarks>
/// Befehle (Palette), Einträge im Atlas-Menü (Untermenü „Notizen und
/// Lesezeichen“) und im Kontextmenü des Editors, Tasten der Lesezeichen
/// (Strg+Alt+K, Strg+Umschalt+1…9, Strg+1…9, Strg+Umschalt+K als Akkord,
/// nächstes/voriges), Einstellungen, Thema und Übersichtsleiste: die Tabellen
/// hinter der Modulklasse (Atlas.IDE.Bookmarks.Adapters.Module), aus den
/// Features zusammengesetzt. Die TODO-Liste (#68) und den Stand des Teils
/// Bookmarks reicht die Composition herein. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Shell.Commands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Adapters.Module;

/// <summary>Tabellen und Abläufe für die Modulklasse; AAllTodos/AFilterTodos: TODO-Liste ohne bzw. mit
/// Filterdialog, ABookmarksStarted: läuft der Teil Bookmarks der Feature-Tabelle?</summary>
function BookmarksModuleHooks(const AAllTodos, AFilterTodos: TProc;
  const ABookmarksStarted: TFunc<Boolean>): TAtlasBookmarksModuleHooks;
/// <summary>Verweise der Hooks lösen (Abmelden).</summary>
procedure ReleaseModuleHooks;
/// <summary>Schnelle Lesezeichen (#1104) eingeschaltet?</summary>
function QuickBookmarksVisible: Boolean;
/// <summary>Taste „Zurück zur gemerkten Stelle“ (#2563) als Text für den Tooltip des Statusfelds.</summary>
function PlaceStackPopKeyText: string;
/// <summary>Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module,
/// #3569).</summary>
function BookmarksModuleName: string;

implementation

uses
  System.Classes,
  Vcl.Menus,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Plan,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.NoteActions,
  Atlas.IDE.Bookmarks.Marks.NoteHandoff,
  Atlas.IDE.Bookmarks.Marks.NoteService,
  Atlas.IDE.Bookmarks.Marks.Service,
  Atlas.IDE.Bookmarks.Marks.QuickService,
  Atlas.IDE.Bookmarks.Marks.GroupService,
  Atlas.IDE.Bookmarks.Marks.PlaceService,
  Atlas.IDE.Bookmarks.Marks.TourService,
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickInput,
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickChord,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts,
  Atlas.IDE.Bookmarks.Shell.Settings,
  Atlas.IDE.Bookmarks.Shell.Texts;

var
  GAllTodos: TProc;
  GFilterTodos: TProc;
  GBookmarksStarted: TFunc<Boolean>;

{ Sichtbarkeit und Bedingungen }

function NotesVisible: Boolean;
begin
  Result := TAtlasSettings.Current.Notes;
end;

/// <summary>„Notiz: Issue anlegen …“ (#3336) nur mit einem Tracker, der für das Projekt eingerichtet ist.</summary>
function NoteIssueVisible: Boolean;
begin
  Result := NotesVisible and TAtlasIdeNoteHandoff.CanCreateIssue;
end;

/// <summary>„Notiz: Als Kommentar an Issue …“ (#3336) nur, wenn Atlas im Tracker schreiben darf.</summary>
function NoteCommentVisible: Boolean;
begin
  Result := NotesVisible and TAtlasIdeNoteHandoff.CanComment;
end;

function BookmarksNamedVisible: Boolean;
begin
  Result := TAtlasSettings.Current.BookmarksNamed;
end;

function QuickBookmarksVisible: Boolean;
begin
  Result := TAtlasSettings.Current.QuickBookmarks;
end;

function BookmarksWindowVisible: Boolean;
begin
  Result := TAtlasSettings.Current.BookmarksNamed or TAtlasSettings.Current.QuickBookmarks;
end;

function TodoListVisible: Boolean;
begin
  Result := TAtlasBookmarksShellSettings.Current.TodoList;
end;

/// <summary>Taste von „Lesezeichen setzen…“ (#622); 0, solange bookmarks.named aus ist.</summary>
function BookmarkKey: Integer;
begin
  Result := TAtlasBookmarksPlan.KeyWhen(TAtlasSettings.Current.BookmarksNamed,
    TAtlasSettings.Current.BookmarkKey);
end;

/// <summary>Akkord der schnellen Lesezeichen (#1104); 0, solange sie aus sind oder die Wartezeit 0 ist (dann bleibt
/// Strg+Umschalt+K bei der IDE).</summary>
function QuickBookmarkKey: Integer;
begin
  Result := TAtlasBookmarksPlan.ChordKey(TAtlasSettings.Current.QuickBookmarks,
    TAtlasSettings.Current.QuickBookmarkChordWait, TAtlasSettings.Current.QuickBookmarkKey);
end;

function NextBookmarkKey: Integer;
begin
  Result := TAtlasBookmarksPlan.KeyWhen(TAtlasSettings.Current.QuickBookmarks,
    TAtlasSettings.Current.NextBookmarkKey);
end;

/// <summary>Taste „Nächstes offenes Lesezeichen der Gruppe“ (#2557); 0, solange bookmarks.named aus ist.</summary>
function BookmarkNextOpenKey: Integer;
begin
  Result := TAtlasBookmarksPlan.KeyWhen(TAtlasSettings.Current.BookmarksNamed,
    TAtlasSettings.Current.BookmarkNextOpenKey);
end;

/// <summary>Ortsstapel (#2563) eingeschaltet?</summary>
function PlaceStackVisible: Boolean;
begin
  Result := TAtlasSettings.Current.PlaceStack;
end;

function ToursVisible: Boolean;
begin
  Result := TAtlasBookmarksShellSettings.Current.BookmarksTours;
end;

function PlaceStackPushKey: Integer;
begin
  Result := TAtlasBookmarksPlan.KeyWhen(TAtlasSettings.Current.PlaceStack, TAtlasSettings.Current.PlaceStackPushKey);
end;

function BookmarksModuleName: string;
begin
  Result := TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.ModuleName);
end;

function PlaceStackPopKeyText: string;
begin
  Result := ShortCutToText(TShortCut(TAtlasSettings.Current.PlaceStackPopKey));
end;

function PlaceStackPopKey: Integer;
begin
  Result := TAtlasBookmarksPlan.KeyWhen(TAtlasSettings.Current.PlaceStack, TAtlasSettings.Current.PlaceStackPopKey);
end;

function PreviousBookmarkKey: Integer;
begin
  Result := TAtlasBookmarksPlan.KeyWhen(TAtlasSettings.Current.QuickBookmarks,
    TAtlasSettings.Current.PreviousBookmarkKey);
end;

{ Befehle }

function Command(AFeature: TAtlasFeature; const AId: string; const ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Run := TAtlasGuard.Wrap(AFeature, ARun);
  Result.Visible := AVisible;
end;

/// <summary>Wie Command, mit Tastenkürzel zur Anzeige. Eigener Name statt Überladung: anonyme Methoden als
/// Argument vertragen keine Überladungen.</summary>
function CommandWithKey(AFeature: TAtlasFeature; const AId: string; const ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>; const AKey: TFunc<Integer>): TAtlasModuleCommand;
begin
  Result := Command(AFeature, AId, ACaption, ARun, AVisible);
  Result.Key := AKey;
end;

{ Tasten }

function ModuleKey(const AId: string; const ACaption: string; AKey: Integer; APriority: TAtlasKeyPriority;
  const ARun: TProc): TAtlasModuleKey;
begin
  Result := Default(TAtlasModuleKey);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Key := AKey;
  Result.Priority := APriority;
  Result.Run := ARun;
end;

function PriorityOf(ATake: Boolean): TAtlasKeyPriority;
begin
  Result := TAtlasKeyPriority.Yield;
  if ATake then
  begin
    Result := TAtlasKeyPriority.Take;
  end;
end;

/// <summary>Befehl für Nummer ANumber: eigene Funktion, damit jede anonyme Methode ihre Nummer behält.</summary>
function NumberProc(ANumber: Integer; AJump: Boolean): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.QuickBookmarks,
        procedure
        begin
          if AJump then
          begin
            TAtlasIdeQuickBookmarks.QuickJump(ANumber);
          end
          else
          begin
            TAtlasIdeQuickBookmarks.QuickSetNumber(ANumber);
          end;
        end);
    end;
end;

/// <summary>Strg+Umschalt+1…9 bzw. Strg+1…9 aus der Grundtaste ABase (#1104); Ids
/// Atlas.QuickBookmarkSet1…9 bzw. Atlas.QuickBookmarkJump1…9.</summary>
function NumberKeys(ABase: Integer; ATake, AJump: Boolean): TArray<TAtlasModuleKey>;
var
  mNumber: Integer;
  mKey: Word;
  mId, mWhat: string;
begin
  Result := nil;
  for mNumber := 1 to cMaxBookmarkNumber do
  begin
    mKey := TAtlasQuickInput.KeyFor(Word(ABase), mNumber);
    if mKey = 0 then
    begin
      Exit;
    end;
    mId := TAtlasBookmarksPlan.NumberCommandId(mNumber, AJump);
    if AJump then
    begin
      mWhat := TAtlasBookmarksShellTexts.Fmt(TAtlasBookmarksShellTextId.QuickBookmarkJumpN, [mNumber]);
    end
    else
    begin
      mWhat := TAtlasBookmarksShellTexts.Fmt(TAtlasBookmarksShellTextId.QuickBookmarkSetN, [mNumber]);
    end;
    Result := Result + [ModuleKey(mId, mWhat, mKey, PriorityOf(ATake), NumberProc(mNumber, AJump))];
  end;
end;

function QuickChordPressed: Boolean;
begin
  Result := TAtlasIdeQuickChord.Pressed;
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

/// <summary>Eintrag im Untermenü „Notizen und Lesezeichen“ des Atlas-Menüs.</summary>
function NotesMenuEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.MenuGroupNotes);
end;

/// <summary>Eintrag im gleichnamigen Untermenü von Atlas im Kontextmenü des Editors.</summary>
function NotesContextEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := NotesMenuEntry(ACommandId);
  Result.Place := TAtlasMenuPlace.EditorContext;
  Result.Group := 'notes';
end;

/// <summary>Code-Rundgänge (#2551); nur sichtbar, solange bookmarks.tours an ist.</summary>
function TourCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    Command(TAtlasFeature.Bookmarks, 'Atlas.TourRecord',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TourRecordCommand), TAtlasIdeTours.RecordTour,
      ToursVisible),
    Command(TAtlasFeature.Bookmarks, 'Atlas.TourAddStep',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TourAddStepCommand), TAtlasIdeTours.AddStep,
      ToursVisible),
    Command(TAtlasFeature.Bookmarks, 'Atlas.TourPlay',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TourPlayCommand), TAtlasIdeTours.PlayTour,
      ToursVisible),
    Command(TAtlasFeature.Bookmarks, 'Atlas.TourDelete',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TourDeleteCommand), TAtlasIdeTours.DeleteTour,
      ToursVisible)];
end;

/// <summary>Notizen, deren Zeile oder Methode sich geändert hat (#3334); nur sichtbar, solange notes.enabled an ist.
/// </summary>
function NoteAnchorCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    Command(TAtlasFeature.Notes, 'Atlas.NoteConfirm',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NoteConfirmCommand),
      TAtlasIdeNoteActions.ConfirmAtCursor, NotesVisible),
    Command(TAtlasFeature.Notes, 'Atlas.NotePin',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NotePinCommand), TAtlasIdeNoteActions.PinOrphan,
      NotesVisible),
    Command(TAtlasFeature.Notes, 'Atlas.NoteMove',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NoteMoveCommand), TAtlasIdeNoteActions.MoveOrphan,
      NotesVisible)];
end;

/// <summary>Notiz an der Zeile weitergeben (#3336): als TODO, Issue oder Kommentar.</summary>
function NoteHandoffCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    Command(TAtlasFeature.Notes, 'Atlas.NoteTodo',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NoteTodoCommand), TAtlasIdeNoteHandoff.TodoAtCursor,
      NotesVisible),
    Command(TAtlasFeature.Notes, 'Atlas.NoteIssue',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NoteIssueCommand),
      TAtlasIdeNoteHandoff.IssueAtCursor, NoteIssueVisible),
    Command(TAtlasFeature.Notes, 'Atlas.NoteComment',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NoteCommentCommand),
      TAtlasIdeNoteHandoff.CommentAtCursor, NoteCommentVisible)];
end;

function Commands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Persönliche Notizen (#545); nur sichtbar, solange notes.enabled an ist. Nach Rechtsklick in die Rinne für
    // die angeklickte Zeile, sonst für den Cursor.
    Command(TAtlasFeature.Notes, 'Atlas.NoteAdd',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NotesMenuAdd),
      TAtlasIdeNotes.AddOrEdit,
      NotesVisible),
    Command(TAtlasFeature.Notes, 'Atlas.NoteDelete',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NotesMenuDelete), TAtlasIdeNotes.DeleteAtLine,
      NotesVisible),
    Command(TAtlasFeature.Notes, 'Atlas.NoteList',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.NotesMenuList),
      TAtlasIdeNotes.ShowList,
      NotesVisible),
    // Benannte Lesezeichen (#622); nur sichtbar, solange bookmarks.named an ist, das Fenster auch mit
    // bookmarks.quick.
    CommandWithKey(TAtlasFeature.Bookmarks, 'Atlas.BookmarkAdd', TAtlasStrings.Text(TAtlasTextId.BookmarksMenuAdd),
      TAtlasIdeBookmarks.AddBookmark, BookmarksNamedVisible, BookmarkKey),
    Command(TAtlasFeature.Bookmarks, 'Atlas.BookmarkGoTo',
      TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.BookmarksMenuGoTo),
      TAtlasIdeBookmarks.GoToBookmark, BookmarksNamedVisible),
    Command(TAtlasFeature.Bookmarks, 'Atlas.BookmarkWindow',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.BookmarksMenuWindow),
      TAtlasIdeBookmarks.ShowWindow, BookmarksWindowVisible),
    // Gruppen aus Suchtreffern (#2557): nächste nicht abgehakte Stelle der zuletzt benutzten Gruppe.
    CommandWithKey(TAtlasFeature.Bookmarks, 'Atlas.BookmarkNextOpen',
      TAtlasStrings.Text(TAtlasTextId.BookmarkNextOpenCommand), TAtlasIdeBookmarkGroups.NextOpen,
      BookmarksNamedVisible, BookmarkNextOpenKey),
    // Ortsstapel (#2563); nur sichtbar, solange navHistory.placeStack an ist.
    CommandWithKey(TAtlasFeature.Bookmarks, 'Atlas.PlaceStackPush',
      TAtlasStrings.Text(TAtlasTextId.PlaceStackPushCommand),
      TAtlasIdePlaceStack.Push, PlaceStackVisible, PlaceStackPushKey),
    CommandWithKey(TAtlasFeature.Bookmarks, 'Atlas.PlaceStackPop',
      TAtlasStrings.Text(TAtlasTextId.PlaceStackPopCommand),
      TAtlasIdePlaceStack.Pop, PlaceStackVisible, PlaceStackPopKey),
    Command(TAtlasFeature.Bookmarks, 'Atlas.PlaceStackList',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.PlaceStackListCommand), TAtlasIdePlaceStack.ShowList,
      PlaceStackVisible),
    // Schnelle Lesezeichen (#1104); nur sichtbar, solange bookmarks.quick an ist.
    CommandWithKey(TAtlasFeature.QuickBookmarks, 'Atlas.QuickBookmarkToggle',
      TAtlasStrings.Text(TAtlasTextId.QuickBookmarkToggleCommand), TAtlasIdeQuickBookmarks.QuickToggle,
        QuickBookmarksVisible,
      QuickBookmarkKey),
    CommandWithKey(TAtlasFeature.QuickBookmarks, 'Atlas.NextBookmark',
      TAtlasStrings.Text(TAtlasTextId.NextBookmarkCommand),
      TAtlasIdeQuickBookmarks.NextBookmark, QuickBookmarksVisible, NextBookmarkKey),
    CommandWithKey(TAtlasFeature.QuickBookmarks, 'Atlas.PreviousBookmark',
      TAtlasStrings.Text(TAtlasTextId.PreviousBookmarkCommand),
      TAtlasIdeQuickBookmarks.PreviousBookmark, QuickBookmarksVisible, PreviousBookmarkKey),
    // TODO-Liste des Projekts (#68): ohne Filter (alle offenen) und mit Filterdialog; nur sichtbar, solange die
    // Einstellung TodoList an ist.
    Command(TAtlasFeature.Palette, 'Atlas.TodoList',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TodoListCommand), GAllTodos,
      TodoListVisible),
    Command(TAtlasFeature.Palette, 'Atlas.TodoListFilter',
      TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.TodoFilterCommand), GFilterTodos,
      TodoListVisible)];
  Result := Result + NoteAnchorCommands + NoteHandoffCommands + TourCommands;
end;

function MenuEntries: TArray<TAtlasMenuEntry>;
begin
  Result := [
    // Atlas-Menü: Notizen (#545), Trennlinie, benannte (#622) und schnelle Lesezeichen (#1104).
    NotesMenuEntry('Atlas.NoteAdd'),
    NotesMenuEntry('Atlas.NoteTodo'),
    NotesMenuEntry('Atlas.NoteIssue'),
    NotesMenuEntry('Atlas.NoteComment'),
    NotesMenuEntry('Atlas.NoteDelete'),
    NotesMenuEntry('Atlas.NoteList'),
    NotesMenuEntry('Atlas.NoteConfirm'),
    NotesMenuEntry('Atlas.NotePin'),
    NotesMenuEntry('Atlas.NoteMove'),
    NotesMenuEntry('-'),
    NotesMenuEntry('Atlas.BookmarkAdd'),
    NotesMenuEntry('Atlas.BookmarkGoTo'),
    NotesMenuEntry('Atlas.BookmarkWindow'),
    NotesMenuEntry('Atlas.BookmarkNextOpen'),
    NotesMenuEntry('Atlas.QuickBookmarkToggle'),
    NotesMenuEntry('Atlas.NextBookmark'),
    NotesMenuEntry('Atlas.PreviousBookmark'),
    // Ortsstapel (#2563).
    NotesMenuEntry('-'),
    NotesMenuEntry('Atlas.PlaceStackPush'),
    NotesMenuEntry('Atlas.PlaceStackPop'),
    NotesMenuEntry('Atlas.PlaceStackList'),
    // Code-Rundgänge (#2551).
    NotesMenuEntry('-'),
    NotesMenuEntry('Atlas.TourRecord'),
    NotesMenuEntry('Atlas.TourAddStep'),
    NotesMenuEntry('Atlas.TourPlay'),
    NotesMenuEntry('Atlas.TourDelete'),
    // Fenster „Lesezeichen“ (#622) auch unter Ansicht › Atlas.
    MenuEntry('Atlas.BookmarkWindow', TAtlasMenuPlace.ViewMenu),
    // Kontextmenü des Editors: nach Rechtsklick in die Rinne für die angeklickte Zeile, sonst für den Cursor; die
    // Spalte der schnellen Lesezeichen hat ihr eigenes Menü. Eigenes Untermenü, sonst wird das Kontextmenü höher
    // als der Bildschirm.
    NotesContextEntry('Atlas.NoteAdd'),
    NotesContextEntry('Atlas.NoteTodo'),
    NotesContextEntry('Atlas.NoteIssue'),
    NotesContextEntry('Atlas.NoteComment'),
    NotesContextEntry('Atlas.NoteDelete'),
    NotesContextEntry('Atlas.NoteList'),
    NotesContextEntry('-'),
    NotesContextEntry('Atlas.BookmarkAdd'),
    NotesContextEntry('Atlas.BookmarkGoTo'),
    NotesContextEntry('Atlas.QuickBookmarkToggle'),
    NotesContextEntry('Atlas.TourAddStep')];
end;

function Keys: TArray<TAtlasModuleKey>;
var
  mSettings: TAtlasPluginSettings;
  mChord: TAtlasModuleKey;
begin
  Result := nil;
  mSettings := TAtlasSettings.Current;
  // Benannte Lesezeichen (#622): aus = keine Taste, die IDE-Lesezeichen bleiben unberührt.
  if mSettings.BookmarksNamed then
  begin
    Result := Result + [ModuleKey('Atlas.BookmarkAdd', TAtlasStrings.Text(TAtlasTextId.BookmarksMenuAdd),
      mSettings.BookmarkKey, TAtlasKeyPriority.Shared,
      TAtlasGuard.Wrap(TAtlasFeature.Bookmarks, TAtlasIdeBookmarks.AddBookmark)),
      // Nächstes offenes Lesezeichen der Gruppe (#2557).
      ModuleKey('Atlas.BookmarkNextOpen', TAtlasStrings.Text(TAtlasTextId.BookmarkNextOpenCommand),
      mSettings.BookmarkNextOpenKey, TAtlasKeyPriority.Shared,
      TAtlasGuard.Wrap(TAtlasFeature.Bookmarks, TAtlasIdeBookmarkGroups.NextOpen))];
  end;
  // Ortsstapel (#2563): aus = beide Tasten frei.
  if mSettings.PlaceStack then
  begin
    Result := Result + [ModuleKey('Atlas.PlaceStackPush', TAtlasStrings.Text(TAtlasTextId.PlaceStackPushCommand),
      mSettings.PlaceStackPushKey, TAtlasKeyPriority.Shared,
      TAtlasGuard.Wrap(TAtlasFeature.Bookmarks, TAtlasIdePlaceStack.Push)),
      ModuleKey('Atlas.PlaceStackPop', TAtlasStrings.Text(TAtlasTextId.PlaceStackPopCommand),
      mSettings.PlaceStackPopKey, TAtlasKeyPriority.Shared,
      TAtlasGuard.Wrap(TAtlasFeature.Bookmarks, TAtlasIdePlaceStack.Pop))];
  end;
  // Schnelle Lesezeichen (#1104): aus = alle Tasten gehören wieder der IDE.
  if not mSettings.QuickBookmarks then
  begin
    Exit;
  end;
  if mSettings.QuickBookmarksNumberedKeys then
  begin
    Result := Result + NumberKeys(mSettings.QuickBookmarkSetKey, mSettings.QuickBookmarkSetKeyPriority, False) +
      NumberKeys(mSettings.QuickBookmarkJumpKey, mSettings.QuickBookmarkJumpKeyPriority, True);
  end;
  // Wartezeit 0: Strg+Umschalt+K bleibt bei der IDE. Erster Teil neben den Faltungsakkorden der IDE, mit Rückfall
  // an die IDE für den selbst weitergereichten Akkord (TAtlasIdeQuickChord).
  if mSettings.QuickBookmarkChordWait > 0 then
  begin
    mChord := ModuleKey('Atlas.QuickBookmarkToggle', TAtlasStrings.Text(TAtlasTextId.QuickBookmarkToggleCommand),
      mSettings.QuickBookmarkKey, PriorityOf(mSettings.QuickBookmarkKeyPriority), nil);
    mChord.Attempt :=
      function: Boolean
      begin
        Result := QuickChordPressed;
      end;
    Result := Result + [mChord];
  end;
  Result := Result + [
    ModuleKey('Atlas.NextBookmark', TAtlasStrings.Text(TAtlasTextId.NextBookmarkCommand), mSettings.NextBookmarkKey,
      TAtlasKeyPriority.Shared, TAtlasGuard.Wrap(TAtlasFeature.QuickBookmarks, TAtlasIdeQuickBookmarks.NextBookmark)),
    ModuleKey('Atlas.PreviousBookmark', TAtlasStrings.Text(TAtlasTextId.PreviousBookmarkCommand),
      mSettings.PreviousBookmarkKey, TAtlasKeyPriority.Shared,
      TAtlasGuard.Wrap(TAtlasFeature.QuickBookmarks, TAtlasIdeQuickBookmarks.PreviousBookmark))];
end;

procedure ApplySettings;
begin
  // bookmarks.named und bookmarks.shared (#622).
  TAtlasIdeBookmarks.ApplySettings;
  // bookmarks.quick aus: ein halb gedrückter Akkord gehört wieder der IDE (#1104).
  if not TAtlasSettings.Current.QuickBookmarks then
  begin
    TAtlasIdeQuickChord.Release;
  end;
end;

procedure ThemeChanged;
begin
  TAtlasIdeBookmarks.ThemeChanged;
end;

function OverviewMarks(const AFileName: string; out AMarks: TAtlasOverviewMarks): Boolean;
var
  mMarks: TArray<TAtlasBookmarkView>;
  mMark: TAtlasBookmarkView;
begin
  // Mit schnellen Lesezeichen (#1104) zeigt die Art „bookmarks“ der Übersichtsleiste die Lesezeichen von Atlas.
  AMarks := nil;
  Result := GBookmarksStarted() and TAtlasIdeQuickBookmarks.OverviewMarks(AFileName, mMarks);
  if Result then
  begin
    for mMark in mMarks do
    begin
      AMarks := AMarks + [TAtlasOverviewMark.Create(TAtlasOverviewMarkKind.Bookmark, mMark.Line, 1,
        mMark.DisplayName)];
    end;
  end;
end;

function BookmarksModuleHooks(const AAllTodos, AFilterTodos: TProc;
  const ABookmarksStarted: TFunc<Boolean>): TAtlasBookmarksModuleHooks;
begin
  GAllTodos := AAllTodos;
  GFilterTodos := AFilterTodos;
  GBookmarksStarted := ABookmarksStarted;
  Result := Default(TAtlasBookmarksModuleHooks);
  Result.Commands := Commands;
  Result.MenuEntries := MenuEntries;
  Result.Keys := Keys;
  Result.ApplySettings := ApplySettings;
  Result.ThemeChanged := ThemeChanged;
  Result.OverviewMarks := OverviewMarks;
end;

procedure ReleaseModuleHooks;
begin
  GAllTodos := nil;
  GFilterTodos := nil;
  GBookmarksStarted := nil;
end;

end.
