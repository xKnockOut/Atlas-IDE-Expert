/// <summary>Gespeicherter Verlauf der Meldungen zu meinen Issues, ohne VCL: Einträge, JSON, Begrenzen und
/// Zusammenführen.</summary>
/// <remarks>
/// Verlauf der Meldungen zu meinen Issues (#3743), Inhalt von notify-history.json neben notify.json. Ein Eintrag je
/// Meldung bleibt stehen, bis seine Frist abläuft, gleich ob gelesen. Nie ein Token.
/// - Zwei IDE-Fenster führen je ihren eigenen Stand und schreiben dieselbe Datei. Merge vereinigt beide, in jeder
///   Reihenfolge mit demselben Ergebnis: Kein Eintrag geht verloren, gelesen und entfernt gewinnen. Deshalb bleibt ein
///   entfernter Eintrag ohne Texte stehen (Removed), sonst brächte ihn das andere Fenster zurück.
/// - Beide Fenster fragen denselben Tracker zu verschiedenen Zeiten ab und fassen seine Änderungen verschieden
///   zusammen. Deshalb nennt ein Eintrag seinen Zeitraum (First bis Time), und Missing lässt weg, was darin schon
///   steht. Trafen sich beide trotzdem bei einem Schlüssel, gilt der Eintrag, der mehr umfasst (Join).
/// - Die Frist zählt ab dem Eingang (Added), nicht ab der Änderung: Bei kurzer Frist fiele sonst gleich heraus, was
///   während einer Pause geschah.
/// - Neben der Kennung der Verbindung steht ihre Adresse: Die Kennung nennt nur Anbieter und Rechner, „Öffnen“ braucht
///   nach einem Neustart auch den Pfad (https://firma.example/youtrack).
/// - Wer die Meldung ausgelöst hat (Anmeldename, Name, Bildadresse), steht im Feld "author" wie überall im Tracker
///   (TAtlasTrackerUserJson). Es entfällt mit Titel und Text beim Entfernen und mit dem Eintrag nach der Frist.
/// Datei und Benachrichtigungszentrale: Atlas.IDE.Tracker.Issues.Internals.IdeNotifyHistory.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.NotifyHistory;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Notify;

