/// <summary>Schrittfilter beim Hineinspringen (#850) im Debugger der IDE: überspringt Getter, Setter, triviale
/// Routinen und Muster.</summary>
/// <remarks>
/// Welche Routine an einer Zeile beginnt und zu welchen Arten sie gehört (Getter, Setter, trivial, Operator, leerer
/// Konstruktor), rechnet der Server (atlas.server.stepFilter); Urteil, Ablauf und Zwischenspeicher stehen in
/// Atlas.IDE.Debugger.Debug.Internals.StepFilter, das Fenster in Atlas.IDE.Debugger.Debug.Hosting.StepFilterFrame. Hier
/// bleiben Debugger, Editor und Einstellungen:
/// - F7 des Benutzers (TAtlasIdeDebugTrace): Stapeltiefe merken. Hält der
///   Schritt tiefer (neue Routine) an einer Zeile mit Quelltext ohne
///   Haltepunkt des Benutzers, fragt Atlas die Routine (je Datei und Zeile
///   einmal je Debug-Sitzung). Ist sie gefiltert, setzt Atlas „Bis zur
///   Rückkehr“ fort (ormRunUntilReturn) und springt danach auf derselben Tiefe
///   erneut hinein, höchstens cAtlasStepFilterMaxSkips-mal je F7. Hält das
///   Programm dabei tiefer oder flacher (Haltepunkt, Exception, Ende der
///   Ausgangsroutine), bleibt es dort stehen.
/// - Umschalt+F7 (Bis zur nächsten Quelltextzeile) und der Befehl „Trotzdem
///   hineinspringen“ springen einmal ohne Filter hinein.
/// - Kontextmenü: Routine an der Schreibmarke als Muster aufnehmen bzw.
///   entfernen (debug.stepFilters.patterns).
/// - Fenster „Schrittfilter“: Schalter, Arten und Muster mit Treffern im Index
///   (atlas.server.stepFilterCounts im Hintergrund) und die übersprungenen
///   Routinen der Sitzung.
/// Install/Uninstall gelten für Fenster und Befehle, Start/Release für den
/// Ablauf (nur mit debug.stepFilters). Gesichert über TAtlasFeature.Debugger.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StepFilter;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Contract.StepFilter,
  Atlas.IDE.Debugger.Debug.Hosting.Trace,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilterFrame,
  Atlas.Plugin.Notifications.MessageSink,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilterWindow;

