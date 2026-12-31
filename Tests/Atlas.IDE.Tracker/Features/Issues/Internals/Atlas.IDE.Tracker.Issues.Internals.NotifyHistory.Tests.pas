unit Atlas.IDE.Tracker.Issues.Internals.NotifyHistory.Tests;

// Gespeicherter Verlauf der Meldungen zu meinen Issues (#3743) ohne Platte und Zentrale: Schlüssel, JSON, beschädigte
// Datei, Begrenzen nach Alter und Anzahl, Zusammenführen zweier IDE-Fenster, schon gemeldete Änderungen, die Person.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNotifyHistoryTests = class
  public
    /// <summary>Dieselbe Änderung hat in jedem IDE-Fenster denselben Schlüssel, gleich wie der Server geschrieben ist.
    /// </summary>
    [Test]
    procedure KeyIsStable;
    /// <summary>Gleiche Kennung in zwei Repositories, andere Zeit oder anderer Server: anderer Schlüssel.</summary>
    [Test]
    procedure KeyTellsMessagesApart;
    /// <summary>Ohne Zeitpunkt der Änderung gilt der Eingang; sonst fiele die Meldung gleich wieder heraus.</summary>
    [Test]
    procedure MissingTimeIsArrival;
    /// <summary>Abnahme „Speichern, Lesen“: alle Werte überstehen die Datei.</summary>
    [Test]
    procedure JsonRoundTrip;
    /// <summary>Geleerte Einträge behalten nur, was das andere IDE-Fenster zum Erkennen braucht.</summary>
    [Test]
    procedure RemovedEntryKeepsNoText;
    /// <summary>Fall 4: leere, beschädigte oder fremde Datei ergibt einen leeren Verlauf ohne Ausnahme.</summary>
    [Test]
    procedure DamagedJsonIsEmpty;
    /// <summary>Unbrauchbare und doppelte Einträge fallen weg, die übrigen bleiben.</summary>
    [Test]
    procedure DamagedEntriesAreSkipped;
    /// <summary>Abnahme „Begrenzen“: höchstens 200 je Verbindung, die neuesten.</summary>
    [Test]
    procedure LimitKeepsNewestPerConnection;
    /// <summary>Die Frist zählt ab dem Eingang: Was über ein langes Wochenende geschah, ist am Montag noch da.
    /// </summary>
    [Test]
    procedure AgeCountsFromArrival;
    /// <summary>Fall 2: Beim Zusammenführen geht nichts verloren; gelesen und entfernt gewinnen auf beiden Seiten.
    /// </summary>
    [Test]
    procedure MergeKeepsBothSides;
    /// <summary>Ein entfernter Eintrag kommt nicht wieder, wenn das andere Fenster dieselbe Meldung später empfängt.
    /// </summary>
    [Test]
    procedure RemovedStaysRemoved;
    /// <summary>Zwei IDE-Fenster haben dieselben Änderungen verschieden zusammengefasst: In jeder Reihenfolge gilt
    /// dieselbe Fassung, und zwar die, die mehr umfasst.</summary>
    [Test]
    procedure MergePicksWiderEntry;
    /// <summary>Weggelassen wird nur, was im Zeitraum eines Eintrags desselben Issues liegt, auch eines entfernten;
    /// eine
    /// frühere Änderung hat noch niemand gemeldet.</summary>
    [Test]
    procedure MissingLeavesOutKnownChanges;
    /// <summary>Eine Erwähnung (#2461) steht neben den übrigen Meldungen des Issues, auch zum selben Zeitpunkt: eigener
    /// Schlüssel, und keine deckt die andere ab.</summary>
    [Test]
    procedure MentionStandsApart;
    /// <summary>Ungelesenes zu einem Issue: GitHub nur in diesem Repository, YouTrack in jedem Projekt.</summary>
    [Test]
    procedure UnreadPerIssue;
    /// <summary>Nach dem Neustart führt „Öffnen“ zur vollen Adresse samt Pfad, nicht nur zum Rechner.</summary>
    [Test]
    procedure TargetKeepsAddress;
    /// <summary>Wer die Meldung ausgelöst hat, übersteht die Datei; eine Datei ohne die Angabe wird gelesen wie zuvor.
    /// </summary>
    [Test]
    procedure PersonSurvivesFile;
    /// <summary>Eine Bildadresse ohne https aus einer veränderten Datei entfällt, die Person bleibt.</summary>
    [Test]
    procedure PersonTakesOnlyHttps;
    /// <summary>Entfernen löscht auch die Person.</summary>
    [Test]
    procedure RemovedEntryKeepsNoPerson;
    /// <summary>Kennt nur eine von zwei gleichen Fassungen die Person, gilt diese, in jeder Reihenfolge.</summary>
    [Test]
    procedure MergeKeepsPerson;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.NotifyHistory;

