/// <summary>Logik des Fortschritts beim Anhalten für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.StopProgress;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StopProgress;

type
  /// <summary>Setzt IAtlasDebugStopProgressLogic um.</summary>
  TAtlasDebugStopProgressLogic = class(TInterfacedObject, IAtlasDebugStopProgressLogic)
  public
    /// <inheritdoc/>
    procedure StopRestart(var AProgress: TAtlasStopProgress; AStop: Integer);
    /// <inheritdoc/>
    procedure StopDiscard(var AProgress: TAtlasStopProgress);
    /// <inheritdoc/>
    function StopNextRequest(var AProgress: TAtlasStopProgress): Integer;
    /// <inheritdoc/>
    function StopLocate(var AProgress: TAtlasStopProgress; AStackGone, AWithoutSource, AHasBuffer: Boolean;
      AMaxRetries: Integer): TAtlasStopLocation;
    /// <inheritdoc/>
    function StopIsNewest(const AProgress: TAtlasStopProgress; ARequest: Integer): Boolean;
    /// <inheritdoc/>
    function StopAccepts(const AProgress: TAtlasStopProgress; ARequest: Integer): Boolean;
    /// <inheritdoc/>
    function StopStillAt(const AProgress: TAtlasStopProgress; AStopCount: Integer; AHasThread: Boolean): Boolean;
    /// <inheritdoc/>
    function StopNext(var AProgress: TAtlasStopProgress; AStillAtStop: Boolean): TAtlasStopTick;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.StopProgress;

{ TAtlasDebugStopProgressLogic }

procedure TAtlasDebugStopProgressLogic.StopRestart(var AProgress: TAtlasStopProgress; AStop: Integer);
begin
  AProgress.Restart(AStop);
end;

procedure TAtlasDebugStopProgressLogic.StopDiscard(var AProgress: TAtlasStopProgress);
begin
  AProgress.Discard;
end;

function TAtlasDebugStopProgressLogic.StopNextRequest(var AProgress: TAtlasStopProgress): Integer;
begin
  Result := AProgress.NextRequest;
end;

function TAtlasDebugStopProgressLogic.StopLocate(var AProgress: TAtlasStopProgress;
  AStackGone, AWithoutSource, AHasBuffer: Boolean; AMaxRetries: Integer): TAtlasStopLocation;
begin
  Result := AProgress.Locate(AStackGone, AWithoutSource, AHasBuffer, AMaxRetries);
end;

function TAtlasDebugStopProgressLogic.StopIsNewest(const AProgress: TAtlasStopProgress; ARequest: Integer): Boolean;
begin
  Result := AProgress.IsNewest(ARequest);
end;

function TAtlasDebugStopProgressLogic.StopAccepts(const AProgress: TAtlasStopProgress; ARequest: Integer): Boolean;
begin
  Result := AProgress.Accepts(ARequest);
end;

function TAtlasDebugStopProgressLogic.StopStillAt(const AProgress: TAtlasStopProgress; AStopCount: Integer;
  AHasThread: Boolean): Boolean;
begin
  Result := AProgress.StillAt(AStopCount, AHasThread);
end;

function TAtlasDebugStopProgressLogic.StopNext(var AProgress: TAtlasStopProgress;
  AStillAtStop: Boolean): TAtlasStopTick;
begin
  Result := AProgress.Next(AStillAtStop);
end;

end.
