/// <summary>Pfadlisten der IDE für den Pfad-Editor (#781): lesen, schreiben und $(…) einsetzen.</summary>
/// <remarks>
/// - Der Suchpfad (DCC_UnitSearchPath) je Ebene des aktiven Projekts über Atlas.ToolsApi.Files.ProjectPaths, der
///   Bibliothekspfad je Plattform der IDE über dieselbe Unit (Registry).
/// - $(…) wird eingesetzt wie in der IDE: Makros je Plattform und Konfiguration der Ebene, einmal je Load berechnet.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Adapters.PathEditor;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.IDE.Build.Framework.Paths.Contract,
  Atlas.IDE.Build.PathEditor.Contract;

type
  /// <summary>Die Pfadlisten über Open Tools API und Registry.</summary>
  TAtlasIdePathLists = class(TInterfacedObject, IAtlasPathLists)
  private
    FLogic: IAtlasPathLevelLogic;
    /// <summary>Aktives Projekt mit Konfiguration und Plattform; ohne Projekt nur die Version der IDE.</summary>
    FContext: TAtlasProjectContext;
    /// <summary>Ordner, zu dem relative Einträge gerechnet werden (Ordner der .dproj), '' ohne.</summary>
    FFolder: string;
    /// <summary>Werte für $(…) je Plattform und Konfiguration; Load leert sie.</summary>
    FVariables: TDictionary<string, TAtlasPathVariable>;
    /// <summary>Suchpfad des aktiven Projekts; False ohne Projekt.</summary>
    function LoadSearch(out ASource: TAtlasPathSource): Boolean;
    /// <summary>Bibliothekspfad je Plattform der IDE; False ohne Plattform.</summary>
    function LoadLibrary(out ASource: TAtlasPathSource): Boolean;
    /// <summary>Werte für $(…) auf der Ebene.</summary>
    function VariableFor(const ALevel: TAtlasPathLevel): TAtlasPathVariable;
    /// <summary>Schreibt die Ebene: den eigenen Wert der Option im Projekt bzw. den Bibliothekspfad der Plattform.
    /// </summary>
    function WriteLevel(const ASource: TAtlasPathSource; const ALevel: TAtlasPathLevel): Boolean;
  public
    /// <summary>ALogic rechnet die Listen in Ebenen um.</summary>
    constructor Create(const ALogic: IAtlasPathLevelLogic);
    /// <summary>Gibt die berechneten Makros frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Load(AKind: TAtlasPathKind; out ASource: TAtlasPathSource): Boolean;
    /// <summary>Schreibt alle geänderten Ebenen; schlägt eine fehl, bleibt der Rest geschrieben und das Ergebnis ist
    /// False.</summary>
    function Store(const ASource: TAtlasPathSource; const AChanged: TArray<Integer>): Boolean;
    /// <inheritdoc/>
    function Expand(const ALevel: TAtlasPathLevel; const AText: string; out AResolved: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Projects.OptionValues,
  Atlas.IDE.Build.Framework.Paths.List,
  Atlas.ToolsApi.Projects.Context,
  Atlas.ToolsApi.Environment.Registry,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.ProjectPaths;

const
  /// <summary>Option, deren Wert der Suchpfad ist.</summary>
  cSearchOption = 'DCC_UnitSearchPath';

{ TAtlasIdePathLists }

constructor TAtlasIdePathLists.Create(const ALogic: IAtlasPathLevelLogic);
begin
  inherited Create;
  FLogic := ALogic;
  FVariables := TDictionary<string, TAtlasPathVariable>.Create;
end;

destructor TAtlasIdePathLists.Destroy;
begin
  FVariables.Free;
  inherited Destroy;
end;

function TAtlasIdePathLists.LoadSearch(out ASource: TAtlasPathSource): Boolean;
var
  mFile: string;
  mProject: IOTAProject;
  mLevels: TAtlasIdePathLevels;
  mValues: TArray<TAtlasPathLevelValue>;
  mIndex: Integer;
begin
  ASource := Default(TAtlasPathSource);
  mFile := TAtlasIdeFiles.ActiveProjectFile;
  mProject := TAtlasIdeFiles.GroupProject(mFile);
  Result := (mProject <> nil) and TAtlasIdeProjectPaths.Levels(mFile, cSearchOption, mLevels, ASource.Active);
  if not Result then
  begin
    Exit;
  end;
  FContext := TAtlasIdeProjectContext.Read(mProject);
  FFolder := ExtractFileDir(mFile);
  ASource.Kind := TAtlasPathKind.Search;
  ASource.Project := mFile;
  ASource.Folder := FFolder;
  ASource.Option := cSearchOption;
  SetLength(mValues, Length(mLevels));
  for mIndex := 0 to High(mLevels) do
  begin
    mValues[mIndex].IsBase := mLevels[mIndex].IsBase;
    mValues[mIndex].Config := mLevels[mIndex].Config;
    mValues[mIndex].Platform := mLevels[mIndex].Platform;
    mValues[mIndex].Value := mLevels[mIndex].Value;
  end;
  ASource.Levels := FLogic.SearchLevels(mValues);
end;

function TAtlasIdePathLists.LoadLibrary(out ASource: TAtlasPathSource): Boolean;
var
  mPlatforms: TArray<string>;
  mValues: TArray<TAtlasPathLevelValue>;
  mIndex: Integer;
begin
  ASource := Default(TAtlasPathSource);
  mPlatforms := TAtlasIdeLibraryPaths.Platforms;
  ASource.Kind := TAtlasPathKind.Libraries;
  SetLength(mValues, Length(mPlatforms));
  for mIndex := 0 to High(mPlatforms) do
  begin
    mValues[mIndex].Platform := mPlatforms[mIndex];
    mValues[mIndex].Value := TAtlasIdeLibraryPaths.Read(mPlatforms[mIndex]);
  end;
  ASource.Levels := FLogic.LibraryLevels(mValues, TAtlasIdeLibraryPaths.ActivePlatform, ASource.Active);
  Result := Length(mPlatforms) > 0;
end;

function TAtlasIdePathLists.Load(AKind: TAtlasPathKind; out ASource: TAtlasPathSource): Boolean;
begin
  FVariables.Clear;
  FContext := Default(TAtlasProjectContext);
  FContext.BdsVersion := TAtlasProjectOptionValues.VersionOfRegistryKey(TAtlasIdeRegistry.BaseKey);
  FFolder := '';
  if AKind = TAtlasPathKind.Search then
  begin
    Result := LoadSearch(ASource);
  end
  else
  begin
    Result := LoadLibrary(ASource);
  end;
end;

function TAtlasIdePathLists.VariableFor(const ALevel: TAtlasPathLevel): TAtlasPathVariable;
var
  mProject, mScope: TAtlasPathMacroScope;
  mContext: TAtlasProjectContext;
  mKey: string;
begin
  mProject.Platform := FContext.Platform;
  mProject.Config := FContext.Configuration;
  mScope := FLogic.MacroScope(ALevel, mProject);
  mContext := FContext;
  mContext.Platform := mScope.Platform;
  mContext.Configuration := mScope.Config;
  mKey := mScope.Platform + '|' + mScope.Config;
  if not FVariables.TryGetValue(mKey, Result) then
  begin
    Result := TAtlasIdeProjectContext.Macros(mContext).Variable();
    FVariables.Add(mKey, Result);
  end;
end;

function TAtlasIdePathLists.Expand(const ALevel: TAtlasPathLevel; const AText: string;
  out AResolved: string): Boolean;
var
  mUnknown: string;
begin
  AResolved := TAtlasPathExpansion.ExpandPath(AText, FFolder, VariableFor(ALevel), mUnknown);
  Result := mUnknown = '';
end;

function TAtlasIdePathLists.WriteLevel(const ASource: TAtlasPathSource; const ALevel: TAtlasPathLevel): Boolean;
var
  mLevel: TAtlasIdePathLevel;
begin
  if ASource.Kind = TAtlasPathKind.Libraries then
  begin
    Result := TAtlasIdeLibraryPaths.Write(ALevel.Platform, TAtlasPathList.Join(ALevel.Entries));
    Exit;
  end;
  mLevel := Default(TAtlasIdePathLevel);
  mLevel.IsBase := ALevel.IsBase;
  mLevel.Config := ALevel.Config;
  mLevel.Platform := ALevel.Platform;
  mLevel.Value := TAtlasPathList.Join(ALevel.Entries);
  Result := TAtlasIdeProjectPaths.Write(ASource.Project, ASource.Option, mLevel);
end;

function TAtlasIdePathLists.Store(const ASource: TAtlasPathSource; const AChanged: TArray<Integer>): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex in AChanged do
  begin
    if not WriteLevel(ASource, ASource.Levels[mIndex]) then
    begin
      Result := False;
    end;
  end;
end;

end.
