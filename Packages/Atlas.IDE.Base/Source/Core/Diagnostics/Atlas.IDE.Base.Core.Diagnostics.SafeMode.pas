/// <summary>Abgesicherter Start in der IDE: erkennt Abstürze und Startwünsche und startet dann nur mit wenigen
/// Teilen.</summary>
/// <remarks>
/// Abgesicherter Start (#722) in der IDE:
/// - Start: Marken früherer Sitzungen in %LOCALAPPDATA%\Atlas\Session prüfen
///   (Prozess beendet oder Nummer neu vergeben = Absturz), Taste beim Laden
///   (GetAsyncKeyState), Kommandozeile -AtlasSafeMode bzw. ATLAS_SAFE_MODE
///   auswerten, entscheiden (TAtlasSafeMode.Decide) und die eigene Marke
///   schreiben. Abgesichert bzw. minimal schaltet alle Schnellschalter (#604)
///   für diese Sitzung aus; die Composition meldet danach nur an, was die
///   Stufe erlaubt.
/// - Hinweis: nicht modal (TAtlasSafeModeNotice) mit Rückfrage bzw. Knöpfen,
///   dazu eine gelbe Zeile „Abgesichert gestartet“ im Atlas-Statusfeld (#591),
///   die den Hinweis wieder öffnet.
/// - Loaded: Ladezeit in die Marke (für „Details“ nach einem Absturz). Ein
///   langsamer Start ist kein Absturz; was Atlas daran hatte,
///   meldet die Composition mit den Startanteilen.
/// - RecordFailure: Fehler je Feature (#493) in die Marke.
/// - Takt (TAtlasSessionBeat): frischt die Marke im Hintergrund auf, damit ein
///   Absturz am richtigen Tag im Stabilitätsbuch steht (#4016).
/// - Stop (sauberes Entladen): Marke löschen, Absturzzähler zurücksetzen.
/// - ATLAS_NO_SESSION_MARKER=1 (Bau-IDE von Tools/Build-Ide.ps1): kein Sitzungsbuch, also
///   keine Marke, keine Auswertung fremder Marken, Zustand unberührt
///   (TAtlasSessionBook) und keine Taste beim Start; ATLAS_SAFE_MODE wirkt weiter.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.SafeMode;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.SafeMode,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Base.Platform.Diagnostics.SafeModeNotice;

