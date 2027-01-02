/// <summary>Speicherverlauf beim Debuggen in der IDE: Werte des Prozesses regelmäßig messen und im Fenster
/// zeigen.</summary>
/// <remarks>
/// Speicherverlauf beim Debuggen (#858) in der IDE:
///   - Zuhörer der Debug-Sitzung (TAtlasIdeDebugSession): Der Start einer
///     Sitzung leert den Verlauf und öffnet den Prozess
///     (IAtlasMemoryCounters), das Ende schließt ihn; der Verlauf bleibt bis
///     zur nächsten Sitzung stehen.
///   - Ein Zeitgeber im Hauptthread misst alle debug.memoryTimeline.intervalMs
///     (Vorgabe 1 s) privaten Speicher, Arbeitssatz, Handles, GDI- und
///     USER-Objekte. Jede Messung kostet wenige Mikrosekunden; ein eigener
///     Thread lohnt nicht und bräuchte für das Fenster ohnehin den Hauptthread.
///   - Jeder Halt setzt eine Marke (Exception rot, sonst gedämpft) und misst
///     sofort, damit der Wert am Haltepunkt im Verlauf steht.
///   - Fenster „Atlas: Speicher“ (Befehl Atlas.DebugMemory): Linie je Reihe,
///     Bereich wählen zeigt den Zuwachs, „Marke setzen“, „CSV kopieren“,
///     „Leeren“.
///   - Mit debug.memoryTimeline.objectCount (experimentell) darunter „Objekte
///     zählen“ (TAtlasIdeDebugObjectCount).
/// Ohne debug.memoryTimeline misst Atlas nichts und meldet keinen Zuhörer an.
/// Gesichert über TAtlasFeature.Debugger. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.MemoryTimeline;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Contract.Memory,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryFrame,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryWindow,
  Atlas.IDE.Debugger.Debug.Hosting.ObjectCount;

type
  TAtlasIdeDebugMemoryTimeline = class
  private
    FDebug: TAtlasDebugContext;
    FMemoryWindow: TAtlasIdeDebugMemoryWindow;
    FObjectCount: TAtlasIdeDebugObjectCount;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugMemoryTimeline;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugMemoryTimeline);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugEnded; override;
    end;
    /// <summary>Besitzer des Zeitgebers (OnTimer braucht eine Methode eines Objekts).</summary>
    TTicker = class
    private
      FOwner: TAtlasIdeDebugMemoryTimeline;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugMemoryTimeline);
      /// <summary>Zeitgeber: nimmt einen Messwert.</summary>
      procedure Tick(Sender: TObject);
    end;
    TSessionState = record
      /// <summary>GetTickCount64 beim Start der Sitzung.</summary>
      StartTicks: UInt64;
      /// <summary>Nummer der nächsten eigenen Marke.</summary>
      NextMark: Integer;
      /// <summary>„nicht lesbar“ schon gemeldet (einmal je Sitzung).</summary>
      Reported: Boolean;
    end;
  private
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FTimeline: IAtlasMemoryTimeline;
    FCounters: IAtlasMemoryCounters;
    FSession: TSessionState;
    FMessage: TProc<string>;
    /// <summary>Millisekunden seit Beginn der Sitzung.</summary>
    function NowMs: Int64;
    /// <summary>Prozess der Sitzung öffnen, falls noch nicht offen; False, wenn es (noch) nicht geht.</summary>
    function EnsureOpen: Boolean;
    /// <summary>Eine Messung aufnehmen und das Fenster auffrischen.</summary>
    procedure Sample;
    /// <summary>Setzt eine Marke der Art AKind mit Namen AName und misst sofort.</summary>
    procedure AddMark(AKind: TAtlasMemoryMarkKind; const AName: string);
    /// <summary>Läuft die Messung der Sitzung?</summary>
    function Measuring: Boolean;
    /// <summary>Füllt das Fenster neu.</summary>
    procedure RefreshWindow;
    /// <summary>Verdrahtet die Ereignisse des Frames AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugMemoryFrame);
    /// <summary>Kopiert den Verlauf als CSV und meldet das.</summary>
    procedure CopyCsv;
    /// <summary>Leert den Verlauf.</summary>
    procedure ClearTimeline;
    /// <summary>Neue Sitzung: Verlauf leeren und neu beginnen.</summary>
    procedure SessionStarted;
    /// <summary>Halt AStop: setzt eine Marke für Halt oder Exception.</summary>
    procedure SessionStopped(AStop: TAtlasDebugStop);
    /// <summary>Sitzung zu Ende: Messung anhalten und Prozess schließen.</summary>
    procedure SessionEnded;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AMemoryWindow: TAtlasIdeDebugMemoryWindow;
      AObjectCount: TAtlasIdeDebugObjectCount);
    /// <summary>AMessage: Zeile für die Meldungsansicht.</summary>
    procedure Start(const AMessage: TProc<string>);
    /// <summary>Meldet ab und gibt Zeitgeber frei.</summary>
    procedure Release;
    /// <summary>Ist der Speicherverlauf gestartet?</summary>
    function Started: Boolean;
    /// <summary>Wendet die Einstellungen an: Abstand der Messungen, Fenster bei abgeschalteter Funktion
    /// verborgen.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>Fenster „Atlas: Speicher“ zeigen; ohne debug.memoryTimeline nur ein Hinweis.</summary>
    procedure ShowWindow;
    /// <summary>Eigene Marke „Marke n“ jetzt (Knopf und Befehl).</summary>
    procedure MarkNow;
    /// <summary>Verlauf der Sitzung (für Tests und das Fenster); nil vor Start.</summary>
    function Timeline: IAtlasMemoryTimeline;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Winapi.Windows,
  Vcl.Clipbrd,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.MemoryTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

