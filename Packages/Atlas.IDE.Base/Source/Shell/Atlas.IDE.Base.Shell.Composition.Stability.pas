/// <summary>Stabilitätsbuch (#4016) in der Kompositionswurzel: Schreiber anlegen, einstellen, seine sechs Quellen
/// anschließen und abbauen.</summary>
/// <remarks>
/// Stabilitätsbuch (#4016): legt den Schreiber (TAtlasStabilityRecorder) mit Datei, Versionen, Uhr und Protokoll der
/// IDE an, überträgt diagnostics.stabilityLog und diagnostics.stabilityDays und nimmt die Meldungen der Quellen an:
/// abgesicherter Start (Startup), Einfrier-Wächter (Background), Hänger-Sicherung (HangGuard), Sicherung (Wurzel),
/// Ende des Servers (Session) und Compilermeldungen (Build). Vor StartStability und nach StopStability tun die
/// Meldungen nichts. Abgebaut wird erst nach allen Quellen und vor dem Warten auf überfällige Threads. Was der
/// Selbsttest an Störungen auslöst (#4013), kommt nicht ins Buch: Es sagt nichts über die Stabilität beim
/// Benutzer.</remarks>
unit Atlas.IDE.Base.Shell.Composition.Stability;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.IDE.Base.Core.Diagnostics.HangVerdict,
  Atlas.IDE.Base.Core.Diagnostics.StabilityTab,
  Atlas.IDE.Base.Core.SafeMode;

/// <summary>Schreiber anlegen, Einstellungen übertragen und alte Ereignisse entfernen; Hauptthread, vor den Quellen.
/// </summary>
procedure StartStability;
/// <summary>diagnostics.stabilityLog und diagnostics.stabilityDays an den Schreiber; Hauptthread.</summary>
procedure ApplyStabilitySettings;
/// <summary>Wartende Ereignisse schreiben und den Schreiber freigeben; Hauptthread, nach allen Quellen.</summary>
procedure StopStability;
/// <summary>Buch lesen und leeren für den Reiter „Stabilität“; ohne Schreiber kommt keine Antwort.</summary>
function StabilityAccess: TAtlasStabilityAccess;
/// <summary>Abgestürzte frühere Sitzungen (#722), je Marke ein Ereignis.</summary>
procedure RecordCrashes(const ASessions: TArray<TAtlasSessionMarker>);
/// <summary>Hänger des Hauptthreads (#501) über der Schwelle AThresholdMs.</summary>
procedure RecordHang(const AHang: TAtlasHang; AThresholdMs: Integer);
/// <summary>Die Sicherung hat AFeature abgeschaltet (#493); AClassName = Klasse der Ausnahme. Aus jedem Thread.
/// </summary>
procedure RecordTrip(AFeature: TAtlasFeature; const AClassName: string);
/// <summary>Folge eines Hängers in der Hänger-Sicherung (#4009): eine Bremsung oder eine Abschaltung; nur gezählte
/// Hänger stehen schon über RecordHang im Buch. Hauptthread.</summary>
procedure RecordHangStage(const AVerdict: TAtlasHangVerdict);
/// <summary>Der Server endete von selbst mit der Ursache ACause. Aus jedem Thread; ohne const, damit sie zu
/// TProc&lt;string&gt; passt.</summary>
procedure RecordServerCrash(ACause: string);
/// <summary>Meldungen eines Compilerlaufs; nur ein interner Compilerfehler kommt ins Buch, mit dem belegten Adressraum
/// der IDE.</summary>
procedure RecordCompilerErrors(const AMessages: TArray<TAtlasCompilerMessage>);

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.TimeSpan,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Settings.Choices,
  Atlas.Plugin.Updates.Check,
  Atlas.Text.Stability.Book,
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.IDE.Base.Core.Diagnostics.HangGuardTexts,
  Atlas.IDE.Base.Core.Diagnostics.Stability,
  Atlas.Plugin.Memory.AddressSpace;

var
  // Schreiber des Stabilitätsbuchs; nil vor StartStability und nach StopStability.
  RecorderInstance: TAtlasStabilityRecorder;

