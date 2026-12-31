/// <summary>Logik des Anhaltens beim nächsten Ereignis für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.EventBreak;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.EventBreak,
  System.JSON;

type
  /// <summary>Setzt IAtlasEventBreakLogic um.</summary>
  TAtlasEventBreakLogic = class(TInterfacedObject, IAtlasEventBreakLogic)
  public
    /// <inheritdoc/>
    function Arguments(AValue: string): string;
    /// <inheritdoc/>
    function ReadAnswer(AJson: TJSONValue; out AAnswer: TAtlasEventAnswer): Boolean;
    /// <inheritdoc/>
    function Select(const AHandlers: TArray<TAtlasEventHandler>; const AChoice: TAtlasEventChoice;
      const AExcluded, AVisibleForms: TArray<string>): TArray<Integer>;
    /// <inheritdoc/>
    function Locations(const AHandlers: TArray<TAtlasEventHandler>;
      const ASelected: TArray<Integer>): TArray<TAtlasEventLocation>;
    /// <inheritdoc/>
    function LocationAt(const ALocations: TArray<TAtlasEventLocation>; const AFileName: string;
      ALine: Integer): Integer;
    /// <inheritdoc/>
    function Identify(const AHandlers: TArray<TAtlasEventHandler>; const ALocation: TAtlasEventLocation;
      const ASenderName: string): Integer;
    /// <inheritdoc/>
    function Caption(const AHandlers: TArray<TAtlasEventHandler>; const ALocation: TAtlasEventLocation;
      AIdentified: Integer): string;
    /// <inheritdoc/>
    function Forms(AValue: TArray<TAtlasEventHandler>): TArray<string>;
    /// <inheritdoc/>
    function FormCountExpression: string;
    /// <inheritdoc/>
    function FormClassExpression(AValue: Integer): string;
    /// <inheritdoc/>
    function FormVisibleExpression(AValue: Integer): string;
    /// <inheritdoc/>
    function Unquote(AValue: string): string;
    /// <inheritdoc/>
    function ArmWay(AScope: TAtlasEventScope; AStopped: Boolean): TAtlasEventArmWay;
    /// <inheritdoc/>
    function PauseOutcome(AStopped: Boolean; AElapsedMs: UInt64; ALimitMs: Integer): TAtlasEventPauseOutcome;
    /// <inheritdoc/>
    function MayResume(APhase: TAtlasEventWatchPhase; AUserBreakpoint: Boolean): Boolean;
    /// <inheritdoc/>
    function StoppedAnew(const AWatch: TAtlasEventWatch; const AFileName: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function ArmCount(AValue: Integer): TAtlasEventArmCount;
    /// <inheritdoc/>
    function CountChoice(AValue: TAtlasEventChoice): TAtlasEventChoice;
    /// <inheritdoc/>
    function NeedsSender(AValue: TAtlasEventLocation): Boolean;
    /// <inheritdoc/>
    function FormCount(const AValue: string; out ACount: Integer): Boolean;
    /// <inheritdoc/>
    function IsTrue(AValue: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.EventBreak,
  Atlas.IDE.Debugger.Debug.Internals.EventBreakWatch;

{ TAtlasEventBreakLogic }

function TAtlasEventBreakLogic.Arguments(AValue: string): string;
begin
  Result := TAtlasEventBreak.Arguments(AValue);
end;

function TAtlasEventBreakLogic.ReadAnswer(AJson: TJSONValue; out AAnswer: TAtlasEventAnswer): Boolean;
begin
  Result := TAtlasEventBreak.ReadAnswer(AJson, AAnswer);
end;

function TAtlasEventBreakLogic.Select(const AHandlers: TArray<TAtlasEventHandler>; const AChoice: TAtlasEventChoice;
  const AExcluded, AVisibleForms: TArray<string>): TArray<Integer>;
begin
  Result := TAtlasEventBreak.Select(AHandlers, AChoice, AExcluded, AVisibleForms);
end;

function TAtlasEventBreakLogic.Locations(const AHandlers: TArray<TAtlasEventHandler>;
  const ASelected: TArray<Integer>): TArray<TAtlasEventLocation>;
begin
  Result := TAtlasEventBreak.Locations(AHandlers, ASelected);
end;

function TAtlasEventBreakLogic.LocationAt(const ALocations: TArray<TAtlasEventLocation>; const AFileName: string;
  ALine: Integer): Integer;
begin
  Result := TAtlasEventBreak.LocationAt(ALocations, AFileName, ALine);
end;

function TAtlasEventBreakLogic.Identify(const AHandlers: TArray<TAtlasEventHandler>;
  const ALocation: TAtlasEventLocation; const ASenderName: string): Integer;
begin
  Result := TAtlasEventBreak.Identify(AHandlers, ALocation, ASenderName);
end;

function TAtlasEventBreakLogic.Caption(const AHandlers: TArray<TAtlasEventHandler>;
  const ALocation: TAtlasEventLocation; AIdentified: Integer): string;
begin
  Result := TAtlasEventBreak.Caption(AHandlers, ALocation, AIdentified);
end;

function TAtlasEventBreakLogic.Forms(AValue: TArray<TAtlasEventHandler>): TArray<string>;
begin
  Result := TAtlasEventBreak.Forms(AValue);
end;

function TAtlasEventBreakLogic.FormCountExpression: string;
begin
  Result := TAtlasEventBreak.FormCountExpression;
end;

function TAtlasEventBreakLogic.FormClassExpression(AValue: Integer): string;
begin
  Result := TAtlasEventBreak.FormClassExpression(AValue);
end;

function TAtlasEventBreakLogic.FormVisibleExpression(AValue: Integer): string;
begin
  Result := TAtlasEventBreak.FormVisibleExpression(AValue);
end;

function TAtlasEventBreakLogic.Unquote(AValue: string): string;
begin
  Result := TAtlasEventBreak.Unquote(AValue);
end;

function TAtlasEventBreakLogic.ArmWay(AScope: TAtlasEventScope; AStopped: Boolean): TAtlasEventArmWay;
begin
  Result := TAtlasEventBreakWatch.ArmWay(AScope, AStopped);
end;

function TAtlasEventBreakLogic.PauseOutcome(AStopped: Boolean; AElapsedMs: UInt64;
  ALimitMs: Integer): TAtlasEventPauseOutcome;
begin
  Result := TAtlasEventBreakWatch.PauseOutcome(AStopped, AElapsedMs, ALimitMs);
end;

function TAtlasEventBreakLogic.MayResume(APhase: TAtlasEventWatchPhase; AUserBreakpoint: Boolean): Boolean;
begin
  Result := TAtlasEventBreakWatch.MayResume(APhase, AUserBreakpoint);
end;

function TAtlasEventBreakLogic.StoppedAnew(const AWatch: TAtlasEventWatch; const AFileName: string;
  ALine: Integer): Boolean;
begin
  Result := TAtlasEventBreakWatch.StoppedAnew(AWatch, AFileName, ALine);
end;

function TAtlasEventBreakLogic.ArmCount(AValue: Integer): TAtlasEventArmCount;
begin
  Result := TAtlasEventBreakWatch.ArmCount(AValue);
end;

function TAtlasEventBreakLogic.CountChoice(AValue: TAtlasEventChoice): TAtlasEventChoice;
begin
  Result := TAtlasEventBreakWatch.CountChoice(AValue);
end;

function TAtlasEventBreakLogic.NeedsSender(AValue: TAtlasEventLocation): Boolean;
begin
  Result := TAtlasEventBreakWatch.NeedsSender(AValue);
end;

function TAtlasEventBreakLogic.FormCount(const AValue: string; out ACount: Integer): Boolean;
begin
  Result := TAtlasEventBreakWatch.FormCount(AValue, ACount);
end;

function TAtlasEventBreakLogic.IsTrue(AValue: string): Boolean;
begin
  Result := TAtlasEventBreakWatch.IsTrue(AValue);
end;

end.
