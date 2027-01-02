/// <summary>Einfrier-Wächter: ein Hintergrund-Thread misst, ob der Hauptthread antwortet, und hält Hänger
/// fest.</summary>
/// <remarks>
/// Einfrier-Wächter (#501): Ein Hintergrund-Thread schickt alle 100 ms eine
/// Nachricht an ein Fenster des Hauptthreads und wartet auf die Antwort.
/// Die Messnachricht geht als gesendete Nachricht (SendNotifyMessage), nicht
/// über die Warteschlange: Eigene Nachrichtenschleifen wie die der
/// ActionBand-Menüs der IDE (Hauptmenü, Kontextmenüs im IDE-Stil) holen nur
/// Eingaben ab und warten sonst; eine gepostete Nachricht blieb liegen, solange
/// ein Menü offen war, und jedes offene Menü zählte als Hänger. Gesendete
/// Nachrichten arbeitet jede Schleife beim Warten ab; hängt der Hauptthread
/// wirklich (rechnet, wartet auf Platte oder Sperre), bleibt die Antwort aus.
/// Die Schwelle liest der Hauptthread über eine eigene, gepostete Nachricht in
/// seiner gewöhnlichen Schleife, nicht mitten in einer fremden.
/// Bleibt sie über die Schwelle aus, hält er den Hauptthread kurz an, kopiert
/// Register und Stapel in einen vorab angelegten Puffer (kein Speicher, keine
/// Sperren, solange der Hauptthread steht) und lässt ihn weiterlaufen. Nach
/// dem Ende des Hängers wertet der Wächter-Thread die Kopie aus (Module, Rahmen,
/// Atlas-Rahmen); gemeldet wird über OnHang im Hauptthread.
/// Welche Funktion für den Hänger einsteht, sagt nicht der Augenblick an der Schwelle, sondern der größte Anteil an
/// seiner Dauer (TAtlasHangShare): Sonst trüge eine Funktion, die mitten in einer langen Arbeit der IDE kurz läuft,
/// deren ganze Zeit.
/// Der Wächter arbeitet im Hauptthread nur die Antwort auf die Messnachricht.
/// Gemessen wird erst, wenn die Nachrichtenschleife nach dem Laden frei ist;
/// das Laden der übrigen Packages beim Start ist kein Hänger (die Startzeit
/// samt Anteilen von Atlas meldet die Composition). Ebenso das
/// Beenden: ohne sichtbares Hauptfenster oder nach Application.Terminate wird
/// nichts gemeldet.
/// Während die IDE übersetzt (SetCompiling), misst der Wächter nicht: Der
/// Compiler belegt den Hauptthread bei jeder größeren Unit länger als die
/// Schwelle, das ist kein Hänger. Angehalten und ausgewertet werden darf der
/// Hauptthread dann nicht, denn die Meldung liefe in der Nachrichtenschleife
/// des Fortschrittsdialogs mitten im Compile (Map-Datei, Server,
/// Meldungsfenster), und der Compiler der IDE verträgt das nicht (interne
/// Fehler F2084 beim Erzeugen). Ein schon festgehaltener Hänger wird dann
/// verworfen. Bleibt das Ende eines Compiles aus, misst der Wächter nach
/// cMaxCompileMs wieder.</remarks>
unit Atlas.Vcl.Diagnostics.Watchdog;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Plugin.Diagnostics.Hangs;

