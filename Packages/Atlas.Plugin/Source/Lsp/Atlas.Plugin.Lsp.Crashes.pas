/// <summary>Ende des Serverprozesses ohne Windows und Open Tools API: Ursache als Text, Protokollzeile und Anhalten
/// nach Abstürzen.</summary>
/// <remarks>
/// Ende des Serverprozesses, ohne Windows und Open Tools API:
/// - TAtlasServerExits.Describe macht aus dem Exit-Code einen Text wie
///   „Stapelüberlauf (0xC00000FD)“. Bisher ging verloren, ob der Server sauber
///   endete oder an einem Stapelüberlauf oder einer Zugriffsverletzung starb;
///   genau das hielt die Suche nach #1094 lange auf.
/// - TAtlasServerExits.Line ist die Zeile für atlas.log: Ursache, Laufzeit,
///   letzte Anfrage, beim Ende noch offene Anfragen und Zeilen auf stderr.
/// - stderr des Servers geht nach server-stderr.log im Protokollordner statt
///   nach NUL (StderrFileName); ab cStderrMaxBytes beim Start nach
///   server-stderr.1.log verschoben.
/// - TAtlasServerCrashes: Endet der Server zweimal mit demselben Code innerhalb
///   von cWindowMinutes, startet Atlas ihn nicht mehr still neu, sondern hält an
///   und bietet Neustart und Fehlerbericht an. Ein Neustart von Hand (Reset)
///   hebt das auf. Threadsicher: Crashed läuft im Lese-Thread der Sitzung.
/// </remarks>
unit Atlas.Plugin.Lsp.Crashes;

interface

uses
  System.SysUtils,
  System.SyncObjs;

type
  TAtlasServerExits = class
  public const
    cStderrName = 'server-stderr.log';
    cStderrOldName = 'server-stderr.1.log';
    /// <summary>Ab dieser Größe wird die Datei beim Start beiseitegelegt.</summary>
    cStderrMaxBytes = 1024 * 1024;
    /// <summary>STILL_ACTIVE: Der Prozess lief beim Ende der Verbindung noch; der Code ist unbekannt.</summary>
    cUnknown = 259;
  public
    /// <summary>Ursache zum Exit-Code, z. B. „Stapelüberlauf (0xC00000FD)“ oder „Code 3“.</summary>
    class function Describe(ACode: Cardinal): string; static;
    /// <summary>„12 s“, „3 min 5 s“, „2 h 14 min“.</summary>
    class function Runtime(AMs: Int64): string; static;
    /// <summary>Protokollzeile zum Ende des Servers; ohne Pfade und ohne Quelltext.</summary>
    class function Line(ACode: Cardinal; ARuntimeMs: Int64; const ALastMethod: string;
      const AOpenMethods: TArray<string>; AErrorLines: Integer): string; static;
    /// <summary>Pfad von server-stderr.log im Ordner AFolder.</summary>
    class function StderrFileName(const AFolder: string): string; static;
    /// <summary>Pfad der vorigen stderr-Datei server-stderr.1.log im Ordner AFolder.</summary>
    class function StderrOldFileName(const AFolder: string): string; static;
  end;

  TAtlasServerCrashes = class
  public const
    cWindowMinutes = 10;
  private
    FLock: TCriticalSection;
    FClock: TFunc<TDateTime>;
    FHas: Boolean;
    FLastCode: Cardinal;
    FLastAt: TDateTime;
    FHeld: Boolean;
  public
    /// <summary>AClock nil: Now.</summary>
    constructor Create(const AClock: TFunc<TDateTime>);
    destructor Destroy; override;
    /// <summary>Der Server endete von selbst mit ACode. True: wie bisher neu starten; False: zweimal derselbe
    /// Code innerhalb von cWindowMinutes, Atlas hält an (Held).</summary>
    function Crashed(ACode: Cardinal): Boolean;
    /// <summary>Neustart von Hand: wieder automatisch starten, Zählung von vorn.</summary>
    procedure Reset;
    /// <summary>Hält Atlas an, weil der Server zweimal mit demselben Code abstürzte?</summary>
    function Held: Boolean;
    /// <summary>Code des letzten Absturzes; False ohne.</summary>
    function LastCode(out ACode: Cardinal): Boolean;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TCrashesText = (Exception0x8X, WithoutErrorCode0, Code1UnhandledExceptionOr, RuntimeError217UnhandledException,
    ExitCodeUnknownProcessWas, CodeNumber, UnderOneSecond, ServerEnded, LastRequest, OpenRequests, StderrLines,
    NothingOnStderr);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCrashesText] of TAtlasUiText = (
    (De: 'Ausnahme 0x%.8X'; En: 'Exception 0x%.8X'),
    (De: 'ohne Fehler (Code 0)'; En: 'without error (code 0)'),
    (De: 'Code 1 (unbehandelte Ausnahme oder von außen beendet)';
     En: 'code 1 (unhandled exception or terminated from outside)'),
    (De: 'Laufzeitfehler 217 (unbehandelte Ausnahme)'; En: 'runtime error 217 (unhandled exception)'),
    (De: 'Exit-Code unbekannt (Prozess lief beim Ende der Verbindung noch)';
     En: 'exit code unknown (process was still running when the connection ended)'),
    (De: 'Code %d'; En: 'code %d'),
    (De: 'unter 1 s'; En: 'under 1 s'),
    (De: 'Server beendet: %s nach %s'; En: 'Server ended: %s after %s'),
    (De: '; letzte Anfrage %s'; En: '; last request %s'),
    (De: '; offen: %s'; En: '; open: %s'),
    (De: '; %d Zeilen auf stderr (%s)'; En: '; %d lines on stderr (%s)'),
    (De: '; nichts auf stderr'; En: '; nothing on stderr'));

