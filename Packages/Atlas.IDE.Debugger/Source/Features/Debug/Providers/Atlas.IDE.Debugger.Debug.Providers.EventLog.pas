/// <summary>Logik des Ereignisprotokolls für das Hosting, umgesetzt mit den Internals des Features (#4002,
/// #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.EventLog;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventSites,
  Atlas.IDE.Debugger.Debug.Contract.LogTail,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Setzt IAtlasDebugEventLogLogic um.</summary>
  TAtlasDebugEventLogLogic = class(TInterfacedObject, IAtlasDebugEventLogLogic)
  public
    /// <inheritdoc/>
    function NewEventLog: IAtlasEventLog;
    /// <inheritdoc/>
    function EventClassify(const ALine: string; out AText, AThread: string): TAtlasEventKind;
    /// <inheritdoc/>
    function EventColorsParse(const AText: string): TAtlasEventColors;
    /// <inheritdoc/>
    function EventColorsNormalize(const AText: string): string;
    /// <inheritdoc/>
    function EventColorOf(const AColors: TAtlasEventColors; const AText: string; out AColor: Cardinal): Boolean;
    /// <inheritdoc/>
    function EventTimeText(const AEntry: TAtlasEventEntry): string;
    /// <inheritdoc/>
    function EventFilterValid(const AFilter: TAtlasEventFilter): Boolean;
    /// <inheritdoc/>
    function EventJumpFind(const AText: string): TAtlasEventJump;
    /// <inheritdoc/>
    function EventSkipFromWindow(AWatching: Boolean; AKind: TAtlasEventKind): Boolean;
    /// <inheritdoc/>
    function EventFirstNew(AKnown: Integer; const ATail: TArray<string>; ACount: Integer;
      const ALineAt: TAtlasEventLineAt): Integer;
    /// <inheritdoc/>
    function EventFindSymbol(const ACandidates: TArray<TAtlasSymbol>; const ASymbol: string;
      out AFound: TAtlasSymbol): Boolean;
    /// <inheritdoc/>
    function EventSymbolName(const ASymbol: string): string;
    /// <inheritdoc/>
    function EventElapsed(AStartTick, ANow: UInt64): Int64;
    /// <inheritdoc/>
    function EventSaveName(const AProject: string): string;
    /// <inheritdoc/>
    function EventRefreshStep(ADirty, AHasFrame, AVisible, ARunning: Boolean): TAtlasEventLogRefresh;
    /// <inheritdoc/>
    function EventNeedsMerger(const AMerger: IAtlasLogpointMerger; const APrefix: string): Boolean;
    /// <inheritdoc/>
    function EventLogpointStep(const AMerger: IAtlasLogpointMerger; AKind: TAtlasEventKind; const AText: string;
      out AOutput: string): TAtlasLogpointStep;
  end;

  /// <summary>Setzt IAtlasDebugEventSitesLogic um.</summary>
  TAtlasDebugEventSitesLogic = class(TInterfacedObject, IAtlasDebugEventSitesLogic)
  public
    /// <inheritdoc/>
    function NewEventSites: IAtlasEventSites;
    /// <inheritdoc/>
    function NewEventSiteWait: IAtlasEventSiteWait;
  end;

  /// <summary>Setzt IAtlasDebugLogTailLogic um.</summary>
  TAtlasDebugLogTailLogic = class(TInterfacedObject, IAtlasDebugLogTailLogic)
  public
    /// <inheritdoc/>
    function NewLogTail(const AFileName: string; const AOpen: TAtlasLogOpen;
      const ALook: TAtlasLogLook; ACodePage: Integer): IAtlasLogTail;
    /// <inheritdoc/>
    function NewReaders: IAtlasLogReaders;
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  Atlas.IDE.Debugger.Debug.Internals.EventLog,
  Atlas.IDE.Debugger.Debug.Internals.EventLogFlow,
  Atlas.IDE.Debugger.Debug.Internals.EventSites,
  Atlas.IDE.Debugger.Debug.Internals.EventSiteWait,
  Atlas.IDE.Debugger.Debug.Internals.LogReader,
  Atlas.IDE.Debugger.Debug.Internals.LogTail;

{ TAtlasDebugEventLogLogic }

function TAtlasDebugEventLogLogic.NewEventLog: IAtlasEventLog;
begin
  Result := TAtlasEventLog.Create;
end;

function TAtlasDebugEventLogLogic.EventClassify(const ALine: string; out AText, AThread: string): TAtlasEventKind;
begin
  Result := TAtlasEventLog.Classify(ALine, AText, AThread);
