/// <summary>Bildet die uses-Hülle eines Projekts für die Stückliste (#3613) ohne Build: folgt allen uses-, contains-
/// und requires-Einträgen und löst sie wie der Compiler auf.</summary>
/// <remarks>
/// uses-Hülle eines Projekts für die Stückliste (#3613): Ausgehend von der .dpr bzw. .dpk folgt Atlas allen
/// uses-, contains- und requires-Einträgen, löst jede Unit wie der Compiler zu ihrer Quelldatei auf (Projekt,
/// Suchpfade, Bibliothekspfade der Installation) und liest deren uses-Klauseln mit den bedingten Symbolen der
/// gewählten Konfiguration und Plattform. Der Fundort jeder Unit (Installation, Bibliothek, andere Projekte der
/// Projektgruppe, eigenes Projekt) bestimmt später die Komponente. Das geht ohne Build und ohne Compiler.
///
/// Units, die sich nicht finden lassen (keine Installation, weder Quelle noch .dcu), ordnet der Name der Installation
/// zu, wo er zu einer Bibliotheksgruppe passt (Vcl.Forms, SysUtils); sonst bleiben sie "Unknown".</remarks>
unit Atlas.Common.Sbom.Hull;

interface

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Roots;

type
  TSbomHullResult = record
    /// <summary>Alle Units der Hülle in der Reihenfolge, in der sie gefunden wurden.</summary>
    Units: TArray<TSbomUnit>;
    /// <summary>Bibliotheken, die Quelltexte des Projekts, der Projektgruppe und der Bibliotheken zur Laufzeit
    /// laden.</summary>
    Libraries: TArray<TDeclaredLibrary>;
    /// <summary>requires der .dpk des Projekts (Package-Namen); leer bei einer .dpr.</summary>
    Requires: TArray<string>;
    /// <summary>Jüngste Änderung der Quelldateien außerhalb der Installation (UTC); 0 ohne.</summary>
    SourceStamp: TDateTime;
  end;

  TSbomHull = class
  public
    /// <summary>Bildet die Hülle; ARoots ordnet Units außerhalb der Installation dem Projekt oder einer
    /// Bibliothek zu.</summary>
    class function Build(const AInputs: TSbomInputs; ARoots: TSbomRoots): TSbomHullResult; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.UsesGroups,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Projects.UnitResolver,
  Atlas.Common.RuntimeFiles.Declarations,
  Atlas.Common.Sbom.Internals.CompiledUnits,
  Atlas.Common.Sbom.Internals.Groups;

type
  TQueued = record
    Name: string;
    FromDir: string;
  end;

  TSbomHullBuilder = class
  private
    FInputs: TSbomInputs;
    FRoots: TSbomRoots;
    FResolver: TUnitResolver;
    FCompiled: TSbomCompiledUnits;
    FQueue: TQueue<TQueued>;
    FSeenNames: TDictionary<string, Boolean>;
    FSeenFiles: TDictionary<string, Boolean>;
    FGroupFiles: TDictionary<string, string>;
    /// <summary>Dateien (Schlüssel) der Units, die das Projekt selbst nennt; sie gehen der Gruppe vor.</summary>
    FOwnFiles: TDictionary<string, Boolean>;
    FResult: TSbomHullResult;
    FUnits: TList<TSbomUnit>;
    FLibraries: TList<TDeclaredLibrary>;
    procedure IndexGroupFiles;
    function ClassifyFile(const AFileName, AName: string): TSbomUnit;
    function ClassifyName(const AName: string): TSbomUnit;
    procedure Enqueue(const AName, AFromDir: string);
    function ReadSource(const AFileName, AUnitName: string; AScan, AMain: Boolean; out AUses: TArray<string>):
      Boolean;
    procedure Visit(const AItem: TQueued);
    procedure Stamp(const AFileName: string);
  public
    constructor Create(const AInputs: TSbomInputs; ARoots: TSbomRoots);
    destructor Destroy; override;
    function Run: TSbomHullResult;
  end;

{ TSbomHullBuilder }

constructor TSbomHullBuilder.Create(const AInputs: TSbomInputs; ARoots: TSbomRoots);
var
  mFiles: ISbomFiles;
begin
  inherited Create;
  FInputs := AInputs;
  FRoots := ARoots;
  mFiles := AInputs.Files;
  FResolver := TUnitResolver.Create(AInputs.Project, AInputs.LibraryPaths,
    function(AFileName: string): Boolean
    begin
      Result := mFiles.FileExists(AFileName);
    end);
  FResolver.ListUnits :=
    function(AFolder: string): TArray<string>
    begin
      Result := mFiles.ListFiles(AFolder, '*.pas');
    end;
  FCompiled := TSbomCompiledUnits.Create(mFiles, AInputs.Project.SearchPaths + AInputs.LibraryPaths,
    AInputs.Project.Namespaces);
  FQueue := TQueue<TQueued>.Create;
  FSeenNames := TDictionary<string, Boolean>.Create;
  FSeenFiles := TDictionary<string, Boolean>.Create;
  FGroupFiles := TDictionary<string, string>.Create;
  FOwnFiles := TDictionary<string, Boolean>.Create;
  FUnits := TList<TSbomUnit>.Create;
  FLibraries := TList<TDeclaredLibrary>.Create;
  IndexGroupFiles;
