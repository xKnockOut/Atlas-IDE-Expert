/// <summary>Pfadlisten der IDE für den Pfad-Editor (#781): Suchpfad je Ebene des Projekts und Bibliothekspfade aus der
/// Registry.</summary>
/// <remarks>
/// Pfadlisten der IDE für den Pfad-Editor (#781) über die Open Tools API und die Registry. Foundation des Plugins:
/// importiert kein Atlas.IDE-Feature. Nur im Hauptthread.
/// - TAtlasIdeProjectPaths: der Suchpfad (DCC_UnitSearchPath) je Ebene des Projekts: Basis, Basis je Plattform, jede
///   Konfiguration und je Konfiguration die Plattformen. Gelesen und geschrieben wird der Wert, den die Ebene selbst
///   trägt (mit dem Verweis $(DCC_UnitSearchPath) auf die Ebene darüber), über TAtlasIdeOptionLevels; das Projekt gilt
///   danach als geändert.
/// - TAtlasIdeLibraryPaths: der Bibliothekspfad je Plattform steht in der Registry der IDE
///   (HKCU\&lt;Basisschlüssel&gt;\
///   Library\&lt;Plattform&gt;\Search Path); IOTAEnvironmentOptions liefert ihn nicht zuverlässig für jede Plattform.
///   Schreiben geht in die Registry; hat die IDE denselben Wert noch im Speicher (Tools › Optionen), setzt Write ihn
///   dort mit, sonst würde die IDE die Änderung beim Beenden überschreiben.</remarks>
unit Atlas.ToolsApi.Files.ProjectPaths;

interface

type
  /// <summary>Eine Ebene der Projektoptionen mit dem Wert, den sie selbst trägt.</summary>
  TAtlasIdePathLevel = record
    IsBase: Boolean;
    Config: string;
    /// <summary>Plattform; '' = die Ebene ohne Plattform.</summary>
    Platform: string;
    /// <summary>Eigener Wert, Einträge mit ";" getrennt.</summary>
    Value: string;
  end;

  TAtlasIdePathLevels = TArray<TAtlasIdePathLevel>;

  TAtlasIdeProjectPaths = class
  public
    /// <summary>Ebenen des Projekts AProjectFile mit dem eigenen Wert der Option AOption; Basis zuerst, dann je
    /// Konfiguration; Ebenen, die es nicht gibt, fehlen. AActive: Stelle der Ebene der aktiven Konfiguration und
    /// Plattform. False ohne Projekt.</summary>
    class function Levels(const AProjectFile, AOption: string; out ALevels: TAtlasIdePathLevels;
      out AActive: Integer): Boolean; static;
    /// <summary>Setzt den eigenen Wert der Option auf der Ebene; False, wenn es sie nicht gibt.</summary>
    class function Write(const AProjectFile, AOption: string; const ALevel: TAtlasIdePathLevel): Boolean; static;
  end;

  TAtlasIdeLibraryPaths = class
  public
    /// <summary>Plattformen, für die die IDE einen Bibliothekspfad kennt (sortiert).</summary>
    class function Platforms: TArray<string>; static;
    /// <summary>Bibliothekspfad der Plattform wie gespeichert; '' ohne.</summary>
    class function Read(const APlatform: string): string; static;
    /// <summary>Schreibt den Bibliothekspfad der Plattform in die Registry (und, wo die IDE denselben Wert hält, in
    /// ihre Optionen); False, wenn die Registry nicht zu öffnen ist.</summary>
    class function Write(const APlatform, AValue: string): Boolean; static;
    /// <summary>Plattform des aktiven Projekts; '' ohne.</summary>
    class function ActivePlatform: string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Variants,
  System.Win.Registry,
  Winapi.Windows,
  PlatformAPI,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Environment.Registry,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.ProjectOptions;

const
  cLibraryKey = '\Library\';
  cSearchPath = 'Search Path';
  cLibraryOption = 'LibraryPath';

