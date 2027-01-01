/// <summary>Schritte F7 und Umschalt+F7 der IDE für alle Debugger-Funktionen von Atlas (#578, #850): meldet, was der
/// Benutzer gedrückt hat.</summary>
/// <remarks>
/// Schritte „Einzelne Anweisung“ (F7) und „Bis zur nächsten Quelltextzeile“
/// (Umschalt+F7) der IDE für alle Debugger-Funktionen von Atlas (#578, #850).
/// Was der Benutzer gedrückt hat, meldet die Open Tools API nicht. Atlas hängt
/// sich deshalb an die beiden Aktionen der IDE (RunTraceIntoCommand bzw.
/// RunTraceToSourceCommand, sonst die Aktion mit F7 bzw. Umschalt+F7) und
/// meldet den Schritt vor dem Ausführen an alle angemeldeten Empfänger; danach
/// läuft die Aktion wie bisher. Ein Haken je Aktion für alle Empfänger: Hingen
/// mehrere Funktionen eigene Haken an dieselbe Aktion, stellte das Abmelden in
/// anderer Reihenfolge als dem Anmelden eine Methode eines schon freigegebenen
/// Hakens als OnExecute wieder her.
/// StepInto setzt aus Atlas heraus mit „Einzelne Anweisung“ fort (Schrittfilter
/// nach dem Zurückkehren); die Empfänger erfahren das mit Origin = Atlas, als
/// hätte der Benutzer an dieser Stelle F7 gedrückt.
/// Rückgabewerte (#844) melden sich zusätzlich für „Gesamte Routine“ (F8,
/// RunStepOverCommand) und „Bis zur Rückkehr ausführen“ (Umschalt+F8,
/// RunRunUntilReturnCommand) an (AddStepHandler mit den gewünschten Arten);
/// jeder Empfänger erfährt nur seine Arten, Atlas hängt nur an Aktionen, die
/// ein Empfänger will.
/// Die Herkunft eingereihter Methoden (#4570) will dazu „Bis zum Cursor
/// ausführen“ (F4, RunGotoCursorCommand).
/// Ohne Empfänger hängt Atlas an keiner Aktion. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Trace;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Actions,
  Atlas.ToolsApi.Commands.ActionHook,
  Atlas.IDE.Debugger.Debug.Hosting.Session;