type
  TAtlasStepFilterSessionFunc = reference to function: TLspSession;

  TAtlasIdeDebugStepFilter = class
  private
    FDebug: TAtlasDebugContext;
    FStepFilterWindow: TAtlasIdeDebugStepFilterWindow;
  public const
    /// <summary>Name des Empfängers bei TAtlasIdeDebugTrace.</summary>
    cTraceHandler = 'StepFilter';
    /// <summary>Zeitlimit je Routine: Der Debugger steht so lange.</summary>
    cTimeoutMs = 3000;
    /// <summary>Zeitlimit für die Treffer im Index (im Hintergrund).</summary>
    cCountsTimeoutMs = 10000;
    cIntervalMs = 100;
    cStackRetries = 10;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FOwner: TAtlasIdeDebugStepFilter;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugStepFilter);
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugEnded; override;
    end;
    TTicker = class
    private
      FOwner: TAtlasIdeDebugStepFilter;
    public
      /// <summary>Arbeitet für AOwner und gibt ihn nicht frei.</summary>
      constructor Create(AOwner: TAtlasIdeDebugStepFilter);
      /// <summary>Zeitgeber: prüft den Halt nach dem Schritt.</summary>
      procedure Tick(Sender: TObject);
    end;
    TStepState = record
      /// <summary>StopCount beim Auslösen des Schritts; der nächste Halt (+1) gehört dazu.</summary>
      Stop: Integer;
      Retries: Integer;
      /// <summary>Der nächste Schritt aus Atlas geht ohne Filter hinein („Trotzdem hineinspringen“).</summary>
      Bypass: Boolean;
    end;
    TSkipStats = record
      Count: Integer;
      LastName: string;
      LastReason: string;
    end;
    TCountsState = record
      /// <summary>Eine Zählung läuft; ihre Antwort steht noch aus.</summary>
      Running: Boolean;
      Again: Boolean;
      Request: Integer;
      Patterns: string;
      /// <summary>Verwirft die laufende Zählung: Ihre Antwort zählt nicht mehr.</summary>
      procedure Drop;
    end;
  private
    FScope: IAtlasModuleScope;
    FSession: TAtlasStepFilterSessionFunc;
    FMessage: TAtlasMessageSink;
    FListener: IAtlasDebugListener;
    FTicker: TTicker;
    FTimer: TTimer;
    FCache: IAtlasStepRoutineCache;
    FRun: IAtlasStepFilterRun;
    FStep: TStepState;
    // Übersprungen in dieser Debug-Sitzung.
    FSkips: TSkipStats;
    // Treffer im Index.
    FCounts: TCountsState;
    /// <summary>Schritt mit F7: Lauf des Filters beginnen; Umschalt+F7 springt einmal ohne Filter hinein.</summary>
    procedure Traced(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin);
    /// <summary>Halt: gehört er zum Lauf, prüfen; sonst den Lauf abbrechen.</summary>
    procedure Stopped;
    /// <summary>Prüft den Halt: in eine gefilterte Routine gesprungen, dann bis zur Rückkehr laufen.</summary>
    procedure Check;
    /// <summary>Urteil über die Routine an der Stelle von AThread; ohne Quelltext oder mit Haltepunkt des Benutzers
    /// nicht gefiltert.</summary>
    function Judge(const AThread: IOTAThread; out ARoutine: TAtlasStepRoutine): TAtlasStepVerdict;
    /// <summary>Fragt den Server nach der Routine an Zeile ALine von AFileName; False ohne Antwort.</summary>
    function Lookup(const AFileName: string; ALine: Integer; out ARoutine: TAtlasStepRoutine): Boolean;
    /// <summary>Routine an der Schreibmarke im aktiven Editor; sonst Meldung und False.</summary>
    function RoutineAtCursor(out ARoutine: TAtlasStepRoutine): Boolean;
    /// <summary>Merkt die übersprungene Routine ARoutine mit Grund und zeigt den Stand.</summary>
    procedure Remember(const ARoutine: TAtlasStepRoutine; const AVerdict: TAtlasStepVerdict);
    /// <summary>Verbindet die Ereignisse des Fensters AFrame.</summary>
    procedure WireFrame(AFrame: TAtlasDebugStepFilterFrame);
    /// <summary>Füllt AFrame aus den Einstellungen.</summary>
    procedure FillFrame(AFrame: TAtlasDebugStepFilterFrame);
    /// <summary>Zeigt den Stand der Sitzung im Fenster.</summary>
    procedure UpdateSession;
    /// <summary>Zählt die Treffer der Muster im Hintergrund neu; läuft noch eine Zählung, folgt eine weitere.</summary>
    procedure Recount;
    /// <summary>Ergebnis der Zählung ARequest: Treffer zeigen, wenn sie noch gilt.</summary>
    procedure CountsDone(ARequest: Integer; AOk: Boolean; const ACounts: TAtlasStepCounts);
    /// <summary>Stapeltiefe von AThread; False ohne: im Takt neu versuchen oder (nach StackRetries)
    /// abbrechen.</summary>
    function ReadDepth(const AThread: IOTAThread; out ADepth: Integer): Boolean;
    /// <summary>Nächsten Schritt des Filters auslösen; ohne Aktion der IDE abbrechen.</summary>
    procedure ApplyAction(AAction: TAtlasStepFilterAction);
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AStepFilterWindow: TAtlasIdeDebugStepFilterWindow);
    /// <summary>Fenster und Befehle: AScope begrenzt die Serverbefehle im Hintergrund, ASession liefert die laufende
    /// Sitzung (nil ohne), AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    procedure Install(const AScope: IAtlasModuleScope; const ASession: TAtlasStepFilterSessionFunc;
      const AMessage: TProc<string>);
    /// <summary>Beendet den Teil und gibt Fenster und Zählung frei.</summary>
    procedure Uninstall;
    /// <summary>Ablauf anmelden: Zuhörer der Debug-Sitzung, Empfänger der Schritte.</summary>
    procedure Start;
    /// <summary>Meldet Beobachter und Handler ab und gibt den Zeitgeber frei.</summary>
    procedure Release;
    /// <summary>Teil gestartet?</summary>
    function Started: Boolean;
    /// <summary>Filter aus den aktuellen Einstellungen.</summary>
    function Options: TAtlasStepFilterOptions;
    /// <summary>Befehl Atlas.StepIntoAnyway: einmal ohne Filter hineinspringen.</summary>
    procedure StepIntoAnyway;
    /// <summary>Kontextmenü: Routine an der Schreibmarke als Muster aufnehmen.</summary>
    procedure SkipAtCursor;
    /// <summary>Kontextmenü: Muster der Routine an der Schreibmarke entfernen.</summary>
    procedure UnskipAtCursor;
    /// <summary>Befehl Atlas.StepFilters: Fenster zeigen.</summary>
    procedure ShowWindow;
    /// <summary>Übernimmt geänderte Einstellungen ins Fenster; neue Muster werden neu gezählt.</summary>
    procedure ApplySettings;
    /// <summary>Übernimmt das IDE-Thema in das Fenster.</summary>
    procedure ThemeChanged;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.Text.StepFilter,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service;

