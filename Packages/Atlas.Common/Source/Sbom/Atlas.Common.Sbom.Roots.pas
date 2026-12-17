/// <summary>Bestimmt die Bibliothekswurzel einer Unit außerhalb der Installation an Kennzeichen wie .git, Lizenz- oder
/// Paketdateien (#3613).</summary>
/// <remarks>
/// Bibliothekswurzeln für die Stückliste (#3613): Zu welcher Bibliothek gehört eine Unit außerhalb der
/// Installation, und wo liegt deren oberster Ordner (z. B. C:\Komponenten\Spring4D für …\Spring4D\Source\Base)?
///
/// Atlas erkennt den obersten Ordner an Dateien, die eine eigene Bibliothek kennzeichnen: ein Repository (.git),
/// eine Lizenzdatei, ein Paketmanager-Beschreibung (.nuspec, .dspec) und außerhalb des eigenen Projekts auch eine
/// README oder eine Projektgruppe. Der nächste Ordner nach oben mit einem solchen Kennzeichen gilt; so bleiben zwei
/// Bibliotheken, die nebeneinander unter C:\Komponenten liegen, getrennt. Ohne Kennzeichen fasst Merge Ordner
/// zusammen, die ineinander liegen.
/// Das eigene Projekt reicht bis zur Wurzel seines Repositorys: Units darunter sind eigener Code, solange kein
/// Ordner dazwischen eine eigene Bibliothek kennzeichnet (Submodul, mitgelieferte Bibliothek).</remarks>
unit Atlas.Common.Sbom.Roots;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Sbom.Contract;

