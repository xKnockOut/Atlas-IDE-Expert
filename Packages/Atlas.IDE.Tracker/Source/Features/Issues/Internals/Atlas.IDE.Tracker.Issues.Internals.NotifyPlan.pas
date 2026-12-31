/// <summary>Entscheidungen der Meldungen zu meinen Issues, ohne IDE prüfbar.</summary>
/// <remarks>
/// Entscheidungen der Meldungen zu meinen Issues (#1271) ohne IDE prüfbar (#1967); die IDE
/// (Atlas.IDE.Tracker.Issues.Internals.IdeNotify) ruft nur noch Takt, Hintergrundarbeiter, Benachrichtigungszentrale
/// und
/// Einblendung:
/// - Fälligkeit einer Verbindung (Takt bzw. beim Öffnen von „Meine Issues“), Anmeldename einmal je Verbindung und
///   Zugang, ob ein Fehler gemeldet wird.
/// - Stand nach einer Abfrage: allgemein und eigens für Erwähnungen (#2461); was beide Abfragen nennen, meldet sich
///   einmal.
/// - Ein- und Ausschalten: Was vorher geschah, ist nicht neu; Punkte verschwinden.
/// - Tracker und Sprungstelle einer Meldung (GitHub: Repository der Meldung; wieder geöffnet, #2127: der Kommentar).
/// - Punkte und Sprungstelle je Tracker.
/// - Meldungen im Verlauf (#3743): jede einzeln; „Öffnen“ über die Verbindung von heute.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.NotifyPlan;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  TAtlasNotifyPlan = class
  public
    /// <summary>Verbindung mit ASchedule fällig? AOnDemand: beim Öffnen von „Meine Issues“; AActive: Benutzer aktiv;
    /// AIntervalMinutes: issues.notify.intervalMinutes.</summary>
    class function IsDue(var ASchedule: TAtlasTrackerNotifySchedule; AOnDemand, AActive: Boolean; ANowMs: UInt64;
      AIntervalMinutes: Integer): Boolean; static;
    /// <summary>Anmeldenamen vor der Abfrage holen: noch unbekannt (AMe '') und der Anbieter nennt eine Adresse dafür.
    /// </summary>
    class function AsksLogin(const AMe, AProbeUrl: string): Boolean; static;
    /// <summary>Anmeldename: AMe, sonst über ATransport bei AProbeUrl gefragt (im Hintergrund rufen); '' = weiter
    /// unbekannt.</summary>
    class function AskLogin(const AMe, AProbeUrl: string; const ATransport: IAtlasCiTransport): string; static;
    /// <summary>Anmeldenamen AMe an der Verbindung von ATarget in AFile merken; eine neue Verbindung beginnt zum
    /// Zeitpunkt ANow. True, wenn sich AFile geändert hat.</summary>
    class function KeepLogin(var AFile: TAtlasTrackerNotifyFile; const ATarget: TAtlasTrackerTarget;
      const AMe: string; ANow: TDateTime): Boolean; static;
    /// <summary>Anderer Zugang (Token): Der Anmeldename jeder Verbindung in AFile wird neu gefragt. True, wenn sich
    /// AFile geändert hat.</summary>
    class function ForgetLogins(var AFile: TAtlasTrackerNotifyFile): Boolean; static;
    /// <summary>Gelungene Abfrage APoll: ihr Stand gilt fortan für AConnection. Liefert die fremden Änderungen aus
    /// AChanges, die noch nicht gemeldet sind; keine, wenn sich mit ihr ein anderer Benutzer zeigt. ANow: jetzt (UTC).
    /// </summary>
    class function Accept(var AConnection: TAtlasTrackerNotifyConnection; const APoll: TAtlasTrackerPoll;
      const AChanges: TArray<TAtlasTrackerChange>; ANow: TDateTime): TArray<TAtlasTrackerChange>; static;
    /// <summary>Gescheiterte Abfrage APoll der Verbindung AId: Lehnt der Tracker die Erwähnungen dauerhaft ab, beginnen
    /// sie in AFile bei ANow. True, wenn sich AFile geändert hat.</summary>
    class function KeepRejection(var AFile: TAtlasTrackerNotifyFile; const AId: string;
      const APoll: TAtlasTrackerPoll; ANow: TDateTime): Boolean; static;
    /// <summary>Fehler melden? AFirst: erster Fehlschlag seit dem letzten Erfolg; abgebrochen meldet nie.</summary>
    class function ReportsError(AFirst: Boolean; AError: TAtlasCiFetchError): Boolean; static;
    /// <summary>issues.notify AEnabled gegenüber dem Stand in AFile geändert? Dann gilt für jede Verbindung „ab
    /// ANow“, auch für die Erwähnungen, ohne Last-Modified und Punkte, und AFile merkt den neuen Schalter.</summary>
    class function Switch(var AFile: TAtlasTrackerNotifyFile; AEnabled: Boolean; ANow: TDateTime): Boolean; static;
    /// <summary>Tracker der Meldung: GitHub das Repository der Meldung, nicht das des Projekts.</summary>
    class function NoticeTarget(const ATarget: TAtlasTrackerTarget; const ANotice: TAtlasTrackerNotice):
      TAtlasTrackerTarget; static;
    /// <summary>Sprungstelle beim Öffnen: wieder geöffnet (AReopened) mit Kommentar dessen Zeitpunkt, sonst der erste
    /// neue Kommentar.</summary>
    class function NoticeAnchor(const ANotice: TAtlasTrackerNotice; AReopened: Boolean;
      const AReopen: TAtlasTrackerReopen): TDateTime; static;
    /// <summary>Kennungen mit Punkt in AConnection für ATarget (GitHub: nur dieses Repository).</summary>
    class function UnseenKeys(const AConnection: TAtlasTrackerNotifyConnection;
      const ATarget: TAtlasTrackerTarget): TArray<string>; static;
    /// <summary>Erster neuer Kommentar von AKey mit Punkt (UTC); 0 ohne.</summary>
    class function UnseenAnchor(const AConnection: TAtlasTrackerNotifyConnection; const ATarget: TAtlasTrackerTarget;
      const AKey: string): TDateTime; static;
    /// <summary>Sprungstelle einer Meldung mit dem Kommentar ANotice (UTC; 0 ohne), wenn AUnseen der älteste ungesehene
    /// Kommentar des Issues ist (0 ohne): der ältere von beiden. So führt eine alte, gelesene Meldung nicht zu einem
    /// Kommentar, der erst nach ihr kam.</summary>
    class function OpenAnchor(ANotice, AUnseen: TDateTime): TDateTime; static;
    /// <summary>Höchstzahl für TAtlasTrackerNotify.Summarize: AKept (Verlauf an) ohne Grenze, sonst cMaxNotices und
    /// eine Sammelmeldung.</summary>
    class function NoticeLimit(AKept: Boolean): Integer; static;
    /// <summary>Verbindung aus ATargets zum gespeicherten Tracker AStored, mit dessen Repository; AStored, wenn es die
    /// Verbindung nicht mehr gibt.</summary>
    class function KnownTarget(const ATargets: TArray<TAtlasTrackerTarget>; const AStored: TAtlasTrackerTarget):
      TAtlasTrackerTarget; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Math;