/// <summary>Merkt Schalter, Arten und Muster in den Einstellungen.</summary>
procedure SaveOptions(AEnabled: Boolean; AKinds: TStepFilterKinds;
  const APatterns: TArray<string>);
var
  mNext: TAtlasDebuggerValues;
begin
  mNext := TAtlasDebuggerSettings.Stored;
  mNext.DebugStepFilters := AEnabled;
  mNext.DebugStepFilterKinds := TStepFilterNames.KindsText(AKinds);
  mNext.DebugStepFilterPatterns := TStepFilterNames.PatternsText(APatterns);
  TAtlasDebuggerSettings.Update(mNext);
end;

/// <summary>Steht an der Zeile ein eingeschalteter Haltepunkt? AResolved ist die gefundene Datei zu AFileName.
/// </summary>
function HasBreakpoint(ADebug: TAtlasDebugContext; const AFileName, AResolved: string;
  ALine: Integer): Boolean;
var
  mServices: IOTADebuggerServices;
  mBreakpoint: IOTASourceBreakpoint;
  mIndex, mCount: Integer;
  mBreakpoints: TArray<TAtlasStepBreakpoint>;
begin
  Result := False;
  if not Supports(BorlandIDEServices, IOTADebuggerServices, mServices) then
  begin
    Exit;
  end;
  SetLength(mBreakpoints, mServices.SourceBkptCount);
  mCount := 0;
  for mIndex := 0 to mServices.SourceBkptCount - 1 do
  begin
    mBreakpoint := mServices.SourceBkpts[mIndex];
    if mBreakpoint <> nil then
    begin
      mBreakpoints[mCount] := TAtlasStepBreakpoint.Create(mBreakpoint.FileName, mBreakpoint.LineNumber,
        mBreakpoint.Enabled);
      Inc(mCount);
    end;
  end;
  SetLength(mBreakpoints, mCount);
  Result := ADebug.RunLogic.StepFilter.BreakpointAt(mBreakpoints, AFileName, AResolved, ALine);
end;

{ TAtlasIdeDebugStepFilter }

constructor TAtlasIdeDebugStepFilter.Create(ADebug: TAtlasDebugContext;
  AStepFilterWindow: TAtlasIdeDebugStepFilterWindow);
begin
  inherited Create;
  FDebug := ADebug;
  FStepFilterWindow := AStepFilterWindow;
end;

function TAtlasIdeDebugStepFilter.ReadDepth(const AThread: IOTAThread; out ADepth: Integer): Boolean;
begin
  Result := False;
  case TAtlasIdeDebugSession.StackDepth(AThread, ADepth) of
    TAtlasDebugStackRead.Wait:
      begin
        Inc(FStep.Retries);
        if FStep.Retries <= TAtlasIdeDebugStepFilter.cStackRetries then
        begin
          FTimer.Enabled := True;
        end
        else
        begin
          FRun.Cancel;
        end;
      end;
    TAtlasDebugStackRead.None:
      FRun.Cancel;
  else
    Result := True;
  end;
end;