type
  TSbomRoots = class
  private
    FFiles: ISbomFiles;
    FProjectRoot: string;
    FStrong: TDictionary<string, Boolean>;
    FWeak: TDictionary<string, Boolean>;
    /// <summary>True, wenn der Ordner eine Bibliothek sicher kennzeichnet (.git, .svn, LICENSE*, LICENCE*, COPYING*,
    /// .nuspec, .dspec); das Ergebnis wird je Ordner zwischengespeichert.</summary>
    function HasStrongMarker(const AFolder: string): Boolean;
    /// <summary>True, wenn der Ordner ein schwaches Kennzeichen hat (README*, .groupproj), das nur außerhalb des
    /// eigenen Projekts zählt; zwischengespeichert je Ordner.</summary>
    function HasWeakMarker(const AFolder: string): Boolean;
    /// <summary>Nächster Ordner ab AProjectFolder nach oben mit .git (Ordner oder Datei) oder .svn, höchstens 8
    /// Ebenen; ohne Fund der normalisierte AProjectFolder selbst.</summary>
    function RepositoryRootOf(const AProjectFolder: string): string;
  public
    /// <summary>AProjectFolder ist der Ordner der .dproj.</summary>
    constructor Create(const AFiles: ISbomFiles; const AProjectFolder: string);
    destructor Destroy; override;
    /// <summary>Wurzel des Repositorys des Projekts, sonst der Projektordner.</summary>
    property ProjectRoot: string read FProjectRoot;
    /// <summary>Liegt AFolder unter ARoot oder ist es ARoot (Pfade mit \ oder /, ohne Beachtung der
    /// Schreibweise)?</summary>
    class function IsInside(const ARoot, AFolder: string): Boolean; static;
    /// <summary>Wurzel der Bibliothek, zu der AFolder gehört; '' ohne Kennzeichen (innerhalb des Projekts: eigener
    /// Code).</summary>
    function LibraryRootOf(const AFolder: string): string;
    /// <summary>Setzt bei Units ohne Wurzel (Origin Library_, Root '') die Wurzel nach dem Ordner der Unit: Liegt
    /// ein Ordner in einem anderen, gilt der äußere; sonst bildet der Ordner selbst die Wurzel.</summary>
    class procedure Merge(var AUnits: TArray<TSbomUnit>); static;
    /// <summary>Paketordner eines GetIt-Pakets (…\CatalogRepository\Paket-1.0), in dem AFolder liegt; '' außerhalb
    /// von CatalogRepository (#3894).</summary>
    class function CatalogPackageOf(const AFolder: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Common.Projects.Paths;

const
  cStrongFolders: array[0..1] of string = ('.git', '.svn');
  cStrongMasks: array[0..4] of string = ('LICENSE*', 'LICENCE*', 'COPYING*', '*.nuspec', '*.dspec');
  cWeakMasks: array[0..1] of string = ('README*', '*.groupproj');
  cMaxLevels = 8;

function Key(const AFolder: string): string;
begin
  Result := LowerCase(TProjectPaths.Normalize(AFolder));
end;

{ TSbomRoots }

constructor TSbomRoots.Create(const AFiles: ISbomFiles; const AProjectFolder: string);
begin
  inherited Create;
  FFiles := AFiles;
  FStrong := TDictionary<string, Boolean>.Create;
  FWeak := TDictionary<string, Boolean>.Create;
  FProjectRoot := RepositoryRootOf(AProjectFolder);
end;

destructor TSbomRoots.Destroy;
begin
  FWeak.Free;
  FStrong.Free;
  FFiles := nil;
  inherited;
end;

function TSbomRoots.HasStrongMarker(const AFolder: string): Boolean;
var
  mName, mMask: string;
begin
  if FStrong.TryGetValue(Key(AFolder), Result) then
  begin
    Exit;
  end;
  Result := False;
  for mName in cStrongFolders do
  begin
    Result := Result or FFiles.FolderExists(TProjectPaths.Combine(AFolder, mName)) or
      FFiles.FileExists(TProjectPaths.Combine(AFolder, mName));
  end;
  for mMask in cStrongMasks do
  begin
    Result := Result or (Length(FFiles.ListFiles(AFolder, mMask)) > 0);
  end;
  FStrong.AddOrSetValue(Key(AFolder), Result);
end;

function TSbomRoots.HasWeakMarker(const AFolder: string): Boolean;
var
  mMask: string;
begin
  if FWeak.TryGetValue(Key(AFolder), Result) then
  begin
    Exit;
  end;
  Result := False;
  for mMask in cWeakMasks do
  begin
    Result := Result or (Length(FFiles.ListFiles(AFolder, mMask)) > 0);
  end;
  FWeak.AddOrSetValue(Key(AFolder), Result);
end;

function TSbomRoots.RepositoryRootOf(const AProjectFolder: string): string;
var
  mFolder, mParent: string;
  mLevel: Integer;
begin
  Result := TProjectPaths.Normalize(AProjectFolder);
  mFolder := Result;
  for mLevel := 1 to cMaxLevels do
  begin
    if FFiles.FolderExists(TProjectPaths.Combine(mFolder, '.git')) or
      FFiles.FileExists(TProjectPaths.Combine(mFolder, '.git')) or
      FFiles.FolderExists(TProjectPaths.Combine(mFolder, '.svn')) then
    begin
      Exit(mFolder);
    end;
    mParent := TProjectPaths.DirectoryOf(mFolder);
    if (mParent = '') or SameText(mParent, mFolder) then
    begin
      Break;
    end;
    mFolder := mParent;
  end;
end;

class function TSbomRoots.IsInside(const ARoot, AFolder: string): Boolean;
var
  mRoot, mFolder: string;
begin
  mRoot := Key(ARoot);
  while (mRoot <> '') and CharInSet(mRoot[Length(mRoot)], ['\', '/']) do
  begin
    Delete(mRoot, Length(mRoot), 1);
  end;
  mFolder := Key(AFolder);
  Result := (mRoot <> '') and ((mFolder = mRoot) or StartsStr(mRoot + '\', mFolder) or
    StartsStr(mRoot + '/', mFolder));
end;

function TSbomRoots.LibraryRootOf(const AFolder: string): string;
var
  mFolder, mParent: string;
  mLevel: Integer;
  mInside: Boolean;
begin
  Result := '';
  mInside := IsInside(FProjectRoot, AFolder);
  mFolder := TProjectPaths.Normalize(AFolder);
  for mLevel := 1 to cMaxLevels do
  begin
    // Der Wurzelordner des eigenen Repositorys trägt immer Lizenz und .git: er ist das Projekt, keine Bibliothek.
    if mInside and SameText(mFolder, TProjectPaths.Normalize(FProjectRoot)) then
    begin
      Exit;
    end;
    if HasStrongMarker(mFolder) or (not mInside and HasWeakMarker(mFolder)) then
    begin
      Exit(mFolder);
    end;
    mParent := TProjectPaths.DirectoryOf(mFolder);
    if (mParent = '') or SameText(mParent, mFolder) then
    begin
      Break;
    end;
    mFolder := mParent;
  end;
end;

class procedure TSbomRoots.Merge(var AUnits: TArray<TSbomUnit>);
var
  mFolders: TDictionary<string, Boolean>;
  mIndex: Integer;
  mFolder, mOuter: string;
begin
  mFolders := TDictionary<string, Boolean>.Create;
  try
    for mIndex := 0 to High(AUnits) do
    begin
      if (AUnits[mIndex].Origin = TSbomUnitOrigin.Library_) and (AUnits[mIndex].Root = '') and
        (AUnits[mIndex].FileName <> '') then
      begin
        mFolders.AddOrSetValue(TProjectPaths.DirectoryOf(AUnits[mIndex].FileName), True);
      end;
    end;
    for mIndex := 0 to High(AUnits) do
    begin
      if (AUnits[mIndex].Origin <> TSbomUnitOrigin.Library_) or (AUnits[mIndex].Root <> '') or
        (AUnits[mIndex].FileName = '') then
      begin
        Continue;
      end;
      mOuter := TProjectPaths.DirectoryOf(AUnits[mIndex].FileName);
      // Unter den Ordnern, die den eigenen enthalten, gilt der äußerste (kürzeste).
      for mFolder in mFolders.Keys do
      begin
        if IsInside(mFolder, mOuter) and (Length(mFolder) < Length(mOuter)) then
        begin
          mOuter := mFolder;
        end;
      end;
      AUnits[mIndex].Root := mOuter;
    end;
  finally
    mFolders.Free;
  end;
end;


class function TSbomRoots.CatalogPackageOf(const AFolder: string): string;
const
  cCatalog = '\catalogrepository\';
var
  mFolder: string;
  mStart, mStop: Integer;
begin
  Result := '';
  mFolder := TProjectPaths.Normalize(AFolder).Replace('/', '\') + '\';
  mStart := Pos(cCatalog, LowerCase(mFolder));
  if mStart = 0 then
  begin
    Exit;
  end;
  mStop := PosEx('\', mFolder, mStart + Length(cCatalog));
  if mStop > mStart + Length(cCatalog) then
  begin
    Result := Copy(mFolder, 1, mStop - 1);
  end;
end;

end.
