/// <summary>Tests zum Verschieben von Karten (TAtlasIdeBoardMove) über die Steuerung: Rückfrage, Schreiben,
/// Zurückspringen und Gründe einer Ablehnung.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.BoardMove.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.BoardBench.TestSupport;

type
  /// <summary>Karte ATL-1 von „Offen“ nach „In Arbeit“ ziehen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeBoardMoveTests = class
  private
    FBench: TBoardBench;
    /// <summary>ATL-1 nach „In Arbeit“ ziehen und auf das Ende warten.</summary>
    procedure Drag;
    /// <summary>ATL-1 steht unter einer Zustandsmaschine; mit AWithTransition führt „Schließen“ weiter.</summary>
    procedure UseStateMachine(AWithTransition: Boolean);
  public
    /// <summary>Prüfbank mit geladenem Board.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Prüfbank freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gelungen: Kommentar geht mit, Meldung, danach lädt das Board neu.</summary>
    [Test]
    procedure MovesWithComment;
    /// <summary>Während des Schreibens steht die Karte schon in der Zielspalte, ein zweites Ziehen wartet.</summary>
    [Test]
    procedure ShowsTheCardAtOnce;
    /// <summary>„Nicht mehr fragen“ schaltet die Rückfrage ab.</summary>
    [Test]
    procedure DontAskAgain;
    /// <summary>Rückfrage abgelehnt: nichts geschieht.</summary>
    [Test]
    procedure RefusedQuestionWritesNothing;
    /// <summary>Abgelehnt oder abgebrochen: Die Karte springt zurück, die Statuszeile nennt den Grund.</summary>
    [Test]
    procedure FailureMovesTheCardBack;
    /// <summary>Verbietet der Workflow die Spalte, nennt die Statuszeile die erlaubten Übergänge.</summary>
    [Test]
    procedure WorkflowForbidsTheColumn;
    /// <summary>Lehnt der Server unter einer Zustandsmaschine ab, stehen die Übergänge dabei.</summary>
    [Test]
    procedure RejectionNamesTheTransitions;
    /// <summary>Ohne Verbindung ist das Ziehen gesperrt.</summary>
    [Test]
    procedure OfflineIsLocked;
    /// <summary>Dieselbe Spalte: ohne Meldung nichts.</summary>
    [Test]
    procedure SameColumnIsIgnored;
    /// <summary>Verschwindet die Karte während der Rückfrage, sagt es die Statuszeile.</summary>
    [Test]
    procedure VanishedCardIsReported;
    /// <summary>Ohne Token nach der Rückfrage: Grund in der Statuszeile, die Karte bleibt.</summary>
    [Test]
    procedure WithoutTokenNothingMoves;
    /// <summary>Wirft die Rückfrage, lässt sich danach wieder ziehen.</summary>
    [Test]
    procedure CrashedQuestionReleasesTheBoard;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.ScriptedTracker.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

const
  /// <summary>Spalten in SampleBoard.</summary>
  cOpenColumn = 0;
  cProgressColumn = 1;

{ TAtlasIdeBoardMoveTests }

procedure TAtlasIdeBoardMoveTests.Setup;
begin
  FBench := TBoardBench.Create;
  FBench.Load;
  FBench.Tracker.TakeLog;
end;

procedure TAtlasIdeBoardMoveTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TAtlasIdeBoardMoveTests.Drag;
begin
  FBench.View.Events.Move(0, cProgressColumn);
  FBench.Settle;
end;

procedure TAtlasIdeBoardMoveTests.UseStateMachine(AWithTransition: Boolean);
begin
  FBench.Tracker.Board.Cards[0].Workflow.StateMachine := True;
  FBench.Tracker.Board.Cards[0].Workflow.FieldId := '82-11';
  FBench.Tracker.Board.Cards[0].Workflow.Current := 'Open';
  if AWithTransition then
  begin
    FBench.Tracker.Board.Cards[0].Workflow.Transitions := [TAtlasTrackerTransition.Create('done', 'Done')];
  end;
  FBench.Load;
end;

procedure TAtlasIdeBoardMoveTests.MovesWithComment;
begin
  FBench.Window.Comment := 'Bitte prüfen';
  Drag;
  Assert.AreEqual('ATL-1 nach In Arbeit Bitte prüfen|Board /|', FBench.Tracker.TakeLog);
  Assert.AreEqual('ATL-1 → In Arbeit|', FBench.TakeLog);
end;

procedure TAtlasIdeBoardMoveTests.ShowsTheCardAtOnce;
begin
  FBench.View.Events.Move(0, cProgressColumn);
  Assert.AreEqual('In Progress', FBench.View.StateOf('ATL-1'));
  Assert.AreEqual('ATL-1 wird verschoben …', FBench.View.Status);
  FBench.View.Events.Move(1, cProgressColumn);
  Assert.AreEqual(1, FBench.Window.Asked, 'das zweite Ziehen wartet');
  FBench.Settle;