{ TAtlasServerExits }

const
  // Bekannte Codes mit Namen; Describe nennt sie mit dem Code in Hex.
  cNamedExitCodes: array[0..13] of Cardinal = ($0EEDFADE, $40010004, $C0000005, $C0000017, $C000001D, $C0000094,
    $C0000096, $C00000FD, $C000013A, $C0000135, $C0000142, $C0000374, $C0000409, $C0000420);
  cNamedExitTexts: array[0..13] of TAtlasUiText = (
    (De: 'unbehandelte Delphi-Ausnahme'; En: 'unhandled Delphi exception'),
    (De: 'von außen beendet (Abmelden oder Debugger)'; En: 'terminated from outside (logoff or debugger)'),
    (De: 'Zugriffsverletzung'; En: 'access violation'),
    (De: 'zu wenig Speicher'; En: 'out of memory'),
    (De: 'unzulässiger Befehl'; En: 'illegal instruction'),
    (De: 'Ganzzahl-Division durch null'; En: 'integer division by zero'),
    (De: 'privilegierter Befehl'; En: 'privileged instruction'),
    (De: 'Stapelüberlauf'; En: 'stack overflow'),
    (De: 'mit Strg+C abgebrochen'; En: 'cancelled with Ctrl+C'),
    (De: 'DLL nicht gefunden'; En: 'DLL not found'),
    (De: 'DLL-Initialisierung fehlgeschlagen'; En: 'DLL initialization failed'),
    (De: 'Heap beschädigt'; En: 'heap corrupted'),
    (De: 'Sicherheitsabbruch (Stackpuffer-Überlauf oder Fast-Fail)';
     En: 'security abort (stack buffer overrun or fast fail)'),
    (De: 'Assertion fehlgeschlagen'; En: 'assertion failed'));