class function TAtlasNotifyPlan.IsDue(var ASchedule: TAtlasTrackerNotifySchedule; AOnDemand, AActive: Boolean;
  ANowMs: UInt64; AIntervalMinutes: Integer): Boolean;
begin
  if AOnDemand then
  begin
    Result := ASchedule.DueOnDemand(ANowMs);
  end
  else
  begin
    Result := ASchedule.Due(ANowMs, AActive, AIntervalMinutes);
  end;
end;

class function TAtlasNotifyPlan.AsksLogin(const AMe, AProbeUrl: string): Boolean;
begin
  Result := (AMe = '') and (AProbeUrl <> '');
end;

class function TAtlasNotifyPlan.AskLogin(const AMe, AProbeUrl: string; const ATransport: IAtlasCiTransport): string;
var
  mStatus: Integer;
  mText: string;
  mIgnored: TAtlasCiFetchError;
begin
  Result := AMe;
  if AsksLogin(AMe, AProbeUrl) and
    ATransport.Get(AProbeUrl, TAtlasTrackerNotify.cTimeoutMs, mStatus, mText, mIgnored) and
    (mStatus = TAtlasHttpStatus.cOk) then
  begin
    Result := TAtlasTrackerNotify.LoginOf(mText);
  end;
end;

class function TAtlasNotifyPlan.KeepLogin(var AFile: TAtlasTrackerNotifyFile; const ATarget: TAtlasTrackerTarget;
  const AMe: string; ANow: TDateTime): Boolean;
var
  mId: string;
  mConnection: TAtlasTrackerNotifyConnection;
begin
  mId := TAtlasTrackerNotify.ConnectionId(ATarget);
  if not AFile.Find(mId, mConnection) then
  begin
    mConnection := TAtlasTrackerNotifyConnection.Create(mId, ANow);
  end;
  Result := (mId <> '') and (AMe <> '') and (mConnection.Me <> AMe);
  if Result then
  begin
    mConnection.TakeLogin(AMe, ANow);
    AFile.Put(mConnection);
  end;
end;

