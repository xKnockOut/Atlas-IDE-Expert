/// <summary>Teile der Kompositionswurzel ohne eigenes Fenster, die im Hintergrund beobachten (#501, #536, #548,
/// #402).</summary>
/// <remarks>
/// Teile ohne eigenes Fenster, die im Hintergrund beobachten: Einfrier-Wächter (#501), Neuladen extern geänderter
/// Dateien (#536) mit Prüfung nach dem Speichern (#548), offene Formulare an den Server (#402), uses nachziehen nach
/// dem Umbenennen einer Unit (#512), Hinweis „Prüfregeln sind aus“ (#1454) und die Dateiwege der schreibenden
/// MCP-Werkzeuge (#61, #397).</remarks>
unit Atlas.IDE.Base.Shell.Composition.Background;

interface

/// <summary>Einfrier-Wächter (#501) mit der Schwelle aus den Einstellungen anlegen; pausiert, solange der Compiler
/// läuft.</summary>
procedure StartWatchdog;
/// <summary>Einfrier-Wächter abbauen; gesammelte Hänger gehen vorher als Bericht an den Code Insight-Manager.</summary>
procedure StopWatchdog;
/// <summary>Läuft der Einfrier-Wächter?</summary>
function WatchdogStarted: Boolean;
/// <summary>Neuladen extern geänderter Dateien (#536) anlegen; nach dem Speichern wird die Compilerprüfung vorgemerkt
/// (#548).</summary>
procedure StartReloader;
/// <summary>Neuladen extern geänderter Dateien freigeben.</summary>
procedure StopReloader;
/// <summary>Läuft das Neuladen extern geänderter Dateien?</summary>
function ReloaderStarted: Boolean;
/// <summary>Designer-Notifier (#402) nur im normalen Betrieb (#722).</summary>
procedure StartForms;
/// <summary>Designer-Notifier (#402) freigeben.</summary>
procedure StopForms;
/// <summary>Läuft der Designer-Notifier (#402)?</summary>
function FormsStarted: Boolean;
/// <summary>Beobachtung umbenannter Units anlegen (uses nachziehen über den Server).</summary>
procedure StartUnitRename;
/// <summary>Beobachtung umbenannter Units freigeben.</summary>
procedure StopUnitRename;
/// <summary>Läuft die Beobachtung umbenannter Units?</summary>
function UnitRenameStarted: Boolean;
/// <summary>Hinweis zu den Regelprüfungen anlegen.</summary>
procedure StartRuleChecksNotice;
/// <summary>Hinweis zu den Regelprüfungen freigeben.</summary>
procedure StopRuleChecksNotice;
/// <summary>Läuft der Hinweis zu den Regelprüfungen?</summary>
function RuleChecksNoticeStarted: Boolean;
/// <summary>Einmaliger Hinweis ohne Kommandozeilen-Compiler (#1822).</summary>
procedure StartEditionNotice;
/// <summary>Hinweis ohne Kommandozeilen-Compiler (#1822) freigeben.</summary>
procedure StopEditionNotice;
/// <summary>Läuft der Hinweis ohne Kommandozeilen-Compiler (#1822)?</summary>
function EditionNoticeStarted: Boolean;
/// <summary>Ungespeicherte Dateien für schreibende MCP-Werkzeuge (#61).</summary>
procedure StartDirtyExport;
/// <summary>Ausgabe ungespeicherter Dateien (#61) freigeben.</summary>
procedure StopDirtyExport;
/// <summary>Läuft die Ausgabe ungespeicherter Dateien (#61)?</summary>
function DirtyExportStarted: Boolean;
/// <summary>Schreibende MCP-Werkzeuge ändern offene Dateien über das Plugin (#397).</summary>

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Session.Strings,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.Diagnostics.Watchdog,
  Atlas.IDE.Base.Platform.Files.Reloader,
  Atlas.IDE.Base.Core.Session.Paths,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.Base.Platform.FormDesigner,
  Atlas.IDE.Base.Platform.UnitRename,
  Atlas.IDE.Base.Settings.Hosting.RuleChecksNotice,
  Atlas.IDE.Base.Settings.Hosting.Options,
  Atlas.IDE.Base.Platform.Diagnostics.Edition,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Stability,
  Atlas.IDE.Base.Shell.Composition.HangGuard,
  Atlas.IDE.Base.Shell.Composition.Build,
  Atlas.IDE.Base.Core.Host;

