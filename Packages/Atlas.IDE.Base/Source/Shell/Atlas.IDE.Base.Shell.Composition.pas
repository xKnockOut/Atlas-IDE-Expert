/// <summary>Kompositionswurzel von Atlas.IDE.Base: Anmelden beim Laden des Packages und Abbau in seiner
/// Finalisierung.</summary>
/// <remarks>
/// Kompositionswurzel von Atlas.IDE.Base (0017): Anmelden beim Laden des Packages und Abbau in seiner
/// Finalisierung. Die Teile liegen in Atlas.IDE.Base.Shell.Composition.&lt;Teil&gt;; diese Unit legt nur die
/// Reihenfolge fest, in der sie starten und rückwärts abgebaut werden.</remarks>
unit Atlas.IDE.Base.Shell.Composition;

interface

/// <summary>Atlas in der IDE anmelden: Host, Sicherung, Symbol, Statusfeld, Feature-Tabelle und Optionen.</summary>
procedure Register;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.TimeLimit,
  Atlas.Plugin.Diagnostics.ExitWatch,
  Atlas.Plugin.Diagnostics.Teardown,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Platform.Diagnostics.Watchdog,
  Atlas.IDE.Base.Platform.Diagnostics.StackCapture,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Settings.Hosting.Experimental,
  Atlas.IDE.Base.Settings.Hosting.Transfer,
  Atlas.Plugin.Completion.History,
  Atlas.IDE.Base.Shell.Composition.IdeAdapters,
  Atlas.IDE.Base.Shell.Composition.Session,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Tools,
  Atlas.IDE.Base.Shell.Composition.Startup,
  Atlas.IDE.Base.Shell.Composition.Stability,
  Atlas.IDE.Base.Shell.Composition.Features,
  Atlas.IDE.Base.Shell.Composition.Settings,
  Atlas.IDE.Base.Shell.Composition.Services,
  Atlas.IDE.Base.Shell.Composition.Leftovers,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Platform.StructureSwitch;

/// <summary>Ausgelöste Sicherung (#493): ins Stabilitätsbuch (#4016), dort nur mit der Klasse der Ausnahme, und als
/// Benachrichtigung. Aus jedem Thread.</summary>
procedure FuseTripped(AFeature: TAtlasFeature; const AClassName, AMessage: string);
begin
  RecordTrip(AFeature, AClassName);
  GuardTripped(AFeature, AMessage);
end;

/// <summary>Sicherung, Protokoll, Stabilitätsbuch (#4016), Stacktraces, Sprache, Versionsverwaltung und Atlas-Symbol:
/// vor allen Teilen.</summary>
procedure InstallFoundation;
begin
  TAtlasTimeLimit.LimitMs := TAtlasIdeSettings.Current.ProviderTimeLimitMs;
  // Klarnamen in atlas.log nur ausdrücklich (#1478, diagnostics.log.names).
  TAtlasGuard.SetLogNames(TAtlasIdeSettings.Current.LogNames);
  StartStability;
  TAtlasGuard.OnWarning := GuardWarning;
  TAtlasGuard.OnTripped := FuseTripped;
  // Scheitert ein Befehl des Benutzers, die Meldungsansicht nach vorn: Wer sie geschlossen hat, sähe sonst nichts.
  TAtlasCommandScope.OnFailed := ShowAtlasMessages;
  TAtlasGuard.RotatingLog.OnError := LogError;
  // Stacktraces für jede Fehlerzeile der Sicherung: ohne sie lässt sich kein Fehler bis zur Codezeile verfolgen.
  TAtlasIdeStackCapture.Install;
  InstallLanguage;
  // Atlas-Symbol (#751): Startbildschirm, Info-Dialog und Bildliste immer, auch abgesichert.
  RegisterSymbol;
end;

/// <summary>Immer, auch abgesichert: abgesicherter Start (#722) zuerst, denn davon hängt ab, was angemeldet wird;
/// dann Statusfeld, Schnellschalter und Benachrichtigungen.</summary>
procedure InstallAlways;
begin
  if SafeMode = nil then
  begin
    StartSafeMode;
  end;
  if StatusField = nil then
  begin
    RegisterStatusField;
  end;
  if QuickToggles = nil then
  begin
    StartQuickToggles;
  end;
  if Notifications = nil then
  begin
    StartNotifications;
  end;
end;

/// <summary>Nach der freien Nachrichtenschleife: Ladezeit (#722) und Startanteile, Prüfliste beim
/// ersten Start (#625) und eigene Tasten, sobald die übrigen Packages ihre angemeldet haben (#520).</summary>
procedure AfterStart;
begin
  ReportStartup(TAtlasWatchdog.Timestamp - LoadedAt);
  if Setup <> nil then
  begin
    Setup.Start;
  end;
  if KeyMap <> nil then
  begin
    KeyMap.CheckAtStart;
  end;
end;