/// <summary>Name eines bekannten Codes aus cNamedExitCodes; False für andere.</summary>
function NamedExitText(ACode: Cardinal; out AText: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := Low(cNamedExitCodes) to High(cNamedExitCodes) do
  begin
    if cNamedExitCodes[mIndex] = ACode then
    begin
      AText := cNamedExitTexts[mIndex].Text;
      Exit(True);
    end;
  end;
  AText := '';
  Result := False;
end;

const
  // Name mit Code in Hex.
  cNamedCodeFormat = '%s (0x%.8X)';
  // Ab hier ist das Fehlerbit eines NTSTATUS gesetzt: Ausnahme statt Exit-Code.
  cFirstExceptionCode = $80000000;
  // Delphi beendet mit Laufzeitfehler 217 nach einer unbehandelten Ausnahme.
  cRuntimeErrorExit = 217;
  cSecondsFormat = '%d s';
  cMinutesFormat = '%d min %d s';
  cHoursFormat = '%d h %d min';

/// <summary>Beschreibung eines Codes ohne eigenen Text: Name mit Hex-Code, sonst Ausnahme oder Zahl.</summary>
function DescribeNamedExit(ACode: Cardinal): string;
var
  mName: string;
begin
  if NamedExitText(ACode, mName) then
  begin
    Result := Format(cNamedCodeFormat, [mName, ACode]);
  end
  else if ACode >= cFirstExceptionCode then
  begin
    Result := cTexts[TCrashesText.Exception0x8X].Fmt([ACode]);
  end
  else
  begin
    Result := cTexts[TCrashesText.CodeNumber].Fmt([ACode]);
  end;
end;

{ TAtlasServerExits }

class function TAtlasServerExits.Describe(ACode: Cardinal): string;
begin
  case ACode of
    0:
      Result := cTexts[TCrashesText.WithoutErrorCode0].Text;
    1:
      Result := cTexts[TCrashesText.Code1UnhandledExceptionOr].Text;
    cRuntimeErrorExit:
      Result := cTexts[TCrashesText.RuntimeError217UnhandledException].Text;
    cUnknown:
      Result := cTexts[TCrashesText.ExitCodeUnknownProcessWas].Text;
  else
    Result := DescribeNamedExit(ACode);
  end;
end;

class function TAtlasServerExits.Runtime(AMs: Int64): string;
var
  mSeconds: Int64;
begin
  if AMs < MSecsPerSec then
  begin
    Exit(cTexts[TCrashesText.UnderOneSecond].Text);
  end;
  mSeconds := AMs div MSecsPerSec;
  if mSeconds < SecsPerMin then
  begin
    Exit(Format(cSecondsFormat, [mSeconds]));
  end;
  if mSeconds < SecsPerHour then
  begin
    Exit(Format(cMinutesFormat, [mSeconds div SecsPerMin, mSeconds mod SecsPerMin]));
  end;
  Result := Format(cHoursFormat, [mSeconds div SecsPerHour, (mSeconds mod SecsPerHour) div SecsPerMin]);
end;

class function TAtlasServerExits.Line(ACode: Cardinal; ARuntimeMs: Int64; const ALastMethod: string;
  const AOpenMethods: TArray<string>; AErrorLines: Integer): string;
begin
  Result := cTexts[TCrashesText.ServerEnded].Fmt([Describe(ACode), Runtime(ARuntimeMs)]);
  if ALastMethod <> '' then
  begin
    Result := Result + cTexts[TCrashesText.LastRequest].Fmt([ALastMethod]);
  end;
  if Length(AOpenMethods) > 0 then
  begin
    Result := Result + cTexts[TCrashesText.OpenRequests].Fmt([string.Join(', ', AOpenMethods)]);
  end;
  if AErrorLines > 0 then
  begin
    Result := Result + cTexts[TCrashesText.StderrLines].Fmt([AErrorLines, cStderrName]);
  end
  else
  begin
    Result := Result + cTexts[TCrashesText.NothingOnStderr].Text;
  end;
end;

class function TAtlasServerExits.StderrFileName(const AFolder: string): string;
begin
  Result := TPath.Combine(AFolder, cStderrName);
end;

class function TAtlasServerExits.StderrOldFileName(const AFolder: string): string;
begin
  Result := TPath.Combine(AFolder, cStderrOldName);
end;

{ TAtlasServerCrashes }

constructor TAtlasServerCrashes.Create(const AClock: TFunc<TDateTime>);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FClock := AClock;
  if not Assigned(FClock) then
  begin
    FClock :=
      function: TDateTime
      begin
        Result := Now;
      end;
  end;
end;

destructor TAtlasServerCrashes.Destroy;
begin
  FLock.Free;
  inherited;
end;

function TAtlasServerCrashes.Crashed(ACode: Cardinal): Boolean;
var
  mTime: TDateTime;
begin
  FLock.Enter;
  try
    mTime := FClock();
    Result := not (FHas and (FLastCode = ACode) and (MinutesBetween(mTime, FLastAt) < cWindowMinutes));
    FHas := True;
    FLastCode := ACode;
    FLastAt := mTime;
    if not Result then
    begin
      FHeld := True;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasServerCrashes.Reset;
begin
  FLock.Enter;
  try
    FHas := False;
    FHeld := False;
  finally
    FLock.Leave;
  end;
end;

function TAtlasServerCrashes.Held: Boolean;
begin
  FLock.Enter;
  try
    Result := FHeld;
  finally
    FLock.Leave;
  end;
end;

function TAtlasServerCrashes.LastCode(out ACode: Cardinal): Boolean;
begin
  FLock.Enter;
  try
    Result := FHas;
    ACode := FLastCode;
  finally
    FLock.Leave;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Lsp.Crashes', cTexts);
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Lsp.Crashes (cNamedExitTexts)', cNamedExitTexts);

end.
