/// <summary>Gemerkte Stellen des Moduls (Notizen und Lesezeichen) für andere Module als
/// IAtlasSavedPlacesSource.</summary>
/// <remarks>
/// Gemerkte Stellen des Moduls für andere Module (#1456, Vertrag
/// IAtlasSavedPlacesSource): liest die Notizbücher im Ordner der Notizen
/// (#545) und die Lesezeichen neben den Projekten (#622, Ablage im Projekt
/// oder privat nach bookmarks.shared) und springt zu einem Lesezeichen, wenn
/// benannte Lesezeichen eingeschaltet sind. Der Reiter „Gemerkt“ der
/// Willkommensseite (#755) holt die Einträge hierüber, statt die Ablagen des
/// Moduls selbst zu lesen.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Adapters.SavedPlaces;

interface

uses
  Atlas.Plugin.SavedPlaces.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services;

type
  /// <summary>Gemerkte Stellen für andere Module.</summary>
  TAtlasIdeSavedPlaces = class(TInterfacedObject, IAtlasSavedPlacesSource)
  private
    /// <summary>Dienst, der zu einem Lesezeichen springt.</summary>
    FBookmarks: IAtlasBookmarks;
  public
    /// <summary>ABookmarks: Dienst, der zu einem Lesezeichen springt.</summary>
    constructor Create(const ABookmarks: IAtlasBookmarks);
    /// <summary>Notizen aus dem Ordner der Notizen und Lesezeichen der Projekte AProjects als gemerkte
    /// Stellen.</summary>
    function Places(const AProjects: TArray<string>): TAtlasSavedPlaces;
    /// <summary>Springt zum Lesezeichen AId in AProject; False, wenn benannte Lesezeichen aus sind.</summary>
    function OpenBookmark(const AProject, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.SavedPlaces,
  Atlas.Plugin.Settings.Access;

function LoadNotes: TArray<TAtlasNoteBook>;
begin
  Result := nil;
  try
    Result := TAtlasNotes.LoadAll(TAtlasNotes.DefaultFolder);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Notes, E);
    end;
  end;
end;

/// <summary>Liste von AProject in AList, wenn sie Lesezeichen hat; Fehler beim Lesen lassen sie aus.</summary>
function LoadList(const AProject: string; AShared: Boolean; out AList: TAtlasBookmarkList): Boolean;
begin
  Result := False;
  try
    Result := FileExists(AProject) and TAtlasBookmarks.Load(AProject, AShared, AList) and (AList.Count > 0);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Bookmarks, E);
    end;
  end;
end;

function LoadLists(const AProjects: TArray<string>): TArray<TAtlasBookmarkList>;
var
  mSeen: TDictionary<string, Boolean>;
  mProject, mKey: string;
  mShared: Boolean;
  mList: TAtlasBookmarkList;
begin
  Result := nil;
  mShared := TAtlasMarksSettings.Current.BookmarksShared;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mProject in AProjects do
    begin
      mKey := SummaryNormalizedPath(mProject);
      if not SameText(ExtractFileExt(mProject), '.groupproj') and not mSeen.ContainsKey(mKey) then
      begin
        mSeen.Add(mKey, True);
        if LoadList(mProject, mShared, mList) then
        begin
          Result := Result + [mList];
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

{ TAtlasIdeSavedPlaces }

constructor TAtlasIdeSavedPlaces.Create(const ABookmarks: IAtlasBookmarks);
begin
  inherited Create;
  FBookmarks := ABookmarks;
end;

function TAtlasIdeSavedPlaces.Places(const AProjects: TArray<string>): TAtlasSavedPlaces;
begin
  Result := TAtlasBookmarksSavedPlaces.FromNotes(LoadNotes) +
    TAtlasBookmarksSavedPlaces.FromBookmarks(LoadLists(AProjects));
end;

function TAtlasIdeSavedPlaces.OpenBookmark(const AProject, AId: string): Boolean;
begin
  Result := TAtlasSettings.Current.BookmarksNamed;
  if Result then
  begin
    FBookmarks.OpenBookmark(AProject, AId);
  end;
end;

end.
