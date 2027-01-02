/// <summary>Bildet die Stückliste eines Projekts (#3613) aus uses-Hülle, optionalem Map-Abgleich und Laufzeitdateien;
/// gleiche Eingaben ergeben dieselbe Stückliste.</summary>
/// <remarks>
/// Stückliste eines Projekts (#3613): Aus den Eingaben (ausgewertetes Projekt, Bibliothekspfade, Dateizugriff)
/// entsteht die uses-Hülle, optional abgeglichen mit der Map-Datei, dazu die Laufzeitdateien und daraus die
/// Komponenten samt Abhängigkeiten. Das Ergebnis hängt nur vom Stand der Dateien ab, nicht vom Zeitpunkt: gleiche
/// Eingaben, gleiche Stückliste (der Zeitstempel steht für sich in TSbomInputs.Timestamp).</remarks>
unit Atlas.Common.Sbom.Builder;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Sbom.Contract;

type
  TSbomBuilder = class
  public
    /// <summary>Bildet die Stückliste aus den Eingaben: uses-Hülle mit Bibliothekswurzeln, optional mit der Map-Datei
    /// abgeglichen, dazu die Laufzeitdateien im Ausgabeordner und daraus Komponenten und Abhängigkeiten. Liest über
    /// AInputs.Files und fragt AInputs.Repository nach der Versionsverwaltung; ohne Zeitbezug außer
    /// AInputs.Timestamp.</summary>
    class function Build(const AInputs: TSbomInputs): TSbomDocument; static;
    /// <summary>Ordner, in dem die exe des Projekts entsteht (DCC_ExeOutput) bzw. das .bpl eines Packages
    /// (DCC_BplOutput, sonst DCC_ExeOutput); ohne Angabe der Ordner der Projektdatei.</summary>
    class function OutputFolder(const AProject: TProjectInfo): string; static;
    /// <summary>Nur die DLLs neben der exe von AProject, ohne uses-Hülle und damit ohne die ladende Unit.</summary>
    class function LibrariesBesideExe(const AFiles: ISbomFiles; const AProject: TProjectInfo): TArray<TSbomComponent>;
      static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Projects.Paths,
  Atlas.Common.RuntimeFiles.Contract,
  Atlas.Common.RuntimeFiles.Finder,
  Atlas.Common.RuntimeFiles.PeVersion,
  Atlas.Common.Sbom.Internals.Components,
  Atlas.Common.Sbom.Hull,
  Atlas.Common.Sbom.Internals.MapUnits,
  Atlas.Common.Sbom.Roots,
  Atlas.Common.Updates.Ides;

const
  cPackagesProperty = 'DCC_UsePackage';
  cUsePackages = 'UsePackages';
  cExeOutput = 'DCC_ExeOutput';
  cBplOutput = 'DCC_BplOutput';

function IsPackageProject(const AProject: TProjectInfo): Boolean;
begin
  Result := SameText(TProjectPaths.Extension(AProject.MainSource), '.dpk');
end;

function ExeFolderOf(const AProject: TProjectInfo): string;
begin
  Result := '';
  if IsPackageProject(AProject) then
  begin
    Result := TProjectPaths.OutputOf(AProject, cBplOutput);
  end;
  if Result = '' then
  begin
    Result := TProjectPaths.OutputOf(AProject, cExeOutput);
  end;
  if Result = '' then
  begin
    Result := TProjectPaths.DirectoryOf(AProject.FileName);
  end;
end;

/// <summary>Namen der Laufzeit-Packages, mit denen das Projekt gelinkt wird; leer, wenn es nicht mit
/// Laufzeit-Packages linkt.</summary>
function RuntimePackagesOf(const AProject: TProjectInfo): TArray<string>;
var
  mName, mValue: string;
begin
  Result := nil;
  mValue := LowerCase(Trim(TProjectPaths.PropertyOf(AProject, cUsePackages)));
  if not ((mValue = 'true') or (mValue = '1')) then
  begin
    Exit;
  end;
  for mName in TProjectPaths.PropertyOf(AProject, cPackagesProperty).Split([';']) do
  begin
    if (Trim(mName) <> '') and (Pos('$(', mName) = 0) then
    begin
      Result := Result + [Trim(mName)];
    end;
  end;
end;

/// <summary>Ordner der Laufzeit-Packages der Installation: bin für Win32, bin64 für Win64.</summary>
function PackageFoldersOf(const AInputs: TSbomInputs): TArray<string>;
begin
  Result := nil;
  if AInputs.BdsRoot = '' then
  begin
    Exit;
  end;
  if SameText(AInputs.Project.Platform, 'Win64') then
  begin
    Result := [TProjectPaths.Combine(AInputs.BdsRoot, 'bin64')];
  end
  else
  begin
    Result := [TProjectPaths.Combine(AInputs.BdsRoot, 'bin')];
  end;
