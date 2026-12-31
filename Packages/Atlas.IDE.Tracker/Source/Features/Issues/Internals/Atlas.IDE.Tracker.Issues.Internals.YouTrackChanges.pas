/// <summary>Änderungen an meinen Issues und Erwähnungen aus YouTrack abfragen.</summary>
/// <remarks>
/// Abfrage der Meldungen (#1271, #2461) bei YouTrack:
/// 1. die seit dem Stand geänderten Issues im Umfang (/api/issues, zugewiesen, erstellt, beobachtet),
/// 2. je Issue seine Aktivitäten (/api/issues/&lt;Kennung&gt;/activities), höchstens cMaxChangedIssues; die übrigen
///    melden sich ohne Einzelheiten, denn der Stand rückt auch über sie hinweg (#4534),
/// 3. die Erwähnungen in allen Issues, seitenweise (Atlas.IDE.Tracker.Issues.Internals.YouTrackMentions).
/// Schritte ohne Bedarf entfallen. Scheitert Schritt 3, gelten die übrigen Änderungen trotzdem: Der Server lehnt die
/// Anfrage vielleicht immer ab (Rechte, ältere Version). Nur wenn es nichts anderes zu lesen gibt, scheitert die
/// Abfrage mit ihm.
/// Schritt 1 und 2 haben den Stand Since und Latest, Schritt 3 den Stand MentionSince und MentionLatest: Keiner hebt
/// den anderen, damit nichts verloren geht, was nur einer der Schritte lesen konnte.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackChanges;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Liest, was seit dem letzten Stand geschah.</summary>
  TAtlasYouTrackChanges = class
  public
    /// <summary>Änderungen seit APoll.Since im Umfang APoll.Scope und Erwähnungen seit APoll.MentionSince; danach steht
    /// in APoll.Latest bzw. MentionLatest der neueste gesehene Zeitpunkt. False mit AError und dem Grund in APoll.
    /// </summary>
    class function Read(const ACall: TAtlasTrackerCall; var APoll: TAtlasTrackerPoll;
      out AChanges: TArray<TAtlasTrackerChange>; out AError: TAtlasCiFetchError): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackMentions,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackParse;

/// <summary>Platzhalter für den Anmeldenamen im Protokoll; '' ohne Anmeldename.</summary>
function MaskedLogin(const AMe: string): string;
begin
  Result := '';
  if Trim(AMe) <> '' then
  begin
    Result := 'LOGIN';
  end;
end;

/// <summary>Seit APoll.Since geänderte Issues, Suchbegriffe in ALanguage; False mit AError, APoll.FailedStatus,
/// APoll.FailedMessage und APoll.FailedQuery.</summary>
function ChangedIssuesIn(const ACall: TAtlasTrackerCall; const ALanguage: string; var APoll: TAtlasTrackerPoll;
  out AIssues: TArray<TAtlasTrackerChange>; out AError: TAtlasCiFetchError): Boolean;
var
  mText: string;
  mStatus: Integer;
begin
  AIssues := nil;
  Result := False;
  APoll.FailedStatus := 0;
  APoll.FailedMessage := '';
  APoll.FailedQuery := '';
  if not ACall.Transport.Get(TAtlasYouTrackApi.ChangedIssuesUrl(ACall.Target, APoll.Since, APoll.Scope, ALanguage,
    APoll.Me), ACall.TimeoutMs, mStatus, mText, AError) then
  begin
    APoll.FailedStatus := mStatus;
    Exit;
  end;
  if mStatus <> TAtlasHttpStatus.cOk then
  begin
    AError := TAtlasYouTrackApi.ErrorOfStatus(mStatus);
    APoll.FailedStatus := mStatus;
    APoll.FailedMessage := TAtlasYouTrackApi.ErrorMessage(mText);
    APoll.FailedQuery := TAtlasYouTrackApi.ChangedIssuesQuery(APoll.Since, APoll.Scope, ALanguage,
      MaskedLogin(APoll.Me));
    Exit;
  end;
  if not TAtlasYouTrackParse.ParseChangedIssues(mText, APoll.Since, AIssues) then
  begin
    // 200 ohne Liste: z. B. eine HTML-Seite (Anmeldung, Proxy) statt JSON.
    AError := TAtlasCiFetchError.Invalid;
    APoll.FailedStatus := mStatus;
    Exit;
  end;
  Result := True;
end;

