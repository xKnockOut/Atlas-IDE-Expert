/// <summary>Tests des Dienstes zum Beobachten von Issues (#2435) mit festen Antworten statt IDE und Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.IdeStars.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.IdeStars;

type
  /// <summary>Stand, Umschalten, Sperre und Anhalten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeStarsTests = class
  strict private
    /// <summary>Antworten des Trackers.</summary>
    FServer: TFakePostTransport;
    /// <summary>Hält FServer; nil = kein Token.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Geprüfter Dienst.</summary>
    FService: TAtlasIdeStars;
    /// <summary>Hält FService.</summary>
    FHold: IInterface;
    /// <summary>Hintergrundarbeit.</summary>
    FJobs: TFakeJobs;
    /// <summary>Uhr der Tests (UTC).</summary>
    FNow: TDateTime;
    /// <summary>Rechte der Sperre; nil = alles erlaubt.</summary>
    FRights: IAtlasTrackerRights;
    /// <summary>So oft hat der Dienst eine Änderung gemeldet.</summary>
    FChanges: Integer;
    /// <summary>Ergebnisse, die beim Aufrufer ankamen.</summary>
    FResults: TArray<TAtlasTrackerWriteResult>;
    /// <summary>Hooks mit festen Antworten.</summary>
    function Hooks: TAtlasTrackerStarHooks;
    /// <summary>ATL-7 mit AStar aus einer Abfrage zur jetzigen Zeit.</summary>
    function Ask(AStar: TAtlasTrackerStar): TAtlasTrackerStarAsk;
    /// <summary>AAsk umschalten und das Ergebnis in FResults sammeln.</summary>
    procedure Toggle(const AAsk: TAtlasTrackerStarAsk);
  public
    /// <summary>Dienst zu einem Server, der jeden Befehl annimmt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Dienst an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne eigenes Umschalten gilt die Abfrage; unbekannt gilt als nicht beobachtet.</summary>
    [Test]
    procedure ShowsStarOfQuery;
    /// <summary>GitHub, ein unbekannter Anbieter und eine leere Kennung haben keinen Stern.</summary>
    [Test]
    procedure NotAvailableWithoutStar;
    /// <summary>Umschalten schreibt das Gegenteil und gilt, bis eine jüngere Abfrage antwortet.</summary>
    [Test]
    procedure ToggleHoldsUntilNextQuery;
    /// <summary>Eine Zeile aus Sprint-Kachel oder Unit-Zahlen zeigt den Stern der Projektabfrage, denn ihr eigener ist
    /// unbekannt oder älter.</summary>
    [Test]
    procedure RowTakesStarOfList;
    /// <summary>Kennt die Projektabfrage das Issue nicht, gilt ein eigenes Umschalten weiter, auch nach der nächsten
    /// Abfrage der Liste.</summary>
    [Test]
    procedure ForeignRowKeepsToggle;
    /// <summary>Während des Schreibens ist der Stern beschäftigt, ein zweiter Klick tut nichts.</summary>
    [Test]
    procedure BusyWhileWriting;
    /// <summary>Lehnt der Tracker ab, bleibt der Stand, und der Aufrufer bekommt den Fehler.</summary>
    [Test]
    procedure FailureKeepsState;
    /// <summary>Ohne Token und ohne Hintergrundarbeit kommt ein Fehler, nichts bleibt beschäftigt.</summary>
    [Test]
    procedure WithoutTokenOrJobs;
    /// <summary>Gesperrt nur, wenn weder Kommentieren noch Bearbeiten erlaubt ist.</summary>
    [Test]
    procedure LockedForReaders;
    /// <summary>Mit einem anderen Zugang gilt der gemerkte Stern nicht mehr, auch nicht der aus einem laufenden
    /// Auftrag. </summary>
    [Test]
    procedure OtherAccessForgetsStars;
    /// <summary>Auch der Stern aus Liste und Zwischenspeicher gehört nach dem Wechsel zum alten Benutzer: Bis zur
    /// nächsten Abfrage ist er unbekannt, und Umschalten setzt ihn.</summary>
    [Test]
    procedure OtherAccessForgetsQueriedStar;
    /// <summary>Liste und Fenster fragen dasselbe Issue mit verschiedenen Abfragen und Projekten: Stand und laufendes
    /// Schreiben gelten für beide.</summary>
    [Test]
    procedure SameIssueInEveryQuery;
    /// <summary>Nach Stop meldet ein laufender Auftrag nichts mehr, und es gibt keinen Stern.</summary>
    [Test]
    procedure NothingAfterStop;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

const
  /// <summary>Adresse der Befehle auf dem Server aus YouTrackTarget.</summary>
  cCommands = 'https://beispiel.youtrack.cloud/api/commands';
  /// <summary>Eine Minute.</summary>
  cMinute = 1 / (24 * 60);

