/// <summary>Hänger-Sicherung je Funktion (#4009) in der Kompositionswurzel: anlegen, füttern, einstellen, abbauen.
/// </summary>
/// <remarks>
/// Hänger-Sicherung (#4009): Der Einfrier-Wächter (Background) reicht jeden beendeten Hänger herein; die Bremsen der
/// Funktionen kommen aus der Registry (IAtlasThrottle). Jede Bremsung und jede Abschaltung geht in die
/// Benachrichtigungszentrale und ins Stabilitätsbuch (#4016), eine Abschaltung auch als Zeile in die Meldungsansicht.
/// Lebt mit dem Wächter; vorher und nachher tun die Aufrufe nichts. Beim Abbau und mit ausgeschalteter Einstellung
/// laufen alle Funktionen wieder im normalen Takt.</remarks>
unit Atlas.IDE.Base.Shell.Composition.HangGuard;

interface

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Hangs;

/// <summary>Sicherung anlegen; Hauptthread.</summary>
procedure StartHangGuard;
/// <summary>Alle Bremsen lösen und die Sicherung freigeben; Hauptthread.</summary>
procedure StopHangGuard;
/// <summary>diagnostics.hangGuard ausgeschaltet: Zählung und Bremsen zurücknehmen; Hauptthread.</summary>
procedure ApplyHangGuardSettings;
/// <summary>Beendeter Hänger AHang mit seinem Bericht AReport; Hauptthread.</summary>
procedure GuardHang(const AHang: TAtlasHang; const AReport: string);
/// <summary>Bremse und Zählung von AFeature zurücknehmen; ohne Sicherung nichts. Hauptthread; ohne const, damit sie zu
/// TProc&lt;TAtlasFeature&gt; passt.</summary>
procedure ReleaseFeature(AFeature: TAtlasFeature);
/// <summary>Funktionen, deren Takt die Sicherung verlängert hat; ohne Sicherung keine. Hauptthread.</summary>
function BrakedFeatures: TAtlasFeatures;

implementation

uses
  Vcl.Clipbrd,
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Base.Core.Diagnostics.HangGuard,
  Atlas.IDE.Base.Core.Diagnostics.HangGuardNotice,
  Atlas.IDE.Base.Core.Diagnostics.HangGuardTexts,
  Atlas.IDE.Base.Core.Diagnostics.HangVerdict,
  Atlas.IDE.Base.Core.Diagnostics.Throttle,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.IDE.Base.Settings.Hosting.Options,
  Atlas.IDE.Base.Shell.Composition.Stability;

var
  // Lebt mit dem Einfrier-Wächter; nil ohne ihn.
  GuardInstance: TAtlasHangGuard;
  // Hört auf neue Bremsen, solange die Sicherung lebt.
  ThrottleWatch: IAtlasRegistration;

procedure ReleaseFeature(AFeature: TAtlasFeature);
begin
  if GuardInstance <> nil then
  begin
    GuardInstance.Release(AFeature);
  end;
end;

function BrakedFeatures: TAtlasFeatures;
begin
  Result := [];
  if GuardInstance <> nil then
  begin
    Result := GuardInstance.Braked;
  end;
end;

/// <summary>Knöpfe der Benachrichtigungen.</summary>
function NoticeSteps: TAtlasHangGuardSteps;
begin
  Result.CopyText :=
    procedure(AText: string)
    begin
      Clipboard.AsText := AText;
    end;
  Result.NormalPace :=
    procedure(AFeature: TAtlasFeature)
    begin
      ReleaseFeature(AFeature);
      TAtlasGuard.Log(TAtlasGuard.FeatureName(AFeature)
        + ': aus der Benachrichtigung wieder im normalen Takt'); // german-ok: Protokollzeile
    end;
  Result.ShowThreshold :=
    procedure
    begin
      TAtlasOptionsRegistration.ShowSetting('DiagnosticsHangGuardThresholdMs');
    end;
  Result.SwitchOn :=
    procedure(AFeature: TAtlasFeature)
    begin
      ReleaseFeature(AFeature);
      TAtlasGuard.Enable(AFeature);
      TAtlasGuard.Log(TAtlasGuard.FeatureName(AFeature)
        + ': aus der Benachrichtigung wieder eingeschaltet'); // german-ok: Protokollzeile
    end;
end;

/// <summary>Folge eines gezählten Hängers melden: Benachrichtigung, Stabilitätsbuch, Meldungsansicht.</summary>
procedure HangJudged(const AVerdict: TAtlasHangVerdict);
begin
  if AVerdict.Stage = TAtlasHangStage.Counted then
  begin
    Exit;
  end;
  RecordHangStage(AVerdict);
  TAtlasHangGuardNotice.Show(TAtlasNotificationCenter.Default, AVerdict,
    PluginSettings.Current.DiagnosticsHangGuardThresholdMs, NoticeSteps);
  if AVerdict.Stage = TAtlasHangStage.SwitchedOff then
  begin
    TAtlasIdeHost.Message(TAtlasHangGuardTexts.Title(AVerdict));
  end;
end;

/// <summary>Einstellungen, Bremsen und Meldungen dieser IDE.</summary>
function GuardHost: TAtlasHangGuardHost;
begin
  Result.Enabled :=
    function: Boolean
    begin
      Result := PluginSettings.Current.DiagnosticsHangGuard;
    end;
  Result.ThresholdMs :=
    function: Integer
    begin
      Result := PluginSettings.Current.DiagnosticsHangGuardThresholdMs;
    end;
  Result.Throttle :=
    function(AFeature: TAtlasFeature): IAtlasThrottle
    begin
      Result := TAtlasTickThrottle.Find(AtlasModuleRegistry, AFeature);
    end;
  Result.Judged := HangJudged;
end;

/// <summary>Ein Modul stellt seine Bremse (wieder) bereit: gebremste Funktionen bleiben gebremst (#4345).</summary>
procedure ThrottlesChanged(const AChange: TAtlasRegistryChange);
begin
  if (GuardInstance <> nil) and (AChange.Kind = rcProvided) and IsEqualGUID(AChange.IID, IAtlasThrottle) then
  begin
    GuardInstance.Reapply;
  end;
end;

procedure StartHangGuard;
begin
  if GuardInstance = nil then
  begin
    GuardInstance := TAtlasHangGuard.Create(GuardHost);
    ThrottleWatch := TAtlasRegistryWatch.Subscribe(AtlasModuleRegistry, ThrottlesChanged);
  end;
end;

procedure StopHangGuard;
begin
  if ThrottleWatch <> nil then
  begin
    ThrottleWatch.Revoke;
  end;
  ThrottleWatch := nil;
  if GuardInstance <> nil then
  begin
    GuardInstance.ReleaseAll;
  end;
  FreeAndNil(GuardInstance);
end;

procedure ApplyHangGuardSettings;
begin
  if (GuardInstance <> nil) and not PluginSettings.Current.DiagnosticsHangGuard then
  begin
    GuardInstance.ReleaseAll;
  end;
end;

procedure GuardHang(const AHang: TAtlasHang; const AReport: string);
begin
  if GuardInstance <> nil then
  begin
    GuardInstance.Hang(AHang, AReport);
  end;
end;

end.