/// <summary>Datei, Versionen, Uhr und Protokoll dieser IDE.</summary>
function RecorderHost: TAtlasStabilityHost;
begin
  Result := Default(TAtlasStabilityHost);
  Result.FileName := TStabilityBook.DefaultFile;
  Result.AtlasVersion := TAtlasPluginVersion.cVersion;
  Result.DelphiVersion := TAtlasSettingChoices.DelphiCaption(TAtlasUpdates.IdeVersion);
  Result.NowUtc :=
    function: TDateTime
    begin
      Result := TTimeZone.Local.ToUniversalTime(Now);
    end;
  Result.UtcOffset :=
    function: TDateTime
    begin
      Result := TTimeZone.Local.GetUtcOffset(Now).TotalDays;
    end;
  Result.Log :=
    procedure(AText: string)
    begin
      TAtlasGuard.Log(AText);
    end;
end;

/// <summary>Kommen Hänger, Abschaltungen und Serverenden gerade ins Buch? Nicht ohne Schreiber und nicht, solange der
/// Selbsttest Störungen auslöst. Aus jedem Thread.</summary>
function Records: Boolean;
begin
  Result := (RecorderInstance <> nil) and not TAtlasFaultPoints.Active;
end;

/// <summary>Belegter Adressraum der IDE in MB; 0, wenn die Abfrage scheitert.</summary>
function UsedAddressSpaceMb: Integer;
begin
  Result := Integer(TAtlasAddressSpace.Usage.UsedMb);
end;

procedure StartStability;
begin
  if RecorderInstance <> nil then
  begin
    Exit;
  end;
  RecorderInstance := TAtlasStabilityRecorder.Create(RecorderHost);
  ApplyStabilitySettings;
  RecorderInstance.Compact;
end;

procedure ApplyStabilitySettings;
begin
  if RecorderInstance <> nil then
  begin
    RecorderInstance.Days := PluginSettings.Current.DiagnosticsStabilityDays;
    RecorderInstance.Enabled := PluginSettings.Current.DiagnosticsStabilityLog;
  end;
end;

procedure StopStability;
begin
  FreeAndNil(RecorderInstance);
end;

function StabilityAccess: TAtlasStabilityAccess;
begin
  Result.Read :=
    procedure(AAnswer: TAtlasStabilityAnswer)
    begin
      if RecorderInstance <> nil then
      begin
        RecorderInstance.Read(AAnswer);
      end;
    end;
  Result.Clear :=
    procedure(AAnswer: TAtlasStabilityAnswer)
    begin
      if RecorderInstance <> nil then
      begin
        RecorderInstance.Clear(AAnswer);
      end;
    end;
  Result.Recording :=
    function: Boolean
    begin
      Result := PluginSettings.Current.DiagnosticsStabilityLog;
    end;
end;

procedure RecordCrashes(const ASessions: TArray<TAtlasSessionMarker>);
var
  mSession: TAtlasSessionMarker;
begin
  if RecorderInstance = nil then
  begin
    Exit;
  end;
  for mSession in ASessions do
  begin
    RecorderInstance.Crash(mSession);
  end;
end;

procedure RecordHang(const AHang: TAtlasHang; AThresholdMs: Integer);
begin
  if Records then
  begin
    RecorderInstance.Hang(AHang.DurationMs, AThresholdMs, AHang.Activity, AHang.AtlasFrame);
  end;
end;

procedure RecordTrip(AFeature: TAtlasFeature; const AClassName: string);
begin
  if Records then
  begin
    RecorderInstance.Trip(TAtlasGuard.FeatureName(AFeature), AClassName);
  end;
end;

procedure RecordHangStage(const AVerdict: TAtlasHangVerdict);
var
  mFeature: string;
begin
  if not Records then
  begin
    Exit;
  end;
  mFeature := TAtlasGuard.FeatureName(AVerdict.Feature);
  case AVerdict.Stage of
    // Nur gezählt: Das Buch hat den Hänger selbst schon.
    TAtlasHangStage.Counted: ;
    TAtlasHangStage.Braked:
      RecorderInstance.Brake(mFeature, TAtlasHangGuardTexts.Reason(AVerdict));
    TAtlasHangStage.SwitchedOff:
      RecorderInstance.Trip(mFeature, TAtlasHangGuardTexts.Reason(AVerdict));
  end;
end;

procedure RecordServerCrash(ACause: string);
begin
  if Records then
  begin
    RecorderInstance.ServerCrash(ACause);
  end;
end;

procedure RecordCompilerErrors(const AMessages: TArray<TAtlasCompilerMessage>);
var
  mAddressSpace: TFunc<Integer>;
begin
  if RecorderInstance <> nil then
  begin
    mAddressSpace := UsedAddressSpaceMb;
    RecorderInstance.Compiled(AMessages, mAddressSpace);
  end;
end;

end.
