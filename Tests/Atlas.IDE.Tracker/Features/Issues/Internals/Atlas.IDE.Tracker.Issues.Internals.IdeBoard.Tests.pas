/// <summary>Tests der Steuerung des Fensters „Atlas-Board“ (#2437) mit dem echten Inhalt, aber ohne IDE und Netz:
/// Rechte im Tracker sperren die Karten und geben sie wieder frei, und jede Aktion fragt vorher noch einmal.</summary>
/// <remarks>
/// Die Ansicht selbst prüft Atlas.IDE.Tracker.Issues.Hosting.BoardFrame.Tests, die Entscheidungen
/// Atlas.IDE.Tracker.Issues.Internals.BoardPlan.Tests.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeBoard.Tests;

interface

uses
  Atlas.Plugin.ActivityBar.Contract,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.IdeBoard,
  Atlas.IDE.Tracker.Issues.Hosting.BoardFrame,
  Atlas.IDE.Tracker.Issues.Hosting.BoardLayout.TestSupport;

type
  /// <summary>Rechte im Tracker an Laden, Ziehen, Beginnen, Prüfen und Zuweisen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeBoardLockTests = class
  strict private const
    /// <summary>Grund für Ziehen und Zuweisen.</summary>
    cChange = 'Kein Recht „Issue bearbeiten“ in ATL';
    /// <summary>Grund für „Prüfen …“.</summary>
    cReview = 'Prüfen gesperrt';
    /// <summary>Grund für „Beginnen“.</summary>
    cStart = 'Beginnen gesperrt';
  strict private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Zwischenspeicher der Boards.</summary>
    FFolder: string;
    /// <summary>Feste Rechte.</summary>
    FRights: TFixedRights;
    /// <summary>Hält FRights, auch wenn die Steuerung sie nach Stop vergisst.</summary>
    FRightsHold: IInterface;
    /// <summary>Inhalt des Fensters.</summary>
    FFrame: TAtlasBoardFrame;
    /// <summary>Fenster statt der IDE.</summary>
    FWindow: IAtlasBoardWindow;
    /// <summary>Prüfling.</summary>
    FBoard: TAtlasIdeBoard;
    /// <summary>Hält FBoard.</summary>
    FHold: IInterface;
    /// <summary>Transport der Abfrage; nil = kein Token.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Was außerhalb des Boards ankam: „Aktion Kennung“, je mit Semikolon.</summary>
    FLog: string;
    /// <summary>Beim Tracker angekommenes Verschieben: Kennung, Kommentar und Gruppe.</summary>
    FMoved: string;
    /// <summary>Sperre der ersten Karte, als das Laden begann.</summary>
    FLockAtLoad: string;
    /// <summary>Tracker, der jedes Verschieben in FMoved merkt; eigene Routine, sonst hielten er und der Rahmen von
    /// Hooks sich gegenseitig fest.</summary>
    function NewTracker: IAtlasTrackerProvider;
    /// <summary>Zugänge der Steuerung: Board aus SampleBoard, Rechte ARights, „Beginnen“ mit cStart und „Prüfen …“ mit
    /// cReview gesperrt.</summary>
    function Hooks(const ARights: IAtlasTrackerRights): TAtlasBoardHooks;
    /// <summary>Steuerung mit den Rechten ARights (nil = ohne Dienst) starten.</summary>
    procedure StartBoard(const ARights: IAtlasTrackerRights);
    /// <summary>Fenster AWindow anmelden; nil = keins.</summary>
    procedure UseWindow(const AWindow: IAtlasBoardWindow);
    /// <summary>Board laden und auf die Antwort warten.</summary>
    procedure LoadOnline;
    /// <summary>Rechte im Tracker geändert und neu gelesen: mit AAllowed alles frei, sonst fehlt „Issue bearbeiten“.
    /// </summary>
    procedure ChangeRights(AAllowed: Boolean);
    /// <summary>Alle Aktionen an der Karte ATL-1 auslösen, als hätte die Ansicht sie zugelassen.</summary>
    procedure RunAll;
  public
    /// <summary>Fenster mit Inhalt, Steuerung gestartet; in ATL fehlt „Issue bearbeiten“.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Anhalten, Fenster und Zwischenspeicher weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Nach dem Laden stehen die Sperren an den Karten, mit neuen Rechten sind sie weg und kommen wieder.
    /// </summary>
    [Test]
    procedure LocksFollowRights;
    /// <summary>Auch der letzte Stand hat Sperren: während des Ladens und danach ohne Verbindung.</summary>
    [Test]
    procedure CachedBoardIsLocked;
    /// <summary>„Aktualisieren“ im Fenster liest auch die Rechte des gezeigten Trackers neu.</summary>
    [Test]
    procedure RefreshReloadsRights;
    /// <summary>Ohne Recht kommt keine Aktion durch, auch wenn die Ansicht sie noch zuließ; die Statuszeile nennt den
    /// Grund.</summary>
    [Test]
    procedure ActionsAreRefusedWithReason;
    /// <summary>Mit dem Recht kommt jede Aktion durch.</summary>
    [Test]
    procedure ActionsRunWithRight;
    /// <summary>Ohne Dienst für Rechte (nil) ist alles frei, und „Aktualisieren“ geht.</summary>
    [Test]
    procedure WithoutServiceEverythingRuns;
    /// <summary>Ohne Fenster, vor dem ersten Laden und nach Stop bewirken neue Rechte nichts.</summary>
    [Test]
    procedure RightsWithoutBoardAreIgnored;
    /// <summary>#2436: Was in der Rückfrage gewählt ist, kommt mit dem Kommentar beim Tracker an, auch
    /// nachdem die Karte im gezeigten Stand wiedergefunden wurde.</summary>
    [Test]
    procedure MoveCarriesAudience;
    /// <summary>Ohne „Kommentieren“ kennt die Rückfrage den Grund und bietet keine Sichtbarkeit an; die Karte lässt
    /// sich trotzdem ziehen.</summary>
    [Test]
    procedure MoveTellsTheMissingCommentRight;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>YouTrack mit dem festen Board SampleBoard.</summary>
  TBoardTestTracker = class(TAtlasYouTrackTracker, IAtlasTrackerBoards)
  strict private
    /// <summary>Meldet jeden Auftrag zum Verschieben, im Hintergrund.</summary>
    FOnMove: TProc<TAtlasBoardMove>;
  public
    /// <summary>Anbieter, der jedes Verschieben AOnMove meldet und annimmt.</summary>
    constructor Create(const AOnMove: TProc<TAtlasBoardMove>);
    /// <inheritdoc/>
    function LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function MoveCard(const AMove: TAtlasBoardMove; const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
  end;

  /// <summary>Fenster „Atlas-Board“ mit festem Inhalt; die Rückfrage vor dem Verschieben lehnt ab, bis Agree ihr einen
  /// Kommentar gibt.</summary>
  TBoardTestWindow = class(TInterfacedObject, IAtlasBoardWindow)
  strict private
    /// <summary>Inhalt; gehört dem Test.</summary>
    FFrame: TAtlasBoardFrame;
    /// <summary>Meldet die Rückfrage: Kennung und Spalte.</summary>
    FAsked: TProc<string>;
    /// <summary>Kommentar der Rückfrage; '' = sie lehnt ab.</summary>
    FComment: string;
  public
    /// <summary>Fenster mit dem Inhalt AFrame; AAsked erfährt jede Rückfrage.</summary>
    constructor Create(AFrame: TAtlasBoardFrame; const AAsked: TProc<string>);
    /// <summary>Ab jetzt stimmt die Rückfrage mit dem Kommentar AComment zu und wählt „Für alle“ ab: die zweite Zeile
    /// der Auswahl.</summary>
    procedure Agree(const AComment: string);
    /// <inheritdoc/>
    procedure SetOnView(const AEvent: TAtlasBoardViewCreated);
    /// <inheritdoc/>
    function Show: IAtlasBoardView;
    /// <inheritdoc/>
    function View: IAtlasBoardView;
    /// <inheritdoc/>
    function Visible: Boolean;
    /// <inheritdoc/>
    procedure Hide;
    /// <inheritdoc/>
    procedure DockTo(ASide: TAtlasActivitySide);
    /// <inheritdoc/>
    procedure ApplyTheme;
    /// <inheritdoc/>
    procedure Prepare;
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function AskMove(const AAsk: TAtlasBoardMoveAsk; out AComment: string; out ADontAsk: Boolean): Boolean;
  end;

{ TBoardTestTracker }

constructor TBoardTestTracker.Create(const AOnMove: TProc<TAtlasBoardMove>);
begin
  inherited Create;
  FOnMove := AOnMove;
end;

function TBoardTestTracker.LoadBoard(const ARequest: TAtlasBoardRequest; out ASnapshot: TAtlasBoardSnapshot;
  out AError: TAtlasCiFetchError): Boolean;
begin
  ASnapshot := SampleBoard;
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

function TBoardTestTracker.MoveCard(const AMove: TAtlasBoardMove;
  const ASnapshot: TAtlasBoardSnapshot): TAtlasTrackerWriteResult;
begin
  FOnMove(AMove);
  Result := TAtlasTrackerWriteResult.Ok;
end;

{ TBoardTestWindow }

constructor TBoardTestWindow.Create(AFrame: TAtlasBoardFrame; const AAsked: TProc<string>);
begin
  inherited Create;
  FFrame := AFrame;
  FAsked := AAsked;
end;

procedure TBoardTestWindow.SetOnView(const AEvent: TAtlasBoardViewCreated);
begin
  if Assigned(AEvent) then
  begin
    AEvent(FFrame);
  end;
end;

function TBoardTestWindow.Show: IAtlasBoardView;
begin
  Result := FFrame;
end;

function TBoardTestWindow.View: IAtlasBoardView;
begin
  Result := FFrame;
end;

function TBoardTestWindow.Visible: Boolean;
begin
  Result := True;
end;

procedure TBoardTestWindow.Hide;
begin
  // Der Inhalt bleibt.
end;

procedure TBoardTestWindow.DockTo(ASide: TAtlasActivitySide);
begin
  // Die Tests docken nichts an.
end;

procedure TBoardTestWindow.ApplyTheme;
begin
  // Ohne IDE kein Thema.
end;

procedure TBoardTestWindow.Prepare;
begin
  // Ohne IDE nichts anzumelden.
end;

procedure TBoardTestWindow.Release;
begin
  // Der Inhalt gehört dem Test.
end;

procedure TBoardTestWindow.Agree(const AComment: string);
begin
  FComment := AComment;
end;

function TBoardTestWindow.AskMove(const AAsk: TAtlasBoardMoveAsk; out AComment: string;
  out ADontAsk: Boolean): Boolean;
var
  mText: string;
begin
  AComment := FComment;
  ADontAsk := False;
  mText := AAsk.Key + ' nach ' + AAsk.Column;
  if AAsk.CommentLock <> '' then
  begin
    mText := mText + ' ohne Kommentar: ' + AAsk.CommentLock;
  end;
  FAsked(mText);
  Result := FComment <> '';
  if Result and (AAsk.Audience <> nil) then
  begin
    AAsk.Audience.Select(1);
  end;
end;

{ TAtlasIdeBoardLockTests }

procedure TAtlasIdeBoardLockTests.UseWindow(const AWindow: IAtlasBoardWindow);
var
  mWindows: TAtlasTrackerWindows;
begin
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Board := AWindow;
  TTrackerTestEnvironment.Use(mWindows);
end;

procedure TAtlasIdeBoardLockTests.StartBoard(const ARights: IAtlasTrackerRights);
begin
  FBoard := TAtlasIdeBoard.Create(Hooks(ARights), FFolder, TTrackerTestEnvironment.Current);
  FHold := FBoard;
  FBoard.Start;
end;

procedure TAtlasIdeBoardLockTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasIdeBoard-' + TGUID.NewGuid.ToString);
  FLog := '';
  FMoved := '';
  FLockAtLoad := '';
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FTransport := TFakePostTransport.Create;
  FRights := TFixedRights.Create(ReadOnlyRights);
  FRightsHold := FRights;
  FFrame := TAtlasBoardFrame.Create(nil);
  FWindow := TBoardTestWindow.Create(FFrame,
    procedure(AText: string)
    begin
      FLog := FLog + 'Frage ' + AText + ';';
    end);
  UseWindow(FWindow);
  StartBoard(FRights);
end;

procedure TAtlasIdeBoardLockTests.TearDown;
begin
  FBoard.Stop;
  FBoard := nil;
  FreeAndNil(FFrame);
  FHold := nil;
  FRights := nil;
  FRightsHold := nil;
  FTransport := nil;
  UseWindow(nil);
  FWindow := nil;
  FLog := '';
  FMoved := '';
  FLockAtLoad := '';
  TTrackerTestEnvironment.Uninstall;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  // Abgemeldete Aufträge lassen die leere Warteschlange des Hauptthreads stehen; erst das Abarbeiten gibt sie frei.
  CheckSynchronize;
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

function TAtlasIdeBoardLockTests.NewTracker: IAtlasTrackerProvider;
begin
  Result := TBoardTestTracker.Create(
    procedure(AMove: TAtlasBoardMove)
    begin
      FMoved := AMove.Card.Key + ': ' + AMove.Comment + ' für ' + AMove.Audience.Group.Name;
    end);
end;

function TAtlasIdeBoardLockTests.Hooks(const ARights: IAtlasTrackerRights): TAtlasBoardHooks;
var
  mTracker: IAtlasTrackerProvider;
begin
  mTracker := NewTracker;
  Result := Default(TAtlasBoardHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mTracker;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      FLockAtLoad := FFrame.Parts.View.LockOf(0).Change;
      Result := FTransport;
    end;
  Result.Target :=
    function: TAtlasTrackerTarget
    begin
      Result := YouTrackTarget;
    end;
  Result.Start :=
    procedure(AIssue: TAtlasTrackerIssue)
    begin
      FLog := FLog + 'Beginnen ' + AIssue.Key + ';';
    end;
  Result.Review :=
    procedure(AIssue: TAtlasTrackerIssue)
    begin
      FLog := FLog + 'Prüfen ' + AIssue.Key + ';';
    end;
  Result.Audience :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): IAtlasAudienceChoice
    begin
      FLog := FLog + 'Auswahl ' + AKey + ';';
      Result := TAtlasAudienceChoice.Create(FixedDefault(''), nil);
      Result.Offer(TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-1', 'Nur Entwicklung')));
    end;
  Result.Rights := ARights;
  Result.StartLock :=
    function(AIssue: TAtlasTrackerIssue): string
    begin
      Result := cStart;
    end;
  Result.ReviewLock :=
    function(AIssue: TAtlasTrackerIssue): string
    begin
      Result := cReview;
    end;
  Result.Assign :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasTrackerSendDone)
    begin
      FLog := FLog + 'Zuweisen ' + AKey + ';';
    end;
end;

procedure TAtlasIdeBoardLockTests.LoadOnline;
var
  mDeadline: TAtlasDeadline;
begin
  FFrame.Events.Refresh();
  mDeadline := TAtlasDeadline.After(5000);
  while not FFrame.Parts.View.CanDrag and not mDeadline.Reached do
  begin
    CheckSynchronize(10);
  end;
  Assert.IsTrue(FFrame.Parts.View.CanDrag, 'Board ist geladen');
end;

procedure TAtlasIdeBoardLockTests.ChangeRights(AAllowed: Boolean);
begin
  FRights.Rights := ReadOnlyRights;
  if AAllowed then
  begin
    FRights.Rights := TAtlasTrackerRights.Unknown;
  end;
  FBoard.UpdateRights;
end;

procedure TAtlasIdeBoardLockTests.RunAll;
begin
  FFrame.Events.Start(0);
  FFrame.Events.Review(0);
  FFrame.Events.Assign(0);
  FFrame.Events.Move(0, 1);
end;

procedure TAtlasIdeBoardLockTests.LocksFollowRights;
begin
  LoadOnline;
  Assert.AreEqual(cChange, FFrame.Parts.View.LockOf(0).Change);
  Assert.AreEqual(cStart, FFrame.Parts.View.LockOf(3).Start, 'jede Karte');
  ChangeRights(True);
  Assert.AreEqual('', FFrame.Parts.View.LockOf(0).Change, 'wieder frei');
  Assert.AreEqual('', FFrame.Parts.View.LockOf(3).Start);
  ChangeRights(False);
  Assert.AreEqual(cChange, FFrame.Parts.View.LockOf(0).Change, 'wieder gesperrt');
end;

procedure TAtlasIdeBoardLockTests.CachedBoardIsLocked;
begin
  FTransport := nil;
  TAtlasTrackerBoard.Save(TTrackerTestEnvironment.Files, FFolder, YouTrackTarget, SampleBoard);
  FFrame.Events.Refresh();
  Assert.AreEqual(cChange, FLockAtLoad, 'letzter Stand während des Ladens');
  Assert.IsTrue(FFrame.GetHasSnapshot, 'letzter Stand');
  Assert.IsFalse(FFrame.Parts.View.CanDrag, 'ohne Verbindung');
  Assert.AreEqual(cChange, FFrame.Parts.View.LockOf(0).Change);
end;

procedure TAtlasIdeBoardLockTests.RefreshReloadsRights;
begin
  Assert.AreEqual('', FRights.Reloaded.Server);
  LoadOnline;
  Assert.AreEqual(YouTrackTarget.Server, FRights.Reloaded.Server);
end;

procedure TAtlasIdeBoardLockTests.ActionsAreRefusedWithReason;
begin
  LoadOnline;
  RunAll;
  Assert.AreEqual('', FLog);
  FFrame.SetStatus('');
  FFrame.Events.Start(0);
  Assert.AreEqual(cStart, FFrame.Parts.StatusText);
  FFrame.Events.Review(0);
  Assert.AreEqual(cReview, FFrame.Parts.StatusText);
  ChangeRights(False);
  Assert.AreEqual(cReview, FFrame.Parts.StatusText, 'nach neu gelesenen Rechten gilt der Grund weiter');
  FFrame.SetStatus('');
  FFrame.Events.Assign(0);
  Assert.AreEqual(cChange, FFrame.Parts.StatusText);
  FFrame.SetStatus('');
  FFrame.Events.Move(0, 1);
  Assert.AreEqual(cChange, FFrame.Parts.StatusText);
end;

procedure TAtlasIdeBoardLockTests.ActionsRunWithRight;
begin
  LoadOnline;
  ChangeRights(True);
  RunAll;
  Assert.AreEqual('Beginnen ATL-1;Prüfen ATL-1;Zuweisen ATL-1;Auswahl ATL-1;Frage ATL-1 nach In Arbeit;', FLog);
end;

procedure TAtlasIdeBoardLockTests.WithoutServiceEverythingRuns;
begin
  FBoard.Stop;
  StartBoard(nil);
  LoadOnline;
  RunAll;
  Assert.AreEqual('Beginnen ATL-1;Prüfen ATL-1;Zuweisen ATL-1;Auswahl ATL-1;Frage ATL-1 nach In Arbeit;', FLog);
end;

procedure TAtlasIdeBoardLockTests.RightsWithoutBoardAreIgnored;
begin
  UseWindow(nil);
  ChangeRights(False);
  UseWindow(FWindow);
  ChangeRights(False);
  Assert.AreEqual('', FFrame.Parts.View.LockOf(0).Change, 'noch kein Board');
  LoadOnline;
  FBoard.Stop;
  ChangeRights(True);
  Assert.AreEqual(cChange, FFrame.Parts.View.LockOf(0).Change, 'angehalten');
end;

procedure TAtlasIdeBoardLockTests.MoveCarriesAudience;
var
  mDeadline: TAtlasDeadline;
begin
  LoadOnline;
  ChangeRights(True);
  (FWindow as TBoardTestWindow).Agree('Bitte prüfen');
  FFrame.Events.Move(0, 1);
  mDeadline := TAtlasDeadline.After(5000);
  while (FMoved = '') and not mDeadline.Reached do
  begin
    CheckSynchronize(10);
  end;
  Assert.AreEqual('ATL-1: Bitte prüfen für Nur Entwicklung', FMoved);
end;

procedure TAtlasIdeBoardLockTests.MoveTellsTheMissingCommentRight;
var
  mRights: TAskedRights;
begin
  mRights := TAskedRights.Create([TAtlasTrackerRight.Comment]);
  FBoard.Stop;
  StartBoard(mRights);
  LoadOnline;
  FLog := '';
  FFrame.Events.Move(0, 1);
  Assert.AreEqual('Frage ATL-1 nach In Arbeit ohne Kommentar: Comment ATL-1;', FLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeBoardLockTests);

end.
