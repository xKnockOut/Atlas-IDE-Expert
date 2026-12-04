unit Atlas.IDE.Bookmarks.Shell.Composition;

// Modul Lesezeichen (#1455): einzige Unit, die persönliche
// Notizen (#545), benannte (#622) und schnelle Lesezeichen (#1104) sowie
// die TODO-Liste des Projekts (#68) erzeugt. Sie meldet in ihrer
// Initialisierung das Modul „atlas.bookmarks“ (Modulschalter bookmarks,
// #1454) bei der Registry von Base an und stellt über dessen Scope bereit:
// - die Teile der Feature-Tabelle (Notes, Bookmarks, QuickBookmarks, PlaceStack für den Ortsstapel #2563, Tours
//   für die Code-Rundgänge #2551),
// - Befehle (Palette), Einträge im Atlas-Menü (Untermenü „Notizen und
//   Lesezeichen“) und im Kontextmenü des Editors, die Tasten der
//   Lesezeichen (Strg+Alt+K, Strg+Umschalt+1…9, Strg+1…9, Strg+Umschalt+K
//   als Akkord, nächstes/voriges),
// - die Schichten der Rinne (IAtlasGutterLayer) und die eigenen Lesezeichen
//   der Übersichtsleiste (IAtlasOverviewBookmarks),
// - Hörer für Einstellungen und Thema,
// - Lesezeichengruppen aus Suchtreffern für andere Module (IAtlasBookmarkGroups, #2557),
// - das Fenster „Lesezeichen“ als Eintrag der Aktivitätsleisten (#3055).
// Die Dienste von Base (Atlas.IDE.Bookmarks.Shell.BaseServices) reicht sie
// den Features als TAtlasMarksBase, die Fenster und Dialoge als
// IAtlasMarksIde, die Liste im Ergebnisfenster als IAtlasResultsItems.
// Die TODO-Liste (Atlas.IDE.Bookmarks.Shell.Todos) fragt den Server
// über TAtlasIdeHost; seine Antwort erreicht das Modul nur, solange es
// angemeldet ist (Regel 3).
// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
// Modulklasse in Atlas.IDE.Bookmarks.Adapters.Module, Befehle, Menü und Tasten in
// Atlas.IDE.Bookmarks.Shell.Commands, Schichten der Rinne in Atlas.IDE.Bookmarks.Shell.GutterLayers.

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Shell.SettingsSection,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Platform.GutterMarks,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Plan,
  Atlas.IDE.Bookmarks.Marks.NoteService,
  Atlas.IDE.Bookmarks.Marks.Service,
  Atlas.IDE.Bookmarks.Marks.Providers.Access,
  Atlas.IDE.Bookmarks.Marks.Hosting.Ide,
  Atlas.IDE.Bookmarks.Marks.Hosting.Window,
  Atlas.IDE.Bookmarks.Shell.Texts,
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickColumn,
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickChord,
  Atlas.IDE.Bookmarks.Marks.Adapters.SavedPlaces,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Bookmarks.Marks.Adapters.BookmarkGroups,
  Atlas.IDE.Bookmarks.Marks.GroupService,
  Atlas.IDE.Bookmarks.Marks.PlaceService,
  Atlas.IDE.Bookmarks.Marks.TourService,
  Atlas.IDE.Bookmarks.Shell.GutterLayers,
  Atlas.IDE.Bookmarks.Shell.Commands,
  Atlas.IDE.Bookmarks.Shell.BaseServices,
  Atlas.IDE.Bookmarks.Shell.Todos,
  Atlas.Plugin.SavedPlaces.Contract,
  Atlas.IDE.Bookmarks.Adapters.Module;

var
  GScope: IAtlasModuleScope;
  GNotesStarted: Boolean;
  GBookmarksStarted: Boolean;
  GQuickColumn: TAtlasIdeQuickColumn;
  GAccess: IAtlasMarksAccess;
  GIde: IAtlasMarksIde;

/// <summary>Zugang der Fenster zu den Lesezeichen und die Fenster selbst, einmal je Anmeldung.</summary>
procedure NeedMarks;
begin
  if GAccess = nil then
  begin
    GAccess := TAtlasMarksAccess.Create(BookmarksBaseServices.CurrentText);
  end;
  if GIde = nil then
  begin
    GIde := TAtlasMarksIde.Create(BookmarksBaseServices, GAccess);
  end;
end;

procedure ReleaseMarks;
begin
  GIde := nil;
  GAccess := nil;
end;

