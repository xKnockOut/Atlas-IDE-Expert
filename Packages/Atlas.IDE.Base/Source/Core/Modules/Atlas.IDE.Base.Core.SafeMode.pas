/// <summary>Abgesicherter Start nach einem Absturz, ohne Windows und Open Tools API: Marken, Zustand und
/// Entscheidung.</summary>
/// <remarks>
/// Abgesicherter Start nach einem Absturz (#722), Teil ohne Windows und ohne
/// Open Tools API:
/// - Startmarke: Beim Laden schreibt Atlas je IDE-Prozess eine Marke „Sitzung
///   läuft“ (Prozess, Atlas-Version, Startzeit, aktive Funktionen, Fehler je
///   Feature aus #493) und löscht sie beim sauberen Beenden. Eine Marke, deren
///   Prozess nicht mehr läuft, heißt: Die Sitzung ist abgestürzt.
///   TAtlasSessionBeat frischt die Schreibzeit der Marke alle zwei Minuten auf;
///   sie ist nach einem Absturz das letzte Lebenszeichen der Sitzung (#4016).
/// - Zustand zwischen den Sitzungen: Anzahl der Abstürze hintereinander, Zeit
///   des letzten und Marke der abgestürzten Sitzung (für „Details“).
/// - Ein langsamer Start ist kein Absturz: Er schaltet beim
///   nächsten Start nichts ab. Atlas misst stattdessen seine Startanteile
///   (TAtlasStartTimes) und nennt sie, damit sich die Ursache beheben lässt.
/// - Entscheidung beim Start: Umschalt/Strg beim Laden, Kommandozeile
///   -AtlasSafeMode oder ATLAS_SAFE_MODE=1 → nur Einstellungsseite und
///   Statusfeld (Minimal); zwei Abstürze innerhalb von RepeatWindowMinutes →
///   abgesichert ohne Rückfrage; ein Absturz → abgesichert, bis die Rückfrage
///   beantwortet ist; sonst normal.
/// - Abgesichert heißt: alle Schnellschalter (#604) für diese Sitzung aus;
///   Suggest nennt, womit man beim Wiedereinschalten anfängt (zuletzt
///   geänderte Einstellungen, dann Funktionen mit Fehlern).
/// - Sitzungen ohne Marke: Ein Prozess mit ATLAS_NO_SESSION_MARKER=1 (z. B.
///   die Bau-IDE von Tools/Build-Ide.ps1, die abgewürgt werden darf) schreibt keine Marke,
///   wertet keine fremden aus und lässt den Zustand unberührt
///   (TAtlasSessionBook). Sonst zählte jede abgewürgte Bau-IDE als Absturz
///   und brachte die nächste echte Sitzung in Stufe Safe.</remarks>
unit Atlas.IDE.Base.Core.SafeMode;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  // TAtlasSafeLevel (Stufe des abgesicherten Starts) steht im Modulvertrag (#1455).
  Atlas.IDE.Base.Foundation.Modules;