type
  /// <summary>Eine Meldung im Verlauf.</summary>
  TAtlasNotifyHistoryEntry = record
    /// <summary>Gleich über Sitzungen und IDE-Fenster hinweg: Verbindung, Projekt, Kennung und Zeitpunkt, bei einer
    /// Erwähnung mit Zusatz.</summary>
    Key: string;
    /// <summary>GitHub "owner/repo"; sonst ''.</summary>
    Project: string;
    /// <summary>Kennung des Issues ("ATL-123", "#753").</summary>
    Issue: string;
    /// <summary>Titel der Meldung; '' nach dem Entfernen.</summary>
    Title: string;
    /// <summary>Text unter dem Titel; '' nach dem Entfernen.</summary>
    Text: string;
    /// <summary>Wer die Meldung ausgelöst hat; ohne Anmeldenamen mehrere oder unbekannt, auch nach dem Entfernen.
    /// </summary>
    Person: TAtlasTrackerUser;
    /// <summary>Erste Änderung (UTC). Alle Änderungen des Issues von hier bis Time stecken in diesem Eintrag.
    /// </summary>
    First: TDateTime;
    /// <summary>Letzte Änderung (UTC).</summary>
    Time: TDateTime;
    /// <summary>Kommentar, an dem „Öffnen“ das Issue zeigt (UTC); 0 ohne.</summary>
    Anchor: TDateTime;
    /// <summary>Eingang der Meldung (UTC); ab hier zählt die Frist.</summary>
    Added: TDateTime;
    /// <summary>Gelesen?</summary>
    Read: Boolean;
    /// <summary>Vom Benutzer entfernt; bleibt bis zur Frist als Merker stehen.</summary>
    Removed: Boolean;
    /// <summary>Erwähnung (#2461): steht neben den übrigen Meldungen des Issues und öffnet genau an Anchor.</summary>
    Mention: Boolean;
    /// <summary>Eintrag zur Meldung ANotice bei ATarget (GitHub: das Repository der Meldung), eingegangen zu ANow
    /// (UTC). Titel, Text und Person setzt der Aufrufer.</summary>
    class function Create(const ATarget: TAtlasTrackerTarget; const ANotice: TAtlasTrackerNotice;
      ANow: TDateTime): TAtlasNotifyHistoryEntry; static;
    /// <summary>Mit demselben Eintrag aus einem anderen Stand vereinigen, in jeder Reihenfolge mit demselben
    /// Ergebnis.</summary>
    procedure Join(const AOther: TAtlasNotifyHistoryEntry);
    /// <summary>Gleicher Zeitraum, Kommentar, Text und gleiche Person wie AOther?</summary>
    function SameContent(const AOther: TAtlasNotifyHistoryEntry): Boolean;
    /// <summary>Gehört der Eintrag zum Issue AIssue im Projekt AProject (ohne Groß-/Kleinschreibung)?</summary>
    function IsOf(const AIssue, AProject: string): Boolean;
    /// <summary>Steckt die Änderung AChange des Issues schon in diesem Eintrag? Eine Erwähnung nur in einem Eintrag
    /// über Erwähnungen, alles andere nur in den übrigen.</summary>
    function Covers(const AChange: TAtlasTrackerChange): Boolean;
    /// <summary>Entfernen: Merker setzen, Texte und Person leeren.</summary>
    procedure Remove;
  end;

  /// <summary>Einträge einer Verbindung.</summary>
  TAtlasNotifyHistoryConnection = record
    /// <summary>TAtlasTrackerNotify.ConnectionId: "anbieter|server".</summary>
    Id: string;
    /// <summary>Adresse des Trackers wie in der Verbindung.</summary>
    Url: string;
    /// <summary>Einträge; nach Limit neueste zuerst.</summary>
    Entries: TArray<TAtlasNotifyHistoryEntry>;
    /// <summary>Index des Eintrags AKey; -1 ohne.</summary>
    function IndexOf(const AKey: string): Integer;
    /// <summary>Eintrag aufnehmen oder mit dem vorhandenen vereinigen.</summary>
    procedure Take(const AEntry: TAtlasNotifyHistoryEntry);
    /// <summary>Abgelaufene Einträge (Eingang vor AOldest) und die ältesten über cMaxEntries verwerfen, neueste
    /// zuerst ordnen.</summary>
    procedure Limit(AOldest: TDateTime);
    /// <summary>Tracker, bei dem AEntry zu öffnen ist.</summary>
    function TargetOf(const AEntry: TAtlasNotifyHistoryEntry): TAtlasTrackerTarget;
  end;

  /// <summary>Inhalt von notify-history.json.</summary>
  TAtlasNotifyHistory = record
  public const
    /// <summary>Name der Datei im Ordner von notify.json.</summary>
    cFileName = 'notify-history.json';
    /// <summary>Fassung der Datei; eine andere gilt als leer.</summary>
    cVersion = 1;
    /// <summary>Höchstzahl der Einträge je Verbindung, entfernte mitgezählt: Fiele nur in einer Datei ein Merker
    /// heraus, brächte ein anderer Stand seinen Eintrag zurück.</summary>
    cMaxEntries = 200;
  public
    /// <summary>Verbindungen, jede einmal.</summary>
    Connections: TArray<TAtlasNotifyHistoryConnection>;
    /// <summary>Leerer Verlauf.</summary>
    class function Empty: TAtlasNotifyHistory; static;
    /// <summary>Einträge der Verbindung von ATarget aufnehmen; bekannte behalten ihren Stand.</summary>
    procedure Add(const ATarget: TAtlasTrackerTarget; const AEntries: TArray<TAtlasNotifyHistoryEntry>);
    /// <summary>Mit dem Stand AOther vereinigen.</summary>
    procedure Merge(const AOther: TAtlasNotifyHistory);
    /// <summary>Auf ADays Tage vor ANow (UTC) und cMaxEntries je Verbindung begrenzen; leere Verbindungen
    /// entfallen.</summary>
    procedure Limit(ANow: TDateTime; ADays: Integer);
    /// <summary>Hat ein Eintrag seine Frist von ADays Tagen zu ANow (UTC) überschritten?</summary>
    function Expired(ANow: TDateTime; ADays: Integer): Boolean;
    /// <summary>Einträge mit diesen Schlüsseln als gelesen merken.</summary>
    procedure MarkRead(const AKeys: TArray<string>);
    /// <summary>Einträge mit diesen Schlüsseln entfernen.</summary>
    procedure Remove(const AKeys: TArray<string>);
    /// <summary>Schlüssel der ungelesenen Einträge zum Issue AIssue bei ATarget (GitHub: nur dieses Repository).
    /// </summary>
    function UnreadOf(const ATarget: TAtlasTrackerTarget; const AIssue: string): TArray<string>;
    /// <summary>Änderungen aus AChanges bei ATarget, die noch in keinem Eintrag stecken, auch nicht in einem
    /// entfernten.</summary>
    function Missing(const ATarget: TAtlasTrackerTarget;
      const AChanges: TArray<TAtlasTrackerChange>): TArray<TAtlasTrackerChange>;
    /// <summary>Verlauf als JSON.</summary>
    function ToJson: string;
    /// <summary>False bei leerem, ungültigem JSON oder anderer Fassung (dann gilt Empty); unbrauchbare Einträge
    /// fallen weg.</summary>
    class function FromJson(const AJson: string; out AHistory: TAtlasNotifyHistory): Boolean; static;
  private
    /// <summary>Index der Verbindung AId; legt sie mit der Adresse AUrl an, wenn sie fehlt.</summary>
    function Connect(const AId, AUrl: string): Integer;
    /// <summary>Stelle des Eintrags AKey; False ohne.</summary>
    function Find(const AKey: string; out AConnection, AEntry: Integer): Boolean;
    /// <summary>Einträge der Verbindung von ATarget; nil ohne.</summary>
    function EntriesOf(const ATarget: TAtlasTrackerTarget): TArray<TAtlasNotifyHistoryEntry>;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.UserJson;

