/// <summary>Diagnosemodus in der IDE: Zeiten der Anfragen und des Plugins messen und im Fenster zeigen.</summary>
/// <remarks>
/// Diagnosemodus (#479) in der IDE:
/// - Ein und aus über die Einstellung diagnosticMode.enabled (Seite Allgemein,
///   Registry DiagnosticMode, Vorgabe aus), den Schnellschalter „Diagnosemodus“
///   (#604, auch „Atlas: Diagnosemodus ein/aus“ in der Palette) oder das
///   Tastenkürzel (Vorgabe Strg+Alt+Umschalt+D, änderbar auf der Seite
///   „Tastenkonflikte“; Strg+Alt+Umschalt+A gehört den Schnellschaltern).
///   Taste und Schalter schreiben dieselbe Einstellung wie die Optionsseite.
/// - An: TAtlasQueryTimings misst, das andockbare Fenster „Atlas-Diagnose“
///   öffnet, eine gelbe Zeile „Diagnosemodus: an“ steht im Atlas-Statusfeld
///   (#591; Klick öffnet das Fenster; die Zustandskachel #754 liest dieselbe
///   Zeile), ein Zeitgeber zeichnet das Fenster bei neuem Stand neu (alle
///   500 ms) und schreibt höchstens alle 30 s die letzten Diagnosedaten.
///   Das Fenster öffnet erst, wenn kein Compile läuft (RunWhenIdle der Shell):
///   Lädt die IDE das Plugin mitten in einem Gruppen-Build neu, stürzte sie
///   sonst am nächsten Projekt ab.
/// - Aus: keine Messung, kein Zeitgeber, Fenster zu, keine Statuszeile; die
///   letzten Diagnosedaten werden noch einmal geschrieben.
/// - Letzte Diagnosedaten (für „Problem melden“, #766): der Bericht ohne
///   Dateinamen in %LOCALAPPDATA%\Atlas\Logs\Diagnose\atlas-diagnosemodus.txt.
/// - „Bericht kopieren“: Zeitwerte, Atlas- und IDE-Version, Einstellungen mit
///   gekürzten Pfaden, kein Quelltext, Dateinamen nur mit Häkchen.
/// - Plugin-Zeiten: Mit dem Modus misst TAtlasIdePluginTimings
///   auch Hauptthread je Funktion, Server, Hintergrund und Hänger (abschaltbar
///   mit diagnosticMode.pluginTimings); Bericht und letzte Diagnosedaten
///   enthalten dann den Abschnitt „Plugin-Zeiten“.
/// - Hauptthread-Zeit je Modul (#3925): misst auch ohne den Modus (abschaltbar mit
///   diagnostics.mainThreadByModule); Reiter, Bericht und letzte Diagnosedaten
///   zeigen sie.
/// - „Auswerten“ unter den Hängern (#3636): wertet Protokolle und letzte
///   Diagnosedaten im Hintergrund aus (TAtlasHangEvaluation) und zeigt die
///   Hänger nach Ursache mit Urteil; ein- und ausgeblendet mit
///   diagnostics.hangAnalysis.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.Timing;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Atlas.Plugin.Status.Lines,
  Atlas.Vcl.Diagnostics.PluginTimings,
  Atlas.Vcl.Diagnostics.PluginFrame,
  Atlas.Vcl.Diagnostics.HangEvaluation,
  Atlas.IDE.Base.Core.Diagnostics.StabilityTab,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.Plugin.Commands.Contract;