procedure TAtlasIdeDebugStepFilter.ApplyAction(AAction: TAtlasStepFilterAction);
begin
  case AAction of
    TAtlasStepFilterAction.Return:
      begin
        FStep.Stop := FDebug.Session.StopCount;
        if not FDebug.Session.RunMode(ormRunUntilReturn) then
        begin
          FRun.Cancel;
        end;
      end;
    TAtlasStepFilterAction.StepInto:
      // Der Empfänger (Origin Atlas) setzt FStep.Stop.
      if not FDebug.Trace.StepInto then
      begin
        FRun.Cancel;
      end;
    TAtlasStepFilterAction.Keep: ;
  end;
end;

/// <summary>Datei, Zeile (0-basiert) und gefundene Quelle am Halt von AThread; False ohne Quelltext.</summary>
function SourceAt(ADebug: TAtlasDebugContext; const AThread: IOTAThread; out AFileName: string; out ALine: Integer;
  out AResolved: string): Boolean;
begin
  AFileName := '';
  ALine := -1;
  AResolved := '';
  if AThread <> nil then
  begin
    AFileName := AThread.CurrentFile;
    ALine := Integer(AThread.CurrentLine) - 1;
  end;
  if (AFileName <> '') and (ALine >= 0) then
  begin
    AResolved := ADebug.Sources.Resolve(AFileName);
  end;
  Result := AResolved <> '';
end;

/// <summary>Treffer der Muster aus der Antwort AAnswer des Servers; False, wenn er nicht geantwortet
/// hat ('').</summary>
function ReadCountsText(ADebug: TAtlasDebugContext; const AAnswer: string; APatternCount: Integer;
  out ACounts: TAtlasStepCounts): Boolean;
var
  mAnswer: TJSONValue;
begin
  mAnswer := TJSONObject.ParseJSONValue(AAnswer);
  try
    Result := ADebug.RunLogic.StepFilter.ReadCounts(mAnswer, APatternCount, ACounts);
  finally
    mAnswer.Free;
  end;
end;

{ TAtlasIdeDebugStepFilter.TCountsState }

procedure TAtlasIdeDebugStepFilter.TCountsState.Drop;
begin
  Inc(Request);
  Running := False;
  Again := False;
end;

{ TAtlasIdeDebugStepFilter.TTicker }

constructor TAtlasIdeDebugStepFilter.TTicker.Create(AOwner: TAtlasIdeDebugStepFilter);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugStepFilter.TTicker.Tick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FOwner.Check);
end;

{ TAtlasIdeDebugStepFilter.TListener }

constructor TAtlasIdeDebugStepFilter.TListener.Create(AOwner: TAtlasIdeDebugStepFilter);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TAtlasIdeDebugStepFilter.TListener.DebugStarted;
begin
  FOwner.FRun.Cancel;
  FOwner.FTimer.Enabled := False;
  FOwner.FCache.Clear;
  FOwner.FSkips.Count := 0;
  FOwner.FSkips.LastName := '';
  FOwner.FSkips.LastReason := '';
  FOwner.UpdateSession;
end;

procedure TAtlasIdeDebugStepFilter.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  if AStop = TAtlasDebugStop.Paused then
  begin
    FOwner.Stopped;
  end
  else
  begin
    // Exception oder Fehler: Der Benutzer soll sehen, wo es gekracht hat.
    FOwner.FRun.Cancel;
  end;
end;

procedure TAtlasIdeDebugStepFilter.TListener.DebugEnded;
begin
  FOwner.FRun.Cancel;
  FOwner.FTimer.Enabled := False;
  // Quelltexte können sich bis zur nächsten Sitzung ändern.
  FOwner.FCache.Clear;
end;

{ TAtlasIdeDebugStepFilter }

procedure TAtlasIdeDebugStepFilter.Traced(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin);
var
  mDepth: Integer;
