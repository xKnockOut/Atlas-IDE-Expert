/// <summary>Include-Datei mit dem Quelltextstand im Modul Build-Pipeline: setzt den Teilnehmer an den
/// Compile-Ereignissen zusammen.</summary>
/// <remarks>
/// Include-Datei mit dem Quelltextstand (#2628, #532) des Moduls Build-Pipeline: setzt den Teilnehmer an den
/// Compile-Ereignissen aus den Adaptern (Atlas.IDE.BuildPipeline.Pipeline.Adapters.SourceInfo) und der Platte
/// (….Pipeline.Providers.SourceInfoDisk) zusammen und reicht hinein, was nur Base kennt: Einstellungen und die
/// zwischengespeicherte Projekt-Zusammenfassung mit Branch, Commit bzw. Revision und Änderungsstand (nie eine Abfrage
/// der Versionsverwaltung im Hauptthread). Dazu der Befehl „BuildInfo.inc anlegen“. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.SourceInfo;

interface

uses
  Atlas.Plugin.Build.Events;

type
  TAtlasPipelineSourceInfo = class
  public
    /// <summary>Teilnehmer bei AEvents anmelden.</summary>
    class procedure Start(AEvents: TAtlasCompileEvents); static;
    /// <summary>Teilnehmer abmelden (AEvents nil = Base hat die Ereignisse schon abgebaut).</summary>
    class procedure Stop(AEvents: TAtlasCompileEvents); static;
    /// <summary>Befehl „BuildInfo.inc anlegen“: Datei für das aktive Projekt sofort schreiben und zeigen, wie man
    /// sie einbindet.</summary>
    class procedure CreateNow; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Layers,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Projects.Summary,
  Atlas.Plugin.Build.SourceInfoProject,
  Atlas.IDE.Base.Core.Projects.Summaries,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.ToolsApi.Projects.StartOptions,
  Atlas.ToolsApi.Projects.Context,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfo,
  Atlas.IDE.BuildPipeline.Pipeline.Adapters.SourceInfo,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfoDisk,
  Atlas.IDE.BuildPipeline.Shell.GateLevel,
  Atlas.IDE.BuildPipeline.Shell.Settings,
  Atlas.IDE.BuildPipeline.Shell.Texts;

const
  cDateFormat = 'yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"';

var
  /// <summary>Teilnehmer an den Compile-Ereignissen; beim Stoppen abgemeldet.</summary>
  GParticipant: TAtlasCompileParticipant;

/// <summary>Angaben aus der atlas.json neben dem Projekt; nichts ohne Datei oder bei nicht lesbarer Datei.
/// </summary>
function ProjectOverride(const AProjectFile: string): TAtlasSourceInfoProject;
var
  mName: string;
  mHasBom: Boolean;
begin
  Result := Default(TAtlasSourceInfoProject);
  if AProjectFile = '' then
  begin
    Exit;
  end;
  mName := TPath.Combine(ExtractFileDir(TAtlasIdeProjectSummaries.ProjectFileOf(AProjectFile)),
    TAtlasSettingsFiles.cProjectName);
  try
    Result := TAtlasSourceInfoProjects.FromProjectFile(TAtlasTextFile.LoadIfExists(mName, mHasBom));
  except
    // Nicht lesbar: es gelten die persönlichen Einstellungen.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Build, E);
  end;
end;

/// <summary>Persönliche Einstellungen, vom Projekt (atlas.json, build.sourceInfo) überdeckt, soweit es sie
/// setzt.</summary>
function Settings(const AProjectFile: string): TAtlasSourceInfoSettings;
var
  mPipeline: TAtlasPipelineShellValues;
  mSettings: TAtlasPluginSettings;
  mProject: TAtlasSourceInfoProject;
begin
  mSettings := TAtlasSettings.Current;
  mPipeline := TAtlasPipelineShellSettings.From(mSettings);
  Result := Default(TAtlasSourceInfoSettings);
  Result.Enabled := mSettings.BuildSourceInfo;
  Result.FileName := mSettings.BuildSourceInfoFile;
  Result.VersionKey := mPipeline.BuildSourceInfoVersionKey;
  Result.Increment := mPipeline.BuildSourceInfoIncrement;
  mProject := ProjectOverride(AProjectFile);
  mProject.ApplyEnabled(Result.Enabled);
  mProject.ApplyFile(Result.FileName);
  mProject.ApplyVersionKey(Result.VersionKey);
  mProject.ApplyIncrement(Result.Increment);
end;

/// <summary>Stand für AProject aus der Zusammenfassung; ohne Versionsverwaltung bleiben Commit und Branch leer.
/// </summary>
function ValuesOf(const AProject: TAtlasCompileProject; out AValues: TAtlasSourceInfoValues): Boolean;
var
  mVcs: TAtlasProjectVcs;