type
  TAtlasHangProc = reference to procedure(const AHang: TAtlasHang);

  TAtlasWatchdog = class
  private const
    cWM_ATLAS_PING = WM_APP + $4A1;
    cWM_ATLAS_STARTUP = WM_APP + $4A2;
    cWM_ATLAS_THRESHOLD = WM_APP + $4A3;
    /// <summary>So oft liest der Hauptthread die Schwelle neu (Änderung in den Optionen).</summary>
    cThresholdEveryMs = 2000;
    cPeriodMs = 100;
    /// <summary>Längstens so lange gilt ein gemeldeter Compile; danach misst der Wächter wieder.</summary>
    cMaxCompileMs = 30 * 60 * 1000;
    // 512 KB unter x64: Ruft Atlas eine lange Arbeit der IDE auf, liegt sein Rahmen tief (#1989).
    cStackWords = 65536;
  private type
    TWatchThread = class(TThread)
    private
      FOwner: TAtlasWatchdog;
      /// <summary>Eigener Rahmen je Bericht: Der Thread arbeitet weiter, während der Hauptthread meldet.</summary>
      procedure Report(const AHang: TAtlasHang; const AAddresses: TArray<UInt64>);
      /// <summary>Rahmen und Atlas-Rahmen zum Abzug AAddresses; im Wächter-Thread, nachdem der Hänger vorbei ist.
      /// </summary>
      class function Evaluate(const AHang: TAtlasHang; const AAddresses: TArray<UInt64>): TAtlasHang; static;
      /// <summary>Wartet auf die Antwort zu ASeq; hält dabei einmal den Hänger fest (True).</summary>
      function AwaitPong(ASeq: Integer; ASentAt: Int64; out AHang: TAtlasHang): Boolean;
    protected
      procedure Execute; override;
    end;
  private
    FWindow: HWND;
    FThread: TWatchThread;
    FWake: TEvent;
    FMainThread: THandle;
    FPong: Integer;
    FStarted: Integer;
    FThresholdMs: Integer;
    // 1, solange eine Nachricht zum Lesen der Schwelle unterwegs ist; aus beiden Threads.
    FThresholdPending: Integer;
    // Beginn des laufenden Compiles (NowMs) oder 0; aus beiden Threads gelesen.
    FCompilingSince: Int64;
    FOnHang: TAtlasHangProc;
    FThresholdFunc: TFunc<Integer>;
    // Kopie beim Hänger; nur im Wächter-Thread beschrieben, vor dem Anhalten angelegt.
    FStack: array[0..cStackWords - 1] of NativeUInt;
    FStackCount: Integer;
    FIP: NativeUInt;
    // GetThreadContext verlangt unter x64 einen auf 16 Byte ausgerichteten TContext.
    FContextBuffer: TBytes;
    /// <summary>Fensterprozedur im Hauptthread: Antwort auf die Messnachricht, neue Schwelle und Start der
    /// IDE.</summary>
    procedure WndProc(var AMessage: TMessage);
    /// <summary>Hält den Hauptthread kurz an und kopiert Befehlszeiger und Stack.</summary>
    procedure Capture;
    /// <summary>Adressen des letzten Hängers: Befehlszeiger, danach der Stack.</summary>
    function TakeAddresses: TArray<UInt64>;
    /// <summary>Millisekunden aus dem Hochleistungszähler.</summary>
    class function NowMs: Int64; static;
    /// <summary>Art des Vordergrundfensters (TAtlasHangWindow.Kind), ohne Titel.</summary>
    class function ForegroundWindowKind: string; static;
    /// <summary>Übersetzt die IDE gerade (höchstens cMaxCompileMs lang)? Aus jedem Thread.</summary>
    function Compiling: Boolean;
    /// <summary>Im Wächter-Thread: Schwelle neu lesen lassen, wenn keine Anfrage mehr unterwegs ist.</summary>
    procedure RequestThreshold;
  public
    /// <summary>AThreshold liefert die Schwelle (im Hauptthread gelesen).</summary>
    constructor Create(const AThreshold: TFunc<Integer>);
    destructor Destroy; override;
    /// <summary>Zeitpunkt in ms (monoton), etwa für Startzeit und Ladezeit der Packages.</summary>
    class function Timestamp: Int64; static;
    /// <summary>Im Hauptthread bei Beginn (True) und Ende (False) eines Compiles der IDE.</summary>
    procedure SetCompiling(AOn: Boolean);
    /// <summary>Im Hauptthread nach dem Ende eines Hängers über der Schwelle.</summary>
    property OnHang: TAtlasHangProc read FOnHang write FOnHang;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.HangShare,
  Atlas.Plugin.Diagnostics.RunningFeature,
  Atlas.Vcl.Diagnostics.GuiHandles,
  Atlas.Plugin.Diagnostics.StackCapture,
  Atlas.Vcl.Diagnostics.PluginTimings,
  System.Diagnostics,
  System.Math,
  Vcl.Forms;

/// <summary>IDE läuft normal: Hauptfenster sichtbar, nicht im Beenden. Liest nur Felder, aus jedem Thread.</summary>
function Running: Boolean;
begin
  Result := not Application.Terminated and (Application.MainForm <> nil) and Application.MainForm.Visible;
end;

{ TAtlasWatchdog.TWatchThread }

procedure TAtlasWatchdog.TWatchThread.Execute;
var
  mSeq: Integer;
  mSentAt: Int64;
  mCaptured: Boolean;
  mHang: TAtlasHang;
  mThresholdAt: Int64;
