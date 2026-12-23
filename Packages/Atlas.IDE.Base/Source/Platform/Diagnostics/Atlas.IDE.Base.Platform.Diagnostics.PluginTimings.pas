/// <summary>Plugin-Zeiten des Diagnose-Fensters in der IDE: Messung schalten und modale Dialoge
/// berücksichtigen.</summary>
/// <remarks>
/// Plugin-Zeiten des Diagnose-Fensters in der IDE:
/// - Apply schaltet die Messung (TAtlasPluginTimings.Enabled) nach dem
///   Diagnosemodus und der Einstellung diagnosticMode.pluginTimings (Vorgabe an)
///   und übernimmt die Schwelle diagnosticMode.slowThresholdMs (Vorgabe 16 ms).
///   Beim Einschalten beginnt die Messung neu.
/// - Wire verbindet die Knöpfe des Frames: Anhalten/Weiter, Zurücksetzen,
///   Funktion bis zum Neustart ausschalten (TAtlasGuard.Disable) und Zeile
///   kopieren (Zwischenablage). „Bericht kopieren“ verbindet der Diagnosemodus.
/// - Refresh füllt den Frame bei neuem Stand (oder erzwungen).
/// - Report liefert den Abschnitt für Bericht und letzte Diagnosedaten; ''
///   bei ausgeschalteter Messung.
/// - Modale Dialoge (Application.OnModalBegin/OnModalEnd) meldet die Instanz
///   dem Rekorder: Ihre Zeit zählt nicht als Belegung des Hauptthreads.
/// - Ebenso Menüs und Kontextmenüs (TrackPopupMenu) sowie Verschieben und
///   Größe ändern von Fenstern: Ein Hook (WH_CALLWNDPROC) des Hauptthreads
///   sieht WM_ENTERMENULOOP/WM_EXITMENULOOP und WM_ENTERSIZEMOVE/
///   WM_EXITSIZEMOVE. Er ist nur installiert, solange gemessen wird.
/// - Hauptthread-Zeit je Modul (#3925): Apply schaltet TAtlasModuleTime nach
///   diagnostics.mainThreadByModule, unabhängig vom Diagnosemodus; modale
///   Dialoge gelten auch dort als fremde Zeit und nennen dem Einfrier-Wächter
///   keine laufende Funktion (#4009), Menüs und Verschieben nur, solange
///   der Hook läuft (MenusExcluded). RefreshModules füllt den Reiter, Report und
///   das Diagnosepaket enthalten die Tabelle. „Anhalten“ hält auch diesen Reiter
///   und den Bericht an: HoldModules merkt den Stand, die Messung läuft weiter;
///   „Zurücksetzen“ beginnt auch sie neu.
/// - HookCode nennt dem Einfrier-Wächter den Code des Hooks: Er reicht nur
///   durch, seine Adressen in Stapelresten zählen nicht als Atlas (#3504).</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.PluginTimings;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.AppEvnts,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Diagnostics.ModuleLoad,
  Atlas.IDE.Base.Platform.Diagnostics.PluginFrame;

type
  TAtlasIdePluginTimings = class
  private class var
    /// <summary>Stand je Modul beim Anhalten; leer, solange die Anzeige läuft.</summary>
    FHeldModules: TAtlasModuleLoadSnapshot;
  private
    FShownVersion: Integer;
    FEvents: TApplicationEvents;
    /// <summary>Ein modaler Dialog beginnt: meldet es der Messung.</summary>
    procedure ModalBegin(Sender: TObject);
    /// <summary>Ein modaler Dialog endet: meldet es der Messung.</summary>
    procedure ModalEnd(Sender: TObject);
    /// <summary>Hook für die eigenen Nachrichtenschleifen nur bei laufender Messung (AOn).</summary>
    class procedure HookLoops(AOn: Boolean); static;
    /// <summary>Hält „Anhalten“ die Anzeige gerade an? Nur, solange die Plugin-Zeiten messen: Sonst fehlt der Knopf.
    /// </summary>
    class function IsPaused: Boolean; static;
    /// <summary>Merkt den Stand je Modul bei angehaltener Anzeige; sonst vergisst es ihn.</summary>
    class procedure HoldModules; static;
    /// <summary>Stand je Modul für Reiter und Bericht: angehalten der gemerkte, sonst der aktuelle.</summary>
    class function ModuleSnapshot: TAtlasModuleLoadSnapshot; static;
  public
    /// <summary>Zeiten mit Hörern auf modale Dialoge.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Messung nach dem Diagnosemodus (AModeOn) und den Einstellungen; Frame nach Bedarf anpassen.
    /// </summary>
    procedure Apply(AModeOn: Boolean; AFrame: TAtlasDiagnosticsFrame);
    /// <summary>Knöpfe und Kontextmenü eines neuen Frames verbinden.</summary>
    class procedure Wire(AFrame: TAtlasDiagnosticsFrame); static;
    /// <summary>Frame mit dem aktuellen Stand füllen, ohne AForce nur bei neuem Stand.</summary>
    procedure Refresh(AFrame: TAtlasDiagnosticsFrame; AForce: Boolean);
    /// <summary>Reiter „Hauptthread je Modul“ füllen; ohne AForce nur, wenn er zu sehen und die Anzeige nicht
    /// angehalten ist. Angehalten bleibt der Stand auch mit AForce derselbe.</summary>
    class procedure RefreshModules(AFrame: TAtlasDiagnosticsFrame; AForce: Boolean); static;
    /// <summary>Zählt jede Änderung der Messung; 0, solange sie aus ist.</summary>
    class function Version: Integer; static;
    /// <summary>Abschnitte „Plugin-Zeiten“ und „Hauptthread je Modul“; '' bei ausgeschalteten Messungen.</summary>
    class function Report: string; static;
    /// <summary>Code des Hooks der Nachrichtenschleifen (LoopProc, bis zur folgenden Routine Fill).</summary>
    class function HookCode: TAtlasCodeRange; static;
  end;

