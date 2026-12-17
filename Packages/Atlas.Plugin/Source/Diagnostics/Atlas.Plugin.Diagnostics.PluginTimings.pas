/// <summary>Zeiten des ganzen Plugins für das Diagnose-Fenster: Hauptthread, Server, Hintergrund und Hänger.</summary>
/// <remarks>
/// Zeiten des ganzen Plugins für das Diagnose-Fenster, Teil ohne VCL und Open
/// Tools API:
/// - Hauptthread je Funktion: TAtlasGuard.Run meldet jeden Aufruf über
///   TAtlasGuardTiming (Enter/Leave). Gezählt wird die eigene Zeit eines
///   Aufrufs, also ohne die darin verschachtelten Aufrufe anderer Funktionen,
///   damit die Summe nicht doppelt zählt und der Verursacher oben steht.
///   Aufrufe aus anderen Threads zählen hier nicht (dort hält niemand die IDE
///   auf).
/// - Langsame Aufrufe: ab ThresholdMs eigener Zeit ein Eintrag im Ring der
///   letzten 200, mit der längsten Atlas-Aktion (TAtlasActivity) des
///   Aufrufs. Wartet der Hauptthread auf den Server, zählt die Anfrage als
///   Aktion („atlas.server.testUnit“), damit der Verursacher dabeisteht.
/// - Modale Dialoge: Zwischen ModalBegin und ModalEnd verarbeitet die IDE
///   Nachrichten, sie hängt nicht. Diese Zeit zählt nicht als eigene Zeit des
///   Aufrufs, der den Dialog öffnete, und nicht zur Belegung (sonst
///   stehen etwa 34 s beim Tracker, obwohl nichts hängt).
///   Ebenso Arbeit der IDE in einem Atlas-Aufruf (TAtlasGuard.RunIde, etwa
///   das Laden eines Projekts, #1987): Sie gehört nicht Atlas; Aufrufe von
///   Atlas darin (Notifier) zählen für sich.
/// - Eigene Nachrichtenschleifen von Windows: Ein Kontextmenü (TrackPopupMenu,
///   TPopupMenu.Popup) und Verschieben oder Größe ändern eines Fensters
///   blockieren den Aufruf ebenso, ohne dass die IDE hängt; die IDE meldet sie
///   wie einen modalen Dialog (TAtlasMessageLoop.Change ordnet die Nachrichten
///   zu). Vorher zählte die Zeit eines offenen Menüs als Atlas-Zeit (#1986:
///   Designer-Leiste 5,9 s).
/// - Belegung: Wie viel jeder Sekunde der äußerste Atlas-Aufruf den Hauptthread
///   hielt, für die letzten 60 Sekunden (TAtlasBusyMeter).
/// - Server: Dauer, Zeitüberschreitung und Abbruch je Anfrage (TLspClient) und
///   die Zeit, die dabei der Hauptthread wartete: Anzahl und Mittel je
///   wartender Anfrage (#1990; die Summe neben Mittel und Maximum läse sich
///   wie eine Wartezeit je Anfrage).
/// - Hintergrund: Dauer je Quelle (Vervollständigung u. a.) und wie oft sie zu
///   langsam war (TAtlasGuard.ReportProviderSlow).
/// - Hänger: die Meldungen des Einfrier-Wächters (#501) dieser Sitzung.
/// Aus (Vorgabe) ist TAtlasGuard.Timing nil, und die übrigen Messpunkte prüfen
/// nur Enabled: kein Zeitstempel, keine Sperre. Anonym: gespeichert werden nur
/// Namen von Funktionen, Aktionen, Anfragen und Quellen, Zeiten und Anzahlen,
/// bei Hängern dazu die Rahmen aus Atlas-Modulen (#3291), nie die anderer.
/// Threads: Enter, Leave und ActivityDone kommen aus dem Hauptthread (der
/// Stapel der laufenden Aufrufe gehört ihm); alles Übrige ist threadsicher.
/// </remarks>
unit Atlas.Plugin.Diagnostics.PluginTimings;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.Guard;

