/// <summary>Liest und setzt die eigenen Werte der Projektoptionen je Ebene (Basis, Konfiguration, Plattform) ohne
/// Vererbung (#561).</summary>
/// <remarks>
/// Eigene Werte der Projektoptionen je Ebene über die Open Tools API (#561): Die Ebenen des Projekts sind die
/// Basis, die Konfigurationen (Debug, Release …) und je darunter die Plattformen (Win32, Win64). Gelesen und gesetzt
/// wird der Wert, den die Ebene selbst trägt, ohne Vererbung; das Projekt gilt danach als geändert (die IDE speichert
/// es mit dem Rest). Foundation des Plugins: importiert kein Atlas.IDE-Feature, nur Open Tools API. Nur im
/// Hauptthread.</remarks>
unit Atlas.ToolsApi.Files.ProjectOptions;

interface

type
  /// <summary>Eine Ebene der Projektoptionen: die Basis oder eine Konfiguration, jeweils mit oder ohne die
  /// Plattformebene darunter (Platform leer = die Ebene selbst).</summary>
  TAtlasIdeOptionSite = record
    IsBase: Boolean;
    Config: string;
    Platform: string;
  end;

  TAtlasIdeOptionLevels = class
  public
    /// <summary>Alle Ebenen des Projekts AProjectFile: die Basis und die Basis je aktivierter Plattform, je
    /// Konfiguration sie selbst und je aktivierter Plattform darunter; nur Ebenen, die es gibt. Leer ohne Projekt.
    /// </summary>
    class function Sites(const AProjectFile: string): TArray<TAtlasIdeOptionSite>; static;
    /// <summary>Eigener Wert der Option AOption auf der Ebene (AIsBase: Basis, sonst die Konfiguration AConfig; mit
    /// APlatform die Plattformebene darunter) des Projekts AProjectFile; False, wenn es Projekt, Konfiguration oder
    /// Plattformebene nicht gibt.</summary>
    class function OwnValue(const AProjectFile: string; AIsBase: Boolean; const AConfig, APlatform, AOption: string;
      out AValue: string): Boolean; static;
    /// <summary>Setzt den eigenen Wert der Option auf der Ebene und markiert das Projekt als geändert; False, wenn
    /// es die Ebene nicht gibt.</summary>
    class function SetOwnValue(const AProjectFile: string; AIsBase: Boolean; const AConfig, APlatform, AOption,
      AValue: string): Boolean; static;
    /// <summary>Entfernt den eigenen Wert der Option von der Ebene (sie erbt wieder) und markiert das Projekt als
    /// geändert; False, wenn es die Ebene nicht gibt.</summary>
    class function RemoveOwnValue(const AProjectFile: string; AIsBase: Boolean; const AConfig, APlatform,
      AOption: string): Boolean; static;
    /// <summary>Gibt es die Ebene im Projekt AProjectFile (#3875)?</summary>
    class function HasLevel(const AProjectFile: string; AIsBase: Boolean; const AConfig, APlatform: string): Boolean;
      static;
    /// <summary>Ist die Option auf der Ebene selbst gesetzt, auch auf '' (#3875)? GetValue(…, False) unterscheidet
    /// einen leeren eigenen Wert nicht von „nicht gesetzt“, darum über PropertyExists. False ohne Ebene.</summary>
    class function OwnValueSet(const AProjectFile: string; AIsBase: Boolean; const AConfig, APlatform,
      AOption: string; out AValue: string): Boolean; static;
    /// <summary>Wirksamer Wert mit Vererbung (#3875), Reihenfolge Plattform › Konfiguration › Basis-Plattform ›
    /// Basis: True, sobald die Option auf der Ebene oder einer Elternebene gesetzt ist, auch auf ''; False
    /// (AValue '') ohne Ebene oder wenn sie nirgends in der Kette gesetzt ist.
    /// </summary>
    class function EffectiveValue(const AProjectFile: string; AIsBase: Boolean; const AConfig, APlatform,
      AOption: string; out AValue: string): Boolean; static;
    /// <summary>Speichert das Projekt über die Open Tools API (#3875); False ohne Projekt oder bei Fehlschlag.
    /// </summary>
    class function SaveProject(const AProjectFile: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  PlatformAPI,
  Atlas.ToolsApi.Files.Service;

/// <summary>Ebene der Projektoptionen; nil, wenn es Projekt, Konfiguration oder Plattformebene nicht gibt.</summary>
function LevelOf(const AProject: IOTAProject; AIsBase: Boolean; const AConfig, APlatform: string):
  IOTABuildConfiguration;
var
  mConfigurations: IOTAProjectOptionsConfigurations;
  mIndex: Integer;
begin
  Result := nil;
  if (AProject = nil) or not Supports(AProject.ProjectOptions, IOTAProjectOptionsConfigurations, mConfigurations) then
  begin
    Exit;
  end;
  if AIsBase then
  begin
    Result := mConfigurations.BaseConfiguration;
  end
  else
  begin
    for mIndex := 0 to mConfigurations.ConfigurationCount - 1 do
    begin
      if SameText(mConfigurations.Configurations[mIndex].Name, AConfig) then
      begin
        Result := mConfigurations.Configurations[mIndex];
        Break;
      end;
    end;
  end;
  if (Result <> nil) and (APlatform <> '') then
  begin
    Result := Result.PlatformConfiguration[APlatform];
  end;
end;

/// <summary>Hängt eine Ebene an die Liste.</summary>
procedure AddSite(var ASites: TArray<TAtlasIdeOptionSite>; AIsBase: Boolean; const AConfig, APlatform: string);
var
  mSite: TAtlasIdeOptionSite;
begin
  mSite.IsBase := AIsBase;
  mSite.Config := AConfig;
  mSite.Platform := APlatform;
  ASites := ASites + [mSite];
end;

{ TAtlasIdeOptionLevels }

class function TAtlasIdeOptionLevels.Sites(const AProjectFile: string): TArray<TAtlasIdeOptionSite>;
var
  mProject: IOTAProject;
  mConfigurations: IOTAProjectOptionsConfigurations;
  mServices: IOTAProjectPlatforms;
  mPlatforms: TArray<string>;
  mPlatform, mConfig: string;
  mIndex: Integer;
begin
  Result := nil;
  mProject := TAtlasIdeFiles.GroupProject(AProjectFile);
  if (mProject = nil) or not Supports(mProject.ProjectOptions, IOTAProjectOptionsConfigurations, mConfigurations) then
  begin
    Exit;
  end;
  mPlatforms := nil;
  if Supports(mProject, IOTAProjectPlatforms, mServices) then
  begin
    mPlatforms := mServices.EnabledPlatforms;
  end;
  AddSite(Result, True, '', '');
  for mPlatform in mPlatforms do
  begin
    if LevelOf(mProject, True, '', mPlatform) <> nil then
    begin
      AddSite(Result, True, '', mPlatform);
    end;
  end;
  for mIndex := 0 to mConfigurations.ConfigurationCount - 1 do
  begin
    mConfig := mConfigurations.Configurations[mIndex].Name;
    AddSite(Result, False, mConfig, '');
    for mPlatform in mPlatforms do
    begin
      if LevelOf(mProject, False, mConfig, mPlatform) <> nil then
      begin
        AddSite(Result, False, mConfig, mPlatform);
      end;
    end;
  end;
end;

class function TAtlasIdeOptionLevels.OwnValue(const AProjectFile: string; AIsBase: Boolean;
  const AConfig, APlatform, AOption: string; out AValue: string): Boolean;
var
  mLevel: IOTABuildConfiguration;
begin
  AValue := '';
  mLevel := LevelOf(TAtlasIdeFiles.GroupProject(AProjectFile), AIsBase, AConfig, APlatform);
  Result := mLevel <> nil;
  if Result then
  begin
    AValue := mLevel.GetValue(AOption, False);
  end;
end;

class function TAtlasIdeOptionLevels.SetOwnValue(const AProjectFile: string; AIsBase: Boolean;
  const AConfig, APlatform, AOption, AValue: string): Boolean;
var
  mProject: IOTAProject;
  mLevel: IOTABuildConfiguration;
begin
  mProject := TAtlasIdeFiles.GroupProject(AProjectFile);
  mLevel := LevelOf(mProject, AIsBase, AConfig, APlatform);
  Result := mLevel <> nil;
  if Result then
  begin
    mLevel.SetValue(AOption, AValue);
    mProject.MarkModified;
  end;
end;

class function TAtlasIdeOptionLevels.RemoveOwnValue(const AProjectFile: string; AIsBase: Boolean; const AConfig,
  APlatform, AOption: string): Boolean;
var
  mProject: IOTAProject;
  mLevel: IOTABuildConfiguration;
begin
  mProject := TAtlasIdeFiles.GroupProject(AProjectFile);
  mLevel := LevelOf(mProject, AIsBase, AConfig, APlatform);
  Result := mLevel <> nil;
  if Result then
  begin
    // Remove nimmt die Option aus der Ebene (die Projektdatei trägt sie danach nicht mehr); SetValue('') ließe einen
    // leeren Eintrag stehen, der das Geerbte überdeckt.
    mLevel.Remove(AOption);
    mProject.MarkModified;
  end;
end;

class function TAtlasIdeOptionLevels.HasLevel(const AProjectFile: string; AIsBase: Boolean; const AConfig,
  APlatform: string): Boolean;
begin
  Result := LevelOf(TAtlasIdeFiles.GroupProject(AProjectFile), AIsBase, AConfig, APlatform) <> nil;
end;

class function TAtlasIdeOptionLevels.OwnValueSet(const AProjectFile: string; AIsBase: Boolean; const AConfig,
  APlatform, AOption: string; out AValue: string): Boolean;
var
  mLevel: IOTABuildConfiguration;
begin
  AValue := '';
  mLevel := LevelOf(TAtlasIdeFiles.GroupProject(AProjectFile), AIsBase, AConfig, APlatform);
  Result := (mLevel <> nil) and mLevel.PropertyExists(AOption);
  if Result then
  begin
    AValue := mLevel.GetValue(AOption, False);
  end;
end;

/// <summary>Hängt eine Ebene an. Über SetLength statt Result + [..]: das Verketten von Interface-Arrays steht im
/// Verdacht, den Win64-Compiler abstürzen zu lassen (F2084).</summary>
procedure AppendLevel(var ALevels: TArray<IOTABuildConfiguration>; const ALevel: IOTABuildConfiguration);
begin
  SetLength(ALevels, Length(ALevels) + 1);
  ALevels[High(ALevels)] := ALevel;
end;

/// <summary>Ebenen in der Reihenfolge, in der MSBuild sie für die Ebene auswertet, die spezifischste zuerst:
/// Konfiguration mit Plattform, die Konfigurationskette über Parent bis vor die Basis, die Basis mit Plattform, die
/// Basis. Leer ohne Ebene.</summary>
function EvaluationChain(const AProject: IOTAProject; AIsBase: Boolean; const AConfig, APlatform: string):
  TArray<IOTABuildConfiguration>;
var
  mLevel, mBase: IOTABuildConfiguration;
begin
  Result := nil;
  if LevelOf(AProject, AIsBase, AConfig, APlatform) = nil then
  begin
    Exit;
  end;
  mBase := LevelOf(AProject, True, '', '');
  if not AIsBase then
  begin
    if APlatform <> '' then
    begin
      AppendLevel(Result, LevelOf(AProject, False, AConfig, APlatform));
    end;
    mLevel := LevelOf(AProject, False, AConfig, '');
    while (mLevel <> nil) and (mLevel.Parent <> nil) do
    begin
      AppendLevel(Result, mLevel);
      mLevel := mLevel.Parent;
    end;
  end;
  if APlatform <> '' then
  begin
    mLevel := LevelOf(AProject, True, '', APlatform);
    if mLevel <> nil then
    begin
      AppendLevel(Result, mLevel);
    end;
  end;
  if mBase <> nil then
  begin
    AppendLevel(Result, mBase);
  end;
end;

class function TAtlasIdeOptionLevels.EffectiveValue(const AProjectFile: string; AIsBase: Boolean; const AConfig,
  APlatform, AOption: string; out AValue: string): Boolean;
var
  mLevel: IOTABuildConfiguration;
begin
  AValue := '';
  Result := False;
  // GetValue(…, True) folgt nur Parent (Debug_Win32 › Debug › Base) und lässt Base_Win32 aus; darum die Kette wie
  // MSBuild selbst. Die erste Ebene, die die Option trägt (auch leer), liefert ihren eigenen Wert. Bei
  // zusammengeführten Listen ($(DCC_UnitSearchPath)) ist das der eigene Rohwert dieser Ebene.
  for mLevel in EvaluationChain(TAtlasIdeFiles.GroupProject(AProjectFile), AIsBase, AConfig, APlatform) do
  begin
    if mLevel.PropertyExists(AOption) then
    begin
      AValue := mLevel.GetValue(AOption, False);
      Exit(True);
    end;
  end;
end;

class function TAtlasIdeOptionLevels.SaveProject(const AProjectFile: string): Boolean;
var
  mProject: IOTAProject;
begin
  mProject := TAtlasIdeFiles.GroupProject(AProjectFile);
  Result := (mProject <> nil) and mProject.Save(False, True);
end;

end.
