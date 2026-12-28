/// <summary>IDE-Dienste der Hilfe bei internen Compilerfehlern: .dcu-Dateien, Löschen, Neubau, Neustart und
/// Fehlerbericht.</summary>
/// <remarks>
/// IDE-Dienste der Hilfe bei internen Compilerfehlern (#566), alles, was nur die IDE und Windows können:
/// - ListDcus: die .dcu-Dateien im Ausgabeordner des Projekts (Projektoption UnitOutputDir mit eingesetzter Plattform
///   und Konfiguration, sonst neben den Quelltexten und im Projektordner, zuletzt Plattform\Konfiguration unter dem
///   Projektordner),
/// - RemoveFile: Löschen einer .dcu-Datei (nie eine andere Datei),
/// - Rebuild: Neubau über die Builds auf Auftrag der Build-Pipeline (Vertrag in Base), bei „sauber“ vorher Bereinigen
///   über den Projektbauer der IDE,
/// - Restart: Ungespeichertes nach Rückfrage speichern, eine Batchdatei starten, die auf das Ende dieses Prozesses
///   wartet und die IDE mit dem Projekt neu startet, und das Hauptfenster schließen (die IDE fragt selbst, wenn noch
///   etwas offen ist; bricht der Benutzer ab, läuft die Batchdatei nach drei Minuten ohne Start aus),
/// - MakeReport: der Ordner für den Fehlerbericht unter %LOCALAPPDATA%\Atlas\reports, im Explorer geöffnet.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.InternalActions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract;

type
  TAtlasBuildShellInternalActions = class
  public
    /// <summary>Die .dcu-Dateien im Ausgabeordner des Projekts AProject (sonst neben den Quelltexten und im
    /// Projektordner).</summary>
    class function ListDcus(const AProject: TAtlasCompileProject; const AUnitFile: string): TArray<string>; static;
    /// <summary>Löscht die Datei AFile, aber nur eine .dcu; False sonst oder bei einem Fehler.</summary>
    class function RemoveFile(const AFile: string): Boolean; static;
    /// <summary>Startet den Neubau von AProject über die Builds auf Auftrag, mit AClean vorher bereinigt; False mit
    /// AReason, wenn das nicht geht.</summary>
    class function Rebuild(const AProject: TAtlasCompileProject; AClean: Boolean; out AReason: string): Boolean; static;
    /// <summary>Speichert nach Rückfrage geänderte Dateien und startet die IDE neu mit der offenen Gruppe, sonst
    /// AProject; False bei Abbruch.</summary>
    class function Restart(const AProject: string): Boolean; static;
    /// <summary>Legt den Fehlerbericht AReport im Ordner AFolderName unter den lokalen Anwendungsdaten an, mit Kopie
    /// der Projektdatei und öffnet ihn im Explorer; Ordner oder ''.</summary>
    class function MakeReport(const AFolderName, AReport, AProjectFile: string): string; static;
    /// <summary>Datei des Gedächtnisses der Schritte: %LOCALAPPDATA%\Atlas\internal-fixes.txt.</summary>
    class function MemoryFile: string; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.ShellAPI,
  System.IOUtils,
  System.Variants,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Build.InternalError,
  Atlas.ToolsApi.Files.Service,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Base.Foundation.BuildPipeline,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Build.InternalErrors.Contract,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

const
  /// <summary>ShellExecute meldet Werte bis 32 als Fehler.</summary>
  cShellExecuteMaxError = 32;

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

function AnyModified(const AServices: IOTAModuleServices): Boolean;
var
  mIndex, mFile: Integer;
  mModule: IOTAModule;
begin
  Result := False;
  for mIndex := 0 to AServices.ModuleCount - 1 do
  begin
    mModule := AServices.Modules[mIndex];
    for mFile := 0 to mModule.ModuleFileCount - 1 do
    begin
      Result := Result or mModule.ModuleFileEditors[mFile].Modified;
    end;
  end;
end;

{ TAtlasBuildShellInternalActions }

