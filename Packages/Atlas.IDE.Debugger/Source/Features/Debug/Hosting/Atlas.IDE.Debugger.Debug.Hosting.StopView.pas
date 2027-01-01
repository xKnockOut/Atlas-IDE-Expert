/// <summary>Gemeinsame Basis der Debugger-Anzeigen, die auf die Debug-Sitzung hören.</summary>
/// <remarks>
/// Gemeinsame Basis der Debugger-Anzeigen, die auf die Debug-Sitzung hören (Werte im Editor, „Warum bin ich hier?“,
/// Variablen, Auswerten, Pins, Baum im Hover):
///   - Zuhörer: Listen meldet die Anzeige bei TAtlasIdeDebugSession an; Start, Halt, Fortsetzen und Ende gehen an
///     die virtuellen Methoden SessionStarted, SessionStopped, SessionResumed und SessionEnded. Vor dem Abbau
///     (BeforeDestruction) meldet die Basis den Zuhörer ab und trennt ihn von der Anzeige; ein Ereignis, das danach
///     noch ankommt, erreicht sie nicht mehr.
///   - Takt (optional, CreateTimer): ein TTimer, dessen Ereignis unter der Sicherung des Features Debugger läuft;
///     ist das Feature aus oder wirft ein Schritt, hält der Takt an. Den Schritt bestimmt Advance, von Haus aus
///     TAtlasStopProgress.Next: Ausführungspunkt lesen (ReadLocation, dann Ask), ein Stück auswerten
///     (EvaluateSlice) oder anhalten. BeginEvaluate schaltet in die Phase Evaluate.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.StopView;

interface

uses
  Vcl.ExtCtrls,
  Atlas.IDE.Debugger.Debug.Hosting.Listener,
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeDebugStopView = class abstract
  protected
    FDebug: TAtlasDebugContext;
  private type
    TListener = class(TAtlasDebugListener)
    private
      FView: TAtlasIdeDebugStopView;
    public
      procedure DebugStarted; override;
      procedure DebugStopped(AStop: TAtlasDebugStop); override;
      procedure DebugResumed; override;
      procedure DebugEnded; override;
    end;
  private
    FListener: TListener;
    FListenerRef: IAtlasDebugListener;
    /// <summary>Takt: führt die Anzeige einen Schritt weiter.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Meldet den Zuhörer ab.</summary>
    procedure Unlisten;
  protected
    /// <summary>Takt der Anzeige; nil ohne CreateTimer. Gibt die Basis frei.</summary>
    FTimer: TTimer;
    /// <summary>Ablauf des jüngsten Halts.</summary>
    FProgress: TAtlasStopProgress;
    /// <summary>Takt mit AIntervalMs anlegen, zunächst aus.</summary>
    procedure CreateTimer(AIntervalMs: Cardinal);
    /// <summary>Neuer Halt: Mit AEnabled beginnt der Ablauf von vorn, Ausführungspunkt lesen (ReadLocation), dann
    /// Ask. Was vom vorigen Halt noch läuft, verwirft der Aufrufer vorher.</summary>
    procedure BeginStop(AEnabled: Boolean);
    /// <summary>Phase Evaluate beginnen: Takt mit AIntervalMs an, jeder Takt wertet ein Stück aus (EvaluateSlice).
    /// Ob der Halt noch besteht, prüft der Aufrufer vorher.</summary>
    procedure BeginEvaluate(AIntervalMs: Cardinal);
    /// <summary>Sitzung gestartet; von Haus aus ohne Wirkung.</summary>
    procedure SessionStarted; virtual;
    /// <summary>Programm angehalten; von Haus aus ohne Wirkung.</summary>
    procedure SessionStopped; virtual;
    /// <summary>Programm läuft weiter; von Haus aus ohne Wirkung.</summary>
    procedure SessionResumed; virtual;
    /// <summary>Sitzung beendet; von Haus aus ohne Wirkung.</summary>
    procedure SessionEnded; virtual;
    /// <summary>Ein Takt; von Haus aus nach FProgress.Next.</summary>
    procedure Advance; virtual;
    /// <summary>Besteht der Halt aus FProgress noch?</summary>
    function StillAtStop: Boolean; virtual;
    /// <summary>Ausführungspunkt lesen; False: später noch einmal bzw. aufgegeben (FProgress.Phase).</summary>
    function ReadLocation: Boolean; virtual;
    /// <summary>Ausführungspunkt gelesen: weiter mit dem Halt (Server fragen bzw. auswerten).</summary>
    procedure Ask; virtual;
    /// <summary>Ein Stück auswerten (Phase Evaluate).</summary>
    procedure EvaluateSlice; virtual;
  public
    /// <summary>Merkt sich die übergebenen Teile; sie gehören der Composition.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    procedure BeforeDestruction; override;
    /// <summary>Bei der Debug-Sitzung anmelden (einmal; weitere Aufrufe tun nichts).</summary>
    procedure Listen;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeDebugStopView.TListener }