end;

destructor TSbomHullBuilder.Destroy;
begin
  FLibraries.Free;
  FUnits.Free;
  FOwnFiles.Free;
  FGroupFiles.Free;
  FSeenFiles.Free;
  FSeenNames.Free;
  FQueue.Free;
  FCompiled.Free;
  FResolver.Free;
  inherited;
end;

procedure TSbomHullBuilder.IndexGroupFiles;
var
  mProject: TProjectInfo;
  mUnit: TProjectUnit;
  mName: string;
begin
  for mUnit in FInputs.Project.Units do
  begin
    FOwnFiles.AddOrSetValue(TProjectPaths.KeyOf(mUnit.FileName), True);
  end;
  for mProject in FInputs.GroupProjects do
  begin
    // Nur ein Package ist eine Komponente des Programms, ein anderes Programm der Gruppe (Tests) nicht.
    if not SameText(ExtractFileExt(mProject.MainSource), '.dpk') then
    begin
      Continue;
    end;
    mName := TProjectPaths.BaseName(mProject.FileName);
    for mUnit in mProject.Units do
    begin
      FGroupFiles.AddOrSetValue(TProjectPaths.KeyOf(mUnit.FileName), mName);
    end;
  end;
end;

function TSbomHullBuilder.ClassifyFile(const AFileName, AName: string): TSbomUnit;
var
  mInstallPath, mGroupProject, mPackage: string;
  mOwn: Boolean;
begin
  Result := Default(TSbomUnit);
  Result.Name := AName;
  Result.FileName := AFileName;
  mOwn := FOwnFiles.ContainsKey(TProjectPaths.KeyOf(AFileName));
  if not mOwn and FGroupFiles.TryGetValue(TProjectPaths.KeyOf(AFileName), mGroupProject) then
  begin
    Result.Origin := TSbomUnitOrigin.GroupProject;
    Result.GroupProject := mGroupProject;
  end
  else if TUsesGroups.InstallPathOf(AFileName, FInputs.BdsRoot, mInstallPath) then
  begin
    Result.Origin := TSbomUnitOrigin.Installation;
    Result.Group := TSbomGroups.OfUnit(AName);
    if Result.Group = '' then
    begin
      Result.Group := TSbomGroups.OfInstallPath(mInstallPath);
    end;
  end
  else
  begin
    Result.Root := FRoots.LibraryRootOf(TProjectPaths.DirectoryOf(AFileName));
    // GetIt-Paket: Kennzeichen im Paket bestimmen die Wurzel, sonst der Paketordner (#3894).
    mPackage := TSbomRoots.CatalogPackageOf(TProjectPaths.DirectoryOf(AFileName));
    if (mPackage <> '') and ((Result.Root = '') or not TSbomRoots.IsInside(mPackage, Result.Root)) then
    begin
      Result.Root := mPackage;
    end;
    if Result.Root <> '' then
    begin
      Result.Origin := TSbomUnitOrigin.Library_;
    end
    else if mOwn or TSbomRoots.IsInside(FRoots.ProjectRoot, TProjectPaths.DirectoryOf(AFileName)) then
    begin
      Result.Origin := TSbomUnitOrigin.Project;
    end
    else
    begin
      Result.Origin := TSbomUnitOrigin.Library_;
    end;
  end;
end;

function TSbomHullBuilder.ClassifyName(const AName: string): TSbomUnit;
begin
  Result := Default(TSbomUnit);
  Result.Name := AName;
  Result.Group := TSbomGroups.OfUnit(AName);
  if Result.Group <> '' then
  begin
    Result.Origin := TSbomUnitOrigin.Installation;
  end
  else
  begin
    Result.Origin := TSbomUnitOrigin.Unknown;
  end;
end;

procedure TSbomHullBuilder.Enqueue(const AName, AFromDir: string);
var
  mItem: TQueued;
begin
  if FSeenNames.ContainsKey(LowerCase(AName)) then
  begin
    Exit;
  end;
  // Schon beim Einreihen merken: Dieselbe Unit steht oft in vielen uses-Klauseln, bevor die erste drankommt.
  FSeenNames.AddOrSetValue(LowerCase(AName), True);
  mItem.Name := AName;
  mItem.FromDir := AFromDir;
  FQueue.Enqueue(mItem);
