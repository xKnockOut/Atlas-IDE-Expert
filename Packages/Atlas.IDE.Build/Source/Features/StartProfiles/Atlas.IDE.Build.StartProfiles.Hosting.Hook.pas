/// <summary>Haken an „Start“ und „Ohne Debugger starten“ der IDE, damit Aufgaben vor dem Start und nach dem Ende
/// laufen.</summary>
/// <remarks>
/// Haken an „Start“ und „Ohne Debugger starten“ der IDE (#2300), damit Aufgaben vor dem Start und nach dem Ende des
/// Programms laufen können (Ablauf: Atlas.IDE.Build.StartProfiles.Providers.Launch):
/// - Jede der beiden Aktionen bekommt einen TAtlasIdeActionHook (Atlas.ToolsApi.Commands.ActionHook); er setzt sich als
///   OnExecute der Aktion und gibt sie beim Freigeben zurück. Das deckt Taste, Menü, Werkzeugleiste, Palette und
///   „Start“ der Willkommensseite ab, die über dieselbe Aktion laufen (TAtlasIdeStartOptions.Execute).
/// - Proceed führt die Aktion aus wie ohne Atlas. Scheitert die Anbindung (Fehler im Ablauf, Teil Tasks von der
///   Sicherung abgeschaltet), startet das Programm trotzdem wie sonst: Die Taste darf nie ins Leere gehen.
/// - Die Aktionen sucht die Shell in der IDE (TAtlasIdeStartOptions.FindAction); fehlt eine, steht das im Protokoll und
///   für diesen Weg gilt nichts.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.StartProfiles.Hosting.Hook;

interface

uses
  System.SysUtils,
  System.Actions,
  Atlas.ToolsApi.Commands.ActionHook;

type
  /// <summary>Haken an einer Startaktion der IDE.</summary>
  TAtlasIdeStartHook = class(TAtlasIdeActionHook)
  private
    FDebugger: Boolean;
    FOnStart: TProc<Boolean>;
  protected
    procedure Intercept; override;
  public
    /// <summary>Hängt sich an die Aktion AAction; ADebugger unterscheidet „Start“ von „Ohne Debugger starten“, AOnStart
    /// erhält den Start.</summary>
    constructor Create(AAction: TContainedAction; ADebugger: Boolean; const AOnStart: TProc<Boolean>); reintroduce;
  end;

  /// <summary>Beide Startaktionen; AOnStart bekommt, ob mit Debugger gestartet wird.</summary>
  TAtlasIdeStartHooks = class
  private
    FRun: TAtlasIdeStartHook;
    FRunNoDebug: TAtlasIdeStartHook;
    /// <summary>Haken für die Aktion AAction; nil mit Protokollzeile, wenn es die Aktion nicht gibt.</summary>
    class function HookFor(AAction: TContainedAction; ADebugger: Boolean;
      const AOnStart: TProc<Boolean>): TAtlasIdeStartHook; static;
  public
    /// <summary>ARun ist die Aktion „Start“, ARunNoDebug „Ohne Debugger starten“ (die Shell findet sie in der IDE);
    /// nil: für diesen Weg gilt nichts.</summary>
    constructor Create(ARun, ARunNoDebug: TContainedAction; const AOnStart: TProc<Boolean>);
    destructor Destroy; override;
    /// <summary>Die Aktion wie ohne Atlas ausführen.</summary>
    procedure Proceed(ADebugger: Boolean);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasIdeStartHook }

constructor TAtlasIdeStartHook.Create(AAction: TContainedAction; ADebugger: Boolean; const AOnStart: TProc<Boolean>);
begin
  FDebugger := ADebugger;
  FOnStart := AOnStart;
  inherited Create(AAction);
end;

procedure TAtlasIdeStartHook.Intercept;
begin
  if not TAtlasGuard.Run(TAtlasFeature.Tasks,
    procedure
    begin
      FOnStart(FDebugger);
    end) then
  begin
    RunOriginal;
  end;
end;

{ TAtlasIdeStartHooks }

constructor TAtlasIdeStartHooks.Create(ARun, ARunNoDebug: TContainedAction; const AOnStart: TProc<Boolean>);
begin
  inherited Create;
  FRun := HookFor(ARun, True, AOnStart);
  FRunNoDebug := HookFor(ARunNoDebug, False, AOnStart);
end;

destructor TAtlasIdeStartHooks.Destroy;
begin
  FreeAndNil(FRun);
  FreeAndNil(FRunNoDebug);
  inherited Destroy;
end;

class function TAtlasIdeStartHooks.HookFor(AAction: TContainedAction; ADebugger: Boolean;
  const AOnStart: TProc<Boolean>): TAtlasIdeStartHook;
begin
  Result := nil;
  if AAction = nil then
  begin
    TAtlasGuard.Log('Start profiles: IDE action Run or Run Without Debugging not found');
    Exit;
  end;
  Result := TAtlasIdeStartHook.Create(AAction, ADebugger, AOnStart);
end;

procedure TAtlasIdeStartHooks.Proceed(ADebugger: Boolean);
var
  mHook: TAtlasIdeStartHook;
begin
  mHook := FRunNoDebug;
  if ADebugger then
  begin
    mHook := FRun;
  end;
  if mHook <> nil then
  begin
    mHook.RunOriginal;
  end;
end;

end.