/// <summary>Hängt die Ebene an ALevels, wenn es sie gibt.</summary>
procedure AddLevel(var ALevels: TAtlasIdePathLevels; const AProjectFile, AOption: string; AIsBase: Boolean;
  const AConfig, APlatform: string);
var
  mLevel: TAtlasIdePathLevel;
begin
  mLevel := Default(TAtlasIdePathLevel);
  mLevel.IsBase := AIsBase;
  mLevel.Config := AConfig;
  mLevel.Platform := APlatform;
  if TAtlasIdeOptionLevels.OwnValue(AProjectFile, AIsBase, AConfig, APlatform, AOption, mLevel.Value) then
  begin
    ALevels := ALevels + TAtlasIdePathLevels.Create(mLevel);
  end;
end;

/// <summary>Die Ebene mit ihren Plattformen: erst ohne Plattform, dann je Plattform.</summary>
procedure AddLevelWithPlatforms(var ALevels: TAtlasIdePathLevels; const AProjectFile, AOption: string;
  AIsBase: Boolean; const AConfig: string; const APlatforms: TArray<string>);
var
  mPlatform: string;
begin
  AddLevel(ALevels, AProjectFile, AOption, AIsBase, AConfig, '');
  for mPlatform in APlatforms do
  begin
    AddLevel(ALevels, AProjectFile, AOption, AIsBase, AConfig, mPlatform);
  end;
end;

/// <summary>Stelle der Ebene der aktiven Konfiguration und Plattform; ohne Plattformebene die der Konfiguration, sonst
/// 0.</summary>
function ActiveLevel(const ALevels: TAtlasIdePathLevels; const AConfig, APlatform: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(ALevels) do
  begin
    if ALevels[mIndex].IsBase or not SameText(ALevels[mIndex].Config, AConfig) then
    begin
      Continue;
    end;
    if SameText(ALevels[mIndex].Platform, APlatform) then
    begin
      Exit(mIndex);
    end;
    if ALevels[mIndex].Platform = '' then
    begin
      Result := mIndex;
    end;
  end;
end;

{ TAtlasIdeProjectPaths }

class function TAtlasIdeProjectPaths.Levels(const AProjectFile, AOption: string; out ALevels: TAtlasIdePathLevels;
  out AActive: Integer): Boolean;
var
  mProject: IOTAProject;
  mConfigurations: IOTAProjectOptionsConfigurations;
  mPlatformList: IOTAProjectPlatforms;
  mPlatforms: TArray<string>;
  mIndex: Integer;
begin
  ALevels := nil;
  AActive := 0;
  mProject := TAtlasIdeFiles.GroupProject(AProjectFile);
  Result := (mProject <> nil) and Supports(mProject.ProjectOptions, IOTAProjectOptionsConfigurations, mConfigurations);
  if not Result then
  begin
    Exit;
  end;
  // Aktivierte Plattformen des Projekts; ohne die Schnittstelle gibt es nur die Ebenen ohne Plattform.
  mPlatforms := nil;
  if Supports(mProject, IOTAProjectPlatforms, mPlatformList) then
  begin
    mPlatforms := mPlatformList.EnabledPlatforms;
  end;
  AddLevelWithPlatforms(ALevels, AProjectFile, AOption, True, '', mPlatforms);
  for mIndex := 0 to mConfigurations.ConfigurationCount - 1 do
  begin
    AddLevelWithPlatforms(ALevels, AProjectFile, AOption, False, mConfigurations.Configurations[mIndex].Name,
      mPlatforms);
  end;
  AActive := ActiveLevel(ALevels, mProject.CurrentConfiguration, mProject.CurrentPlatform);
end;

class function TAtlasIdeProjectPaths.Write(const AProjectFile, AOption: string; const ALevel: TAtlasIdePathLevel):
  Boolean;
begin
  Result := TAtlasIdeOptionLevels.SetOwnValue(AProjectFile, ALevel.IsBase, ALevel.Config, ALevel.Platform, AOption,
    ALevel.Value);
end;

{ TAtlasIdeLibraryPaths }

/// <summary>Schlüssel der IDE für die Plattform: HKCU-Unterschlüssel Library\ und der Name der Plattform.</summary>
function PlatformKey(const APlatform: string): string;
begin
  Result := TAtlasIdeRegistry.BaseKey + cLibraryKey + APlatform;
end;

class function TAtlasIdeLibraryPaths.Platforms: TArray<string>;
var
  mRegistry: TRegistry;
  mNames: TStringList;
  mName: string;
begin
  Result := nil;
  if TAtlasIdeRegistry.BaseKey = '' then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ);
  mNames := TStringList.Create;
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    if not mRegistry.OpenKeyReadOnly(TAtlasIdeRegistry.BaseKey + cLibraryKey) then
    begin
      Exit;
    end;
    mRegistry.GetKeyNames(mNames);
    mNames.Sort;
    for mName in mNames do
    begin
      if not SameText(mName, 'Unknown') then
      begin
        Result := Result + TArray<string>.Create(mName);
      end;
    end;
  finally
    mNames.Free;
    mRegistry.Free;
  end;