const
  // Ab dieser Dauer ein Hinweis im Meldungsfenster (#501).
  cHangHintMs = 2000;

type
  /// <summary>Hält den Wächter an, solange die IDE übersetzt: Der Compiler belegt den Hauptthread, ohne dass Atlas
  /// hängt, und den Hauptthread darf dann niemand anhalten oder in seiner Nachrichtenschleife auswerten.</summary>
  TWatchdogCompilePause = class(TAtlasCompileParticipant)
  private
    FWatchdog: TAtlasWatchdog;
  public
    constructor Create(AWatchdog: TAtlasWatchdog);
    procedure GroupStarted(AKind: TAtlasCompileKind); override;
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
  end;

var
  Watchdog: TAtlasWatchdog;
  // Gehört den Compile-Ereignissen; nil ohne sie.
  WatchdogPause: TWatchdogCompilePause;
  Hangs: TAtlasHangMonitor;
  Reloader: TAtlasFileReloader;
  Forms: TAtlasIdeForms;
  UnitRename: TAtlasIdeUnitRename;
  RuleChecksNotice: TAtlasIdeRuleChecksNotice;
  EditionNotice: TAtlasIdeEditionNotice;
  DirtyExport: TAtlasDirtyExport;

/// <summary>Hänger (#501) ins Protokoll, ins Stabilitätsbuch (#4016) und an die Hänger-Sicherung (#4009), ab
/// cHangHintMs auch als Zeile ins
/// Meldungsfenster, nie als Dialog und ohne das Meldungsfenster nach vorn zu holen.</summary>
procedure ReportHang(const AHang: TAtlasHang);
var
  mHang: TAtlasHang;
  mText, mActivity: string;
begin
  if (Hangs = nil) or (Manager = nil) then
  begin
    Exit;
  end;
  mHang := AHang;
  if Compile <> nil then
  begin
    mHang.CodeInsightCount := Compile.Events.CodeInsightCount;
    mHang.CodeInsightMs := Compile.Events.CodeInsightMs;
  end;
  Hangs.ThresholdMs := TAtlasIdeSettings.Current.HangThresholdMs;
  mText := Hangs.Finish(mHang);
  if mText = '' then
  begin
    Exit;
  end;
  Manager.Report(mText);
  if TAtlasFaultPoints.BelongsToEndedFaults(mHang.At) then
  begin
    // Der Selbsttest hat ihn ausgelöst und seine Folgen schon zurückgenommen; das Urteil des Wächters kam später.
    Exit;
  end;
  RecordHang(mHang, Hangs.ThresholdMs);
  GuardHang(mHang, mText);
  if not TAtlasIdeSettings.Current.HangHint or (mHang.DurationMs < cHangHintMs) then
  begin
    Exit;
  end;
  mActivity := '';
  if mHang.Activity <> '' then
  begin
    mActivity := ' (' + mHang.Activity + ')';
  end;
  TAtlasIdeHost.Message(TAtlasCodeInsightStrings.Fmt(TAtlasCodeInsightTextId.HangHint, [mHang.DurationMs, mActivity]));
end;

{ TWatchdogCompilePause }

constructor TWatchdogCompilePause.Create(AWatchdog: TAtlasWatchdog);
begin
  inherited Create;
  FWatchdog := AWatchdog;
end;

procedure TWatchdogCompilePause.GroupStarted(AKind: TAtlasCompileKind);
begin
  FWatchdog.SetCompiling(True);
end;

procedure TWatchdogCompilePause.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
  FWatchdog.SetCompiling(False);
end;