begin
  AValues := Default(TAtlasSourceInfoValues);
  AValues.Date := FormatDateTime(cDateFormat, TTimeZone.Local.ToUniversalTime(Now), TFormatSettings.Invariant);
  AValues.Configuration := AProject.Configuration;
  AValues.Platform := AProject.Platform;
  mVcs := TAtlasPipelineGateLevel.Vcs(AProject.FileName);
  if mVcs.InWorkingCopy then
  begin
    AValues.Vcs := mVcs.Kind;
    AValues.Commit := mVcs.Revision;
    AValues.Branch := mVcs.Branch;
    AValues.Dirty := mVcs.Changed > 0;
  end;
  Result := True;
end;

/// <summary>Option AName von AProject in der aktiven Konfiguration; '' ohne.</summary>
function ReadOption(const AProject, AName: string): string;
begin
  Result := TAtlasIdeProjectContext.ConfigurationValue(TAtlasIdeStartOptions.FindProject(AProject), '', '', AName);
end;

/// <summary>Option AName von AProject in der aktiven Konfiguration setzen (IOTABuildConfiguration.SetValue; nicht an
/// der IDE geprüft, Handtest). Setzt AValue einen Wert, den die Konfiguration nur erbt, steht er danach in der
/// Konfiguration selbst.</summary>
procedure WriteOption(const AProject, AName, AValue: string);
var
  mBuild: IOTABuildConfiguration;
begin
  mBuild := TAtlasIdeProjectContext.BuildConfiguration(TAtlasIdeStartOptions.FindProject(AProject), '');
  if mBuild <> nil then
  begin
    mBuild.SetValue(AName, AValue);
  end;
end;

/// <summary>Platte (Provider) und Projektoptionen (diese Unit) für den Teilnehmer.</summary>
function Io: TAtlasSourceInfoIo;
var
  mDisk: IAtlasSourceInfoDisk;
begin
  mDisk := TAtlasSourceInfoDisk.Create;
  Result := Default(TAtlasSourceInfoIo);
  Result.ReadFile :=
    function(const AFileName: string): string
    begin
      Result := mDisk.ReadFile(AFileName);
    end;
  Result.WriteFile :=
    procedure(const AFileName, AText: string)
    begin
      mDisk.WriteFile(AFileName, AText);
    end;
  Result.ReadOption := ReadOption;
  Result.WriteOption := WriteOption;
end;

function SettingsFunc: TAtlasSourceInfoSettingsFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject): TAtlasSourceInfoSettings
    begin
      Result := Settings(AProject.FileName);
    end;
end;

function ValuesFunc: TAtlasSourceInfoValuesFunc;
begin
  Result :=
    function(const AProject: TAtlasCompileProject; out AValues: TAtlasSourceInfoValues): Boolean
    begin
      Result := ValuesOf(AProject, AValues);
    end;
end;

{ TAtlasPipelineSourceInfo }

class procedure TAtlasPipelineSourceInfo.Start(AEvents: TAtlasCompileEvents);
begin
  GParticipant := TAtlasSourceInfoParticipant.Create(SettingsFunc(), ValuesFunc(), Io);
  AEvents.Add(GParticipant);
end;

class procedure TAtlasPipelineSourceInfo.Stop(AEvents: TAtlasCompileEvents);
begin
  if AEvents <> nil then
  begin
    // Remove gibt den Teilnehmer frei.
    AEvents.Remove(GParticipant);
  end;
  GParticipant := nil;
end;

class procedure TAtlasPipelineSourceInfo.CreateNow;
var
  mProject: IOTAProject;
  mCompile: TAtlasCompileProject;
  mValues: TAtlasSourceInfoValues;
  mFileName: string;
  mFile: IAtlasSourceInfoFile;
  mDisk: IAtlasSourceInfoDisk;
begin
  mProject := GetActiveProject;
  if mProject = nil then
  begin
    TAtlasIdeMessages.Add(TAtlasBuildPipelineShellTexts.Text(TAtlasBuildPipelineShellTextId.SourceInfoNoProject));
    Exit;
  end;
  mCompile := Default(TAtlasCompileProject);
  mCompile.FileName := mProject.FileName;
  mCompile.Configuration := mProject.CurrentConfiguration;
  mCompile.Platform := mProject.CurrentPlatform;
  ValuesOf(mCompile, mValues);
  mFile := TAtlasSourceInfoFile.Create;
  mDisk := TAtlasSourceInfoDisk.Create;
  mFileName := mFile.FileNameFor(mProject.FileName, Settings(mProject.FileName).FileName);
  try
    mDisk.WriteFile(mFileName, mFile.Text(mValues));
    TAtlasIdeMessages.Add(TAtlasBuildPipelineShellTexts.Fmt(TAtlasBuildPipelineShellTextId.SourceInfoCreated,
      [mFileName, ExtractFileName(mFileName)]));
  except
    on E: Exception do
    begin
      TAtlasIdeMessages.Add(TAtlasBuildPipelineShellTexts.Fmt(TAtlasBuildPipelineShellTextId.SourceInfoFailed,
        [E.Message]));
    end;
  end;
  TAtlasIdeMessages.Show;
end;

end.
