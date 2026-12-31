/// <summary>Logik der Haltepunkte auf Methoden für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik der Haltepunkte auf Methoden für das Hosting (#3093): füllt TAtlasMethodBreakpointsLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.MethodBreakpoints) und legt sie in Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.MethodBreakpoints;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints;

/// <summary>Logik aus Root.</summary>
function MethodBreakpointsLogic: TAtlasMethodBreakpointsLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseMethodBreakpointsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseMethodBreakpointsLogic;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Internals.MethodGroupFlow;

/// <summary>Entscheidungen der Gruppe (TAtlasMethodGroupFlow) in ALogic.</summary>
procedure AddGroupFlow(var ALogic: TAtlasMethodBreakpointsLogic);
begin
  ALogic.StartGroup :=
    function(const ALast: TAtlasMethodGroup; const AStart: string): TAtlasMethodGroup
    begin
      Result := TAtlasMethodGroupFlow.StartGroup(ALast, AStart);
    end;
  ALogic.MergeKnown :=
    procedure(var AGroup: TAtlasMethodGroup; const AKnown: TArray<string>)
    begin
      TAtlasMethodGroupFlow.MergeKnown(AGroup, AKnown);
    end;
  ALogic.ToggleTo :=
    function(const AEnabled: TArray<Boolean>): Boolean
    begin
      Result := TAtlasMethodGroupFlow.ToggleTo(AEnabled);
    end;
  ALogic.HitNames :=
    function(const AHits: TAtlasMethodHits): string
    begin
      Result := TAtlasMethodGroupFlow.HitNames(AHits);
    end;
end;

function MethodBreakpointsLogic: TAtlasMethodBreakpointsLogic;
begin
  Result.Arguments :=
    function(AValue: TAtlasMethodQuery): string
    begin
      Result := TAtlasMethodBreakpoints.Arguments(AValue);
    end;
  Result.ReadAnswer :=
    function(AJson: TJSONValue; const AUriToPath: TAtlasUriToPath; out AAnswer: TAtlasMethodAnswer): Boolean
    begin
      Result := TAtlasMethodBreakpoints.ReadAnswer(AJson, AUriToPath, AAnswer);
    end;
  Result.NewHits :=
    function(const AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits): TAtlasMethodHits
    begin
      Result := TAtlasMethodBreakpoints.NewHits(AGroup, AHits);
    end;
  Result.Learn :=
    procedure(var AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits)
    begin
      TAtlasMethodBreakpoints.Learn(AGroup, AHits);
    end;
  Result.GroupName :=
    function(AValue: string): string
    begin
      Result := TAtlasMethodBreakpoints.GroupName(AValue);
    end;
  Result.StartPattern :=
    function(const AExpression, ALine: string): string
    begin
      Result := TAtlasMethodBreakpoints.StartPattern(AExpression, ALine);
    end;
  Result.IsBreakpointList :=
    function(const AName, AClassName: string): Boolean
    begin
      Result := TAtlasMethodBreakpoints.IsBreakpointList(AName, AClassName);
    end;
  Result.NewStore :=
    function: IAtlasMethodGroupStore
    begin
      Result := TAtlasMethodGroupStore.Create;
    end;
  AddGroupFlow(Result);
end;

procedure UseMethodBreakpointsLogic;
begin
  TAtlasDebugMethodBreakpointsSlot.Use(MethodBreakpointsLogic);
end;

procedure ReleaseMethodBreakpointsLogic;
begin
  TAtlasDebugMethodBreakpointsSlot.Release;
end;

end.