type
  /// <summary>Beschriftungen der Schnellschalter, mit denen man nach einem Absturz beim Wiedereinschalten anfängt:
  /// zuletzt geänderte (AChangedKeys), dann Funktionen mit Fehlern (AFailures je Schlüssel).</summary>
  TAtlasSafeSuggestions = reference to function(const AChangedKeys: TArray<string>;
    const AFailures: TFunc<string, Integer>): TArray<string>;

  /// <summary>Was der abgesicherte Start von den Einstellungen braucht (Schnellschalter #604, Verlauf); setzt die
  /// Shell vor Start. Nicht zugewiesene Teile gelten als leer.</summary>
  TAtlasSafeModeSettings = record
    /// <summary>Schlüssel der eingeschalteten Schnellschalter.</summary>
    EnabledFeatures: TFunc<TArray<string>>;
    /// <summary>Alle Schnellschalter für diese Sitzung aus.</summary>
    EnterSafeSession: TProc;
    /// <summary>Sitzungswerte zurück.</summary>
    LeaveSafeSession: TProc;
    Suggestions: TAtlasSafeSuggestions;
    /// <summary>Schlüssel, die die letzte gespeicherte Änderung umgestellt hat.</summary>
    LastChangedKeys: TFunc<TArray<string>>;
    /// <summary>Zeitpunkt (UTC) der letzten gespeicherten Änderung; 0 ohne Verlauf.</summary>
    LastChangeAt: TFunc<TDateTime>;
    /// <summary>Stand vor der letzten gespeicherten Änderung wiederherstellen.</summary>
    RestoreLast: TProc;
  end;

  TAtlasIdeSafeMode = class(TComponent)
  public const
    cStatusId = 'atlas.safemode';
    cStatusOrder = 2;
    /// <summary>Höchstens so viele Zeilen des Protokolls in „Details“.</summary>
    cMaxLogLines = 200;
  private
    FLock: TCriticalSection;
    FBook: TAtlasSessionBook;
    FMarker: TAtlasSessionMarker;
    FBeat: TAtlasSessionBeat;
    FStarted: Boolean;
    FDecision: TAtlasSafeDecision;
    FLevel: TAtlasSafeLevel;
    FAnswered: Boolean;
    FCrashed: TAtlasSessionMarker;
    FHasCrashed: Boolean;
    FChangedKeys: TArray<string>;
    FRegistry: IAtlasStatusRegistry;
    FLine: TAtlasStatusLine;
    FLineRef: IAtlasStatusItem;
    FNotice: TAtlasSafeModeNotice;
    FOnShowToggles: TProc;
    FOnExportLog: TProc;
    FOnBugReport: TProc;
    FSettings: TAtlasSafeModeSettings;
    /// <summary>Schreibt die Marke dieser Sitzung; nach dem Start, Dateifehler stören die IDE nicht.</summary>
    procedure WriteMarker;
    /// <summary>Zeigt die Zeile des abgesicherten Starts im Atlas-Statusfeld, falls noch nicht da.</summary>
    procedure ShowLine;
    /// <summary>Entfernt die Zeile des abgesicherten Starts aus dem Statusfeld.</summary>
    procedure HideLine;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>%LOCALAPPDATA%\Atlas\Session.</summary>
    class function DefaultFolder: string; static;
    /// <summary>Beim Laden des Packages, vor allen anderen Teilen: entscheiden, Marke schreiben, ggf.
    /// Sitzungswerte setzen und den Hinweis vormerken. Ergebnis: die Marken aller seit dem letzten Start
    /// abgestürzten Sitzungen (#4016); leer ohne Sitzungsbuch.</summary>
    function Start(const AFolder: string; const ARegistry: IAtlasStatusRegistry): TArray<TAtlasSessionMarker>;
    /// <summary>Nachrichtenschleife frei nach ALoadMs.</summary>
    procedure Loaded(ALoadMs: Int64); reintroduce;
    /// <summary>Sauberes Entladen.</summary>
    procedure Stop;
    /// <summary>Fehler eines Features (#493); aus jedem Thread.</summary>
    procedure RecordFailure(AFeature: TAtlasFeature);
    /// <summary>Aktive Funktionen nach einer Änderung der Einstellungen in die Marke.</summary>
    procedure UpdateFeatures;
    /// <summary>„Normal starten“ bzw. „Normal weiterarbeiten“: Sitzungswerte zurück, alle Funktionen an.</summary>
    procedure Leave;
    /// <summary>Hinweis (wieder) zeigen; im normalen Betrieb nichts.</summary>
    procedure ShowNotice;
    /// <summary>Stufe des abgesicherten Starts für diese Sitzung.</summary>
    property Level: TAtlasSafeLevel read FLevel;
    /// <summary>Entscheidung beim Start samt Grund.</summary>
    property Decision: TAtlasSafeDecision read FDecision;
    /// <summary>Hinweis an den Benutzer zum abgesicherten Start.</summary>
    property Notice: TAtlasSafeModeNotice read FNotice;
    /// <summary>Aufruf „Schalter zeigen“ aus dem Hinweis.</summary>
    property OnShowToggles: TProc read FOnShowToggles write FOnShowToggles;
    /// <summary>Aufruf „Protokoll exportieren“ aus dem Hinweis.</summary>
    property OnExportLog: TProc read FOnExportLog write FOnExportLog;
    /// <summary>Fehlerbericht (#108); ohne Zuweisung kein Knopf.</summary>
    property OnBugReport: TProc read FOnBugReport write FOnBugReport;
    /// <summary>Einstellungen, nach denen der Start entscheidet.</summary>
    property Settings: TAtlasSafeModeSettings read FSettings write FSettings;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Winapi.Windows,
  System.Types,
  System.IOUtils,
  System.DateUtils,
  System.TypInfo,
  Vcl.Forms,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Choices,
  Atlas.Plugin.Updates.Check,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Platform.Diagnostics.Edition,
  Atlas.Text.Files,
  Atlas.Plugin.Files.Contract,
  Atlas.Text.AppData;

