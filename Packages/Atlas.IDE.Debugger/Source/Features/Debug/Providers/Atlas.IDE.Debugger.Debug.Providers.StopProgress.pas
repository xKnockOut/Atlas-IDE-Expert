/// <summary>Logik des Fortschritts beim Anhalten für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik des Bereichs StopProgress für das Hosting (#3093): füllt TAtlasDebugStopProgressLogic aus Root und legt sie in
/// TAtlasDebugStopProgressSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.StopProgress;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StopProgress;

/// <summary>Logik aus Root.</summary>
function StopProgressLogic: TAtlasDebugStopProgressLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseStopProgressLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseStopProgressLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.StopProgress;

function StopProgressLogic: TAtlasDebugStopProgressLogic;
begin
  Result.StopRestart :=
    procedure(var AProgress: TAtlasStopProgress; AStop: Integer)
    begin
      AProgress.Restart(AStop);
    end;
  Result.StopDiscard :=
    procedure(var AProgress: TAtlasStopProgress)
    begin
      AProgress.Discard;
    end;
  Result.StopNextRequest :=
    function(var AProgress: TAtlasStopProgress): Integer
    begin
      Result := AProgress.NextRequest;
    end;
  Result.StopLocate :=
    function(var AProgress: TAtlasStopProgress; AStackGone, AWithoutSource, AHasBuffer: Boolean;
      AMaxRetries: Integer): TAtlasStopLocation
    begin
      Result := AProgress.Locate(AStackGone, AWithoutSource, AHasBuffer, AMaxRetries);
    end;
  Result.StopIsNewest :=
    function(const AProgress: TAtlasStopProgress; ARequest: Integer): Boolean
    begin
      Result := AProgress.IsNewest(ARequest);
    end;
  Result.StopAccepts :=
    function(const AProgress: TAtlasStopProgress; ARequest: Integer): Boolean
    begin
      Result := AProgress.Accepts(ARequest);
    end;
  Result.StopStillAt :=
    function(const AProgress: TAtlasStopProgress; AStopCount: Integer; AHasThread: Boolean): Boolean
    begin
      Result := AProgress.StillAt(AStopCount, AHasThread);
    end;
  Result.StopNext :=
    function(var AProgress: TAtlasStopProgress; AStillAtStop: Boolean): TAtlasStopTick
    begin
      Result := AProgress.Next(AStillAtStop);
    end;
end;

procedure UseStopProgressLogic;
begin
  TAtlasDebugStopProgressSlot.Use(StopProgressLogic);
end;

procedure ReleaseStopProgressLogic;
begin
  TAtlasDebugStopProgressSlot.Release;
end;

end.