begin
  case FDebug.RunLogic.StepFilter.Trace(AKind = TAtlasTraceKind.TraceToSource, FStep.Bypass,
    AOrigin = TAtlasTraceOrigin.Atlas) of
    TAtlasStepTrace.Bypass:
      begin
        // Umschalt+F7 bzw. „Trotzdem hineinspringen“: einmal ohne Filter.
        FStep.Bypass := False;
        FRun.Cancel;
        Exit;
      end;
    TAtlasStepTrace.OwnStep:
      begin
        // Atlas springt nach „Bis zur Rückkehr“ selbst wieder hinein: derselbe Lauf, der nächste Halt gehört dazu.
        if FRun.Phase <> TAtlasStepFilterPhase.Idle then
        begin
          FStep.Stop := FDebug.Session.StopCount;
        end;
        Exit;
      end;
    TAtlasStepTrace.UserStep: ;
  end;
  FRun.Cancel;
  if not Options.Enabled then
  begin
    Exit;
  end;
  // Unter LLDB kann der Stapel noch fehlen; dann filtert Atlas diesen Schritt nicht.
  if TAtlasIdeDebugSession.StackDepth(TAtlasIdeDebugSession.StoppedThread, mDepth) <> TAtlasDebugStackRead.Ready then
  begin
    Exit;
  end;
  FRun.Start(mDepth);
  FStep.Stop := FDebug.Session.StopCount;
end;

procedure TAtlasIdeDebugStepFilter.Stopped;
begin
  if FRun.Phase = TAtlasStepFilterPhase.Idle then
  begin
    Exit;
  end;
  // Nur der Halt direkt nach dem Schritt bzw. nach „Bis zur Rückkehr“ gehört dazu.
  if not FDebug.RunLogic.StepFilter.BelongsToRun(FDebug.Session.StopCount, FStep.Stop) then
  begin
    FRun.Cancel;
    Exit;
  end;
  FStep.Retries := 0;
  Check;
end;

procedure TAtlasIdeDebugStepFilter.Check;
var
  mThread: IOTAThread;
  mDepth: Integer;
  mRoutine: TAtlasStepRoutine;
  mVerdict: TAtlasStepVerdict;
  mAction: TAtlasStepFilterAction;
begin
  FTimer.Enabled := False;
  if FRun.Phase = TAtlasStepFilterPhase.Idle then
  begin
    Exit;
  end;
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if not ReadDepth(mThread, mDepth) then
  begin
    Exit;
  end;
  if FRun.Phase = TAtlasStepFilterPhase.Returning then
  begin
    mAction := FRun.AfterReturn(mDepth);
  end
  else
  begin
    mVerdict := Default(TAtlasStepVerdict);
    mRoutine := Default(TAtlasStepRoutine);
    if FRun.Entered(mDepth) then
    begin
      mVerdict := Judge(mThread, mRoutine);
    end;
    mAction := FRun.AfterStep(mDepth, mVerdict.Filtered);
    if mAction = TAtlasStepFilterAction.Return then
    begin
      Remember(mRoutine, mVerdict);
    end;
  end;
  ApplyAction(mAction);
end;

function TAtlasIdeDebugStepFilter.Judge(const AThread: IOTAThread;
  out ARoutine: TAtlasStepRoutine): TAtlasStepVerdict;
var
  mFileName, mResolved: string;
  mLine: Integer;
begin
  Result := Default(TAtlasStepVerdict);
  ARoutine := Default(TAtlasStepRoutine);
  // Ohne Quelltext entscheidet „Nur eigener Code“ (#578), nicht der Schrittfilter. Ein Haltepunkt des Benutzers
  // in der neuen Routine geht vor.
  if not SourceAt(FDebug, AThread, mFileName, mLine, mResolved) or
    HasBreakpoint(FDebug, mFileName, mResolved, mLine) then
  begin
    Exit;
  end;
  if FCache.TryGet(mResolved, mLine, ARoutine) then
  begin
    Result := FDebug.RunLogic.StepFilter.Verdict(Options, ARoutine);
  end
  else if Lookup(mResolved, mLine, ARoutine) then
  begin
    FCache.Add(mResolved, mLine, ARoutine);
    Result := FDebug.RunLogic.StepFilter.Verdict(Options, ARoutine);
  end;
end;

function TAtlasIdeDebugStepFilter.Lookup(const AFileName: string; ALine: Integer;
  out ARoutine: TAtlasStepRoutine): Boolean;
var
  mSession: TLspSession;
  mBuffer: IOTAEditBuffer;
  mAnswer: TJSONValue;
