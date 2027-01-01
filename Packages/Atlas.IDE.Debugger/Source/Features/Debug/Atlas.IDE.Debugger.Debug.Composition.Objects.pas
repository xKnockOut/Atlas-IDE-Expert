/// <summary>Alle Objekte des Debuggers von der Anmeldung bis zur Abmeldung des Moduls.</summary>
/// <remarks>
/// Legt den Kontext (Atlas.IDE.Debugger.Debug.Hosting.Context) und die Dienste der vier Bereiche an und reicht der
/// Debug-Sitzung ihre Adapter. Die Shell hält genau ein Objekt davon und gibt es beim Abmelden frei; zuerst enden die
/// Lebensmarken, damit keine eingereihte Arbeit mehr ein freigegebenes Objekt anfasst.</remarks>
unit Atlas.IDE.Debugger.Debug.Composition.Objects;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Logic,
  Atlas.IDE.Debugger.Debug.Composition.Owner,
  Atlas.IDE.Debugger.Debug.Composition.ValuesObjects,
  Atlas.IDE.Debugger.Debug.Composition.BreakpointsObjects,
  Atlas.IDE.Debugger.Debug.Composition.StopsObjects,
  Atlas.IDE.Debugger.Debug.Composition.RunObjects;

type
  /// <summary>Kontext und Dienste des Debuggers, nach Bereichen gruppiert.</summary>
  TAtlasDebugObjects = class
  private
    FContext: TAtlasDebugContext;
    FOwner: TAtlasDebugOwner;
    FValues: TAtlasDebugValuesObjects;
    FBreakpoints: TAtlasDebugBreakpointsObjects;
    FStops: TAtlasDebugStopsObjects;
    FRun: TAtlasDebugRunObjects;
    /// <summary>Ziel der Debug-Sitzung und Auswertung im angehaltenen Thread setzen.</summary>
    procedure UseAdapters;
  public
    /// <summary>Alle Objekte zu den Diensten AHost und der Logik ALogic.</summary>
    constructor Create(const AHost: TAtlasDebugHost; const ALogic: TAtlasDebugLogicSet);
    destructor Destroy; override;
    /// <summary>Dienste und gemeinsame Objekte, die jeder Teil bekommt.</summary>
    property Context: TAtlasDebugContext read FContext;
    /// <summary>Werte und Auswertung, Speicher.</summary>
    property Values: TAtlasDebugValuesObjects read FValues;
    /// <summary>Haltepunkte und nächste Anweisung.</summary>
    property Breakpoints: TAtlasDebugBreakpointsObjects read FBreakpoints;
    /// <summary>Halt, Exceptions, Threads und Quelltexte.</summary>
    property Stops: TAtlasDebugStopsObjects read FStops;
    /// <summary>Lauf: Protokoll, Berichte, Start und Schritte.</summary>
    property Run: TAtlasDebugRunObjects read FRun;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.SessionTargetAdapter,
  Atlas.IDE.Debugger.Debug.Hosting.ThreadEvaluator;

{ TAtlasDebugObjects }

constructor TAtlasDebugObjects.Create(const AHost: TAtlasDebugHost; const ALogic: TAtlasDebugLogicSet);
begin
  inherited Create;
  FContext := TAtlasDebugContext.Create(AHost, ALogic);
  FOwner := TAtlasDebugOwner.Create;
  UseAdapters;
  FValues := TAtlasDebugValuesObjects.New(FContext, FOwner);
  FBreakpoints := TAtlasDebugBreakpointsObjects.New(FContext, FOwner);
  FStops := TAtlasDebugStopsObjects.New(FContext, FOwner, FValues, FBreakpoints);
  FRun := TAtlasDebugRunObjects.New(FContext, FOwner, FBreakpoints, FStops);
end;

destructor TAtlasDebugObjects.Destroy;
begin
  if FContext <> nil then
  begin
    FContext.Finish;
  end;
  FOwner.Free;
  if FContext <> nil then
  begin
    FContext.Session.UseAdapters(nil, nil);
  end;
  FContext.Free;
  inherited Destroy;
end;

procedure TAtlasDebugObjects.UseAdapters;
var
  mSession: TAtlasIdeDebugSession;
begin
  mSession := FContext.Session;
  mSession.UseAdapters(TAtlasIdeDebugTarget.Create(FContext),
    function: IAtlasDebugEvaluator
    begin
      Result := TAtlasIdeDebugThreadEvaluator.Create(mSession);
    end);
end;

end.