class function TAtlasNotifyPlan.ForgetLogins(var AFile: TAtlasTrackerNotifyFile): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to High(AFile.Connections) do
  begin
    if AFile.Connections[mIndex].ForgetLogin then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Lehnt der Tracker die Erwähnungen in APoll dauerhaft ab, etwa ohne Rechte oder in einer älteren Version?
/// </summary>
function RejectsMentions(const APoll: TAtlasTrackerPoll): Boolean;
begin
  // Ohne Anmeldename gehört der Status zur Frage nach ihm.
  Result := (APoll.MentionLogin <> '') and ((APoll.MentionStatus = TAtlasHttpStatus.cBadRequest) or
    (APoll.MentionStatus = TAtlasHttpStatus.cForbidden) or (APoll.MentionStatus = TAtlasHttpStatus.cNotFound));
end;

/// <summary>Kann AChange aus der Abfrage APoll mit den Erwähnungen noch einmal kommen bzw. schon gekommen sein? Ohne
/// Anmeldename ist eine Erwähnung nur als Kommentar zu erkennen.</summary>
function IsToldTwice(const AChange: TAtlasTrackerChange; const APoll: TAtlasTrackerPoll): Boolean;
begin
  Result := AChange.Mention or (APoll.LacksLogin and (AChange.Kind = TAtlasTrackerChangeKind.Comment));
end;

/// <summary>AChanges ohne die Kommentare, die schon in ATold stehen.</summary>
function WithoutTold(const AChanges: TArray<TAtlasTrackerChange>; const ATold: TArray<TAtlasTrackerTold>):
  TArray<TAtlasTrackerChange>;
var
  mChange: TAtlasTrackerChange;
  mTold: TAtlasTrackerTold;
  mKnown: Boolean;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    mKnown := False;
    if mChange.Mention or (mChange.Kind = TAtlasTrackerChangeKind.Comment) then
    begin
      for mTold in ATold do
      begin
        mKnown := mKnown or (SameText(mTold.Key, mChange.Key) and SameDateTime(mTold.Time, mChange.Time));
      end;
    end;
    if not mKnown then
    begin
      Result := Result + [mChange];
    end;
  end;
end;

/// <summary>Merkt an AConnection die Kommentare, die eine der beiden Abfragen noch einmal nennen kann: von den
/// bisherigen und aus ANew (Abfrage APoll) alle nach dem älteren Stand.</summary>
procedure KeepTold(var AConnection: TAtlasTrackerNotifyConnection; const APoll: TAtlasTrackerPoll;
  const ANew: TArray<TAtlasTrackerChange>);
var
  mAll, mKept: TArray<TAtlasTrackerTold>;
  mTold: TAtlasTrackerTold;
  mChange: TAtlasTrackerChange;
begin
  mAll := AConnection.Told;
  AConnection.Told := nil;
  // Ohne eigenen Stand gibt es nur eine Abfrage.
  if AConnection.MentionsSince = 0 then
  begin
    Exit;
  end;
  for mChange in ANew do
  begin
    if IsToldTwice(mChange, APoll) then
    begin
      mTold.Key := mChange.Key;
      mTold.Time := mChange.Time;
      mAll := mAll + [mTold];
    end;
  end;
  mKept := nil;
  for mTold in mAll do
  begin
    if mTold.Time > Min(AConnection.Since, AConnection.MentionsSince) then
    begin
      mKept := mKept + [mTold];
    end;
  end;
  AConnection.Told := Copy(mKept, Max(0, Length(mKept) - TAtlasTrackerNotify.cMaxTold), TAtlasTrackerNotify.cMaxTold);
end;

class function TAtlasNotifyPlan.Accept(var AConnection: TAtlasTrackerNotifyConnection;
  const APoll: TAtlasTrackerPoll; const AChanges: TArray<TAtlasTrackerChange>; ANow: TDateTime):
  TArray<TAtlasTrackerChange>;
begin
  Result := nil;
  if AConnection.TakeLogin(APoll.Me, ANow) then
  begin
    // Gefragt war ab dem Stand des alten Benutzers.
    Exit;
  end;
  AConnection.LastModified := APoll.LastModified;
  AConnection.Language := APoll.Language;
  AConnection.Since := TAtlasTrackerNotify.NextSince(AConnection.Since, APoll.Latest);
  AConnection.MentionsSince := APoll.MentionLatest;
  if RejectsMentions(APoll) then
  begin
    AConnection.MentionsSince := TAtlasTrackerNotify.NextSince(APoll.MentionLatest, ANow);
  end;
  // Nur nach Erwähnungen gefragt: Was sonst geschah, kommt auch nicht nach, wenn der Umfang später wächst.
  if (APoll.MentionLatest > 0) and (APoll.Scope = [TAtlasTrackerNotifyPart.Mentioned]) then
  begin
    AConnection.Since := TAtlasTrackerNotify.NextSince(AConnection.Since, ANow);
  end;
  Result := WithoutTold(TAtlasTrackerNotify.Foreign(AChanges, AConnection.Me), AConnection.Told);
  KeepTold(AConnection, APoll, Result);
