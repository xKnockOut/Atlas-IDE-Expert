unit Atlas.ToolsApi.Files.ProjectOptions;

// Eigene Werte der Projektoptionen je Ebene über die Open Tools API (#561): Die Ebenen des Projekts sind die
// Basis, die Konfigurationen (Debug, Release …) und je darunter die Plattformen (Win32, Win64). Gelesen und gesetzt
// wird der Wert, den die Ebene selbst trägt, ohne Vererbung; das Projekt gilt danach als geändert (die IDE speichert
// es mit dem Rest). Foundation des Plugins: importiert kein Atlas.IDE-Feature, nur Open Tools API. Nur im
// Hauptthread.

interface

type
  TAtlasIdeOptionLevels = class
  public
    /// <summary>Eigener Wert der Option AOption auf der Ebene (AIsBase: Basis, sonst die Konfiguration AConfig; mit
    /// APlatform die Plattformebene darunter) des Projekts AProjectFile; False, wenn es Projekt, Konfiguration oder
    /// Plattformebene nicht gibt.</summary>
    class function OwnValue(const AProjectFile: string; AIsBase: Boolean; const AConfig, APlatform, AOption: string;
      out AValue: string): Boolean; static;
    /// <summary>Setzt den eigenen Wert der Option auf der Ebene und markiert das Projekt als geändert; False, wenn
    /// es die Ebene nicht gibt.</summary>
    class function SetOwnValue(const AProjectFile: string; AIsBase: Boolean; const AConfig, APlatform, AOption,
      AValue: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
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

{ TAtlasIdeOptionLevels }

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

end.