end;

procedure TAtlasIdeBoardMoveTests.DontAskAgain;
begin
  FBench.Window.DontAsk := True;
  Drag;
  Assert.IsFalse(TAtlasTrackerIssuesSettings.Current.IssuesBoardConfirmMove);
  Drag;
  Assert.AreEqual(1, FBench.Window.Asked);
end;

procedure TAtlasIdeBoardMoveTests.RefusedQuestionWritesNothing;
begin
  FBench.Window.Agrees := False;
  Drag;
  Assert.AreEqual('', FBench.Tracker.TakeLog);
  Assert.AreEqual('Open', FBench.View.StateOf('ATL-1'));
  FBench.Window.Agrees := True;
  Drag;
  Assert.AreEqual(2, FBench.Window.Asked, 'danach wieder frei');
end;

procedure TAtlasIdeBoardMoveTests.FailureMovesTheCardBack;
begin
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, '');
  Drag;
  Assert.AreEqual('Open', FBench.View.StateOf('ATL-1'));
  Assert.AreEqual('ATL-1 nicht verschoben: Keine Schreibrechte für ATL-1 (403).', FBench.View.Status);
  FBench.Tracker.Crashes := True;
  Drag;
  Assert.AreEqual('Open', FBench.View.StateOf('ATL-1'));
  Assert.AreEqual('ATL-1 nicht verschoben: Tracker nicht erreichbar.', FBench.View.Status);
  Assert.AreEqual('', FBench.TakeLog, 'keine Meldung');
end;

procedure TAtlasIdeBoardMoveTests.WorkflowForbidsTheColumn;
begin
  UseStateMachine(True);
  Drag;
  Assert.AreEqual('ATL-1 nicht nach „In Arbeit“ verschoben: Der Workflow von YouTrack erlaubt von „Open“ aus nur: ' +
    'Done.', FBench.View.Status);
  FBench.Tracker.Board.Cards[0].Workflow.Transitions := nil;
  UseStateMachine(False);
  Drag;
  Assert.AreEqual('ATL-1 bleibt in „Open“: Der Workflow von YouTrack erlaubt von hier aus keinen Wechsel.',
    FBench.View.Status);
  Assert.AreEqual(0, FBench.Window.Asked);
end;

procedure TAtlasIdeBoardMoveTests.RejectionNamesTheTransitions;
begin
  UseStateMachine(True);
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Invalid, 400, '');
  FBench.View.Events.Move(0, 2);
  FBench.Settle;
  Assert.AreEqual('ATL-1 nicht verschoben: Der Tracker lehnt die Änderung an ATL-1 ab (400). Von „Open“ aus erlaubt ' +
    'der Workflow von YouTrack: Done.', FBench.View.Status);
end;

procedure TAtlasIdeBoardMoveTests.OfflineIsLocked;
begin
  FBench.Tracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  FBench.Load;
  Drag;
  Assert.AreEqual('Ohne Verbindung zum Tracker lassen sich Karten nicht verschieben.', FBench.View.Status);
end;

procedure TAtlasIdeBoardMoveTests.SameColumnIsIgnored;
begin
  FBench.View.Events.Move(0, cOpenColumn);
  Assert.AreEqual('', FBench.View.Status);
  Assert.AreEqual(0, FBench.Window.Asked);
end;

procedure TAtlasIdeBoardMoveTests.VanishedCardIsReported;
begin
  FBench.Window.WhileAsking :=
    procedure
    begin
      FBench.Tracker.Board.Cards := Copy(FBench.Tracker.Board.Cards, 1, 3);
      FBench.Load;
    end;
  Drag;
  FBench.Window.WhileAsking := nil;
  Assert.AreEqual('ATL-1 nicht verschoben: Das Board wurde inzwischen neu geladen.', FBench.View.Status);
end;

procedure TAtlasIdeBoardMoveTests.WithoutTokenNothingMoves;
begin
  FBench.Transport := nil;
  Drag;
  Assert.AreEqual('ATL-1 nicht verschoben: Kein Tracker oder kein Token für dieses Projekt.', FBench.View.Status);
  Assert.AreEqual('Open', FBench.View.StateOf('ATL-1'));
end;

procedure TAtlasIdeBoardMoveTests.CrashedQuestionReleasesTheBoard;
var
  mRaised: Boolean;
begin
  FBench.Window.WhileAsking :=
    procedure
    begin
      raise ETrackerCrash.Create('Rückfrage');
    end;
  mRaised := False;
  try
    Drag;
  except
    on E: ETrackerCrash do
      mRaised := True;
  end;
  Assert.IsTrue(mRaised, 'der Fehler geht weiter');
  FBench.Window.WhileAsking := nil;
  Drag;
  Assert.AreEqual('ATL-1 → In Arbeit|', FBench.TakeLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeBoardMoveTests);

end.