type
  /// <summary>Taste des Diagnosemodus neu belegen (Taste, Vorrang vor der IDE, Beschriftung für Konflikte).</summary>
  TAtlasDiagnosticKeyRebind = reference to procedure(AKey: Word; APriority: Boolean; const AWhat: string);

  /// <summary>Das andockbare Fenster „Atlas-Diagnose“; setzt die Shell. Nicht zugewiesene
  /// Teile tun nichts bzw. liefern nil.</summary>
  TAtlasDiagnosticWindow = record
    /// <summary>Früh bei der IDE anmelden (Andockplatz im Desktop); der Parameter bekommt jeden neuen Frame.
    /// </summary>
    Prepare: TProc<TProc<TAtlasDiagnosticsFrame>>;
    Release: TProc;
    /// <summary>Fenster zeigen, bei Bedarf anlegen; nil ohne andockbare Fenster.</summary>
    Show: TFunc<TAtlasDiagnosticsFrame>;
    /// <summary>Frame, falls das Fenster existiert; legt nichts an.</summary>
    Frame: TFunc<TAtlasDiagnosticsFrame>;
    Visible: TFunc<Boolean>;
    Hide: TProc;
    ApplyTheme: TProc;
  end;

  /// <summary>Was der Diagnosemodus von der IDE braucht (#3093); setzt die Shell. Die Taste
  /// schaltet wie Switch mit cToggleKey. Nicht zugewiesene Teile tun nichts.</summary>
  TAtlasDiagnosticModeHost = record
    /// <summary>Schnellschalter mit dem Schlüssel umschalten (Ablage der Einstellungen).</summary>
    Switch: TProc<string>;
    RebindKey: TAtlasDiagnosticKeyRebind;
    /// <summary>Prozedur ausführen, sobald kein Compile läuft.</summary>
    RunWhenIdle: TProc<TProc>;
    Window: TAtlasDiagnosticWindow;
    /// <summary>Eingabe des Diagnosepakets aus dem Stand der IDE für „Auswerten“ (#3636); ohne Zuweisung wertet der
    /// Knopf nichts aus.</summary>
    PackageInput: TFunc<TAtlasPackageInput>;
    /// <summary>Stabilitätsbuch für den Reiter „Stabilität“ (#4016).</summary>
    Stability: TAtlasStabilityAccess;
  end;

  /// <summary>Diagnosemodus; gehört der Kompositionswurzel. Rückrufe, die ihn überleben können (Fenster, Palette,
  /// Statusfeld, Warten auf den Compile), fragen vor dem Zugriff seine Marke.</summary>
  TAtlasIdeDiagnosticMode = class(TAtlasAliveObject)
  public const
    /// <summary>Dieselbe Kennung liest die Zustandskachel (#754).</summary>
    cStatusId = TAtlasStatusLines.cDiagnosticModeId;
    cStatusOrder = 3;
    cRefreshMs = 500;
    cSaveEveryMs = 30000;
    /// <summary>Name des Schnellschalters bzw. der Plugin-Einstellung.</summary>
    cToggleKey = 'DiagnosticMode';
  private
    FRegistry: IAtlasStatusRegistry;
    FLine: TAtlasStatusLine;
    FLineRef: IAtlasStatusItem;
    FHost: TAtlasDiagnosticModeHost;
    FTimer: TTimer;
    FActive: Boolean;
    FPlugin: TAtlasIdePluginTimings;
    FShownVersion: Integer;
    FSavedVersion: Integer;
    FSavedAt: UInt64;
    FHang: TAtlasHangEvaluation;
    FStability: TAtlasStabilityTab;
    /// <summary>Takt des Zeitgebers: frischt das sichtbare Fenster auf und sichert neue Daten in Abständen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Ein neuer Rahmen des Fensters: verbindet Knöpfe und Kopieren und zeigt den Stand.</summary>
    procedure FrameCreated(AFrame: TAtlasDiagnosticsFrame);
    /// <summary>Rückruf der Knöpfe „Bericht kopieren“; wirkungslos, sobald der Modus freigegeben ist.</summary>
    function CopyHandler: TProc<Boolean>;
    /// <summary>Knopf „Auswerten“ (#3636): Pakete aus Protokollen und letzten Diagnosedaten auswerten.</summary>
    procedure AnalyzeClick(Sender: TObject);
    /// <summary>Zeigt im Fenster, ob die Hängeranalyse gerade läuft.</summary>
    procedure HangBusy(ABusy: Boolean);
    /// <summary>Einstellungen der Auswertung (Pfad von known-hangs.json neben dem Plugin).</summary>
    class function HangSetup: TAtlasHangSetup; static;
    /// <summary>Füllt den Rahmen AFrame mit den aktuellen Zeiten; ohne AForce nur bei neuen Daten.</summary>
    procedure Refresh(AFrame: TAtlasDiagnosticsFrame; AForce: Boolean);
    /// <summary>Stand von Vervollständigung, Plugin-Zeiten und Hauptthread-Zeit je Modul; ändert sich mit jeder
    /// neuen Messung.</summary>
    class function DataVersion: Integer; static;
    /// <summary>Kopiert den Bericht in die Zwischenablage, mit Dateinamen bei AFileNames, und meldet es im
    /// Fenster.</summary>
    procedure CopyReport(AFileNames: Boolean);
    /// <summary>Fügt die Zeile des Diagnosemodus ins Atlas-Statusfeld ein, falls noch nicht da.</summary>
    procedure AddStatusLine;
    /// <summary>Entfernt die Zeile des Diagnosemodus aus dem Statusfeld.</summary>
    procedure RemoveStatusLine;
    /// <summary>Speichert die Daten der Sitzung, wenn es neue gibt.</summary>
    procedure SaveLastData;
    /// <summary>Rahmen des Fensters, falls angelegt; sonst nil.</summary>
    function ExistingFrame: TAtlasDiagnosticsFrame;
    /// <summary>True, wenn das Fenster zu sehen ist.</summary>
    function WindowVisible: Boolean;
    /// <summary>Blendet das Fenster aus.</summary>
    procedure HideWindow;
  public
    /// <summary>Diagnosemodus mit dem Statusfeld ARegistry und dem Fenster des Gastgebers AHost.</summary>
    constructor Create(const ARegistry: IAtlasStatusRegistry; const AHost: TAtlasDiagnosticModeHost);
    destructor Destroy; override;
    /// <summary>Einstellung diagnosticMode.enabled übernehmen (nach jeder Änderung der Einstellungen).</summary>
    procedure ApplySettings;
    /// <summary>Tastenkürzel nach den Einstellungen (neu) belegen (#494).</summary>
    procedure Rebind;
    /// <summary>Fenster zeigen; der Modus bleibt, wie er ist.</summary>
    procedure ShowWindow;
    /// <summary>Befehl „Atlas: Diagnosefenster zeigen“ (schaltet bei Bedarf ein).</summary>
    procedure RegisterCommands(const ARegistry: IAtlasCommandRegistry);
    /// <summary>Übernimmt die Farben des IDE-Themas in das Fenster.</summary>
    procedure ThemeChanged;
    /// <summary>Modus umschalten wie der Schnellschalter (Palette).</summary>
    procedure Toggle;
    /// <summary>Bericht wie „Bericht kopieren“ aus dem aktuellen Stand.</summary>
    class function Report(AFileNames: Boolean): string; static;
    /// <summary>Datei der letzten Diagnosedaten (#766); kann fehlen.</summary>
    class function LastDataFile: string; static;
    /// <summary>True, solange der Diagnosemodus an ist.</summary>
    property Active: Boolean read FActive;
  end;