const
  // Winapi.Windows kennt die Konstante nicht (ab Windows Vista).
  cPROCESS_QUERY_LIMITED_INFORMATION = $1000;

/// <summary>Führt AAction aus; ein Dateifehler (gesperrt, keine Rechte) bleibt still, die Marken und der Zustand
/// sind Nebensache für die IDE. Andere Fehler gehen weiter.</summary>
procedure WithoutFileErrors(const AAction: TProc);
begin
  try
    AAction();
  except
    on E: Exception do
    begin
      if not (TTextFiles.IsFileError(E) or (E is EAtlasTextFileError)) then
      begin
        raise;
      end;
    end;
  end;
end;

{ TAtlasIdeSafeMode }

constructor TAtlasIdeSafeMode.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLock := TCriticalSection.Create;
  FLevel := TAtlasSafeLevel.Normal;
end;

destructor TAtlasIdeSafeMode.Destroy;
begin
  HideLine;
  FBeat.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TAtlasIdeSafeMode.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FNotice) then
  begin
    FNotice := nil;
  end;
end;

procedure TAtlasIdeSafeMode.WriteMarker;
begin
  if not FStarted then
  begin
    Exit;
  end;
  // Ohne Marke erkennt der nächste Start den Absturz nicht; die IDE stört das nicht.
  WithoutFileErrors(
    procedure
    begin
      FBook.SaveMarker(FMarker);
    end);
end;

/// <summary>Takt, der die Marke in ABook auffrischt; nil ohne Sitzungsbuch oder ohne freien Thread.</summary>
function NewBeat(const ABook: TAtlasSessionBook): TAtlasSessionBeat;
begin
  Result := nil;
  if not ABook.Tracked then
  begin
    Exit;
  end;
  try
    Result := TAtlasSessionBeat.Create(ABook, TAtlasSessionBeat.cIntervalMs);
  except
    // Ohne Takt nennt die Marke nur ihre letzte Änderung; der Start darf daran nicht scheitern.
    on E: EThread do
    begin
      TAtlasGuard.Log('Abgesicherter Start: kein Thread für die Sitzungsmarke'); // german-ok: Protokollzeile
    end;
  end;
end;

function Options: TAtlasSafeOptions;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  Result := TAtlasSafeOptions.Create(mSettings.SafeAskAfterCrash, mSettings.SafeAutoAfterRepeatedCrash,
    TAtlasSafeMode.KeyOf(mSettings.SafeStartupKey));
end;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function Alive(AProcessId: Cardinal; AStartedAt: TDateTime): Boolean;
var
  mProcess: THandle;
  mCode: DWORD;
  mCreation, mExitTime, mKernelTime, mUserTime: TFileTime;
  mStarted: TSystemTime;
begin
  mProcess := OpenProcess(cPROCESS_QUERY_LIMITED_INFORMATION, False, AProcessId);
  if mProcess = 0 then
  begin
    // Kein Zugriff heißt: Den Prozess gibt es (andere Anmeldung); sonst ist er beendet.
    Exit(GetLastError = ERROR_ACCESS_DENIED);
  end;
  try
    Result := GetExitCodeProcess(mProcess, mCode) and (mCode = STILL_ACTIVE);
    // Später gestartet als die Marke: Die Nummer gehört einem neuen Prozess.
    if Result and GetProcessTimes(mProcess, mCreation, mExitTime, mKernelTime, mUserTime) and
      FileTimeToSystemTime(mCreation, mStarted) then
    begin
      Result := SystemTimeToDateTime(mStarted) <= AStartedAt;
    end;
  finally
    CloseHandle(mProcess);
  end;
end;

function KeyDown(AKey: TAtlasStartupKey): TAtlasStartupKey;
begin
  Result := TAtlasStartupKey.None;
  case AKey of
    TAtlasStartupKey.Shift:
      if GetAsyncKeyState(VK_SHIFT) < 0 then
      begin
        Result := AKey;
      end;
    TAtlasStartupKey.Ctrl:
      if GetAsyncKeyState(VK_CONTROL) < 0 then
      begin
        Result := AKey;
      end;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