{ TAtlasIdeDebugMemoryTimeline.TListener }

constructor TAtlasIdeDebugMemoryTimeline.TListener.Create(AOwner: TAtlasIdeDebugMemoryTimeline);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugMemoryTimeline.TListener.DebugStarted;
begin
  FOwner.SessionStarted;
end;

procedure TAtlasIdeDebugMemoryTimeline.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  FOwner.SessionStopped(AStop);
end;

procedure TAtlasIdeDebugMemoryTimeline.TListener.DebugEnded;
begin
  FOwner.SessionEnded;
end;

{ TAtlasIdeDebugMemoryTimeline.TTicker }

constructor TAtlasIdeDebugMemoryTimeline.TTicker.Create(AOwner: TAtlasIdeDebugMemoryTimeline);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugMemoryTimeline.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Sample);
end;

{ TAtlasIdeDebugMemoryTimeline }

constructor TAtlasIdeDebugMemoryTimeline.Create(ADebug: TAtlasDebugContext; AMemoryWindow: TAtlasIdeDebugMemoryWindow;
  AObjectCount: TAtlasIdeDebugObjectCount);
begin
  inherited Create;
  FDebug := ADebug;
  FMemoryWindow := AMemoryWindow;
  FObjectCount := AObjectCount;
end;

function TAtlasIdeDebugMemoryTimeline.NowMs: Int64;
begin
  Result := Int64(GetTickCount64 - FSession.StartTicks);
end;

function TAtlasIdeDebugMemoryTimeline.EnsureOpen: Boolean;
var
  mProcess: IOTAProcess;
begin
  Result := FCounters.IsOpen;
  if Result then
  begin
    Exit;
  end;
  mProcess := TAtlasIdeDebugSession.Process;
  if (mProcess = nil) or (mProcess.ProcessId = 0) then
  begin
    Exit;
  end;
  Result := FCounters.Open(mProcess.ProcessId);
  if (not Result) and (not FSession.Reported) and Assigned(FMessage) then
  begin
    FSession.Reported := True;
    FMessage(TAtlasMemoryStrings.Fmt(TAtlasMemoryTextId.MemoryNoAccess,
      [mProcess.ProcessId, SysErrorMessage(FCounters.LastError)]));
  end;