type
{$SCOPEDENUMS ON}
  TAtlasRequestOutcome = (Done, TimedOut, Cancelled, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Anzahl, Summe und Maximum in ms; SlowCalls = Aufrufe ab der Schwelle.</summary>
  TAtlasCallStat = record
    Calls: Integer;
    TotalMs: Double;
    MaxMs: Double;
    SlowCalls: Integer;
    /// <summary>Einen Aufruf von AMs zählen; ASlow: ab der Schwelle.</summary>
    procedure Add(AMs: Double; ASlow: Boolean);
    /// <summary>Mittelwert; 0 ohne Aufrufe.</summary>
    function MeanMs: Double;
  end;

  TAtlasFeatureTiming = record
    Feature: TAtlasFeature;
    Stat: TAtlasCallStat;
  end;

  TAtlasSlowCall = record
    At: TDateTime;
    Feature: TAtlasFeature;
    /// <summary>Längste Atlas-Aktion im Aufruf; '' ohne.</summary>
    Activity: string;
    Ms: Double;
  end;

  TAtlasRequestTiming = record
    Method: string;
    Stat: TAtlasCallStat;
    /// <summary>So lange stand der Hauptthread insgesamt auf Antworten dieser Anfrage.</summary>
    WaitedMs: Double;
    /// <summary>So oft wartete der Hauptthread auf diese Anfrage.</summary>
    WaitedCalls: Integer;
    TimedOut: Integer;
    Cancelled: Integer;
    Failed: Integer;
    /// <summary>Mittlere Wartezeit des Hauptthreads je wartender Anfrage; 0 ohne.</summary>
    function WaitedMeanMs: Double;
  end;

  TAtlasSourceTiming = record
    Name: string;
    Stat: TAtlasCallStat;
    /// <summary>Über dem Zeitlimit oder übersprungen, weil die vorige Anfrage noch lief.</summary>
    Slow: Integer;
  end;

  /// <summary>Atlas-Teil des Stapels eines Hängers (#3291): nur Rahmen aus Atlas-Modulen, damit der Bericht
  /// nichts aus dem Projekt oder fremden Packages nennt.</summary>
  TAtlasHangFrames = record
    /// <summary>Rahmen aus Atlas-Modulen, oberster zuerst ("Modul+$Offset Routine (Unit:Zeile)").</summary>
    Frames: TArray<string>;
    /// <summary>Rahmen anderer Module über dem obersten Atlas-Rahmen.</summary>
    ForeignAbove: Integer;
    /// <summary>Der oberste Atlas-Rahmen lag unter den gezeigten Rahmen: ForeignAbove ist eine Untergrenze.
    /// </summary>
    Deeper: Boolean;
  end;

  TAtlasHangEntry = record
    At: TDateTime;
    DurationMs: Int64;
    Activity: string;
    WithAtlas: Boolean;
    Atlas: TAtlasHangFrames;
  end;

  TAtlasPluginSnapshot = record
    Since: TDateTime;
    ThresholdMs: Integer;
    Paused: Boolean;
    /// <summary>Nur Funktionen mit Aufrufen, in der Reihenfolge von TAtlasFeature.</summary>
    Features: TArray<TAtlasFeatureTiming>;
    /// <summary>Älteste zuerst.</summary>
    Slow: TArray<TAtlasSlowCall>;
    Requests: TArray<TAtlasRequestTiming>;
    Sources: TArray<TAtlasSourceTiming>;
    /// <summary>Älteste zuerst.</summary>
    Hangs: TArray<TAtlasHangEntry>;
    /// <summary>Belegung des Hauptthreads je abgeschlossener Sekunde in Prozent, älteste zuerst.</summary>
    Busy: TArray<Double>;
    /// <summary>Mittel über Busy; 0 ohne Werte.</summary>
    function BusyPercent: Double;
  end;

  /// <summary>Mikrosekunden einer stetigen Uhr.</summary>
  TAtlasMicroClock = reference to function: Int64;

  /// <summary>Belegung des Hauptthreads je Sekunde, Ring der letzten cSeconds Sekunden.</summary>
  TAtlasBusyMeter = record
  public const
    cSeconds = 60;
  private
    FUs: array[0..cSeconds - 1] of Int64;
    FSecond: array[0..cSeconds - 1] of Int64;
    FStartSecond: Int64;
    /// <summary>AUs µs zur Sekunde ASecond zählen; ältere Sekunden im Ring werden überschrieben.</summary>
    procedure AddSecond(ASecond, AUs: Int64);
  public
    /// <summary>Alles verwerfen; gezählt wird ab der Sekunde von ANowUs.</summary>
    procedure Reset(ANowUs: Int64);
    /// <summary>Ein Aufruf von AStart bis AStop (µs); über eine Sekundengrenze anteilig zu beiden.</summary>
    procedure Add(AStart, AStop: Int64);
    /// <summary>Prozent je abgeschlossener Sekunde seit Reset, höchstens cSeconds, älteste zuerst.</summary>
    function Values(ANowUs: Int64): TArray<Double>;
  end;

  /// <summary>Ein laufender Aufruf im Hauptthread.</summary>
  TAtlasCallFrame = record
    Start: Int64;
    ChildUs: Int64;
    Activity: string;
    ActivityUs: Int64;
    /// <summary>Darin offene modale Dialoge; zählt nicht zur Belegung.</summary>
    IdleUs: Int64;
  end;

  /// <summary>Stapel der laufenden Aufrufe im Hauptthread; gehört dem Hauptthread allein.</summary>
  TAtlasCallStack = record
  public const
    cMaxDepth = 32;
  private
    FFrames: array[0..cMaxDepth - 1] of TAtlasCallFrame;
    FDepth: Integer;
  public
    /// <summary>Neuer Aufruf ab AStart; Ergebnis: Zeichen für Pop, -1 bei vollem Stapel.</summary>
    function Push(AStart: Int64): Integer;
    /// <summary>Nimmt den obersten Aufruf, wenn AToken zu ihm gehört: eigene Zeit ohne verschachtelte Aufrufe
    /// in AOwnUs, AOuter = es war der äußerste.</summary>
    function Pop(AToken: Integer; AStop: Int64; out AFrame: TAtlasCallFrame; out AOwnUs: Int64;
      out AOuter: Boolean): Boolean;
    /// <summary>Eine Aktion von AUs µs im obersten Aufruf; die längste bleibt.</summary>
    procedure Activity(const AName: string; AUs: Int64);
    /// <summary>Verschachtelte Zeit des obersten Aufrufs; 0 ohne Aufruf.</summary>
    function TopChildUs: Int64;
    /// <summary>Im obersten Aufruf stand AUs µs ein modaler Dialog offen; vorher hatte er AChildUsBefore
    /// verschachtelte Zeit. Danach zählt die ganze Dialogzeit als verschachtelt, nicht als eigene.</summary>
    procedure Waited(AChildUsBefore, AUs: Int64);
    /// <summary>Anzahl der laufenden Aufrufe auf dem Stapel.</summary>
    property Depth: Integer read FDepth;
  end;

  /// <summary>Offene modale Dialoge im Hauptthread; gezählt wird nur der äußerste.</summary>
  TAtlasModalWatch = record
  private
    FDepth: Integer;
    FStart: Int64;
    FFrame: Integer;
    FChildUs: Int64;
  public
    /// <summary>Ein Dialog öffnet sich bei ANowUs, während AStack läuft.</summary>
    procedure Opened(const AStack: TAtlasCallStack; ANowUs: Int64);
    /// <summary>Ein Dialog schließt sich bei ANowUs: Steht noch derselbe Aufruf oben, zählt die Dialogzeit
    /// nicht als seine eigene.</summary>
    procedure Closed(var AStack: TAtlasCallStack; ANowUs: Int64);
    /// <summary>Keinen Dialog mehr verfolgen.</summary>
    procedure Reset;
  end;

  /// <summary>Nachrichten, mit denen Windows eine eigene Nachrichtenschleife beginnt oder beendet.</summary>
  TAtlasMessageLoop = record
  public const
    cEnterMenuLoop = $0211;
    cExitMenuLoop = $0212;
    cEnterSizeMove = $0231;
    cExitSizeMove = $0232;
  public
    /// <summary>1: Menü (auch Kontextmenü) oder Verschieben/Größe ändern beginnt, -1: endet, 0: sonst.</summary>
    class function Change(AMessage: Cardinal): Integer; static;
  end;

  /// <summary>Rekorder der Plugin-Zeiten; eine gemeinsame Instanz über TAtlasPluginTimings.Shared.</summary>
  TAtlasPluginRecorder = class(TAtlasGuardTiming)
  public const
    cSlowCapacity = 200;
    cHangCapacity = 50;
    cDefaultThresholdMs = 16;
    cMinThresholdMs = 1;
    cMaxThresholdMs = 1000;
  private
    FLock: TCriticalSection;
    FClock: TAtlasMicroClock;
    FNow: TFunc<TDateTime>;
    FIsMainThread: TFunc<Boolean>;
    FStack: TAtlasCallStack;
    FFeatures: array[TAtlasFeature] of TAtlasCallStat;
    FSlow: TList<TAtlasSlowCall>;
    FRequests: TDictionary<string, TAtlasRequestTiming>;
    FSources: TDictionary<string, TAtlasSourceTiming>;
    FHangs: TList<TAtlasHangEntry>;
    FBusy: TAtlasBusyMeter;
    FSince: TDateTime;
    FThresholdMs: Integer;
    FPaused: Boolean;
    FVersion: Integer;
    FModal: TAtlasModalWatch;
    /// <summary>Langsamen Aufruf von AFeature mit Aktion AActivity in die Liste aufnehmen.</summary>
    procedure AddSlow(AFeature: TAtlasFeature; const AActivity: string; AMs: Double);
    /// <summary>Beendeten Aufruf von AFeature mit eigener Zeit AOwnUs zählen.</summary>
    procedure RecordCall(AFeature: TAtlasFeature; const AFrame: TAtlasCallFrame; AOwnUs, AStop: Int64;
      AOuter: Boolean);
    /// <summary>Schwelle setzen, auf cMinThresholdMs bis cMaxThresholdMs begrenzt.</summary>
    procedure SetThresholdMs(AValue: Integer);
    /// <summary>Anhalten bzw. fortsetzen.</summary>
    procedure SetPaused(AValue: Boolean);
    /// <summary>Werte von ADictionary als Array, ohne die Wertesammlung (Values) des Wörterbuchs anzulegen: Die
    /// bliebe bis zu dessen Freigabe stehen, beim gemeinsamen Rekorder also bis zum Entladen.</summary>
    class function ValuesOf<T>(ADictionary: TDictionary<string, T>): TArray<T>; static;
  public
    /// <summary>AClock: Mikrosekunden; ANow: Uhrzeit der Einträge; AIsMainThread: läuft der Aufrufer im
    /// Hauptthread? Tests setzen alle drei.</summary>
    constructor Create(const AClock: TAtlasMicroClock; const ANow: TFunc<TDateTime>;
      const AIsMainThread: TFunc<Boolean>); overload;
    /// <summary>Stoppuhr, Now und MainThreadID.</summary>
    constructor Create; overload;
    destructor Destroy; override;
    /// <summary>Mikrosekunden der Uhr dieses Rekorders.</summary>
    function Stamp: Int64;
    /// <summary>Läuft der Aufrufer im Hauptthread?</summary>
    function OnMainThread: Boolean;
    function Enter: Integer; override;
    procedure Leave(AFeature: TAtlasFeature; AToken: Integer); override;
    procedure ProviderSlow(const AName: string); override;
    /// <summary>Eine Aktion (TAtlasActivity) begann bei AStarted (Stamp) und endet jetzt; nur im Hauptthread.
    /// </summary>
    procedure ActivityDone(const AName: string; AStarted: Int64);
    /// <summary>Anfrage AMethod an den Server ist beendet; AMainThread: der Hauptthread hat gewartet.</summary>
    procedure RequestDone(const AMethod: string; AMs: Double; AOutcome: TAtlasRequestOutcome;
      AMainThread: Boolean);
    /// <summary>Quelle AName hat AMs gearbeitet (aus jedem Thread).</summary>
    procedure SourceDone(const AName: string; AMs: Double);
    /// <summary>Hänger AHang in die Liste aufnehmen.</summary>
    procedure HangDone(const AHang: TAtlasHangEntry);
    /// <summary>Ein modaler Dialog, eine eigene Nachrichtenschleife (Menü, Verschieben; Application.OnModalBegin,
    /// TAtlasMessageLoop) oder Arbeit der IDE (TAtlasGuard.RunIde) beginnt; nur im Hauptthread.</summary>
    procedure ModalBegin; override;
    /// <summary>Der modale Dialog, die Nachrichtenschleife bzw. die Arbeit der IDE ist zu Ende.</summary>
    procedure ModalEnd; override;
    /// <summary>Alle Werte verwerfen; „Messung seit“ beginnt neu.</summary>
    procedure Reset;
    /// <summary>Kopie aller Werte für das Fenster.</summary>
    function Snapshot: TAtlasPluginSnapshot;
    /// <summary>Zählt jede Änderung; das Fenster zeichnet nur bei neuem Stand neu.</summary>
    function Version: Integer;
    /// <summary>Langsam ab so viel eigener Zeit (cMinThresholdMs bis cMaxThresholdMs).</summary>
    property ThresholdMs: Integer read FThresholdMs write SetThresholdMs;
    /// <summary>Angehalten zählt nichts Neues; die Werte bleiben stehen.</summary>
    property Paused: Boolean read FPaused write SetPaused;
  end;

  /// <summary>Schalter und Messpunkte für den übrigen Code; aus prüft jeder Messpunkt nur Enabled.</summary>
  TAtlasPluginTimings = class
  private class var
    FShared: TAtlasPluginRecorder;
    FEnabled: Boolean;
    /// <summary>Messung an- bzw. ausschalten: TAtlasGuard.Timing auf Shared setzen bzw. lösen.</summary>
    class procedure SetEnabled(AValue: Boolean); static;
  public
    /// <summary>Legt den gemeinsamen Rekorder mit dem Laden des Packages an: Erst beim ersten Messpunkt angelegt,
    /// könnten zwei Threads gleichzeitig je einen anlegen, und die Belegung fiele mitten in die Arbeit.</summary>
    class constructor CreateShared;
    /// <summary>Messung aus und den gemeinsamen Rekorder freigeben.</summary>
    class destructor DestroyShared;
    /// <summary>Gemeinsamer Rekorder; lebt vom Laden bis zum Entladen des Packages.</summary>
    class function Shared: TAtlasPluginRecorder; static;
    /// <summary>Messung an: TAtlasGuard.Timing zeigt auf Shared. Aus (Vorgabe): nil.</summary>
    class property Enabled: Boolean read FEnabled write SetEnabled;
    /// <summary>Zeitstempel für NoteActivity bzw. NoteSource; 0, wenn die Messung aus ist.</summary>
    class function StampIfEnabled: Int64; static;
    /// <summary>Messpunkt TAtlasActivity: Aktion AName begann bei AStarted (StampIfEnabled); 0 tut nichts.
    /// </summary>
    class procedure NoteActivity(const AName: string; AStarted: Int64); static;
    /// <summary>Messpunkt der Quellen: AName arbeitete seit AStarted (StampIfEnabled); 0 tut nichts.</summary>
    class procedure NoteSource(const AName: string; AStarted: Int64); static;
    /// <summary>Messpunkt TLspClient; ob der Hauptthread wartete, bestimmt der Rekorder.</summary>
    class procedure NoteRequest(const AMethod: string; AMs: Double; AOutcome: TAtlasRequestOutcome); static;
    /// <summary>Messpunkt des Einfrier-Wächters: ein gemeldeter Hänger.</summary>
    class procedure NoteHang(AAt: TDateTime; ADurationMs: Int64; const AActivity: string;
      AWithAtlas: Boolean; const AAtlas: TAtlasHangFrames); static;
  end;

implementation

uses
  System.Classes,
  System.Math,
  System.Diagnostics;

const
  cUsPerSecond = 1000000;
  cUsPerMs = 1000;

{ TAtlasCallStat }

procedure TAtlasCallStat.Add(AMs: Double; ASlow: Boolean);
begin
  Inc(Calls);
  TotalMs := TotalMs + AMs;
  if AMs > MaxMs then
  begin
    MaxMs := AMs;
  end;
  if ASlow then
  begin
    Inc(SlowCalls);
  end;
end;

function TAtlasCallStat.MeanMs: Double;
begin
  Result := 0;
  if Calls > 0 then
  begin
    Result := TotalMs / Calls;
  end;
end;

{ TAtlasRequestTiming }

function TAtlasRequestTiming.WaitedMeanMs: Double;
begin
  Result := 0;
  if WaitedCalls > 0 then
  begin
    Result := WaitedMs / WaitedCalls;
  end;
end;

{ TAtlasPluginSnapshot }

function TAtlasPluginSnapshot.BusyPercent: Double;
var
  mValue: Double;
begin
  Result := 0;
  if Length(Busy) = 0 then
  begin
    Exit;
  end;
  for mValue in Busy do
  begin
    Result := Result + mValue;
  end;
  Result := Result / Length(Busy);
end;

{ TAtlasBusyMeter }

procedure TAtlasBusyMeter.AddSecond(ASecond, AUs: Int64);
var
  mSlot: Integer;
begin
  if ASecond < FStartSecond then
  begin
    Exit;
  end;
  mSlot := ASecond mod cSeconds;
  if FSecond[mSlot] <> ASecond then
  begin
    FSecond[mSlot] := ASecond;
    FUs[mSlot] := 0;
  end;
  Inc(FUs[mSlot], AUs);
end;

procedure TAtlasBusyMeter.Reset(ANowUs: Int64);
begin
  FillChar(FUs, SizeOf(FUs), 0);
  FillChar(FSecond, SizeOf(FSecond), 0);
  FStartSecond := ANowUs div cUsPerSecond;
end;

procedure TAtlasBusyMeter.Add(AStart, AStop: Int64);
var
  mSecond, mEnd, mFrom: Int64;
begin
  mFrom := AStart;
  while mFrom < AStop do
  begin
    mSecond := mFrom div cUsPerSecond;
    mEnd := Min(AStop, (mSecond + 1) * cUsPerSecond);
    AddSecond(mSecond, mEnd - mFrom);
    mFrom := mEnd;
  end;
end;

function TAtlasBusyMeter.Values(ANowUs: Int64): TArray<Double>;
var
  mCurrent, mFirst, mSecond: Int64;
  mSlot, mIndex: Integer;
begin
  // Nur abgeschlossene Sekunden; die laufende Sekunde wäre zu niedrig.
  mCurrent := ANowUs div cUsPerSecond;
  mFirst := Max(FStartSecond, mCurrent - cSeconds);
  Result := nil;
  if mCurrent <= mFirst then
  begin
    Exit;
  end;
  SetLength(Result, mCurrent - mFirst);
  mIndex := 0;
  mSecond := mFirst;
  while mSecond < mCurrent do
  begin
    mSlot := mSecond mod cSeconds;
    Result[mIndex] := 0;
    if FSecond[mSlot] = mSecond then
    begin
      Result[mIndex] := Min(100.0, FUs[mSlot] * 100.0 / cUsPerSecond);
    end;
    Inc(mIndex);
    Inc(mSecond);
  end;
end;

{ TAtlasCallStack }

function TAtlasCallStack.Push(AStart: Int64): Integer;
begin
  Result := -1;
  if FDepth >= cMaxDepth then
  begin
    Exit;
  end;
  FFrames[FDepth] := Default(TAtlasCallFrame);
  FFrames[FDepth].Start := AStart;
  Inc(FDepth);
  Result := FDepth;
end;

function TAtlasCallStack.Pop(AToken: Integer; AStop: Int64; out AFrame: TAtlasCallFrame; out AOwnUs: Int64;
  out AOuter: Boolean): Boolean;
var
  mElapsed: Int64;
begin
  AFrame := Default(TAtlasCallFrame);
  AOwnUs := 0;
  AOuter := False;
  // Nur der oberste Aufruf; ein fremdes Zeichen (anderer Thread, voller Stapel) zählt nicht.
  Result := (AToken > 0) and (AToken = FDepth);
  if not Result then
  begin
    Exit;
  end;
  Dec(FDepth);
  AFrame := FFrames[FDepth];
  FFrames[FDepth].Activity := '';
  mElapsed := Max(Int64(0), AStop - AFrame.Start);
  AOwnUs := Max(Int64(0), mElapsed - AFrame.ChildUs);
  AOuter := FDepth = 0;
  if not AOuter then
  begin
    Inc(FFrames[FDepth - 1].ChildUs, mElapsed);
    Inc(FFrames[FDepth - 1].IdleUs, AFrame.IdleUs);
  end;
end;

procedure TAtlasCallStack.Activity(const AName: string; AUs: Int64);
begin
  if (FDepth > 0) and (AUs > FFrames[FDepth - 1].ActivityUs) then
  begin
    FFrames[FDepth - 1].ActivityUs := AUs;
    FFrames[FDepth - 1].Activity := AName;
  end;
end;

function TAtlasCallStack.TopChildUs: Int64;
begin
  Result := 0;
  if FDepth > 0 then
  begin
    Result := FFrames[FDepth - 1].ChildUs;
  end;
end;

procedure TAtlasCallStack.Waited(AChildUsBefore, AUs: Int64);
begin
  if (FDepth = 0) or (AUs <= 0) then
  begin
    Exit;
  end;
  // Aufrufe im Dialog sind darin enthalten; sie zählen für sich, aber nicht doppelt.
  FFrames[FDepth - 1].ChildUs := AChildUsBefore + AUs;
  Inc(FFrames[FDepth - 1].IdleUs, AUs);
end;

{ TAtlasModalWatch }

procedure TAtlasModalWatch.Opened(const AStack: TAtlasCallStack; ANowUs: Int64);
begin
  Inc(FDepth);
  if FDepth = 1 then
  begin
    FStart := ANowUs;
    FFrame := AStack.Depth;
    FChildUs := AStack.TopChildUs;
  end;
end;

procedure TAtlasModalWatch.Closed(var AStack: TAtlasCallStack; ANowUs: Int64);
begin
  if FDepth = 0 then
  begin
    Exit;
  end;
  Dec(FDepth);
  // Nur, wenn noch derselbe Aufruf oben steht, der den Dialog geöffnet hat.
  if (FDepth = 0) and (FFrame > 0) and (AStack.Depth = FFrame) then
  begin
    AStack.Waited(FChildUs, ANowUs - FStart);
  end;
end;

procedure TAtlasModalWatch.Reset;
begin
  FDepth := 0;
end;

{ TAtlasMessageLoop }

class function TAtlasMessageLoop.Change(AMessage: Cardinal): Integer;
begin
  case AMessage of
    cEnterMenuLoop, cEnterSizeMove:
      Result := 1;
    cExitMenuLoop, cExitSizeMove:
      Result := -1;
  else
    Result := 0;
  end;
end;

{ TAtlasPluginRecorder }

function StopwatchMicros: Int64;
begin
  Result := Round(TStopwatch.GetTimeStamp * (cUsPerSecond / TStopwatch.Frequency));
end;

function CurrentIsMainThread: Boolean;
begin
  Result := TThread.CurrentThread.ThreadID = MainThreadID;
end;

function LocalNow: TDateTime;
begin
  Result := Now;
end;

{ TAtlasPluginRecorder }

constructor TAtlasPluginRecorder.Create(const AClock: TAtlasMicroClock; const ANow: TFunc<TDateTime>;
  const AIsMainThread: TFunc<Boolean>);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FClock := AClock;
  FNow := ANow;
  FIsMainThread := AIsMainThread;
  FSlow := TList<TAtlasSlowCall>.Create;
  FRequests := TDictionary<string, TAtlasRequestTiming>.Create;
  FSources := TDictionary<string, TAtlasSourceTiming>.Create;
  FHangs := TList<TAtlasHangEntry>.Create;
  FThresholdMs := cDefaultThresholdMs;
  Reset;
end;

constructor TAtlasPluginRecorder.Create;
begin
  Create(StopwatchMicros, LocalNow, CurrentIsMainThread);
end;

destructor TAtlasPluginRecorder.Destroy;
begin
  if TAtlasGuard.Timing = Self then
  begin
    TAtlasGuard.Timing := nil;
  end;
  FHangs.Free;
  FSources.Free;
  FRequests.Free;
  FSlow.Free;
  FLock.Free;
  inherited;
end;

procedure TAtlasPluginRecorder.SetThresholdMs(AValue: Integer);
begin
  FLock.Enter;
  try
    FThresholdMs := EnsureRange(AValue, cMinThresholdMs, cMaxThresholdMs);
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasPluginRecorder.SetPaused(AValue: Boolean);
begin
  FLock.Enter;
  try
    FPaused := AValue;
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

function TAtlasPluginRecorder.Enter: Integer;
begin
  Result := -1;
  if FIsMainThread() and not FPaused then
  begin
    Result := FStack.Push(FClock());
  end;
end;

procedure TAtlasPluginRecorder.Leave(AFeature: TAtlasFeature; AToken: Integer);
var
  mStop, mOwn: Int64;
  mFrame: TAtlasCallFrame;
  mOuter: Boolean;
begin
  if AToken <= 0 then
  begin
    Exit;
  end;
  mStop := FClock();
  if FStack.Pop(AToken, mStop, mFrame, mOwn, mOuter) then
  begin
    RecordCall(AFeature, mFrame, mOwn, mStop, mOuter);
  end;
end;

procedure TAtlasPluginRecorder.ProviderSlow(const AName: string);
var
  mSource: TAtlasSourceTiming;
begin
  FLock.Enter;
  try
    if FPaused then
    begin
      Exit;
    end;
    if not FSources.TryGetValue(AName, mSource) then
    begin
      mSource := Default(TAtlasSourceTiming);
      mSource.Name := AName;
    end;
    Inc(mSource.Slow);
    FSources.AddOrSetValue(AName, mSource);
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasPluginRecorder.ModalBegin;
begin
  if FIsMainThread() then
  begin
    FModal.Opened(FStack, FClock());
  end;
end;

procedure TAtlasPluginRecorder.ModalEnd;
begin
  if FIsMainThread() then
  begin
    FModal.Closed(FStack, FClock());
  end;
end;

procedure TAtlasPluginRecorder.AddSlow(AFeature: TAtlasFeature; const AActivity: string; AMs: Double);
var
  mCall: TAtlasSlowCall;
begin
  mCall := Default(TAtlasSlowCall);
  mCall.At := FNow();
  mCall.Feature := AFeature;
  mCall.Activity := AActivity;
  mCall.Ms := AMs;
  if FSlow.Count >= cSlowCapacity then
  begin
    FSlow.Delete(0);
  end;
  FSlow.Add(mCall);
end;

procedure TAtlasPluginRecorder.RecordCall(AFeature: TAtlasFeature; const AFrame: TAtlasCallFrame;
  AOwnUs, AStop: Int64; AOuter: Boolean);
var
  mMs: Double;
  mSlow: Boolean;
begin
  mMs := AOwnUs / cUsPerMs;
  FLock.Enter;
  try
    mSlow := mMs >= FThresholdMs;
    FFeatures[AFeature].Add(mMs, mSlow);
    if mSlow then
    begin
      AddSlow(AFeature, AFrame.Activity, mMs);
    end;
    if AOuter then
    begin
      FBusy.Add(AFrame.Start, Max(AFrame.Start, AStop - AFrame.IdleUs));
    end;
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

function TAtlasPluginRecorder.Stamp: Int64;
begin
  Result := FClock();
end;

function TAtlasPluginRecorder.OnMainThread: Boolean;
begin
  Result := FIsMainThread();
end;

procedure TAtlasPluginRecorder.ActivityDone(const AName: string; AStarted: Int64);
begin
  if FIsMainThread() then
  begin
    FStack.Activity(AName, FClock() - AStarted);
  end;
end;

procedure TAtlasPluginRecorder.RequestDone(const AMethod: string; AMs: Double; AOutcome: TAtlasRequestOutcome;
  AMainThread: Boolean);
var
  mRequest: TAtlasRequestTiming;
begin
  FLock.Enter;
  try
    if FPaused then
    begin
      Exit;
    end;
    if not FRequests.TryGetValue(AMethod, mRequest) then
    begin
      mRequest := Default(TAtlasRequestTiming);
      mRequest.Method := AMethod;
    end;
    mRequest.Stat.Add(AMs, AMs >= FThresholdMs);
    if AMainThread then
    begin
      mRequest.WaitedMs := mRequest.WaitedMs + AMs;
      Inc(mRequest.WaitedCalls);
    end;
    if AOutcome = TAtlasRequestOutcome.TimedOut then
    begin
      Inc(mRequest.TimedOut);
    end
    else if AOutcome = TAtlasRequestOutcome.Cancelled then
    begin
      Inc(mRequest.Cancelled);
    end
    else if AOutcome = TAtlasRequestOutcome.Failed then
    begin
      Inc(mRequest.Failed);
    end;
    FRequests.AddOrSetValue(AMethod, mRequest);
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasPluginRecorder.SourceDone(const AName: string; AMs: Double);
var
  mSource: TAtlasSourceTiming;
begin
  FLock.Enter;
  try
    if FPaused then
    begin
      Exit;
    end;
    if not FSources.TryGetValue(AName, mSource) then
    begin
      mSource := Default(TAtlasSourceTiming);
      mSource.Name := AName;
    end;
    mSource.Stat.Add(AMs, AMs >= FThresholdMs);
    FSources.AddOrSetValue(AName, mSource);
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasPluginRecorder.HangDone(const AHang: TAtlasHangEntry);
begin
  FLock.Enter;
  try
    if FPaused then
    begin
      Exit;
    end;
    if FHangs.Count >= cHangCapacity then
    begin
      FHangs.Delete(0);
    end;
    FHangs.Add(AHang);
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasPluginRecorder.Reset;
var
  mFeature: TAtlasFeature;
begin
  FLock.Enter;
  try
    for mFeature := Low(TAtlasFeature) to High(TAtlasFeature) do
    begin
      FFeatures[mFeature] := Default(TAtlasCallStat);
    end;
    FSlow.Clear;
    FRequests.Clear;
    FSources.Clear;
    FHangs.Clear;
    FBusy.Reset(FClock());
    FModal.Reset;
    FSince := FNow();
    Inc(FVersion);
  finally
    FLock.Leave;
  end;
end;

class function TAtlasPluginRecorder.ValuesOf<T>(ADictionary: TDictionary<string, T>): TArray<T>;
var
  mPair: TPair<string, T>;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ADictionary.Count);
  mIndex := 0;
  for mPair in ADictionary do
  begin
    Result[mIndex] := mPair.Value;
    Inc(mIndex);
  end;
