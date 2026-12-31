/// <summary>Logik des Anhaltens beim nächsten Ereignis für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik des Anhaltens beim nächsten Ereignis für das Hosting (#3093): füllt TAtlasEventBreakLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.EventBreak mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.EventBreak, Atlas.IDE.Debugger.Debug.Internals.EventBreakWatch) und legt sie in
/// Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.EventBreak;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.EventBreak;

/// <summary>Logik aus Root.</summary>
function EventBreakLogic: TAtlasEventBreakLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseEventBreakLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseEventBreakLogic;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.EventBreak,
  Atlas.IDE.Debugger.Debug.Internals.EventBreakWatch;

/// <summary>Teile aus TAtlasEventBreak: Anfrage, Antwort, Auswahl und Orte.</summary>
procedure AddHandlers(var ALogic: TAtlasEventBreakLogic);
begin
  ALogic.Arguments :=
    function(AValue: string): string
    begin
      Result := TAtlasEventBreak.Arguments(AValue);
    end;
  ALogic.ReadAnswer :=
    function(AJson: TJSONValue; out AAnswer: TAtlasEventAnswer): Boolean
    begin
      Result := TAtlasEventBreak.ReadAnswer(AJson, AAnswer);
    end;
  ALogic.Select :=
    function(const AHandlers: TArray<TAtlasEventHandler>; const AChoice: TAtlasEventChoice; const AExcluded,
      AVisibleForms: TArray<string>): TArray<Integer>
    begin
      Result := TAtlasEventBreak.Select(AHandlers, AChoice, AExcluded, AVisibleForms);
    end;
  ALogic.Locations :=
    function(const AHandlers: TArray<TAtlasEventHandler>; const ASelected: TArray<Integer>): TArray<TAtlasEventLocation>
    begin
      Result := TAtlasEventBreak.Locations(AHandlers, ASelected);
    end;
  ALogic.LocationAt :=
    function(const ALocations: TArray<TAtlasEventLocation>; const AFileName: string; ALine: Integer): Integer
    begin
      Result := TAtlasEventBreak.LocationAt(ALocations, AFileName, ALine);
    end;
  ALogic.Identify :=
    function(const AHandlers: TArray<TAtlasEventHandler>; const ALocation: TAtlasEventLocation;
      const ASenderName: string): Integer
    begin
      Result := TAtlasEventBreak.Identify(AHandlers, ALocation, ASenderName);
    end;
  ALogic.Caption :=
    function(const AHandlers: TArray<TAtlasEventHandler>; const ALocation: TAtlasEventLocation;
      AIdentified: Integer): string
    begin
      Result := TAtlasEventBreak.Caption(AHandlers, ALocation, AIdentified);
    end;
end;

/// <summary>Teile aus TAtlasEventBreak zu Formularen und Werten der IDE.</summary>
procedure AddForms(var ALogic: TAtlasEventBreakLogic);
begin
  ALogic.Forms :=
    function(AValue: TArray<TAtlasEventHandler>): TArray<string>
    begin
      Result := TAtlasEventBreak.Forms(AValue);
    end;
  ALogic.FormCountExpression :=
    function: string
    begin
      Result := TAtlasEventBreak.FormCountExpression;
    end;
  ALogic.FormClassExpression :=
    function(AValue: Integer): string
    begin
      Result := TAtlasEventBreak.FormClassExpression(AValue);
    end;
  ALogic.FormVisibleExpression :=
    function(AValue: Integer): string
    begin
      Result := TAtlasEventBreak.FormVisibleExpression(AValue);
    end;
  ALogic.Unquote :=
    function(AValue: string): string
    begin
      Result := TAtlasEventBreak.Unquote(AValue);
    end;
end;

/// <summary>Teile aus TAtlasEventBreakWatch: Beobachtung und Scharfschalten.</summary>
procedure AddWatch(var ALogic: TAtlasEventBreakLogic);
begin
  ALogic.ArmWay :=
    function(AScope: TAtlasEventScope; AStopped: Boolean): TAtlasEventArmWay
    begin
      Result := TAtlasEventBreakWatch.ArmWay(AScope, AStopped);
    end;
  ALogic.PauseOutcome :=
    function(AStopped: Boolean; AElapsedMs: UInt64; ALimitMs: Integer): TAtlasEventPauseOutcome
    begin
      Result := TAtlasEventBreakWatch.PauseOutcome(AStopped, AElapsedMs, ALimitMs);
    end;
  ALogic.StoppedAnew :=
    function(const AWatch: TAtlasEventWatch; const AFileName: string; ALine: Integer): Boolean
    begin
      Result := TAtlasEventBreakWatch.StoppedAnew(AWatch, AFileName, ALine);
    end;
  ALogic.ArmCount :=
    function(AValue: Integer): TAtlasEventArmCount
    begin
      Result := TAtlasEventBreakWatch.ArmCount(AValue);
    end;
  ALogic.CountChoice :=
    function(AValue: TAtlasEventChoice): TAtlasEventChoice
    begin
      Result := TAtlasEventBreakWatch.CountChoice(AValue);
    end;
  ALogic.NeedsSender :=
    function(AValue: TAtlasEventLocation): Boolean
    begin
      Result := TAtlasEventBreakWatch.NeedsSender(AValue);
    end;
  ALogic.FormCount :=
    function(const AValue: string; out ACount: Integer): Boolean
    begin
      Result := TAtlasEventBreakWatch.FormCount(AValue, ACount);
    end;
  ALogic.IsTrue :=
    function(AValue: string): Boolean
    begin
      Result := TAtlasEventBreakWatch.IsTrue(AValue);
    end;
end;

function EventBreakLogic: TAtlasEventBreakLogic;
begin
  Result := Default(TAtlasEventBreakLogic);
  AddHandlers(Result);
  AddForms(Result);
  AddWatch(Result);
end;

procedure UseEventBreakLogic;
begin
  TAtlasDebugEventBreakSlot.Use(EventBreakLogic);
end;

procedure ReleaseEventBreakLogic;
begin
  TAtlasDebugEventBreakSlot.Release;
end;

end.
