/// <summary>Aus eigenen Zeitbuchungen eine Woche bilden, ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Der Tracker liefert einzelne Buchungen (TAtlasTrackerTimeRead); der Reiter „Diese Woche“ zeigt eine Zeile je Issue
/// und Arbeitstyp mit den Minuten je Tag und den Summen. Die Woche beginnt immer am Montag, unabhängig vom
/// Wochenbeginn in Windows: So zählt auch die Zeiterfassung im Tracker.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TimeWeek;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Bildet die Woche aus den Buchungen.</summary>
  TAtlasTimeWeekPlan = class
  public const
    /// <summary>Tage einer Woche.</summary>
    cDays = 7;
  public
    /// <summary>Montag der Woche von AToday (Ortszeit).</summary>
    class function Monday(AToday: TDateTime): Integer; static;
    /// <summary>Woche ab AMonday aus ARead: eine Zeile je Issue und Arbeitstyp, nach Projekt, Nummer und Arbeitstyp;
    /// dazu die Summen je Tag. Buchungen anderer Wochen zählen nicht.</summary>
    class function Build(AMonday: Integer; const ARead: TAtlasTrackerTimeRead): TAtlasTimeWeek; static;
    /// <summary>Vergleich zweier Kennungen nach Projekt und Nummer: ATL-9 vor ATL-10.</summary>
    class function CompareKeys(const ALeft, ARight: string): Integer; static;
    /// <summary>Liest AProvider eigene Zeitbuchungen? nil ohne.</summary>
    class function ReaderOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerTimeReader; static;
    /// <summary>Grund AError für den Benutzer, warum die Woche fehlt.</summary>
    class function ErrorText(AError: TAtlasCiFetchError): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

/// <summary>Teilt AKey am letzten Bindestrich in Projekt und Nummer; ohne lesbare Nummer 0.</summary>
procedure SplitKey(const AKey: string; out AProject: string; out ANumber: Integer);
var
  mDash: Integer;
begin
  mDash := LastDelimiter('-', AKey);
  AProject := Copy(AKey, 1, mDash - 1);
  ANumber := StrToIntDef(Copy(AKey, mDash + 1, MaxInt), 0);
end;

/// <summary>Zeile von AItem in ARows, neu angelegt, wenn es noch keine gibt.</summary>
function RowOf(var ARows: TArray<TAtlasTimeWeekRow>; const AItem: TAtlasTrackerTimeItem): Integer;
begin
  Result := High(ARows);
  while (Result >= 0) and
    not (SameText(ARows[Result].Key, AItem.Key) and SameText(ARows[Result].WorkType, AItem.WorkType)) do
  begin
    Dec(Result);
  end;
  if Result < 0 then
  begin
    Result := Length(ARows);
    SetLength(ARows, Result + 1);
    ARows[Result].Key := AItem.Key;
    ARows[Result].Summary := AItem.Summary;
    ARows[Result].WorkType := AItem.WorkType;
  end;
end;

/// <summary>Ordnet ARows nach Kennung, dann nach Arbeitstyp. Beides zusammen ist je Zeile eindeutig.</summary>
procedure SortRows(var ARows: TArray<TAtlasTimeWeekRow>);
begin
  TArray.Sort<TAtlasTimeWeekRow>(ARows, TComparer<TAtlasTimeWeekRow>.Construct(
    function(const ALeft, ARight: TAtlasTimeWeekRow): Integer
    begin
      Result := TAtlasTimeWeekPlan.CompareKeys(ALeft.Key, ARight.Key);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.WorkType, ARight.WorkType);
      end;
    end));
end;

{ TAtlasTimeWeekPlan }

class function TAtlasTimeWeekPlan.Monday(AToday: TDateTime): Integer;
begin
  Result := Trunc(AToday) - DayOfTheWeek(AToday) + 1;
end;

class function TAtlasTimeWeekPlan.Build(AMonday: Integer; const ARead: TAtlasTrackerTimeRead): TAtlasTimeWeek;
var
  mItem: TAtlasTrackerTimeItem;
  mDay, mRow: Integer;
begin
  Result := Default(TAtlasTimeWeek);
  Result.Monday := AMonday;
  Result.Truncated := ARead.Truncated;
  for mItem in ARead.Items do
  begin
    mDay := mItem.Day - AMonday;
    if (mDay >= 0) and (mDay < cDays) then
    begin
      mRow := RowOf(Result.Rows, mItem);
      Inc(Result.Rows[mRow].Minutes[mDay], mItem.Minutes);
      Inc(Result.Rows[mRow].Total, mItem.Minutes);
      Inc(Result.Sums[mDay], mItem.Minutes);
      Inc(Result.Total, mItem.Minutes);
      Inc(Result.Entries);
    end;
  end;
  SortRows(Result.Rows);
end;

class function TAtlasTimeWeekPlan.CompareKeys(const ALeft, ARight: string): Integer;
var
  mLeft, mRight: string;
  mLeftNumber, mRightNumber: Integer;
begin
  SplitKey(ALeft, mLeft, mLeftNumber);
  SplitKey(ARight, mRight, mRightNumber);
  Result := CompareText(mLeft, mRight);
  if Result = 0 then
  begin
    Result := CompareValue(mLeftNumber, mRightNumber);
  end;
  if Result = 0 then
  begin
    Result := CompareText(ALeft, ARight);
  end;
end;

class function TAtlasTimeWeekPlan.ReaderOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerTimeReader;
begin
  if (AProvider = nil) or not Supports(AProvider, IAtlasTrackerTimeReader, Result) then
  begin
    Result := nil;
  end;
end;

class function TAtlasTimeWeekPlan.ErrorText(AError: TAtlasCiFetchError): string;
begin
  case AError of
    // Fehlt die Adresse der Buchungen, ist das kein fehlendes Issue.
    TAtlasCiFetchError.NotFound:
      Result := TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Invalid, '');
    // Der Text für Issues nennt deren Wartezeit; diese Abfrage wartet länger.
    TAtlasCiFetchError.Timeout:
      Result := TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteTimeout);
    // Ohne Token gibt es keinen Transport; der Tracker selbst ist dann eingetragen.
    TAtlasCiFetchError.NotConfigured:
      Result := TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId.TrackerWriteNotConfigured);
  else
    Result := TAtlasIssueMessages.FetchError(AError, '');
  end;
end;

end.