/// <summary>Die übrige Anmeldung ohne die schon einzeln gezählten Teile; bis zur freien Nachrichtenschleife laden
/// IDE, übrige Packages und Projekt, Atlas ist dann nur mit Aktionen dabei (etwa Bauen beim Öffnen).</summary>
procedure CountRegistration;
begin
  if StartTimes <> nil then
  begin
    StartTimes.Add('Anmeldung', TAtlasWatchdog.Timestamp - LoadedAt - StartTimes.Total);
    TAtlasActivity.TimeInto(StartTimes);
  end;
end;

var
  // Unregister lief schon: beim Zerstören des Hauptfensters, die finalization kommt danach oder gar nicht.
  Unregistered: Boolean;

procedure WatchIdeExit; forward;

procedure Register;
begin
  Unregistered := False;
  WatchIdeExit;
  // Startanteile: ab dem Laden jedes Teil, nach der Anmeldung die Atlas-Aktionen.
  EndStartTimes;
  StartStartTimes;
  // Abbruchsignal eines früheren Entladens in derselben Sitzung zurücknehmen (#493).
  TAtlasShutdown.Reset;
  // Einreihen in den Hauptthread wieder annehmen (nach einem früheren Unregister).
  TAtlasMainThread.Start;
  // Vor den Modulen: Sie fragen Sitzung und Protokoll über TAtlasIdeHost (#1455).
  InstallHost;
  InstallFoundation;
  InstallAlways;
  // Ab jetzt löst Base beim Abmelden eines Moduls alles, was es noch mit dessen Code hält.
  TAtlasModuleHost.OnModuleReleased := ReleaseModuleCallbacks;
  RegisterFeatures;
  TAtlasIdeExperimental.ApplySettings;
  InstallSettings;
  CountRegistration;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Settings, AfterStart);
end;

/// <summary>Zuerst: Hauptthread, experimentelle Funktionen, Haken der Sicherung,
/// Einstellungen, Startanteile und abgesicherter Start (#722: Startmarke löschen, Absturzzähler zurück).</summary>
procedure StopFoundation(var ATeardown: TAtlasTeardown);
begin
  // Vor allem anderen: Was jetzt noch wartet oder während des Abbaus eingereiht wird, liefe nach dem Entladen
  // in nicht mehr geladenem Code. Queue im Hauptthread läuft weiter sofort.
  ATeardown.Step('MainThread', TAtlasMainThread.Stop);
  // Zentrale und Statusfeld werden gleich abgebaut; ein Modul, das danach geht, findet nichts mehr zu lösen.
  TAtlasModuleHost.OnModuleReleased := nil;
  ATeardown.Step('Experimental', TAtlasIdeExperimental.Stop);
  TAtlasGuard.OnWarning := nil;
  TAtlasGuard.OnTripped := nil;
  TAtlasGuard.OnFailure := nil;
  TAtlasCommandScope.OnFailed := nil;
  TAtlasGuard.RotatingLog.OnError := nil;
  DetachSettings;
  // Entladen vor der freien Nachrichtenschleife: Die Startanteile hängen noch an Aktionen und Teilen.
  ATeardown.Step('StartTimes', EndStartTimes);
  ATeardown.Step('SafeMode', StopSafeMode);
end;

/// <summary>Die IDE wird beendet (Abbau über die Wache am Hauptfenster oder nach Application.Terminate), statt
/// dass nur die Packages entfernt werden.</summary>
function IdeClosing: Boolean;
begin
  Result := Application.Terminated or (Application.MainForm = nil) or
    (csDestroying in Application.MainForm.ComponentState);
end;

/// <summary>Schalter der IDE zurückgeben, die Atlas abgeschaltet hat (#3379), wenn die IDE weiterläuft.</summary>
procedure ReleaseIdeSwitches;
begin
  TAtlasIdeStructureSwitch.Release(IdeClosing);
end;

/// <summary>Regel 5: zuerst alle Module stoppen und abmelden, dann den Host; bis zu ihrem Stopp dürfen
/// sie Sitzung und Protokoll von Base fragen.</summary>
procedure StopModules(var ATeardown: TAtlasTeardown);
var
  mFailures: TArray<string>;
begin
  ATeardown.Step('ModuleHosting', DetachModuleHosting);
  // Ein var-Parameter lässt sich nicht einfangen: Fehler der Module erst sammeln, dann übernehmen.
  mFailures := nil;
  ATeardown.Step('Modules',
    procedure
    begin
      if AtlasModuleRegistryInstance <> nil then
      begin
        mFailures := AtlasModuleRegistryInstance.ShutDown;
      end;
    end);
  ATeardown.AddFailures(mFailures);
  ATeardown.Step('Host', UninstallHost);
end;