const
  cVersionName = 'version';
  cConnectionsName = 'connections';
  cIdName = 'id';
  cUrlName = 'url';
  cEntriesName = 'entries';
  cKeyName = 'key';
  cProjectName = 'project';
  cIssueName = 'issue';
  cTitleName = 'title';
  cTextName = 'text';
  cAuthorName = 'author';
  cFromName = 'from';
  cTimeName = 'time';
  cAnchorName = 'anchor';
  cAddedName = 'added';
  cReadName = 'read';
  cRemovedName = 'removed';
  /// <summary>Kennzeichen einer Erwähnung, in der Datei und am Schlüssel.</summary>
  cMentionName = 'mention';
  /// <summary>Trennt die Teile von ConnectionId und die eines Schlüssels.</summary>
  cSeparator = '|';

{ TAtlasNotifyHistoryEntry }

class function TAtlasNotifyHistoryEntry.Create(const ATarget: TAtlasTrackerTarget; const ANotice: TAtlasTrackerNotice;
  ANow: TDateTime): TAtlasNotifyHistoryEntry;
begin
  Result := Default(TAtlasNotifyHistoryEntry);
  Result.Project := TAtlasTrackerNotify.UnseenProject(ATarget);
  Result.Issue := ANotice.Key;
  Result.Time := ANotice.Time;
  if Result.Time <= 0 then
  begin
    Result.Time := ANow;
  end;
  Result.First := ANotice.First;
  if (Result.First <= 0) or (Result.First > Result.Time) then
  begin
    Result.First := Result.Time;
  end;
  Result.Anchor := ANotice.Anchor;
  Result.Added := ANow;
  Result.Key := TAtlasTrackerNotify.ConnectionId(ATarget) + cSeparator + LowerCase(Result.Project + cSeparator
    + Result.Issue) + cSeparator + TJsonBuild.IsoTime(Result.Time);
  Result.Mention := ANotice.Mention;
  if Result.Mention then
  begin
    // Kommentar mit Erwähnung und Zustandswechsel haben oft denselben Zeitpunkt.
    Result.Key := Result.Key + cSeparator + cMentionName;
  end;
end;