function Forced: Boolean;
var
  mArgs: TArray<string>;
  mIndex: Integer;
begin
  mArgs := nil;
  for mIndex := 1 to ParamCount do
  begin
    mArgs := mArgs + [ParamStr(mIndex)];
  end;
  Result := TAtlasSafeMode.IsForced(GetEnvironmentVariable(TAtlasSafeMode.cEnvironmentName), mArgs);
end;

function EnabledFeatures(const ASettings: TAtlasSafeModeSettings): TArray<string>;
begin
  Result := nil;
  if Assigned(ASettings.EnabledFeatures) then
  begin
    Result := ASettings.EnabledFeatures();
  end;
end;

procedure Warn(const AText: string);
var
  mWarning: TAtlasGuardMessage;
begin
  TAtlasGuard.Log(AText);
  mWarning := TAtlasGuard.OnWarning;
  if Assigned(mWarning) then
  begin
    mWarning(AText);
  end;
end;

procedure TAtlasIdeSafeMode.ShowLine;
var
  mAction: TProc;
begin
  if (FRegistry = nil) or (FLineRef <> nil) then
  begin
    Exit;
  end;
  mAction :=
    procedure
    begin
      ShowNotice;
    end;
  FLine := TAtlasStatusLine.Create(FRegistry, cStatusId, cStatusOrder, mAction);
  FLineRef := FLine;
  FLine.Update(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeStatusLine), TAtlasStatusState.Yellow,
    TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeStatusSummary));
  FRegistry.Add(FLineRef);
end;

/// <summary>Zustand und Marken abgestürzter Sitzungen aus ABook; leer ohne Buch oder wenn das Lesen
/// scheitert.</summary>
procedure ReadSessions(const ABook: TAtlasSessionBook; out AState: TAtlasSafeState;
  out ACrashed: TArray<TAtlasSessionMarker>);
begin
  try
    ABook.Open(
      function(AProcessId: Cardinal; AStartedAt: TDateTime): Boolean
      begin
        Result := Alive(AProcessId, AStartedAt);
      end, AState, ACrashed);
  except
    on E: Exception do
    begin
      if not (TTextFiles.IsFileError(E) or (E is EAtlasTextFileError)) then
      begin
        raise;
      end;
      AState := Default(TAtlasSafeState);
      ACrashed := nil;
    end;
  end;
end;

/// <summary>Für den Vorschlag: Was die letzte gespeicherte Änderung umgestellt hat.</summary>
function LastChangedKeys(const ASettings: TAtlasSafeModeSettings): TArray<string>;
begin
  try
    Result := nil;
    if Assigned(ASettings.LastChangedKeys) then
    begin
      Result := ASettings.LastChangedKeys();
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Abgesicherter Start: Verlauf nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := nil;
    end;
  end;
end;

/// <summary>Zusatz der Startzeile im Protokoll, wenn die Sitzung kein Sitzungsbuch führt.</summary>
function NoBookNote(const ABook: TAtlasSessionBook): string;
const
  cNoMarker = ', ohne Sitzungsmarke (%s)';
begin
  Result := '';
  if not ABook.Tracked then
  begin
    Result := Format(cNoMarker, [TAtlasSafeMode.cNoMarkerEnvironmentName]);
  end;
end;

procedure TAtlasIdeSafeMode.HideLine;
begin
  if FLineRef = nil then
  begin
    Exit;
  end;
  FLine.Detach;
  if FRegistry <> nil then
  begin
    FRegistry.Remove(cStatusId);
  end;
  FLine := nil;
  FLineRef := nil;
end;

/// <summary>Zeitpunkt (UTC) der letzten gespeicherten Änderung; 0 ohne Verlauf oder ohne Zugang.</summary>
function LastChangeAt(const ASettings: TAtlasSafeModeSettings): TDateTime;
begin
  Result := 0;
  if Assigned(ASettings.LastChangeAt) then
  begin
    Result := ASettings.LastChangeAt();
  end;
