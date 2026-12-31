/// <summary>Tests zum Laden des Boards (TAtlasIdeBoardLoad) über die Steuerung: Antwort, letzter Stand, Gründe ohne
/// Antwort, Wechsel des Trackers.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.BoardLoad.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.BoardBench.TestSupport;

type
  /// <summary>Was das Fenster nach „Aktualisieren“ zeigt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeBoardLoadTests = class
  private
    FBench: TBoardBench;
    /// <summary>Hinweis im Fenster, wenn das Laden ohne letzten Stand mit AError scheitert.</summary>
    function NoticeFor(AError: TAtlasCiFetchError): string;
  public
    /// <summary>Prüfbank anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Prüfbank freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gelungen: Karten, Ziehen frei, aktuelles Issue markiert; der Tracker wurde einmal gefragt.</summary>
    [Test]
    procedure ShowsTheBoard;
    /// <summary>Anderes Board und anderer Sprint gehen mit in die Abfrage; danach gelten die gezeigten.</summary>
    [Test]
    procedure ChoosesBoardAndSprint;
    /// <summary>Ohne Schreibweg ist das Ziehen gesperrt.</summary>
    [Test]
    procedure ReadOnlyTransportLocksDragging;
    /// <summary>Jeder Fehler ohne letzten Stand nennt seinen Grund.</summary>
    [Test]
    procedure FailureNamesTheReason;
    /// <summary>Mit letztem Stand bleibt er mit Zeitpunkt und Grund stehen.</summary>
    [Test]
    procedure FailureKeepsTheLastBoard;
    /// <summary>Bricht die Abfrage mit einer Ausnahme ab, gilt der Tracker als nicht erreichbar.</summary>
    [Test]
    procedure ExceptionCountsAsNetworkError;
    /// <summary>Ohne Token wird nicht gefragt.</summary>
    [Test]
    procedure WithoutTokenNoQuery;
    /// <summary>Ohne Tracker oder Anbieter sagt das Fenster es.</summary>
    [Test]
    procedure WithoutTrackerNoQuery;
    /// <summary>Projekte nicht lesbar (GitHub): Das Board kommt mit einem Hinweis.</summary>
    [Test]
    procedure DeniedProjectsAreExplained;
    /// <summary>Ein anderer Tracker beginnt beim ersten Board.</summary>
    [Test]
    procedure OtherTrackerStartsOver;
    /// <summary>Nach dem Anhalten und ohne Fenster wird nicht geladen.</summary>
    [Test]
    procedure StoppedOrClosedDoesNotLoad;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

{ TAtlasIdeBoardLoadTests }

procedure TAtlasIdeBoardLoadTests.Setup;
begin
  FBench := TBoardBench.Create;
end;

procedure TAtlasIdeBoardLoadTests.TearDown;
begin
  FreeAndNil(FBench);
end;

function TAtlasIdeBoardLoadTests.NoticeFor(AError: TAtlasCiFetchError): string;
begin
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(AError, 0, '');
  FBench.Load;
  Assert.IsFalse(FBench.View.CanDrag, 'Ziehen gesperrt');
  Result := FBench.View.Notice;
end;

procedure TAtlasIdeBoardLoadTests.ShowsTheBoard;
begin
  FBench.Load;
  Assert.AreEqual(4, Integer(Length(FBench.View.GetSnapshot.Cards)));
  Assert.AreEqual(4, Integer(Length(FBench.View.Locks)), 'Sperre je Karte');
  Assert.IsTrue(FBench.View.CanDrag);
  Assert.AreEqual('ATL-3', FBench.View.ActiveKey);
  Assert.AreEqual('', FBench.View.Status);
  Assert.AreEqual('Board /|', FBench.Tracker.TakeLog);
end;

procedure TAtlasIdeBoardLoadTests.ChoosesBoardAndSprint;
begin
  FBench.Load;
  FBench.Tracker.TakeLog;
  FBench.Tracker.Board.Board := TAtlasBoardRef.Create('108-2', 'Team');
  FBench.View.Events.Board('108-2');
  FBench.Settle;
  FBench.Tracker.Board.Sprint.Id := '109-5';
  FBench.View.Events.Sprint('109-5');
  FBench.Settle;
  FBench.Load;
  Assert.AreEqual('Board 108-2/|Board 108-2/109-5|Board 108-2/109-5|', FBench.Tracker.TakeLog);
end;

procedure TAtlasIdeBoardLoadTests.ReadOnlyTransportLocksDragging;
begin
  FBench.Transport := TNotFoundTransport.Create;
  FBench.Load;
  Assert.IsTrue(FBench.View.GetHasSnapshot);
  Assert.IsFalse(FBench.View.CanDrag);
end;