implementation

uses
  System.IOUtils,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Timing,
  Atlas.Plugin.Diagnostics.ModuleTime,
  Atlas.Plugin.Diagnostics.Export,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Updates.Check,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Memory,
  Atlas.Plugin.Hangs.Analysis,
  Atlas.IDE.Base.Core.Host,
  Atlas.Vcl.Theme.Service;

{ TAtlasIdeDiagnosticMode }

constructor TAtlasIdeDiagnosticMode.Create(const ARegistry: IAtlasStatusRegistry;
  const AHost: TAtlasDiagnosticModeHost);
var
  mAlive: IAtlasRequestAlive;
begin
  inherited Create;
  mAlive := Alive;
  FRegistry := ARegistry;
  FHost := AHost;
  FSavedVersion := -1;
  FShownVersion := -1;
  FPlugin := TAtlasIdePluginTimings.Create;
  FHang := TAtlasHangEvaluation.Create(HangSetup, HangBusy);
  FStability := TAtlasStabilityTab.Create(FHost.Stability, ExistingFrame);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cRefreshMs;
  FTimer.OnTimer := TimerTick;
  // Vor dem Laden des Desktops anmelden, sonst verliert das angedockte Fenster seinen Platz.
  if Assigned(FHost.Window.Prepare) then
  begin
    FHost.Window.Prepare(
      procedure(AFrame: TAtlasDiagnosticsFrame)
      begin
        if mAlive.Alive then
        begin
          FrameCreated(AFrame);
        end;
      end);
  end;
  Rebind;
  ApplySettings;
