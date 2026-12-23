/// <summary>Eingabe des Diagnosepakets aus dem Stand dieser IDE-Sitzung: Versionen, Protokolle,
/// Einstellungen.</summary>
/// <remarks>
/// Eingabe des Diagnosepakets (#766) aus dem Stand dieser IDE-Sitzung: Versionen von Atlas, IDE und Windows,
/// Protokoll des Plugins, Stabilitätsbuch (#4016), Diagnoselogs des Servers, Einstellungen und die letzten
/// Diagnosedaten. Der Dialog „Problem melden“ (Willkommensseite) und der Knopf „Auswerten“ im Fenster
/// „Atlas-Diagnose“ (#3636) bauen daraus dieselben Dateien, daher steht die Sammlung hier und nicht in einem der
/// beiden.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.PackageInput;

interface

uses
  Atlas.Plugin.Diagnostics.Package;

type
  TAtlasIdePackageInput = class
  public
    /// <summary>Alles für das Diagnosepaket außer den gewählten Teilen.</summary>
    class function Current: TAtlasPackageInput; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.IOUtils,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Updates.Check,
  Atlas.Plugin.Settings.Choices,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Export,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Plugin.Diagnostics.ModuleLoadReport,
  Atlas.Text.Stability.Book,
  Atlas.IDE.Base.Platform.Diagnostics.BugReport,
  Atlas.IDE.Base.Platform.Diagnostics.GuiHandles;

const
  cLogFileName = 'atlas.log';

{ TAtlasIdePackageInput }

class function TAtlasIdePackageInput.Current: TAtlasPackageInput;
begin
  Result := Default(TAtlasPackageInput);
  Result.AtlasVersion := TAtlasPluginVersion.cVersion;
  Result.IdeVersion := TAtlasSettingChoices.DelphiCaption(TAtlasUpdates.IdeVersion);
  Result.WindowsVersion := TOSVersion.ToString;
  {$IFDEF WIN64}
  Result.Platform := 'Win64';
  {$ELSE}
  Result.Platform := 'Win32';
  {$ENDIF}
  Result.PluginLog := TPath.Combine(TAtlasRotatingLog.DefaultFolder, cLogFileName);
  Result.ServerLogs := TAtlasDiagnosticExport.Files(TAtlasDiagnosticExport.DefaultFolder,
    TAtlasDiagnosticExport.cDefaultDays, Now);
  Result.SettingsJson := TAtlasIdeBugReport.SettingsJson;
  Result.LastDataFile := TAtlasDiagnosticExport.LastDataFile;
  if TAtlasModuleTime.Enabled then
  begin
    Result.MainThreadJson := TAtlasModuleLoadReport.Json(TAtlasModuleTime.Snapshot);
  end;
  Result.Roots := TAtlasIdeBugReport.ProjectRoots;
  Result.Identity := TAtlasIdeBugReport.Identity;
  Result.PluginLogNames := TAtlasSettings.Current.LogNames;
  Result.StabilityLog := TStabilityBook.DefaultFile;
  Result.Memory := TAtlasIdeGuiHandles.Measure.LogText;
  Result.Created := Now;
  Result.CreatedUtc := TTimeZone.Local.ToUniversalTime(Result.Created);
end;

end.