end;

/// <summary>Stand vor der letzten gespeicherten Änderung wiederherstellen (Knopf im Hinweis); False ohne Verlauf.
/// </summary>
function RestoreLast(const ASettings: TAtlasSafeModeSettings): Boolean;
var
  mChangedAt: TDateTime;
  mAt: string;
begin
  mChangedAt := LastChangeAt(ASettings);
  Result := (mChangedAt <> 0) and Assigned(ASettings.RestoreLast);
  if not Result then
  begin
    Exit;
  end;
  mAt := DateTimeToStr(TTimeZone.Local.ToLocalTime(mChangedAt), FormatSettings);
  ASettings.RestoreLast();
  Warn(TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.SafeRestored, [mAt]));
end;

/// <summary>Marke dieser Sitzung: Prozess, Versionen von Atlas und IDE, Start AStartedAt (UTC), Stufe ALevel und die
/// eingeschalteten Funktionen aus ASettings.</summary>
function SessionMarker(AStartedAt: TDateTime; ALevel: TAtlasSafeLevel;
  const ASettings: TAtlasSafeModeSettings): TAtlasSessionMarker;
begin
  Result := TAtlasSessionMarker.Create(GetCurrentProcessId, TAtlasPluginVersion.cVersion, AStartedAt);
  Result.Delphi := TAtlasSettingChoices.DelphiCaption(TAtlasUpdates.IdeVersion);
  Result.Level := ALevel;
  Result.Features := EnabledFeatures(ASettings);
end;

class function TAtlasIdeSafeMode.DefaultFolder: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'Session');
end;

function TAtlasIdeSafeMode.Start(const AFolder: string;
  const ARegistry: IAtlasStatusRegistry): TArray<TAtlasSessionMarker>;
var
  mState: TAtlasSafeState;
  mCrashed: TArray<TAtlasSessionMarker>;
  mSafeOptions: TAtlasSafeOptions;
  mStartedAt: TDateTime;
  mShow: TThreadProcedure;
  mKey: TAtlasStartupKey;
begin
  FBook := TAtlasSessionBook.Create(AFolder, GetCurrentProcessId,
    GetEnvironmentVariable(TAtlasSafeMode.cNoMarkerEnvironmentName));
  FRegistry := ARegistry;
  mStartedAt := NowUtc;
  mSafeOptions := Options;
  ReadSessions(FBook, mState, mCrashed);
  Result := mCrashed;
  FChangedKeys := LastChangedKeys(FSettings);
  // Ohne Sitzungsbuch (Bau-IDE, ATLAS_NO_SESSION_MARKER) zählt die Taste nicht: Wer beim Start einer
  // automatisch gestarteten IDE gerade tippt, soll sie nicht in den abgesicherten Start schicken (#1904).
  mKey := TAtlasStartupKey.None;
  if FBook.Tracked then
  begin
    mKey := KeyDown(mSafeOptions.StartupKey);
  end;
  FDecision := TAtlasSafeMode.Decide(mState, mCrashed, mStartedAt, mSafeOptions, mKey, Forced);
  FLevel := FDecision.Level;
  FAnswered := not FDecision.Ask;
  // Nur die Marke dieses Absturzes, nicht die eines früheren aus dem Zustand.
  FHasCrashed := (Length(mCrashed) > 0) and (mState.CrashedMarker <> '') and
    TAtlasSessionMarker.FromJson(mState.CrashedMarker, FCrashed);
  WithoutFileErrors(
    procedure
    begin
      FBook.SaveState(mState);
    end);
  if (FLevel <> TAtlasSafeLevel.Normal) and Assigned(FSettings.EnterSafeSession) then
  begin
    FSettings.EnterSafeSession();
  end;
  FMarker := SessionMarker(mStartedAt, FLevel, FSettings);
  FStarted := True;
  WriteMarker;
  FBeat := NewBeat(FBook);
  TAtlasGuard.Log(Format('Atlas gestartet (%s), Stufe %s, Grund %s%s%s', [TAtlasPluginVersion.cVersion,
    GetEnumName(TypeInfo(TAtlasSafeLevel), Ord(FLevel)),
    GetEnumName(TypeInfo(TAtlasSafeReason), Ord(FDecision.Reason)), NoBookNote(FBook), TAtlasIdeEdition.LogNote]));
  if FLevel = TAtlasSafeLevel.Normal then
  begin
    Exit;
  end;
  ShowLine;
  // Erst wenn die IDE steht: Das Hauptfenster gibt es beim Laden der Packages evtl. noch nicht.
  mShow :=
    procedure
    begin
      ShowNotice;
    end;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Settings, mShow);