/// <summary>Reihenfolge zweier Personen: bekannt vor unbekannt, mit Bild vor ohne; sonst nach Anmeldename, Bild und
/// Name.</summary>
function ComparePerson(const ALeft, ARight: TAtlasTrackerUser): Integer;
begin
  Result := Ord(ALeft.Login = '') - Ord(ARight.Login = '');
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Login, ARight.Login);
  end;
  if Result = 0 then
  begin
    Result := Ord(ALeft.Avatar = '') - Ord(ARight.Avatar = '');
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Avatar, ARight.Avatar);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Name, ARight.Name);
  end;
end;

/// <summary>Reihenfolge zweier Fassungen desselben Eintrags nach Zeitraum, Texten, Kommentar und Person: Die vordere
/// gilt. Der frühere Beginn umfasst mehr; danach entscheiden die Texte, damit jedes IDE-Fenster dieselbe wählt. Zeiten
/// als Text, denn die Datei kennt nur Millisekunden.</summary>
function CompareContent(const ALeft, ARight: TAtlasNotifyHistoryEntry): Integer;
begin
  Result := CompareStr(TJsonBuild.IsoTime(ALeft.First), TJsonBuild.IsoTime(ARight.First));
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Title, ARight.Title);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Text, ARight.Text);
  end;
  if Result = 0 then
  begin
    Result := CompareStr(TJsonBuild.IsoTime(ALeft.Anchor), TJsonBuild.IsoTime(ARight.Anchor));
  end;
  if Result = 0 then
  begin
    Result := ComparePerson(ALeft.Person, ARight.Person);
  end;
end;

procedure TAtlasNotifyHistoryEntry.Join(const AOther: TAtlasNotifyHistoryEntry);
begin
  if AOther.Added < Added then
  begin
    Added := AOther.Added;
  end;
  if CompareContent(AOther, Self) < 0 then
  begin
    First := AOther.First;
    Anchor := AOther.Anchor;
    Title := AOther.Title;
    Text := AOther.Text;
    Person := AOther.Person;
  end;
  Read := Read or AOther.Read;
  if Removed or AOther.Removed then
  begin
    Remove;
  end;
end;

function TAtlasNotifyHistoryEntry.SameContent(const AOther: TAtlasNotifyHistoryEntry): Boolean;
begin
  Result := CompareContent(Self, AOther) = 0;
end;

function TAtlasNotifyHistoryEntry.IsOf(const AIssue, AProject: string): Boolean;
begin
  Result := SameText(Issue, AIssue) and SameText(Project, AProject);
end;

function TAtlasNotifyHistoryEntry.Covers(const AChange: TAtlasTrackerChange): Boolean;
const
  // Aus der Datei gelesene Zeiten sind auf Millisekunden gerundet.
  cTolerance = OneMillisecond / 2;
begin
  Result := (Mention = AChange.Mention) and (AChange.Time > First - cTolerance) and
    (AChange.Time < Time + cTolerance);
end;

procedure TAtlasNotifyHistoryEntry.Remove;
begin
  Removed := True;
  Title := '';
  Text := '';
  Person := Default(TAtlasTrackerUser);
end;

{ TAtlasNotifyHistoryConnection }

function TAtlasNotifyHistoryConnection.IndexOf(const AKey: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Entries) do
  begin
    if Entries[mIndex].Key = AKey then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasNotifyHistoryConnection.Take(const AEntry: TAtlasNotifyHistoryEntry);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AEntry.Key);
  if mIndex >= 0 then
  begin
    Entries[mIndex].Join(AEntry);
  end
  else
  begin
    Entries := Entries + [AEntry];
  end;
end;

/// <summary>Neueste zuerst; bei gleicher Zeit nach Schlüssel, damit jeder Stand dieselben Einträge behält.</summary>
function EntryOrder: IComparer<TAtlasNotifyHistoryEntry>;
begin
  Result := TComparer<TAtlasNotifyHistoryEntry>.Construct(
    function(const ALeft, ARight: TAtlasNotifyHistoryEntry): Integer
    begin
      Result := CompareDateTime(ARight.Time, ALeft.Time);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Key, ARight.Key);
      end;
    end);
end;

procedure TAtlasNotifyHistoryConnection.Limit(AOldest: TDateTime);
var
  mKept: TArray<TAtlasNotifyHistoryEntry>;
  mIndex, mCount: Integer;