end;

function TAtlasPluginRecorder.Snapshot: TAtlasPluginSnapshot;
var
  mFeature: TAtlasFeature;
  mCount: Integer;
begin
  Result := Default(TAtlasPluginSnapshot);
  FLock.Enter;
  try
    Result.Since := FSince;
    Result.ThresholdMs := FThresholdMs;
    Result.Paused := FPaused;
    SetLength(Result.Features, Ord(High(TAtlasFeature)) + 1);
    mCount := 0;
    for mFeature := Low(TAtlasFeature) to High(TAtlasFeature) do
    begin
      if FFeatures[mFeature].Calls > 0 then
      begin
        Result.Features[mCount].Feature := mFeature;
        Result.Features[mCount].Stat := FFeatures[mFeature];
        Inc(mCount);
      end;
    end;
    SetLength(Result.Features, mCount);
    Result.Slow := FSlow.ToArray;
    Result.Requests := ValuesOf<TAtlasRequestTiming>(FRequests);
    Result.Sources := ValuesOf<TAtlasSourceTiming>(FSources);
    Result.Hangs := FHangs.ToArray;
    Result.Busy := FBusy.Values(FClock());
  finally
    FLock.Leave;
  end;
end;

function TAtlasPluginRecorder.Version: Integer;
begin
  // Nur lesen: Geändert wird der Zähler unter der Sperre.
  Result := TInterlocked.Add(FVersion, 0);
