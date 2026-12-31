/// <summary>Tests zum Ablauf des Dialogs „Befehl auf mehrere Issues“ (#3804) mit einer Sitzung ohne Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Flow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Flow,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.TestSupport;

type
  /// <summary>Prüfen, Anwenden, Anhalten und Schließen, gemessen an den Aufrufen der Sitzung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBulkDialogFlowTests = class
  private
    /// <summary>Sitzung, die der Test beantwortet.</summary>
    FSession: TFakeBulkSession;
    /// <summary>Hält FSession.</summary>
    FSessionRef: IAtlasBulkSession;
    /// <summary>Geprüfter Ablauf.</summary>
    FFlow: TAtlasBulkDialogFlow;
    /// <summary>Hält FFlow.</summary>
    FFlowRef: IAtlasQueryAssist;
    /// <summary>So oft kam OnChanged.</summary>
    FChanges: Integer;
    /// <summary>Gemeldete Zeilen, je mit Semikolon abgeschlossen.</summary>
    FRows: string;
    /// <summary>Zählt OnChanged.</summary>
    procedure CountChange(Sender: TObject);
    /// <summary>Merkt sich OnRow.</summary>
    procedure NoteRow(ARow: Integer);
    /// <summary>Tippt ACommand; die Prüfung wartet danach.</summary>
    procedure TypeCommand(const ACommand: string);
  public
    /// <summary>Ablauf zu drei Issues.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Ablauf und Sitzung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Antwort geht an das Feld und an den Stand.</summary>
    [Test]
    procedure CheckReachesFieldAndPlan;
    /// <summary>Ohne gültige Prüfung beginnt kein Lauf.</summary>
    [Test]
    procedure UncheckedCommandNeverRuns;
    /// <summary>Lauf mit Schritten und gemischtem Ergebnis; der zweite nimmt nur das Abgelehnte.</summary>
    [Test]
    procedure RunsAndRepeatsRejected;
    /// <summary>Während des Laufs prüft nichts; Anhalten geht einmal an die Sitzung.</summary>
    [Test]
    procedure HaltsOnce;
    /// <summary>Nach Detach kommt nichts mehr an.</summary>
    [Test]
    procedure DetachedFlowIsSilent;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.TestSupport;

{ TAtlasBulkDialogFlowTests }

procedure TAtlasBulkDialogFlowTests.Setup;
begin
  FChanges := 0;
  FRows := '';
  FSession := TFakeBulkSession.Create;
  FSessionRef := FSession;
  FFlow := TAtlasBulkDialogFlow.Create(BulkRequest(3), FSessionRef);
  FFlowRef := FFlow;
  FFlow.OnChanged := CountChange;
  FFlow.OnRow := NoteRow;
end;

procedure TAtlasBulkDialogFlowTests.TearDown;
begin
  FFlow.Detach;
  FFlow := nil;
  FFlowRef := nil;
  FSession := nil;
  FSessionRef := nil;
  FRows := '';
end;

procedure TAtlasBulkDialogFlowTests.CountChange(Sender: TObject);
begin
  Inc(FChanges);
end;

procedure TAtlasBulkDialogFlowTests.NoteRow(ARow: Integer);
begin
  FRows := FRows + FFlow.Plan.Items[ARow].Key + ';';
end;

procedure TAtlasBulkDialogFlowTests.TypeCommand(const ACommand: string);
begin
  FFlowRef.Ask(YouTrackTarget, ACommand, Length(ACommand), nil);
end;

procedure TAtlasBulkDialogFlowTests.CheckReachesFieldAndPlan;
var
  mAnswered: string;
begin
  mAnswered := '';
  FFlowRef.Ask(YouTrackTarget, 'tag x', 3,
    procedure(const AAnswer: TAtlasQueryAnswer)
    begin
      mAnswered := AAnswer.Text;
    end);
  Assert.AreEqual('check ATL-1,ATL-2,ATL-3: tag x|3', FSession.LastCall);
  Assert.AreEqual(0, FChanges);
  FSession.AnswerCheck(ValidCheck('tag x'));
  Assert.AreEqual('tag x', mAnswered);
  Assert.IsTrue(FFlow.Plan.CanApply('tag x'));
  Assert.AreEqual(1, FChanges);
  FFlowRef.Cancel;
  Assert.AreEqual('cancel', FSession.LastCall);