end;

procedure TAtlasIdeDebugMemoryTimeline.Sample;
var
  mSample: TAtlasMemorySample;
begin
  if (FTimeline = nil) or not EnsureOpen then
  begin
    Exit;
  end;
  mSample := Default(TAtlasMemorySample);
  if not FCounters.Read(mSample.Values) then
  begin
    Exit;
  end;
  mSample.AtMs := NowMs;
  FTimeline.AddSample(mSample);
  RefreshWindow;
end;

procedure TAtlasIdeDebugMemoryTimeline.AddMark(AKind: TAtlasMemoryMarkKind; const AName: string);
begin
  if FTimeline = nil then
  begin
    Exit;
  end;
  FTimeline.AddMark(NowMs, AKind, AName);
  // Gleich messen: Die Marke steht dann bei einem Wert, auch während das Programm angehalten ist.
  Sample;
end;

function TAtlasIdeDebugMemoryTimeline.Measuring: Boolean;
begin
  Result := (FTimer <> nil) and FTimer.Enabled;
end;

procedure TAtlasIdeDebugMemoryTimeline.RefreshWindow;
var
  mFrame: TAtlasDebugMemoryFrame;
begin
  mFrame := FMemoryWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.Measuring := Measuring;
    mFrame.Refresh;
  end;
end;

procedure TAtlasIdeDebugMemoryTimeline.WireFrame(AFrame: TAtlasDebugMemoryFrame);
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  AFrame.OnMark := MarkNow;
  AFrame.OnCopyCsv := CopyCsv;
  AFrame.OnClear := ClearTimeline;
  AFrame.Measuring := Measuring;
  AFrame.SetTimeline(FTimeline);
  FObjectCount.Wire(AFrame.ObjectCount);
  AFrame.ShowObjectCount(TAtlasDebuggerSettings.Current.DebugMemoryTimelineObjectCount);
end;

procedure TAtlasIdeDebugMemoryTimeline.CopyCsv;
begin
  if (FTimeline = nil) or (FTimeline.Count = 0) then
  begin
    Exit;
  end;
  Clipboard.AsText := FTimeline.ToCsv;
  if Assigned(FMessage) then
  begin
    FMessage(TAtlasMemoryStrings.Fmt(TAtlasMemoryTextId.MemoryCopied, [FTimeline.Count]));
  end;
end;

procedure TAtlasIdeDebugMemoryTimeline.ClearTimeline;
begin
  if FTimeline = nil then
  begin
    Exit;
  end;
  FTimeline.Clear;
  FSession.NextMark := 0;
  RefreshWindow;
end;

procedure TAtlasIdeDebugMemoryTimeline.SessionStarted;
begin
  FCounters.Close;
  FTimeline.Clear;
  FSession := Default(TSessionState);
  FSession.StartTicks := GetTickCount64;
  FObjectCount.Reset;
  FTimer.Interval := TAtlasDebuggerSettings.Current.DebugMemoryTimelineIntervalMs;
  FTimer.Enabled := True;
  Sample;
  RefreshWindow;
end;

procedure TAtlasIdeDebugMemoryTimeline.SessionStopped(AStop: TAtlasDebugStop);
begin
  if AStop = TAtlasDebugStop.Paused then
  begin
    AddMark(TAtlasMemoryMarkKind.Stop, TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryMarkStop));
  end
  else
  begin
    AddMark(TAtlasMemoryMarkKind.Exception, TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryMarkException));
  end;
end;

procedure TAtlasIdeDebugMemoryTimeline.SessionEnded;
begin
  FTimer.Enabled := False;
  FCounters.Close;
  RefreshWindow;
end;