end;

{ TAtlasPluginTimings }

class constructor TAtlasPluginTimings.CreateShared;
begin
  FShared := TAtlasPluginRecorder.Create;
end;

class destructor TAtlasPluginTimings.DestroyShared;
begin
  Enabled := False;
  FreeAndNil(FShared);
end;

class procedure TAtlasPluginTimings.SetEnabled(AValue: Boolean);
begin
  if AValue then
  begin
    TAtlasGuard.Timing := Shared;
  end
  else if (FShared <> nil) and (TAtlasGuard.Timing = FShared) then
  begin
    TAtlasGuard.Timing := nil;
  end;
  FEnabled := AValue;
end;

class function TAtlasPluginTimings.Shared: TAtlasPluginRecorder;
begin
  Result := FShared;
end;

class function TAtlasPluginTimings.StampIfEnabled: Int64;
begin
  Result := 0;
  if FEnabled then
  begin
    Result := Shared.Stamp;
  end;
end;

class procedure TAtlasPluginTimings.NoteActivity(const AName: string; AStarted: Int64);
begin
  if FEnabled and (AStarted <> 0) then
  begin
    Shared.ActivityDone(AName, AStarted);
  end;
end;

class procedure TAtlasPluginTimings.NoteSource(const AName: string; AStarted: Int64);
var
  mShared: TAtlasPluginRecorder;