begin
  Result := False;
  ARoutine := Default(TAtlasStepRoutine);
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  // Ohne Server und bei Fehlern bleibt der Halt stehen: wie F7 ohne Schrittfilter.
  if mSession = nil then
  begin
    Exit;
  end;
  try
    // Offene Dateien mit dem Stand im Editor; alle anderen liest der Server selbst.
    mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
    if mBuffer <> nil then
    begin
      mSession.Sync(AFileName, TAtlasEditorBuffer.Text(mBuffer));
    end;
    mAnswer := mSession.RunCommand(cAtlasStepFilterCommand,
      FDebug.RunLogic.StepFilter.Arguments(TLspSession.PathToUri(AFileName), ALine), cTimeoutMs);
    try
      Result := FDebug.RunLogic.StepFilter.ReadRoutine(mAnswer, ARoutine);
    finally
      mAnswer.Free;
    end;
  except
    on ELspClientError do
      Result := False;
  end;
end;

function TAtlasIdeDebugStepFilter.RoutineAtCursor(out ARoutine: TAtlasStepRoutine): Boolean;
var
  mView: IOTAEditView;
  mSession: TLspSession;
  mFileName: string;
  mAnswer: TJSONValue;
begin
  Result := False;
  ARoutine := Default(TAtlasStepRoutine);
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepFilterNoRoutine));
    Exit;
  end;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  if mSession = nil then
  begin
    FMessage.Say(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
    Exit;
  end;
  mFileName := mView.Buffer.FileName;
  try
    mSession.Sync(mFileName, TAtlasEditorBuffer.Text(mView.Buffer));
    mAnswer := mSession.RunCommand(cAtlasStepFilterCommand,
      FDebug.RunLogic.StepFilter.Arguments(TLspSession.PathToUri(mFileName), mView.CursorPos.Line - 1), cTimeoutMs);
    try
      Result := FDebug.RunLogic.StepFilter.ReadRoutine(mAnswer, ARoutine) and ARoutine.Found;
    finally
      mAnswer.Free;
    end;
  except
    on E: ELspClientError do
    begin
      FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepFilterFailed, [E.Message]));
      Exit;
    end;
  end;
  if not Result then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepFilterNoRoutine));
  end;
end;

procedure TAtlasIdeDebugStepFilter.Remember(const ARoutine: TAtlasStepRoutine;
  const AVerdict: TAtlasStepVerdict);
begin
  Inc(FSkips.Count);
  FSkips.LastName := ARoutine.Name;
  FSkips.LastReason := TAtlasStepFilterTexts.VerdictText(AVerdict);
  UpdateSession;
end;

procedure TAtlasIdeDebugStepFilter.WireFrame(AFrame: TAtlasDebugStepFilterFrame);
begin
  AFrame.Hooks.Change :=
    procedure(AEnabled: Boolean; AKinds: TStepFilterKinds; const APatterns: TArray<string>)
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        begin
          SaveOptions(AEnabled, AKinds, APatterns);
        end);
    end;
  AFrame.Hooks.Refresh :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger, Recount);
    end;
  FillFrame(AFrame);
  Recount;
end;

procedure TAtlasIdeDebugStepFilter.FillFrame(AFrame: TAtlasDebugStepFilterFrame);
var
  mSettings: TAtlasDebuggerValues;
begin
  mSettings := TAtlasDebuggerSettings.Current;
  AFrame.SetOptions(mSettings.DebugStepFilters, TStepFilterNames.ParseKinds(mSettings.DebugStepFilterKinds),
    TStepFilterNames.ParsePatterns(mSettings.DebugStepFilterPatterns));
  AFrame.SetSession(Started, FSkips.Count, FSkips.LastName, FSkips.LastReason);
end;

procedure TAtlasIdeDebugStepFilter.UpdateSession;
var
  mFrame: TAtlasDebugStepFilterFrame;
begin
  mFrame := FStepFilterWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.SetSession(Started, FSkips.Count, FSkips.LastName, FSkips.LastReason);
  end;
end;

procedure TAtlasIdeDebugStepFilter.Recount;
var
  mFrame: TAtlasDebugStepFilterFrame;
  mPatterns: TArray<string>;
  mRequest: Integer;
  mDone: TProc<string>;