/// <summary>Seit APoll.Since geänderte Issues. YouTrack liest Suchbegriffe in seiner Systemsprache und lehnt
/// andere ab (400): zuerst die zuletzt gelungene bzw. erkannte Sprache, nach einer Ablehnung die andere; die
/// gelungene merkt sich APoll.Language. False mit AError.</summary>
function ChangedIssues(const ACall: TAtlasTrackerCall; var APoll: TAtlasTrackerPoll;
  out AIssues: TArray<TAtlasTrackerChange>; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mKnown, mLanguage: string;
begin
  AIssues := nil;
  AError := TAtlasCiFetchError.NotConfigured;
  Result := False;
  mWatch := TStopwatch.StartNew;
  mKnown := APoll.Language;
  if mKnown = '' then
  begin
    mKnown := ACall.Target.Language;
  end;
  for mLanguage in TAtlasYouTrackApi.QueryLanguages(mKnown) do
  begin
    Result := ChangedIssuesIn(TAtlasTrackerCall.Create(ACall.Target, ACall.Transport,
      TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs)), mLanguage, APoll, AIssues, AError);
    if Result then
    begin
      APoll.Language := mLanguage;
      Exit;
    end;
    if APoll.FailedStatus <> TAtlasHttpStatus.cBadRequest then
    begin
      Exit;
    end;
  end;
end;

/// <summary>Aktivitäten eines geänderten Issues. Ohne Zeit (ACall.TimeoutMs) oder Antwort meldet sich das Issue ohne
/// Einzelheiten (die Zeit des Issues bleibt der Stand).</summary>
function IssueActivities(const ACall: TAtlasTrackerCall; const AIssue: TAtlasTrackerChange;
  const APoll: TAtlasTrackerPoll): TArray<TAtlasTrackerChange>;
var
  mText: string;
  mIgnored: TAtlasCiFetchError;
begin
  if (ACall.TimeoutMs <= 0) or not TAtlasYouTrackApi.GetText(ACall.Transport,
    TAtlasYouTrackApi.ActivitiesUrl(ACall.Target, AIssue.Key, APoll.Since), ACall.TimeoutMs, mText, mIgnored) or
    not TAtlasYouTrackParse.ParseActivities(mText, ACall.Target.Server, AIssue, APoll, Result) then
  begin
    Result := [AIssue];
  end;
end;

/// <summary>Späteste Zeit aus ALatest und AChanges.</summary>
function LatestOf(const AChanges: TArray<TAtlasTrackerChange>; ALatest: TDateTime): TDateTime;
var
  mChange: TAtlasTrackerChange;
begin
  Result := ALatest;
  for mChange in AChanges do
  begin
    if mChange.Time > Result then
    begin
      Result := mChange.Time;
    end;
  end;
end;

/// <summary>Nächste Seite der Erwähnungen an APages anfügen; False mit MentionError und MentionStatus in APoll.
/// </summary>
function ReadMentionPage(const ACall: TAtlasTrackerCall; var APoll: TAtlasTrackerPoll;
  var APages: TAtlasYouTrackMentionPages): Boolean;
var
  mText: string;
  mStatus: Integer;
begin
  mStatus := 0;
  APoll.MentionError := TAtlasCiFetchError.Timeout;
  if (ACall.TimeoutMs > 0) and ACall.Transport.Get(TAtlasYouTrackMentions.Url(ACall.Target, APoll, APages.Count),
    ACall.TimeoutMs, mStatus, mText, APoll.MentionError) then
  begin
    if mStatus <> TAtlasHttpStatus.cOk then
    begin
      APoll.MentionError := TAtlasYouTrackApi.ErrorOfStatus(mStatus);
    end
    else if not APages.Add(mText, ACall.Target.Server, APoll) then
    begin
      APoll.MentionError := TAtlasCiFetchError.Invalid;
    end;
  end;
  Result := APoll.MentionError = TAtlasCiFetchError.None;
  APoll.MentionStatus := mStatus;
end;

/// <summary>Erwähnungen in allen Issues seit APoll.MentionSince, Seite für Seite; nil ohne Bedarf. APoll.MentionLatest
/// steigt so weit, wie gelesen wurde. Scheitert schon die erste Seite oder fehlt der Anmeldename, steht der Fehler in
/// APoll.MentionError.</summary>
function Mentions(const ACall: TAtlasTrackerCall; var APoll: TAtlasTrackerPoll): TArray<TAtlasTrackerChange>;
var
  mWatch: TStopwatch;
  mPages: TAtlasYouTrackMentionPages;
  mRead: Boolean;
