/// <summary>Kennungen von Ereignis und Ende einer Suche im Verlauf für JSON.</summary>
unit Atlas.Common.History.Internals.Keys;

interface

uses
  Atlas.Common.History.Contract;

type
  /// <summary>Kennungen von Ereignis und Ende einer Suche im Verlauf für JSON.</summary>
  TSymbolHistory = class abstract
  public
    /// <summary>"changed", "introduced", "renamed", "moved".</summary>
    class function EventKey(AKind: TSymbolEventKind): string; static;
    /// <summary>"", "limit", "timeLimit", "cancelled", "hops", "noHistory", "failed".</summary>
    class function StopKey(AStop: TSymbolHistoryStop): string; overload; static;
    /// <summary>"", "limit", "timeLimit", "cancelled", "failed".</summary>
    class function StopKey(AStop: TTextHistoryStop): string; overload; static;
  end;

implementation

{ TSymbolHistory }

class function TSymbolHistory.EventKey(AKind: TSymbolEventKind): string;
begin
  case AKind of
    TSymbolEventKind.Introduced:
      Result := 'introduced';
    TSymbolEventKind.Renamed:
      Result := 'renamed';
    TSymbolEventKind.Moved:
      Result := 'moved';
  else
    Result := 'changed';
  end;
end;

class function TSymbolHistory.StopKey(AStop: TSymbolHistoryStop): string;
begin
  case AStop of
    TSymbolHistoryStop.Limit:
      Result := 'limit';
    TSymbolHistoryStop.TimeLimit:
      Result := 'timeLimit';
    TSymbolHistoryStop.Cancelled:
      Result := 'cancelled';
    TSymbolHistoryStop.Hops:
      Result := 'hops';
    TSymbolHistoryStop.NoHistory:
      Result := 'noHistory';
    TSymbolHistoryStop.Failed:
      Result := 'failed';
  else
    Result := '';
  end;
end;

class function TSymbolHistory.StopKey(AStop: TTextHistoryStop): string;
begin
  Result := '';
  case AStop of
    TTextHistoryStop.None:
      ;
    TTextHistoryStop.Limit:
      Result := StopKey(TSymbolHistoryStop.Limit);
    TTextHistoryStop.TimeLimit:
      Result := StopKey(TSymbolHistoryStop.TimeLimit);
    TTextHistoryStop.Cancelled:
      Result := StopKey(TSymbolHistoryStop.Cancelled);
    TTextHistoryStop.Failed:
      Result := StopKey(TSymbolHistoryStop.Failed);
  end;
end;

end.