end;

class function TAtlasNotifyPlan.KeepRejection(var AFile: TAtlasTrackerNotifyFile; const AId: string;
  const APoll: TAtlasTrackerPoll; ANow: TDateTime): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AFile.IndexOf(AId);
  Result := RejectsMentions(APoll) and (mIndex >= 0);
  if Result then
  begin
    AFile.Connections[mIndex].MentionsSince := ANow;
  end;
end;

class function TAtlasNotifyPlan.ReportsError(AFirst: Boolean; AError: TAtlasCiFetchError): Boolean;
begin
  Result := AFirst and (AError <> TAtlasCiFetchError.Cancelled);
end;

class function TAtlasNotifyPlan.Switch(var AFile: TAtlasTrackerNotifyFile; AEnabled: Boolean;
  ANow: TDateTime): Boolean;
var
  mIndex: Integer;
begin
  Result := AEnabled <> AFile.Enabled;
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AFile.Connections) do
  begin
    AFile.Connections[mIndex].Since := ANow;
    // Ohne eigenen Stand beginnen auch die Erwähnungen bei Since.
    AFile.Connections[mIndex].MentionsSince := 0;
    AFile.Connections[mIndex].Told := nil;
    AFile.Connections[mIndex].LastModified := '';
    AFile.Connections[mIndex].Unseen := nil;
  end;
  AFile.Enabled := AEnabled;
end;

class function TAtlasNotifyPlan.NoticeTarget(const ATarget: TAtlasTrackerTarget;
  const ANotice: TAtlasTrackerNotice): TAtlasTrackerTarget;
begin
  Result := ATarget;
  if ANotice.Project <> '' then
  begin
    Result.Project := ANotice.Project;
  end;
end;

class function TAtlasNotifyPlan.NoticeAnchor(const ANotice: TAtlasTrackerNotice; AReopened: Boolean;
  const AReopen: TAtlasTrackerReopen): TDateTime;
begin
  Result := ANotice.Anchor;
  if AReopened and (AReopen.CommentAt > 0) then
  begin
    Result := AReopen.CommentAt;
  end;
end;

class function TAtlasNotifyPlan.UnseenKeys(const AConnection: TAtlasTrackerNotifyConnection;
  const ATarget: TAtlasTrackerTarget): TArray<string>;
var
  mItem: TAtlasTrackerUnseen;
  mProject: string;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AConnection.Unseen));
  mCount := 0;
  mProject := TAtlasTrackerNotify.UnseenProject(ATarget);
  for mItem in AConnection.Unseen do
  begin
    if SameText(mItem.Project, mProject) then
    begin
      Result[mCount] := mItem.Key;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasNotifyPlan.UnseenAnchor(const AConnection: TAtlasTrackerNotifyConnection;
  const ATarget: TAtlasTrackerTarget; const AKey: string): TDateTime;
var
  mIndex: Integer;
begin
  Result := 0;
  mIndex := AConnection.IndexOfUnseen(AKey, TAtlasTrackerNotify.UnseenProject(ATarget));
  if mIndex >= 0 then
  begin
    Result := AConnection.Unseen[mIndex].Anchor;
  end;
end;

class function TAtlasNotifyPlan.OpenAnchor(ANotice, AUnseen: TDateTime): TDateTime;
begin
  Result := ANotice;
  if (AUnseen > 0) and ((ANotice <= 0) or (AUnseen < ANotice)) then
  begin
    Result := AUnseen;
  end;
end;

class function TAtlasNotifyPlan.NoticeLimit(AKept: Boolean): Integer;
const
  cUnlimited = -1;
begin
  Result := TAtlasTrackerNotify.cMaxNotices;
  if AKept then
  begin
    Result := cUnlimited;
  end;
end;

class function TAtlasNotifyPlan.KnownTarget(const ATargets: TArray<TAtlasTrackerTarget>;
  const AStored: TAtlasTrackerTarget): TAtlasTrackerTarget;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := AStored;
  for mTarget in ATargets do
  begin
    if SameText(TAtlasTrackerNotify.ConnectionId(mTarget), TAtlasTrackerNotify.ConnectionId(AStored)) then
    begin
      Result := mTarget;
      if AStored.Project <> '' then
      begin
        Result.Project := AStored.Project;
      end;
      Exit;
    end;
  end;
end;

end.