procedure TAtlasIdeBoardLoadTests.FailureNamesTheReason;
begin
  Assert.AreEqual('Kein Zugang zum Tracker oder Token abgelehnt.', NoticeFor(TAtlasCiFetchError.Unauthorized));
  Assert.AreEqual('Kein Board gefunden (YouTrack: Agile Board mit diesem Projekt).',
    NoticeFor(TAtlasCiFetchError.NotFound));
  Assert.AreEqual('Keine Antwort innerhalb von 10 s.', NoticeFor(TAtlasCiFetchError.Timeout));
  Assert.AreEqual('Für dieses Projekt ist kein Issue-Tracker eingerichtet.',
    NoticeFor(TAtlasCiFetchError.NotConfigured));
  Assert.AreEqual('Unerwartete Antwort des Trackers.', NoticeFor(TAtlasCiFetchError.Invalid));
  Assert.AreEqual('Tracker nicht erreichbar.', NoticeFor(TAtlasCiFetchError.Network));
end;

procedure TAtlasIdeBoardLoadTests.FailureKeepsTheLastBoard;
begin
  FBench.Load;
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  FBench.Load;
  Assert.IsTrue(FBench.View.GetHasSnapshot);
  Assert.IsTrue(FBench.View.Status.StartsWith('Stand vom '), FBench.View.Status);
  Assert.IsTrue(FBench.View.Status.EndsWith(' · Tracker nicht erreichbar. · Ziehen ist gesperrt'),
    FBench.View.Status);
  Assert.IsFalse(FBench.View.CanDrag);
end;

procedure TAtlasIdeBoardLoadTests.ExceptionCountsAsNetworkError;
begin
  FBench.Tracker.Crashes := True;
  FBench.Load;
  Assert.AreEqual('Tracker nicht erreichbar.', FBench.View.Notice);
end;

procedure TAtlasIdeBoardLoadTests.WithoutTokenNoQuery;
begin
  FBench.Transport := nil;
  FBench.Load;
  Assert.AreEqual('Kein Zugang zum Tracker oder Token abgelehnt.', FBench.View.Notice);
  Assert.AreEqual('', FBench.Tracker.TakeLog);
end;

procedure TAtlasIdeBoardLoadTests.WithoutTrackerNoQuery;
const
  cNoTracker = 'Für dieses Projekt ist kein Issue-Tracker eingerichtet.';
var
  mProvider: IAtlasTrackerProvider;
begin
  // Hält den Tracker, solange die Prüfbank keinen hat.
  mProvider := FBench.Provider;
  FBench.Provider := nil;
  FBench.Load;
  Assert.AreEqual(cNoTracker, FBench.View.Notice, 'kein Anbieter');
  FBench.Provider := mProvider;
  FBench.Load;
  Assert.AreEqual('', FBench.View.Notice);
  FBench.Tracker.TakeLog;
  FBench.Target := Default(TAtlasTrackerTarget);
  FBench.Load;
  Assert.AreEqual(cNoTracker, FBench.View.Notice, 'kein Projekt');
  Assert.AreEqual('', FBench.Tracker.TakeLog);
end;

procedure TAtlasIdeBoardLoadTests.DeniedProjectsAreExplained;
begin
  FBench.Tracker.Board.ProjectsDenied := True;
  FBench.Load;
  Assert.IsTrue(FBench.View.GetHasSnapshot);
  Assert.AreEqual('Der Token darf Projekte nicht lesen bzw. ändern (GitHub: Berechtigung „project“).',
    FBench.View.Status);
end;

procedure TAtlasIdeBoardLoadTests.OtherTrackerStartsOver;
begin
  FBench.Tracker.Board.Board := TAtlasBoardRef.Create('108-2', 'Team');
  FBench.Load;
  FBench.Tracker.TakeLog;
  FBench.Target := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, 'https://tracker.example', 'NEU', '');
  // Der letzte Stand des neuen Trackers steht schon da, während die Abfrage läuft.
  TAtlasTrackerBoard.Save(TTrackerTestEnvironment.Files, FBench.Folder, FBench.Target, SampleBoard);
  FBench.View.Events.Refresh();
  Assert.IsTrue(FBench.View.GetHasSnapshot, 'letzter Stand');
  Assert.IsTrue(FBench.View.Loading, 'Abfrage läuft');
  FBench.Settle;
  Assert.AreEqual('Board /|', FBench.Tracker.TakeLog, 'ohne das alte Board');
end;

procedure TAtlasIdeBoardLoadTests.StoppedOrClosedDoesNotLoad;
begin
  FBench.UseWindow(False);
  FBench.View.Events.Refresh();
  FBench.UseWindow(True);
  FBench.Board.Stop;
  FBench.View.Events.Refresh();
  Assert.AreEqual('', FBench.Tracker.TakeLog);
  Assert.IsFalse(FBench.View.Loading);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeBoardLoadTests);

end.