begin
  if FEnabled and (AStarted <> 0) then
  begin
    mShared := Shared;
    mShared.SourceDone(AName, Max(Int64(0), mShared.Stamp - AStarted) / cUsPerMs);
  end;
end;

class procedure TAtlasPluginTimings.NoteRequest(const AMethod: string; AMs: Double; AOutcome: TAtlasRequestOutcome);
var
  mShared: TAtlasPluginRecorder;
begin
  if FEnabled then
  begin
    mShared := Shared;
    mShared.RequestDone(AMethod, AMs, AOutcome, mShared.OnMainThread);
    // Hat der Hauptthread gewartet, steht die Anfrage als Aktion beim langsamen Aufruf.
    if mShared.OnMainThread then
    begin
      mShared.ActivityDone(AMethod, mShared.Stamp - Round(AMs * cUsPerMs));
    end;
  end;
end;

class procedure TAtlasPluginTimings.NoteHang(AAt: TDateTime; ADurationMs: Int64; const AActivity: string;
  AWithAtlas: Boolean; const AAtlas: TAtlasHangFrames);
var
  mHang: TAtlasHangEntry;
begin
  if not FEnabled then
  begin
    Exit;
  end;
  mHang.At := AAt;
  mHang.DurationMs := ADurationMs;
  mHang.Activity := AActivity;
  mHang.WithAtlas := AWithAtlas;
  mHang.Atlas := AAtlas;
  mHang.Atlas.Frames := Copy(AAtlas.Frames);
  Shared.HangDone(mHang);
end;

end.