{ TAtlasIdeStarsTests }

procedure TAtlasIdeStarsTests.Setup;
begin
  FServer := TFakePostTransport.Create;
  FTransport := FServer;
  FServer.AnswerPost(cCommands, 200, '{}');
  FJobs := TFakeJobs.Create;
  FNow := EncodeDate(2026, 12, 22);
  FRights := nil;
  FChanges := 0;
  FResults := nil;
  FService := TAtlasIdeStars.Create(Hooks);
  FHold := FService;
end;

procedure TAtlasIdeStarsTests.TearDown;
begin
  FService.Stop;
  FService := nil;
  FHold := nil;
  FreeAndNil(FJobs);
  FRights := nil;
  FResults := nil;
  FTransport := nil;
  FServer := nil;
end;

function TAtlasIdeStarsTests.Hooks: TAtlasTrackerStarHooks;
begin
  Result := Default(TAtlasTrackerStarHooks);
  Result.Access.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := nil;
      if AName = TAtlasTrackerTarget.cYouTrack then
      begin
        Result := TAtlasYouTrackTracker.Create;
      end
      else if AName = TAtlasTrackerTarget.cGitHub then
      begin
        Result := TAtlasGitHubTracker.Create;
      end;
    end;
  Result.Access.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
    end;
  Result.Access.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FJobs.Run(AWork, ADone);
    end;
  Result.Access.Changed :=
    procedure
    begin
      Inc(FChanges);
    end;
  Result.Rights :=
    function: IAtlasTrackerRights
    begin
      Result := FRights;
    end;
  Result.Now :=
    function: TDateTime
    begin
      Result := FNow;
    end;
end;

function TAtlasIdeStarsTests.Ask(AStar: TAtlasTrackerStar): TAtlasTrackerStarAsk;
var
  mIssue: TAtlasTrackerIssue;
begin
  mIssue := TAtlasTrackerIssue.Empty;
  mIssue.Key := 'ATL-7';
  mIssue.Author := 'anna';
  mIssue.Star := AStar;
  Result := TAtlasTrackerStarAsk.ForIssue(YouTrackTarget, mIssue, FNow);
end;

procedure TAtlasIdeStarsTests.Toggle(const AAsk: TAtlasTrackerStarAsk);
begin
  FService.Toggle(AAsk,
    procedure(const AResult: TAtlasTrackerWriteResult)
    begin
      FResults := FResults + [AResult];
    end);
end;

procedure TAtlasIdeStarsTests.ShowsStarOfQuery;
begin
  Assert.IsTrue(FService.StateOf(Ask(TAtlasTrackerStar.Starred)).Starred);
  Assert.IsFalse(FService.StateOf(Ask(TAtlasTrackerStar.Off)).Starred);
  Assert.IsFalse(FService.StateOf(Ask(TAtlasTrackerStar.Unknown)).Starred);
  Assert.IsTrue(FService.StateOf(Ask(TAtlasTrackerStar.Unknown)).Available);
  Assert.IsFalse(FService.StateOf(Ask(TAtlasTrackerStar.Off)).Busy);
  Assert.AreEqual('', FService.StateOf(Ask(TAtlasTrackerStar.Off)).Lock);
end;

procedure TAtlasIdeStarsTests.NotAvailableWithoutStar;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  mAsk := Ask(TAtlasTrackerStar.Off);
  mAsk.Target := GitHubTarget;
  Assert.IsFalse(FService.StateOf(mAsk).Available, 'GitHub');
  Toggle(mAsk);
  mAsk.Target.Provider := 'jira';
  Assert.IsFalse(FService.StateOf(mAsk).Available, 'unbekannt');
  mAsk := Ask(TAtlasTrackerStar.Off);
  mAsk.Key := '';
  Assert.IsFalse(FService.StateOf(mAsk).Available, 'ohne Kennung');
  Toggle(mAsk);
  Assert.AreEqual(0, Integer(Length(FServer.Posts)));
  Assert.AreEqual(0, Integer(Length(FResults)));
end;