implementation

uses
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.RunningFeature,
  Atlas.Plugin.Diagnostics.TimeLimit,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.PluginReport,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Plugin.Diagnostics.ModuleLoadReport,
  Atlas.IDE.Base.Platform.Diagnostics.PluginParts,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access;

const
  // Protokollzeile (nicht übersetzt, wie das übrige Protokoll).
  cLogTimingsOn = 'Diagnosemodus: Plugin-Zeiten werden gemessen';

var
  LoopHook: HHOOK = 0;

/// <summary>Menü, Kontextmenü, Verschieben: Beginn und Ende der Schleife an den Rekorder.</summary>
function LoopProc(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
var
  mChange: Integer;
begin
  try
    if (ACode = HC_ACTION) and TAtlasPluginTimings.Enabled then
    begin
      mChange := TAtlasMessageLoop.Change(PCWPStruct(ALParam).message);
      if mChange > 0 then
      begin
        TAtlasPluginTimings.Shared.ModalBegin;
        TAtlasModuleTime.ModalBegin;
      end
      else if mChange < 0 then
      begin
        TAtlasPluginTimings.Shared.ModalEnd;
        TAtlasModuleTime.ModalEnd;
      end;
    end;
  except
    // Keine Exception an die IDE (#493).
    on E: Exception do
      TAtlasGuard.Log('Diagnosemodus, Nachrichtenschleifen: ' + TAtlasGuard.ErrorText(E));
  end;
  Result := CallNextHookEx(LoopHook, ACode, AWParam, ALParam);
end;

/// <summary>Muss direkt hinter LoopProc stehen: HookCode nimmt ihren Anfang als Ende von LoopProc (der Compiler legt
/// die Routinen einer Unit in der Reihenfolge des Quelltexts ab).</summary>
procedure Fill(AFrame: TAtlasDiagnosticsFrame);
begin
  AFrame.SetSnapshot(TAtlasPluginTimings.Shared.Snapshot, TAtlasTimeLimit.BusyCount);
end;

{ TAtlasIdePluginTimings }

constructor TAtlasIdePluginTimings.Create;
begin
  inherited Create;
  FShownVersion := -1;
  FEvents := TApplicationEvents.Create(nil);
  FEvents.OnModalBegin := ModalBegin;
  FEvents.OnModalEnd := ModalEnd;
end;

destructor TAtlasIdePluginTimings.Destroy;
begin
  HookLoops(False);
  TAtlasModuleTime.Enabled := False;
  FEvents.Free;
  inherited;
end;

procedure TAtlasIdePluginTimings.ModalBegin(Sender: TObject);
begin
  TAtlasModuleTime.ModalBegin;
  TAtlasRunningFeature.ModalBegin;
  if TAtlasPluginTimings.Enabled then
  begin
    TAtlasPluginTimings.Shared.ModalBegin;
  end;
end;

procedure TAtlasIdePluginTimings.ModalEnd(Sender: TObject);
begin
  TAtlasModuleTime.ModalEnd;
  TAtlasRunningFeature.ModalEnd;
  if TAtlasPluginTimings.Enabled then
  begin
    TAtlasPluginTimings.Shared.ModalEnd;
  end;
end;

class procedure TAtlasIdePluginTimings.HookLoops(AOn: Boolean);
begin
  if AOn and (LoopHook = 0) then
  begin
    // Nur der Hauptthread: Dort laufen die Aufrufe, die der Rekorder misst.
    LoopHook := SetWindowsHookEx(WH_CALLWNDPROC, @LoopProc, 0, MainThreadID);
  end
  else if not AOn and (LoopHook <> 0) then
  begin
    UnhookWindowsHookEx(LoopHook);
    LoopHook := 0;
  end;
  TAtlasModuleTime.MenusExcluded := LoopHook <> 0;
end;

procedure TAtlasIdePluginTimings.Apply(AModeOn: Boolean; AFrame: TAtlasDiagnosticsFrame);
var
  mSettings: TAtlasPluginSettings;
  mSwitched, mWanted: Boolean;
begin
  mSettings := TAtlasSettings.Current;
  mWanted := AModeOn and mSettings.DiagnosticPluginTimings;
  mSwitched := mWanted <> TAtlasPluginTimings.Enabled;
  if mWanted and mSwitched then
  begin
    TAtlasPluginTimings.Shared.Reset;
    TAtlasGuard.Log(cLogTimingsOn);
  end;
  TAtlasPluginTimings.Shared.ThresholdMs := mSettings.DiagnosticSlowMs;
  TAtlasPluginTimings.Enabled := mWanted;
  HookLoops(mWanted);
  TAtlasModuleTime.Enabled := mSettings.DiagnosticsMainThreadByModule;
  if mSwitched then
  begin
    // Der Rekorder bleibt über Aus und Ein angehalten, beginnt aber neu.
    HoldModules;
  end;
  if AFrame <> nil then
  begin
    AFrame.SetPluginTimings(mWanted);
    Refresh(AFrame, True);
    RefreshModules(AFrame, True);
  end;
end;

class procedure TAtlasIdePluginTimings.Wire(AFrame: TAtlasDiagnosticsFrame);
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := AFrame;
  mFrame.SetPluginTimings(TAtlasPluginTimings.Enabled);
  mFrame.Bar.OnPause :=
    procedure(APause: Boolean)
    begin
      TAtlasPluginTimings.Shared.Paused := APause;
      HoldModules;
      Fill(mFrame);
      // Auch der gerade verdeckte Reiter zeigt danach den Stand beim Anhalten.
      RefreshModules(mFrame, True);
    end;
  mFrame.Bar.OnReset :=
    procedure
    begin
      TAtlasPluginTimings.Shared.Reset;
      TAtlasModuleTime.Reset;
      HoldModules;
      Fill(mFrame);
      RefreshModules(mFrame, True);
    end;
  mFrame.MainThread.OnDisable :=
    procedure(AFeature: TAtlasFeature)
    begin
      TAtlasGuard.Disable(AFeature);
      mFrame.FeatureDisabled(AFeature);
    end;
  mFrame.MainThread.OnCopyText :=
    procedure(AText: string)
    begin
      Clipboard.AsText := AText;
    end;
end;

procedure TAtlasIdePluginTimings.Refresh(AFrame: TAtlasDiagnosticsFrame; AForce: Boolean);
var
  mVersion: Integer;
begin
  if (AFrame = nil) or not TAtlasPluginTimings.Enabled then
  begin
    Exit;
  end;
  mVersion := Version;
  if not AForce and (mVersion = FShownVersion) then
  begin
    Exit;
  end;
  FShownVersion := mVersion;
  Fill(AFrame);
end;

class function TAtlasIdePluginTimings.IsPaused: Boolean;
begin
  Result := TAtlasPluginTimings.Enabled and TAtlasPluginTimings.Shared.Paused;
end;

class procedure TAtlasIdePluginTimings.HoldModules;
begin
  FHeldModules := Default(TAtlasModuleLoadSnapshot);
  if IsPaused then
  begin
    FHeldModules := TAtlasModuleTime.Snapshot;
  end;
end;

class function TAtlasIdePluginTimings.ModuleSnapshot: TAtlasModuleLoadSnapshot;
begin
  if IsPaused then
  begin
    Result := FHeldModules;
  end
  else
  begin
    Result := TAtlasModuleTime.Snapshot;
  end;
end;

class procedure TAtlasIdePluginTimings.RefreshModules(AFrame: TAtlasDiagnosticsFrame; AForce: Boolean);
begin
  // Jeder Eintrag ändert den Stand: Gefüllt wird im Takt, aber nur für den sichtbaren Reiter.
  if (AFrame <> nil) and (AForce or (not IsPaused and (AFrame.ActivePage = TAtlasDiagnosticPage.Modules))) then
  begin
    AFrame.Modules.SetSnapshot(ModuleSnapshot, TAtlasModuleTime.Enabled);
  end;
end;

class function TAtlasIdePluginTimings.Version: Integer;
begin
  Result := 0;
  if TAtlasPluginTimings.Enabled then
  begin
    Result := TAtlasPluginTimings.Shared.Version;
  end;
end;

class function TAtlasIdePluginTimings.HookCode: TAtlasCodeRange;
begin
  Result.Start := UInt64(NativeUInt(@LoopProc));
  Result.Size := 0;
  // Liegt Fill wider Erwarten davor, gilt kein Bereich: lieber ein Rahmen zu viel als echte Atlas-Arbeit verdecken.
  if NativeUInt(@Fill) > NativeUInt(@LoopProc) then
  begin
    Result.Size := UInt64(NativeUInt(@Fill) - NativeUInt(@LoopProc));
  end;
end;

class function TAtlasIdePluginTimings.Report: string;
begin
  Result := '';
  if TAtlasPluginTimings.Enabled then
  begin
    Result := TAtlasPluginReport.Build(TAtlasPluginTimings.Shared.Snapshot);
  end;
  if TAtlasModuleTime.Enabled then
  begin
    Result := Result + TAtlasModuleLoadReport.Text(ModuleSnapshot);
  end;
end;

initialization

finalization
  if LoopHook <> 0 then
  begin
    UnhookWindowsHookEx(LoopHook);
  end;

end.