end;

destructor TAtlasIdeDiagnosticMode.Destroy;
begin
  FTimer.Free;
  if FActive then
  begin
    SaveLastData;
  end;
  FActive := False;
  TAtlasQueryTimings.Enabled := False;
  FPlugin.Apply(False, nil);
  RemoveStatusLine;
  // Vor dem Fenster: Eine späte Antwort des Schreibers erreicht es danach nicht mehr.
  FreeAndNil(FStability);
  if Assigned(FHost.Window.Release) then
  begin
    FHost.Window.Release();
  end;
  // Zuerst die Auswertung: Ein später fertiges Ergebnis erreicht das Fenster danach nicht mehr.
  FHang.Free;
  FPlugin.Free;
  inherited;
end;

procedure TAtlasIdeDiagnosticMode.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      if WindowVisible then
      begin
        Refresh(ExistingFrame, False);
      end;
      if (DataVersion <> FSavedVersion) and
        (TThread.GetTickCount64 - FSavedAt >= cSaveEveryMs) then
      begin
        SaveLastData;
      end;
    end);
end;

procedure TAtlasIdeDiagnosticMode.Refresh(AFrame: TAtlasDiagnosticsFrame; AForce: Boolean);
var
  mVersion: Integer;
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  FPlugin.Refresh(AFrame, AForce);
  TAtlasIdePluginTimings.RefreshModules(AFrame, AForce);
  mVersion := TAtlasQueryTimings.Shared.Version;
  if AForce then
  begin
    AFrame.SetColors(TAtlasUiTheme.WindowColors(AFrame));
  end
  else if mVersion = FShownVersion then
  begin
    Exit;
  end;
  FShownVersion := mVersion;
  AFrame.Completion.SetQueries(TAtlasQueryTimings.Shared.Snapshot);
end;

class function TAtlasIdeDiagnosticMode.DataVersion: Integer;
begin
  // Die Zähler steigen nur; die Summe ändert sich, sobald sich einer ändert.
  Result := TAtlasQueryTimings.Shared.Version + TAtlasIdePluginTimings.Version + TAtlasModuleTime.Version;
end;

procedure TAtlasIdeDiagnosticMode.CopyReport(AFileNames: Boolean);
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  Clipboard.AsText := Report(AFileNames);
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.Completion.ShowNote(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticCopied));
    mFrame.Bar.ShowNote(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticCopied));
  end;
end;

procedure TAtlasIdeDiagnosticMode.AddStatusLine;
var
  mAlive: IAtlasRequestAlive;
begin
  if (FRegistry = nil) or (FLineRef <> nil) then
  begin
    Exit;
  end;
  mAlive := Alive;
  FLine := TAtlasStatusLine.Create(FRegistry, cStatusId, cStatusOrder,
    procedure
    begin
      if mAlive.Alive then
      begin
        ShowWindow;
      end;
    end);
  FLineRef := FLine;
  // Gelb: Der Modus misst und schreibt Diagnosedaten (#754).
  FLine.Update(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticStatusLine), TAtlasStatusState.Yellow,
    TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticStatusSummary),
    TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.WelcomeStateDiagnosticOn),
    TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.WelcomeStateDiagnosticDetail));
  FRegistry.Add(FLineRef);
end;

procedure TAtlasIdeDiagnosticMode.RemoveStatusLine;
begin
  if FLineRef = nil then
  begin
    Exit;
  end;
  if FRegistry <> nil then
  begin
    FRegistry.Remove(cStatusId);
  end;
  FLine := nil;
  FLineRef := nil;
end;

function TAtlasIdeDiagnosticMode.CopyHandler: TProc<Boolean>;
var
  mAlive: IAtlasRequestAlive;
begin
  // Eigene Routine: kein gemeinsamer Rahmen mit dem Verbinden der Knöpfe.
  mAlive := Alive;
  Result :=
    procedure(AFileNames: Boolean)
    var
      mFileNames: Boolean;
    begin
      mFileNames := AFileNames;
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          if mAlive.Alive then
          begin
            CopyReport(mFileNames);
          end;
        end);
    end;
end;