procedure TAtlasIdeDebugStopView.TListener.DebugStarted;
begin
  if FView <> nil then
  begin
    FView.SessionStarted;
  end;
end;

procedure TAtlasIdeDebugStopView.TListener.DebugStopped(AStop: TAtlasDebugStop);
begin
  if FView <> nil then
  begin
    FView.SessionStopped;
  end;
end;

procedure TAtlasIdeDebugStopView.TListener.DebugResumed;
begin
  if FView <> nil then
  begin
    FView.SessionResumed;
  end;
end;

procedure TAtlasIdeDebugStopView.TListener.DebugEnded;
begin
  if FView <> nil then
  begin
    FView.SessionEnded;
  end;
end;

{ TAtlasIdeDebugStopView }

constructor TAtlasIdeDebugStopView.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

destructor TAtlasIdeDebugStopView.Destroy;
begin
  FreeAndNil(FTimer);
  inherited Destroy;
end;

procedure TAtlasIdeDebugStopView.BeforeDestruction;
begin
  // Vor den Destruktoren der Anzeigen: kein Ereignis und kein Takt erreicht eine halb abgebaute Anzeige.
  Unlisten;
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
    FTimer.OnTimer := nil;
  end;
  inherited BeforeDestruction;
end;

procedure TAtlasIdeDebugStopView.Listen;
begin
  if FListener <> nil then
  begin
    Exit;
  end;
  FListener := TListener.Create;
  FListener.FView := Self;
  FListenerRef := FListener;
  FDebug.Session.AddListener(FListenerRef);
end;

procedure TAtlasIdeDebugStopView.Unlisten;
begin
  if FListener = nil then
  begin
    Exit;
  end;
  FListener.FView := nil;
  FListener := nil;
  FDebug.Session.RemoveListener(FListenerRef);
  FListenerRef := nil;
end;

procedure TAtlasIdeDebugStopView.CreateTimer(AIntervalMs: Cardinal);
begin
  if FTimer = nil then
  begin
    FTimer := TTimer.Create(nil);
  end;
  FTimer.Enabled := False;
  FTimer.Interval := AIntervalMs;
  FTimer.OnTimer := Tick;
end;

procedure TAtlasIdeDebugStopView.BeginStop(AEnabled: Boolean);
begin
  if not AEnabled then
  begin
    Exit;
  end;
  FDebug.StopLogic.StopProgress.StopRestart(FProgress, FDebug.Session.StopCount);
  if ReadLocation then
  begin
    Ask;
  end;
end;

procedure TAtlasIdeDebugStopView.BeginEvaluate(AIntervalMs: Cardinal);
begin
  FProgress.Phase := TAtlasStopPhase.Evaluate;
  FTimer.Interval := AIntervalMs;
  FTimer.Enabled := True;
end;

procedure TAtlasIdeDebugStopView.Tick(Sender: TObject);
begin
  if TAtlasGuard.Disabled(TAtlasFeature.Debugger) then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  try
    Advance;
  except
    on E: Exception do
    begin
      FTimer.Enabled := False;
      TAtlasGuard.Report(TAtlasFeature.Debugger, E);
    end;
  end;
end;

procedure TAtlasIdeDebugStopView.Advance;
begin
  case FDebug.StopLogic.StopProgress.StopNext(FProgress, StillAtStop) of
    TAtlasStopTick.Locate:
      begin
        FTimer.Enabled := False;
        if ReadLocation then
        begin
          Ask;
        end;
      end;
    TAtlasStopTick.Evaluate:
      EvaluateSlice;
  else
    FTimer.Enabled := False;
  end;
end;

function TAtlasIdeDebugStopView.StillAtStop: Boolean;
begin
  Result := FDebug.StopLogic.StopProgress.StopStillAt(FProgress, FDebug.Session.StopCount,
    TAtlasIdeDebugSession.StoppedThread <> nil);
end;

function TAtlasIdeDebugStopView.ReadLocation: Boolean;
begin
  Result := False;
end;

procedure TAtlasIdeDebugStopView.Ask;
begin
end;

procedure TAtlasIdeDebugStopView.EvaluateSlice;
begin
end;

procedure TAtlasIdeDebugStopView.SessionStarted;
begin
end;

procedure TAtlasIdeDebugStopView.SessionStopped;
begin
end;

procedure TAtlasIdeDebugStopView.SessionResumed;
begin
end;

procedure TAtlasIdeDebugStopView.SessionEnded;
begin
end;

end.
