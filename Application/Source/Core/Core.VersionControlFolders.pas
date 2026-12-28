/// <summary>Änderungen je Datei, wo svn status Ordner nur als Ganzes nennt (#2587).</summary>
/// <remarks>
/// Host-Rolle Core: svn status nennt neue Ordner ohne Version, mit svn move oder svn copy angelegte und gelöschte
/// Ordner nur einmal. Hier wird daraus je Datei eine Änderung wie bei git: neue und verschobene von der Platte, die
/// gelöschten liefert der Aufrufer (IAtlasVcsSvnDeletedPaths). Einzeln genannte Dateien (in einem verschobenen Ordner
/// geändert) gehen vor. Ordner mit eigener Arbeitskopie (.git, .svn) gehören nicht dazu, Verknüpfungen auf Ordner auch
/// nicht (wie bei git): Sie können im Kreis oder aus der Arbeitskopie hinaus führen. Eine Datei im Konflikt zählt als
/// geändert bzw., wenn sie auf der Platte fehlt, als gelöscht.</remarks>
unit Core.VersionControlFolders;

interface

uses
  Atlas.Common.History.ChangedFiles,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Zerlegt die Einträge von svn status in Dateien.</summary>
  TVcsFolders = class
  public
    /// <summary>Gelöschte und fehlende Pfade aus AChanges, Dateien und Ordner, auch im Konflikt fehlende.</summary>
    class function Deleted(const AChanges: TArray<TAtlasVcsChange>): TArray<string>; static;
    /// <summary>Dateien ohne Version aus AChanges, Ordner zerlegt.</summary>
    class function Untracked(const AChanges: TArray<TAtlasVcsChange>): TArray<string>; static;
    /// <summary>Geänderte, neue, verschobene und gelöschte Dateien mit Version aus AChanges; ADeleted: gelöschte
    /// Dateien, Ordner schon zerlegt. Eine verschobene Datei steht nur unter ihrem neuen Namen da.</summary>
    class function Tracked(const AChanges: TArray<TAtlasVcsChange>;
      const ADeleted: TArray<string>): TArray<TChangedFile>; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Text.Files,
  Atlas.Text.PathKeys;

type
  /// <summary>Menge von Pfaden ohne Rücksicht auf Groß- und Kleinschreibung.</summary>
  TPathSet = class(TDictionary<string, Boolean>)
  public
    /// <summary>Nimmt APath auf.</summary>
    procedure Put(const APath: string);
    /// <summary>Ist APath enthalten?</summary>
    function Has(const APath: string): Boolean;
  end;

  /// <summary>Sammelt die Dateien mit Version.</summary>
  TTrackedFiles = class
  private
    /// <summary>Ergebnis in Reihenfolge.</summary>
    FFiles: TList<TChangedFile>;
    /// <summary>Von svn einzeln genannte Pfade.</summary>
    FListed: TPathSet;
    /// <summary>Bisherige Pfade verschobener Dateien.</summary>
    FMovedAway: TPathSet;
    /// <summary>Mit svn move bzw. svn copy angelegte Ordner, mit Trenner am Ende.</summary>
    FNewFolders: TList<string>;
    /// <summary>Nimmt AFile auf und merkt sich den bisherigen Pfad.</summary>
    procedure Add(const AFile: TChangedFile);
    /// <summary>Nimmt die nicht einzeln genannten Dateien des Ordners aus AChange auf.</summary>
    procedure AddFolder(const AChange: TAtlasVcsChange);
    /// <summary>Bisheriger Pfad zu APath, wenn ein verschobener Ordner aus AChanges ihn enthält; sonst ''.</summary>
    function OldPathOf(const AChanges: TArray<TAtlasVcsChange>; const APath: string): string;
    /// <summary>Liegt APath in einem neu angelegten Ordner?</summary>
    function InNewFolder(const APath: string): Boolean;
  public
    /// <summary>Leere Sammlung zu den Einträgen AChanges.</summary>
    constructor Create(const AChanges: TArray<TAtlasVcsChange>);
    destructor Destroy; override;
    /// <summary>Nimmt die geänderten, neuen und verschobenen Dateien aus AChanges auf.</summary>
    procedure AddChanges(const AChanges: TArray<TAtlasVcsChange>);
    /// <summary>Nimmt die gelöschten Dateien ADeleted auf, die nicht verschoben sind.</summary>
    procedure AddDeleted(const ADeleted: TArray<string>);
    /// <summary>Die gesammelten Dateien.</summary>
    function Files: TArray<TChangedFile>;
  end;