procedure TAtlasIdeDiagnosticMode.AnalyzeClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      if TAtlasSettings.Current.DiagnosticsHangAnalysis and Assigned(FHost.PackageInput) then
      begin
        // Die Protokolle liest erst der Hintergrund; die letzten Diagnosedaten sind der Stand der Plugin-Zeiten.
        FHang.StartPackage(FHost.PackageInput(), [TAtlasPackagePart.Logs, TAtlasPackagePart.Versions,
          TAtlasPackagePart.LastData]);
      end;
    end);
end;

class function TAtlasIdeDiagnosticMode.HangSetup: TAtlasHangSetup;
begin
  Result := Default(TAtlasHangSetup);
  Result.Enabled := TAtlasSettings.Current.DiagnosticsHangAnalysis;
  Result.KnownFile := TAtlasIdeHangAnalysis.KnownFile(TAtlasIdeHost.InstallFolder);
end;

procedure TAtlasIdeDiagnosticMode.HangBusy(ABusy: Boolean);
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.SetAnalyzeBusy(ABusy);
  end;
end;

procedure TAtlasIdeDiagnosticMode.FrameCreated(AFrame: TAtlasDiagnosticsFrame);
var
  mCopy: TProc<Boolean>;
begin
  AFrame.AnalyzeButton.OnClick := AnalyzeClick;
  AFrame.ShowAnalyze(TAtlasSettings.Current.DiagnosticsHangAnalysis);
  mCopy := CopyHandler();
  AFrame.Completion.OnCopy := mCopy;
  AFrame.Bar.OnCopy :=
    procedure
    begin
      mCopy(False);
    end;
  TAtlasIdePluginTimings.Wire(AFrame);
  FStability.Wire(AFrame);
  Refresh(AFrame, True);
end;

procedure TAtlasIdeDiagnosticMode.SaveLastData;
var
  mVersion: Integer;
begin
  mVersion := DataVersion;
  FSavedAt := TThread.GetTickCount64;
  if (mVersion = FSavedVersion) or ((Length(TAtlasQueryTimings.Shared.Snapshot) = 0) and
    (TAtlasIdePluginTimings.Version = 0) and (TAtlasModuleTime.Version = 0)) then
  begin
    Exit;
  end;
  FSavedVersion := mVersion;
  try
    ForceDirectories(ExtractFileDir(LastDataFile));
    // Ohne Dateinamen: Die Datei soll ohne Rückfrage in ein Diagnosepaket dürfen (#766).
    TFile.WriteAllText(LastDataFile, Report(False), TEncoding.UTF8);
  except
    on E: Exception do
      TAtlasGuard.Log('Diagnosemodus: letzte Diagnosedaten nicht geschrieben (' + E.ClassName + ')');
  end;
end;

procedure TAtlasIdeDiagnosticMode.ApplySettings;
var
  mAlive: IAtlasRequestAlive;
  mWanted: Boolean;
  mFrame: TAtlasDiagnosticsFrame;
begin
  mWanted := TAtlasSettings.Current.DiagnosticMode;
  mFrame := ExistingFrame;
  if FActive and not mWanted then
  begin
    // Vor dem Ausschalten: Danach enthielte der Bericht die Plugin-Zeiten nicht mehr.
    SaveLastData;
  end;
  // Schalter und Schwelle der Plugin-Zeiten gelten auch bei unverändertem Modus.
  FPlugin.Apply(mWanted, mFrame);
  FStability.ApplySettings(mFrame);
  if mFrame <> nil then
  begin
    mFrame.ShowAnalyze(TAtlasSettings.Current.DiagnosticsHangAnalysis);
  end;
  if mWanted = FActive then
  begin
    Exit;
  end;
  FActive := mWanted;
  TAtlasQueryTimings.Enabled := mWanted;
  if mWanted then
  begin
    TAtlasGuard.Log('Diagnosemodus an (#479)');
    FShownVersion := -1;
    FSavedAt := TThread.GetTickCount64;
    FTimer.Enabled := True;
    AddStatusLine;
    // Nicht mitten im Laden des Packages, im Optionsdialog oder während eines Compiles andocken: Nach dem
    // Neuladen mitten im Gruppen-Build ließe ein neues Dockfenster die IDE am nächsten Projekt abstürzen.
    if Assigned(FHost.RunWhenIdle) then
    begin
      mAlive := Alive;
      FHost.RunWhenIdle(
        procedure
        begin
          if mAlive.Alive and FActive then
          begin
            ShowWindow;
          end;
        end);
    end;
  end
  else
  begin
    TAtlasGuard.Log('Diagnosemodus aus (#479)');
    FTimer.Enabled := False;
    RemoveStatusLine;
    HideWindow;
  end;
