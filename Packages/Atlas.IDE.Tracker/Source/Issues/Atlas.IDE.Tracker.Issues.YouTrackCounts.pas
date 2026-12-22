/// <summary>Issues bei YouTrack zählen, ohne sie zu laden (#2440).</summary>
/// <remarks>
/// POST &lt;url&gt;/api/issuesGetter/count?fields=count mit {"query": "…"}. YouTrack
/// zählt im Hintergrund und antwortet bis dahin mit -1; gefragt wird dann nach
/// kurzer Pause erneut, insgesamt höchstens dreimal. Kennungen für „Nennungen
/// einer Unit“ kommen aus GET &lt;url&gt;/api/issues mit derselben Abfrage. Beides
/// liest nur, trotz POST.</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackCounts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Counts;

type
  /// <summary>Wartet AMs Millisekunden vor dem nächsten Versuch; Tests warten nicht.</summary>
  TAtlasCountWait = reference to procedure(AMs: Integer);

  /// <summary>Zählt Issues eines YouTrack-Servers.</summary>
  TAtlasYouTrackCounts = class
  public const
    /// <summary>Höchstens so oft fragt ein Zählen, solange YouTrack noch zählt.</summary>
    cMaxTries = 3;
  public
    /// <summary>Adresse zum Zählen; '' ohne Server.</summary>
    class function CountUrl(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Siehe IAtlasTrackerIssueCounts.MentionText.</summary>
    class function MentionText(const AText: string): string; static;
    /// <summary>MentionText mit dem Projekt von ATarget davor; '' ohne Text.</summary>
    class function MentionQuery(const ATarget: TAtlasTrackerTarget; const AText: string): string; static;
    /// <summary>Siehe IAtlasTrackerIssueCounts.CountIssues; AWait = nil wartet wirklich.</summary>
    class function CountIssues(const ACall: TAtlasTrackerCall; const AWait: TAtlasCountWait; out ACount: Integer;
      out AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>Siehe IAtlasTrackerIssueCounts.CountMentions; AWait = nil wartet wirklich.</summary>
    class function CountMentions(const ACall: TAtlasTrackerCall; const AText: string; AMaxKeys: Integer;
      const AWait: TAtlasCountWait; out ACount: TAtlasMentionCount; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Text.Uris,
  Atlas.IDE.Tracker.Issues.YouTrackApi,
  Atlas.IDE.Tracker.Issues.YouTrackQueryText,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackJson;

const
  /// <summary>Pausen vor dem zweiten und dem dritten Versuch.</summary>
  cWaitsMs: array[1..TAtlasYouTrackCounts.cMaxTries - 1] of Integer = (300, 900);
  /// <summary>Schritt beim Warten; so schnell endet ein abgebrochener Thread.</summary>
  cStepMs = 50;
  /// <summary>Suchzusatz „nicht erledigt“ (in jeder Oberflächensprache gültig).</summary>
  cUnresolved = '#Unresolved';

/// <summary>Soll der laufende Hintergrund-Thread enden?</summary>
function Cancelled: Boolean;
begin
  // CheckTerminated wirft im Hauptthread und in fremden Threads; dort gibt es nichts abzubrechen.
  Result := not TThread.CurrentThread.ExternalThread and TThread.CheckTerminated;
end;

/// <summary>Wartet AMs Millisekunden über AWait; ohne AWait in kurzen Schritten, bis der Thread enden soll.</summary>
procedure WaitFor(const AWait: TAtlasCountWait; AMs: Integer);
var
  mLeft: Integer;
begin
  if Assigned(AWait) then
  begin
    AWait(AMs);
    Exit;
  end;
  mLeft := AMs;
  while (mLeft > 0) and not Cancelled do
  begin
    Sleep(cStepMs);
    Dec(mLeft, cStepMs);
  end;
end;

/// <summary>Zahl aus der Antwort AText; False ohne Zahl.</summary>
function ReadCount(const AText: string; out ACount: Integer): Boolean;
var
  mAnswer: TJSONObject;
  mCount: Int64;
begin
  ACount := cAtlasCountUnknown;
  mAnswer := TJsonRead.ParseObjectOrEmpty(AText);
  try
    Result := TJsonRead.TryInt64(mAnswer, 'count', mCount) and (mCount <= MaxInt);
    if Result and (mCount >= 0) then
    begin
      ACount := Integer(mCount);
    end;
  finally
    mAnswer.Free;
  end;
end;

/// <summary>Zählt die Treffer von AQuery; fragt nach, solange YouTrack noch zählt und Zeit bleibt.</summary>
function CountQuery(const ACall: TAtlasTrackerCall; const AQuery: string; const AWait: TAtlasCountWait;
  out ACount: Integer; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mStep: TAtlasTrackerCall;
  mTry: Integer;
  mText: string;
  mAsked: TAtlasTrackerWriteResult;
begin
  mWatch := TStopwatch.StartNew;
  mStep := ACall;
  ACount := cAtlasCountUnknown;
  mTry := 0;
  repeat
    if mTry > 0 then
    begin
      WaitFor(AWait, cWaitsMs[mTry]);
      mStep.TimeoutMs := TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs);
    end;
    Inc(mTry);
    mAsked := TAtlasYouTrackApi.PostText(mStep, TAtlasYouTrackCounts.CountUrl(ACall.Target),
      '{"query":' + TJsonText.Quote(AQuery) + '}', mText);
    AError := mAsked.Error;
    Result := mAsked.Succeeded;
    if Result and not ReadCount(mText, ACount) then
    begin
      AError := TAtlasCiFetchError.Invalid;
      Result := False;
    end;
  until not Result or (ACount <> cAtlasCountUnknown) or (mTry >= TAtlasYouTrackCounts.cMaxTries)
    or (TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs) <= cWaitsMs[High(cWaitsMs)]);
end;

/// <summary>Kennungen aus der Antwort AText; ungültige entfallen.</summary>
function ReadKeys(const AText: string): TArray<string>;
var
  mItems: TJSONArray;
  mValue: TJSONValue;
  mKey: string;
begin
  Result := nil;
  mItems := TJsonRead.ParseArray(AText);
  if mItems = nil then
  begin
    Exit;
  end;
  try
    for mValue in mItems do
    begin
      mKey := TJsonRead.TrimmedText(TJsonRead.AsObject(mValue), 'idReadable');
      if TAtlasYouTrackJson.ValidKey(mKey) then
      begin
        Result := Result + [mKey];
      end;
    end;
  finally
    mItems.Free;
  end;
end;

{ TAtlasYouTrackCounts }

class function TAtlasYouTrackCounts.CountUrl(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if ATarget.Server <> '' then
  begin
    Result := ATarget.Url + '/api/issuesGetter/count?fields=count';
  end;
end;

class function TAtlasYouTrackCounts.MentionText(const AText: string): string;
begin
  Result := Trim(AText.Replace('"', ' '));
  if Result <> '' then
  begin
    // In Anführungszeichen: sonst sucht YouTrack nach den Teilen zwischen den Punkten.
    Result := cUnresolved + ' "' + Result + '"';
  end;
end;

class function TAtlasYouTrackCounts.MentionQuery(const ATarget: TAtlasTrackerTarget; const AText: string): string;
begin
  Result := MentionText(AText);
  if Result <> '' then
  begin
    Result := TAtlasYouTrackQueryText.InProject(ATarget.Project, Result);
  end;
end;

class function TAtlasYouTrackCounts.CountIssues(const ACall: TAtlasTrackerCall; const AWait: TAtlasCountWait;
  out ACount: Integer; out AError: TAtlasCiFetchError): Boolean;
begin
  ACount := cAtlasCountUnknown;
  Result := CountQuery(ACall, TAtlasYouTrackApi.FullQuery(ACall.Target), AWait, ACount, AError);
end;

class function TAtlasYouTrackCounts.CountMentions(const ACall: TAtlasTrackerCall; const AText: string;
  AMaxKeys: Integer; const AWait: TAtlasCountWait; out ACount: TAtlasMentionCount;
  out AError: TAtlasCiFetchError): Boolean;
var
  mQuery, mText: string;
  mWatch: TStopwatch;
begin
  ACount := TAtlasMentionCount.Create(cAtlasCountUnknown, nil);
  mQuery := MentionQuery(ACall.Target, AText);
  if mQuery = '' then
  begin
    AError := TAtlasCiFetchError.NotConfigured;
    Exit(False);
  end;
  mWatch := TStopwatch.StartNew;
  Result := CountQuery(ACall, mQuery, AWait, ACount.Count, AError);
  if Result and (ACount.Count > 0) and (AMaxKeys > 0) then
  begin
    Result := TAtlasYouTrackApi.GetText(ACall.Transport, ACall.Target.Url + '/api/issues?query=' +
      TTextUris.PercentEncode(mQuery) + '&fields=idReadable&$top=' + IntToStr(AMaxKeys),
      TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs), mText, AError);
    if Result then
    begin
      ACount.Keys := ReadKeys(mText);
    end;
  end;
end;

end.