class function TAtlasBuildShellInternalActions.ListDcus(const AProject: TAtlasCompileProject;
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

class function TAtlasBuildShellInternalActions.RemoveFile(const AFile: string): Boolean;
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

class function TAtlasBuildShellInternalActions.Rebuild(const AProject: TAtlasCompileProject; AClean: Boolean;
  out AReason: string): Boolean;
var
  mJobs: IAtlasBuildJobs;
  mJob: TAtlasBuildJob;
  mProject: IOTAProject;
begin
  AReason := '';
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBuildJobs, mJobs) then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.TestsNoBuildRunner);
    Result := False;
    Exit;
  end;
  if mJobs.Busy then
  begin
    AReason := TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgBuildBusy);
    Result := False;
    Exit;
  end;
  if AClean then
  begin
    mProject := TAtlasIdeFiles.GroupProject(AProject.FileName);
    if (mProject <> nil) and (mProject.ProjectBuilder <> nil) then
    begin
      mProject.ProjectBuilder.BuildProject(cmOTAClean, True, False);
    end;
  end;
  mJob := Default(TAtlasBuildJob);
  mJob.Project := AProject.FileName;
  mJob.Configuration := AProject.Configuration;
  mJob.Platform := AProject.Platform;
  mJob.Kind := TAtlasBuildJobKind.Make;
  if AClean then
  begin
    mJob.Kind := TAtlasBuildJobKind.Build;
  end;
  // Der Auftraggeber sagt dem Hörer, dass dieser Lauf ein Schritt der Hilfe ist: kein neuer Dialog bei einem Fehler.
  mJob.RequestedBy := cAtlasInternalFixRequestedBy;
  Result := mJobs.Start(mJob, nil, AReason);
end;

class function TAtlasBuildShellInternalActions.Restart(const AProject: string): Boolean;
var
  mModules: IOTAModuleServices;
  mTarget, mScript: string;
begin
  Result := False;
  if (Application = nil) or (Application.MainForm = nil) or
    not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  if AnyModified(mModules) then
  begin
    if not TAtlasDialog.Confirmed(nil, TAtlasInternalStrings.Text(TAtlasInternalTextId.AskSave)) then
    begin
      Exit;
    end;
    mModules.SaveAll;
  end;
  // Die Gruppe, wenn eine offen ist, sonst das Projekt.
  mTarget := TAtlasIdeFiles.GroupFile;
  if mTarget = '' then
  begin
    mTarget := AProject;
  end;
  mScript := TPath.Combine(TPath.GetTempPath, 'atlas-ide-restart-' + IntToStr(GetCurrentProcessId) + '.cmd');
  try
    // UTF-8 ohne BOM: Die Batchdatei stellt die Codepage selbst um.
    TFile.WriteAllBytes(mScript, TEncoding.UTF8.GetBytes(
      TAtlasInternalErrors.RestartScript(GetCurrentProcessId, ParamStr(0), mTarget)));
    if NativeInt(ShellExecute(0, 'open', PChar(mScript), nil, nil, SW_HIDE)) <= cShellExecuteMaxError then
    begin
      Exit;
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Build, E);
      Exit;
    end;
  end;
  PostMessage(Application.MainForm.Handle, WM_CLOSE, 0, 0);
  Result := True;
end;

class function TAtlasBuildShellInternalActions.MakeReport(const AFolderName, AReport,
  AProjectFile: string): string;
var
  mFolder: string;
begin
  Result := '';
  try
    mFolder := TPath.Combine(TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'reports'),
      AFolderName);
    TDirectory.CreateDirectory(mFolder);
    TFile.WriteAllText(TPath.Combine(mFolder, 'report.txt'), AReport, TEncoding.UTF8);
    // Die Projektoptionen (die .dproj) gehören dazu, der Quelltext nicht.
    if (AProjectFile <> '') and TFile.Exists(AProjectFile) then
    begin
      TFile.Copy(AProjectFile, TPath.Combine(mFolder, ExtractFileName(AProjectFile)), True);
    end;
    ShellExecute(0, 'open', 'explorer.exe', PChar('"' + mFolder + '"'), nil, SW_SHOWNORMAL);
    Result := mFolder;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

class function TAtlasBuildShellInternalActions.MemoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'internal-fixes.txt');
end;

end.