{ Start der Teile (aus der Kompositionswurzel hierher gezogen, #1455) }

procedure StartNotes;
begin
  NeedMarks;
  TAtlasIdeNotes.Start(BookmarksBaseServices, GIde, BaseResultsItems);
  GNotesStarted := True;
end;

procedure StopNotes;
begin
  GNotesStarted := False;
  TAtlasIdeNotes.Release;
end;

function NotesStarted: Boolean;
begin
  Result := GNotesStarted;
end;

procedure StartBookmarks;
begin
  NeedMarks;
  TAtlasIdeBookmarks.Start(BookmarksBaseServices, GIde);
  GBookmarksStarted := True;
end;

procedure StopBookmarks;
begin
  GBookmarksStarted := False;
  TAtlasIdeBookmarkGroups.Release;
  TAtlasIdeBookmarks.Release;
  ClearQuickStatus;
end;

function BookmarksStarted: Boolean;
begin
  Result := GBookmarksStarted;
end;

procedure StartQuickColumn;
begin
  NeedMarks;
  TAtlasIdeQuickChord.Use(BookmarksBaseServices, GAccess);
  GQuickColumn := TAtlasIdeQuickColumn.Create(BookmarksBaseServices, GAccess);
end;

procedure StopQuickColumn;
begin
  TAtlasIdeQuickChord.Release;
  FreeAndNil(GQuickColumn);
end;

function QuickColumnStarted: Boolean;
begin
  Result := GQuickColumn <> nil;
end;

{ Ortsstapel (#2563) }

procedure StartPlaceStack;
begin
  NeedMarks;
  TAtlasIdePlaceStack.Start(BookmarksBaseServices, GIde, PlaceStackPopKeyText);
end;

procedure StopPlaceStack;
begin
  TAtlasIdePlaceStack.Release;
end;

function PlaceStackStarted: Boolean;
begin
  Result := TAtlasIdePlaceStack.Running;
end;

{ Code-Rundgänge (#2551) }

procedure StartTours;
begin
  NeedMarks;
  TAtlasIdeTours.Start(BookmarksBaseServices, GIde);
end;

procedure StopTours;
begin
  TAtlasIdeTours.Release;
end;

function ToursStarted: Boolean;
begin
  Result := TAtlasIdeTours.Running;
end;

{ TODO-Liste des Projekts (#68) }

procedure AllTodos;
begin
  AllProjectTodos(GScope);
end;

procedure FilterTodos;
begin
  FilterProjectTodos(GScope);
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Persönliche Notizen (#545): Befehle auch abgesichert (nur lokale Dateien).
    TAtlasFeaturePart.AtLevel('Notes', TAtlasSafeLevel.Safe, NotesStarted, StartNotes, StopNotes),
    // Benannte Lesezeichen (#622): Befehle auch abgesichert; die Rinne teilt sich die Zeichenschicht mit den
    // Notizen, jede Schicht folgt ihrer Einstellung.
    TAtlasFeaturePart.AtLevel('Bookmarks', TAtlasSafeLevel.Safe, BookmarksStarted, StartBookmarks, StopBookmarks),
    // Schnelle Lesezeichen (#1104): Spalte links der Zeilennummern, Wiederfinden und Übernahme der IDE-Lesezeichen;
    // nach den Lesezeichen (#622), deren Listen sie liest.
    TAtlasFeaturePart.When('QuickBookmarks',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := TAtlasBookmarksPlan.QuickColumnRuns(ALevel, TAtlasSettings.Current.QuickBookmarks);
      end, QuickColumnStarted, StartQuickColumn, StopQuickColumn),
    // Ortsstapel (#2563): nur Merken und Springen, auch abgesichert; navHistory.placeStack prüfen Befehle und
    // Tasten selbst.
    TAtlasFeaturePart.AtLevel('PlaceStack', TAtlasSafeLevel.Safe, PlaceStackStarted, StartPlaceStack,
      StopPlaceStack),
    // Code-Rundgänge (#2551): Dateien neben dem Projekt, Leiste im Editor; auch abgesichert. bookmarks.tours prüfen
    // die Befehle selbst.
    TAtlasFeaturePart.AtLevel('Tours', TAtlasSafeLevel.Safe, ToursStarted, StartTours, StopTours)];
end;

/// <summary>Fenster „Lesezeichen“ als Eintrag der Aktivitätsleisten (#3055), links unten.</summary>
function ActivityItem: IAtlasActivityItem;
const
  cId = 'atlas.bookmarks';
  /// <summary>Codepunkt „Lesezeichen“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E8A4;
  /// <summary>Linke Leiste unter „Atlas-Prüfung“.</summary>
  cOrder = 70;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId,
    TAtlasBookmarksShellTexts.Text(TAtlasBookmarksShellTextId.ActivityBookmarks), cGlyph, TAtlasActivitySide.Left,
    cOrder);
  mParts.IsShown := TAtlasIdeBookmarksWindow.Visible;
  mParts.Show := TAtlasIdeBookmarks.ShowWindow;
  mParts.Hide := TAtlasIdeBookmarksWindow.Hide;
  mParts.DockTo := TAtlasIdeBookmarksWindow.DockTo;
  Result := TAtlasActivityItem.Create(mParts);
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasBookmarksEditorSection.ProvideIn(GScope);
  TAtlasBookmarksKeysSection.ProvideIn(GScope);
end;

/// <summary>Was die Modulklasse von der Composition braucht.</summary>
function ModuleHooks: TAtlasBookmarksModuleHooks;
begin
  Result := BookmarksModuleHooks(AllTodos, FilterTodos, BookmarksStarted);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasBookmarksModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasBookmarksModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasBookmarksModule.Create(ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasKeySource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  GScope.Provide(IAtlasOverviewBookmarks, mRef);
  GScope.Provide(IAtlasActivityItem, ActivityItem);
  // Reiter „Gemerkt“ der Willkommensseite (#755) über den Vertrag (#1456).
  GScope.Provide(IAtlasSavedPlacesSource, TAtlasIdeSavedPlaces.Create as IAtlasSavedPlacesSource);
  // Treffer der Atlas-Suche als Lesezeichengruppe (#2557) über den Vertrag.
  GScope.Provide(IAtlasBookmarkGroups, TAtlasBookmarkGroupsAdapter.Create as IAtlasBookmarkGroups);
  // Schichten der Rinne (#545, #622): vor den Rekursionssymbolen von Base.
  GScope.Provide(IAtlasGutterLayer, TAtlasNotesGutterLayer.Create as IAtlasGutterLayer);
  GScope.Provide(IAtlasGutterLayer, TAtlasBookmarksGutterLayer.Create as IAtlasGutterLayer);
  ProvideSettingsSections;
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasBookmarksModule.cModuleId, HInstance, nil);
  // Nach dem Stoppen der Teile: nichts erreicht das Modul mehr (Regel 3).
  ReleaseModuleHooks;
  ReleaseMarks;
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
