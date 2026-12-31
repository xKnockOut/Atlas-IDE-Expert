unit Atlas.IDE.Tracker.Issues.Internals.IdeNotifyHistory.Tests;

// Gespeicherter Verlauf der Meldungen zu meinen Issues (#3743) mit Datei und Benachrichtigungszentrale: Neustart,
// Gelesen und Geleert, zwei IDE-Fenster (auch ohne eigene Änderung), ausgeschaltete Zentrale, Frist, gestörtes
// Speichern und das Bild der Person.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Internals.NotifyHistory,
  Atlas.IDE.Tracker.Issues.Internals.IdeNotifyHistory,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles;

type
  /// <summary>Echter Dateizugriff, der sein Lesen zählt und sich dabei stören lässt.</summary>
  TNotifyHistoryFiles = class(TAtlasTrackerLocalFiles, IAtlasTrackerFiles)
  public
    /// <summary>ReadText misslingt, als hielte ein anderes Programm die Datei.</summary>
    Unreadable: Boolean;
    /// <summary>Aufrufe von ReadText.</summary>
    Reads: Integer;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueNotifyHistoryTests = class
  private
    /// <summary>Ordner von notify-history.json.</summary>
    FFolder: string;
    /// <summary>Jetzt (UTC).</summary>
    FNow: TDateTime;
    /// <summary>Dateizugriff des Moduls.</summary>
    FFiles: TNotifyHistoryFiles;
    /// <summary>Hält FFiles.</summary>
    FFilesRef: IAtlasTrackerFiles;
    /// <summary>Zentrale des Plugins, eingeschaltet.</summary>
    FCenter: IAtlasNotificationCenter;
    /// <summary>Prüfling mit 30 Tagen Frist.</summary>
    FHistory: TAtlasIdeIssueNotifyHistory;
    /// <summary>Was „Öffnen“ geöffnet hat, je Aufruf „Adresse Kennung Minuten seit dem Kommentar“.</summary>
    FOpened: TArray<string>;
    /// <summary>Personen, nach deren Bild der Verlauf gefragt hat; ohne Person '-'.</summary>
    FAsked: TArray<string>;
    /// <summary>Personenbilder ausgeschaltet.</summary>
    FPicturesOff: Boolean;
    /// <summary>Bild zu APerson für den Verlauf; nil ohne Person und mit FPicturesOff.</summary>
    function PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
    /// <summary>Neuer Verlauf über FFolder mit der Uhr FNow, gestartet und mit ADays eingeschaltet.</summary>
    function NewHistory(ADays: Integer): TAtlasIdeIssueNotifyHistory;
    /// <summary>IDE neu starten: Verlauf anhalten und neu anlegen.</summary>
    procedure Restart(ADays: Integer);
    /// <summary>Meldung zu AIssue in firma/a, AMinutes vor FNow.</summary>
    function Entry(const AIssue: string; AMinutes: Integer): TAtlasNotifyHistoryEntry;
    /// <summary>Meldungen aufnehmen; Ergebnis: Verhalten der Quelle.</summary>
    function Add(const AEntries: TArray<TAtlasNotifyHistoryEntry>): TAtlasNotificationMode;
    /// <summary>Titel der Liste von oben mit Komma, gelesene mit +.</summary>
    function Shown: string;
    /// <summary>Dasselbe aus der Datei; „-“ ohne lesbare Datei, entfernte Einträge in Klammern.</summary>
    function Stored: string;
    /// <summary>Kennung des Eintrags mit dem Titel ATitle in der Zentrale.</summary>
    function IdOf(const ATitle: string): Integer;
    /// <summary>Datei mit AHistory überschreiben, wie es ein zweites IDE-Fenster eine Minute später tut.</summary>
    procedure WriteByOther(const AHistory: TAtlasNotifyHistory);
    /// <summary>Inhalt der Datei.</summary>
    function ReadStored: TAtlasNotifyHistory;
    /// <summary>Voller Name der Datei.</summary>
    function FileName: string;
  public
    /// <summary>Leerer Ordner, eingeschaltete Zentrale, gestarteter Verlauf.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Verlauf, Zentrale und Ordner freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Abnahme: Nach dem Neustart ist der Verlauf noch da, mit Zeit und Gelesen-Stand; nichts doppelt.
    /// </summary>
    [Test]
    procedure SurvivesRestart;
    /// <summary>Nach dem Abmelden zeigt die Zentrale nichts mehr aus dem Modul (Regel 3).</summary>
    [Test]
    procedure StopLeavesNothingInCenter;
    /// <summary>Fall 1: Ein entladenes Modul ließ seine Einträge ohne Aktionen stehen; das neue zeigt nur, was
    /// gespeichert ist, und nichts doppelt.</summary>
    [Test]
    procedure ReplacesLeftoversOfUnloadedModule;
    /// <summary>Abnahme: „Öffnen“ markiert als gelesen und entfernt nicht.</summary>
    [Test]
    procedure OpenMarksReadAndKeeps;
    /// <summary>„Öffnen“ einer Erwähnung (#2461) verlangt den Kommentar genau, auch nach einem Neustart.</summary>
    [Test]
    procedure MentionOpensExactly;
    /// <summary>„Liste leeren“ gilt auch nach dem Neustart.</summary>
    [Test]
    procedure ClearedStaysAway;
    /// <summary>Anderswo geöffnet: alle Meldungen zu diesem Issue gelten als gelesen, die anderen nicht.</summary>
    [Test]
    procedure SeenMarksIssueRead;
    /// <summary>Fall 2: Zwei IDE-Fenster speichern nacheinander.</summary>
    [Test]
    procedure TwoWindowsKeepEverything;
    /// <summary>Was das andere IDE-Fenster empfing, las oder leerte, zeigt der nächste Takt auch ohne eigene Änderung;
    /// eine unveränderte Datei liest er nicht.</summary>
    [Test]
    procedure TickShowsOtherWindow;
    /// <summary>Gilt im anderen IDE-Fenster noch eine längere Frist, schreiben beide die Datei nicht im Takt
    /// gegeneinander um.</summary>
    [Test]
    procedure OtherPeriodIsNotOverwrittenByTick;
    /// <summary>Hier geöffnet, was erst das andere IDE-Fenster gespeichert hat: Es gilt als gelesen.</summary>
    [Test]
    procedure SeenKnowsOtherWindow;
    /// <summary>Haben beide IDE-Fenster denselben Eintrag verschieden zusammengefasst, zeigen sie danach dasselbe.
    /// </summary>
    [Test]
    procedure SameEntryReadsAlikeInBothWindows;
    /// <summary>Das andere IDE-Fenster hat den Verlauf ausgeschaltet und die Datei gelöscht: Der Altbestand kommt nicht
    /// zurück, auch nicht mit der nächsten Meldung.</summary>
    [Test]
    procedure HistoryDeletedByOtherStaysAway;
    /// <summary>Fall 3: Quelle auf „aus“ oder Zentrale aus: gespeichert wird trotzdem, nach dem Einschalten erscheint
    /// alles.</summary>
    [Test]
    procedure OffSavesAndShowsLater;
    /// <summary>Fall 4: Ohne Datei entsteht keine; eine beschädigte stört nicht und wird ersetzt.</summary>
    [Test]
    procedure MissingAndDamagedFile;
    /// <summary>Eine nur gerade nicht lesbare Datei wird nie überschrieben; der Takt holt es nach.</summary>
    [Test]
    procedure UnreadableFileIsKept;
    /// <summary>Hält ein anderes Fenster die Sperre, bleibt die Änderung und wird nachgeholt.</summary>
    [Test]
    procedure LockedFileIsRetried;
    /// <summary>Abnahme: Alte Einträge fallen nach der Frist weg, auch in einer laufenden Sitzung.</summary>
    [Test]
    procedure TickDropsExpired;
    /// <summary>Eine kürzere Frist wirkt sofort; die Zentrale kennt sie.</summary>
    [Test]
    procedure ShorterPeriodAppliesAtOnce;
    /// <summary>0 Tage: kein Verlauf, die Datei ist weg, auch wenn erst der nächste Start es erfährt.</summary>
    [Test]
    procedure ZeroDaysForgets;
    /// <summary>Die Einträge zeigen, wer sie ausgelöst hat, auch nach dem Neustart; ohne Person kein Bild.</summary>
    [Test]
    procedure PictureSurvivesRestart;
    /// <summary>Andere Bilder oder ihr Umschalten: Die Einträge fragen neu und bleiben sonst, wie sie sind.</summary>
    [Test]
    procedure PicturesChangedAsksAgain;
    /// <summary>Nach dem Abmelden hat auch eine Kopie im offenen Fenster kein Bild mehr (Regel 3).</summary>
    [Test]
    procedure StopTakesPictures;
  end;