const
  cDays = 30;

/// <summary>Fester Zeitpunkt der Tests (UTC).</summary>
function Noon: TDateTime;
begin
  Result := EncodeDateTime(2026, 12, 22, 12, 0, 0, 0);
end;

/// <summary>YouTrack mit Pfad in der Adresse.</summary>
function YouTrack: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://Firma.example/youtrack', 'ATL', '');
end;

/// <summary>Repository AProject bei GitHub.</summary>
function GitHub(const AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', AProject, '');
end;

/// <summary>Meldung zu AIssue bei ATarget, AMinutes vor Noon geschehen und dann eingegangen.</summary>
function Entry(const ATarget: TAtlasTrackerTarget; const AIssue: string; AMinutes: Integer): TAtlasNotifyHistoryEntry;
var
  mNotice: TAtlasTrackerNotice;
begin
  mNotice := Default(TAtlasTrackerNotice);
  mNotice.Key := AIssue;
  mNotice.Title := 'Titel ' + AIssue;
  mNotice.Time := IncMinute(Noon, -AMinutes);
  Result := TAtlasNotifyHistoryEntry.Create(ATarget, mNotice, mNotice.Time);
  Result.Title := AIssue + ' geändert';
end;

/// <summary>Meldung ATL-1 vor fünf Minuten von Anna mit dem Bild AAvatar.</summary>
function EntryOfAnna(const AAvatar: string): TAtlasNotifyHistoryEntry;
begin
  Result := Entry(YouTrack, 'ATL-1', 5);
  Result.Person := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  Result.Person.Avatar := AAvatar;
end;

/// <summary>Verlauf mit den Einträgen AEntries bei ATarget.</summary>
function HistoryOf(const ATarget: TAtlasTrackerTarget;
  const AEntries: TArray<TAtlasNotifyHistoryEntry>): TAtlasNotifyHistory;
begin
  Result := TAtlasNotifyHistory.Empty;
  Result.Add(ATarget, AEntries);
end;

/// <summary>Kennungen der Einträge einer Verbindung mit Komma: + gelesen, - entfernt.</summary>
function Listing(const AHistory: TAtlasNotifyHistory; AConnection: Integer): string;
var
  mEntry: TAtlasNotifyHistoryEntry;
begin
  Result := '';
  for mEntry in AHistory.Connections[AConnection].Entries do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mEntry.Issue;
    if mEntry.Read then
    begin
      Result := Result + '+';
    end;
    if mEntry.Removed then
    begin
      Result := Result + '-';
    end;
  end;
end;

{ TAtlasNotifyHistoryTests }

procedure TAtlasNotifyHistoryTests.KeyIsStable;
var
  mOther: TAtlasTrackerTarget;
begin
  mOther := TAtlasTrackerTarget.Create('YouTrack', 'https://FIRMA.example/youtrack', 'WEB', 'for: me');
  Assert.AreEqual(Entry(YouTrack, 'ATL-1', 5).Key, Entry(mOther, 'ATL-1', 5).Key);
  Assert.AreEqual('youtrack|https://firma.example||atl-1|2026-12-22T11:55:00.000Z', Entry(YouTrack, 'ATL-1', 5).Key,
    'Form des Schlüssels: Ein neues Atlas muss die Einträge des alten wiedererkennen');
end;

procedure TAtlasNotifyHistoryTests.KeyTellsMessagesApart;
var
  mKey: string;
begin
  mKey := Entry(GitHub('firma/a'), '#12', 5).Key;
  Assert.AreNotEqual(mKey, Entry(GitHub('firma/b'), '#12', 5).Key, 'anderes Repository');
  Assert.AreNotEqual(mKey, Entry(GitHub('firma/a'), '#12', 6).Key, 'andere Zeit');
  Assert.AreNotEqual(mKey, Entry(GitHub('firma/a'), '#13', 5).Key, 'anderes Issue');
  Assert.AreNotEqual(mKey, Entry(YouTrack, '#12', 5).Key, 'anderer Tracker');
end;

procedure TAtlasNotifyHistoryTests.MissingTimeIsArrival;
var
  mNotice: TAtlasTrackerNotice;
  mEntry: TAtlasNotifyHistoryEntry;
begin
  mNotice := Default(TAtlasTrackerNotice);
  mNotice.Key := 'ATL-1';
  mEntry := TAtlasNotifyHistoryEntry.Create(YouTrack, mNotice, Noon);
  Assert.AreEqual(Double(Noon), Double(mEntry.Time), 1E-9);
  Assert.AreEqual(Double(Noon), Double(mEntry.Added), 1E-9);
end;

procedure TAtlasNotifyHistoryTests.JsonRoundTrip;
var
  mHistory, mRead: TAtlasNotifyHistory;
  mEntry, mLoaded: TAtlasNotifyHistoryEntry;
begin
  mEntry := Entry(GitHub('firma/a'), '#12', 90);
  mEntry.Title := '#12: neuer Kommentar von Jörg';
  mEntry.Text := 'Größe prüfen · „So \ nicht "gut"“';
  mEntry.First := IncMinute(Noon, -95);
  mEntry.Anchor := IncMinute(Noon, -91);
  mEntry.Added := IncMinute(Noon, -3);
  mEntry.Read := True;
  mHistory := HistoryOf(GitHub('firma/a'), [mEntry]);
  mHistory.Add(YouTrack, [Entry(YouTrack, 'ATL-7', 10)]);

  Assert.IsTrue(TAtlasNotifyHistory.FromJson(mHistory.ToJson, mRead));

  Assert.AreEqual(2, Integer(Length(mRead.Connections)));
  Assert.AreEqual('github|https://github.com', mRead.Connections[0].Id);
  mLoaded := mRead.Connections[0].Entries[0];
  Assert.AreEqual(mEntry.Key, mLoaded.Key);
  Assert.AreEqual('firma/a', mLoaded.Project);
  Assert.AreEqual('#12', mLoaded.Issue);
  Assert.AreEqual(mEntry.Title, mLoaded.Title);
  Assert.AreEqual(mEntry.Text, mLoaded.Text);
  Assert.AreEqual(Double(mEntry.Time), Double(mLoaded.Time), 1E-7);
  Assert.AreEqual(Double(mEntry.First), Double(mLoaded.First), 1E-7);
  Assert.AreEqual(Double(mEntry.Anchor), Double(mLoaded.Anchor), 1E-7);
  Assert.AreEqual(Double(mEntry.Added), Double(mLoaded.Added), 1E-7);
  Assert.IsTrue(mLoaded.Read);
  Assert.IsFalse(mLoaded.Removed);
  mLoaded := mRead.Connections[1].Entries[0];
  Assert.AreEqual('', mLoaded.Project);
  Assert.AreEqual(Double(0), Double(mLoaded.Anchor), 'ohne Kommentar kein Anker');
  Assert.AreEqual(Double(mLoaded.Time), Double(mLoaded.First), 'eine Änderung: ein Zeitpunkt');
  Assert.IsFalse(mLoaded.Read);
  Assert.AreEqual(mHistory.ToJson, mRead.ToJson, 'unverändert gelesen ergibt denselben Text: kein Schreiben nötig');
end;

procedure TAtlasNotifyHistoryTests.RemovedEntryKeepsNoText;
var
  mHistory, mRead: TAtlasNotifyHistory;
  mEntry: TAtlasNotifyHistoryEntry;
begin
  mEntry := Entry(YouTrack, 'ATL-1', 5);
  mEntry.Title := 'geheim';
  mEntry.Text := 'vertraulich';
  mHistory := HistoryOf(YouTrack, [mEntry]);
  mHistory.Remove([mEntry.Key]);

  Assert.IsFalse(mHistory.ToJson.Contains('vertraulich'));
  Assert.IsFalse(mHistory.ToJson.Contains('geheim'));
  Assert.IsTrue(TAtlasNotifyHistory.FromJson(mHistory.ToJson, mRead));
  Assert.AreEqual('ATL-1-', Listing(mRead, 0));
end;

procedure TAtlasNotifyHistoryTests.DamagedJsonIsEmpty;
const
  cBroken: array[0..6] of string = ('', 'kaputt', '[]', '{"version":1', '{"connections":[]}', '{"version":2,"connections":'
    + '[{"id":"youtrack|https://x"}]}', '{"version":"eins"}');
var
  mText: string;
  mRead: TAtlasNotifyHistory;
begin
  for mText in cBroken do
  begin
    Assert.IsFalse(TAtlasNotifyHistory.FromJson(mText, mRead), mText);
    Assert.AreEqual(0, Integer(Length(mRead.Connections)), mText);
  end;
end;

procedure TAtlasNotifyHistoryTests.DamagedEntriesAreSkipped;
const
  cText = '{"version":1,"connections":[7,{"id":"","entries":[]},{"id":"ohne"},{"id":"youtrack|https://x","entries":"?"},'
    + '{"id":"github|https://github.com","entries":[null,{"key":"a"},{"key":"b","issue":"#2","time":"gestern"},'
    + '{"issue":"#3","time":"2026-12-22T10:00:00.000Z"},'
    + '{"key":"d","issue":"#4","title":5,"time":"2026-12-22T10:00:00.000Z","read":"ja"},'
    + '{"key":"d","issue":"#4","time":"2026-12-22T10:00:00.000Z","read":true}]}]}';
var
  mRead: TAtlasNotifyHistory;
  mEntry: TAtlasNotifyHistoryEntry;
begin
  Assert.IsTrue(TAtlasNotifyHistory.FromJson(cText, mRead));
  Assert.AreEqual(1, Integer(Length(mRead.Connections)), 'nur Verbindungen mit Einträgen');
  Assert.AreEqual('#4+', Listing(mRead, 0));
  mEntry := mRead.Connections[0].Entries[0];
  Assert.AreEqual(Double(mEntry.Time), Double(mEntry.Added), 1E-9, 'ohne Eingang zählt der Zeitpunkt');
end;

procedure TAtlasNotifyHistoryTests.LimitKeepsNewestPerConnection;
var
  mHistory: TAtlasNotifyHistory;
  mIndex: Integer;
begin
  mHistory := HistoryOf(GitHub('firma/a'), [Entry(GitHub('firma/a'), '#1', 5000)]);
  for mIndex := 1 to TAtlasNotifyHistory.cMaxEntries + 5 do
  begin
    mHistory.Add(YouTrack, [Entry(YouTrack, 'ATL-' + IntToStr(mIndex), mIndex)]);
  end;

  mHistory.Limit(Noon, cDays);

  Assert.AreEqual('#1', Listing(mHistory, 0), 'jede Verbindung für sich');
  Assert.AreEqual(TAtlasNotifyHistory.cMaxEntries, Integer(Length(mHistory.Connections[1].Entries)));
  Assert.AreEqual('ATL-1', mHistory.Connections[1].Entries[0].Issue, 'neueste zuerst');
  Assert.AreEqual('ATL-200', mHistory.Connections[1].Entries[TAtlasNotifyHistory.cMaxEntries - 1].Issue);
end;

procedure TAtlasNotifyHistoryTests.AgeCountsFromArrival;
var
  mHistory: TAtlasNotifyHistory;
  mOld, mLate: TAtlasNotifyHistoryEntry;
begin
  mOld := Entry(YouTrack, 'ATL-1', 2 * MinsPerDay);
  mLate := Entry(YouTrack, 'ATL-2', 3 * MinsPerDay);
  mLate.Added := IncHour(Noon, -1);
  mHistory := HistoryOf(YouTrack, [mOld, mLate]);

  Assert.IsFalse(mHistory.Expired(Noon, 2), 'genau zwei Tage sind noch in der Frist');
  Assert.IsTrue(mHistory.Expired(IncMinute(Noon, 1), 2));
  mHistory.Limit(Noon, 1);
  Assert.AreEqual('ATL-2', Listing(mHistory, 0));
  Assert.IsFalse(mHistory.Expired(Noon, 1));
  mHistory.Limit(IncDay(Noon, 1), 1);
  Assert.AreEqual(0, Integer(Length(mHistory.Connections)), 'eine Verbindung ohne Einträge entfällt');
end;

procedure TAtlasNotifyHistoryTests.MergeKeepsBothSides;
var
  mMine, mOther: TAtlasNotifyHistory;
  mShared, mEarlier: TAtlasNotifyHistoryEntry;
begin
  mShared := Entry(YouTrack, 'ATL-1', 10);
  mEarlier := mShared;
  mEarlier.Added := IncMinute(mShared.Added, -2);
  mMine := HistoryOf(YouTrack, [mShared, Entry(YouTrack, 'ATL-2', 20), Entry(YouTrack, 'ATL-3', 30)]);
  mOther := HistoryOf(YouTrack, [mEarlier, Entry(YouTrack, 'ATL-2', 20), Entry(YouTrack, 'ATL-4', 25)]);
  mOther.Add(GitHub('firma/a'), [Entry(GitHub('firma/a'), '#5', 5)]);
  mMine.MarkRead([mShared.Key]);
  mOther.MarkRead([Entry(YouTrack, 'ATL-2', 20).Key]);

  mMine.Merge(mOther);
  mMine.Limit(Noon, cDays);

  Assert.AreEqual('ATL-1+,ATL-2+,ATL-4,ATL-3', Listing(mMine, 0));
  Assert.AreEqual('#5', Listing(mMine, 1), 'eine Verbindung, die nur das andere Fenster kennt');
  Assert.AreEqual(Double(mEarlier.Added), Double(mMine.Connections[0].Entries[0].Added), 1E-9,
    'der frühere Eingang zählt');
end;

procedure TAtlasNotifyHistoryTests.RemovedStaysRemoved;
var
  mMine, mOther: TAtlasNotifyHistory;
  mEntry: TAtlasNotifyHistoryEntry;
begin
  mEntry := Entry(YouTrack, 'ATL-1', 10);
  mMine := HistoryOf(YouTrack, [mEntry]);
  mOther := HistoryOf(YouTrack, [mEntry]);
  mOther.Remove([mEntry.Key]);

  mMine.Merge(mOther);
  Assert.AreEqual('ATL-1-', Listing(mMine, 0), 'im anderen Fenster geleert');
  Assert.AreEqual('', mMine.Connections[0].Entries[0].Title);

  mOther.Merge(HistoryOf(YouTrack, [mEntry]));
  Assert.AreEqual('ATL-1-', Listing(mOther, 0), 'das andere Fenster kannte sie noch');

  mOther.Add(YouTrack, [mEntry]);
  Assert.AreEqual('ATL-1-', Listing(mOther, 0), 'erneut empfangen');
end;

procedure TAtlasNotifyHistoryTests.MergePicksWiderEntry;
var
  mWide, mNarrow: TAtlasNotifyHistoryEntry;
  mMine, mOther, mAgain: TAtlasNotifyHistory;
begin
  mNarrow := Entry(YouTrack, 'ATL-1', 10);
  mNarrow.Title := 'ein Kommentar';
  mNarrow.Anchor := mNarrow.Time;
  mWide := mNarrow;
  mWide.First := IncMinute(mWide.Time, -8);
  mWide.Anchor := mWide.First;
  mWide.Added := IncMinute(mWide.Added, 5);
  mWide.Title := 'zwei Kommentare';
  mMine := HistoryOf(YouTrack, [mNarrow]);
  mOther := HistoryOf(YouTrack, [mWide]);

  mMine.Merge(mOther);
  mOther.Merge(HistoryOf(YouTrack, [mNarrow]));

  Assert.AreEqual('zwei Kommentare', mMine.Connections[0].Entries[0].Title);
  Assert.AreEqual(mMine.ToJson, mOther.ToJson, 'beide Fenster schreiben dasselbe');
  Assert.AreEqual(Double(mWide.Anchor), Double(mMine.Connections[0].Entries[0].Anchor), 1E-9);
  Assert.AreEqual(Double(mNarrow.Added), Double(mMine.Connections[0].Entries[0].Added), 1E-9, 'der frühere Eingang');

  // Gleicher Zeitraum, andere Texte (etwa eine andere Sprache): ebenfalls in jeder Reihenfolge gleich.
  mNarrow := mWide;
  mNarrow.Text := 'two comments';
  mAgain := HistoryOf(YouTrack, [mNarrow]);
  mAgain.Merge(HistoryOf(YouTrack, [mWide]));
  mOther := HistoryOf(YouTrack, [mWide]);
  mOther.Merge(HistoryOf(YouTrack, [mNarrow]));
  Assert.AreEqual(mAgain.ToJson, mOther.ToJson);

  mOther.Remove([mWide.Key]);
  mOther.Merge(mMine);
  Assert.AreEqual('ATL-1-', Listing(mOther, 0));
  Assert.AreEqual('', mOther.Connections[0].Entries[0].Title, 'entfernt bleibt ohne Text');
end;

procedure TAtlasNotifyHistoryTests.MissingLeavesOutKnownChanges;
var
  mHistory, mRead: TAtlasNotifyHistory;
  mKnown: TAtlasNotifyHistoryEntry;

  /// <summary>Kommentar zu AIssue in AProject, AMinutes vor Noon.</summary>
  function Change(const AIssue, AProject: string; AMinutes: Integer): TAtlasTrackerChange;
  begin
    Result := TAtlasTrackerChange.Create(AIssue, TAtlasTrackerChangeKind.Comment, 'jana', IncMinute(Noon, -AMinutes));
    Result.Project := AProject;
  end;

  /// <summary>Minuten vor Noon der Änderungen, die mRead noch fehlen, mit Komma.</summary>
  function MissingOf(const AChanges: TArray<TAtlasTrackerChange>): string;
  var
    mChange: TAtlasTrackerChange;
  begin
    Result := '';
    for mChange in mRead.Missing(GitHub('firma/a'), AChanges) do
    begin
      Result := Result + ',' + IntToStr(Round((Noon - mChange.Time) * MinsPerDay));
    end;
    Result := Result.TrimLeft([',']);
  end;

begin
  mKnown := Entry(GitHub('firma/a'), '#1', 10);
  mKnown.First := IncMinute(Noon, -20);
  mHistory := HistoryOf(GitHub('firma/a'), [mKnown, Entry(GitHub('firma/a'), '#2', 7)]);
  mHistory.Remove([Entry(GitHub('firma/a'), '#2', 7).Key]);
  // Wie aus der Datei eines anderen Fensters.
  Assert.IsTrue(TAtlasNotifyHistory.FromJson(mHistory.ToJson, mRead));

  Assert.AreEqual('21,9', MissingOf([Change('#1', 'firma/a', 21), Change('#1', 'firma/a', 20),
    Change('#1', 'Firma/A', 15), Change('#1', '', 10), Change('#1', 'firma/a', 9)]));
  Assert.AreEqual('15', MissingOf([Change('#1', 'firma/b', 15)]), 'anderes Repository');
  Assert.AreEqual('15', MissingOf([Change('#3', 'firma/a', 15)]), 'anderes Issue');
  Assert.AreEqual('', MissingOf([Change('#2', 'firma/a', 7)]), 'geleert: nicht noch einmal melden');
  Assert.AreEqual(1, Integer(Length(mRead.Missing(YouTrack, [Change('#1', 'firma/a', 15)]))), 'anderer Tracker');
  Assert.AreEqual(0, Integer(Length(mRead.Missing(GitHub('firma/a'), nil))));
end;

procedure TAtlasNotifyHistoryTests.MentionStandsApart;
var
  mNotice: TAtlasTrackerNotice;
  mMention, mOther: TAtlasNotifyHistoryEntry;
  mComment, mCall: TAtlasTrackerChange;
  mHistory: TAtlasNotifyHistory;

  /// <summary>AHistory nach dem Weg durch die Datei.</summary>
  function Stored(const AHistory: TAtlasNotifyHistory): TAtlasNotifyHistory;
  begin
    Assert.IsTrue(TAtlasNotifyHistory.FromJson(AHistory.ToJson, Result));
  end;

begin
  mNotice := Default(TAtlasTrackerNotice);
  mNotice.Key := 'ATL-1';
  mNotice.Time := Noon;
  mOther := TAtlasNotifyHistoryEntry.Create(YouTrack, mNotice, Noon);
  mNotice.Mention := True;
  mMention := TAtlasNotifyHistoryEntry.Create(YouTrack, mNotice, Noon);
  mComment := TAtlasTrackerChange.Create('ATL-1', TAtlasTrackerChangeKind.Comment, 'jana', Noon);
  mCall := mComment;
  mCall.Mention := True;

  Assert.AreNotEqual(mOther.Key, mMention.Key);
  mHistory := Stored(HistoryOf(YouTrack, [mOther, mMention]));
  Assert.AreEqual(2, Integer(Length(mHistory.Connections[0].Entries)));

  mHistory := Stored(HistoryOf(YouTrack, [mOther]));
  Assert.AreEqual(0, Integer(Length(mHistory.Missing(YouTrack, [mComment]))));
  Assert.AreEqual(1, Integer(Length(mHistory.Missing(YouTrack, [mCall]))), 'Erwähnung neben dem Kommentar');
  mHistory := Stored(HistoryOf(YouTrack, [mMention]));
  Assert.AreEqual(1, Integer(Length(mHistory.Missing(YouTrack, [mComment]))), 'Kommentar neben der Erwähnung');
  Assert.AreEqual(0, Integer(Length(mHistory.Missing(YouTrack, [mCall]))));
end;

procedure TAtlasNotifyHistoryTests.UnreadPerIssue;
var
  mHistory: TAtlasNotifyHistory;
  mRead: TAtlasNotifyHistoryEntry;
begin
  mRead := Entry(GitHub('firma/a'), '#12', 9);
  mRead.Read := True;
  mHistory := HistoryOf(GitHub('firma/a'), [Entry(GitHub('firma/a'), '#12', 5), mRead,
    Entry(GitHub('firma/b'), '#12', 6), Entry(GitHub('firma/a'), '#13', 7)]);
  mHistory.Add(YouTrack, [Entry(YouTrack, 'ATL-1', 1), Entry(YouTrack, 'ATL-1', 2)]);

  Assert.AreEqual(Entry(GitHub('firma/a'), '#12', 5).Key, string.Join(',',
    mHistory.UnreadOf(GitHub('Firma/A'), '#12')));
  Assert.AreEqual(2, Integer(Length(mHistory.UnreadOf(TAtlasTrackerTarget.Create('youtrack',
    'https://firma.example/youtrack', 'WEB', ''), 'atl-1'))));
  Assert.AreEqual(0, Integer(Length(mHistory.UnreadOf(YouTrack, 'ATL-2'))));
end;

procedure TAtlasNotifyHistoryTests.TargetKeepsAddress;
var
  mHistory, mRead: TAtlasNotifyHistory;
  mTarget: TAtlasTrackerTarget;
begin
  mHistory := HistoryOf(YouTrack, [Entry(YouTrack, 'ATL-1', 5)]);
  mHistory.Add(GitHub('firma/a'), [Entry(GitHub('firma/b'), '#12', 5)]);
  Assert.IsTrue(TAtlasNotifyHistory.FromJson(mHistory.ToJson, mRead));

  mTarget := mRead.Connections[0].TargetOf(mRead.Connections[0].Entries[0]);
  Assert.AreEqual('youtrack', mTarget.Provider);
  Assert.AreEqual('https://Firma.example/youtrack', mTarget.Url, 'mit Pfad und Schreibweise');
  Assert.AreEqual('', mTarget.Project, 'steckt in der Kennung');
  mTarget := mRead.Connections[1].TargetOf(mRead.Connections[1].Entries[0]);
  Assert.AreEqual('github', mTarget.Provider);
  Assert.AreEqual('firma/b', mTarget.Project, 'Repository der Meldung');
end;

procedure TAtlasNotifyHistoryTests.PersonSurvivesFile;
const
  cAvatar = 'https://firma.example/hub/anna?s=48';
var
  mHistory, mRead: TAtlasNotifyHistory;
  mPerson: TAtlasTrackerUser;
begin
  mHistory := HistoryOf(YouTrack, [EntryOfAnna(cAvatar)]);
  Assert.IsTrue(TAtlasNotifyHistory.FromJson(mHistory.ToJson, mRead));
  mPerson := mRead.Connections[0].Entries[0].Person;
  Assert.AreEqual('anna', mPerson.Login);
  Assert.AreEqual('Anna Berger', mPerson.Name);
  Assert.AreEqual(cAvatar, mPerson.Avatar);
  Assert.IsTrue(mRead.Connections[0].Entries[0].SameContent(mHistory.Connections[0].Entries[0]));
  Assert.AreEqual(mHistory.ToJson, mRead.ToJson);
  mHistory := HistoryOf(YouTrack, [Entry(YouTrack, 'ATL-1', 5)]);
  Assert.IsFalse(mHistory.ToJson.Contains('author'), 'ohne Person kein Feld');
  Assert.IsTrue(TAtlasNotifyHistory.FromJson(mHistory.ToJson, mRead), 'Datei von früher');
  Assert.AreEqual('', mRead.Connections[0].Entries[0].Person.Login);
  Assert.AreEqual('ATL-1 geändert', mRead.Connections[0].Entries[0].Title);
end;

procedure TAtlasNotifyHistoryTests.PersonTakesOnlyHttps;
var
  mRead: TAtlasNotifyHistory;
begin
  Assert.IsTrue(TAtlasNotifyHistory.FromJson(
    HistoryOf(YouTrack, [EntryOfAnna('http://firma.example/hub/anna')]).ToJson, mRead));
  Assert.AreEqual('anna', mRead.Connections[0].Entries[0].Person.Login);
  Assert.AreEqual('', mRead.Connections[0].Entries[0].Person.Avatar);
end;

procedure TAtlasNotifyHistoryTests.RemovedEntryKeepsNoPerson;
var
  mHistory: TAtlasNotifyHistory;
  mEntry: TAtlasNotifyHistoryEntry;
begin
  mEntry := EntryOfAnna('https://firma.example/hub/anna');
  mHistory := HistoryOf(YouTrack, [mEntry]);
  mHistory.Remove([mEntry.Key]);
  Assert.IsFalse(mHistory.ToJson.Contains('anna'));
  // Das andere Fenster kennt sie noch; entfernt gewinnt.
  mHistory.Merge(HistoryOf(YouTrack, [mEntry]));
  Assert.IsFalse(mHistory.ToJson.Contains('anna'), 'nach dem Zusammenführen');
end;

procedure TAtlasNotifyHistoryTests.MergeKeepsPerson;
var
  mFirst, mSecond: TAtlasNotifyHistory;
begin
  mFirst := HistoryOf(YouTrack, [Entry(YouTrack, 'ATL-1', 5)]);
  mSecond := HistoryOf(YouTrack, [EntryOfAnna('')]);
  Assert.IsFalse(mFirst.Connections[0].Entries[0].SameContent(mSecond.Connections[0].Entries[0]),
    'die Zentrale zeigt den Unterschied');
  mFirst.Merge(mSecond);
  Assert.AreEqual('anna', mFirst.Connections[0].Entries[0].Person.Login);
  mSecond.Merge(HistoryOf(YouTrack, [Entry(YouTrack, 'ATL-1', 5)]));
  Assert.AreEqual(mFirst.ToJson, mSecond.ToJson, 'andere Reihenfolge');
  mSecond.Merge(HistoryOf(YouTrack, [EntryOfAnna('https://firma.example/hub/anna')]));
  mFirst := HistoryOf(YouTrack, [EntryOfAnna('https://firma.example/hub/anna')]);
  mFirst.Merge(HistoryOf(YouTrack, [EntryOfAnna('')]));
  Assert.AreEqual('https://firma.example/hub/anna', mFirst.Connections[0].Entries[0].Person.Avatar);
  Assert.AreEqual(mFirst.ToJson, mSecond.ToJson, 'mit Bild vor ohne Bild');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNotifyHistoryTests);

end.