begin
  mKept := nil;
  SetLength(mKept, Length(Entries));
  mCount := 0;
  for mIndex := 0 to High(Entries) do
  begin
    if CompareDateTime(Entries[mIndex].Added, AOldest) >= 0 then
    begin
      mKept[mCount] := Entries[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(mKept, mCount);
  TArray.Sort<TAtlasNotifyHistoryEntry>(mKept, EntryOrder());
  Entries := Copy(mKept, 0, TAtlasNotifyHistory.cMaxEntries);
end;

function TAtlasNotifyHistoryConnection.TargetOf(const AEntry: TAtlasNotifyHistoryEntry): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(Copy(Id, 1, Pos(cSeparator, Id) - 1), Url, AEntry.Project, '');
end;

{ TAtlasNotifyHistory }

class function TAtlasNotifyHistory.Empty: TAtlasNotifyHistory;
begin
  Result.Connections := nil;
end;

function TAtlasNotifyHistory.Connect(const AId, AUrl: string): Integer;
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
  Result := Length(Connections);
  SetLength(Connections, Result + 1);
  Connections[Result].Id := AId;
  Connections[Result].Url := AUrl;
  Connections[Result].Entries := nil;
end;

function TAtlasNotifyHistory.Find(const AKey: string; out AConnection, AEntry: Integer): Boolean;
var
  mIndex: Integer;
begin
  AConnection := -1;
  AEntry := -1;
  for mIndex := 0 to High(Connections) do
  begin
    AEntry := Connections[mIndex].IndexOf(AKey);
    if AEntry >= 0 then
    begin
      AConnection := mIndex;
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasNotifyHistory.Add(const ATarget: TAtlasTrackerTarget;
  const AEntries: TArray<TAtlasNotifyHistoryEntry>);
var
  mEntry: TAtlasNotifyHistoryEntry;
  mIndex: Integer;
begin
  mIndex := Connect(TAtlasTrackerNotify.ConnectionId(ATarget), ATarget.Url);
  for mEntry in AEntries do
  begin
    Connections[mIndex].Take(mEntry);
  end;
end;

procedure TAtlasNotifyHistory.Merge(const AOther: TAtlasNotifyHistory);
var
  mOther: TAtlasNotifyHistoryConnection;
  mEntry: TAtlasNotifyHistoryEntry;
  mIndex: Integer;
begin
  for mOther in AOther.Connections do
  begin
    mIndex := Connect(mOther.Id, mOther.Url);
    for mEntry in mOther.Entries do
    begin
      Connections[mIndex].Take(mEntry);
    end;
  end;
end;

/// <summary>Frühester Eingang, der zu ANow mit einer Frist von ADays Tagen noch gilt.</summary>
function OldestOf(ANow: TDateTime; ADays: Integer): TDateTime;
begin
  Result := IncDay(ANow, -ADays);
end;

procedure TAtlasNotifyHistory.Limit(ANow: TDateTime; ADays: Integer);
var
  mIndex, mCount: Integer;
begin
  mCount := 0;
  for mIndex := 0 to High(Connections) do
  begin
    Connections[mIndex].Limit(OldestOf(ANow, ADays));
    if Connections[mIndex].Entries <> nil then
    begin
      Connections[mCount] := Connections[mIndex];
      Inc(mCount);
    end;
  end;
  SetLength(Connections, mCount);
end;

function TAtlasNotifyHistory.Expired(ANow: TDateTime; ADays: Integer): Boolean;
var
  mConnection: TAtlasNotifyHistoryConnection;
  mEntry: TAtlasNotifyHistoryEntry;
begin
  Result := False;
  for mConnection in Connections do
  begin
    for mEntry in mConnection.Entries do
    begin
      Result := Result or (CompareDateTime(mEntry.Added, OldestOf(ANow, ADays)) < 0);
    end;
  end;
end;

procedure TAtlasNotifyHistory.MarkRead(const AKeys: TArray<string>);
var
  mKey: string;
  mConnection, mEntry: Integer;
begin
  for mKey in AKeys do
  begin
    if Find(mKey, mConnection, mEntry) then
    begin
      Connections[mConnection].Entries[mEntry].Read := True;
    end;
  end;
end;

procedure TAtlasNotifyHistory.Remove(const AKeys: TArray<string>);
var
  mKey: string;
  mConnection, mEntry: Integer;
begin
  for mKey in AKeys do
  begin
    if Find(mKey, mConnection, mEntry) then
    begin
      Connections[mConnection].Entries[mEntry].Remove;
    end;
  end;
end;

function TAtlasNotifyHistory.EntriesOf(const ATarget: TAtlasTrackerTarget): TArray<TAtlasNotifyHistoryEntry>;
var
  mConnection: TAtlasNotifyHistoryConnection;
  mId: string;
begin
  Result := nil;
  mId := TAtlasTrackerNotify.ConnectionId(ATarget);
  for mConnection in Connections do
  begin
    if SameText(mConnection.Id, mId) then
    begin
      Result := mConnection.Entries;
    end;
  end;
end;

function TAtlasNotifyHistory.UnreadOf(const ATarget: TAtlasTrackerTarget; const AIssue: string): TArray<string>;
var
  mEntry: TAtlasNotifyHistoryEntry;
  mProject: string;
begin
  Result := nil;
  mProject := TAtlasTrackerNotify.UnseenProject(ATarget);
  for mEntry in EntriesOf(ATarget) do
  begin
    if not mEntry.Read and not mEntry.Removed and mEntry.IsOf(AIssue, mProject) then
    begin
      Result := Result + TArray<string>.Create(mEntry.Key);
    end;
  end;
end;

/// <summary>Projekt der Änderung AChange bei ATarget, wie Einträge es führen: GitHub das Repository der Änderung, ohne
/// Angabe das von ATarget; sonst ''.</summary>
function ProjectOf(const ATarget: TAtlasTrackerTarget; const AChange: TAtlasTrackerChange): string;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := ATarget;
  if AChange.Project <> '' then
  begin
    mTarget.Project := AChange.Project;
  end;
  Result := TAtlasTrackerNotify.UnseenProject(mTarget);
end;

function TAtlasNotifyHistory.Missing(const ATarget: TAtlasTrackerTarget;
  const AChanges: TArray<TAtlasTrackerChange>): TArray<TAtlasTrackerChange>;
var
  mEntries: TArray<TAtlasNotifyHistoryEntry>;
  mEntry: TAtlasNotifyHistoryEntry;
  mChange: TAtlasTrackerChange;
  mCount: Integer;
  mProject: string;
  mKnown: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(AChanges));
  mCount := 0;
  mEntries := EntriesOf(ATarget);
  for mChange in AChanges do
  begin
    mProject := ProjectOf(ATarget, mChange);
    mKnown := False;
    for mEntry in mEntries do
    begin
      mKnown := mKnown or (mEntry.IsOf(mChange.Key, mProject) and mEntry.Covers(mChange));
    end;
    if not mKnown then
    begin
      Result[mCount] := mChange;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>AEntry als JSON-Objekt; leere Werte bleiben weg, ebenso der Beginn eines Eintrags mit nur einem
