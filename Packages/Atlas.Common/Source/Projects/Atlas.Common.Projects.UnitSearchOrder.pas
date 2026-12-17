/// <summary>Suchreihenfolge des Compilers für Units (#1016, #2624) mit Namensräumen und Unit-Aliasen, für ersten Fund
/// oder alle Fundorte.</summary>
/// <remarks>
/// Suchreihenfolge des Compilers für Units (#1016, #2624): Projektordner, Suchpfade der .dproj, DCU-Ausgabeordner und
/// Bibliothekspfade, je Ordner Name.pas oder Name.dcu, auch mit jedem Unit-Namespace davor (SysUtils →
/// System.SysUtils) und über Unit-Aliase (WinTypes → Winapi.Windows). Beide Fragen beantwortet dieselbe Schleife:
/// „Findet der Compiler die Unit?“ (TUnitLookup, erster Fund) und „Wo liegt sie überall?“ (Suchpfad-Doktor, alle
/// Funde). Die gewinnende Fassung des Doktors ist damit die, die TUnitLookup als erste findet.
///
/// Ein Eintrag des Projekts mit Pfad (DCCReference, „in 'Pfad'“) gilt allein: Der Compiler sucht dann nicht weiter,
/// der Fund ist die Datei des Eintrags.</remarks>
unit Atlas.Common.Projects.UnitSearchOrder;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Projects.Contract.UnitSources,
  Atlas.Common.Projects.UnitAliases,
  Atlas.Common.Projects.UnitListings;

type
  /// <summary>Ein Ordner der Suchreihenfolge.</summary>
  TUnitSearchFolder = record
    Path: string;
    Origin: TUnitHitOrigin;
    /// <summary>Der Ordner steht weiter vorn schon einmal in der Reihenfolge: Er zählt dort.</summary>
    Repeated: Boolean;
  end;

  TUnitSearchOrder = class
  private
    FProject: TProjectInfo;
    // Unit-Aliase des Projekts samt Vorgaben von Delphi.
    FAliases: TArray<TUnitAlias>;
    FFolders: TArray<TUnitSearchFolder>;
    FPaths: TArray<string>;
    FListings: TUnitFolderListings;
    // Name der Projekt-Unit (klein) -> Datei, absolut.
    FProjectFiles: TDictionary<string, string>;
    FFileStat: TUnitLookupFileStat;
    /// <summary>Fundorte der Formen ANames in den Ordnern der Suchreihenfolge (wiederholte Ordner zählen nicht);
    /// AFirstOnly hört nach dem ersten Ordner mit Treffer auf.</summary>
    function Walk(const ANames: TArray<string>; AFirstOnly: Boolean): TUnitHits;
    /// <summary>Fund als Projektdatei für eine der Formen ANames; False und leerer Fund ohne.</summary>
    function ProjectHit(const ANames: TArray<string>; out AHit: TUnitHit): Boolean;
    /// <summary>Liest Änderungszeit und Größe der Datei in AFacts, wenn es sie gibt und ein Abfrage-Rückruf gesetzt
    /// ist.</summary>
    procedure ReadFacts(var AFacts: TUnitFileFacts);
  public
    /// <summary>AListings gehört dem Aufrufer und muss die Suchordnung überleben.</summary>
    constructor Create(const ASetup: TUnitLookupSetup; AListings: TUnitFolderListings);
    destructor Destroy; override;
    /// <summary>Die Namen, unter denen der Compiler AUnitName sucht: der Name selbst, mit jedem Namespace davor und
    /// über einen Unit-Alias.</summary>
    function Candidates(const AUnitName: string): TArray<string>;
    /// <summary>Liegt eine der Fassungen ANames (.pas oder .dcu) in einem Ordner der Reihenfolge?</summary>
    function InFolders(const ANames: TArray<string>): Boolean;
    /// <summary>Alle Fundorte von AUnitName in Compiler-Reihenfolge, mit Datum und Größe der Dateien.</summary>
    function Hits(const AUnitName: string): TUnitHits;
    /// <summary>Ordner mit offenem Makro, die sich nicht lesen lassen.</summary>
    function OpenFolders: TArray<string>;
    /// <summary>Die Ordner in Compiler-Reihenfolge (Projektordner, Suchpfade, DCU-Ausgabe, Bibliothek).</summary>
    property Folders: TArray<string> read FPaths;
  end;