type
  {$SCOPEDENUMS ON}
  TAtlasTraceKind = (TraceInto, TraceToSource, StepOver, RunUntilReturn, RunToCursor);
  /// <summary>User: Taste, Menü oder Symbolleiste der IDE; Atlas: TAtlasIdeDebugTrace.StepInto.</summary>
  TAtlasTraceOrigin = (User, Atlas);
  {$SCOPEDENUMS OFF}

  TAtlasTraceKinds = set of TAtlasTraceKind;

  TAtlasTraceEvent = reference to procedure(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin);

  TAtlasIdeDebugTrace = class
  private
    FSession: TAtlasIdeDebugSession;
  public const
    /// <summary>Namen der Aktionen in der Aktionsliste der IDE.</summary>
    cActionNames: array[TAtlasTraceKind] of string = ('RunTraceIntoCommand', 'RunTraceToSourceCommand',
      'RunStepOverCommand', 'RunRunUntilReturnCommand', 'RunGotoCursorCommand');
    /// <summary>Arten von AddHandler: die beiden Schritte hinein.</summary>
    cTraceKinds: TAtlasTraceKinds = [TAtlasTraceKind.TraceInto, TAtlasTraceKind.TraceToSource];
  private type
    /// <summary>Hängt an einer Aktion: meldet den Schritt, dann die Aktion wie bisher.</summary>
    THook = class(TAtlasIdeActionHook)
    private
      FOwner: TAtlasIdeDebugTrace;
      FKind: TAtlasTraceKind;
    protected
      procedure Intercept; override;
    public
      /// <summary>Hängt sich an die Aktion AAction für den Schritt AKind.</summary>
      constructor Create(AOwner: TAtlasIdeDebugTrace; AKind: TAtlasTraceKind; AAction: TContainedAction); reintroduce;
    end;
    THandler = record
      Name: string;
      Kinds: TAtlasTraceKinds;
      Event: TAtlasTraceEvent;
    end;
  private
    FHooks: array[TAtlasTraceKind] of THook;
    FHandlers: TArray<THandler>;
    /// <summary>Aktion der IDE für den Schritt AKind; nil, wenn sie fehlt.</summary>
    class function FindAction(AKind: TAtlasTraceKind): TContainedAction; static;
    /// <summary>Meldet den Schritt AKind mit Herkunft AOrigin an alle passenden Handler.</summary>
    procedure Notify(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin);
    /// <summary>Hängt sich an die Aktionen der Schritte, die Handler wollen; eine fehlende Aktion wird
    /// protokolliert.</summary>
    procedure Hook;
    /// <summary>Löst alle Haken an den Aktionen.</summary>
    procedure Unhook;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ASession: TAtlasIdeDebugSession);
    /// <summary>Empfänger unter AName für F7 und Umschalt+F7 anmelden (ein zweiter Aufruf mit demselben Namen
    /// ersetzt ihn); hängt Atlas an die Aktionen.</summary>
    procedure AddHandler(const AName: string; const AEvent: TAtlasTraceEvent);
    /// <summary>Wie AddHandler, für die Schritte AKinds.</summary>
    procedure AddStepHandler(const AName: string; AKinds: TAtlasTraceKinds; const AEvent: TAtlasTraceEvent);
    /// <summary>Empfänger abmelden; beim letzten hängt Atlas sich von den Aktionen ab.</summary>
    procedure RemoveHandler(const AName: string);
    /// <summary>Aus Atlas „Einzelne Anweisung“: Empfänger melden (Origin Atlas), dann fortsetzen; False ohne
    /// angehaltenen Prozess.</summary>
    function StepInto: Boolean;
    /// <summary>Vergisst alle Handler und löst die Haken.</summary>
    procedure Release;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Menus,
  ToolsAPI,
  Atlas.ToolsApi.Commands.IdeActions,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeDebugTrace.THook }

constructor TAtlasIdeDebugTrace.THook.Create(AOwner: TAtlasIdeDebugTrace; AKind: TAtlasTraceKind;
  AAction: TContainedAction);
begin
  FOwner := AOwner;
  FKind := AKind;
  inherited Create(AAction);
end;

procedure TAtlasIdeDebugTrace.THook.Intercept;
begin
  // Melden darf den Schritt nie verhindern; jeder Empfänger läuft unter der Sicherung.
  FOwner.Notify(FKind, TAtlasTraceOrigin.User);
  RunOriginal;
end;

type
  /// <summary>Taste mit Zusatztasten.</summary>
  TActionKey = record
    Key: Word;
    Shift: TShiftState;
  end;

const
  /// <summary>Übliche Tasten der Aktionen; Ersatz, wenn keine Aktion den Namen aus cActionNames trägt.</summary>
  cActionKeys: array[TAtlasTraceKind] of TActionKey = ((Key: VK_F7; Shift: []), (Key: VK_F7; Shift: [ssShift]),
    (Key: VK_F8; Shift: []), (Key: VK_F8; Shift: [ssShift]), (Key: VK_F4; Shift: []));

{ TAtlasIdeDebugTrace }

constructor TAtlasIdeDebugTrace.Create(ASession: TAtlasIdeDebugSession);
begin
  inherited Create;
  FSession := ASession;
end;

class function TAtlasIdeDebugTrace.FindAction(AKind: TAtlasTraceKind): TContainedAction;
var
  mShortCut: TShortCut;
begin
  // Ersatz: die Aktion mit dem üblichen Tastenkürzel.
  mShortCut := ShortCut(cActionKeys[AKind].Key, cActionKeys[AKind].Shift);
  Result := TAtlasIdeActions.Find(cActionNames[AKind], mShortCut);