/// Zeitpunkt. Der Aufrufer gibt es frei.</summary>
function EntryJson(const AEntry: TAtlasNotifyHistoryEntry): TJSONObject;
var
  mFrom, mTime: string;
begin
  mFrom := TJsonBuild.IsoTime(AEntry.First);
  mTime := TJsonBuild.IsoTime(AEntry.Time);
  Result := TJSONObject.Create;
  Result.AddPair(cKeyName, AEntry.Key);
  TJsonBuild.AddText(Result, cProjectName, AEntry.Project);
  Result.AddPair(cIssueName, AEntry.Issue);
  TJsonBuild.AddText(Result, cTitleName, AEntry.Title);
  TJsonBuild.AddText(Result, cTextName, AEntry.Text);
  TAtlasTrackerUserJson.Write(Result, cAuthorName, AEntry.Person);
  if mFrom <> mTime then
  begin
    TJsonBuild.AddText(Result, cFromName, mFrom);
  end;
  Result.AddPair(cTimeName, mTime);
  TJsonBuild.AddText(Result, cAnchorName, TJsonBuild.IsoTime(AEntry.Anchor));
  Result.AddPair(cAddedName, TJsonBuild.IsoTime(AEntry.Added));
  Result.AddPair(cReadName, TJSONBool.Create(AEntry.Read));
  TJsonBuild.AddFlag(Result, cRemovedName, AEntry.Removed);
  TJsonBuild.AddFlag(Result, cMentionName, AEntry.Mention);
