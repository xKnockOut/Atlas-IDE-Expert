/// <summary>Modul Lesezeichen: einzige Unit, die Notizen, Lesezeichen und die TODO-Liste erzeugt und das Modul
/// anmeldet.</summary>
/// <remarks>
/// Modul Lesezeichen (#1455): einzige Unit, die persönliche
/// Notizen (#545), benannte (#622) und schnelle Lesezeichen (#1104) sowie
/// die TODO-Liste des Projekts (#68) erzeugt. Sie meldet in ihrer
/// Initialisierung das Modul „atlas.bookmarks“ (Modulschalter bookmarks,
/// #1454) bei der Registry von Base an und stellt über dessen Scope bereit:
/// - die Teile der Feature-Tabelle (Notes, Bookmarks, QuickBookmarks, PlaceStack für den Ortsstapel #2563, Tours
///   für die Code-Rundgänge #2551),
/// - Befehle (Palette), Einträge im Atlas-Menü (Untermenü „Notizen und
///   Lesezeichen“) und im Kontextmenü des Editors, die Tasten der
///   Lesezeichen (Strg+Alt+K, Strg+Umschalt+1…9, Strg+1…9, Strg+Umschalt+K
///   als Akkord, nächstes/voriges),
/// - die Schichten der Rinne (IAtlasGutterLayer) und die eigenen Lesezeichen
///   der Übersichtsleiste (IAtlasOverviewBookmarks),
/// - Hörer für Einstellungen und Thema,
/// - Lesezeichengruppen aus Suchtreffern für andere Module (IAtlasBookmarkGroups, #2557),
/// - das Fenster „Lesezeichen“ als Eintrag der Aktivitätsleisten (#3055).
/// Die Dienste des Features Marks hält sie als IAtlasMarksServices und gibt sie
/// nach dem Abmelden frei.
/// Die Dienste von Base (Atlas.IDE.Bookmarks.Shell.BaseServices) reicht sie
/// den Features als TAtlasMarksBase, die Fenster und Dialoge als
/// IAtlasMarksIde, die Liste im Ergebnisfenster als IAtlasResultsItems.
/// Die TODO-Liste (Atlas.IDE.Bookmarks.Shell.Todos) fragt den Server
/// über TAtlasIdeHost, ebenso „Nach … umziehen“ verwaister Notizen
/// (Atlas.IDE.Bookmarks.Shell.NoteMoves, #3334); seine Antwort erreicht das
/// Modul nur, solange es angemeldet ist (Regel 3).
/// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
/// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
/// Modulklasse in Atlas.IDE.Bookmarks.Adapters.Module, Befehle, Menü und Tasten in
/// Atlas.IDE.Bookmarks.Shell.Commands, Schichten der Rinne in Atlas.IDE.Bookmarks.Shell.GutterLayers.</remarks>
unit Atlas.IDE.Bookmarks.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Bookmarks.Marks.Hosting.SettingsSection,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.ToolsApi.Editor.Contract.GutterLayer,
  Atlas.ToolsApi.Projects.Roots,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Providers.Services,
  Atlas.IDE.Bookmarks.Core.CommandPlan,
  Atlas.IDE.Bookmarks.Marks.Hosting.Ide,
  Atlas.IDE.Bookmarks.Shell.Activity,
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickColumn,
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickChord,
  Atlas.IDE.Bookmarks.Marks.Adapters.SavedPlaces,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Bookmarks.Marks.Adapters.BookmarkGroups,
  Atlas.IDE.Bookmarks.Shell.GutterLayers,
  Atlas.IDE.Bookmarks.Shell.Commands,
  Atlas.IDE.Bookmarks.Shell.CommandRuns,
  Atlas.IDE.Bookmarks.Shell.BaseServices,
  Atlas.IDE.Bookmarks.Shell.Todos,
  Atlas.Plugin.SavedPlaces.Contract,
  Atlas.IDE.Bookmarks.Adapters.Module;

var
  GScope: IAtlasModuleScope;
  GNotesStarted: Boolean;
  GBookmarksStarted: Boolean;
  GQuickColumn: TAtlasIdeQuickColumn;
  GQuickChord: TAtlasIdeQuickChord;
  GMarks: IAtlasMarksServices;
  GIde: IAtlasMarksIde;

/// <summary>Fenster der Lesezeichen und Notizen, einmal je Anmeldung.</summary>
procedure NeedMarks;
begin
  if GIde = nil then
  begin
    // Vor dem ersten Lesen: Wurzeln der IDE und des Bibliothekspfads für $(Name) in Pfaden (#3337).
    GMarks.UsePathRoots(TAtlasIdePathRoots.Read);
    GIde := TAtlasMarksIde.Create(BookmarksBaseServices, GMarks.Access);
  end;
end;

/// <summary>Oberfläche der laufenden Anmeldung für den Eintrag der Aktivitätsleiste; nil vor dem ersten Teil.
/// </summary>
function RunningIde: IAtlasMarksIde;
begin
  Result := GIde;
end;

procedure ReleaseMarks;
begin
  GIde := nil;
  GMarks := nil;
end;

