/// <summary>Reiter „Gemerkt“ von „Weiterarbeiten“ in der IDE: Notizen, Lesezeichen und Favoriten.</summary>
/// <remarks>
/// Teil „Gemerkt“ (welcomePage.saved) des Bereichs „Weiterarbeiten“ (#755) in
/// der IDE: Notizen (#545) und Lesezeichen (#622) der zuletzt geöffneten
/// Projekte (bei Projektgruppen auch ihrer Projekte) und angeheftete Favoriten
/// (#458); für einen Favoriten die Datei der Unit aus den Index-Caches auf der
/// Platte und die Zeile der Deklaration. Abgeteilt aus
/// Atlas.IDE.Welcome.Adapters.Continue (Atlas-Befunde).</remarks>
unit Atlas.IDE.Welcome.Adapters.Continue.Internals.Saved;

interface

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Access,
  Atlas.IDE.Welcome.Page.Contract.Work;

type
  TAtlasIdeContinueSaved = class
  public
    /// <summary>Alle gemerkten Stellen der zuletzt geöffneten Projekte von APage.</summary>
    class function Items(const APage: TAtlasPageAccess): TAtlasSavedItems; static;
    /// <summary>Datei und Zeile (ab 0) der Deklaration des Favoriten AItem; False, wenn die Unit in keinem
    /// Index-Cache steht. ARules sucht die Deklaration.</summary>
    class function FindFavorite(const ARules: IAtlasSavedRules; const AItem: TAtlasSavedItem; out AFileName: string;
      out ALine: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Welcome.Core.IndexFiles,
  Atlas.IDE.Welcome.Adapters.Continue.Internals.Editor,
  System.IOUtils,
  Atlas.IDE.Welcome.Core.Neighbors,
  Atlas.Text.AppData;

/// <summary>Projekte der Projektgruppe AGroup; leer, wenn sie nicht lesbar ist.</summary>
function MembersOf(const ARules: IAtlasSavedRules; const AGroup: string): TArray<string>;
begin
  Result := nil;
  try
    Result := ARules.GroupProjects(AGroup, TAtlasTextFile.LoadText(AGroup));
  except
    // Gruppe nicht lesbar: nur ihr eigener Ordner.
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
    end;
  end;
end;

/// <summary>Zuletzt geöffnete Projekte, bei Projektgruppen dahinter auch deren Projekte (für die Lesezeichen,
/// #622).</summary>
function RecentWithMembers(const APage: TAtlasPageAccess): TArray<string>;
var
  mRecent: TArray<string>;
  mProject: string;
begin
  Result := nil;
  mRecent := nil;
  try
    mRecent := APage.Projects.Recent();
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
    end;
  end;
  for mProject in mRecent do
  begin
    Result := Result + [mProject];
    if SameText(ExtractFileExt(mProject), '.groupproj') and FileExists(mProject) then
    begin
      Result := Result + MembersOf(APage.Saved, mProject);
    end;
  end;
end;

/// <summary>Datei der Unit AUnitName aus den Index-Caches: erst die Projekte, dann die Bibliothek; '' ohne.
/// </summary>
function UnitFile(const AUnitName: string): string;
var
  mRoot, mCache: string;
  mCursor: TCursor;
begin
  Result := '';
  mRoot := TPath.Combine(TAppData.Local, 'Atlas');
  mCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    for mCache in TAtlasWelcomeIndexFiles.CacheFiles(mRoot) + TAtlasWelcomeIndexFiles.LibraryCacheFiles(mRoot) do
    begin
      Result := TAtlasWelcomeIndexFiles.FindUnit(TAtlasWelcomeIndexFiles.LoadUnits(mCache), AUnitName);
      if (Result <> '') and FileExists(Result) then
      begin
        Break;
      end;
      Result := '';
    end;
  finally
    Screen.Cursor := mCursor;
  end;
end;

{ TAtlasIdeContinueSaved }

class function TAtlasIdeContinueSaved.Items(const APage: TAtlasPageAccess): TAtlasSavedItems;
var
  mList: IAtlasSavedList;
begin
  // Notizen (#545) und Lesezeichen (#622) vom Modul Lesezeichen (#1456), Favoriten von Base.
  mList := APage.NewSavedList();
  Result := mList.Collect(TAtlasWelcomeWorkNeighbors.SavedPlaces(RecentWithMembers(APage)));
end;

class function TAtlasIdeContinueSaved.FindFavorite(const ARules: IAtlasSavedRules; const AItem: TAtlasSavedItem;
  out AFileName: string; out ALine: Integer): Boolean;
begin
  ALine := 0;
  AFileName := UnitFile(AItem.UnitName);
  Result := AFileName <> '';
  if Result then
  begin
    ALine := ARules.DeclarationLine(TAtlasIdeContinueEditor.FileText(AFileName), AItem.TypeName,
      AItem.Member);
    if ALine < 0 then
    begin
      ALine := 0;
    end;
  end;
end;

end.
