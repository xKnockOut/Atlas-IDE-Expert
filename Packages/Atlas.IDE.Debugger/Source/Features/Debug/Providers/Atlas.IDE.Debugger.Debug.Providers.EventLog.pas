/// <summary>Logik des Ereignisprotokolls für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs EventLog für das Hosting (#3093): füllt TAtlasDebugEventLogLogic aus Root und legt sie in
/// TAtlasDebugEventLogSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic); ebenso die Ausgabestellen (#4002) in
/// TAtlasDebugEventSitesSlot und das Mitlesen von Logdateien in TAtlasDebugLogTailSlot.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.EventLog;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventSites,
  Atlas.IDE.Debugger.Debug.Contract.LogTail;

/// <summary>Logik aus Root.</summary>
function EventLogLogic: TAtlasDebugEventLogLogic;
/// <summary>Logik der Ausgabestellen aus Root (#4002).</summary>
function EventSitesLogic: TAtlasDebugEventSitesLogic;
/// <summary>Logik zum Mitlesen von Logdateien aus Root (#4002).</summary>
function LogTailLogic: TAtlasDebugLogTailLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseEventLogLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseEventLogLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.EventLog,
  Atlas.IDE.Debugger.Debug.Internals.EventLogFlow,
  Atlas.IDE.Debugger.Debug.Internals.EventSites,
  Atlas.IDE.Debugger.Debug.Internals.LogTail;

procedure FillEventLogLogicPart1(var ALogic: TAtlasDebugEventLogLogic);
begin
  ALogic.NewEventLog :=
    function: IAtlasEventLog
    begin
      Result := TAtlasEventLog.Create;
    end;
  ALogic.EventClassify :=
    function(const ALine: string; out AText, AThread: string): TAtlasEventKind
    begin
      Result := TAtlasEventLog.Classify(ALine, AText, AThread);
    end;
  ALogic.EventColorsParse :=
    function(const AText: string): TAtlasEventColors
    begin
      Result := TAtlasEventColors.Parse(AText);
    end;
  ALogic.EventColorOf :=
    function(const AColors: TAtlasEventColors; const AText: string; out AColor: Cardinal): Boolean
    var
      mColor: TAtlasColor;
    begin
      Result := AColors.TryColorOf(AText, mColor);
      AColor := mColor;
    end;
  ALogic.EventTimeText :=
    function(const AEntry: TAtlasEventEntry): string
    begin
      Result := AEntry.TimeText;
    end;
  ALogic.EventFilterValid :=
    function(const AFilter: TAtlasEventFilter): Boolean
    begin
      Result := AFilter.Valid;
    end;
  ALogic.EventJumpFind :=
    function(const AText: string): TAtlasEventJump
    begin
      Result := TAtlasEventJump.Find(AText);
    end;
  ALogic.EventSkipFromWindow :=
    function(AWatching: Boolean; AKind: TAtlasEventKind): Boolean
    begin
      Result := TAtlasEventLogFlow.SkipFromWindow(AWatching, AKind);
    end;
end;

procedure FillEventLogLogicPart2(var ALogic: TAtlasDebugEventLogLogic);
begin
  ALogic.EventFindSymbol :=
    function(const ACandidates: TArray<TAtlasSymbol>; const ASymbol: string; out AFound: TAtlasSymbol): Boolean
    begin
      Result := TAtlasEventLogFlow.FindSymbol(ACandidates, ASymbol, AFound);
    end;
  ALogic.EventSymbolName :=
    function(const ASymbol: string): string
    begin
      Result := TAtlasEventLogFlow.SymbolName(ASymbol);
    end;
  ALogic.EventElapsed :=
    function(AStartTick, ANow: UInt64): Int64
    begin
      Result := TAtlasEventLogFlow.Elapsed(AStartTick, ANow);
    end;
  ALogic.EventSaveName :=
    function(const AProject: string): string
    begin
      Result := TAtlasEventLogFlow.SaveName(AProject);
    end;
  ALogic.EventRefreshStep :=
    function(ADirty, AHasFrame, AVisible, ARunning: Boolean): TAtlasEventLogRefresh
    begin
      Result := TAtlasEventLogFlow.RefreshStep(ADirty, AHasFrame, AVisible, ARunning);
    end;
  ALogic.EventNeedsMerger :=
    function(const AMerger: IAtlasLogpointMerger; const APrefix: string): Boolean
    begin
      Result := TAtlasEventLogFlow.NeedsMerger(AMerger, APrefix);
    end;
  ALogic.EventLogpointStep :=
    function(const AMerger: IAtlasLogpointMerger; AKind: TAtlasEventKind; const AText: string;
      out AOutput: string): TAtlasLogpointStep
    begin
      Result := TAtlasEventLogFlow.LogpointStep(AMerger, AKind, AText, AOutput);
    end;
end;

function EventLogLogic: TAtlasDebugEventLogLogic;
begin
  Result := Default(TAtlasDebugEventLogLogic);
  FillEventLogLogicPart1(Result);
  FillEventLogLogicPart2(Result);
end;

/// <summary>Ausgabestellen der Spalte „Stelle“.</summary>
function EventSitesLogic: TAtlasDebugEventSitesLogic;
begin
  Result := Default(TAtlasDebugEventSitesLogic);
  Result.NewEventSites :=
    function: IAtlasEventSites
    begin
      Result := TAtlasEventSites.Create;
    end;
end;

/// <summary>Mitlesen von Logdateien.</summary>
function LogTailLogic: TAtlasDebugLogTailLogic;
begin
  Result := Default(TAtlasDebugLogTailLogic);
  Result.NewLogTail :=
    function(const AFileName: string; const AOpen: TAtlasLogOpen; ACodePage: Integer): IAtlasLogTail
    begin
      Result := TAtlasLogTail.Create(AFileName, AOpen, ACodePage);
    end;
end;

procedure UseEventLogLogic;
begin
  TAtlasDebugEventLogSlot.Use(EventLogLogic);
  TAtlasDebugEventSitesSlot.Use(EventSitesLogic);
  TAtlasDebugLogTailSlot.Use(LogTailLogic);
end;

procedure ReleaseEventLogLogic;
begin
  TAtlasDebugLogTailSlot.Release;
  TAtlasDebugEventSitesSlot.Release;
  TAtlasDebugEventLogSlot.Release;
end;

end.