begin
  try
    NameThreadForDebugging('Atlas.Watchdog');
    mSeq := 0;
    mThresholdAt := 0;
    while not Terminated do
    begin
      if TInterlocked.CompareExchange(FOwner.FStarted, 0, 0) = 0 then
      begin
        FOwner.FWake.WaitFor(cPeriodMs);
        Continue;
      end;
      Inc(mSeq);
      mSentAt := NowMs;
      if mSentAt - mThresholdAt >= cThresholdEveryMs then
      begin
        mThresholdAt := mSentAt;
        FOwner.RequestThreshold;
      end;
      // Gesendet, nicht gepostet: Auch Schleifen, die nur Eingaben abholen (offenes Menü), antworten.
      if not SendNotifyMessage(FOwner.FWindow, cWM_ATLAS_PING, WPARAM(mSeq), 0) then
      begin
        FOwner.FWake.WaitFor(cPeriodMs);
        Continue;
      end;
      mCaptured := AwaitPong(mSeq, mSentAt, mHang);
      if Terminated then
      begin
        Break;
      end;
      if mCaptured and Running then
      begin
        mHang.DurationMs := NowMs - mSentAt;
        Report(mHang, FOwner.TakeAddresses);
      end;
      FOwner.FWake.WaitFor(cPeriodMs);
    end;
  except
    // Der Wächter selbst darf die IDE nie stören (#493).
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Watchdog, E);
  end;
end;

procedure TAtlasWatchdog.TWatchThread.Report(const AHang: TAtlasHang; const AAddresses: TArray<UInt64>);
var
  mHang: TAtlasHang;
begin
  // Auswerten hier im Wächter-Thread, nicht im Hauptthread: Module aufzählen, PE-Köpfe und Map-Dateien lesen
  // dauerte dort selbst über eine halbe Sekunde und galt als neuer Hänger mit Atlas im Stapel. Der Hänger ist
  // vorbei (die Antwort kam), der Hauptthread läuft also; die Ladersperre ist frei.
  mHang := Evaluate(AHang, AAddresses);
  Queue(
    procedure
    begin
      // Hat inzwischen ein Compile begonnen, liefe die Meldung in seiner Nachrichtenschleife: verwerfen.
      if FOwner.Compiling then
      begin
        Exit;
      end;
      if Assigned(FOwner.FOnHang) then
      begin
        FOwner.FOnHang(mHang);
      end;
    end);
end;

class function TAtlasWatchdog.TWatchThread.Evaluate(const AHang: TAtlasHang;
  const AAddresses: TArray<UInt64>): TAtlasHang;
const
  // Oberster Atlas-Rahmen und so viele Aufrufer darunter.
  cAtlasFrames = 4;
var
  mModules: TArray<TAtlasModuleRange>;
  mAtlas: TArray<string>;
begin
  Result := AHang;
  try
    // Rahmen im Atlas-Modul mit Unit, Routine und Zeile, wenn die Map-Datei neben der BPL liegt.
    mModules := TAtlasIdeStackCapture.Modules;
    Result.Frames := TAtlasIdeStackCapture.Symbolize(TAtlasStackScan.Frames(AAddresses, mModules));
    // Ob Atlas beteiligt ist, entscheidet der ganze Abzug, nicht nur die angezeigten Rahmen. Der Hook der
    // Nachrichtenschleifen reicht nur durch und zählt nicht (#3504).
    // Mit seinen Atlas-Aufrufern: Liegt der oberste Rahmen tief in der RTL, sagen erst sie, wer ihn auslöste.
    mAtlas := TAtlasStackScan.AllIn(AAddresses, mModules, 'Atlas',
      TArray<TAtlasCodeRange>.Create(TAtlasIdePluginTimings.HookCode), cAtlasFrames);
    if mAtlas <> nil then
    begin
      mAtlas := TAtlasIdeStackCapture.Symbolize(mAtlas);
      Result.AtlasFrame := mAtlas[0];
      Result.AtlasCallers := Copy(mAtlas, 1, Length(mAtlas) - 1);
    end;
  except
    // Ein Modul, das gerade entladen wird, darf den Wächter nicht beenden: Hänger ohne Rahmen melden.
    on E: Exception do
    begin
      Result.Frames := nil;
      Result.AtlasFrame := '';
      Result.AtlasCallers := nil;
      TAtlasGuard.Log('Watchdog, evaluating a hang: ' + TAtlasGuard.ErrorText(E));
    end;
  end;
end;

function TAtlasWatchdog.TWatchThread.AwaitPong(ASeq: Integer; ASentAt: Int64; out AHang: TAtlasHang): Boolean;
const
  cPollMs = 25;
