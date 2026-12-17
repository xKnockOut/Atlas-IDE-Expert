/// <summary>Entscheidung über die Benachrichtigung „langer Build fertig“ außerhalb der IDE.</summary>
/// <remarks>
/// Entscheidung der Benachrichtigung „langer Build fertig“ (#535), ohne VCL und Open Tools API: Ein Build des
/// Benutzers, der länger als build.notifyAfterSeconds gedauert hat, meldet sein Ende außerhalb der IDE, wenn die IDE
/// beim Ende nicht im Vordergrund ist (blinkende Taskleiste, Windows-Benachrichtigung). Atlas' eigene
/// Hintergrundprüfungen (#548) lösen nie etwas aus; die Kompilierungen der Code Insight erreichen die Ereignisse
/// nicht. Schwelle 0 schaltet die Funktion ab.
/// </remarks>
unit Atlas.Plugin.Build.LongBuild;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract;

type
  TAtlasLongBuild = class
  public const
    /// <summary>Vorgabe von build.notifyAfterSeconds.</summary>
    cDefaultSeconds = 20;
    /// <summary>Obergrenze von build.notifyAfterSeconds (eine Stunde).</summary>
    cMaxSeconds = 3600;
  public
    /// <summary>Dauer des Builds in ms: die ganze Gruppe, sonst das Projekt; 0 = unbekannt.</summary>
    class function DurationMs(const AProject: TAtlasCompileProject): Int64; static;
    /// <summary>Soll das Ende von AProject gemeldet werden? AThresholdSeconds = 0 schaltet ab; bei AIdeForeground
    /// ist der Benutzer ohnehin dabei.</summary>
    class function ShouldAlert(const AProject: TAtlasCompileProject; AThresholdSeconds: Integer;
      AIdeForeground: Boolean): Boolean; static;
    /// <summary>Dauer als Text: „34 s“, „2 min 05 s“, „1 h 03 min“.</summary>
    class function FormatDuration(ADurationMs: Int64): string; static;
  end;

implementation

const
  cMsPerSecond = 1000;
  cSecondsPerMinute = 60;
  cSecondsPerHour = 3600;
  cHoursFormat = '%d h %.2d min';
  cMinutesFormat = '%d min %.2d s';
  cSecondsFormat = '%d s';

{ TAtlasLongBuild }

class function TAtlasLongBuild.DurationMs(const AProject: TAtlasCompileProject): Int64;
begin
  Result := AProject.GroupDurationMs;
  if Result <= 0 then
  begin
    Result := AProject.DurationMs;
  end;
  if Result < 0 then
  begin
    Result := 0;
  end;
end;

class function TAtlasLongBuild.ShouldAlert(const AProject: TAtlasCompileProject; AThresholdSeconds: Integer;
  AIdeForeground: Boolean): Boolean;
begin
  Result := (AThresholdSeconds > 0) and not AIdeForeground and not AProject.Background and
    (DurationMs(AProject) >= Int64(AThresholdSeconds) * cMsPerSecond);
end;

class function TAtlasLongBuild.FormatDuration(ADurationMs: Int64): string;
var
  mSeconds: Int64;
begin
  mSeconds := (ADurationMs + cMsPerSecond div 2) div cMsPerSecond;
  if mSeconds >= cSecondsPerHour then
  begin
    Result := Format(cHoursFormat, [mSeconds div cSecondsPerHour, (mSeconds mod cSecondsPerHour) div
      cSecondsPerMinute]);
  end
  else if mSeconds >= cSecondsPerMinute then
  begin
    Result := Format(cMinutesFormat, [mSeconds div cSecondsPerMinute, mSeconds mod cSecondsPerMinute]);
  end
  else
  begin
    Result := Format(cSecondsFormat, [mSeconds]);
  end;
end;

end.