procedure TAtlasIdeStarsTests.ToggleHoldsUntilNextQuery;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  mAsk := Ask(TAtlasTrackerStar.Off);
  FNow := FNow + cMinute;
  Toggle(mAsk);
  Assert.IsTrue(FServer.Bodies[0].Contains('"query":"star"'), FServer.Bodies[0]);
  Assert.IsTrue(FResults[0].Succeeded);
  Assert.IsTrue(FService.StateOf(mAsk).Starred, 'gilt gegen die ältere Abfrage');
  Assert.IsTrue(FChanges > 0, 'Fenster und Liste zeichnen neu');
  mAsk.Key := 'atl-7';
  Assert.IsTrue(FService.StateOf(mAsk).Starred, 'Kennung ohne Groß-/Kleinschreibung');
  mAsk.Key := 'ATL-8';
  Assert.IsFalse(FService.StateOf(mAsk).Starred, 'nur dieses Issue');
  mAsk.Key := 'ATL-7';
  mAsk.Target.Url := 'https://anderer.youtrack.cloud';
  Assert.IsFalse(FService.StateOf(mAsk).Starred, 'nur an diesem Server');
  mAsk.Target := YouTrackTarget;
  FChanges := 0;
  Toggle(mAsk);
  Assert.AreEqual(2, FChanges, 'zu Beginn und am Ende');
  Assert.IsTrue(FServer.Bodies[1].Contains('"query":"unstar"'), FServer.Bodies[1]);
  Assert.IsFalse(FService.StateOf(mAsk).Starred);
  // Eine jüngere Abfrage gilt wieder: Der Stern wurde inzwischen in YouTrack gesetzt.
  FNow := FNow + cMinute;
  Assert.IsTrue(FService.StateOf(Ask(TAtlasTrackerStar.Starred)).Starred);
end;

procedure TAtlasIdeStarsTests.RowTakesStarOfList;
var
  mRow, mListed: TAtlasTrackerIssue;
begin
  mRow := TAtlasTrackerIssue.Empty;
  mRow.Key := 'atl-7';
  mListed := mRow;
  mListed.Key := 'ATL-7';
  mListed.Star := TAtlasTrackerStar.Starred;
  Assert.IsTrue(FService.StateOf(TAtlasTrackerStarAsk.ForRow(YouTrackTarget, mRow, [mListed], FNow)).Starred,
    'Karte aus dem Board kennt keinen Stern');
  mRow.Star := TAtlasTrackerStar.Starred;
  mListed.Star := TAtlasTrackerStar.Off;
  Assert.IsFalse(FService.StateOf(TAtlasTrackerStarAsk.ForRow(YouTrackTarget, mRow, [mListed], FNow)).Starred,
    'die Projektabfrage ist jünger');
  Assert.IsTrue(FService.StateOf(TAtlasTrackerStarAsk.ForRow(YouTrackTarget, mRow, nil, FNow)).Starred,
    'nur die Zeile kennt das Issue');
end;

procedure TAtlasIdeStarsTests.ForeignRowKeepsToggle;
var
  mRow: TAtlasTrackerIssue;
begin
  mRow := TAtlasTrackerIssue.Empty;
  mRow.Key := 'ATL-9';
  Toggle(TAtlasTrackerStarAsk.ForRow(YouTrackTarget, mRow, nil, FNow));
  FNow := FNow + cMinute;
  Assert.IsTrue(FService.StateOf(TAtlasTrackerStarAsk.ForRow(YouTrackTarget, mRow, nil, FNow)).Starred,
    'Liste neu gelesen, Zeile nicht');
  mRow.Key := 'ATL-10';
  mRow.Star := TAtlasTrackerStar.Starred;
  FNow := FNow + cMinute;
  FService.AccessChanged;
  Assert.IsFalse(FService.StateOf(TAtlasTrackerStarAsk.ForRow(YouTrackTarget, mRow, nil, FNow - cMinute)).Starred,
    'vom alten Benutzer');
  Assert.IsTrue(FService.StateOf(TAtlasTrackerStarAsk.ForRow(YouTrackTarget, mRow, nil, FNow)).Starred,
    'nach anderem Zugang neu gelesen');
end;

procedure TAtlasIdeStarsTests.BusyWhileWriting;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  FJobs.Delayed := True;
  mAsk := Ask(TAtlasTrackerStar.Off);
  Toggle(mAsk);
  Assert.IsTrue(FService.StateOf(mAsk).Busy);
  Assert.AreEqual(1, FChanges, 'zeigt, dass geschrieben wird');
  Toggle(mAsk);
  Assert.AreEqual(1, Integer(Length(FServer.Posts)), 'kein zweiter Befehl');
  FJobs.Deliver(0);
  Assert.IsFalse(FService.StateOf(mAsk).Busy);
  Assert.IsTrue(FService.StateOf(mAsk).Starred);
  Assert.AreEqual(1, Integer(Length(FResults)));
end;

procedure TAtlasIdeStarsTests.FailureKeepsState;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  FServer := TFakePostTransport.Create;
  FTransport := FServer;
  FServer.AnswerPost(cCommands, 403, '{"error_description":"Kein Zugriff"}');
  mAsk := Ask(TAtlasTrackerStar.Starred);
  Toggle(mAsk);
  Assert.IsTrue(FService.StateOf(mAsk).Starred, 'weiter beobachtet');
  Assert.IsFalse(FService.StateOf(mAsk).Busy);
  Assert.AreEqual(403, FResults[0].Status);
  Assert.AreEqual('Kein Zugriff', FResults[0].Message);