implementation

uses
  System.DateUtils,
  System.IOUtils,
  System.Types,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.Plugin.Notifications.TestSupport,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  cDays = 30;
  cIssues = TAtlasNotificationSources.cIssues;

/// <summary>Repository AProject bei GitHub.</summary>
function Repository(const AProject: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, '', AProject, '');
end;

{ TNotifyHistoryFiles }

function TNotifyHistoryFiles.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Inc(Reads);
  Result := not Unreadable and inherited ReadText(AFileName, AText);
end;

{ TAtlasIdeIssueNotifyHistoryTests }

procedure TAtlasIdeIssueNotifyHistoryTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasNotifyHistory' + TGUID.NewGuid.ToString);
  FNow := EncodeDateTime(2026, 12, 22, 12, 0, 0, 0);
  FFiles := TNotifyHistoryFiles.Create;
  FFilesRef := FFiles;
  TTrackerTestEnvironment.Install(FFilesRef, nil);
  TAtlasNotificationCenter.ReleaseDefault;
  TAtlasNotificationCenter.DefaultCenter.Enabled := True;
  FCenter := TAtlasNotificationCenter.Default;
  FPicturesOff := False;
  FHistory := NewHistory(cDays);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.TearDown;
begin
  FreeAndNil(FHistory);
  FCenter := nil;
  TAtlasNotificationCenter.ReleaseDefault;
  TTrackerTestEnvironment.Uninstall;
  FFiles := nil;
  FFilesRef := nil;
  FOpened := nil;
  FAsked := nil;
  TTestTempFolder.Remove(FFolder);