end;

procedure TAtlasIdeDiagnosticMode.Rebind;
var
  mSettings: TAtlasPluginSettings;
begin
  if not Assigned(FHost.RebindKey) then
  begin
    Exit;
  end;
  mSettings := TAtlasSettings.Current;
  FHost.RebindKey(Word(mSettings.DiagnosticModeKey), mSettings.DiagnosticModeKeyPriority,
    TAtlasStrings.Text(TAtlasTextId.SettingsDiagnosticModeKey));
end;

procedure TAtlasIdeDiagnosticMode.ShowWindow;
var
  mFrame: TAtlasDiagnosticsFrame;
begin
  mFrame := nil;
  if Assigned(FHost.Window.Show) then
  begin
    mFrame := FHost.Window.Show();
  end;
  if mFrame <> nil then
  begin
    Refresh(mFrame, True);
    FStability.WindowShown(mFrame);
  end;
end;

procedure TAtlasIdeDiagnosticMode.RegisterCommands(const ARegistry: IAtlasCommandRegistry);
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := Alive;
  ARegistry.RegisterCommand('Atlas.DiagnosticWindow',
    TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticPaletteShow), '',
    procedure
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      if FActive then
      begin
        ShowWindow;
      end
      else
      begin
        Toggle;
      end;
    end);
end;

procedure TAtlasIdeDiagnosticMode.ThemeChanged;
begin
  if Assigned(FHost.Window.ApplyTheme) then
  begin
    FHost.Window.ApplyTheme();
  end;
  Refresh(ExistingFrame, True);
end;

procedure TAtlasIdeDiagnosticMode.Toggle;
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      // Dieselbe Einstellung wie Optionsseite und Schnellschalter; Update meldet OnChanged → ApplySettings.
      if Assigned(FHost.Switch) then
      begin
        FHost.Switch(cToggleKey);
      end;
    end);
end;

class function TAtlasIdeDiagnosticMode.Report(AFileNames: Boolean): string;
var
  mInput: TAtlasTimingReportInput;
begin
  mInput := Default(TAtlasTimingReportInput);
  mInput.AtlasVersion := TAtlasPluginVersion.cVersion;
  mInput.IdeVersion := TAtlasUpdates.IdeVersion;
  {$IFDEF WIN64}
  mInput.Platform := 'Win64';
  {$ELSE}
  mInput.Platform := 'Win32';
  {$ENDIF}
  mInput.Settings := TAtlasSettingsMemory.JsonOf(TAtlasSettings.Current);
  mInput.Identity := [GetEnvironmentVariable('USERNAME'), GetEnvironmentVariable('COMPUTERNAME'),
    GetEnvironmentVariable('USERDOMAIN')];
  mInput.FileNames := AFileNames;
  mInput.Created := Now;
  mInput.Plugin := TAtlasIdePluginTimings.Report;
  Result := TAtlasTimingReport.Build(TAtlasQueryTimings.Shared.Snapshot, mInput);
end;

function TAtlasIdeDiagnosticMode.ExistingFrame: TAtlasDiagnosticsFrame;
begin
  Result := nil;
  if Assigned(FHost.Window.Frame) then
  begin
    Result := FHost.Window.Frame();
  end;
end;

function TAtlasIdeDiagnosticMode.WindowVisible: Boolean;
begin
  Result := Assigned(FHost.Window.Visible) and FHost.Window.Visible();
end;

procedure TAtlasIdeDiagnosticMode.HideWindow;
begin
  if Assigned(FHost.Window.Hide) then
  begin
    FHost.Window.Hide();
  end;
end;

class function TAtlasIdeDiagnosticMode.LastDataFile: string;
begin
  Result := TAtlasDiagnosticExport.LastDataFile;
end;

end.