end;

/// <summary>requires aus dem Hauptquelltext des Projekts AProject (eine .dpk); leer bei anderen.</summary>
function RequiresOf(const AInputs: TSbomInputs; const AProject: TProjectInfo): TArray<string>;
var
  mText: string;
  mReference: TUsesReference;
begin
  Result := nil;
  if not IsPackageProject(AProject) or not AInputs.Files.ReadText(AProject.MainSource, mText) then
  begin
    Exit;
  end;
  for mReference in TPascalUses.References(TPascalLexer.Tokenize(TIndexExtractor.BlankInactive(mText,
    AInputs.Defines))) do
  begin
    if mReference.List = TUsesListKind.RequiresList then
    begin
      Result := Result + [mReference.Name];
    end;
  end;
end;

procedure SortUnits(var AUnits: TArray<TSbomUnit>);
begin
  TArray.Sort<TSbomUnit>(AUnits, TComparer<TSbomUnit>.Construct(
    function(const ALeft, ARight: TSbomUnit): Integer
    begin
      Result := CompareText(ALeft.Name, ARight.Name);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Name, ARight.Name);
      end;
    end));
end;

/// <summary>Gleicht die Units mit der Map-Datei ab und setzt Zustand, Datei und Zeit im Dokument.</summary>
procedure ReconcileWithMap(const AInputs: TSbomInputs; const AHull: TSbomHullResult; const AExeFolder,
  AProgramName: string; var AUnits: TArray<TSbomUnit>; var ADocument: TSbomDocument);
var
  mNames, mKept: TArray<string>;
  mName: string;
begin
  ADocument.MapState := TSbomMapState.NotUsed;
  ADocument.MapFile := TSbomMapUnits.Find(AInputs.Files, AInputs.MapFile, AExeFolder, AProgramName);
  if ADocument.MapFile = '' then
  begin
    if AInputs.MapFile <> '' then
    begin
      ADocument.MapState := TSbomMapState.NotFound;
    end;
    Exit;
  end;
  if not AInputs.Files.FileStamp(ADocument.MapFile, ADocument.MapStamp) then
  begin
    ADocument.MapState := TSbomMapState.NotFound;
    Exit;
  end;
  // Eine Map, die älter ist als die Quellen, beschreibt einen anderen Stand.
  if (AHull.SourceStamp > 0) and (AHull.SourceStamp > ADocument.MapStamp) then
  begin
    ADocument.MapState := TSbomMapState.Stale;
    Exit;
  end;
  if not TSbomMapUnits.Read(AInputs.Files, ADocument.MapFile, mNames) then
  begin
    ADocument.MapState := TSbomMapState.Unreadable;
    Exit;
  end;
  mKept := nil;
  for mName in mNames do
  begin
    if not SameText(mName, AProgramName) then
    begin
      mKept := mKept + [mName];
    end;
  end;
  TSbomMapUnits.Reconcile(AUnits, mKept);
  ADocument.MapState := TSbomMapState.Reconciled;
end;

function RootComponent(const AInputs: TSbomInputs; const AProgramName, AExeFolder: string): TSbomComponent;
var
  mExtension: string;
  mBytes: TBytes;
  mVersion: TRuntimeVersion;
begin
  Result := Default(TSbomComponent);
  Result.Name := AProgramName;
  Result.Version := TSbomComponents.VersionOf(AInputs.Project);
  if IsPackageProject(AInputs.Project) then
  begin
    Result.Kind := TSbomComponentKind.Package;
    mExtension := '.bpl';
  end
  else
  begin
    Result.Kind := TSbomComponentKind.Application;
    mExtension := '';
    if SameText(Copy(AInputs.Project.Platform, 1, 3), 'Win') then
    begin
      mExtension := '.exe';
    end;
  end;
  Result.Ref := TSbomComponents.RefOf('app', AProgramName);
  Result.FileName := TProjectPaths.Combine(AExeFolder, AProgramName + mExtension);
  if not AInputs.Files.FileExists(Result.FileName) then
  begin
    Result.FileName := '';
    Exit;
  end;
  Result.Sha256 := AInputs.Files.Sha256(Result.FileName);
  if (Result.Version = '') and AInputs.Files.ReadBytes(Result.FileName, mBytes) then
  begin
    mVersion := TPeVersionReader.Read(mBytes);
    Result.Version := mVersion.FileVersion;
  end;
end;

function ExcludeRef(const ARefs: TArray<string>; const ARef: string): TArray<string>;
var
  mRef: string;
