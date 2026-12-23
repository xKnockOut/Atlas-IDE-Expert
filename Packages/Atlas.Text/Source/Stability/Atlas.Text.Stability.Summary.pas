/// <summary>Auswertung des Stabilitätsbuchs (#4016): Filter nach Zeitraum, Version und Art, Verlauf je Tag mit
/// Versionsgrenzen, Kennzahlen je Version und die Ereignisse eines Tages.</summary>
/// <remarks>
/// Tage zählen in Ortszeit: AUtcOffset ist der Abstand der Ortszeit zu UTC als TDateTime (eine Stunde = 1/24); der
/// Reiter übergibt den aktuellen Abstand, der Server 0 (Tage in UTC). Über eine Zeitumstellung hinweg kann ein
/// Ereignis kurz vor oder nach Mitternacht so beim Nachbartag landen; für einen Verlauf über Wochen genügt das.
/// </remarks>
unit Atlas.Text.Stability.Summary;

interface

uses
  Atlas.Text.Stability.Contract;

type
  TStabilitySummary = class
  public const
    /// <summary>Ein Hänger zählt in der Spalte „Hänger &gt; 1 s“, wenn er länger dauert.</summary>
    cLongHangMs = 1000;
  public
    /// <summary>Die Ereignisse, die AFilter durchlässt; Reihenfolge bleibt.</summary>
    class function Filter(const AEvents: TArray<TStabilityEvent>; const AFilter: TStabilityFilter;
      ANowUtc: TDateTime): TArray<TStabilityEvent>; static;
    /// <summary>Je Tag von AFirstDay bis ALastDay (Ortszeit, je einschließlich) die Zahl der Ereignisse je Art, die
    /// Version und ob dort eine neue Version beginnt; auch Tage ohne Ereignis. Leer, wenn ALastDay vor AFirstDay
    /// liegt.</summary>
    class function Days(const AEvents: TArray<TStabilityEvent>; AFirstDay, ALastDay, AUtcOffset: TDateTime):
      TArray<TStabilityDay>; static;
    /// <summary>Kennzahlen je Atlas- und Delphi-Version, in der Reihenfolge ihres ersten Ereignisses.</summary>
    class function Versions(const AEvents: TArray<TStabilityEvent>; AUtcOffset: TDateTime):
      TArray<TStabilityVersion>; static;
    /// <summary>Die Ereignisse des Tages ADay (Ortszeit), neuestes zuerst.</summary>
    class function OfDay(const AEvents: TArray<TStabilityEvent>; ADay, AUtcOffset: TDateTime):
      TArray<TStabilityEvent>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults;

/// <summary>Tag (Ortszeit) des Ereignisses als ganze Zahl.</summary>
function DayOf(const AEvent: TStabilityEvent; AUtcOffset: TDateTime): Integer;
begin
  Result := Trunc(AEvent.TimeUtc + AUtcOffset);
end;

/// <summary>Lässt AFilter das Ereignis durch (Zeitraum vor ANowUtc, Version, Art)?</summary>
function Passes(const AEvent: TStabilityEvent; const AFilter: TStabilityFilter; ANowUtc: TDateTime): Boolean;
begin
  Result := ((AFilter.Days <= 0) or (AEvent.TimeUtc >= ANowUtc - AFilter.Days)) and
    ((AFilter.Version = '') or (AEvent.AtlasVersion = AFilter.Version)) and
    ((AFilter.Kinds = []) or (AEvent.Kind in AFilter.Kinds));
end;

/// <summary>Index der Zeile zu Version und Delphi in AVersions; -1 ohne.</summary>
function IndexOfVersion(const AVersions: TList<TStabilityVersion>; const AEvent: TStabilityEvent): Integer;
begin
  for Result := 0 to AVersions.Count - 1 do
  begin
    if (AVersions[Result].Version = AEvent.AtlasVersion) and (AVersions[Result].Delphi = AEvent.DelphiVersion) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

/// <summary>Zählt AEvent in die Spalten von AVersion; eine Bremsung (Brake) hat keine Spalte.</summary>
procedure CountInto(var AVersion: TStabilityVersion; const AEvent: TStabilityEvent);
begin
  case AEvent.Kind of
    TStabilityKind.Crash:
      Inc(AVersion.Crashes);
    TStabilityKind.Hang:
      if AEvent.DurationMs > TStabilitySummary.cLongHangMs then
      begin
        Inc(AVersion.LongHangs);
      end;
    TStabilityKind.Trip:
      Inc(AVersion.Trips);
    TStabilityKind.ServerCrash:
      if AEvent.Count > 1 then
      begin
        Inc(AVersion.ServerRestarts, AEvent.Count);
      end
      else
      begin
        Inc(AVersion.ServerRestarts);
      end;
    TStabilityKind.CompilerInternal:
      Inc(AVersion.CompilerErrors);
    TStabilityKind.Brake: ;
  end;