{ Start der Teile (aus der Kompositionswurzel hierher gezogen, #1455) }

procedure StartNotes;
begin
  NeedMarks;
  GMarks.Notes.Start(NotesBaseServices(GScope), GIde, BaseResultsItems);
  GNotesStarted := True;
end;

procedure StopNotes;
begin
  GNotesStarted := False;
  GMarks.Notes.Release;
end;

function NotesStarted: Boolean;
begin
  Result := GNotesStarted;
end;

procedure StartBookmarks;
begin
  NeedMarks;
  GMarks.Bookmarks.Start(BookmarksBaseServices, GIde);
  GBookmarksStarted := True;
end;

procedure StopBookmarks;
begin
  GBookmarksStarted := False;
  GMarks.Groups.Release;
  GMarks.Bookmarks.Release;
  ClearQuickStatus;
end;

function BookmarksStarted: Boolean;
begin
  Result := GBookmarksStarted;
end;

procedure StartQuickColumn;
begin
  NeedMarks;
  GQuickChord := TAtlasIdeQuickChord.Create(BookmarksBaseServices, GMarks.Access);
  GQuickColumn := TAtlasIdeQuickColumn.Create(BookmarksBaseServices, GMarks.Access);
end;

procedure StopQuickColumn;
begin
  FreeAndNil(GQuickChord);
  FreeAndNil(GQuickColumn);
end;

function QuickColumnStarted: Boolean;
begin
  Result := GQuickColumn <> nil;
end;

/// <summary>Erster Teil des Akkords; ohne laufende Spalte bleibt er bei der IDE.</summary>
function QuickChordPressed: Boolean;
begin
  Result := (GQuickChord <> nil) and GQuickChord.Pressed;
end;

procedure CancelQuickChord;
begin
  if GQuickChord <> nil then
  begin
    GQuickChord.Cancel;
  end;
end;

{ Ortsstapel (#2563) }

procedure StartPlaceStack;
begin
  NeedMarks;
  GMarks.Places.Start(BookmarksBaseServices, GIde, PlaceStackPopKeyText);
end;

procedure StopPlaceStack;
begin
  GMarks.Places.Release;
end;

function PlaceStackStarted: Boolean;
begin
  Result := (GMarks <> nil) and GMarks.Places.Running;
end;

{ Code-Rundgänge (#2551) }

procedure StartTours;
begin
  NeedMarks;
  GMarks.Tours.Start(BookmarksBaseServices, GIde);
end;

procedure StopTours;
begin
  GMarks.Tours.Release;
end;

function ToursStarted: Boolean;
begin
  Result := (GMarks <> nil) and GMarks.Tours.Running;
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
        Result := TAtlasBookmarksCommandPlan.QuickColumnRuns(ALevel, QuickBookmarksVisible);
      end, QuickColumnStarted, StartQuickColumn, StopQuickColumn),
    // Ortsstapel (#2563): nur Merken und Springen, auch abgesichert; navHistory.placeStack prüfen Befehle und
    // Tasten selbst.
    TAtlasFeaturePart.AtLevel('PlaceStack', TAtlasSafeLevel.Safe, PlaceStackStarted, StartPlaceStack,
      StopPlaceStack),
    // Code-Rundgänge (#2551): Dateien neben dem Projekt, Leiste im Editor; auch abgesichert. bookmarks.tours prüfen
    // die Befehle selbst.
    TAtlasFeaturePart.AtLevel('Tours', TAtlasSafeLevel.Safe, ToursStarted, StartTours, StopTours)];
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasBookmarksEditorSection);
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasBookmarksKeysSection);
end;

/// <summary>Was die Modulklasse von der Composition braucht.</summary>
function ModuleHooks: TAtlasBookmarksModuleHooks;
var
  mCalls: TAtlasBookmarksPartCalls;
begin
  mCalls := Default(TAtlasBookmarksPartCalls);
  mCalls.AllTodos := AllTodos;
  mCalls.FilterTodos := FilterTodos;
  mCalls.BookmarksStarted := BookmarksStarted;
  mCalls.ChordPressed := QuickChordPressed;
  mCalls.CancelChord := CancelQuickChord;
  Result := BookmarksModuleHooks(GMarks, mCalls);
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
  GMarks := TAtlasMarksServices.Create;
  mModule := TAtlasBookmarksModule.Create(BookmarksModuleName, ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GMarks.OwnSettings(GScope);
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
  ProvideBookmarksActivity(GScope, RunBookmarkWindow, RunningIde);
  // Reiter „Gemerkt“ der Willkommensseite (#755) über den Vertrag (#1456).
  GScope.Provide(IAtlasSavedPlacesSource, TAtlasIdeSavedPlaces.Create(GMarks.Bookmarks) as IAtlasSavedPlacesSource);
  // Treffer der Atlas-Suche als Lesezeichengruppe (#2557) über den Vertrag.
  GScope.Provide(IAtlasBookmarkGroups,
    TAtlasBookmarkGroupsAdapter.Create(GMarks.Groups) as IAtlasBookmarkGroups);
  // Schichten der Rinne (#545, #622): vor den Rekursionssymbolen von Base.
  GScope.Provide(IAtlasGutterLayer, TAtlasNotesGutterLayer.Create(GMarks.Notes) as IAtlasGutterLayer);
  GScope.Provide(IAtlasGutterLayer,
    TAtlasBookmarksGutterLayer.Create(GMarks.Bookmarks) as IAtlasGutterLayer);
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
  TAtlasModuleHost.Load(TAtlasBookmarksModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasBookmarksModule.cModuleId, HInstance, UnregisterModule);

end.