procedure TAtlasIdeDebugMemoryTimeline.Start(const AMessage: TProc<string>);
begin
  FMessage := AMessage;
  if FTimeline = nil then
  begin
    FTimeline := FDebug.RunLogic.Memory.NewTimeline();
  end;
  if FCounters = nil then
  begin
    FCounters := FDebug.RunLogic.Memory.NewCounters;
  end;
  if FTimer = nil then
  begin
    FTicker := TTicker.Create(Self);
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.OnTimer := FTicker.Tick;
  end;
  FTimer.Interval := TAtlasDebuggerSettings.Current.DebugMemoryTimelineIntervalMs;
  FMemoryWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugMemoryFrame)
    begin
      WireFrame(AFrame);
    end;
  FMemoryWindow.Prepare;
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  // Eingeschaltet mitten in einer Sitzung: ab jetzt messen.
  if FDebug.Session.Active then
  begin
    SessionStarted;
  end;
end;

procedure TAtlasIdeDebugMemoryTimeline.Release;
var
  mFrame: TAtlasDebugMemoryFrame;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  // Zuerst der Zeitgeber: Nach dem Abmelden darf keine Messung mehr kommen.
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  // Der Frame kann das Abmelden überleben (angedocktes Fenster): Ereignisse und Messreihe lösen.
  mFrame := FMemoryWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.OnMark := nil;
    mFrame.OnCopyCsv := nil;
    mFrame.OnClear := nil;
    mFrame.SetTimeline(nil);
    FObjectCount.Release(mFrame.ObjectCount);
  end
  else
  begin
    FObjectCount.Release(nil);
  end;
  FMemoryWindow.OnFrame := nil;
  FMemoryWindow.Release;
  FCounters := nil;
  FTimeline := nil;
  FSession := Default(TSessionState);
  FMessage := nil;
end;

function TAtlasIdeDebugMemoryTimeline.Started: Boolean;
begin
  Result := FListener <> nil;
end;

procedure TAtlasIdeDebugMemoryTimeline.ApplySettings;
begin
  if FTimer <> nil then
  begin
    FTimer.Interval := TAtlasDebuggerSettings.Current.DebugMemoryTimelineIntervalMs;
  end;
  if not TAtlasDebuggerSettings.Current.DebugMemoryTimeline then
  begin
    FMemoryWindow.Hide;
  end;
  if FMemoryWindow.ExistingFrame <> nil then
  begin
    FMemoryWindow.ExistingFrame.ShowObjectCount(
      TAtlasDebuggerSettings.Current.DebugMemoryTimelineObjectCount);
  end;
end;

procedure TAtlasIdeDebugMemoryTimeline.ThemeChanged;
begin
  FMemoryWindow.ApplyTheme;
end;

procedure TAtlasIdeDebugMemoryTimeline.ShowWindow;
var
  mFrame: TAtlasDebugMemoryFrame;
begin
  if not Started then
  begin
    if Assigned(FMessage) then
    begin
      FMessage(TAtlasMemoryStrings.Text(TAtlasMemoryTextId.MemoryOff));
    end;
    Exit;
  end;
  mFrame := FMemoryWindow.Show;
  WireFrame(mFrame);
end;

procedure TAtlasIdeDebugMemoryTimeline.MarkNow;
begin
  // Nach dem Ende der Sitzung gäbe es zur Marke keine Messung: weder zu sehen noch in der CSV-Datei.
  if not Measuring or (FTimeline = nil) or (FTimeline.Count = 0) then
  begin
    Exit;
  end;
  Inc(FSession.NextMark);
  AddMark(TAtlasMemoryMarkKind.Custom, TAtlasMemoryStrings.Fmt(TAtlasMemoryTextId.MemoryMarkName,
    [FSession.NextMark]));
end;

function TAtlasIdeDebugMemoryTimeline.Timeline: IAtlasMemoryTimeline;
begin
  Result := FTimeline;
end;

end.