type
{$SCOPEDENUMS ON}
  /// <summary>Warum nicht normal: nach einem Absturz (Rückfrage offen), nach wiederholtem Absturz, Taste beim
  /// Start, Kommandozeile bzw. Umgebungsvariable.</summary>
  TAtlasSafeReason = (None, Crash, RepeatedCrash, StartupKey, Forced);
  TAtlasStartupKey = (None, Shift, Ctrl);
{$SCOPEDENUMS OFF}

  TAtlasSessionMarker = record
    ProcessId: Cardinal;
    Version: string;
    /// <summary>IDE der Sitzung, z. B. „Delphi 13“ (#4016); '' in Marken älterer Fassungen.</summary>
    Delphi: string;
    /// <summary>UTC.</summary>
    StartedAt: TDateTime;
    /// <summary>Laden fertig (Nachrichtenschleife frei) und wie lange es gedauert hat.</summary>
    Loaded: Boolean;
    LoadMs: Int64;
    Level: TAtlasSafeLevel;
    /// <summary>Aktive Funktionen (Namen der eingeschalteten Schnellschalter).</summary>
    Features: TArray<string>;
    /// <summary>Fehler je Feature (#493) in dieser Sitzung.</summary>
    Failures: TArray<TPair<string, Integer>>;
    /// <summary>Feature des letzten Fehlers (#4016); '' ohne Fehler.</summary>
    LastFailure: string;
    /// <summary>Letztes Lebenszeichen der Sitzung (UTC): Schreibzeit der Marke, höchstens TAtlasSessionBeat.cIntervalMs
    /// vor dem Absturz. Setzt nur TAtlasSessionFiles.TakeCrashed, steht nicht im JSON; 0 = unbekannt.</summary>
    SeenAt: TDateTime;
    /// <summary>Marke für den Prozess AProcessId mit Version AVersion und Startzeit AStartedAt.</summary>
    class function Create(AProcessId: Cardinal; const AVersion: string; AStartedAt: TDateTime): TAtlasSessionMarker;
      static;
    /// <summary>Zählt einen Fehler des Features AFeature und merkt es als letztes.</summary>
    procedure AddFailure(const AFeature: string);
    /// <summary>Zahl der Fehler des Features AFeature; 0 ohne.</summary>
    function FailureCount(const AFeature: string): Integer;
    /// <summary>Marke als JSON-Text.</summary>
    function ToJson: string;
    /// <summary>False bei ungültigem Text.</summary>
    class function FromJson(const AText: string; out AMarker: TAtlasSessionMarker): Boolean; static;
  end;

  TAtlasSafeOptions = record
    AskAfterCrash: Boolean;
    AutoAfterRepeatedCrash: Boolean;
    StartupKey: TAtlasStartupKey;
    /// <summary>Optionen: nach Absturz fragen (AAsk), nach wiederholtem Absturz selbst entscheiden (AAuto), Starttaste
    /// AKey.</summary>
    class function Create(AAsk, AAuto: Boolean; AKey: TAtlasStartupKey): TAtlasSafeOptions; static;
  end;

  /// <summary>Was zwischen den Sitzungen bleibt.</summary>
  TAtlasSafeState = record
    /// <summary>Abstürze hintereinander; ein sauberes Ende setzt auf 0.</summary>
    CrashCount: Integer;
    /// <summary>UTC; 0 ohne.</summary>
    LastCrashAt: TDateTime;
    /// <summary>Marke der zuletzt abgestürzten Sitzung als JSON; '' ohne.</summary>
    CrashedMarker: string;
    /// <summary>Zustand als JSON-Text.</summary>
    function ToJson: string;
    /// <summary>Zustand aus dem JSON-Text AText; Vorgabe bei leerem oder ungültigem Text.</summary>
    class function FromJson(const AText: string): TAtlasSafeState; static;
  end;

  TAtlasSafeDecision = record
    Level: TAtlasSafeLevel;
    Reason: TAtlasSafeReason;
    /// <summary>Letzte Sitzung abgestürzt (ein langsamer Start zählt nicht).</summary>
    Crashed: Boolean;
    /// <summary>Rückfrage zeigen („Abgesichert starten“, „Normal starten“, „Details“).</summary>
    Ask: Boolean;
  end;

  TAtlasSafeMode = class
  public const
    /// <summary>Zwei Abstürze in dieser Zeit gelten als wiederholt.</summary>
    cRepeatWindowMinutes = 10;
    cEnvironmentName = 'ATLAS_SAFE_MODE';
    cSwitchName = 'AtlasSafeMode';
    /// <summary>Gesetzt ("1", "true", "yes"): Diese Sitzung führt kein Sitzungsbuch (TAtlasSessionBook).</summary>
    cNoMarkerEnvironmentName = 'ATLAS_NO_SESSION_MARKER';
  public
    /// <summary>Entscheidung beim Start und neuer Zustand. ACrashed: Marken früherer Sitzungen, deren Prozess
    /// nicht mehr läuft; AKeyDown: welche Taste beim Laden gedrückt ist; AForced: Kommandozeile bzw.
    /// Umgebungsvariable.</summary>
    class function Decide(var AState: TAtlasSafeState; const ACrashed: TArray<TAtlasSessionMarker>;
      ANow: TDateTime; const AOptions: TAtlasSafeOptions; AKeyDown: TAtlasStartupKey;
      AForced: Boolean): TAtlasSafeDecision; static;
    /// <summary>Sauberes Ende: keine Abstürze mehr in Folge.</summary>
    class procedure CleanExit(var AState: TAtlasSafeState); static;
    /// <summary>Umgebungsvariable ("1", "true", "yes") oder Kommandozeile -AtlasSafeMode bzw. /AtlasSafeMode.</summary>
    class function IsForced(const AEnvironment: string; const AArgs: TArray<string>): Boolean; static;
    /// <summary>Wert einer Schalter-Umgebungsvariable gesetzt: "1", "true" oder "yes" (ohne Rücksicht auf
    /// Groß-/Kleinschreibung und Leerraum).</summary>
    class function IsSwitchOn(const AEnvironment: string): Boolean; static;
    /// <summary>Taste aus safeMode.startupKey ("shift", "ctrl", "none").</summary>
    class function KeyOf(const AText: string): TAtlasStartupKey; static;
    /// <summary>Name der Starttaste AKey für die Einstellungen, etwa „ctrl“.</summary>
    class function KeyText(AKey: TAtlasStartupKey): string; static;
    /// <summary>Text der Details: Version, Start, Ladezeit, aktive Funktionen, Fehler je Feature.</summary>
    class function Details(const AMarker: TAtlasSessionMarker): TArray<string>; static;
    /// <summary>Zeilen des Plugin-Protokolls (Zeitstempel "yyyy-mm-dd hh:nn:ss.zzz" in Ortszeit) ab AFrom und vor
    /// ATo (0 = ohne Ende), höchstens die letzten AMax; Zeilen ohne Zeitstempel gehören zur vorigen.</summary>
    class function LogLinesBetween(const ALines: TArray<string>; AFrom, ATo: TDateTime;
      AMax: Integer): TArray<string>; static;
  end;

  /// <summary>Läuft der Prozess AProcessId noch und ist er nicht nach AStartedAt (UTC) gestartet (sonst hat ein
  /// neuer Prozess die Nummer übernommen)?</summary>
  TAtlasProcessAlive = reference to function(AProcessId: Cardinal; AStartedAt: TDateTime): Boolean;

  /// <summary>Dateien des abgesicherten Starts in AFolder (in der IDE %LOCALAPPDATA%\Atlas\Session): je Prozess
  /// session-&lt;pid&gt;.json und der Zustand safemode.json. Geschrieben wird über eine temporäre Datei, damit
  /// ein Absturz mitten im Schreiben keine halbe Marke hinterlässt.</summary>
  TAtlasSessionFiles = class
  public
    /// <summary>Datei der Marke des Prozesses AProcessId im Ordner AFolder.</summary>
    class function MarkerFile(const AFolder: string; AProcessId: Cardinal): string; static;
    /// <summary>Datei des Zustands im Ordner AFolder.</summary>
    class function StateFile(const AFolder: string): string; static;
    /// <summary>Schreibt die Marke AMarker in den Ordner AFolder.</summary>
    class procedure WriteMarker(const AFolder: string; const AMarker: TAtlasSessionMarker); static;
    /// <summary>Löscht die Marke des Prozesses AProcessId, falls da.</summary>
    class procedure DeleteMarker(const AFolder: string; AProcessId: Cardinal); static;
    /// <summary>Marken früherer Sitzungen, deren Prozess nicht mehr läuft, mit SeenAt; ihre Dateien werden gelöscht.
    /// Die eigene Marke (AOwnProcessId) und Marken laufender IDEs bleiben; unlesbare Marken fallen weg.</summary>
    class function TakeCrashed(const AFolder: string; AOwnProcessId: Cardinal;
      const AAlive: TAtlasProcessAlive): TArray<TAtlasSessionMarker>; static;
    /// <summary>Liest den Zustand aus dem Ordner AFolder; Vorgabe ohne oder bei unlesbarer Datei.</summary>
    class function ReadState(const AFolder: string): TAtlasSafeState; static;
    /// <summary>Schreibt den Zustand AState in den Ordner AFolder.</summary>
    class procedure WriteState(const AFolder: string; const AState: TAtlasSafeState); static;
  end;

  /// <summary>Sitzungsbuch eines IDE-Prozesses: eigene Marke, Marken abgestürzter Sitzungen und Zustand in
  /// Folder. Ohne Buch (Tracked = False, ATLAS_NO_SESSION_MARKER) schreibt die Sitzung nichts und liest keine
  /// fremden Marken: Ihr Ende sagt nichts über Abstürze, und abgestürzte Sitzungen bleiben für die nächste
  /// Sitzung mit Buch liegen.</summary>
  TAtlasSessionBook = record
    Folder: string;
    ProcessId: Cardinal;
    Tracked: Boolean;
    /// <summary>ANoMarkerEnvironment: Wert von ATLAS_NO_SESSION_MARKER.</summary>
    class function Create(const AFolder: string; AProcessId: Cardinal;
      const ANoMarkerEnvironment: string): TAtlasSessionBook; static;
    /// <summary>Zustand und Marken früherer Sitzungen, deren Prozess nicht mehr läuft (TakeCrashed); ohne Buch
    /// leer.</summary>
    procedure Open(const AAlive: TAtlasProcessAlive; out AState: TAtlasSafeState;
      out ACrashed: TArray<TAtlasSessionMarker>);
    /// <summary>Schreibt den Zustand AState, wenn Sitzungen verfolgt werden.</summary>
    procedure SaveState(const AState: TAtlasSafeState);
    /// <summary>Schreibt die Marke AMarker, wenn Sitzungen verfolgt werden.</summary>
    procedure SaveMarker(const AMarker: TAtlasSessionMarker);
    /// <summary>Lebenszeichen: Schreibzeit der eigenen Marke auf ANowUtc, wenn Sitzungen verfolgt werden. Ein
    /// Dateifehler (Marke fehlt oder wird gerade ersetzt) bleibt still, der nächste Takt holt es nach.</summary>
    procedure Touch(ANowUtc: TDateTime);
    /// <summary>Sauberes Ende: eigene Marke löschen, Absturzzähler zurücksetzen.</summary>
    procedure Close;
  end;

  /// <summary>Frischt die Marke einer Sitzung in einem eigenen Thread auf (TAtlasSessionBook.Touch), damit der nächste
  /// Start nach einem Absturz weiß, wann die Sitzung zuletzt lief. Nur die Schreibzeit, ohne gemeinsame Sperre: Der
  /// Hauptthread wartet nie darauf.</summary>
  TAtlasSessionBeat = class
  public const
    /// <summary>Takt in der IDE; so genau ist die Zeit eines Absturzes.</summary>
    cIntervalMs = 2 * 60 * 1000;
  private
    FSlot: TAtlasWorkerSlot;
    /// <summary>Sagt dem Thread, dass er enden soll.</summary>
    FEnd: TProc;
  public
    /// <summary>Startet den Takt für ABook alle AIntervalMs. EThread, wenn Windows keinen Thread gibt.</summary>
    constructor Create(const ABook: TAtlasSessionBook; AIntervalMs: Cardinal);
    /// <summary>Beendet den Takt sofort; vor TAtlasSessionBook.Close.</summary>
    destructor Destroy; override;
  end;