implementation

uses
  Atlas.Common.Projects.Paths,
  Atlas.Text.Names;

/// <summary>Hängt APath an AFolders; Repeated, wenn der Ordner schon in ASeen steht.</summary>
procedure AddFolder(AFolders: TList<TUnitSearchFolder>; ASeen: TDictionary<string, Boolean>; const APath: string;
  AOrigin: TUnitHitOrigin);
var
  mFolder: TUnitSearchFolder;
begin
  mFolder.Path := APath;
  mFolder.Origin := AOrigin;
  mFolder.Repeated := ASeen.ContainsKey(TTextNames.FolderKey(APath));
  ASeen.AddOrSetValue(TTextNames.FolderKey(APath), True);
  AFolders.Add(mFolder);
end;

/// <summary>Die Ordner, die der Compiler durchsucht, in seiner Reihenfolge.</summary>
function FoldersOf(const ASetup: TUnitLookupSetup): TArray<TUnitSearchFolder>;
var
  mFolders: TList<TUnitSearchFolder>;
  mSeen: TDictionary<string, Boolean>;
  mPath: string;
begin
  mFolders := TList<TUnitSearchFolder>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    if ASetup.Project.FileName <> '' then
    begin
      AddFolder(mFolders, mSeen, TProjectPaths.DirectoryOf(ASetup.Project.FileName), TUnitHitOrigin.ProjectFolder);
    end;
    for mPath in ASetup.Project.SearchPaths do
    begin
      AddFolder(mFolders, mSeen, mPath, TUnitHitOrigin.SearchPath);
    end;
    mPath := TProjectPaths.DcuOutputOf(ASetup.Project);
    if mPath <> '' then
    begin
      AddFolder(mFolders, mSeen, mPath, TUnitHitOrigin.DcuOutput);
    end;
    for mPath in ASetup.LibraryPaths do
    begin
      AddFolder(mFolders, mSeen, mPath, TUnitHitOrigin.Library_);
    end;
    Result := mFolders.ToArray;
  finally
    mSeen.Free;
    mFolders.Free;
  end;
end;

/// <summary>Die Datei einer Projekt-Unit, absolut zum Projektordner.</summary>
function ProjectFileOf(const AProject: TProjectInfo; const AUnit: TProjectUnit): string;
begin
  Result := AUnit.FileName;
  if (Result <> '') and not TProjectPaths.IsAbsolute(Result) and (AProject.FileName <> '') then
  begin
    Result := TProjectPaths.Combine(TProjectPaths.DirectoryOf(AProject.FileName), Result);
  end;
end;

/// <summary>Der Fund in AFolder mit den Dateien AFiles (ohne Datum und Größe).</summary>
function HitIn(const AFolder: TUnitSearchFolder; const AFiles: TUnitListedFiles): TUnitHit;
begin
  Result := Default(TUnitHit);
  Result.Origin := AFolder.Origin;
  Result.Folder := AFolder.Path;
  Result.UnitName := AFiles.Name;
  Result.Source.FileName := AFiles.Source;
  Result.Compiled.FileName := AFiles.Compiled;
end;

{ TUnitSearchOrder }

constructor TUnitSearchOrder.Create(const ASetup: TUnitLookupSetup; AListings: TUnitFolderListings);
var
  mFolder: TUnitSearchFolder;
  mUnit: TProjectUnit;