end;

procedure TAtlasIdeSafeMode.Loaded(ALoadMs: Int64);
begin
  if not FStarted then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    FMarker.Loaded := True;
    FMarker.LoadMs := ALoadMs;
    WriteMarker;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasIdeSafeMode.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  // Vor dem Löschen der Marke: Danach greift niemand mehr auf die Datei zu.
  FreeAndNil(FBeat);
  if FNotice <> nil then
  begin
    FreeAndNil(FNotice);
  end;
  HideLine;
  WithoutFileErrors(
    procedure
    begin
      FBook.Close;
    end);
end;

procedure TAtlasIdeSafeMode.RecordFailure(AFeature: TAtlasFeature);
begin
  FLock.Enter;
  try
    FMarker.AddFailure(GetEnumName(TypeInfo(TAtlasFeature), Ord(AFeature)));
    WriteMarker;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasIdeSafeMode.UpdateFeatures;
var
  mFeatures: TArray<string>;
begin
  mFeatures := EnabledFeatures(FSettings);
  FLock.Enter;
  try
    FMarker.Features := mFeatures;
    FMarker.Level := FLevel;
    WriteMarker;
  finally
    FLock.Leave;
  end;
end;

function NoticeText(AKind: TAtlasSafeNoticeKind; AReason: TAtlasSafeReason): string;
begin
  if AKind = TAtlasSafeNoticeKind.Ask then
  begin
    Exit(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeAskText));
  end;
  case AReason of
    TAtlasSafeReason.StartupKey:
      Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.SafeMinimalText,
        [TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeReasonKey)]);
    TAtlasSafeReason.Forced:
      Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.SafeMinimalText,
        [TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeReasonForced)]);
    TAtlasSafeReason.RepeatedCrash:
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeRepeatedText) + sLineBreak + sLineBreak +
        TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeActiveText);
  else
    Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeActiveText);
  end;
end;

/// <summary>Fehler je Feature der abgestürzten Sitzung AMarker.</summary>
function FailuresOf(const AMarker: TAtlasSessionMarker): TFunc<string, Integer>;
var
  mMarker: TAtlasSessionMarker;
begin
  mMarker := AMarker;
  Result :=
    function(AFeature: string): Integer
    begin
      Result := mMarker.FailureCount(AFeature);
    end;
end;

function Suggestion(const ASettings: TAtlasSafeModeSettings; const ADecision: TAtlasSafeDecision;
  const AChangedKeys: TArray<string>; const ACrashed: TAtlasSessionMarker): string;
var
  mNames: TArray<string>;
begin
  Result := '';
  if not ADecision.Crashed or not Assigned(ASettings.Suggestions) then
  begin
    Exit;
  end;
  mNames := ASettings.Suggestions(AChangedKeys, FailuresOf(ACrashed));
  if Length(mNames) > 0 then
  begin
    Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.SafeSuggest, [string.Join(', ', mNames)]);
  end;
end;

function RestoreCaption(const ASettings: TAtlasSafeModeSettings): string;
var
  mChangedAt: TDateTime;
begin
  Result := '';
  try
    mChangedAt := LastChangeAt(ASettings);
    if mChangedAt <> 0 then
    begin
      Result := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.SafeRestore,
        [DateTimeToStr(TTimeZone.Local.ToLocalTime(mChangedAt), FormatSettings)]);
    end;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Abgesicherter Start: Verlauf nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := '';
    end;
  end;
end;