/// <summary>Rückwärts zur Startreihenfolge: die Teile der Feature-Tabelle, dann was immer läuft.
/// Alles vor dem Statusfeld: Diagnosemodus, Einrichtung, Update-Prüfung und Willkommensseite haben Zeilen in
/// dessen Registry (#479, #625, #754); die Benachrichtigungen halten Aktionen mit Code des Plugins (#601).</summary>
procedure StopParts(var ATeardown: TAtlasTeardown);
begin
  ATeardown.AddFailures(StopFeatures);
  ATeardown.Step('IdeSwitches', ReleaseIdeSwitches);
  ATeardown.Step('QuickToggles', StopQuickToggles);
  ATeardown.Step('SettingsTransfer', TAtlasIdeSettingsTransfer.Release);
  ATeardown.Step('Notifications', StopNotifications);
  ATeardown.Step('StatusField', UnregisterStatusField);
  ATeardown.Step('Options', UnregisterOptions);
  ATeardown.Step('History', TAtlasIdeHistory.Release);
  ATeardown.Step('PluginSettings', RevokeIdeAdapters);
  ATeardown.Step('Symbol', UnregisterSymbol);
  ATeardown.Step('Settings', TAtlasIdeSettings.Release);
end;

/// <summary>Zuletzt: Hintergrund-Threads, Feature-Tabelle, Stacktraces und was noch an der IDE hängt (#1233);
/// Ergebnis: ob alle Hintergrund-Threads beendet sind, auch die überfälligen.</summary>
function StopRest(var ATeardown: TAtlasTeardown): Boolean;
var
  mSettled: Boolean;
begin
  mSettled := False;
  // Nach allen Quellen, vor dem Warten auf überfällige Threads: Der Schreiber darf sein letztes Ereignis noch
  // schreiben.
  ATeardown.Step('Stability', StopStability);
  // Arbeiter, die nicht in der Zeit enden, gehen an TAtlasOverdueThreads; der nächste Schritt wartet auf sie.
  ATeardown.Step('Threads',
    procedure
    begin
      TAtlasTimeLimit.StopAll(TAtlasShutdown.cStopMs);
    end);
  // Überfällige Threads mit dem Code von Base (Zeitlimit-Arbeiter, Update-Prüfung, Thread-Listen): Festhalten
  // wirkt nur hier, vor FreeLibrary, und vor dem Abbau von TAtlasOverdueThreads in der Finalisierung. Läuft
  // danach noch einer, hält TAtlasUnloadSafety Base im Speicher.
  ATeardown.Step('OverdueThreads',
    procedure
    begin
      mSettled := TAtlasOverdueThreads.SettleBeforeUnload(HInstance);
    end);
  ATeardown.Step('Features', FreeFeatures);
  ATeardown.Step('StackCapture', TAtlasIdeStackCapture.Uninstall);
  ATeardown.Step('Leftovers', FreeLeftovers);
  Result := mSettled;
end;

/// <summary>Abbau in der Finalisierung. Jeder Schritt für sich (#886): Eine Ausnahme, etwa beim Entladen mitten im
/// Gruppen-Build, ließ früher alle folgenden Schritte aus; Notifier, Fenster-Hooks und Threads der alten Instanz
/// blieben angemeldet, und die IDE stürzte beim Beenden in nicht mehr geladenem Code ab. Die Zeile „Atlas
/// entladen“ steht immer im Protokoll, mit den fehlgeschlagenen Schritten (nur Name und Ausnahmeklasse).</summary>
procedure Unregister;
var
  mStartedAt: UInt64;
  mStopped: Boolean;
  mTeardown: TAtlasTeardown;
begin
  if Unregistered then
  begin
    Exit;
  end;
  Unregistered := True;
  mStartedAt := TThread.GetTickCount64;
  mStopped := False;
  mTeardown := TAtlasTeardown.Create;
  try
    // Zuerst das gemeinsame Abbruchsignal: Jeder Hintergrund-Thread hört auf zu warten (#493).
    TAtlasShutdown.Signal;
    StopFoundation(mTeardown);
    StopModules(mTeardown);
    StopParts(mTeardown);
    mStopped := StopRest(mTeardown);
  finally
    TAtlasGuard.Log(Format('Atlas entladen in %d ms; Hintergrund-Threads beendet: %s; Fehler beim Abbau: %s',
      [TThread.GetTickCount64 - mStartedAt, BoolToStr(mStopped, True), mTeardown.Summary]));
  end;
end;

var
  ExitWatch: TAtlasExitWatch;

procedure WatchIdeExit;
begin
  if (ExitWatch = nil) and (Application.MainForm <> nil) then
  begin
    ExitWatch := TAtlasExitWatch.Create(Application.MainForm, Unregister);
  end;
end;

initialization
  // Meldungen über TAtlasIdeHost gehen ab hier in die Meldungsansicht der IDE.
  InstallHostIde;
  // Vor dem ersten Lesen der Einstellungen: der Speicher in der Registry und die übrigen Adapter der IDE.
  InstallIdeAdapters;
  TAtlasModuleHost.ConnectRegistry;

finalization
  Unregister;
  FreeAndNil(ExitWatch);
  UninstallHostIde;

end.
