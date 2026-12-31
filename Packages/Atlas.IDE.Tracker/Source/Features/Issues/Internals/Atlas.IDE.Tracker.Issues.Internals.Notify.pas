/// <summary>Meldungen zu meinen Issues ohne VCL: Abstand, Änderungen je Verbindung, Ungesehenes und Datei.</summary>
/// <remarks>
/// Meldungen zu meinen Issues (#1271), ohne VCL und Open Tools API: Atlas
/// fragt jede Tracker-Verbindung in einstellbarem Abstand nach Änderungen
/// (IAtlasTrackerProvider.Changes) und meldet sie in der
/// Benachrichtigungszentrale (#601, Quelle „Issues“). Ein selbst gehosteter
/// Tracker kann die IDE nicht erreichen, daher fragt Atlas („Pull“).
/// - Verbindung: Anbieter und Server (ConnectionId); jede Verbindung hat ihren
///   eigenen Stand, die Abfrage gilt allen Projekten des Servers.
/// - Eigene Änderungen (Urheber = angemeldeter Benutzer) entfallen (Foreign).
/// - Jede Erwähnung (#2461) ist eine eigene Meldung mit Sprung zu ihrem Kommentar.
/// - Summarize fasst die übrigen Änderungen je Issue zu einer Meldung zusammen
///   (Kommentare mit ihren Urhebern, Zuweisung, letzter Zustand), neueste
///   zuerst; der erste neue Kommentar ist der Anker für die Vorschau.
/// - TAtlasTrackerNotifySchedule: Abstand issues.notify.intervalMinutes
///   (kleinster Wert cMinInterval, bei GitHub mindestens X-Poll-Interval);
///   nach einem Fehler verdoppelt er sich bis cMaxBackoffMinutes und fällt
///   nach dem nächsten Erfolg zurück. Ein Fehler wird einmal gemeldet, dann
///   erst nach einem Erfolg wieder. Gefragt wird nur bei aktiver IDE
///   (UserActive); was beim Aussetzen fällig wurde, kommt beim Zurückkehren
///   mit einer Abfrage.
/// - Erwähnungen, die der Anbieter eigens abfragt (YouTrack), haben ihren
///   eigenen Stand (MentionsSince); ohne ihn gilt der allgemeine. Kommentare,
///   die deshalb zweimal kommen können, merkt Told, bis beide Stände vorbei sind.
/// - Anderer Zugang (Token): Der Anmeldename wird neu gefragt. Gehört er einem anderen Benutzer, beginnt die Verbindung
///   von vorn (TakeLogin); derselbe macht dort weiter, wo er aufhörte.
/// - Stand je Verbindung in %LOCALAPPDATA%\Atlas\issues\notify.json (Ordner von
///   außen): seit wann, angemeldeter Benutzer, Last-Modified und die Issues
///   mit Punkt in „Meine Issues“ (Unseen), bis sie geöffnet wurden. Ohne Stand
///   oder nach dem Einschalten gilt „jetzt“ (Fresh), damit keine Flut alter
///   Änderungen kommt. Nie ein Token.
/// Stand und Takt nur im Hauptthread benutzen; die Abfrage selbst (auch LoginOf)
/// läuft im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Notify;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Eine Meldung: alle neuen Änderungen an einem Issue.</summary>
  TAtlasTrackerNotice = record
    Key: string;
    /// <summary>GitHub "owner/repo"; sonst ''.</summary>
    Project: string;
    Title: string;
    /// <summary>Anzahl neuer Kommentare.</summary>
    Comments: Integer;
    /// <summary>Urheber der Kommentare (Anzeigename), jeder einmal, in der Reihenfolge der Kommentare.</summary>
    CommentAuthors: TArray<string>;
    /// <summary>Urheber aller Änderungen, jeder einmal, mit dem neuesten bekannten Namen und Bild; ein unbekannter hat
    /// keinen Anmeldenamen.</summary>
    Authors: TArray<TAtlasTrackerUser>;
    /// <summary>Mir zugewiesen.</summary>
    AssignedToMe: Boolean;
    /// <summary>Jemand anderem zugewiesen (letzter Zuständiger); '' ohne.</summary>
    AssignedTo: string;
    /// <summary>Letzter neuer Zustand; '' ohne Zustandswechsel.</summary>
    State: string;
    /// <summary>Zustand vor dem ersten Zustandswechsel (#2127); '' unbekannt bzw. ohne Zustandswechsel.</summary>
    Previous: string;
    /// <summary>Neuester neuer Kommentar (#2127): Text (gekürzt), Urheber (Anzeigename) und Zeitpunkt (UTC); ''
    /// bzw. 0 ohne.</summary>
    LastComment: string;
    LastCommentBy: string;
    LastCommentAt: TDateTime;
    /// <summary>Nur allgemeine Änderungen ohne Einzelheit.</summary>
    Other: Boolean;
    /// <summary>Mindestens ein Zustandswechsel.</summary>
    StateChanged: Boolean;
    /// <summary>Erwähnung (#2461): LastComment und LastCommentBy nennen Text und Urheber, Anchor den Kommentar (0 =
    /// Beschreibung).</summary>
    Mention: Boolean;
    /// <summary>Erster neuer Kommentar (UTC): dort öffnet die Vorschau; 0 ohne.</summary>
    Anchor: TDateTime;
    /// <summary>Erste Änderung (UTC); mit Time der Zeitraum, den die Meldung zusammenfasst.</summary>
    First: TDateTime;
    /// <summary>Letzte Änderung (UTC).</summary>
    Time: TDateTime;
    /// <summary>Gleiches Issue (Kennung und Projekt ohne Groß-/Kleinschreibung).</summary>
    function Matches(const AKey, AProject: string): Boolean;
    /// <summary>Handelt AOther vom selben: gleiches Issue und beide keine Erwähnung oder dieselbe (gleicher
    /// Kommentar)?</summary>
    function SameSubject(const AOther: TAtlasTrackerNotice): Boolean;
  end;

  /// <summary>Issue mit Punkt in „Meine Issues“, bis es geöffnet wurde.</summary>
  TAtlasTrackerUnseen = record
    Key: string;
    Project: string;
    /// <summary>Erster ungesehener Kommentar (UTC); 0 ohne.</summary>
    Anchor: TDateTime;
  end;

  /// <summary>Kommentar, der gemeldet ist, aber von der anderen Abfrage noch einmal kommen kann.</summary>
  TAtlasTrackerTold = record
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Zeit der Aktivität (UTC); beide Abfragen nennen dieselbe.</summary>
    Time: TDateTime;
  end;

  /// <summary>Gespeicherter Stand einer Verbindung.</summary>
  TAtlasTrackerNotifyConnection = record
    /// <summary>ConnectionId: "anbieter|server".</summary>
    Id: string;
    /// <summary>Änderungen danach sind neu (UTC).</summary>
    Since: TDateTime;
    /// <summary>Eigener Stand der Erwähnungen (UTC, #2461); 0 = keiner, es gilt Since.</summary>
    MentionsSince: TDateTime;
    /// <summary>Anmeldename des angemeldeten Benutzers; '' = noch unbekannt.</summary>
    Me: string;
    /// <summary>Anmeldename vor dem Wechsel des Zugangs (Token), bis der neue bekannt ist; '' = keiner. Ist es derselbe
    /// Benutzer, geht es mit dem Stand weiter.</summary>
    FormerMe: string;
    /// <summary>GitHub: Last-Modified der letzten Antwort.</summary>
    LastModified: string;
    /// <summary>YouTrack: Sprache der Suchbegriffe, mit der die letzte Abfrage gelang ("de", "en"); '' = unbekannt.
    /// </summary>
    Language: string;
    Unseen: TArray<TAtlasTrackerUnseen>;
    /// <summary>Gemeldete Kommentare nach dem älteren der beiden Stände.</summary>
    Told: TArray<TAtlasTrackerTold>;
    /// <summary>Verbindung AId mit Änderungen seit ASince.</summary>
    class function Create(const AId: string; ASince: TDateTime): TAtlasTrackerNotifyConnection; static;
    /// <summary>Anderer Zugang: Der Anmeldename muss neu gefragt werden; der bisherige bleibt zum Vergleich. False,
    /// wenn keiner bekannt war.</summary>
    function ForgetLogin: Boolean;
    /// <summary>Anmeldename AMe ist gefragt ('' = noch unbekannt). True, wenn der Wechsel des Zugangs auch den Benutzer
    /// gewechselt hat: Dann gilt ab ANow (UTC), und nichts vom alten bleibt.</summary>
    function TakeLogin(const AMe: string; ANow: TDateTime): Boolean;
    /// <summary>Index des ungesehenen Issues AKey im Projekt AProject; -1 ohne.</summary>
    function IndexOfUnseen(const AKey, AProject: string): Integer;
  end;

  /// <summary>Inhalt von notify.json.</summary>
  TAtlasTrackerNotifyFile = record
    /// <summary>issues.notify war beim letzten Speichern an; aus → beim Einschalten gilt „jetzt“.</summary>
    Enabled: Boolean;
    Connections: TArray<TAtlasTrackerNotifyConnection>;
    /// <summary>Leerer Stand, Meldungen aus.</summary>
    class function Empty: TAtlasTrackerNotifyFile; static;
    /// <summary>Index der Verbindung AId; -1 ohne.</summary>
    function IndexOf(const AId: string): Integer;
    /// <summary>Verbindung AId; False ohne.</summary>
    function Find(const AId: string; out AConnection: TAtlasTrackerNotifyConnection): Boolean;
    /// <summary>Verbindung eintragen bzw. ersetzen.</summary>
    procedure Put(const AConnection: TAtlasTrackerNotifyConnection);
  end;

  /// <summary>Takt einer Verbindung, in Millisekunden eines monotonen Zählers (GetTickCount64; Tests setzen
  /// eigene Werte ein).</summary>
  TAtlasTrackerNotifySchedule = record
    HasAttempt: Boolean;
    /// <summary>Beginn der letzten Abfrage.</summary>
    LastAttempt: UInt64;
    /// <summary>Fehlschläge in Folge.</summary>
    Failures: Integer;
    /// <summary>X-Poll-Interval (GitHub) in Sekunden; 0 ohne.</summary>
    PollSeconds: Integer;
    /// <summary>Der laufende Fehler wurde schon gemeldet.</summary>
    ErrorReported: Boolean;
    /// <summary>Abstand bis zur nächsten Abfrage: der eingestellte (mindestens cMinInterval und PollSeconds), nach
    /// Fehlern verdoppelt bis cMaxBackoffMinutes (nie unter dem eingestellten).</summary>
    function DelayMs(AIntervalMinutes: Integer): UInt64;
    /// <summary>Fällig: IDE aktiv und noch keine Abfrage bzw. der Abstand ist um.</summary>
    function Due(ANowMs: UInt64; AActive: Boolean; AIntervalMinutes: Integer): Boolean;
    /// <summary>Beim Öffnen von „Meine Issues“: ohne laufende Fehler und frühestens OnDemandMs (bzw. PollSeconds)
    /// nach der letzten Abfrage.</summary>
    function DueOnDemand(ANowMs: UInt64): Boolean;
    /// <summary>Abfrage beginnt zum Zeitpunkt ANowMs.</summary>
    procedure Started(ANowMs: UInt64);
    /// <summary>Erfolg: Abstand zurück auf den eingestellten, Fehler wieder meldbar.</summary>
    procedure Succeeded(APollSeconds: Integer);
    /// <summary>Fehlschlag: Abstand verdoppeln. True, wenn der Fehler gemeldet werden soll (der erste seit dem
    /// letzten Erfolg).</summary>
    function Failed: Boolean;
  end;

  TAtlasTrackerNotify = class
  public const
    cFileName = 'notify.json';
    cVersion = 1;
    /// <summary>Kleinster und vorgegebener Abstand in Minuten (issues.notify.intervalMinutes).</summary>
    cMinInterval = 2;
    cDefaultInterval = 10;
    /// <summary>Größter Abstand nach Fehlern.</summary>
    cMaxBackoffMinutes = 60;
    /// <summary>Ohne Eingabe so lange setzt die Abfrage aus.</summary>
    cIdleMinutes = 30;
    /// <summary>Beim Öffnen von „Meine Issues“ frühestens so lange nach der letzten Abfrage.</summary>
    cOnDemandMs = 60000;
    /// <summary>Zeitgrenze einer Abfrage je Verbindung.</summary>
    cTimeoutMs = 15000;
    /// <summary>Höchstens so viele Meldungen je Abfrage; der Rest kommt als eine Sammelmeldung.</summary>
    cMaxNotices = 10;
    /// <summary>Höchstens so viele Issues mit Punkt je Verbindung (die ältesten fallen heraus).</summary>
    cMaxUnseen = 50;
    /// <summary>Höchstens so viele gemeldete Kommentare merkt sich eine Verbindung (die ältesten fallen heraus).
    /// </summary>
    cMaxTold = 100;
  public
    /// <summary>"anbieter|server" (klein); '' ohne Anbieter oder Server.</summary>
    class function ConnectionId(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Projekt, unter dem die Issues von ATarget Punkte tragen: GitHub "owner/repo" (Kennungen "#12"
    /// gelten je Repository), sonst '' (YouTrack-Kennungen enthalten das Projekt).</summary>
    class function UnseenProject(const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Abstand in Minuten, mindestens cMinInterval.</summary>
    class function Interval(AMinutes: Integer): Integer; static;
    /// <summary>IDE aktiv: nicht minimiert und eine Eingabe in den letzten IdleMinutes.</summary>
    class function UserActive(AMinimized: Boolean; AIdleMs: UInt64): Boolean; static;
    /// <summary>Ohne eigene Änderungen (Urheber = AMe, ohne Groß-/Kleinschreibung); AMe '' lässt alle.</summary>
    class function Foreign(const AChanges: TArray<TAtlasTrackerChange>;
      const AMe: string): TArray<TAtlasTrackerChange>; static;
    /// <summary>Eine Meldung je Issue und eine je Erwähnung, neueste zuerst; höchstens AMax (zuerst fallen die ohne
    /// Erwähnung weg), ARest zählt die übrigen.</summary>
    class function Summarize(const AChanges: TArray<TAtlasTrackerChange>; AMax: Integer;
      out ARest: Integer): TArray<TAtlasTrackerNotice>; static;
    /// <summary>Nächster Stand: der neueste gesehene Zeitpunkt, nie zurück.</summary>
    class function NextSince(ASince, ALatest: TDateTime): TDateTime; static;
    /// <summary>Issues der Meldungen bekommen einen Punkt (ein vorhandener Anker bleibt der ältere).</summary>
    class procedure MarkUnseen(var AConnection: TAtlasTrackerNotifyConnection;
      const ANotices: TArray<TAtlasTrackerNotice>); static;
    /// <summary>Punkt von AKey entfernen; True, wenn es einen gab.</summary>
    class function Seen(var AConnection: TAtlasTrackerNotifyConnection; const AKey, AProject: string): Boolean;
      static;
    /// <summary>Stand für eine Verbindung ohne gespeicherten Stand bzw. nach dem Einschalten: jetzt.</summary>
    class function Fresh(const AId: string; ANowUtc: TDateTime): TAtlasTrackerNotifyConnection; static;
    /// <summary>Anmeldename aus der Antwort der Prüfadresse (YouTrack /api/users/me, GitHub /user); '' ohne.
    /// </summary>
    class function LoginOf(const AJson: string): string; static;
    /// <summary>Stand AFile als JSON.</summary>
    class function ToJson(const AFile: TAtlasTrackerNotifyFile): string; static;
    /// <summary>False bei ungültigem JSON oder anderer Version (dann gilt Empty).</summary>
    class function FromJson(const AJson: string; out AFile: TAtlasTrackerNotifyFile): Boolean; static;
    /// <summary>notify.json in AFolder lesen; Empty ohne Datei oder bei ungültigem Inhalt.</summary>
    class function Load(const AFiles: IAtlasTrackerFiles; const AFolder: string): TAtlasTrackerNotifyFile; static;
    /// <summary>notify.json in AFolder schreiben (Ordner wird angelegt); False bei Fehler.</summary>
    class function Save(const AFiles: IAtlasTrackerFiles; const AFolder: string;
      const AFile: TAtlasTrackerNotifyFile): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON,
  System.Math,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.Text.Json;

const
  cMsPerMinute = 60000;
  /// <summary>Mehr Fehlschläge zählt Failed nicht; ab hier gilt ohnehin cMaxBackoffMinutes.</summary>
  cMaxCountedFailures = 16;

{ TAtlasTrackerNotice }

function TAtlasTrackerNotice.Matches(const AKey, AProject: string): Boolean;
begin
  Result := SameText(Key, AKey) and SameText(Project, AProject);
end;

function TAtlasTrackerNotice.SameSubject(const AOther: TAtlasTrackerNotice): Boolean;
begin
  Result := (Mention = AOther.Mention) and Matches(AOther.Key, AOther.Project) and
    (not Mention or SameDateTime(Anchor, AOther.Anchor));
end;

{ TAtlasTrackerNotifyConnection }

class function TAtlasTrackerNotifyConnection.Create(const AId: string;
  ASince: TDateTime): TAtlasTrackerNotifyConnection;
begin
  Result := Default(TAtlasTrackerNotifyConnection);
  Result.Id := AId;
  Result.Since := ASince;
  Result.Unseen := nil;
end;

function TAtlasTrackerNotifyConnection.ForgetLogin: Boolean;
begin
  Result := Me <> '';
  if Result then
  begin
    FormerMe := Me;
    Me := '';
    LastModified := '';
  end;
end;

function TAtlasTrackerNotifyConnection.TakeLogin(const AMe: string; ANow: TDateTime): Boolean;
var
  mFresh: TAtlasTrackerNotifyConnection;
begin
  Result := (FormerMe <> '') and (AMe <> '') and not SameText(FormerMe, AMe);
  if Result then
  begin
    // Die Sprache gehört zum Server.
    mFresh := TAtlasTrackerNotifyConnection.Create(Id, ANow);
    mFresh.Language := Language;
    Self := mFresh;
  end;
  if AMe <> '' then
  begin
    FormerMe := '';
    Me := AMe;
  end;
end;

function TAtlasTrackerNotifyConnection.IndexOfUnseen(const AKey, AProject: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Unseen) do
  begin
    if SameText(Unseen[mIndex].Key, AKey) and SameText(Unseen[mIndex].Project, AProject) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

{ TAtlasTrackerNotifyFile }

class function TAtlasTrackerNotifyFile.Empty: TAtlasTrackerNotifyFile;
begin
  Result.Enabled := False;
  Result.Connections := nil;
end;

function TAtlasTrackerNotifyFile.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Connections) do
  begin
    if SameText(Connections[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasTrackerNotifyFile.Find(const AId: string; out AConnection: TAtlasTrackerNotifyConnection): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  Result := mIndex >= 0;
  if Result then
  begin
    AConnection := Connections[mIndex];
  end
  else
  begin
    AConnection := TAtlasTrackerNotifyConnection.Create(AId, 0);
  end;
end;

procedure TAtlasTrackerNotifyFile.Put(const AConnection: TAtlasTrackerNotifyConnection);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AConnection.Id);
  if mIndex >= 0 then
  begin
    Connections[mIndex] := AConnection;
  end
  else
  begin
    Connections := Connections + [AConnection];
  end;
end;

{ TAtlasTrackerNotifySchedule }

function TAtlasTrackerNotifySchedule.DelayMs(AIntervalMinutes: Integer): UInt64;
var
  mBase, mCap: UInt64;
  mStep: Integer;
begin
  mBase := UInt64(TAtlasTrackerNotify.Interval(AIntervalMinutes)) * cMsPerMinute;
  if UInt64(PollSeconds) * 1000 > mBase then
  begin
    mBase := UInt64(PollSeconds) * 1000;
  end;
  Result := mBase;
  if Failures <= 0 then
  begin
    Exit;
  end;
  mCap := UInt64(TAtlasTrackerNotify.cMaxBackoffMinutes) * cMsPerMinute;
  if mBase >= mCap then
  begin
    Exit;
  end;
  // Verdoppeln je Fehlschlag (ohne Überlauf), höchstens bis zur Grenze.
  for mStep := 1 to Failures do
  begin
    Result := Result * 2;
    if Result >= mCap then
    begin
      Exit(mCap);
    end;
  end;
end;

function TAtlasTrackerNotifySchedule.Due(ANowMs: UInt64; AActive: Boolean; AIntervalMinutes: Integer): Boolean;
begin
  Result := AActive and (not HasAttempt or (ANowMs < LastAttempt) or
    (ANowMs - LastAttempt >= DelayMs(AIntervalMinutes)));
end;

function TAtlasTrackerNotifySchedule.DueOnDemand(ANowMs: UInt64): Boolean;
var
  mWait: UInt64;
begin
  if not HasAttempt then
  begin
    Exit(True);
  end;
  if (Failures > 0) or (ANowMs < LastAttempt) then
  begin
    Exit(False);
  end;
  mWait := TAtlasTrackerNotify.cOnDemandMs;
  if UInt64(PollSeconds) * 1000 > mWait then
  begin
    mWait := UInt64(PollSeconds) * 1000;
  end;
  Result := ANowMs - LastAttempt >= mWait;
end;

procedure TAtlasTrackerNotifySchedule.Started(ANowMs: UInt64);
begin
  HasAttempt := True;
  LastAttempt := ANowMs;
end;

procedure TAtlasTrackerNotifySchedule.Succeeded(APollSeconds: Integer);
begin
  Failures := 0;
  ErrorReported := False;
  if APollSeconds > 0 then
  begin
    PollSeconds := APollSeconds;
  end;
end;

function TAtlasTrackerNotifySchedule.Failed: Boolean;
begin
  if Failures < cMaxCountedFailures then
  begin
    Inc(Failures);
  end;
  Result := not ErrorReported;
  ErrorReported := True;
end;

{ TAtlasTrackerNotify }

class function TAtlasTrackerNotify.ConnectionId(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if (ATarget.Provider <> '') and (ATarget.Server <> '') then
  begin
    Result := LowerCase(ATarget.Provider + '|' + ATarget.Server);
  end;
end;

class function TAtlasTrackerNotify.UnseenProject(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := ATarget.Project;
  end;
end;

class function TAtlasTrackerNotify.Interval(AMinutes: Integer): Integer;
begin
  Result := AMinutes;
  if Result < cMinInterval then
  begin
    Result := cMinInterval;
  end;
end;

class function TAtlasTrackerNotify.UserActive(AMinimized: Boolean; AIdleMs: UInt64): Boolean;
begin
  Result := not AMinimized and (AIdleMs < UInt64(cIdleMinutes) * cMsPerMinute);
end;

class function TAtlasTrackerNotify.Foreign(const AChanges: TArray<TAtlasTrackerChange>;
  const AMe: string): TArray<TAtlasTrackerChange>;
var
  mChange: TAtlasTrackerChange;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if (AMe = '') or not SameText(mChange.Author, AMe) then
    begin
      Result := Result + [mChange];
    end;
  end;
end;

/// <summary>Älteste zuerst; bei Gleichstand nach Kennung und Art (TArray.Sort ist nicht stabil).</summary>
function ChangeOrder: IComparer<TAtlasTrackerChange>;
begin
  Result := TComparer<TAtlasTrackerChange>.Construct(
    function(const ALeft, ARight: TAtlasTrackerChange): Integer
    begin
      Result := CompareValue(ALeft.Time, ARight.Time);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Project + '#' + ALeft.Key, ARight.Project + '#' + ARight.Key);
      end;
      if Result = 0 then
      begin
        Result := Ord(ALeft.Kind) - Ord(ARight.Kind);
      end;
    end);
end;

/// <summary>Neueste Meldung zuerst; bei Gleichstand nach Kennung.</summary>
function NoticeOrder: IComparer<TAtlasTrackerNotice>;
begin
  Result := TComparer<TAtlasTrackerNotice>.Construct(
    function(const ALeft, ARight: TAtlasTrackerNotice): Integer
    begin
      Result := CompareValue(ARight.Time, ALeft.Time);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Project + '#' + ALeft.Key, ARight.Project + '#' + ARight.Key);
      end;
      if Result = 0 then
      begin
        Result := Ord(ARight.Mention) - Ord(ALeft.Mention);
      end;
      if Result = 0 then
      begin
        Result := CompareValue(ARight.Anchor, ALeft.Anchor);
      end;
    end);
end;

/// <summary>Stelle der Meldung (keine Erwähnung) zum Issue von AChange; eine neue, wenn es noch keine gibt.</summary>
function NoticeFor(var ANotices: TArray<TAtlasTrackerNotice>; const AChange: TAtlasTrackerChange): Integer;
var
  mIndex: Integer;
  mNotice: TAtlasTrackerNotice;
begin
  Result := -1;
  for mIndex := 0 to High(ANotices) do
  begin
    if not ANotices[mIndex].Mention and ANotices[mIndex].Matches(AChange.Key, AChange.Project) then
    begin
      Result := mIndex;
    end;
  end;
  if Result < 0 then
  begin
    mNotice := Default(TAtlasTrackerNotice);
    mNotice.Key := AChange.Key;
    mNotice.Project := AChange.Project;
    mNotice.CommentAuthors := nil;
    mNotice.Other := True;
    ANotices := ANotices + [mNotice];
    Result := High(ANotices);
  end;
end;

procedure AddComment(var ANotice: TAtlasTrackerNotice; const AChange: TAtlasTrackerChange);
var
  mAuthor: string;
  mKnown: Boolean;
begin
  Inc(ANotice.Comments);
  if ANotice.Anchor = 0 then
  begin
    ANotice.Anchor := AChange.Time;
  end;
  // Älteste zuerst: Der letzte Kommentar ist der neueste (Grund bei „wieder offen“, #2127).
  ANotice.LastComment := AChange.Text;
  ANotice.LastCommentBy := AChange.Who;
  ANotice.LastCommentAt := AChange.Time;
  mKnown := AChange.Who = '';
  for mAuthor in ANotice.CommentAuthors do
  begin
    if SameText(mAuthor, AChange.Who) then
    begin
      mKnown := True;
    end;
  end;
  if not mKnown then
  begin
    ANotice.CommentAuthors := ANotice.CommentAuthors + [AChange.Who];
  end;
end;

/// <summary>Urheber von AChange aufnehmen oder um Namen und Bild ergänzen; älteste Änderung zuerst.</summary>
procedure AddAuthor(var ANotice: TAtlasTrackerNotice; const AChange: TAtlasTrackerChange);
var
  mIndex, mFound: Integer;
begin
  mFound := -1;
  for mIndex := 0 to High(ANotice.Authors) do
  begin
    if SameText(ANotice.Authors[mIndex].Login, AChange.Author) then
    begin
      mFound := mIndex;
    end;
  end;
  if mFound < 0 then
  begin
    mFound := Length(ANotice.Authors);
    SetLength(ANotice.Authors, mFound + 1);
    ANotice.Authors[mFound] := TAtlasTrackerUser.Create(AChange.Author, AChange.AuthorName);
  end;
  if AChange.AuthorName <> '' then
  begin
    ANotice.Authors[mFound].Name := AChange.AuthorName;
  end;
  if AChange.AuthorAvatar <> '' then
  begin
    ANotice.Authors[mFound].Avatar := AChange.AuthorAvatar;
  end;
end;

/// <summary>AChange in die Meldung seines Issues übernehmen.</summary>
procedure ApplyChange(var ANotice: TAtlasTrackerNotice; const AChange: TAtlasTrackerChange);
begin
  AddAuthor(ANotice, AChange);
  if AChange.Title <> '' then
  begin
    ANotice.Title := AChange.Title;
  end;
  // Älteste zuerst: Die erste Änderung mit Zeitpunkt ist die früheste.
  if ANotice.First = 0 then
  begin
    ANotice.First := AChange.Time;
  end;
  if AChange.Time > ANotice.Time then
  begin
    ANotice.Time := AChange.Time;
  end;
  if AChange.Kind <> TAtlasTrackerChangeKind.Other then
  begin
    ANotice.Other := False;
  end;
  case AChange.Kind of
    TAtlasTrackerChangeKind.Comment:
      AddComment(ANotice, AChange);
    TAtlasTrackerChangeKind.Assigned:
      begin
        ANotice.AssignedToMe := AChange.ToMe;
        ANotice.AssignedTo := '';
        if not AChange.ToMe then
        begin
          ANotice.AssignedTo := AChange.Value;
        end;
      end;
    TAtlasTrackerChangeKind.State:
      begin
        // Der Zustand vor dem ersten Wechsel zählt (#2127: von erledigt zurück zu offen).
        if not ANotice.StateChanged then
        begin
          ANotice.Previous := AChange.Previous;
        end;
        ANotice.StateChanged := True;
        ANotice.State := AChange.Value;
      end;
    TAtlasTrackerChangeKind.Description, TAtlasTrackerChangeKind.Other: ;
  end;
end;

/// <summary>Steht die Erwähnung AChanges[AIndex] schon davor? Dieselbe Stelle meldet sich nur einmal.</summary>
function IsRepeated(const AChanges: TArray<TAtlasTrackerChange>; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to AIndex - 1 do
  begin
    Result := Result or AChanges[mIndex].SameMention(AChanges[AIndex]);
  end;
end;

/// <summary>Eigene Meldung zur Erwähnung AChange an ANotices.</summary>
procedure AddMention(var ANotices: TArray<TAtlasTrackerNotice>; const AChange: TAtlasTrackerChange);
var
  mNotice: TAtlasTrackerNotice;
begin
  mNotice := Default(TAtlasTrackerNotice);
  mNotice.Key := AChange.Key;
  mNotice.Project := AChange.Project;
  mNotice.Title := AChange.Title;
  mNotice.Mention := True;
  mNotice.LastComment := AChange.Text;
  mNotice.LastCommentBy := AChange.Who;
  mNotice.LastCommentAt := AChange.Time;
  mNotice.Anchor := AChange.Anchor;
  mNotice.Time := AChange.Time;
  AddAuthor(mNotice, AChange);
  ANotices := ANotices + [mNotice];
end;

/// <summary>Ohne „geändert“ zu Issues mit einer Erwähnung in ANotices: Die nennt schon den Grund.</summary>
function WithoutVague(const ANotices: TArray<TAtlasTrackerNotice>): TArray<TAtlasTrackerNotice>;
var
  mNotice, mOther: TAtlasTrackerNotice;
  mKeep: Boolean;
begin
  Result := nil;
  for mNotice in ANotices do
  begin
    mKeep := True;
    if mNotice.Other then
    begin
      for mOther in ANotices do
      begin
        mKeep := mKeep and not (mOther.Mention and mOther.Matches(mNotice.Key, mNotice.Project));
      end;
    end;
    if mKeep then
    begin
      Result := Result + [mNotice];
    end;
  end;
end;

/// <summary>Die ersten AMax aus ANotices (sortiert), Erwähnungen zuerst bedacht; die Reihenfolge bleibt.</summary>
function Limited(const ANotices: TArray<TAtlasTrackerNotice>; AMax: Integer): TArray<TAtlasTrackerNotice>;
var
  mNotice: TAtlasTrackerNotice;
  mPlain, mMentions: Integer;
begin
  mMentions := 0;
  for mNotice in ANotices do
  begin
    if mNotice.Mention then
    begin
      Inc(mMentions);
    end;
  end;
  mPlain := Max(0, AMax - mMentions);
  Result := nil;
  for mNotice in ANotices do
  begin
    if mNotice.Mention then
    begin
      if Length(Result) < AMax then
      begin
        Result := Result + [mNotice];
      end;
    end
    else if mPlain > 0 then
    begin
      Dec(mPlain);
      Result := Result + [mNotice];
    end;
  end;
end;

class function TAtlasTrackerNotify.Summarize(const AChanges: TArray<TAtlasTrackerChange>; AMax: Integer;
  out ARest: Integer): TArray<TAtlasTrackerNotice>;
var
  mSorted: TArray<TAtlasTrackerChange>;
  mAll: TArray<TAtlasTrackerNotice>;
  mIndex, mFound: Integer;
begin
  // Älteste zuerst, damit Zustand und Zuständiger am Ende der letzte Stand sind.
  mSorted := Copy(AChanges);
  TArray.Sort<TAtlasTrackerChange>(mSorted, ChangeOrder());
  mAll := nil;
  for mIndex := 0 to High(mSorted) do
  begin
    if not mSorted[mIndex].Mention then
    begin
      mFound := NoticeFor(mAll, mSorted[mIndex]);
      ApplyChange(mAll[mFound], mSorted[mIndex]);
    end
    else if not IsRepeated(mSorted, mIndex) then
    begin
      AddMention(mAll, mSorted[mIndex]);
    end;
  end;
  mAll := WithoutVague(mAll);
  TArray.Sort<TAtlasTrackerNotice>(mAll, NoticeOrder());
  ARest := 0;
  if (AMax >= 0) and (Length(mAll) > AMax) then
  begin
    ARest := Length(mAll) - AMax;
    mAll := Limited(mAll, AMax);
  end;
  Result := mAll;
end;

class function TAtlasTrackerNotify.NextSince(ASince, ALatest: TDateTime): TDateTime;
begin
  Result := ASince;
  if ALatest > Result then
  begin
    Result := ALatest;
  end;
end;

class procedure TAtlasTrackerNotify.MarkUnseen(var AConnection: TAtlasTrackerNotifyConnection;
  const ANotices: TArray<TAtlasTrackerNotice>);
var
  mNotice: TAtlasTrackerNotice;
  mIndex: Integer;
  mItem: TAtlasTrackerUnseen;
begin
  for mNotice in ANotices do
  begin
    mIndex := AConnection.IndexOfUnseen(mNotice.Key, mNotice.Project);
    if mIndex >= 0 then
    begin
      // Der älteste ungesehene Kommentar bleibt der Anker.
      if (mNotice.Anchor > 0) and
        ((AConnection.Unseen[mIndex].Anchor = 0) or (mNotice.Anchor < AConnection.Unseen[mIndex].Anchor)) then
      begin
        AConnection.Unseen[mIndex].Anchor := mNotice.Anchor;
      end;
      Continue;
    end;
    mItem.Key := mNotice.Key;
    mItem.Project := mNotice.Project;
    mItem.Anchor := mNotice.Anchor;
    AConnection.Unseen := AConnection.Unseen + [mItem];
  end;
  if Length(AConnection.Unseen) > cMaxUnseen then
  begin
    AConnection.Unseen := Copy(AConnection.Unseen, Length(AConnection.Unseen) - cMaxUnseen, cMaxUnseen);
  end;
end;

class function TAtlasTrackerNotify.Seen(var AConnection: TAtlasTrackerNotifyConnection;
  const AKey, AProject: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AConnection.IndexOfUnseen(AKey, AProject);
  Result := mIndex >= 0;
  if Result then
  begin
    Delete(AConnection.Unseen, mIndex, 1);
  end;
end;

class function TAtlasTrackerNotify.Fresh(const AId: string; ANowUtc: TDateTime): TAtlasTrackerNotifyConnection;
begin
  Result := TAtlasTrackerNotifyConnection.Create(AId, ANowUtc);
end;

class function TAtlasTrackerNotify.LoginOf(const AJson: string): string;
var
  mValue, mLogin: TJSONValue;
begin
  Result := '';
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONObject) then
    begin
      Exit;
    end;
    mLogin := TJSONObject(mValue).Values['login'];
    if mLogin is TJSONString then
    begin
      Result := Trim(TJSONString(mLogin).Value);
    end;
  finally
    mValue.Free;
  end;
end;

/// <summary>Voriger Anmeldename, eigener Stand der Erwähnungen und gemeldete Kommentare von AConnection an AObject;
/// ohne sie nichts.</summary>
procedure WriteMentions(AObject: TJSONObject; const AConnection: TAtlasTrackerNotifyConnection);
var
  mList: TJSONArray;
  mEntry: TJSONObject;
  mTold: TAtlasTrackerTold;
begin
  TJsonBuild.AddText(AObject, 'formerMe', AConnection.FormerMe);
  TJsonBuild.AddText(AObject, 'mentionsSince', TJsonBuild.IsoTime(AConnection.MentionsSince));
  if Length(AConnection.Told) = 0 then
  begin
    Exit;
  end;
  mList := TJSONArray.Create;
  AObject.AddPair('told', mList);
  for mTold in AConnection.Told do
  begin
    mEntry := TJSONObject.Create;
    mList.AddElement(mEntry);
    mEntry.AddPair('key', mTold.Key);
    mEntry.AddPair('time', TJsonBuild.IsoTime(mTold.Time));
  end;
end;

class function TAtlasTrackerNotify.ToJson(const AFile: TAtlasTrackerNotifyFile): string;
var
  mRoot, mObject, mEntry: TJSONObject;
  mList, mUnseen: TJSONArray;
  mConnection: TAtlasTrackerNotifyConnection;
  mItem: TAtlasTrackerUnseen;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('version', TJSONNumber.Create(cVersion));
    mRoot.AddPair('enabled', TJSONBool.Create(AFile.Enabled));
    mList := TJSONArray.Create;
    mRoot.AddPair('connections', mList);
    for mConnection in AFile.Connections do
    begin
      mObject := TJSONObject.Create;
      mList.AddElement(mObject);
      mObject.AddPair('id', mConnection.Id);
      mObject.AddPair('since', TJsonBuild.IsoTime(mConnection.Since));
      mObject.AddPair('me', mConnection.Me);
      mObject.AddPair('lastModified', mConnection.LastModified);
      mObject.AddPair('language', mConnection.Language);
      mUnseen := TJSONArray.Create;
      mObject.AddPair('unseen', mUnseen);
      for mItem in mConnection.Unseen do
      begin
        mEntry := TJSONObject.Create;
        mUnseen.AddElement(mEntry);
        mEntry.AddPair('key', mItem.Key);
        mEntry.AddPair('project', mItem.Project);
        mEntry.AddPair('anchor', TJsonBuild.IsoTime(mItem.Anchor));
      end;
      WriteMentions(mObject, mConnection);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Ungesehene Issues einer Verbindung aus "unseen"; doppelte und leere Kennungen entfallen.</summary>
procedure ReadUnseen(AList: TJSONValue; var AConnection: TAtlasTrackerNotifyConnection);
var
  mEntry: TJSONValue;
  mUnseen: TAtlasTrackerUnseen;
begin
  if not (AList is TJSONArray) then
  begin
    Exit;
  end;
  for mEntry in TJSONArray(AList) do
  begin
    if not (mEntry is TJSONObject) then
    begin
      Continue;
    end;
    mUnseen.Key := Trim(TJsonRead.Text(TJSONObject(mEntry), 'key'));
    mUnseen.Project := Trim(TJsonRead.Text(TJSONObject(mEntry), 'project'));
    mUnseen.Anchor := TJsonRead.IsoTime(TJSONObject(mEntry), 'anchor', True);
    if (mUnseen.Key <> '') and (AConnection.IndexOfUnseen(mUnseen.Key, mUnseen.Project) < 0) then
    begin
      AConnection.Unseen := AConnection.Unseen + [mUnseen];
    end;
  end;
end;

/// <summary>Gemeldete Kommentare einer Verbindung aus "told"; ohne Kennung oder Zeit entfallen sie.</summary>
procedure ReadTold(AList: TJSONValue; var AConnection: TAtlasTrackerNotifyConnection);
var
  mEntry: TJSONValue;
  mTold: TAtlasTrackerTold;
begin
  if not (AList is TJSONArray) then
  begin
    Exit;
  end;
  for mEntry in TJSONArray(AList) do
  begin
    if not (mEntry is TJSONObject) then
    begin
      Continue;
    end;
    mTold.Key := Trim(TJsonRead.Text(TJSONObject(mEntry), 'key'));
    mTold.Time := TJsonRead.IsoTime(TJSONObject(mEntry), 'time', True);
    if (mTold.Key <> '') and (mTold.Time > 0) then
    begin
      AConnection.Told := AConnection.Told + [mTold];
    end;
  end;
end;

/// <summary>Verbindung aus einem Element von "connections"; False ohne Kennung oder Zeitpunkt.</summary>
function ConnectionOf(AItem: TJSONValue; out AConnection: TAtlasTrackerNotifyConnection): Boolean;
var
  mObject: TJSONObject;
begin
  Result := AItem is TJSONObject;
  if not Result then
  begin
    Exit;
  end;
  mObject := TJSONObject(AItem);
  AConnection := TAtlasTrackerNotifyConnection.Create(Trim(TJsonRead.Text(mObject, 'id')),
    TJsonRead.IsoTime(mObject, 'since', True));
  Result := (AConnection.Id <> '') and (AConnection.Since <> 0);
  if Result then
  begin
    AConnection.Me := TJsonRead.Text(mObject, 'me');
    AConnection.LastModified := TJsonRead.Text(mObject, 'lastModified');
    AConnection.Language := TJsonRead.Text(mObject, 'language');
    ReadUnseen(mObject.Values['unseen'], AConnection);
    AConnection.FormerMe := TJsonRead.Text(mObject, 'formerMe');
    AConnection.MentionsSince := TJsonRead.IsoTime(mObject, 'mentionsSince', True);
    ReadTold(mObject.Values['told'], AConnection);
  end;
end;

function HasNotifyVersion(AValue: TJSONValue): Boolean;
var
  mVersion: Integer;
begin
  Result := (AValue is TJSONObject) and (TJSONObject(AValue).Values['version'] is TJSONNumber) and
    TryStrToInt(TJSONNumber(TJSONObject(AValue).Values['version']).Value, mVersion) and
    (mVersion = TAtlasTrackerNotify.cVersion);
end;

class function TAtlasTrackerNotify.FromJson(const AJson: string; out AFile: TAtlasTrackerNotifyFile): Boolean;
var
  mValue, mItem, mList: TJSONValue;
  mRoot: TJSONObject;
  mConnection: TAtlasTrackerNotifyConnection;
begin
  AFile := TAtlasTrackerNotifyFile.Empty;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    Result := HasNotifyVersion(mValue);
    if not Result then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    AFile.Enabled := (mRoot.Values['enabled'] is TJSONBool) and TJSONBool(mRoot.Values['enabled']).AsBoolean;
    mList := mRoot.Values['connections'];
    if not (mList is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mList) do
    begin
      if ConnectionOf(mItem, mConnection) and (AFile.IndexOf(mConnection.Id) < 0) then
      begin
        AFile.Connections := AFile.Connections + [mConnection];
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasTrackerNotify.Load(const AFiles: IAtlasTrackerFiles;
  const AFolder: string): TAtlasTrackerNotifyFile;
var
  mText: string;
begin
  Result := TAtlasTrackerNotifyFile.Empty;
  if AFolder = '' then
  begin
    Exit;
  end;
  // Fehlt, gesperrt oder kaputt: wie ohne Datei, also „jetzt“.
  if AFiles.ReadText(TAtlasTrackerFiles.Join(AFolder, cFileName), mText) and
    not FromJson(mText, Result) then
  begin
    Result := TAtlasTrackerNotifyFile.Empty;
  end;
end;

class function TAtlasTrackerNotify.Save(const AFiles: IAtlasTrackerFiles; const AFolder: string;
  const AFile: TAtlasTrackerNotifyFile): Boolean;
begin
  Result := False;
  if AFolder = '' then
  begin
    Exit;
  end;
  // Erst daneben schreiben, dann ersetzen: Ein Abbruch lässt nie eine halbe Datei zurück. Kein Platz, keine
  // Rechte: Der Stand bleibt im Speicher und wird beim nächsten Mal wieder geschrieben.
  Result := AFiles.ReplaceText(TAtlasTrackerFiles.Join(AFolder, cFileName), ToJson(AFile));
end;

end.
