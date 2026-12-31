/// <summary>Wann der Controller die offene Datei prüfen lässt (problems.update, problems.liveDelayMs), ohne VCL und
/// OTA.</summary>
/// <remarks>
/// Wann der Controller die offene Datei prüfen lässt (problems.update,
/// problems.liveDelayMs), ohne VCL und Open Tools API:
/// - live: beim Tippen, sobald seit der letzten Änderung die Verzögerung
///   (problems.liveDelayMs, 100 bis 10000 ms) vergangen ist.
/// - save: erst, wenn der Puffer wieder ungeändert ist (nach dem Speichern).
/// - manual: nur auf Anforderung (Befehl „Datei jetzt prüfen“, Knopf im
///   Fenster „Atlas-Prüfung“, Klick auf die Live-Prüfung der Statusleiste);
///   eine ungeändert geöffnete Datei wird einmal geprüft, damit sie nicht leer
///   bleibt.
/// Eine Anforderung (TAtlasProblemsCheckRequests) gilt in jeder Art sofort. Die Bitte des Servers um neues
/// Holen (workspace/diagnostic/refresh) entscheidet TAtlasProblemsFlow selbst.
/// Angeforderte Dateien (RequestFiles, „Mit Atlas prüfen“ in der Projektverwaltung, #1817) holt TAtlasProblemsFlow
/// im nächsten Takt, auch ungeöffnete.
/// Die Werte der Einstellungen stehen in Atlas.Plugin.Settings.ProblemsUpdate.
/// </remarks>
unit Atlas.Plugin.Problems.Refresh;

interface

uses
  Atlas.Plugin.Settings.ProblemsUpdate;

type
  /// <summary>Stand der offenen Datei für die Entscheidung, ob jetzt geprüft wird.</summary>
  TAtlasProblemsRefreshState = record
    /// <summary>Der Text weicht vom zuletzt geprüften ab (oder die Datei wurde noch nie geprüft).</summary>
    Changed: Boolean;
    /// <summary>Die Datei wurde in dieser Sitzung schon einmal geprüft.</summary>
    CheckedBefore: Boolean;
    /// <summary>Der Puffer hat ungespeicherte Änderungen.</summary>
    Modified: Boolean;
    /// <summary>Zeit seit der letzten Änderung des Puffers in ms.</summary>
    QuietMs: Cardinal;
    /// <summary>Eine Prüfung wurde angefordert.</summary>
    Requested: Boolean;
  end;

  TAtlasProblemsRefresh = record
  public const
    /// <summary>Takt, in dem der Controller den Editor liest, höchstens so lang (ms).</summary>
    cMaxTickMs = 250;
  public
    /// <summary>Takt des Controllers zur Verzögerung: höchstens 250 ms, sonst die Verzögerung selbst.</summary>
    class function TickMs(ADelayMs: Integer): Integer; static;
    /// <summary>Jetzt prüfen? ADelayMs gilt für live und save.</summary>
    class function Due(AMode: TAtlasProblemsUpdate; const AState: TAtlasProblemsRefreshState;
      ADelayMs: Integer): Boolean; static;
  end;

  /// <summary>Angeforderte Prüfungen („Datei jetzt prüfen“, „Mit Atlas prüfen“); nur im Hauptthread. Gehören
  /// TAtlasProblemsFlow, der sie im nächsten Takt abholt.</summary>
  TAtlasProblemsCheckRequests = class
  private
    /// <summary>Siehe Pending.</summary>
    FPending: Boolean;
    /// <summary>Angeforderte Dateien, die noch keiner abgeholt hat.</summary>
    FFiles: TArray<string>;
  public
    /// <summary>Prüfung der offenen Datei anfordern.</summary>
    procedure Request;
    /// <summary>Anforderung der offenen Datei verwerfen; angeforderte Dateien bleiben.</summary>
    procedure Clear;
    /// <summary>Prüfung der Dateien AFiles anfordern, auch ungeöffneter („Mit Atlas prüfen“ in der
    /// Projektverwaltung, #1817); kommt zu noch nicht abgeholten hinzu, ohne Doppelte.</summary>
    procedure RequestFiles(const AFiles: TArray<string>);
    /// <summary>Angeforderte Dateien; setzt sie zurück.</summary>
    function TakeFiles: TArray<string>;
    /// <summary>Steht eine Anforderung der offenen Datei aus?</summary>
    property Pending: Boolean read FPending;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.PathKeys;

{ TAtlasProblemsRefresh }

class function TAtlasProblemsRefresh.TickMs(ADelayMs: Integer): Integer;
begin
  Result := Min(cMaxTickMs, TAtlasProblemsUpdateSetting.ClampDelay(ADelayMs));
end;

class function TAtlasProblemsRefresh.Due(AMode: TAtlasProblemsUpdate; const AState: TAtlasProblemsRefreshState;
  ADelayMs: Integer): Boolean;
var
  mQuiet: Boolean;
begin
  if AState.Requested then
  begin
    Exit(True);
  end;
  if not AState.Changed then
  begin
    Exit(False);
  end;
  mQuiet := AState.QuietMs >= Cardinal(TAtlasProblemsUpdateSetting.ClampDelay(ADelayMs));
  case AMode of
    TAtlasProblemsUpdate.Save:
      Result := mQuiet and not AState.Modified;
    TAtlasProblemsUpdate.Manual:
      Result := not AState.CheckedBefore and not AState.Modified;
  else
    Result := mQuiet;
  end;
end;

{ TAtlasProblemsCheckRequests }

procedure TAtlasProblemsCheckRequests.Request;
begin
  FPending := True;
end;

procedure TAtlasProblemsCheckRequests.Clear;
begin
  FPending := False;
end;

procedure TAtlasProblemsCheckRequests.RequestFiles(const AFiles: TArray<string>);
var
  mFile, mHeld: string;
  mKnown: Boolean;
begin
  for mFile in AFiles do
  begin
    mKnown := mFile = '';
    for mHeld in FFiles do
    begin
      mKnown := mKnown or TPathKeys.Same(mHeld, mFile);
    end;
    if not mKnown then
    begin
      FFiles := FFiles + [mFile];
    end;
  end;
end;

function TAtlasProblemsCheckRequests.TakeFiles: TArray<string>;
begin
  Result := FFiles;
  FFiles := nil;
end;

end.