begin
  Result := nil;
  APoll.MentionError := TAtlasCiFetchError.None;
  APoll.MentionLatest := 0;
  APoll.MentionCut := 0;
  if APoll.LacksLogin then
  begin
    // Nicht gefragt: Der Stand bleibt, die nächste Abfrage mit Anmeldename holt sie nach.
    APoll.MentionLatest := APoll.MentionSince;
    APoll.NoteMissingLogin;
    Exit;
  end;
  if TAtlasYouTrackMentions.Url(ACall.Target, APoll, 0) = '' then
  begin
    Exit;
  end;
  APoll.MentionLatest := APoll.MentionSince;
  mPages := Default(TAtlasYouTrackMentionPages);
  mWatch := TStopwatch.StartNew;
  repeat
    mRead := ReadMentionPage(TAtlasTrackerCall.Create(ACall.Target, ACall.Transport,
      TAtlasYouTrackApi.Rest(mWatch, ACall.TimeoutMs)), APoll, mPages);
  until not mRead or not mPages.More or (mPages.Count >= TAtlasYouTrackMentions.cMaxActivities);
  if mPages.Count > 0 then
  begin
    // Was gelesen ist, gilt, auch wenn eine spätere Seite scheitert.
    APoll.MentionError := TAtlasCiFetchError.None;
    APoll.MentionStatus := 0;
    mPages.Finish(APoll, not mRead or mPages.More);
    Result := mPages.Changes;
  end;
end;

/// <summary>Geänderte Issues im Umfang mit ihren Aktivitäten (die ersten cMaxChangedIssues), APoll.Latest
/// nachgeführt; False mit AError.</summary>
function ScopeChanges(const ACall: TAtlasTrackerCall; var APoll: TAtlasTrackerPoll;
  out AChanges: TArray<TAtlasTrackerChange>; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mIndex, mDetailed: Integer;
  mIssues: TArray<TAtlasTrackerChange>;
begin
  AChanges := nil;
  mWatch := TStopwatch.StartNew;
  Result := ChangedIssues(ACall, APoll, mIssues, AError);
  if not Result then
  begin
    Exit;
  end;
  APoll.Latest := LatestOf(mIssues, APoll.Latest);
  mDetailed := Min(Length(mIssues), TAtlasYouTrackApi.cMaxChangedIssues);
  for mIndex := 0 to mDetailed - 1 do
  begin
    AChanges := AChanges + IssueActivities(TAtlasTrackerCall.Create(ACall.Target, ACall.Transport, ACall.TimeoutMs -
      Integer(mWatch.ElapsedMilliseconds)), mIssues[mIndex], APoll);
  end;
  AChanges := AChanges + Copy(mIssues, mDetailed, Length(mIssues) - mDetailed);
  // Auch eine Aktivität, die der Server später stempelt als das Issue, kommt nicht noch einmal.
  APoll.Latest := LatestOf(AChanges, APoll.Latest);
end;

{ TAtlasYouTrackChanges }

class function TAtlasYouTrackChanges.Read(const ACall: TAtlasTrackerCall; var APoll: TAtlasTrackerPoll;
  out AChanges: TArray<TAtlasTrackerChange>; out AError: TAtlasCiFetchError): Boolean;
var
  mWatch: TStopwatch;
  mScoped: Boolean;
  mMentions: TArray<TAtlasTrackerChange>;
begin
  AChanges := nil;
  AError := TAtlasCiFetchError.NotConfigured;
  Result := (ACall.Target.Server <> '') and (ACall.Transport <> nil);
  if not Result then
  begin
    Exit;
  end;
  mWatch := TStopwatch.StartNew;
  mScoped := TAtlasYouTrackApi.ScopeQuery(APoll.Scope, '', '') <> '';
  if mScoped and not ScopeChanges(ACall, APoll, AChanges, AError) then
  begin
    Result := False;
    Exit;
  end;
  mMentions := Mentions(TAtlasTrackerCall.Create(ACall.Target, ACall.Transport, ACall.TimeoutMs -
    Integer(mWatch.ElapsedMilliseconds)), APoll);
  AError := TAtlasCiFetchError.None;
  // Ohne Anmeldename ist nichts gescheitert, es war nur nichts zu fragen.
  if not mScoped and not APoll.LacksLogin then
  begin
    AError := APoll.MentionError;
    APoll.FailedStatus := APoll.MentionStatus;
    Result := AError = TAtlasCiFetchError.None;
  end;
  AChanges := TAtlasYouTrackMentions.Merge(AChanges, mMentions);
end;

end.