end;

function TAtlasIdeIssueNotifyHistoryTests.PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
begin
  Result := nil;
  if APerson.Login = '' then
  begin
    FAsked := FAsked + TArray<string>.Create('-');
    Exit;
  end;
  FAsked := FAsked + TArray<string>.Create(APerson.Login + ' ' + APerson.Avatar);
  if not FPicturesOff then
  begin
    Result :=
      procedure(ADC: THandle; const AArea: TRect)
      begin
        // Nur vorhanden oder nicht zählt.
      end;
  end;
end;

function TAtlasIdeIssueNotifyHistoryTests.NewHistory(ADays: Integer): TAtlasIdeIssueNotifyHistory;
begin
  Result := TAtlasIdeIssueNotifyHistory.Create(FFolder,
    function: TDateTime
    begin
      Result := FNow;
    end, TTrackerTestEnvironment.Files);
  Result.Start(
    function(const ATarget: TAtlasTrackerTarget; const AIssue: string; AAnchor: TDateTime; AExact: Boolean): TProc
    var
      mText: string;
    begin
      mText := Format('%s %s %s %d', [ATarget.Url, ATarget.Project, AIssue, MinutesBetween(FNow, AAnchor)]);
      if AExact then
      begin
        mText := mText + ' genau';
      end;
      Result :=
        procedure
        begin
          FOpened := FOpened + TArray<string>.Create(mText);
        end;
    end,
    function(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture
    begin
      Result := PictureOf(APerson);
    end);
  Result.Apply(ADays);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.Restart(ADays: Integer);
begin
  FreeAndNil(FHistory);
  FHistory := NewHistory(ADays);
end;

function TAtlasIdeIssueNotifyHistoryTests.Entry(const AIssue: string; AMinutes: Integer): TAtlasNotifyHistoryEntry;
var
  mNotice: TAtlasTrackerNotice;
begin
  mNotice := Default(TAtlasTrackerNotice);
  mNotice.Key := AIssue;
  mNotice.Time := IncMinute(FNow, -AMinutes);
  mNotice.Anchor := IncMinute(mNotice.Time, -1);
  Result := TAtlasNotifyHistoryEntry.Create(Repository('firma/a'), mNotice, FNow);
  Result.Title := AIssue;
end;

function TAtlasIdeIssueNotifyHistoryTests.Add(
  const AEntries: TArray<TAtlasNotifyHistoryEntry>): TAtlasNotificationMode;
begin
  Result := FHistory.Add(Repository('firma/a'), AEntries);
end;

function TAtlasIdeIssueNotifyHistoryTests.Shown: string;
var
  mEntry: IAtlasNotification;
begin
  Result := '';
  for mEntry in FCenter.Items(cIssues) do
  begin
    Result := Result + ',' + mEntry.Title;
    if mEntry.Read then
    begin
      Result := Result + '+';
    end;
  end;
  Result := Result.TrimLeft([',']);
end;

function TAtlasIdeIssueNotifyHistoryTests.FileName: string;
begin
  Result := TPath.Combine(FFolder, TAtlasNotifyHistory.cFileName);
end;

function TAtlasIdeIssueNotifyHistoryTests.ReadStored: TAtlasNotifyHistory;
var
  mText: string;
begin
  FFiles.ReadText(FileName, mText);
  TAtlasNotifyHistory.FromJson(mText, Result);
end;

function TAtlasIdeIssueNotifyHistoryTests.Stored: string;
var
  mConnection: TAtlasNotifyHistoryConnection;
  mEntry: TAtlasNotifyHistoryEntry;
begin
  Result := '';
  if not TFile.Exists(FileName) then
  begin
    Exit('-');
  end;
  for mConnection in ReadStored.Connections do
  begin
    for mEntry in mConnection.Entries do
    begin
      if mEntry.Removed then
      begin
        Result := Result + ',(' + mEntry.Issue + ')';
      end
      else if mEntry.Read then
      begin
        Result := Result + ',' + mEntry.Title + '+';
      end
      else
      begin
        Result := Result + ',' + mEntry.Title;
      end;
    end;
  end;
  Result := Result.TrimLeft([',']);
end;

function TAtlasIdeIssueNotifyHistoryTests.IdOf(const ATitle: string): Integer;
var
  mEntry: IAtlasNotification;
begin
  Result := 0;
  for mEntry in FCenter.Items do
  begin
    if mEntry.Title = ATitle then
    begin
      Result := mEntry.Id;
    end;
  end;
end;

procedure TAtlasIdeIssueNotifyHistoryTests.WriteByOther(const AHistory: TAtlasNotifyHistory);
var
  mBefore: TDateTime;
begin
  mBefore := FFiles.WriteTime(FileName);
  Assert.IsTrue(FFiles.ReplaceText(FileName, AHistory.ToJson));
  if mBefore > 0 then
  begin
    // Ausdrücklich später: Zwei Schreibvorgänge kurz nacheinander können denselben Zeitstempel tragen.
    TFile.SetLastWriteTime(FileName, IncMinute(mBefore, 1));
  end;
end;

procedure TAtlasIdeIssueNotifyHistoryTests.SurvivesRestart;
var
  mEntry: IAtlasNotification;
begin
  Assert.AreEqual(Integer(Ord(TAtlasNotificationMode.Show)), Integer(Ord(Add([Entry('#1', 90), Entry('#2', 5)]))));
  FCenter.MarkRead(IdOf('#1'));
  Assert.AreEqual('#2,#1+', Shown);

  Restart(cDays);

  Assert.AreEqual('#2,#1+', Shown);
  mEntry := FCenter.Find(IdOf('#1'));
  Assert.AreEqual(Double(TTimeZone.Local.ToLocalTime(IncMinute(FNow, -90))), Double(mEntry.Time), 1E-7, 'Ortszeit');
  Assert.AreEqual(1, Integer(Length(mEntry.Actions)), '„Öffnen“ auch nach dem Neustart');
  FCenter.RunAction(mEntry.Id, 0);
  Assert.AreEqual('https://github.com firma/a #1 91', string.Join('|', FOpened));
end;

procedure TAtlasIdeIssueNotifyHistoryTests.StopLeavesNothingInCenter;
var
  mHistory: IAtlasNotificationHistory;
begin
  Add([Entry('#1', 5)]);
  FCenter.Notify(cIssues, TAtlasNotificationSeverity.Warning, 'Tracker nicht erreichbar', '');
  Assert.IsTrue(Supports(FCenter, IAtlasNotificationHistory, mHistory));
  Assert.AreEqual(cDays, mHistory.DaysOf(cIssues));

  FHistory.Stop;

  Assert.AreEqual('Tracker nicht erreichbar', Shown, 'Meldungen der Sitzung bleiben');
  Assert.AreEqual(0, mHistory.DaysOf(cIssues));
  Assert.AreEqual('#1', Stored);
  FHistory.Tick;
  FHistory.Apply(1);
  Assert.IsFalse(FHistory.Active);
  Assert.AreEqual('#1', Stored, 'angehalten: keine Einstellung wirkt mehr');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.ReplacesLeftoversOfUnloadedModule;
var
  mHistory: IAtlasNotificationHistory;
  mOwner: TAtlasKeptNotificationOwner;
  mKept, mGone: TAtlasKeptNotification;
begin
  Add([Entry('#1', 5)]);
  FreeAndNil(FHistory);
  Assert.IsTrue(Supports(FCenter, IAtlasNotificationHistory, mHistory));
  mOwner := Default(TAtlasKeptNotificationOwner);
  mOwner.Days := cDays;
  mHistory.Keep(cIssues, mOwner);
  mKept := Default(TAtlasKeptNotification);
  mKept.Key := Entry('#1', 5).Key;
  mKept.Title := '#1';
  mGone := Default(TAtlasKeptNotification);
  mGone.Key := 'inzwischen abgelaufen';
  mGone.Title := '#9';
  mHistory.Put(cIssues, [mKept, mGone]);

  FHistory := NewHistory(cDays);

  Assert.AreEqual('#1', Shown);
  Assert.IsTrue(FCenter.RunAction(IdOf('#1'), 0));
  Assert.AreEqual('#1+', Stored);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.OpenMarksReadAndKeeps;
begin
  Add([Entry('#1', 9), Entry('#2', 5)]);

  Assert.IsTrue(FCenter.RunAction(IdOf('#2'), 0));

  Assert.AreEqual('https://github.com firma/a #2 6', string.Join('|', FOpened));
  Assert.AreEqual('#2+,#1', Shown);
  Assert.AreEqual('#2+,#1', Stored, 'sofort gespeichert');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.MentionOpensExactly;
var
  mEntry: TAtlasNotifyHistoryEntry;
begin
  mEntry := Entry('#2', 5);
  mEntry.Mention := True;
  Add([mEntry]);

  Restart(cDays);

  Assert.IsTrue(FCenter.RunAction(IdOf('#2'), 0));
  Assert.AreEqual('https://github.com firma/a #2 6 genau', string.Join('|', FOpened));
end;

procedure TAtlasIdeIssueNotifyHistoryTests.ClearedStaysAway;
begin
  Add([Entry('#1', 9), Entry('#2', 5)]);
  FCenter.Clear;
  Assert.AreEqual('(#2),(#1)', Stored);
  Add([Entry('#1', 9), Entry('#3', 1)]);
  Assert.AreEqual('#3', Shown, 'dieselbe Meldung kommt nicht wieder');
  Restart(cDays);
  Assert.AreEqual('#3', Shown);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.SeenMarksIssueRead;
begin
  Add([Entry('#1', 9), Entry('#2', 5), Entry('#1', 2)]);
  FHistory.Seen(Repository('firma/b'), '#1');
  Assert.AreEqual('#1,#2,#1', Shown, 'anderes Repository');
  FHistory.Seen(Repository('firma/a'), '#1');
  Assert.AreEqual('#1+,#2,#1+', Shown);
  Assert.AreEqual('#1+,#2,#1+', Stored);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.TwoWindowsKeepEverything;
var
  mOther: TAtlasNotifyHistory;
begin
  Add([Entry('#1', 9), Entry('#2', 8), Entry('#3', 7)]);
  FCenter.MarkRead(IdOf('#3'));
  // Das andere Fenster hatte vorher geladen, liest #1, leert #2 und empfängt #4; #3 kennt es noch als ungelesen.
  mOther := TAtlasNotifyHistory.Empty;
  mOther.Add(Repository('firma/a'), [Entry('#1', 9), Entry('#2', 8), Entry('#3', 7), Entry('#4', 6)]);
  mOther.MarkRead([Entry('#1', 9).Key]);
  mOther.Remove([Entry('#2', 8).Key]);
  mOther.Merge(ReadStored);
  WriteByOther(mOther);

  Add([Entry('#5', 5)]);

  Assert.AreEqual('#5,#4,#3+,#1+', Shown, 'auch die Zentrale zeigt den gemeinsamen Stand');
  Assert.AreEqual('#5,#4,#3+,(#2),#1+', Stored);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.TickShowsOtherWindow;
var
  mOther: TAtlasNotifyHistory;
  mReads: Integer;
begin
  Add([Entry('#1', 9), Entry('#2', 8)]);
  mReads := FFiles.Reads;
  FHistory.Tick;
  Assert.AreEqual(mReads, FFiles.Reads, 'unverändert: nichts zu lesen');
  mOther := ReadStored;
  mOther.MarkRead([Entry('#1', 9).Key]);
  mOther.Remove([Entry('#2', 8).Key]);
  mOther.Add(Repository('firma/a'), [Entry('#3', 7)]);
  WriteByOther(mOther);

  FHistory.Tick;

  Assert.AreEqual('#3,#1+', Shown);
  Assert.AreEqual(1, FCenter.UnreadCount);
  mReads := FFiles.Reads;
  FHistory.Tick;
  Assert.AreEqual(mReads, FFiles.Reads, 'schon übernommen');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.OtherPeriodIsNotOverwrittenByTick;
var
  mOther: TAtlasNotifyHistory;
  mOld: TAtlasNotifyHistoryEntry;
begin
  FHistory.Apply(7);
  Add([Entry('#1', 9)]);
  mOld := Entry('#2', 5);
  mOld.Added := IncDay(FNow, -8);
  mOther := ReadStored;
  mOther.Add(Repository('firma/a'), [mOld, Entry('#3', 4)]);
  WriteByOther(mOther);

  FHistory.Tick;

  Assert.AreEqual('#3,#1', Shown);
  Assert.AreEqual('#1,#2,#3', Stored, 'unverändert wie vom anderen Fenster geschrieben');
  Add([Entry('#4', 3)]);
  Assert.AreEqual('#4,#3,#1', Stored, 'erst die eigene Meldung schreibt');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.SeenKnowsOtherWindow;
var
  mOther: TAtlasNotifyHistory;
begin
  Add([Entry('#1', 9)]);
  mOther := ReadStored;
  mOther.Add(Repository('firma/a'), [Entry('#2', 5)]);
  WriteByOther(mOther);

  FHistory.Seen(Repository('firma/a'), '#2');

  Assert.AreEqual('#2+,#1', Stored);
  Assert.AreEqual('#2+,#1', Shown);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.SameEntryReadsAlikeInBothWindows;
var
  mOther: TAtlasNotifyHistory;
  mMine, mTheirs: TAtlasNotifyHistoryEntry;
begin
  mMine := Entry('#1', 5);
  mMine.Title := 'b';
  Add([mMine]);
  mTheirs := Entry('#1', 5);
  mTheirs.Title := 'a';
  mOther := TAtlasNotifyHistory.Empty;
  mOther.Add(Repository('firma/a'), [mTheirs]);
  WriteByOther(mOther);

  FHistory.Tick;

  Assert.AreEqual(Stored, Shown);
  mOther.Merge(ReadStored);
  Assert.AreEqual(mOther.Connections[0].Entries[0].Title, Shown, 'das andere Fenster wählt dieselbe Fassung');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.HistoryDeletedByOtherStaysAway;
begin
  Add([Entry('#1', 9)]);
  Assert.IsTrue(FFiles.DeleteFile(FileName));
  Add([Entry('#2', 5)]);
  Assert.AreEqual('#2', Stored, 'nur die neue Meldung');
  Assert.AreEqual('#2', Shown);

  Assert.IsTrue(FFiles.DeleteFile(FileName));
  FCenter.MarkRead(IdOf('#2'));
  Assert.AreEqual('-', Stored, 'gelesen');
  Assert.AreEqual('', Shown);

  Add([Entry('#3', 4)]);
  Assert.IsTrue(FFiles.DeleteFile(FileName));
  FHistory.Tick;
  Assert.AreEqual('-', Stored, 'Takt');
  Assert.AreEqual('', Shown);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.OffSavesAndShowsLater;
begin
  FCenter.SetMode(cIssues, TAtlasNotificationMode.Off);
  Assert.AreEqual(Integer(Ord(TAtlasNotificationMode.Off)), Integer(Ord(Add([Entry('#1', 9)]))));
  Assert.AreEqual('', Shown);
  Assert.AreEqual('#1', Stored);
  FCenter.SetMode(cIssues, TAtlasNotificationMode.Collect);
  FHistory.Apply(cDays);
  Assert.AreEqual('#1', Shown);

  TAtlasNotificationCenter.DefaultCenter.Enabled := False;
  Add([Entry('#2', 5)]);
  Assert.AreEqual('', Shown);
  FHistory.Apply(cDays);
  Assert.AreEqual('', Shown, 'die Einstellungen kamen, die Zentrale ist weiter aus');
  TAtlasNotificationCenter.DefaultCenter.Enabled := True;
  FHistory.Apply(cDays);
  Assert.AreEqual('#2,#1', Shown);
  Assert.AreEqual('#2,#1', Stored, 'Ausschalten entfernt nichts');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.MissingAndDamagedFile;
begin
  Assert.AreEqual('', Shown);
  FHistory.Tick;
  FHistory.Seen(Repository('firma/a'), '#1');
  Assert.IsFalse(TDirectory.Exists(FFolder), 'ohne Meldung wird nichts angelegt');

  Assert.IsTrue(FFiles.WriteText(FileName, '{"version":1,"connections":[{"id":'));
  Restart(cDays);
  Assert.AreEqual('', Shown);
  Add([Entry('#1', 5)]);
  Assert.AreEqual('#1', Shown);
  Assert.AreEqual('#1', Stored, 'die nächste Meldung ersetzt die beschädigte Datei');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.UnreadableFileIsKept;
begin
  Add([Entry('#1', 9)]);
  FFiles.Unreadable := True;
  Restart(cDays);
  Assert.AreEqual('', Shown);
  Add([Entry('#2', 5)]);
  Assert.AreEqual('#2', Shown);
  FFiles.Unreadable := False;
  Assert.AreEqual('#1', Stored, 'nicht überschrieben');

  FHistory.Tick;

  Assert.AreEqual('#2,#1', Stored);
  Assert.AreEqual('#2,#1', Shown);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.LockedFileIsRetried;
var
  mLock: IInterface;
begin
  Add([Entry('#1', 9)]);
  mLock := FFiles.Lock(FileName + TAtlasIdeIssueNotifyHistory.cLockExtension, 0);
  Assert.IsNotNull(mLock);
  Add([Entry('#2', 5)]);
  FCenter.MarkRead(IdOf('#1'));
  Assert.AreEqual('#2,#1+', Shown);
  Assert.AreEqual('#1', Stored);
  mLock := nil;
  FHistory.Tick;
  Assert.AreEqual('#2,#1+', Stored);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.TickDropsExpired;
begin
  Add([Entry('#1', 9)]);
  FNow := IncDay(FNow, 29);
  Add([Entry('#2', 5)]);
  FHistory.Tick;
  Assert.AreEqual('#2,#1', Shown);
  FNow := IncDay(FNow, 2);
  FHistory.Tick;
  Assert.AreEqual('#2', Shown);
  Assert.AreEqual('#2', Stored);
end;

procedure TAtlasIdeIssueNotifyHistoryTests.ShorterPeriodAppliesAtOnce;
var
  mHistory: IAtlasNotificationHistory;
begin
  Add([Entry('#1', 9)]);
  FNow := IncDay(FNow, 8);
  Add([Entry('#2', 5)]);
  FHistory.Apply(7);
  Assert.AreEqual('#2', Shown);
  Assert.AreEqual('#2', Stored);
  Assert.IsTrue(Supports(FCenter, IAtlasNotificationHistory, mHistory));
  Assert.AreEqual(7, mHistory.DaysOf(cIssues));
end;

procedure TAtlasIdeIssueNotifyHistoryTests.ZeroDaysForgets;
begin
  Add([Entry('#1', 9)]);
  FHistory.Apply(0);
  Assert.IsFalse(FHistory.Active);
  Assert.AreEqual('', Shown);
  Assert.AreEqual('-', Stored);
  FHistory.Apply(cDays);
  Assert.IsTrue(FHistory.Active);
  Assert.AreEqual('', Shown);
  Add([Entry('#2', 9)]);
  Assert.AreEqual('#2', Stored);
  Restart(0);
  Assert.AreEqual('-', Stored, 'außerhalb der Sitzung ausgeschaltet');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.PictureSurvivesRestart;
var
  mEntry: TAtlasNotifyHistoryEntry;
begin
  mEntry := Entry('#1', 5);
  mEntry.Person := TAtlasTrackerUser.Create('anna', 'Anna Berger');
  mEntry.Person.Avatar := 'https://avatars.example/anna';
  Add([mEntry, Entry('#2', 3)]);
  Assert.AreEqual('#2,#1', Shown);
  Assert.IsFalse(HasPicture(FCenter.Items(cIssues)[0]), 'ohne Person');
  Assert.IsTrue(HasPicture(FCenter.Items(cIssues)[1]));
  FAsked := nil;
  Restart(cDays);
  Assert.IsFalse(HasPicture(FCenter.Items(cIssues)[0]));
  Assert.IsTrue(HasPicture(FCenter.Items(cIssues)[1]), 'aus der Datei');
  Assert.IsTrue(string.Join('|', FAsked).Contains('anna https://avatars.example/anna'));
end;

procedure TAtlasIdeIssueNotifyHistoryTests.PicturesChangedAsksAgain;
var
  mEntry: TAtlasNotifyHistoryEntry;
  mStored: string;
begin
  mEntry := Entry('#1', 5);
  mEntry.Person := TAtlasTrackerUser.Create('anna', '');
  Add([mEntry]);
  FCenter.MarkRead(IdOf('#1'));
  mStored := ReadStored.ToJson;
  FPicturesOff := True;
  FHistory.PicturesChanged;
  Assert.IsFalse(HasPicture(FCenter.Items(cIssues)[0]));
  FPicturesOff := False;
  FHistory.PicturesChanged;
  Assert.IsTrue(HasPicture(FCenter.Items(cIssues)[0]));
  Assert.AreEqual('#1+', Shown, 'bleibt gelesen');
  Assert.AreEqual(mStored, ReadStored.ToJson);
  Restart(0);
  FHistory.PicturesChanged;
  Assert.AreEqual('', Shown, 'ohne Verlauf nichts zu zeigen');
end;

procedure TAtlasIdeIssueNotifyHistoryTests.StopTakesPictures;
var
  mEntry: TAtlasNotifyHistoryEntry;
  mShown: TArray<IAtlasNotification>;
begin
  mEntry := Entry('#1', 5);
  mEntry.Person := TAtlasTrackerUser.Create('anna', '');
  Add([mEntry]);
  mShown := FCenter.Items(cIssues);
  Assert.IsTrue(HasPicture(mShown[0]));
  FHistory.Stop;
  Assert.IsFalse(HasPicture(mShown[0]));
  FHistory.PicturesChanged;
  Assert.AreEqual('', Shown);
  mShown := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueNotifyHistoryTests);

end.