procedure StartWatchdog;
begin
  Hangs := TAtlasHangMonitor.Create(TAtlasIdeSettings.Current.HangThresholdMs);
  Watchdog := TAtlasWatchdog.Create(
    function: Integer
    begin
      Result := TAtlasIdeSettings.Current.HangThresholdMs;
    end);
  StartHangGuard;
  Watchdog.OnHang := ReportHang;
  if Compile <> nil then
  begin
    WatchdogPause := TWatchdogCompilePause.Create(Watchdog);
    Compile.Events.Add(WatchdogPause);
  end;
end;

procedure StopWatchdog;
begin
  // Vor dem Wächter: Danach erreicht ihn kein Compile-Ereignis mehr.
  if (WatchdogPause <> nil) and (Compile <> nil) then
  begin
    Compile.Events.Remove(WatchdogPause);
  end;
  WatchdogPause := nil;
  FreeAndNil(Watchdog);
  StopHangGuard;
  if (Hangs <> nil) and (Hangs.Count > 0) and (Manager <> nil) then
  begin
    Manager.Report(Hangs.Summary);
  end;
  FreeAndNil(Hangs);
end;

function WatchdogStarted: Boolean;
begin
  Result := Watchdog <> nil;
end;

/// <summary>Gespeichert: Prüfung des Servers mit dcc (#40), Prüfung in der IDE nur, wenn eingeschaltet (#548), und
/// gewählte Kodierung und Zeilenenden schreiben (#591), danach die Module (#1775, z. B. Tests im Hintergrund).
/// </summary>
procedure FileSaved(const AFileName: string);
var
  mFailure: string;
begin
  if Manager <> nil then
  begin
    Manager.NotifySaved(AFileName);
  end;
  if CheckOnSave <> nil then
  begin
    CheckOnSave.Saved(AFileName);
  end;
  if StatusLines <> nil then
  begin
    StatusLines.Saved(AFileName);
  end;
  for mFailure in TAtlasModuleContributions.FileSaved(AtlasModuleRegistry, AFileName) do
  begin
    TAtlasGuard.Log('Speichern im Modul nicht verarbeitet: ' + mFailure); // german-ok: Protokollzeile
  end;
end;

procedure StartReloader;
begin
  Reloader := TAtlasFileReloader.Create(Reports(), TAtlasCodeInsightPaths.DiagnoseLog);
  // Gespeichert: Compilerprüfung vormerken (#548).
  Reloader.OnSaved :=
    procedure(AFileName: string)
    begin
      FileSaved(AFileName);
    end;
end;

procedure StopReloader;
begin
  FreeAndNil(Reloader);
end;

function ReloaderStarted: Boolean;
begin
  Result := Reloader <> nil;
end;

procedure StartForms;
begin
  Forms := TAtlasIdeForms.Create(RunningSession, Reports());
end;

procedure StopForms;
begin
  FreeAndNil(Forms);
end;

function FormsStarted: Boolean;
begin
  Result := Forms <> nil;
end;

procedure StartUnitRename;
begin
  UnitRename := TAtlasIdeUnitRename.Create(ActiveSession, Reports());
end;

procedure StopUnitRename;
begin
  FreeAndNil(UnitRename);
end;

function UnitRenameStarted: Boolean;
begin
  Result := UnitRename <> nil;
end;

procedure StartRuleChecksNotice;
begin
  RuleChecksNotice := TAtlasIdeRuleChecksNotice.Create;
end;

procedure StopRuleChecksNotice;
begin
  FreeAndNil(RuleChecksNotice);
end;

function RuleChecksNoticeStarted: Boolean;
begin
  Result := RuleChecksNotice <> nil;
end;

procedure StartEditionNotice;
begin
  EditionNotice := TAtlasIdeEditionNotice.Create(
    procedure
    begin
      TAtlasOptionsRegistration.ShowSetting('DiagnosticsEditionCheck');
    end);
end;

procedure StopEditionNotice;
begin
  FreeAndNil(EditionNotice);
end;

function EditionNoticeStarted: Boolean;
begin
  Result := EditionNotice <> nil;
end;

procedure StartDirtyExport;
begin
  DirtyExport := TAtlasDirtyExport.Create;
end;

procedure StopDirtyExport;
begin
  FreeAndNil(DirtyExport);
end;

function DirtyExportStarted: Boolean;
begin
  Result := DirtyExport <> nil;
end;

end.
