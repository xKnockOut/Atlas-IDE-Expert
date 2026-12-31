/// <summary>Logik von „Erneut anhängen“ für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik von „Erneut anhängen“ (#2171) für das Hosting (#3093): füllt TAtlasDebugReattachLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.Reattach und .ReattachFlow (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Reattach;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Reattach;

/// <summary>Logik aus Root.</summary>
function ReattachLogic: TAtlasDebugReattachLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseReattachLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseReattachLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.Reattach,
  Atlas.IDE.Debugger.Debug.Internals.ReattachFlow;

function ReattachLogic: TAtlasDebugReattachLogic;
begin
  Result.NameOf :=
    function(const APath: string): string
    begin
      Result := TAtlasReattach.NameOf(APath);
    end;
  Result.Decide :=
    function(const ATarget: string; const AProcesses: TAtlasReattachProcesses;
      out ACandidates: TAtlasReattachProcesses): TAtlasReattachDecision
    begin
      Result := TAtlasReattach.Decide(ATarget, AProcesses, ACandidates);
    end;
  Result.Pids :=
    function(const AProcesses: TAtlasReattachProcesses): TArray<Cardinal>
    begin
      Result := TAtlasReattach.Pids(AProcesses);
    end;
  Result.Arrival :=
    function(const ATarget: string; const AProcesses: TAtlasReattachProcesses; const AKnown: TArray<Cardinal>;
      out AProcess: TAtlasReattachProcess): Boolean
    begin
      Result := TAtlasReattach.Arrival(ATarget, AProcesses, AKnown, AProcess);
    end;
  Result.Cells :=
    function(const AProcess: TAtlasReattachProcess; const AFormat: TFormatSettings): TArray<string>
    begin
      Result := TAtlasReattach.Cells(AProcess, AFormat);
    end;
  Result.OffersWait :=
    function(const APath: string; AWaiting: Boolean): Boolean
    begin
      Result := TAtlasReattachFlow.OffersWait(APath, AWaiting);
    end;
  Result.Counts :=
    function(AGeneration, ACurrent: Integer; AWaiting: Boolean): Boolean
    begin
      Result := TAtlasReattachFlow.Counts(AGeneration, ACurrent, AWaiting);
    end;
  Result.GroupLeft :=
    function(AWaiting: Boolean; const AGroup, AWaitGroup: string): Boolean
    begin
      Result := TAtlasReattachFlow.GroupLeft(AWaiting, AGroup, AWaitGroup);
    end;
  Result.MenuStale :=
    function(const AGroup, AMenuGroup: string): Boolean
    begin
      Result := TAtlasReattachFlow.MenuStale(AGroup, AMenuGroup);
    end;
  Result.LastOf :=
    function(const AItems: TArray<string>): string
    begin
      Result := TAtlasReattachFlow.LastOf(AItems);
    end;
  Result.DefaultExe :=
    function(const ALast, AProjectTarget: string): string
    begin
      Result := TAtlasReattachFlow.DefaultExe(ALast, AProjectTarget);
    end;
end;

procedure UseReattachLogic;
begin
  TAtlasDebugReattachSlot.Use(ReattachLogic);
end;

procedure ReleaseReattachLogic;
begin
  TAtlasDebugReattachSlot.Release;
end;

end.