procedure TAtlasIdeSafeMode.Leave;
begin
  if FLevel = TAtlasSafeLevel.Normal then
  begin
    Exit;
  end;
  FLevel := TAtlasSafeLevel.Normal;
  FAnswered := True;
  if FNotice <> nil then
  begin
    FNotice.Close;
  end;
  HideLine;
  // Die Composition meldet über OnChanged der Einstellungen alles Weitere an.
  if Assigned(FSettings.LeaveSafeSession) then
  begin
    FSettings.LeaveSafeSession();
  end;
  UpdateFeatures;
  Warn(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeLeft));
end;

function ReadLog(const AFileName: string): TArray<string>;
begin
  Result := nil;
  try
    if TFile.Exists(AFileName) then
    begin
      Result := TFile.ReadAllLines(AFileName, TEncoding.UTF8);
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := nil;
    end;
  end;
end;

function DetailLines(AHasCrashed: Boolean; const ADecision: TAtlasSafeDecision;
  const ACrashed: TAtlasSessionMarker; AStartedLocal: TDateTime): TArray<string>;
var
  mLines, mLog: TArray<string>;
  mLine, mFolder: string;
begin
  Result := nil;
  if not AHasCrashed then
  begin
    if ADecision.Crashed then
    begin
      Result := Result + [TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeNoDetails)];
    end;
    Exit;
  end;
  Result := TAtlasSafeMode.Details(ACrashed);
  if TAtlasGuard.RotatingLog = nil then
  begin
    Exit;
  end;
  // Die Sitzung kann über eine Rotation reichen: erst die ältere Datei, dann die aktuelle.
  mFolder := ExtractFileDir(TAtlasGuard.RotatingLog.FileName);
  mLog := ReadLog(TPath.Combine(mFolder, 'atlas.1.log')) + ReadLog(TAtlasGuard.RotatingLog.FileName);
  mLines := TAtlasSafeMode.LogLinesBetween(mLog, TTimeZone.Local.ToLocalTime(ACrashed.StartedAt), AStartedLocal,
    TAtlasIdeSafeMode.cMaxLogLines);
  Result := Result + ['', TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SafeLogTitle)];
  // Anonym (#647): Pfade und Namen fallen weg.
  for mLine in mLines do
  begin
    Result := Result + [TAtlasGuard.SafeMessage(mLine)];
  end;
end;

procedure TAtlasIdeSafeMode.ShowNotice;
var
  mKind: TAtlasSafeNoticeKind;
  mArea: TRect;
begin
  if FLevel = TAtlasSafeLevel.Normal then
  begin
    Exit;
  end;
  if FNotice <> nil then
  begin
    FNotice.BringToFront;
    Exit;
  end;
  if FAnswered then
  begin
    mKind := TAtlasSafeNoticeKind.Safe;
  end
  else
  begin
    mKind := TAtlasSafeNoticeKind.Ask;
  end;
  FNotice := TAtlasSafeModeNotice.CreateNotice(Self, mKind, NoticeText(mKind, FDecision.Reason),
    Suggestion(FSettings, FDecision, FChangedKeys, FCrashed), RestoreCaption(FSettings),
    DetailLines(FHasCrashed, FDecision, FCrashed, TTimeZone.Local.ToLocalTime(FMarker.StartedAt)));
  FNotice.OnSafe :=
    procedure
    begin
      // Das geschlossene Fenster gibt sich selbst frei; das neue zeigt den abgesicherten Stand.
      FNotice := nil;
      FAnswered := True;
      ShowNotice;
    end;
  FNotice.OnNormal :=
    procedure
    begin
      Leave;
    end;
  FNotice.OnToggles := FOnShowToggles;
  FNotice.OnRestore :=
    procedure
    begin
      if RestoreLast(FSettings) then
      begin
        UpdateFeatures;
      end;
    end;
  FNotice.OnExportLog := FOnExportLog;
  FNotice.OnBugReport := FOnBugReport;
  if Application.MainForm <> nil then
  begin
    mArea := Application.MainForm.BoundsRect;
  end
  else
  begin
    mArea := Screen.WorkAreaRect;
  end;
  FNotice.ShowIn(mArea);
end;

end.
