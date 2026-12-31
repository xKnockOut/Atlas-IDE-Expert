/// <summary>Logik der Haltepunkte auf Methoden für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.MethodBreakpoints;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints,
  System.JSON;

type
  /// <summary>Setzt IAtlasMethodBreakpointsLogic um.</summary>
  TAtlasMethodBreakpointsLogic = class(TInterfacedObject, IAtlasMethodBreakpointsLogic)
  public
    /// <inheritdoc/>
    function Arguments(AValue: TAtlasMethodQuery): string;
    /// <inheritdoc/>
    function ReadAnswer(AJson: TJSONValue; const AUriToPath: TAtlasUriToPath; out AAnswer: TAtlasMethodAnswer): Boolean;
    /// <inheritdoc/>
    function NewHits(const AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits): TAtlasMethodHits;
    /// <inheritdoc/>
    procedure Learn(var AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits);
    /// <inheritdoc/>
    function GroupName(AValue: string): string;
    /// <inheritdoc/>
    function StartPattern(const AExpression, ALine: string): string;
    /// <inheritdoc/>
    function IsBreakpointList(const AName, AClassName: string): Boolean;
    /// <inheritdoc/>
    function NewStore: IAtlasMethodGroupStore;
    /// <inheritdoc/>
    function StartGroup(const ALast: TAtlasMethodGroup; const AStart: string): TAtlasMethodGroup;
    /// <inheritdoc/>
    function SearchedGroup(const AGroup: TAtlasMethodGroup; const AQuery: TAtlasMethodQuery): TAtlasMethodGroup;
    /// <inheritdoc/>
    procedure MergeKnown(var AGroup: TAtlasMethodGroup; const AKnown: TArray<string>);
    /// <inheritdoc/>
    function ToggleTo(const AEnabled: TArray<Boolean>): Boolean;
    /// <inheritdoc/>
    function HitNames(const AHits: TAtlasMethodHits): string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.MethodBreakpoints,
  Atlas.IDE.Debugger.Debug.Internals.MethodGroupFlow;

{ TAtlasMethodBreakpointsLogic }

function TAtlasMethodBreakpointsLogic.Arguments(AValue: TAtlasMethodQuery): string;
begin
  Result := TAtlasMethodBreakpoints.Arguments(AValue);
end;

function TAtlasMethodBreakpointsLogic.ReadAnswer(AJson: TJSONValue; const AUriToPath: TAtlasUriToPath;
  out AAnswer: TAtlasMethodAnswer): Boolean;
begin
  Result := TAtlasMethodBreakpoints.ReadAnswer(AJson, AUriToPath, AAnswer);
end;

function TAtlasMethodBreakpointsLogic.NewHits(const AGroup: TAtlasMethodGroup;
  const AHits: TAtlasMethodHits): TAtlasMethodHits;
begin
  Result := TAtlasMethodBreakpoints.NewHits(AGroup, AHits);
end;

procedure TAtlasMethodBreakpointsLogic.Learn(var AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits);
begin
  TAtlasMethodBreakpoints.Learn(AGroup, AHits);
end;

function TAtlasMethodBreakpointsLogic.GroupName(AValue: string): string;
begin
  Result := TAtlasMethodBreakpoints.GroupName(AValue);
end;

function TAtlasMethodBreakpointsLogic.StartPattern(const AExpression, ALine: string): string;
begin
  Result := TAtlasMethodBreakpoints.StartPattern(AExpression, ALine);
end;

function TAtlasMethodBreakpointsLogic.IsBreakpointList(const AName, AClassName: string): Boolean;
begin
  Result := TAtlasMethodBreakpoints.IsBreakpointList(AName, AClassName);
end;

function TAtlasMethodBreakpointsLogic.NewStore: IAtlasMethodGroupStore;
begin
  Result := TAtlasMethodGroupStore.Create;
end;

function TAtlasMethodBreakpointsLogic.StartGroup(const ALast: TAtlasMethodGroup;
  const AStart: string): TAtlasMethodGroup;
begin
  Result := TAtlasMethodGroupFlow.StartGroup(ALast, AStart);
end;

function TAtlasMethodBreakpointsLogic.SearchedGroup(const AGroup: TAtlasMethodGroup;
  const AQuery: TAtlasMethodQuery): TAtlasMethodGroup;
begin
  Result := TAtlasMethodGroupFlow.SearchedGroup(AGroup, AQuery);
end;

procedure TAtlasMethodBreakpointsLogic.MergeKnown(var AGroup: TAtlasMethodGroup; const AKnown: TArray<string>);
begin
  TAtlasMethodGroupFlow.MergeKnown(AGroup, AKnown);
end;

function TAtlasMethodBreakpointsLogic.ToggleTo(const AEnabled: TArray<Boolean>): Boolean;
begin
  Result := TAtlasMethodGroupFlow.ToggleTo(AEnabled);
end;

function TAtlasMethodBreakpointsLogic.HitNames(const AHits: TAtlasMethodHits): string;
begin
  Result := TAtlasMethodGroupFlow.HitNames(AHits);
end;

end.
