/// <summary>Eigene Zeitbuchungen (Work Items) von YouTrack lesen: Adresse, Antwort und Abruf in Seiten.</summary>
/// <remarks>
/// GET &lt;url&gt;/api/workItems?author=me&amp;startDate=…&amp;endDate=…, seitenweise über $skip und $top: die
/// Buchungen des angemeldeten Benutzers in allen Projekten des Servers, beide Grenztage eingeschlossen. „me“ gilt
/// unabhängig von der Sprache des Servers, anders als in einer Suchabfrage.
/// Der Tag ist der UTC-Tag des Feldes date und wird nicht in Ortszeit umgerechnet: YouTrack legt ihn auf Mitternacht
/// UTC, Atlas bucht auf 12 Uhr UTC; umgerechnet rutschte westlich von Greenwich jede Buchung auf den Vortag.
/// Rechte: „Read Work Item“ je Projekt. Buchungen ohne Leserecht fehlen ohne Hinweis; ist das Issue nicht sichtbar,
/// fällt die Buchung weg, sie ließe sich keiner Zeile zuordnen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackWorkItems;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Liest die eigenen Zeitbuchungen von YouTrack.</summary>
  TAtlasYouTrackWorkItems = class
  public const
    /// <summary>Felder je Buchung.</summary>
    cFields = 'id,date,duration(minutes),type(name),issue(idReadable,summary)';
    /// <summary>Höchstens so viele Seiten zu TAtlasIssuePages.cPageSize Buchungen.</summary>
    cMaxPages = 5;
  public
    /// <summary>Adresse der Buchungen von AFirstDay bis ALastDay ab ASkip; '' ohne Server.</summary>
    class function PageUrl(const ATarget: TAtlasTrackerTarget; AFirstDay, ALastDay, ASkip: Integer): string; static;
    /// <summary>Siehe IAtlasTrackerTimeReader.ReadTime.</summary>
    class function Load(const ACall: TAtlasTrackerCall; AFirstDay, ALastDay: Integer): TAtlasTrackerTimeRead; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson,
  Atlas.IDE.Tracker.Issues.Internals.IssuePages;

/// <summary>Buchung aus AItem; False ohne lesbares Issue, Datum oder Dauer.</summary>
function ReadItem(AItem: TJSONObject; out AEntry: TAtlasTrackerTimeItem): Boolean;
var
  mIssue: TJSONObject;
begin
  mIssue := TJsonRead.Obj(AItem, 'issue');
  AEntry := Default(TAtlasTrackerTimeItem);
  // Der UTC-Tag, nicht umgerechnet (siehe Unit).
  AEntry.Day := Trunc(TAtlasYouTrackJson.TimeOf(AItem, 'date'));
  AEntry.Minutes := TJsonRead.Int(TJsonRead.Obj(AItem, 'duration'), 'minutes');
  AEntry.WorkType := Copy(TJsonRead.TrimmedText(TJsonRead.Obj(AItem, 'type'), 'name'), 1,
    TAtlasTrackerTextLimits.cName);
  AEntry.Key := TJsonRead.TrimmedText(mIssue, 'idReadable');
  AEntry.Summary := Copy(TJsonRead.TrimmedText(mIssue, 'summary'), 1, TAtlasTrackerTextLimits.cTitle);
  Result := (AEntry.Day > 0) and (AEntry.Minutes > 0) and TAtlasYouTrackJson.ValidKey(AEntry.Key);
end;

/// <summary>Nimmt die Buchungen einer Seite von AFirstDay bis ALastDay in AEntries auf.</summary>
procedure TakeItems(AItems: TJSONArray; AFirstDay, ALastDay: Integer; AEntries: TList<TAtlasTrackerTimeItem>);
var
  mValue: TJSONValue;
  mEntry: TAtlasTrackerTimeItem;
begin
  for mValue in AItems do
  begin
    if ReadItem(TJsonRead.AsObject(mValue), mEntry) and (mEntry.Day >= AFirstDay) and (mEntry.Day <= ALastDay) then
    begin
      AEntries.Add(mEntry);
    end;
  end;
end;

/// <summary>Tag ADay als "2026-12-21".</summary>
function DayText(ADay: Integer): string;
begin
  Result := FormatDateTime('yyyy-mm-dd', ADay, TFormatSettings.Invariant);
end;

{ TAtlasYouTrackWorkItems }

class function TAtlasYouTrackWorkItems.PageUrl(const ATarget: TAtlasTrackerTarget; AFirstDay, ALastDay,
  ASkip: Integer): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/workItems?author=me&startDate=' + DayText(AFirstDay) + '&endDate=' +
      DayText(ALastDay) + '&fields=' + TTextUris.PercentEncode(cFields) + '&$skip=' + IntToStr(ASkip) + '&$top=' +
      IntToStr(TAtlasIssuePages.cPageSize);
  end;
end;

class function TAtlasYouTrackWorkItems.Load(const ACall: TAtlasTrackerCall; AFirstDay,
  ALastDay: Integer): TAtlasTrackerTimeRead;
var
  mTarget: TAtlasTrackerTarget;
  mEntries: TList<TAtlasTrackerTimeItem>;
  mOnPage: Integer;
  mError: TAtlasCiFetchError;
begin
  mTarget := ACall.Target;
  if (ACall.Transport = nil) or (mTarget.Server = '') then
  begin
    Exit(TAtlasTrackerTimeRead.Failed(TAtlasCiFetchError.NotConfigured));
  end;
  mOnPage := 0;
  mEntries := TList<TAtlasTrackerTimeItem>.Create;
  try
    if not TAtlasIssuePages.Read(ACall, TStopwatch.StartNew, cMaxPages,
      function(APage: Integer): string
      begin
        Result := PageUrl(mTarget, AFirstDay, ALastDay, APage * TAtlasIssuePages.cPageSize);
      end,
      function(AItems: TJSONArray): Boolean
      begin
        mOnPage := AItems.Count;
        TakeItems(AItems, AFirstDay, ALastDay, mEntries);
        Result := True;
      end, mError) then
    begin
      Exit(TAtlasTrackerTimeRead.Failed(mError));
    end;
    Result := Default(TAtlasTrackerTimeRead);
    Result.Succeeded := True;
    Result.Items := mEntries.ToArray;
    // Eine volle Seite ist nur dann die letzte, wenn die Höchstzahl erreicht ist.
    Result.Truncated := mOnPage >= TAtlasIssuePages.cPageSize;
  finally
    mEntries.Free;
  end;
end;

end.
