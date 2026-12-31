/// <summary>.dcu-Dateien eines Projekts in der IDE: Auflisten im Ausgabeordner und Löschen.</summary>
/// <remarks>
/// Dienste für alle Features, die mit den .dcu-Dateien des Projekts arbeiten (interne Compilerfehler #566, sauberer
/// Neubau #569, Kosten einer Änderung #2636):
/// - ListDcus: die .dcu-Dateien im Ausgabeordner des Projekts (Projektoption UnitOutputDir mit eingesetzter Plattform
///   und Konfiguration, sonst neben den Quelltexten und im Projektordner, zuletzt Plattform\Konfiguration unter dem
///   Projektordner),
/// - RemoveFile: Löschen einer .dcu-Datei (nie eine andere Datei).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.DcuFiles;

interface

uses
  Atlas.Plugin.Build.Contract;

type
  TAtlasBuildShellDcuFiles = class
  public
    /// <summary>Die .dcu-Dateien im Ausgabeordner des Projekts AProject (sonst neben den Quelltexten und im
    /// Projektordner).</summary>
    class function ListDcus(const AProject: TAtlasCompileProject; const AUnitFile: string): TArray<string>; static;
    /// <summary>Löscht die Datei AFile, aber nur eine .dcu; False sonst oder bei einem Fehler.</summary>
    class function RemoveFile(const AFile: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Variants,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Build.InternalError,
  Atlas.ToolsApi.Files.Service,
  Atlas.Text.PathKeys;

/// <summary>Hängt die .dcu-Dateien von AFolder an AFiles an; ein Ordner, der schon in AFolders steht, zählt nicht
/// noch einmal.</summary>
procedure AddDcus(const AFolder: string; var AFolders, AFiles: TArray<string>);
var
  mKnown: string;
begin
  if AFolder = '' then
  begin
    Exit;
  end;
  for mKnown in AFolders do
  begin
    if TPathKeys.Same(mKnown, AFolder) then
    begin
      Exit;
    end;
  end;
  AFolders := AFolders + [AFolder];
  try
    if TDirectory.Exists(AFolder) then
    begin
      AFiles := AFiles + TDirectory.GetFiles(AFolder, '*.dcu');
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

{ TAtlasBuildShellDcuFiles }

class function TAtlasBuildShellDcuFiles.ListDcus(const AProject: TAtlasCompileProject;
  const AUnitFile: string): TArray<string>;
var
  mProject: IOTAProject;
  mValue, mConfig, mPlatform, mDir: string;
  mFolders: TArray<string>;
begin
  Result := nil;
  mFolders := nil;
  mConfig := AProject.Configuration;
  mPlatform := AProject.Platform;
  mValue := '';
  mDir := ExtractFilePath(AProject.FileName);
  mProject := TAtlasIdeFiles.GroupProject(AProject.FileName);
  if mProject <> nil then
  begin
    if mConfig = '' then
    begin
      mConfig := mProject.CurrentConfiguration;
    end;
    if mPlatform = '' then
    begin
      mPlatform := mProject.CurrentPlatform;
    end;
    if mProject.ProjectOptions <> nil then
    begin
      mValue := VarToStr(mProject.ProjectOptions.Values['UnitOutputDir']);
    end;
  end;
  AddDcus(TAtlasInternalErrors.DcuFolder(mValue, mDir, mPlatform, mConfig), mFolders, Result);
  if Result = nil then
  begin
    // Ohne Ausgabeordner schreibt der Compiler neben die Quelltexte, in den Ordner des Projekts oder in den Ordner der
    // Vorlage von Delphi (Plattform\Konfiguration).
    AddDcus(ExtractFileDir(AUnitFile), mFolders, Result);
    AddDcus(ExcludeTrailingPathDelimiter(mDir), mFolders, Result);
    AddDcus(TAtlasInternalErrors.DcuFolder('.\$(Platform)\$(Config)', mDir, mPlatform, mConfig), mFolders, Result);
  end;
end;

class function TAtlasBuildShellDcuFiles.RemoveFile(const AFile: string): Boolean;
begin
  Result := False;
  // Nur .dcu-Dateien: Was immer die Liste enthält, dieser Dienst löscht nichts anderes.
  if not SameText(ExtractFileExt(AFile), '.dcu') then
  begin
    Exit;
  end;
  try
    Result := System.SysUtils.DeleteFile(AFile);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

end.