end;

procedure TSbomHullBuilder.Stamp(const AFileName: string);
var
  mStamp: TDateTime;
begin
  if FInputs.Files.FileStamp(AFileName, mStamp) and (mStamp > FResult.SourceStamp) then
  begin
    FResult.SourceStamp := mStamp;
  end;
end;

/// <summary>Liest AFileName, reiht die eingebundenen Units ein und liefert die Einträge der uses-Listen in AUses;
/// False, wenn sich die Datei nicht lesen lässt.</summary>
function TSbomHullBuilder.ReadSource(const AFileName, AUnitName: string; AScan, AMain: Boolean;
  out AUses: TArray<string>): Boolean;
var
  mText: string;
  mTokens: TArray<TPascalToken>;
  mReference: TUsesReference;
  mDeclared: TDeclaredLibrary;
  mDefines: TArray<string>;
  mDirectory: string;
begin
  AUses := nil;
  Result := FInputs.Files.ReadText(AFileName, mText);
  if not Result then
  begin
    Exit;
  end;
  mDefines := FInputs.Defines;
  if not AScan then
  begin
    mDefines := FInputs.LibraryDefines;
  end;
  mTokens := TPascalLexer.Tokenize(TIndexExtractor.BlankInactive(mText, mDefines));
  mDirectory := TProjectPaths.DirectoryOf(AFileName);
  for mReference in TPascalUses.References(mTokens) do
  begin
    if mReference.List = TUsesListKind.RequiresList then
    begin
      if AMain then
      begin
        FResult.Requires := FResult.Requires + [mReference.Name];
      end;
    end
    else
    begin
      AUses := AUses + [mReference.Name];
      Enqueue(mReference.Name, mDirectory);
    end;
  end;
  if AScan then
  begin
    for mDeclared in TLibraryDeclarations.Scan(mTokens, AUnitName) do
    begin
      FLibraries.Add(mDeclared);
    end;
  end;
end;

procedure TSbomHullBuilder.Visit(const AItem: TQueued);
var
  mPath, mName: string;
  mUnit: TSbomUnit;
begin
  FSeenNames.AddOrSetValue(LowerCase(AItem.Name), True);
  mPath := FResolver.Resolve(AItem.Name, AItem.FromDir);
  if mPath = '' then
  begin
    mPath := FCompiled.Find(AItem.Name);
  end;
  if mPath = '' then
  begin
    FUnits.Add(ClassifyName(AItem.Name));
    Exit;
  end;
  if FSeenFiles.ContainsKey(TProjectPaths.KeyOf(mPath)) then
  begin
    Exit;
  end;
  FSeenFiles.Add(TProjectPaths.KeyOf(mPath), True);
  mName := TProjectPaths.BaseName(mPath);
  FSeenNames.AddOrSetValue(LowerCase(mName), True);
  mUnit := ClassifyFile(mPath, mName);
  // Ohne Quelltext keine uses-Klauseln und kein Stand der Quellen.
  if not TSbomCompiledUnits.IsCompiled(mPath) then
  begin
    if mUnit.Origin <> TSbomUnitOrigin.Installation then
    begin
      Stamp(mPath);
    end;
    // ReadSource reiht nur ein; die Reihenfolge der Units bleibt die des Findens.
    mUnit.UsesKnown := ReadSource(mPath, mName, mUnit.Origin <> TSbomUnitOrigin.Installation, False, mUnit.UsedUnits);
  end;
  FUnits.Add(mUnit);
end;

function TSbomHullBuilder.Run: TSbomHullResult;
var
  mMain: string;
  mUses: TArray<string>;
begin
  mMain := FInputs.Project.MainSource;
  if mMain <> '' then
  begin
    Stamp(mMain);
    ReadSource(mMain, TProjectPaths.BaseName(mMain), True, True, mUses);
  end;
  // System und SysInit bindet der Compiler in jedes Programm ein, ohne dass sie in einer uses-Klausel stehen.
  Enqueue('System', TProjectPaths.DirectoryOf(mMain));
  Enqueue('SysInit', TProjectPaths.DirectoryOf(mMain));
  while FQueue.Count > 0 do
  begin
    Visit(FQueue.Dequeue);
  end;
  FResult.Units := FUnits.ToArray;
  FResult.Libraries := FLibraries.ToArray;
  Result := FResult;
end;

{ TSbomHull }

class function TSbomHull.Build(const AInputs: TSbomInputs; ARoots: TSbomRoots): TSbomHullResult;
var
  mBuilder: TSbomHullBuilder;
begin
  mBuilder := TSbomHullBuilder.Create(AInputs, ARoots);
  try
    Result := mBuilder.Run;
  finally
    mBuilder.Free;
  end;
end;

end.