var
  mShare: TAtlasHangShare;
  mFeature: TAtlasFeature;
  mRuns: Boolean;
begin
  Result := False;
  AHang := Default(TAtlasHang);
  mShare := TAtlasHangShare.StartedAt(ASentAt);
  while not Terminated and (TInterlocked.CompareExchange(FOwner.FPong, 0, 0) <> ASeq) do
  begin
    FOwner.FWake.WaitFor(cPollMs);
    mRuns := TAtlasRunningFeature.Current(mFeature);
    mShare.Look(mRuns, mFeature, TAtlasRunningFeature.InCommand, NowMs);
    if not Result and (NowMs - ASentAt >= TInterlocked.CompareExchange(FOwner.FThresholdMs, 0, 0)) and Running and
      not FOwner.Compiling then
    begin
      Result := True;
      AHang.At := Now;
      AHang.Activity := TAtlasActivity.Running;
      AHang.Window := ForegroundWindowKind;
      FOwner.Capture;
      // Nach dem Abzug: Der Stapel soll den Augenblick der Schwelle zeigen.
      AHang.Handles := TAtlasIdeGuiHandles.Measure;
    end;
  end;
  AHang.HasFeature := mShare.Largest(NowMs, AHang.Feature, AHang.FeatureMs);
  AHang.Command := AHang.HasFeature and mShare.MostlyCommand(AHang.Feature);
end;

{ TAtlasWatchdog }

constructor TAtlasWatchdog.Create(const AThreshold: TFunc<Integer>);
const
  cDefaultThresholdMs = 500;
  // CONTEXT braucht unter Win64 16-Byte-Ausrichtung
  cContextAlign = 16;
begin
  inherited Create;
  FThresholdFunc := AThreshold;
  FThresholdMs := cDefaultThresholdMs;
  if Assigned(FThresholdFunc) then
  begin
    FThresholdMs := FThresholdFunc();
  end;
  FWake := TEvent.Create(nil, False, False, '');
  SetLength(FContextBuffer, SizeOf(TContext) + cContextAlign);
  FWindow := AllocateHWnd(WndProc);
  // Echter Handle des Hauptthreads (der Konstruktor läuft dort); GetCurrentThread ist nur ein Platzhalter.
  if not DuplicateHandle(GetCurrentProcess, GetCurrentThread, GetCurrentProcess, @FMainThread, 0, False,
    DUPLICATE_SAME_ACCESS) then
  begin
    FMainThread := 0;
  end;
  PostMessage(FWindow, cWM_ATLAS_STARTUP, 0, 0);
  FThread := TWatchThread.Create(True);
  FThread.FOwner := Self;
  FThread.FreeOnTerminate := False;
  FThread.Start;
end;

destructor TAtlasWatchdog.Destroy;
begin
  // Innerhalb von 1 s beenden: Der Thread wartet höchstens 100 ms am Stück.
  if FThread <> nil then
  begin
    FThread.Terminate;
    FWake.SetEvent;
    FThread.WaitFor;
    // Gemeldete, noch wartende Hänger liefen sonst nach dem Freigeben mit FOwner im Hauptthread.
    TThread.RemoveQueuedEvents(FThread);
    FreeAndNil(FThread);
  end;
  if FWindow <> 0 then
  begin
    DeallocateHWnd(FWindow);
  end;
  if FMainThread <> 0 then
  begin
    CloseHandle(FMainThread);
  end;
  FWake.Free;
  inherited;
end;

procedure TAtlasWatchdog.WndProc(var AMessage: TMessage);
begin
  try
    case AMessage.Msg of
      // Kommt auch mitten in fremden Schleifen an: nur die Antwort, sonst nichts.
      cWM_ATLAS_PING:
        TInterlocked.Exchange(FPong, Integer(AMessage.WParam));
      // Die Schwelle kann sich in den Optionen ändern; hier im Hauptthread in der gewöhnlichen Schleife lesen.
      cWM_ATLAS_THRESHOLD:
        begin
          TInterlocked.Exchange(FThresholdPending, 0);
          if Assigned(FThresholdFunc) then
          begin
            TInterlocked.Exchange(FThresholdMs, FThresholdFunc());
          end;
        end;
      cWM_ATLAS_STARTUP:
        TInterlocked.Exchange(FStarted, 1);
    else
      AMessage.Result := DefWindowProc(FWindow, AMessage.Msg, AMessage.WParam, AMessage.LParam);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Watchdog, E);
  end;
