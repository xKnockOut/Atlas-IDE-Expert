/// <summary>Abgesicherter Start nach einem Absturz (#722) und die Sprache der IDE (#446).</summary>
/// <remarks>
/// Abgesicherter Start nach einem Absturz (#722) mit Stufe und Startmarke, Startanteile bis zur freien
/// Nachrichtenschleife und die Sprache der IDE (#446).</remarks>
unit Atlas.IDE.Base.Shell.Composition.Startup;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Diagnostics.StartTimes,
  Atlas.IDE.Base.Core.Diagnostics.SafeMode;

/// <summary>Hinweis des abgesicherten Starts; nil vor StartSafeMode.</summary>
function SafeMode: TAtlasIdeSafeMode;
/// <summary>Stufe des abgesicherten Starts (#722); ohne Sicherung normal.</summary>
function Level: TAtlasSafeLevel;
/// <summary>Hinweis des abgesicherten Starts (#722) samt Statuszeile; die Stufe bestimmt RegisterFeatures.</summary>
procedure StartSafeMode;
/// <summary>Sauberes Ende: Startmarke löschen, Absturzzähler zurück (#722).</summary>
procedure StopSafeMode;
/// <summary>Startanteile von Atlas bis zur freien Nachrichtenschleife; nil davor und danach.</summary>
function StartTimes: TAtlasStartTimes;
/// <summary>Startanteile ab dem Laden zählen; Zeitpunkt des Ladens merken.</summary>
procedure StartStartTimes;
/// <summary>Zeile im Meldungsfenster bei einem langsamen Start mit den langsamsten Anteilen; nur mit StartTimes.
/// </summary>
procedure ReportSlowStart(ALoadMs: Int64; ALimit: Integer);
/// <summary>Startanteile freigeben (TAtlasActivity und Feature-Tabelle zählen dann schon nicht mehr mit).</summary>
procedure FreeStartTimes;
/// <summary>Ladezeit der Packages (#516) auswerten, wenn die Nachrichtenschleife frei ist (ALoadMs nach dem Laden).
/// </summary>
procedure FinishPackageLoads(ALoadMs: Int64);
/// <summary>Zeitpunkt des Ladens (TAtlasWatchdog.Timestamp) für Ladezeit und Startanteile.</summary>
function LoadedAt: Int64;
/// <summary>Sprache der Oberfläche nach der IDE (#446); sie geht auch als locale an den Server (#1458). Die Zeile
/// in atlas.log nennt Quelle und Wert, damit eine falsch erkannte Sprache nachvollziehbar ist.</summary>
procedure InstallLanguage;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Diagnostics.Watchdog,
  Atlas.Vcl.Diagnostics.PackageLoadService,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Language,
  Atlas.IDE.Base.Core.Session.Strings,
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.ToolsApi.Diagnostics.Export,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Stability,
  Atlas.IDE.Base.Shell.Composition.DiagnosticsAccess;

var
  // Abgesicherter Start nach einem Absturz (#722).
  SafeModeInstance: TAtlasIdeSafeMode;
  LoadedAtStamp: Int64;
  // Startanteile von Atlas bis zur freien Nachrichtenschleife; danach nil.
  StartTimesInstance: TAtlasStartTimes;

function SafeMode: TAtlasIdeSafeMode;
begin
  Result := SafeModeInstance;
end;

function Level: TAtlasSafeLevel;
begin
  Result := TAtlasSafeLevel.Normal;
  if SafeModeInstance <> nil then
  begin
    Result := SafeModeInstance.Level;
  end;
end;

/// <summary>Fehler je Feature (#493) in die Startmarke.</summary>
procedure RecordFailure(AFeature: TAtlasFeature);
begin
  if SafeModeInstance <> nil then
  begin
    SafeModeInstance.RecordFailure(AFeature);
  end;
end;

procedure ShowToggles;
begin
  if QuickToggles <> nil then
  begin
    QuickToggles.Show;
  end;
end;

procedure ExportLog;
begin
  TAtlasIdeDiagnosticExport.Execute(Warnings());
end;

procedure StartSafeMode;
begin
  SafeModeInstance := TAtlasIdeSafeMode.Create(nil);
  SafeModeInstance.OnShowToggles := ShowToggles;
  SafeModeInstance.OnExportLog := ExportLog;
  SafeModeInstance.OnBugReport := CreateBugReport;
  SafeModeInstance.Settings := SafeModeSettings;
  RecordCrashes(SafeModeInstance.Start(TAtlasIdeSafeMode.DefaultFolder, TAtlasStatusRegistry.Default));
  TAtlasGuard.OnFailure := RecordFailure;
end;

procedure StopSafeMode;
begin
  if SafeModeInstance <> nil then
  begin
    SafeModeInstance.Stop;
  end;
  FreeAndNil(SafeModeInstance);
end;

function StartTimes: TAtlasStartTimes;
begin
  Result := StartTimesInstance;
end;

procedure StartStartTimes;
begin
  LoadedAtStamp := TAtlasWatchdog.Timestamp;
  StartTimesInstance := TAtlasStartTimes.Create;
  // Ladezeit der Packages (#516): ab jetzt auf das Laden hören.
  TAtlasPackageLoadService.Start(PluginSettings.Current.DiagnosticsPackageLoadTimes);
end;

procedure ReportSlowStart(ALoadMs: Int64; ALimit: Integer);
var
  mParts: string;
begin
  mParts := StartTimes.SlowestText;
  if mParts <> '' then
  begin
    mParts := ': ' + mParts;
  end;
  TAtlasIdeHost.Message(TAtlasCodeInsightStrings.Fmt(TAtlasCodeInsightTextId.StartSlow,
    [ALoadMs, ALimit, StartTimes.Total, mParts]));
end;

procedure FreeStartTimes;
begin
  TAtlasPackageLoadService.Stop;
  FreeAndNil(StartTimesInstance);
end;

procedure FinishPackageLoads(ALoadMs: Int64);
begin
  TAtlasPackageLoadService.Finish(LoadedAtStamp + ALoadMs);
end;

function LoadedAt: Int64;
begin
  Result := LoadedAtStamp;
end;

procedure InstallLanguage;
var
  mLanguage: TAtlasIdeLanguage;
begin
  mLanguage := TAtlasIdeLanguageSource.Current;
  TAtlasStrings.Language := mLanguage.Language;
  TAtlasGuard.Log('Sprache der Oberfläche: ' + mLanguage.Describe);
end;

end.