end;

class function TAtlasIdeLibraryPaths.Read(const APlatform: string): string;
var
  mRegistry: TRegistry;
begin
  Result := '';
  if (TAtlasIdeRegistry.BaseKey = '') or (APlatform = '') then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    if mRegistry.OpenKeyReadOnly(PlatformKey(APlatform)) and mRegistry.ValueExists(cSearchPath) then
    begin
      Result := mRegistry.ReadString(cSearchPath);
    end;
  finally
    mRegistry.Free;
  end;
end;

/// <summary>Optionen der IDE; nil ohne.</summary>
function IdeOptions: IOTAEnvironmentOptions;
var
  mServices: IOTAServices;
begin
  Result := nil;
  if Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Result := mServices.GetEnvironmentOptions;
  end;
end;

/// <summary>Hält die IDE in ihren Optionen noch AOld als Bibliothekspfad, setzt sie ANew. Ein anderer Wert gehört
/// einer anderen Plattform: Er bleibt unberührt.</summary>
procedure SyncIdeOptions(const AOld, ANew: string);
var
  mOptions: IOTAEnvironmentOptions;
begin
  try
    mOptions := IdeOptions;
    if (mOptions <> nil) and SameText(VarToStr(mOptions.Values[cLibraryOption]), AOld) then
    begin
      mOptions.Values[cLibraryOption] := ANew;
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Library path: the IDE options were not updated (' + TAtlasGuard.MessageText(E.Message) + ')');
    end;
  end;
end;

class function TAtlasIdeLibraryPaths.Write(const APlatform, AValue: string): Boolean;
var
  mRegistry: TRegistry;
  mOld: string;
begin
  Result := False;
  if (TAtlasIdeRegistry.BaseKey = '') or (APlatform = '') then
  begin
    Exit;
  end;
  mOld := Read(APlatform);
  mRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    if mRegistry.OpenKey(PlatformKey(APlatform), False) then
    begin
      // Die Art des Werts bleibt: Die IDE schreibt je nach Version einen erweiterbaren Text.
      if mRegistry.ValueExists(cSearchPath) and (mRegistry.GetDataType(cSearchPath) = rdExpandString) then
      begin
        mRegistry.WriteExpandString(cSearchPath, AValue);
      end
      else
      begin
        mRegistry.WriteString(cSearchPath, AValue);
      end;
      Result := True;
    end;
  finally
    mRegistry.Free;
  end;
  if Result then
  begin
    SyncIdeOptions(mOld, AValue);
  end;
end;

class function TAtlasIdeLibraryPaths.ActivePlatform: string;
var
  mProject: IOTAProject;
begin
  Result := '';
  mProject := TAtlasIdeFiles.GroupProject(TAtlasIdeFiles.ActiveProjectFile);
  if mProject <> nil then
  begin
    Result := mProject.CurrentPlatform;
  end;
end;

end.