end;

procedure TAtlasWatchdog.RequestThreshold;
begin
  // Höchstens eine Anfrage in der Warteschlange, auch wenn ein Menü sie lange liegen lässt.
  if TInterlocked.CompareExchange(FThresholdPending, 1, 0) = 0 then
  begin
    if not PostMessage(FWindow, cWM_ATLAS_THRESHOLD, 0, 0) then
    begin
      TInterlocked.Exchange(FThresholdPending, 0);
    end;
  end;
end;

procedure TAtlasWatchdog.Capture;
const
  cAlignMask = 15;
var
  mContext: PContext;
  mStackPointer, mLimit: NativeUInt;
  mInfo: TMemoryBasicInformation;
begin
  mContext := PContext((NativeUInt(@FContextBuffer[0]) + cAlignMask) and not NativeUInt(cAlignMask));
  FStackCount := 0;
  FIP := 0;
  if FMainThread = 0 then
  begin
    Exit;
  end;
  // Während der Hauptthread steht: nichts anfordern, nichts sperren, nur kopieren.
  if SuspendThread(FMainThread) = DWORD(-1) then
  begin
    Exit;
  end;
  try
    FillChar(mContext^, SizeOf(TContext), 0);
    mContext.ContextFlags := CONTEXT_CONTROL;
    if not GetThreadContext(FMainThread, mContext^) then
    begin
      Exit;
    end;
    {$IFDEF CPUX64}
    mStackPointer := mContext.Rsp;
    FIP := mContext.Rip;
    {$ELSE}
    mStackPointer := mContext.Esp;
    FIP := mContext.Eip;
    {$ENDIF}
    if VirtualQuery(Pointer(mStackPointer), mInfo, SizeOf(mInfo)) = 0 then
    begin
      Exit;
    end;
    mLimit := NativeUInt(mInfo.BaseAddress) + mInfo.RegionSize;
    FStackCount := (mLimit - mStackPointer) div SizeOf(NativeUInt);
    if FStackCount > cStackWords then
    begin
      FStackCount := cStackWords;
    end;
    Move(Pointer(mStackPointer)^, FStack[0], FStackCount * SizeOf(NativeUInt));
  finally
    ResumeThread(FMainThread);
  end;
end;

function TAtlasWatchdog.TakeAddresses: TArray<UInt64>;
var
  mIndex: Integer;
begin
  SetLength(Result, FStackCount + 1);
  Result[0] := FIP;
  for mIndex := 0 to FStackCount - 1 do
  begin
    Result[mIndex + 1] := FStack[mIndex];
  end;
end;

procedure TAtlasWatchdog.SetCompiling(AOn: Boolean);
var
  mSince: Int64;
begin
  mSince := 0;
  if AOn then
  begin
    // 0 heißt „kein Compile“; die monotone Uhr ist nach dem Start nie 0, sicher ist sicher.
    mSince := Max(NowMs, 1);
  end;
  TInterlocked.Exchange(FCompilingSince, mSince);
end;

function TAtlasWatchdog.Compiling: Boolean;
var
  mSince: Int64;
begin
  mSince := TInterlocked.Read(FCompilingSince);
  Result := (mSince <> 0) and (NowMs - mSince < cMaxCompileMs);
end;

class function TAtlasWatchdog.NowMs: Int64;
begin
  Result := TStopwatch.GetTimeStamp div (TStopwatch.Frequency div 1000);
end;

class function TAtlasWatchdog.ForegroundWindowKind: string;
var
  mWindow: HWND;
  mProcess: DWORD;
  mBuffer: array[0..255] of Char;
  mLength_: Integer;
  mClassName: string;
begin
  // Klasse und Prozess, nie der Titel (Projekt- und Formularnamen, fremde Programme); beide Abfragen schicken
  // keine Nachricht an das (hängende) Fenster.
  Result := '';
  mWindow := GetForegroundWindow;
  if mWindow = 0 then
  begin
    Exit;
  end;
  mProcess := 0;
  GetWindowThreadProcessId(mWindow, mProcess);
  mClassName := '';
  mLength_ := GetClassName(mWindow, mBuffer, Length(mBuffer));
  if mLength_ > 0 then
  begin
    SetString(mClassName, PChar(@mBuffer[0]), mLength_);
  end;
  Result := TAtlasHangWindow.Kind(mClassName, mProcess = GetCurrentProcessId);
end;

class function TAtlasWatchdog.Timestamp: Int64;
begin
  Result := NowMs;
end;

end.