begin
  Result := nil;
  for mRef in ARefs do
  begin
    if mRef <> ARef then
    begin
      Result := Result + [mRef];
    end;
  end;
end;

procedure LinkDependencies(const AInputs: TSbomInputs; var ADocument: TSbomDocument);
var
  mIndex, mProject: Integer;
  mRefs: TArray<string>;
  mRequires: TArray<string>;
  mOwn: string;
begin
  mRefs := nil;
  for mIndex := 0 to High(ADocument.Components) do
  begin
    mRefs := mRefs + [ADocument.Components[mIndex].Ref];
  end;
  ADocument.Root.DependsOn := mRefs;
  for mIndex := 0 to High(ADocument.Components) do
  begin
    if ADocument.Components[mIndex].Kind <> TSbomComponentKind.GroupPackage then
    begin
      Continue;
    end;
    for mProject := 0 to High(AInputs.GroupProjects) do
    begin
      if SameText(TProjectPaths.BaseName(AInputs.GroupProjects[mProject].FileName), ADocument.Components[mIndex].Name) then
      begin
        mRequires := RequiresOf(AInputs, AInputs.GroupProjects[mProject]);
        mOwn := ADocument.Components[mIndex].Ref;
        ADocument.Components[mIndex].DependsOn := TSbomComponents.DependsOn(mRequires, ADocument.Components);
        // Ein Package hängt nicht von sich selbst ab.
        ADocument.Components[mIndex].DependsOn := ExcludeRef(ADocument.Components[mIndex].DependsOn, mOwn);
      end;
    end;
  end;
end;

{ TSbomBuilder }

class function TSbomBuilder.OutputFolder(const AProject: TProjectInfo): string;
begin
  Result := ExeFolderOf(AProject);
end;

class function TSbomBuilder.LibrariesBesideExe(const AFiles: ISbomFiles; const AProject: TProjectInfo):
  TArray<TSbomComponent>;
begin
  Result := TSbomComponents.FromRuntimeFiles(TRuntimeFileFinder.Find(AFiles, ExeFolderOf(AProject), nil, nil, nil));
end;

class function TSbomBuilder.Build(const AInputs: TSbomInputs): TSbomDocument;
var
  mRoots: TSbomRoots;
  mHull: TSbomHullResult;
  mUnits: TArray<TSbomUnit>;
  mProgram, mExeFolder: string;
  mFiles: TArray<TRuntimeFile>;
  mUnit: TSbomUnit;
begin
  Result := Default(TSbomDocument);
  mProgram := TProjectPaths.BaseName(AInputs.Project.FileName);
  mExeFolder := ExeFolderOf(AInputs.Project);
  mRoots := TSbomRoots.Create(AInputs.Files, TProjectPaths.DirectoryOf(AInputs.Project.FileName));
  try
    mHull := TSbomHull.Build(AInputs, mRoots);
  finally
    mRoots.Free;
  end;
  mUnits := mHull.Units;
  TSbomRoots.Merge(mUnits);
  ReconcileWithMap(AInputs, mHull, mExeFolder, mProgram, mUnits, Result);
  SortUnits(mUnits);
  Result.Units := mUnits;
  Result.Config := AInputs.Project.Config;
  Result.Platform := AInputs.Project.Platform;
  Result.ToolName := AInputs.ToolName;
  Result.ToolVersion := AInputs.ToolVersion;
  Result.Timestamp := AInputs.Timestamp;
  for mUnit in mUnits do
  begin
    if mUnit.Link = TSbomUnitLink.MapOnly then
    begin
      Inc(Result.MapOnlyUnits);
    end
    else if mUnit.Link = TSbomUnitLink.NotLinked then
    begin
      Inc(Result.NotLinkedUnits);
    end;
    if (mUnit.Origin = TSbomUnitOrigin.Unknown) and (mUnit.Link <> TSbomUnitLink.NotLinked) then
    begin
      Result.UnresolvedUnits := Result.UnresolvedUnits + [mUnit.Name];
    end;
  end;
  mFiles := TRuntimeFileFinder.Find(AInputs.Files, mExeFolder, mHull.Libraries, RuntimePackagesOf(AInputs.Project),
    PackageFoldersOf(AInputs), TUpdateIdes.PackageSuffixOfBds(AInputs.BdsVersion));
  Result.Components := TSbomComponents.FromUnits(mUnits, AInputs, mHull.Requires) +
    TSbomComponents.FromRuntimeFiles(mFiles);
  Result.Root := RootComponent(AInputs, mProgram, mExeFolder);
  LinkDependencies(AInputs, Result);
end;

end.