/// <summary>Hat der Ordner AFolder eine eigene Arbeitskopie? In Worktrees und Submodulen ist .git eine Datei.</summary>
function IsWorkingCopy(const AFolder: string): Boolean;
begin
  Result := TDirectory.Exists(TPath.Combine(AFolder, '.svn')) or TDirectory.Exists(TPath.Combine(AFolder, '.git')) or
    TFile.Exists(TPath.Combine(AFolder, '.git'));
end;

/// <summary>Ist AFolder selbst eine Verknüpfung (Junction, Symlink)?</summary>
function IsLinkedFolder(const AFolder: string): Boolean;
var
  mEntry: TSearchRec;
begin
  Result := FindFirst(ExcludeTrailingPathDelimiter(AFolder), TTextFiles.cAnyEntry, mEntry) = 0;
  if Result then
  begin
    Result := TTextFiles.IsLink(mEntry);
    FindClose(mEntry);
  end;
end;

/// <summary>Nimmt alle Dateien in und unter AFolder in AFiles auf, ohne Ordner mit eigener Arbeitskopie und ohne
/// Verknüpfungen auf Ordner; einen nicht lesbaren Ordner übergeht sie.</summary>
procedure CollectFiles(const AFolder: string; AFiles: TList<string>);
var
  mEntry: TSearchRec;
  mPath: string;
begin
  if IsWorkingCopy(AFolder) or
    (FindFirst(TPath.Combine(AFolder, '*'), TTextFiles.cAnyEntry, mEntry) <> 0) then
  begin
    Exit;
  end;
  try
    repeat
      mPath := IncludeTrailingPathDelimiter(AFolder) + mEntry.Name;
      if (mEntry.Attr and faDirectory) = 0 then
      begin
        AFiles.Add(mPath);
      end
      else if (mEntry.Name <> '.') and (mEntry.Name <> '..') and not TTextFiles.IsLink(mEntry) then
      begin
        CollectFiles(mPath, AFiles);
      end;
    until FindNext(mEntry) <> 0;
  finally
    FindClose(mEntry);
  end;
end;

/// <summary>Alle Dateien in und unter AFolder wie CollectFiles, sortiert; leer, wenn AFolder eine Verknüpfung ist.
/// </summary>
function FilesBelow(const AFolder: string): TArray<string>;
var
  mFiles: TList<string>;
begin
  mFiles := TList<string>.Create;
  try
    if not IsLinkedFolder(AFolder) then
    begin
      CollectFiles(AFolder, mFiles);
    end;
    mFiles.Sort;
    Result := mFiles.ToArray;
  finally
    mFiles.Free;
  end;
end;

{ TPathSet }

procedure TPathSet.Put(const APath: string);
begin
  AddOrSetValue(TPathKeys.KeyOf(APath), True);
end;

function TPathSet.Has(const APath: string): Boolean;
begin
  Result := ContainsKey(TPathKeys.KeyOf(APath));
end;

{ TTrackedFiles }

constructor TTrackedFiles.Create(const AChanges: TArray<TAtlasVcsChange>);
var
  mChange: TAtlasVcsChange;
begin
  inherited Create;
  FFiles := TList<TChangedFile>.Create;
  FListed := TPathSet.Create;
  FMovedAway := TPathSet.Create;
  FNewFolders := TList<string>.Create;
  for mChange in AChanges do
  begin
    FListed.Put(mChange.Path);
    if (mChange.Kind = TAtlasVcsChangeKind.Added) and TDirectory.Exists(mChange.Path) then
    begin
      FNewFolders.Add(IncludeTrailingPathDelimiter(mChange.Path));
    end;
  end;
end;

destructor TTrackedFiles.Destroy;
begin
  FNewFolders.Free;
  FMovedAway.Free;
  FListed.Free;
  FFiles.Free;
  inherited;
end;

procedure TTrackedFiles.Add(const AFile: TChangedFile);
begin
  FFiles.Add(AFile);
  if AFile.OldPath <> '' then
  begin
    FMovedAway.Put(AFile.OldPath);
  end;
end;

procedure TTrackedFiles.AddFolder(const AChange: TAtlasVcsChange);
var
  mPath: string;
begin
  for mPath in FilesBelow(AChange.Path) do
  begin
    if FListed.Has(mPath) then
    begin
      Continue;
    end;
    if AChange.OldPath = '' then
    begin
      Add(TChangedFile.Create(mPath, TChangedFileKind.Added));
    end
    else
    begin
      // Nicht einzeln genannt heißt: unverändert.
      Add(TChangedFile.Moved(AChange.OldPath + Copy(mPath, Length(AChange.Path) + 1, MaxInt), mPath, True));
    end;
  end;
end;

function TTrackedFiles.OldPathOf(const AChanges: TArray<TAtlasVcsChange>; const APath: string): string;
var
  mChange: TAtlasVcsChange;