begin
  mFrame := FStepFilterWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  if FCounts.Running then
  begin
    // Läuft noch: danach mit den dann gültigen Mustern.
    FCounts.Again := True;
    Exit;
  end;
  FCounts.Patterns := TAtlasDebuggerSettings.Current.DebugStepFilterPatterns;
  mPatterns := TStepFilterNames.ParsePatterns(FCounts.Patterns);
  Inc(FCounts.Request);
  mRequest := FCounts.Request;
  mDone :=
    procedure(AAnswer: string)
    var
      mCounts: TAtlasStepCounts;
      mOk: Boolean;
    begin
      mOk := ReadCountsText(FDebug, AAnswer, Length(mPatterns), mCounts);
      CountsDone(mRequest, mOk, mCounts);
    end;
  // Über Base: Sein Anhalten des Servers wartet auf laufende Befehle, ein eigener Thread läse danach eine freigegebene
  // Sitzung (#4603).
  FCounts.Running := True;
  mFrame.SetCounting;
  if not FDebug.Host.SessionRunning() or not FDebug.Host.RunServerCommand(FScope, cAtlasStepFilterCountsCommand,
    FDebug.RunLogic.StepFilter.CountsArguments(mPatterns), cCountsTimeoutMs, mDone) then
  begin
    FCounts.Running := False;
    mFrame.SetNoCounts;
  end;
end;

procedure TAtlasIdeDebugStepFilter.CountsDone(ARequest: Integer; AOk: Boolean; const ACounts: TAtlasStepCounts);
var
  mFrame: TAtlasDebugStepFilterFrame;
begin
  if ARequest <> FCounts.Request then
  begin
    Exit;
  end;
  FCounts.Running := False;
  mFrame := FStepFilterWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    if AOk then
    begin
      mFrame.SetCounts(ACounts);
    end
    else
    begin
      mFrame.SetNoCounts;
    end;
  end;
  if FCounts.Again then
  begin
    FCounts.Again := False;
    Recount;
  end;
end;

procedure TAtlasIdeDebugStepFilter.Install(const AScope: IAtlasModuleScope;
  const ASession: TAtlasStepFilterSessionFunc; const AMessage: TProc<string>);
begin
  FScope := AScope;
  FSession := ASession;
  FMessage := TAtlasMessageSink.Create(AMessage);
  FStepFilterWindow.OnFrame :=
    procedure(AFrame: TAtlasDebugStepFilterFrame)
    begin
      WireFrame(AFrame);
    end;
  FStepFilterWindow.Prepare;
end;

procedure TAtlasIdeDebugStepFilter.Uninstall;
begin
  Release;
  FCounts.Drop;
  FStepFilterWindow.Release;
  FSession := nil;
  FScope := nil;
  FMessage.Clear;
end;

procedure TAtlasIdeDebugStepFilter.Start;
begin
  if FTicker = nil then
  begin
    FTicker := TTicker.Create(Self);
  end;
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
    FTimer.Enabled := False;
    FTimer.Interval := cIntervalMs;
    FTimer.OnTimer := FTicker.Tick;
  end;
  if FCache = nil then
  begin
    FCache := FDebug.RunLogic.StepFilter.NewCache();
  end;
  if FRun = nil then
  begin
    FRun := FDebug.RunLogic.StepFilter.NewRun();
  end;
  FRun.Cancel;
  FStep.Bypass := False;
  FDebug.Trace.AddHandler(cTraceHandler,
    procedure(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin)
    begin
      Traced(AKind, AOrigin);
    end);
  if FListener = nil then
  begin
    FListener := TListener.Create(Self);
    FDebug.Session.AddListener(FListener);
  end;
  FDebug.Session.Start;
  UpdateSession;
end;

procedure TAtlasIdeDebugStepFilter.Release;
begin
  if FListener <> nil then
  begin
    FDebug.Session.RemoveListener(FListener);
  end;
  FListener := nil;
  FDebug.Trace.RemoveHandler(cTraceHandler);
  FreeAndNil(FTimer);
  FreeAndNil(FTicker);
  FCache := nil;
  FRun := nil;
  FStep.Bypass := False;
  UpdateSession;
end;

function TAtlasIdeDebugStepFilter.Started: Boolean;
begin
  Result := FListener <> nil;
end;

function TAtlasIdeDebugStepFilter.Options: TAtlasStepFilterOptions;
var
  mDebugger: TAtlasDebuggerValues;
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  mDebugger := TAtlasDebuggerSettings.From(mSettings);
  Result := FDebug.RunLogic.StepFilter.OptionsOf(mSettings.Enabled and mDebugger.DebugStepFilters,
    mDebugger.DebugStepFilterKinds, mDebugger.DebugStepFilterPatterns);
end;