end;

function TAtlasNotifyHistory.ToJson: string;
var
  mRoot, mObject: TJSONObject;
  mList, mEntries: TJSONArray;
  mConnection: TAtlasNotifyHistoryConnection;
  mEntry: TAtlasNotifyHistoryEntry;
begin
  mRoot := TJSONObject.Create;
  mRoot.AddPair(cVersionName, TJSONNumber.Create(cVersion));
  mList := TJSONArray.Create;
  mRoot.AddPair(cConnectionsName, mList);
  for mConnection in Connections do
  begin
    mObject := TJSONObject.Create;
    mList.AddElement(mObject);
    mObject.AddPair(cIdName, mConnection.Id);
    TJsonBuild.AddText(mObject, cUrlName, mConnection.Url);
    mEntries := TJSONArray.Create;
    mObject.AddPair(cEntriesName, mEntries);
    for mEntry in mConnection.Entries do
    begin
      mEntries.AddElement(EntryJson(mEntry));
    end;
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

/// <summary>Eintrag aus AObject; False ohne Schlüssel, Kennung oder Zeitpunkt.</summary>
function EntryOf(AObject: TJSONObject; out AEntry: TAtlasNotifyHistoryEntry): Boolean;
begin
  AEntry := Default(TAtlasNotifyHistoryEntry);
  AEntry.Key := TJsonRead.Text(AObject, cKeyName);
  AEntry.Issue := TJsonRead.Text(AObject, cIssueName);
  AEntry.Time := TJsonRead.IsoTime(AObject, cTimeName, True);
  Result := (AEntry.Key <> '') and (AEntry.Issue <> '') and (AEntry.Time > 0);
  if not Result then
  begin
    Exit;
  end;
  AEntry.Project := TJsonRead.Text(AObject, cProjectName);
  AEntry.Title := TJsonRead.Text(AObject, cTitleName);
  AEntry.Text := TJsonRead.Text(AObject, cTextName);
  AEntry.Person := TAtlasTrackerUserJson.Read(AObject, cAuthorName);
  AEntry.First := TJsonRead.IsoTime(AObject, cFromName, True);
  if (AEntry.First <= 0) or (AEntry.First > AEntry.Time) then
  begin
    AEntry.First := AEntry.Time;
  end;
  AEntry.Anchor := TJsonRead.IsoTime(AObject, cAnchorName, True);
  AEntry.Added := TJsonRead.IsoTime(AObject, cAddedName, True);
  if AEntry.Added <= 0 then
  begin
    AEntry.Added := AEntry.Time;
  end;
  AEntry.Read := TJsonRead.Flag(AObject, cReadName);
  AEntry.Removed := TJsonRead.Flag(AObject, cRemovedName);
  AEntry.Mention := TJsonRead.Flag(AObject, cMentionName);
end;

class function TAtlasNotifyHistory.FromJson(const AJson: string; out AHistory: TAtlasNotifyHistory): Boolean;
var
  mRoot, mObject, mItem: TJSONObject;
  mEntry: TAtlasNotifyHistoryEntry;
  mId: string;
  mIndex: Integer;
begin
  AHistory := TAtlasNotifyHistory.Empty;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := TJsonRead.Int(mRoot, cVersionName) = cVersion;
    if not Result then
    begin
      Exit;
    end;
    for mObject in TJsonRead.Objects(mRoot, cConnectionsName) do
    begin
      mId := TJsonRead.Text(mObject, cIdName);
      for mItem in TJsonRead.Objects(mObject, cEntriesName) do
      begin
        if (mId <> '') and EntryOf(mItem, mEntry) then
        begin
          mIndex := AHistory.Connect(mId, TJsonRead.Text(mObject, cUrlName));
          AHistory.Connections[mIndex].Take(mEntry);
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