end;

procedure TAtlasIdeStarsTests.WithoutTokenOrJobs;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  mAsk := Ask(TAtlasTrackerStar.Off);
  FTransport := nil;
  FServer := nil;
  Toggle(mAsk);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.NotConfigured, FResults[0].Error);
  FJobs.Refuse := True;
  Toggle(mAsk);
  Assert.AreEqual<TAtlasCiFetchError>(TAtlasCiFetchError.Cancelled, FResults[1].Error);
  Assert.IsFalse(FService.StateOf(mAsk).Busy);
  Assert.IsFalse(FService.StateOf(mAsk).Starred);
end;

procedure TAtlasIdeStarsTests.LockedForReaders;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  mAsk := Ask(TAtlasTrackerStar.Off);
  FRights := TDeniedRights.Create([TAtlasTrackerRight.UpdateIssue]);
  Assert.AreEqual('', FService.StateOf(mAsk).Lock, 'darf kommentieren');
  FRights := TDeniedRights.Create([TAtlasTrackerRight.Comment]);
  Assert.AreEqual('', FService.StateOf(mAsk).Lock, 'darf bearbeiten');
  FRights := TDeniedRights.Create([TAtlasTrackerRight.UpdateIssue, TAtlasTrackerRight.Comment]);
  Assert.AreEqual('UpdateIssue@ATL', FService.StateOf(mAsk).Lock);
  Toggle(mAsk);
  Assert.AreEqual(0, Integer(Length(FServer.Posts)), 'gesperrt schreibt nicht');
end;

procedure TAtlasIdeStarsTests.OtherAccessForgetsStars;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  mAsk := Ask(TAtlasTrackerStar.Off);
  Toggle(mAsk);
  Assert.IsTrue(FService.StateOf(mAsk).Starred);
  FService.AccessChanged;
  Assert.IsFalse(FService.StateOf(mAsk).Starred, 'gehört zum alten Benutzer');
  FJobs.Delayed := True;
  Toggle(mAsk);
  FService.AccessChanged;
  FJobs.Deliver(0);
  Assert.IsFalse(FService.StateOf(mAsk).Starred, 'Antwort für den alten Benutzer');
  Assert.IsFalse(FService.StateOf(mAsk).Busy);
  Assert.AreEqual(2, Integer(Length(FResults)), 'der Aufrufer erfährt es trotzdem');
end;

procedure TAtlasIdeStarsTests.OtherAccessForgetsQueriedStar;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  mAsk := Ask(TAtlasTrackerStar.Starred);
  FNow := FNow + cMinute;
  FService.AccessChanged;
  Assert.IsFalse(FService.StateOf(mAsk).Starred, 'Stern des alten Benutzers');
  FNow := FNow + cMinute;
  Assert.IsTrue(FService.StateOf(Ask(TAtlasTrackerStar.Starred)).Starred, 'Abfrage des neuen Benutzers');
  Toggle(mAsk);
  Assert.IsTrue(FServer.Bodies[0].Contains('"query":"star"'), FServer.Bodies[0]);
  Assert.IsTrue(FService.StateOf(mAsk).Starred);
end;

procedure TAtlasIdeStarsTests.SameIssueInEveryQuery;
var
  mWindow, mList: TAtlasTrackerStarAsk;
begin
  mWindow := Ask(TAtlasTrackerStar.Starred);
  mWindow.Target.Query := 'for: me';
  mList := Ask(TAtlasTrackerStar.Starred);
  mList.Target.Query := 'has: star';
  mList.Target.Project := '';
  FJobs.Delayed := True;
  Toggle(mList);
  Assert.IsTrue(FService.StateOf(mWindow).Busy, 'schreibt gerade');
  FJobs.Deliver(0);
  Assert.IsFalse(FService.StateOf(mWindow).Busy);
  Assert.IsFalse(FService.StateOf(mWindow).Starred, 'in der Liste entfernt');
end;

procedure TAtlasIdeStarsTests.NothingAfterStop;
var
  mAsk: TAtlasTrackerStarAsk;
begin
  FJobs.Delayed := True;
  mAsk := Ask(TAtlasTrackerStar.Off);
  Toggle(mAsk);
  FService.Stop;
  FChanges := 0;
  FJobs.Deliver(0);
  Assert.AreEqual(0, FChanges);
  Assert.AreEqual(0, Integer(Length(FResults)));
  Assert.IsFalse(FService.StateOf(mAsk).Available);
  Toggle(mAsk);
  Assert.AreEqual(1, Integer(Length(FServer.Posts)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeStarsTests);

end.