end;

function TAtlasDebugEventLogLogic.EventColorsParse(const AText: string): TAtlasEventColors;
begin
  Result := TAtlasEventColors.Parse(AText);
end;

function TAtlasDebugEventLogLogic.EventColorsNormalize(const AText: string): string;
begin
  Result := TAtlasEventColors.Normalize(AText);
end;

function TAtlasDebugEventLogLogic.EventColorOf(const AColors: TAtlasEventColors; const AText: string;
  out AColor: Cardinal): Boolean;
var
  mColor: TAtlasColor;
begin
  Result := AColors.TryColorOf(AText, mColor);
  AColor := mColor;
end;

function TAtlasDebugEventLogLogic.EventTimeText(const AEntry: TAtlasEventEntry): string;
begin
  Result := AEntry.TimeText;
end;

function TAtlasDebugEventLogLogic.EventFilterValid(const AFilter: TAtlasEventFilter): Boolean;
begin
  Result := AFilter.Valid;
end;

function TAtlasDebugEventLogLogic.EventJumpFind(const AText: string): TAtlasEventJump;
begin
  Result := TAtlasEventJump.Find(AText);
end;

function TAtlasDebugEventLogLogic.EventSkipFromWindow(AWatching: Boolean; AKind: TAtlasEventKind): Boolean;
begin
  Result := TAtlasEventLogFlow.SkipFromWindow(AWatching, AKind);
end;

function TAtlasDebugEventLogLogic.EventFirstNew(AKnown: Integer; const ATail: TArray<string>; ACount: Integer;
  const ALineAt: TAtlasEventLineAt): Integer;
begin
  Result := TAtlasEventLogFlow.FirstNew(AKnown, ATail, ACount, ALineAt);
end;

function TAtlasDebugEventLogLogic.EventFindSymbol(const ACandidates: TArray<TAtlasSymbol>; const ASymbol: string;
  out AFound: TAtlasSymbol): Boolean;
begin
  Result := TAtlasEventLogFlow.FindSymbol(ACandidates, ASymbol, AFound);
end;

function TAtlasDebugEventLogLogic.EventSymbolName(const ASymbol: string): string;
begin
  Result := TAtlasEventLogFlow.SymbolName(ASymbol);
end;

function TAtlasDebugEventLogLogic.EventElapsed(AStartTick, ANow: UInt64): Int64;
begin
  Result := TAtlasEventLogFlow.Elapsed(AStartTick, ANow);
end;

function TAtlasDebugEventLogLogic.EventSaveName(const AProject: string): string;
begin
  Result := TAtlasEventLogFlow.SaveName(AProject);
end;

function TAtlasDebugEventLogLogic.EventRefreshStep(ADirty, AHasFrame, AVisible,
  ARunning: Boolean): TAtlasEventLogRefresh;
begin
  Result := TAtlasEventLogFlow.RefreshStep(ADirty, AHasFrame, AVisible, ARunning);
end;

function TAtlasDebugEventLogLogic.EventNeedsMerger(const AMerger: IAtlasLogpointMerger; const APrefix: string): Boolean;
begin
  Result := TAtlasEventLogFlow.NeedsMerger(AMerger, APrefix);
end;

function TAtlasDebugEventLogLogic.EventLogpointStep(const AMerger: IAtlasLogpointMerger; AKind: TAtlasEventKind;
  const AText: string; out AOutput: string): TAtlasLogpointStep;
begin
  Result := TAtlasEventLogFlow.LogpointStep(AMerger, AKind, AText, AOutput);
end;

{ TAtlasDebugEventSitesLogic }

function TAtlasDebugEventSitesLogic.NewEventSites: IAtlasEventSites;
begin
  Result := TAtlasEventSites.Create;
end;

function TAtlasDebugEventSitesLogic.NewEventSiteWait: IAtlasEventSiteWait;
begin
  Result := TAtlasEventSiteWait.Create;
end;

{ TAtlasDebugLogTailLogic }

function TAtlasDebugLogTailLogic.NewLogTail(const AFileName: string; const AOpen: TAtlasLogOpen;
  const ALook: TAtlasLogLook; ACodePage: Integer): IAtlasLogTail;
begin
  Result := TAtlasLogTail.Create(AFileName, AOpen, ALook, ACodePage);
end;

function TAtlasDebugLogTailLogic.NewReaders: IAtlasLogReaders;
begin
  Result := TAtlasLogReaders.Create;
end;

end.