end;

/// <summary>Ereignisse nach Zeit aufsteigend (die Datei ist es meist schon, mehrere Instanzen mischen).</summary>
function Sorted(const AEvents: TArray<TStabilityEvent>): TArray<TStabilityEvent>;
begin
  Result := Copy(AEvents);
  TArray.Sort<TStabilityEvent>(Result, TComparer<TStabilityEvent>.Construct(
    function(const ALeft, ARight: TStabilityEvent): Integer
    begin
      Result := 0;
      if ALeft.TimeUtc < ARight.TimeUtc then
      begin
        Result := -1;
      end
      else if ALeft.TimeUtc > ARight.TimeUtc then
      begin
        Result := 1;
      end;
    end));
end;

{ TStabilitySummary }

class function TStabilitySummary.Filter(const AEvents: TArray<TStabilityEvent>; const AFilter: TStabilityFilter;
  ANowUtc: TDateTime): TArray<TStabilityEvent>;
var
  mEvent: TStabilityEvent;
  mCount: Integer;
begin
  SetLength(Result, Length(AEvents));
  mCount := 0;
  for mEvent in AEvents do
  begin
    if Passes(mEvent, AFilter, ANowUtc) then
    begin
      Result[mCount] := mEvent;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TStabilitySummary.Days(const AEvents: TArray<TStabilityEvent>; AFirstDay, ALastDay,
  AUtcOffset: TDateTime): TArray<TStabilityDay>;
var
  mFirst, mIndex: Integer;
  mEvent: TStabilityEvent;
  mSeen: string;
begin
  mFirst := Trunc(AFirstDay);
  Result := nil;
  if Trunc(ALastDay) < mFirst then
  begin
    Exit;
  end;
  SetLength(Result, Trunc(ALastDay) - mFirst + 1);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Default(TStabilityDay);
    Result[mIndex].Day := mFirst + mIndex;
  end;
  mSeen := '';
  for mEvent in Sorted(AEvents) do
  begin
    mIndex := DayOf(mEvent, AUtcOffset) - mFirst;
    if (mIndex >= 0) and (mIndex <= High(Result)) then
    begin
      Inc(Result[mIndex].Counts[mEvent.Kind]);
      Result[mIndex].VersionStart := Result[mIndex].VersionStart or ((mSeen <> '') and (mEvent.AtlasVersion <> mSeen));
      Result[mIndex].Version := mEvent.AtlasVersion;
      mSeen := mEvent.AtlasVersion;
    end;
  end;
  for mIndex := 1 to High(Result) do
  begin
    if Result[mIndex].Total = 0 then
    begin
      Result[mIndex].Version := Result[mIndex - 1].Version;
    end;
  end;
end;

class function TStabilitySummary.Versions(const AEvents: TArray<TStabilityEvent>; AUtcOffset: TDateTime):
  TArray<TStabilityVersion>;
var
  mList: TList<TStabilityVersion>;
  mLastDays: TList<Integer>;
  mEvent: TStabilityEvent;
  mRow: TStabilityVersion;
  mIndex: Integer;
begin
  mList := TList<TStabilityVersion>.Create;
  mLastDays := TList<Integer>.Create;
  try
    for mEvent in Sorted(AEvents) do
    begin
      mIndex := IndexOfVersion(mList, mEvent);
      if mIndex < 0 then
      begin
        mRow := Default(TStabilityVersion);
        mRow.Version := mEvent.AtlasVersion;
        mRow.Delphi := mEvent.DelphiVersion;
        mIndex := mList.Add(mRow);
        mLastDays.Add(-1);
      end;
      mRow := mList[mIndex];
      CountInto(mRow, mEvent);
      if mLastDays[mIndex] <> DayOf(mEvent, AUtcOffset) then
      begin
        Inc(mRow.Days);
        mLastDays[mIndex] := DayOf(mEvent, AUtcOffset);
      end;
      mList[mIndex] := mRow;
    end;
    Result := mList.ToArray;
  finally
    mLastDays.Free;
    mList.Free;
  end;
end;

class function TStabilitySummary.OfDay(const AEvents: TArray<TStabilityEvent>; ADay, AUtcOffset: TDateTime):
  TArray<TStabilityEvent>;
var
  mSorted: TArray<TStabilityEvent>;
  mIndex, mCount: Integer;
begin
  mSorted := Sorted(AEvents);
  SetLength(Result, Length(mSorted));
  mCount := 0;
  for mIndex := High(mSorted) downto 0 do
  begin
    if DayOf(mSorted[mIndex], AUtcOffset) = Trunc(ADay) then
    begin
      Result[mCount] := mSorted[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

end.