end;

procedure TAtlasIdeDebugTrace.Notify(AKind: TAtlasTraceKind; AOrigin: TAtlasTraceOrigin);
var
  mHandlers: TArray<THandler>;
  mHandler: THandler;
begin
  // Kopie: Ein Empfänger darf sich dabei abmelden.
  mHandlers := Copy(FHandlers);
  for mHandler in mHandlers do
  begin
    if Assigned(mHandler.Event) and (AKind in mHandler.Kinds) then
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger,
        procedure
        begin
          mHandler.Event(AKind, AOrigin);
        end);
    end;
  end;
end;

procedure TAtlasIdeDebugTrace.Hook;
var
  mKind: TAtlasTraceKind;
  mAction: TContainedAction;
  mWanted: TAtlasTraceKinds;
  mHandler: THandler;
begin
  mWanted := [];
  for mHandler in FHandlers do
  begin
    mWanted := mWanted + mHandler.Kinds;
  end;
  for mKind := Low(TAtlasTraceKind) to High(TAtlasTraceKind) do
  begin
    if (FHooks[mKind] <> nil) or not (mKind in mWanted) then
    begin
      Continue;
    end;
    mAction := FindAction(mKind);
    if mAction <> nil then
    begin
      FHooks[mKind] := THook.Create(Self, mKind, mAction);
    end
    else
    begin
      TAtlasGuard.Log(Format('Debugger: Aktion %s nicht gefunden; der Schritt bleibt unverändert',
        [cActionNames[mKind]]));
    end;
  end;
end;

procedure TAtlasIdeDebugTrace.Unhook;
var
  mKind: TAtlasTraceKind;
begin
  for mKind := Low(TAtlasTraceKind) to High(TAtlasTraceKind) do
  begin
    FreeAndNil(FHooks[mKind]);
  end;
end;

procedure TAtlasIdeDebugTrace.AddHandler(const AName: string; const AEvent: TAtlasTraceEvent);
begin
  AddStepHandler(AName, cTraceKinds, AEvent);
end;

procedure TAtlasIdeDebugTrace.AddStepHandler(const AName: string; AKinds: TAtlasTraceKinds;
  const AEvent: TAtlasTraceEvent);
var
  mIndex: Integer;
  mHandler: THandler;
begin
  for mIndex := 0 to High(FHandlers) do
  begin
    if SameText(FHandlers[mIndex].Name, AName) then
    begin
      FHandlers[mIndex].Kinds := AKinds;
      FHandlers[mIndex].Event := AEvent;
      Hook;
      Exit;
    end;
  end;
  mHandler.Name := AName;
  mHandler.Kinds := AKinds;
  mHandler.Event := AEvent;
  SetLength(FHandlers, Length(FHandlers) + 1);
  FHandlers[High(FHandlers)] := mHandler;
  Hook;
end;

procedure TAtlasIdeDebugTrace.RemoveHandler(const AName: string);
var
  mIndex: Integer;
begin
  for mIndex := High(FHandlers) downto 0 do
  begin
    if SameText(FHandlers[mIndex].Name, AName) then
    begin
      FHandlers[mIndex].Event := nil;
      Delete(FHandlers, mIndex, 1);
    end;
  end;
  if Length(FHandlers) = 0 then
  begin
    Unhook;
  end;
end;

function TAtlasIdeDebugTrace.StepInto: Boolean;
begin
  Result := TAtlasIdeDebugSession.StoppedThread <> nil;
  if not Result then
  begin
    Exit;
  end;
  Notify(TAtlasTraceKind.TraceInto, TAtlasTraceOrigin.Atlas);
  Result := FSession.RunMode(ormStmtStepInto);
end;

procedure TAtlasIdeDebugTrace.Release;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FHandlers) do
  begin
    FHandlers[mIndex].Event := nil;
  end;
  FHandlers := nil;
  Unhook;
end;

end.