begin
  Result := '';
  for mChange in AChanges do
  begin
    if (mChange.OldPath <> '') and APath.StartsWith(IncludeTrailingPathDelimiter(mChange.Path), True) then
    begin
      Exit(mChange.OldPath + Copy(APath, Length(mChange.Path) + 1, MaxInt));
    end;
  end;
end;

function TTrackedFiles.InNewFolder(const APath: string): Boolean;
var
  mFolder: string;
begin
  for mFolder in FNewFolders do
  begin
    if APath.StartsWith(mFolder, True) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TTrackedFiles.AddChanges(const AChanges: TArray<TAtlasVcsChange>);
var
  mChange: TAtlasVcsChange;
  mOld: string;
  mNew: Boolean;
begin
  for mChange in AChanges do
  begin
    if not (mChange.Kind in [TAtlasVcsChangeKind.Modified, TAtlasVcsChangeKind.Added,
      TAtlasVcsChangeKind.Replaced]) and not ((mChange.Kind = TAtlasVcsChangeKind.Conflicted) and
      TFile.Exists(mChange.Path)) then
    begin
      Continue;
    end;
    if TDirectory.Exists(mChange.Path) then
    begin
      // Geänderte Eigenschaften eines Ordners betreffen keine Datei.
      if mChange.Kind = TAtlasVcsChangeKind.Added then
      begin
        AddFolder(mChange);
      end;
      Continue;
    end;
    mOld := mChange.OldPath;
    mNew := (mChange.Kind = TAtlasVcsChangeKind.Added) or InNewFolder(mChange.Path) or
      ((mChange.Kind = TAtlasVcsChangeKind.Replaced) and (mOld = ''));
    // Im verschobenen Ordner geändert; eine dort mit svn add angemeldete Datei ist neu.
    if (mOld = '') and (mChange.Kind <> TAtlasVcsChangeKind.Added) then
    begin
      mOld := OldPathOf(AChanges, mChange.Path);
    end;
    if mOld <> '' then
    begin
      Add(TChangedFile.Moved(mOld, mChange.Path, False));
    end
    // Ersetzt ohne Vorlage (svn delete, dann svn add): Zu dieser Datei gibt es keinen BASE-Stand.
    else if mNew then
    begin
      Add(TChangedFile.Create(mChange.Path, TChangedFileKind.Added));
    end
    else
    begin
      Add(TChangedFile.Create(mChange.Path, TChangedFileKind.Changed));
    end;
  end;
end;

procedure TTrackedFiles.AddDeleted(const ADeleted: TArray<string>);
var
  mPath: string;
begin
  for mPath in ADeleted do
  begin
    // In einem verschobenen Ordner gelöscht: Die Datei steht schon unter ihrem alten Namen da.
    if not FMovedAway.Has(mPath) and not InNewFolder(mPath) then
    begin
      Add(TChangedFile.Create(mPath, TChangedFileKind.Removed));
    end;
  end;
end;

function TTrackedFiles.Files: TArray<TChangedFile>;
begin
  Result := FFiles.ToArray;
end;

{ TVcsFolders }

class function TVcsFolders.Deleted(const AChanges: TArray<TAtlasVcsChange>): TArray<string>;
var
  mChange: TAtlasVcsChange;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if (mChange.Kind in [TAtlasVcsChangeKind.Deleted, TAtlasVcsChangeKind.Missing]) or
      ((mChange.Kind = TAtlasVcsChangeKind.Conflicted) and not TFile.Exists(mChange.Path) and
      not TDirectory.Exists(mChange.Path)) then
    begin
      Result := Result + [mChange.Path];
    end;
  end;
end;

class function TVcsFolders.Untracked(const AChanges: TArray<TAtlasVcsChange>): TArray<string>;
var
  mChange: TAtlasVcsChange;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if mChange.Kind <> TAtlasVcsChangeKind.Untracked then
    begin
      Continue;
    end;
    if TDirectory.Exists(mChange.Path) then
    begin
      Result := Result + FilesBelow(mChange.Path);
    end
    else
    begin
      Result := Result + [mChange.Path];
    end;
  end;
end;

class function TVcsFolders.Tracked(const AChanges: TArray<TAtlasVcsChange>;
  const ADeleted: TArray<string>): TArray<TChangedFile>;
var
  mFiles: TTrackedFiles;
begin
  mFiles := TTrackedFiles.Create(AChanges);
  try
    mFiles.AddChanges(AChanges);
    mFiles.AddDeleted(ADeleted);
    Result := mFiles.Files;
  finally
    mFiles.Free;
  end;
end;

end.