begin
  inherited Create;
  FProject := ASetup.Project;
  FAliases := TUnitAliases.OfProject(FProject);
  FListings := AListings;
  FFileStat := ASetup.FileStat;
  FFolders := FoldersOf(ASetup);
  for mFolder in FFolders do
  begin
    FPaths := FPaths + [mFolder.Path];
  end;
  FProjectFiles := TDictionary<string, string>.Create;
  for mUnit in FProject.Units do
  begin
    FProjectFiles.AddOrSetValue(LowerCase(mUnit.Name), ProjectFileOf(FProject, mUnit));
  end;
end;

destructor TUnitSearchOrder.Destroy;
begin
  FProjectFiles.Free;
  inherited;
end;

function TUnitSearchOrder.Candidates(const AUnitName: string): TArray<string>;
var
  mNamespace, mTarget: string;
begin
  Result := [AUnitName];
  for mNamespace in FProject.Namespaces do
  begin
    Result := Result + [mNamespace + '.' + AUnitName];
  end;
  // dcc ersetzt einen Alias durch seine Unit und sucht diese wie jede andere (WinTypes → Winapi.Windows).
  if TUnitAliases.Target(FAliases, AUnitName, mTarget) then
  begin
    Result := Result + [mTarget];
    for mNamespace in FProject.Namespaces do
    begin
      Result := Result + [mNamespace + '.' + mTarget];
    end;
  end;
end;

function TUnitSearchOrder.Walk(const ANames: TArray<string>; AFirstOnly: Boolean): TUnitHits;
var
  mHits: TList<TUnitHit>;
  mFolder: TUnitSearchFolder;
  mName: string;
  mFiles: TUnitListedFiles;
begin
  mHits := TList<TUnitHit>.Create;
  try
    for mFolder in FFolders do
    begin
      for mName in ANames do
      begin
        if not mFolder.Repeated and FListings.Files(mFolder.Path, mName, mFiles) then
        begin
          mHits.Add(HitIn(mFolder, mFiles));
        end;
      end;
      if AFirstOnly and (mHits.Count > 0) then
      begin
        Break;
      end;
    end;
    Result := mHits.ToArray;
  finally
    mHits.Free;
  end;
end;

function TUnitSearchOrder.InFolders(const ANames: TArray<string>): Boolean;
begin
  Result := Length(Walk(ANames, True)) > 0;
end;

function TUnitSearchOrder.ProjectHit(const ANames: TArray<string>; out AHit: TUnitHit): Boolean;
var
  mName, mFile: string;
begin
  Result := False;
  AHit := Default(TUnitHit);
  for mName in ANames do
  begin
    if FProjectFiles.TryGetValue(LowerCase(mName), mFile) then
    begin
      AHit.Origin := TUnitHitOrigin.ProjectFile;
      AHit.UnitName := mName;
      AHit.Folder := TProjectPaths.DirectoryOf(mFile);
      AHit.Source.FileName := mFile;
      Exit(True);
    end;
  end;
end;

procedure TUnitSearchOrder.ReadFacts(var AFacts: TUnitFileFacts);
begin
  if AFacts.Exists and Assigned(FFileStat) then
  begin
    AFacts.Known := FFileStat(AFacts.FileName, AFacts.Stamp, AFacts.Size);
  end;
end;

function TUnitSearchOrder.Hits(const AUnitName: string): TUnitHits;
var
  mNames: TArray<string>;
  mProject: TUnitHit;
  mIndex: Integer;
begin
  mNames := Candidates(AUnitName);
  if ProjectHit(mNames, mProject) then
  begin
    SetLength(Result, 1);
    Result[0] := mProject;
  end
  else
  begin
    Result := Walk(mNames, False);
  end;
  for mIndex := 0 to High(Result) do
  begin
    ReadFacts(Result[mIndex].Source);
    ReadFacts(Result[mIndex].Compiled);
  end;
end;

function TUnitSearchOrder.OpenFolders: TArray<string>;
var
  mFolder: TUnitSearchFolder;
begin
  Result := nil;
  for mFolder in FFolders do
  begin
    if not mFolder.Repeated and HasOpenMacro(mFolder.Path) then
    begin
      Result := Result + [mFolder.Path];
    end;
  end;
end;

end.