procedure TAtlasIdeDebugStepFilter.StepIntoAnyway;
begin
  if TAtlasIdeDebugSession.StoppedThread = nil then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepFilterNotStopped));
    Exit;
  end;
  // Ohne Ablauf (debug.stepFilters aus) ist es ein gewöhnliches F7.
  FStep.Bypass := Started;
  if not FDebug.Trace.StepInto then
  begin
    FStep.Bypass := False;
  end;
end;

procedure TAtlasIdeDebugStepFilter.SkipAtCursor;
var
  mRoutine: TAtlasStepRoutine;
  mOptions: TAtlasStepFilterOptions;
  mEdit: TAtlasStepSkipEdit;
  mStored: TAtlasDebuggerValues;
begin
  if not RoutineAtCursor(mRoutine) then
  begin
    Exit;
  end;
  mStored := TAtlasDebuggerSettings.Stored;
  mOptions := FDebug.RunLogic.StepFilter.OptionsOf(True, mStored.DebugStepFilterKinds,
    mStored.DebugStepFilterPatterns);
  mEdit := FDebug.RunLogic.StepFilter.Skip(mOptions, mRoutine);
  case mEdit.Outcome of
    TAtlasStepSkipOutcome.Already:
      FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepFilterAlready,
        [mRoutine.Name, TAtlasStepFilterTexts.VerdictText(mEdit.Verdict)]));
    TAtlasStepSkipOutcome.Added:
      begin
        SaveOptions(mStored.DebugStepFilters, mOptions.Kinds, mEdit.Patterns);
        FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepFilterAdded, [mRoutine.Name]));
      end;
  end;
  if not mStored.DebugStepFilters then
  begin
    FMessage.Say(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepFilterOff));
  end;
end;

procedure TAtlasIdeDebugStepFilter.UnskipAtCursor;
var
  mRoutine: TAtlasStepRoutine;
  mOptions: TAtlasStepFilterOptions;
  mEdit: TAtlasStepUnskipEdit;
  mStored: TAtlasDebuggerValues;
begin
  if not RoutineAtCursor(mRoutine) then
  begin
    Exit;
  end;
  mStored := TAtlasDebuggerSettings.Stored;
  mOptions := FDebug.RunLogic.StepFilter.OptionsOf(True, mStored.DebugStepFilterKinds,
    mStored.DebugStepFilterPatterns);
  mEdit := FDebug.RunLogic.StepFilter.Unskip(mOptions, mRoutine);
  if mEdit.Changed then
  begin
    SaveOptions(mStored.DebugStepFilters, mOptions.Kinds, mEdit.Patterns);
  end;
  case mEdit.Outcome of
    TAtlasStepUnskipOutcome.StillByPattern:
      FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepFilterStillByPattern,
        [mRoutine.Name, mEdit.Verdict.Pattern]));
    TAtlasStepUnskipOutcome.StillByKind:
      FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepFilterStillByKind,
        [mRoutine.Name, TAtlasStepFilterTexts.VerdictText(mEdit.Verdict)]));
    TAtlasStepUnskipOutcome.Removed:
      FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepFilterRemoved, [mRoutine.Name]));
    TAtlasStepUnskipOutcome.NotSkipped:
      FMessage.Say(TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.StepFilterNotSkipped, [mRoutine.Name]));
  end;
end;

procedure TAtlasIdeDebugStepFilter.ShowWindow;
var
  mFrame: TAtlasDebugStepFilterFrame;
begin
  mFrame := FStepFilterWindow.Show;
  if mFrame <> nil then
  begin
    FillFrame(mFrame);
  end;
end;

procedure TAtlasIdeDebugStepFilter.ApplySettings;
var
  mFrame: TAtlasDebugStepFilterFrame;
begin
  mFrame := FStepFilterWindow.ExistingFrame;
  if mFrame = nil then
  begin
    Exit;
  end;
  FillFrame(mFrame);
  // Neue Muster: Treffer neu zählen; die Arten zählt der Server ohnehin alle.
  if TAtlasDebuggerSettings.Current.DebugStepFilterPatterns <> FCounts.Patterns then
  begin
    Recount;
  end;
end;

procedure TAtlasIdeDebugStepFilter.ThemeChanged;
begin
  FStepFilterWindow.ApplyTheme;
end;

end.