end;

procedure TAtlasBulkDialogFlowTests.UncheckedCommandNeverRuns;
begin
  FFlow.Apply('tag x');
  TypeCommand('tag x');
  FFlow.Apply('tag x');
  FSession.AnswerCheck(BadCheck('tag x', 'Falsch.'));
  FFlow.Apply('tag x');
  Assert.AreEqual('check ATL-1,ATL-2,ATL-3: tag x|5', FSession.LastCall);
  Assert.IsFalse(FFlow.Plan.Running);
end;

procedure TAtlasBulkDialogFlowTests.RunsAndRepeatsRejected;
begin
  TypeCommand('tag x');
  FSession.AnswerCheck(ValidCheck('tag x'));
  FFlow.Apply('tag x');
  Assert.AreEqual('run ATL-1,ATL-2,ATL-3: tag x', FSession.LastCall);
  Assert.IsTrue(FFlow.Plan.Running);
  FSession.Step(0, TAtlasBulkOutcome.Changed);
  FSession.Step(1, TAtlasBulkOutcome.Rejected);
  Assert.AreEqual('ATL-1;ATL-2;', FRows);
  Assert.AreEqual('Grund ATL-2', FFlow.ReasonOf(1));
  FSession.Finish(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Rejected,
    TAtlasBulkOutcome.Changed));
  Assert.IsFalse(FFlow.Plan.Running);
  Assert.AreEqual('check ATL-2: tag x|5', FSession.LastCall, 'der nächste Lauf nimmt andere Issues');
  FFlow.Apply('tag x');
  Assert.IsFalse(FFlow.Plan.Running, 'noch nicht geprüft');
  FSession.AnswerCheck(ValidCheck('tag x'));
  FFlow.Apply('tag x');
  Assert.AreEqual('run ATL-2: tag x', FSession.LastCall);
  FSession.Step(0, TAtlasBulkOutcome.Changed);
  FSession.Finish(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed));
  Assert.IsFalse(FFlow.Plan.HasPending);
  Assert.AreEqual('run ATL-2: tag x', FSession.LastCall, 'nichts mehr zu prüfen');
end;

procedure TAtlasBulkDialogFlowTests.HaltsOnce;
var
  mCalls: Integer;
begin
  FFlow.StopRun;
  Assert.AreEqual('', FSession.LastCall, 'ohne Lauf');
  TypeCommand('tag x');
  FSession.AnswerCheck(ValidCheck('tag x'));
  FFlow.Apply('tag x');
  mCalls := Length(FSession.Calls);
  TypeCommand('tag y');
  FFlow.StopRun;
  FFlow.StopRun;
  Assert.AreEqual(mCalls + 1, Integer(Length(FSession.Calls)));
  Assert.AreEqual('halt', FSession.LastCall);
  Assert.IsTrue(FFlow.Plan.Halting);
  FSession.Finish(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed));
  Assert.IsFalse(FFlow.Plan.Running);
  Assert.AreEqual('check ATL-2,ATL-3: tag x|5', FSession.LastCall);
end;

procedure TAtlasBulkDialogFlowTests.DetachedFlowIsSilent;
var
  mChanges: Integer;
begin
  TypeCommand('tag x');
  FSession.AnswerCheck(ValidCheck('tag x'));
  FFlow.Apply('tag x');
  mChanges := FChanges;
  FFlow.Detach;
  Assert.AreEqual('halt', FSession.LastCall);
  FSession.Step(0, TAtlasBulkOutcome.Changed);
  FSession.Finish(nil);
  FFlow.Apply('tag x');
  TypeCommand('tag y');
  Assert.AreEqual(mChanges, FChanges);
  Assert.AreEqual('', FRows);
  Assert.AreEqual('halt', FSession.LastCall);
  Assert.AreEqual('', FFlow.ReasonOf(0));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBulkDialogFlowTests);

end.