implementation

uses
  System.StrUtils,
  System.Math,
  System.Classes,
  System.SyncObjs,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Language,
  Atlas.Text.Json,
  Atlas.Text.Timestamps,
  Atlas.Text.Files;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TSafeModeText = (LoadingMs, LoadingNotFinished, Mode, ActiveFeatures, ErrorsNone, Errors);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TSafeModeText] of string = (
    ('Laden: %d ms',
     'Laden: nicht abgeschlossen',
     'Modus: ',
     'Aktive Funktionen: ',
     'Fehler: keine',
     'Fehler %s: %d'),
    ('Loading: %d ms',
     'Loading: not finished',
     'Mode: ',
     'Active features: ',
     'Errors: none',
     'Errors %s: %d'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TSafeModeText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

const
  cLevelNames: array[TAtlasSafeLevel] of string = ('normal', 'safe', 'minimal');

function LevelOf(const AText: string): TAtlasSafeLevel;
var
  mLevel: TAtlasSafeLevel;
begin
  for mLevel := Low(TAtlasSafeLevel) to High(TAtlasSafeLevel) do
  begin
    if SameText(cLevelNames[mLevel], AText) then
    begin
      Exit(mLevel);
    end;
  end;
  Result := TAtlasSafeLevel.Normal;
end;

{ TAtlasSessionMarker }

class function TAtlasSessionMarker.Create(AProcessId: Cardinal; const AVersion: string;
  AStartedAt: TDateTime): TAtlasSessionMarker;
begin
  Result := Default(TAtlasSessionMarker);
  Result.ProcessId := AProcessId;
  Result.Version := AVersion;
  Result.StartedAt := AStartedAt;
  Result.LoadMs := -1;
end;

procedure TAtlasSessionMarker.AddFailure(const AFeature: string);
var
  mIndex: Integer;
begin
  LastFailure := AFeature;
  for mIndex := 0 to High(Failures) do
  begin
    if SameText(Failures[mIndex].Key, AFeature) then
    begin
      Failures[mIndex] := TPair<string, Integer>.Create(Failures[mIndex].Key, Failures[mIndex].Value + 1);
      Exit;
    end;
  end;
  Failures := Failures + [TPair<string, Integer>.Create(AFeature, 1)];
end;

function TAtlasSessionMarker.FailureCount(const AFeature: string): Integer;
var
  mPair: TPair<string, Integer>;
begin
  for mPair in Failures do
  begin
    if SameText(mPair.Key, AFeature) then
    begin
      Exit(mPair.Value);
    end;
  end;
  Result := 0;
end;

function TAtlasSessionMarker.ToJson: string;
var
  mRoot, mCounts: TJSONObject;
  mList: TJSONArray;
  mName: string;
  mPair: TPair<string, Integer>;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('processId', TJSONNumber.Create(Int64(ProcessId)));
    mRoot.AddPair('version', TJSONString.Create(Version));
    mRoot.AddPair('delphi', TJSONString.Create(Delphi));
    mRoot.AddPair('startedAt', TJSONString.Create(DateToISO8601(StartedAt, True)));
    mRoot.AddPair('loaded', TJSONBool.Create(Loaded));
    mRoot.AddPair('loadMs', TJSONNumber.Create(LoadMs));
    mRoot.AddPair('level', TJSONString.Create(cLevelNames[Level]));
    mList := TJSONArray.Create;
    for mName in Features do
    begin
      mList.Add(mName);
    end;
    mRoot.AddPair('features', mList);
    mCounts := TJSONObject.Create;
    for mPair in Failures do
    begin
      mCounts.AddPair(mPair.Key, TJSONNumber.Create(mPair.Value));
    end;
    mRoot.AddPair('failures', mCounts);
    mRoot.AddPair('lastFailure', TJSONString.Create(LastFailure));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

function MarkerFailuresOf(const AValue: TJSONValue): TArray<TPair<string, Integer>>;
var
  mPair: TJSONPair;
begin
  Result := nil;
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  for mPair in TJSONObject(AValue) do
  begin
    if mPair.JsonValue is TJSONNumber then
    begin
      Result := Result + [TPair<string, Integer>.Create(mPair.JsonString.Value, TJSONNumber(mPair.JsonValue).AsInt)];
    end;
  end;
end;

class function TAtlasSessionMarker.FromJson(const AText: string; out AMarker: TAtlasSessionMarker): Boolean;
var
  mRoot, mValue: TJSONValue;
begin
  AMarker := Default(TAtlasSessionMarker);
  Result := False;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if not (mRoot is TJSONObject) then
    begin
      Exit;
    end;
    mValue := TJSONObject(mRoot).GetValue('processId');
    if not (mValue is TJSONNumber) then
    begin
      Exit;
    end;
    AMarker.ProcessId := Cardinal(TJSONNumber(mValue).AsInt64);
    AMarker.Version := TJSONObject(mRoot).GetValue<string>('version', '');
    AMarker.Delphi := TJSONObject(mRoot).GetValue<string>('delphi', '');
    AMarker.StartedAt := TJsonRead.IsoTime(TJSONObject(mRoot), 'startedAt', True);
    mValue := TJSONObject(mRoot).GetValue('loaded');
    AMarker.Loaded := (mValue is TJSONBool) and TJSONBool(mValue).AsBoolean;
    mValue := TJSONObject(mRoot).GetValue('loadMs');
    AMarker.LoadMs := -1;
    if mValue is TJSONNumber then
    begin
      AMarker.LoadMs := TJSONNumber(mValue).AsInt64;
    end;
    AMarker.Level := LevelOf(TJSONObject(mRoot).GetValue<string>('level', ''));
    AMarker.Features := TJsonRead.Strings(TJSONObject(mRoot).GetValue('features'));
    AMarker.Failures := MarkerFailuresOf(TJSONObject(mRoot).GetValue('failures'));
    AMarker.LastFailure := TJSONObject(mRoot).GetValue<string>('lastFailure', '');
    Result := True;
  finally
    mRoot.Free;
  end;
end;

{ TAtlasSafeOptions }

class function TAtlasSafeOptions.Create(AAsk, AAuto: Boolean; AKey: TAtlasStartupKey): TAtlasSafeOptions;
begin
  Result.AskAfterCrash := AAsk;
  Result.AutoAfterRepeatedCrash := AAuto;
  Result.StartupKey := AKey;
end;

{ TAtlasSafeState }

function TAtlasSafeState.ToJson: string;
var
  mRoot: TJSONObject;
  mCrashed: TJSONValue;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('crashCount', TJSONNumber.Create(CrashCount));
    if LastCrashAt > 0 then
    begin
      mRoot.AddPair('lastCrashAt', TJSONString.Create(DateToISO8601(LastCrashAt, True)));
    end;
    mCrashed := nil;
    if CrashedMarker <> '' then
    begin
      mCrashed := TJSONObject.ParseJSONValue(CrashedMarker);
    end;
    if mCrashed is TJSONObject then
    begin
      mRoot.AddPair('crashed', mCrashed);
    end
    else
    begin
      mCrashed.Free;
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasSafeState.FromJson(const AText: string): TAtlasSafeState;
var
  mRoot, mValue: TJSONValue;
begin
  Result := Default(TAtlasSafeState);
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if not (mRoot is TJSONObject) then
    begin
      Exit;
    end;
    mValue := TJSONObject(mRoot).GetValue('crashCount');
    if mValue is TJSONNumber then
    begin
      Result.CrashCount := Max(0, TJSONNumber(mValue).AsInt);
    end;
    Result.LastCrashAt := TJsonRead.IsoTime(TJSONObject(mRoot), 'lastCrashAt', True);
    // "slowStart" älterer Fassungen bleibt unbeachtet: Ein langsamer Start ist kein Absturz.
    mValue := TJSONObject(mRoot).GetValue('crashed');
    if mValue is TJSONObject then
    begin
      Result.CrashedMarker := mValue.ToJSON;
    end;
  finally
    mRoot.Free;
  end;
end;

{ TAtlasSafeMode }

/// <summary>Zählt einen Absturz in AState und merkt die zuletzt gestartete abgestürzte Sitzung; True, wenn er
/// binnen ARepeatMinutes nach dem letzten kam.</summary>
function RecordCrash(var AState: TAtlasSafeState; const ACrashed: TArray<TAtlasSessionMarker>; ANow: TDateTime;
  ARepeatMinutes: Integer): Boolean;
var
  mLatest, mMarker: TAtlasSessionMarker;
begin
  Result := (AState.CrashCount > 0) and (AState.LastCrashAt > 0) and
    (MinutesBetween(ANow, AState.LastCrashAt) < ARepeatMinutes) and (ANow >= AState.LastCrashAt);
  if Result then
  begin
    Inc(AState.CrashCount);
  end
  else
  begin
    AState.CrashCount := 1;
  end;
  AState.LastCrashAt := ANow;
  // Für „Details“ die zuletzt gestartete abgestürzte Sitzung.
  mLatest := ACrashed[0];
  for mMarker in ACrashed do
  begin
    if mMarker.StartedAt > mLatest.StartedAt then
    begin
      mLatest := mMarker;
    end;
  end;
  AState.CrashedMarker := mLatest.ToJson;
end;

{ TAtlasSafeMode }

class function TAtlasSafeMode.Decide(var AState: TAtlasSafeState; const ACrashed: TArray<TAtlasSessionMarker>;
  ANow: TDateTime; const AOptions: TAtlasSafeOptions; AKeyDown: TAtlasStartupKey;
  AForced: Boolean): TAtlasSafeDecision;
var
  mRepeated: Boolean;
begin
  Result := Default(TAtlasSafeDecision);
  Result.Crashed := Length(ACrashed) > 0;
  mRepeated := Result.Crashed and RecordCrash(AState, ACrashed, ANow, cRepeatWindowMinutes);
  if AForced then
  begin
    Result.Level := TAtlasSafeLevel.Minimal;
    Result.Reason := TAtlasSafeReason.Forced;
  end
  else if (AOptions.StartupKey <> TAtlasStartupKey.None) and (AKeyDown = AOptions.StartupKey) then
  begin
    Result.Level := TAtlasSafeLevel.Minimal;
    Result.Reason := TAtlasSafeReason.StartupKey;
  end
  else if mRepeated and AOptions.AutoAfterRepeatedCrash then
  begin
    Result.Level := TAtlasSafeLevel.Safe;
    Result.Reason := TAtlasSafeReason.RepeatedCrash;
  end
  else if Result.Crashed and AOptions.AskAfterCrash then
  begin
    // Bis zur Antwort abgesichert: Die Rückfrage blockiert den Start nicht.
    Result.Level := TAtlasSafeLevel.Safe;
    Result.Reason := TAtlasSafeReason.Crash;
    Result.Ask := True;
  end;
end;

class procedure TAtlasSafeMode.CleanExit(var AState: TAtlasSafeState);
begin
  AState.CrashCount := 0;
end;

class function TAtlasSafeMode.IsForced(const AEnvironment: string; const AArgs: TArray<string>): Boolean;
var
  mArg: string;
begin
  if IsSwitchOn(AEnvironment) then
  begin
    Exit(True);
  end;
  for mArg in AArgs do
  begin
    if SameText(mArg, '-' + cSwitchName) or SameText(mArg, '/' + cSwitchName) or SameText(mArg, '--' + cSwitchName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasSafeMode.IsSwitchOn(const AEnvironment: string): Boolean;
var
  mValue: string;
begin
  mValue := Trim(AEnvironment);
  Result := SameText(mValue, '1') or SameText(mValue, 'true') or SameText(mValue, 'yes');
end;

class function TAtlasSafeMode.KeyOf(const AText: string): TAtlasStartupKey;
begin
  if SameText(AText, 'ctrl') then
  begin
    Result := TAtlasStartupKey.Ctrl;
  end
  else if SameText(AText, 'none') then
  begin
    Result := TAtlasStartupKey.None;
  end
  else
  begin
    Result := TAtlasStartupKey.Shift;
  end;
end;

class function TAtlasSafeMode.KeyText(AKey: TAtlasStartupKey): string;
begin
  case AKey of
    TAtlasStartupKey.Ctrl:
      Result := 'ctrl';
    TAtlasStartupKey.None:
      Result := 'none';
  else
    Result := 'shift';
  end;
end;

function LineStamp(const ALine: string; out AStamp: TDateTime): Boolean;
const
  // Protokollzeilen beginnen mit "yyyy-mm-dd hh:nn:ss.zzz".
  cStampLength = 23;
  cClockGap = 11;
  cMilliDot = 20;
begin
  AStamp := 0;
  Result := (Length(ALine) >= cStampLength) and (ALine[cClockGap] = ' ') and (ALine[cMilliDot] = '.') and
    TTextTimestamp.TryParse(Copy(ALine, 1, cStampLength), AStamp);
end;

class function TAtlasSafeMode.Details(const AMarker: TAtlasSessionMarker): TArray<string>;
var
  mPair: TPair<string, Integer>;
  mNames: string;
begin
  Result := ['Atlas ' + AMarker.Version, 'Start: ' + DateToISO8601(AMarker.StartedAt, True)];
  if AMarker.Loaded then
  begin
    Result := Result + [Format(UiText(TSafeModeText.LoadingMs), [AMarker.LoadMs])];
  end
  else
  begin
    Result := Result + [UiText(TSafeModeText.LoadingNotFinished)];
  end;
  Result := Result + [UiText(TSafeModeText.Mode) + cLevelNames[AMarker.Level]];
  mNames := string.Join(', ', AMarker.Features);
  if mNames = '' then
  begin
    mNames := '–';
  end;
  Result := Result + [UiText(TSafeModeText.ActiveFeatures) + mNames];
  if Length(AMarker.Failures) = 0 then
  begin
    Result := Result + [UiText(TSafeModeText.ErrorsNone)];
  end
  else
  begin
    for mPair in AMarker.Failures do
    begin
      Result := Result + [Format(UiText(TSafeModeText.Errors), [mPair.Key, mPair.Value])];
    end;
  end;
end;

class function TAtlasSafeMode.LogLinesBetween(const ALines: TArray<string>; AFrom, ATo: TDateTime;
  AMax: Integer): TArray<string>;
var
  mLine: string;
  mStamp: TDateTime;
  mInside: Boolean;
begin
  Result := nil;
  mInside := False;
  for mLine in ALines do
  begin
    if LineStamp(mLine, mStamp) then
    begin
      mInside := (mStamp >= AFrom) and ((ATo = 0) or (mStamp < ATo));
    end;
    if mInside then
    begin
      Result := Result + [mLine];
    end;
  end;
  if (AMax >= 0) and (Length(Result) > AMax) then
  begin
    Result := Copy(Result, Length(Result) - AMax, AMax);
  end;
end;

{ TAtlasSessionFiles }

const
  cMarkerPrefix = 'session-';

/// <summary>
/// Ersetzt AFileName in einem Schritt: erst vollständig daneben schreiben, dann TFile.Replace
/// (unter Windows ReplaceFile). Nicht erst löschen, dann umbenennen: Ein Absturz dazwischen ließe keine Marke
/// bzw. keinen Zustand zurück. Ohne TAtlasDataFile, weil das über TAtlasGuard protokolliert und Core.Diagnostics
/// Core.Files nicht verwenden darf (Feature-Zyklus). EInOutError, wenn die Datei nicht ersetzt wurde; sie bleibt
/// dann, wie sie war.
/// </summary>
procedure WriteFileSafely(const AFileName, AText: string);
const
  cNotReplaced = 'Datei des abgesicherten Starts nicht ersetzt';
var
  mTemp, mBackup: string;
begin
  ForceDirectories(ExtractFileDir(AFileName));
  mTemp := AFileName + '.tmp';
  // TFile.Replace braucht eine Sicherungsdatei, sobald das Ziel existiert.
  mBackup := AFileName + '.bak';
  TFile.WriteAllText(mTemp, AText, TEncoding.UTF8);
  try
    if TFile.Exists(AFileName) then
    begin
      TFile.Replace(mTemp, AFileName, mBackup);
    end
    else
    begin
      TFile.Move(mTemp, AFileName);
    end;
    // TFile.Replace meldet ein Scheitern von ReplaceFile nicht. Hat es das Ziel schon zur Sicherung umbenannt,
    // ohne die neue Datei nachzuschieben, gehört die vollständige neue an seine Stelle.
    if TFile.Exists(mTemp) and not TFile.Exists(AFileName) then
    begin
      TFile.Move(mTemp, AFileName);
    end;
    if TFile.Exists(mTemp) then
    begin
      raise EInOutError.Create(cNotReplaced);
    end;
  finally
    if TFile.Exists(mTemp) then
    begin
      TFile.Delete(mTemp);
    end;
    if TFile.Exists(mBackup) then
    begin
      TFile.Delete(mBackup);
    end;
  end;
end;

{ TAtlasSessionFiles }

class function TAtlasSessionFiles.MarkerFile(const AFolder: string; AProcessId: Cardinal): string;
begin
  Result := TPath.Combine(AFolder, cMarkerPrefix + UIntToStr(AProcessId) + '.json');
end;

class function TAtlasSessionFiles.StateFile(const AFolder: string): string;
begin
  Result := TPath.Combine(AFolder, 'safemode.json');
end;

class procedure TAtlasSessionFiles.WriteMarker(const AFolder: string; const AMarker: TAtlasSessionMarker);
begin
  WriteFileSafely(MarkerFile(AFolder, AMarker.ProcessId), AMarker.ToJson);
end;

class procedure TAtlasSessionFiles.DeleteMarker(const AFolder: string; AProcessId: Cardinal);
begin
  if TFile.Exists(MarkerFile(AFolder, AProcessId)) then
  begin
    TFile.Delete(MarkerFile(AFolder, AProcessId));
  end;
end;

/// <summary>Marke aus AFileName mit ihrer Schreibzeit in SeenAt; False, wenn die Datei ungültig, gesperrt oder schon
/// fort ist.</summary>
function ReadMarker(const AFileName: string; out AMarker: TAtlasSessionMarker): Boolean;
begin
  AMarker := Default(TAtlasSessionMarker);
  try
    Result := TAtlasSessionMarker.FromJson(TFile.ReadAllText(AFileName, TEncoding.UTF8), AMarker);
    AMarker.SeenAt := TFile.GetLastWriteTimeUtc(AFileName);
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

class function TAtlasSessionFiles.TakeCrashed(const AFolder: string; AOwnProcessId: Cardinal;
  const AAlive: TAtlasProcessAlive): TArray<TAtlasSessionMarker>;
var
  mFileName: string;
  mMarker: TAtlasSessionMarker;
  mValid: Boolean;
begin
  Result := nil;
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  for mFileName in TDirectory.GetFiles(AFolder, cMarkerPrefix + '*.json') do
  begin
    mValid := ReadMarker(mFileName, mMarker);
    if mValid and (mMarker.ProcessId = AOwnProcessId) then
    begin
      Continue;
    end;
    if mValid and Assigned(AAlive) and AAlive(mMarker.ProcessId, mMarker.StartedAt) then
    begin
      Continue;
    end;
    if mValid then
    begin
      Result := Result + [mMarker];
    end;
    // Gesperrt: beim nächsten Start noch einmal.
    TTextFiles.DeleteQuietly(mFileName);
  end;
end;

class function TAtlasSessionFiles.ReadState(const AFolder: string): TAtlasSafeState;
begin
  Result := Default(TAtlasSafeState);
  try
    if TFile.Exists(StateFile(AFolder)) then
    begin
      Result := TAtlasSafeState.FromJson(TFile.ReadAllText(StateFile(AFolder), TEncoding.UTF8));
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := Default(TAtlasSafeState);
    end;
  end;
end;

class procedure TAtlasSessionFiles.WriteState(const AFolder: string; const AState: TAtlasSafeState);
begin
  WriteFileSafely(StateFile(AFolder), AState.ToJson);
end;

{ TAtlasSessionBook }

class function TAtlasSessionBook.Create(const AFolder: string; AProcessId: Cardinal;
  const ANoMarkerEnvironment: string): TAtlasSessionBook;
begin
  Result.Folder := AFolder;
  Result.ProcessId := AProcessId;
  Result.Tracked := not TAtlasSafeMode.IsSwitchOn(ANoMarkerEnvironment);
end;

procedure TAtlasSessionBook.Open(const AAlive: TAtlasProcessAlive; out AState: TAtlasSafeState;
  out ACrashed: TArray<TAtlasSessionMarker>);
begin
  AState := Default(TAtlasSafeState);
  ACrashed := nil;
  if not Tracked then
  begin
    Exit;
  end;
  AState := TAtlasSessionFiles.ReadState(Folder);
  ACrashed := TAtlasSessionFiles.TakeCrashed(Folder, ProcessId, AAlive);
end;

procedure TAtlasSessionBook.SaveState(const AState: TAtlasSafeState);
begin
  if Tracked then
  begin
    TAtlasSessionFiles.WriteState(Folder, AState);
  end;
end;

procedure TAtlasSessionBook.SaveMarker(const AMarker: TAtlasSessionMarker);
begin
  if Tracked then
  begin
    TAtlasSessionFiles.WriteMarker(Folder, AMarker);
  end;
end;

procedure TAtlasSessionBook.Touch(ANowUtc: TDateTime);
begin
  if not Tracked then
  begin
    Exit;
  end;
  try
    TFile.SetLastWriteTimeUtc(TAtlasSessionFiles.MarkerFile(Folder, ProcessId), ANowUtc);
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

procedure TAtlasSessionBook.Close;
var
  mState: TAtlasSafeState;
begin
  if not Tracked then
  begin
    Exit;
  end;
  TAtlasSessionFiles.DeleteMarker(Folder, ProcessId);
  mState := TAtlasSessionFiles.ReadState(Folder);
  TAtlasSafeMode.CleanExit(mState);
  TAtlasSessionFiles.WriteState(Folder, mState);
end;

type
  /// <summary>Zeichen zum Ende des Takts. Beide Seiten halten es: Endet der Thread zu spät, gibt ihn
  /// TAtlasOverdueThreads erst nach TAtlasSessionBeat frei.</summary>
  IBeatEnd = interface
    ['{8E0B6C52-1D7A-4F39-A4C6-93B5D2E07F18}']
    /// <summary>Der Thread endet ohne weiteren Takt.</summary>
    procedure Give;
    /// <summary>Wartet höchstens AMs auf das Zeichen; False ohne.</summary>
    function Await(AMs: Cardinal): Boolean;
  end;

  /// <summary>Zeichen über ein Ereignis.</summary>
  TBeatEnd = class(TInterfacedObject, IBeatEnd)
  private
    FEvent: TEvent;
  public
    /// <summary>Noch nicht gegeben.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Give;
    /// <inheritdoc/>
    function Await(AMs: Cardinal): Boolean;
  end;

  /// <summary>Thread des Takts.</summary>
  TSessionBeatThread = class(TThread)
  private
    FBook: TAtlasSessionBook;
    FIntervalMs: Cardinal;
    FEnd: IBeatEnd;
  protected
    procedure Execute; override;
  public
    /// <summary>Angehaltener Thread für ABook mit dem Takt AIntervalMs, bis AEnd gegeben ist.</summary>
    constructor Create(const ABook: TAtlasSessionBook; AIntervalMs: Cardinal; const AEnd: IBeatEnd);
  end;

{ TBeatEnd }

constructor TBeatEnd.Create;
begin
  inherited Create;
  FEvent := TEvent.Create(nil, True, False, '');
end;

destructor TBeatEnd.Destroy;
begin
  FEvent.Free;
  inherited Destroy;
end;

procedure TBeatEnd.Give;
begin
  FEvent.SetEvent;
end;

function TBeatEnd.Await(AMs: Cardinal): Boolean;
begin
  Result := FEvent.WaitFor(AMs) <> TWaitResult.wrTimeout;
end;

{ TSessionBeatThread }

constructor TSessionBeatThread.Create(const ABook: TAtlasSessionBook; AIntervalMs: Cardinal; const AEnd: IBeatEnd);
begin
  FBook := ABook;
  FIntervalMs := AIntervalMs;
  FEnd := AEnd;
  inherited Create(True);
end;

procedure TSessionBeatThread.Execute;
begin
  try
    while not Terminated and not FEnd.Await(FIntervalMs) do
    begin
      FBook.Touch(TTimeZone.Local.ToUniversalTime(Now));
    end;
  except
    // Ohne Takt nennt die Marke nur ihre letzte Änderung.
    on E: Exception do
    begin
      TAtlasGuard.Log('Abgesicherter Start: Takt der Sitzungsmarke beendet: ' + E.Message); // german-ok: Protokollzeile
    end;
  end;
end;

{ TAtlasSessionBeat }

/// <summary>Gibt AEnd.</summary>
function GiveOf(const AEnd: IBeatEnd): TProc;
begin
  Result :=
    procedure
    begin
      AEnd.Give;
    end;
end;

constructor TAtlasSessionBeat.Create(const ABook: TAtlasSessionBook; AIntervalMs: Cardinal);
var
  mEnd: IBeatEnd;
begin
  inherited Create;
  FSlot := TAtlasWorkerSlot.Create(HInstance);
  mEnd := TBeatEnd.Create;
  FEnd := GiveOf(mEnd);
  FSlot.Start(TSessionBeatThread.Create(ABook, AIntervalMs, mEnd));
end;

destructor TAtlasSessionBeat.Destroy;
begin
  if Assigned(FEnd) then
  begin
    FEnd();
  end;
  // Wartet auf den Thread und gibt ihn frei.
  FSlot.Free;
  inherited Destroy;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Core.SafeMode', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
