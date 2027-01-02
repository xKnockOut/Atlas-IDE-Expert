/// <summary>Tests zum Dialog „Befehl auf mehrere Issues“ (#3804) mit einer Sitzung ohne Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.TestSupport;

type
  /// <summary>Was der Dialog zeigt und wann er schreibt, gemessen an Steuerelementen und Sitzung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBulkCommandDialogTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Sitzung, die der Test beantwortet.</summary>
    FSession: TFakeBulkSession;
    /// <summary>Hält FSession.</summary>
    FSessionRef: IAtlasBulkSession;
    /// <summary>Geprüfter Dialog zu drei Issues.</summary>
    FDialog: TAtlasBulkCommandDialog;
    /// <summary>Text der letzten Rückfrage.</summary>
    FQuestion: string;
    /// <summary>Antwort auf die Rückfrage.</summary>
    FAnswer: Boolean;
    /// <summary>Beantwortet die Rückfrage AQuestion mit FAnswer.</summary>
    function AnswerQuestion(AQuestion: string): Boolean;
    /// <summary>Ersetzt den Dialog durch einen zu ARequest.</summary>
    procedure Open(const ARequest: TAtlasBulkRequest);
    /// <summary>Tippt ACommand. Der Dialog ist nicht gezeigt und hat keinen Fokus: Das Feld fragt nicht von
    /// selbst.</summary>
    procedure TypeCommand(const ACommand: string);
    /// <summary>Tippt ACommand und beantwortet die Prüfung mit „gilt“.</summary>
    procedure TypeValid(const ACommand: string);
    /// <summary>Beginnt den Lauf mit „tag x“ über den Knopf.</summary>
    procedure StartRun;
    /// <summary>Beendet den Lauf mit AOutcomes und meldet vorher jeden Schritt.</summary>
    procedure FinishRun(const AOutcomes: TArray<TAtlasBulkOutcome>);
    /// <summary>Kennungen der ausgewählten Zeilen, je mit Semikolon abgeschlossen.</summary>
    function SelectedKeys: string;
    /// <summary>Ergebnis der Zeile ARow in der Liste.</summary>
    function ResultOf(ARow: Integer): string;
  public
    /// <summary>Deutscher Dialog zu drei Issues.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Dialog und Sitzung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vor der ersten Eingabe: Auswahl, leere Ergebnisse, nichts anzuwenden.</summary>
    [Test]
    procedure StartsWithSelection;
    /// <summary>Das Feld nennt je Tracker ein Beispiel; über der Obergrenze sagt der Kopf das.</summary>
    [Test]
    procedure HintAndHeadFollowRequest;
    /// <summary>Nur ein geprüfter, gültiger Befehl lässt sich anwenden.</summary>
    [Test]
    procedure ApplyNeedsValidCheck;
    /// <summary>„Nein“ schreibt nichts.</summary>
    [Test]
    procedure RefusedQuestionWritesNothing;
    /// <summary>Während des Laufs: Feld gesperrt, Fortschritt, Ergebnis je Zeile.</summary>
    [Test]
    procedure ShowsProgress;
    /// <summary>Nach dem Lauf bleibt das Abgelehnte ausgewählt und lässt sich erneut anwenden.</summary>
    [Test]
    procedure KeepsRejectedSelected;
    /// <summary>Alles geändert: nichts mehr anzuwenden, nichts mehr ausgewählt.</summary>
    [Test]
    procedure AllChangedLeavesNothing;
    /// <summary>Schließen während des Laufs hält zuerst an.</summary>
    [Test]
    procedure ClosingHaltsFirst;
    /// <summary>Enter und Esc schreiben nie.</summary>
    [Test]
    procedure EnterMeansCancel;
    /// <summary>Der Hinweis einer Zeile nennt Titel und Grund ungekürzt.</summary>
    [Test]
    procedure InfoTipShowsWholeRow;
    /// <summary>Abgelehntes steht in der Fehlerfarbe, in ausgewählten Zeilen in der Farbe der Auswahl.</summary>
    [Test]
    procedure RejectedIsColored;
    /// <summary>Antworten nach dem Freigeben erreichen nichts mehr.</summary>
    [Test]
    procedure LateAnswersAreHarmless;
  end;

implementation

uses
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Contract;

{ TAtlasBulkCommandDialogTests }

procedure TAtlasBulkCommandDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FQuestion := '';
  FAnswer := True;
  FSession := TFakeBulkSession.Create;
  FSessionRef := FSession;
  FDialog := nil;
  Open(BulkRequest(3));
  // Lage und Fokus stehen erst im gezeigten Fenster fest.
  FDialog.Show;
end;

procedure TAtlasBulkCommandDialogTests.TearDown;
begin
  FDialog.Free;
  FDialog := nil;
  FSession := nil;
  FSessionRef := nil;
  FQuestion := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasBulkCommandDialogTests.AnswerQuestion(AQuestion: string): Boolean;
begin
  FQuestion := AQuestion;
  Result := FAnswer;
end;

procedure TAtlasBulkCommandDialogTests.Open(const ARequest: TAtlasBulkRequest);
begin
  FDialog.Free;
  FDialog := TAtlasBulkCommandDialog.CreateDialog(nil, ARequest, FSessionRef);
  FDialog.Confirm := AnswerQuestion;
  FDialog.Parts.Command.RequestDelay := 0;
end;

procedure TAtlasBulkCommandDialogTests.TypeCommand(const ACommand: string);
begin
  FDialog.Parts.Command.Text := ACommand;
  FDialog.Parts.Command.SelStart := Length(ACommand);
  FDialog.Parts.Command.Check;
end;

procedure TAtlasBulkCommandDialogTests.TypeValid(const ACommand: string);
begin
  TypeCommand(ACommand);
  FSession.AnswerCheck(ValidCheck(ACommand));
end;

procedure TAtlasBulkCommandDialogTests.StartRun;
begin
  TypeValid('tag x');
  FDialog.Parts.Apply.Click;
end;

procedure TAtlasBulkCommandDialogTests.FinishRun(const AOutcomes: TArray<TAtlasBulkOutcome>);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AOutcomes) do
  begin
    FSession.Step(mIndex, AOutcomes[mIndex]);
  end;
  FSession.Finish(AOutcomes);
end;

function TAtlasBulkCommandDialogTests.SelectedKeys: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to FDialog.Parts.List.Items.Count - 1 do
  begin
    if FDialog.Parts.List.Items[mIndex].Selected then
    begin
      Result := Result + FDialog.Parts.List.Items[mIndex].Caption + ';';
    end;
  end;
end;

function TAtlasBulkCommandDialogTests.ResultOf(ARow: Integer): string;
begin
  Result := FDialog.Parts.List.Items[ARow].SubItems[1];
end;

procedure TAtlasBulkCommandDialogTests.StartsWithSelection;
begin
  Assert.AreEqual('Befehl auf mehrere Issues', FDialog.Caption);
  Assert.StartsWith('3 Issues aus „Mir zugewiesen“. ', FDialog.Parts.Head.Caption);
  Assert.AreEqual(3, Integer(FDialog.Parts.List.Items.Count));
  Assert.AreEqual('ATL-2', FDialog.Parts.List.Items[1].Caption);
  Assert.AreEqual('Titel 2', FDialog.Parts.List.Items[1].SubItems[0]);
  Assert.AreEqual('', ResultOf(1));
  Assert.IsTrue(FDialog.ActiveControl = FDialog.Parts.Command, 'Fokus im Feld');
  Assert.AreEqual('Auf 3 Issues anwenden …', FDialog.Parts.Apply.Caption);
  Assert.IsFalse(FDialog.Parts.Apply.Enabled);
  Assert.AreEqual('Abbrechen', FDialog.Parts.Close.Caption);
  Assert.IsFalse(FDialog.Parts.Progress.Visible);
  Assert.IsFalse(FDialog.Parts.Steps.Visible);
  Assert.IsTrue(FDialog.Parts.Apply.Left < FDialog.Parts.Close.Left, '„Anwenden“ links von „Abbrechen“');
  Assert.AreEqual(3, Integer(Length(FDialog.Outcome.Stay)));
  Assert.AreEqual('', FDialog.Outcome.Summary, 'ohne Lauf kein Ergebnis');
end;

procedure TAtlasBulkCommandDialogTests.HintAndHeadFollowRequest;
var
  mRequest: TAtlasBulkRequest;
begin
  Assert.AreEqual('z. B. Zustand Zurückgestellt', FDialog.Parts.Command.TextHint);
  mRequest := BulkRequest(cAtlasBulkMaxIssues + 7);
  mRequest.Target.Provider := TAtlasTrackerTarget.cGitHub;
  Open(mRequest);
  Assert.StartsWith('z. B. label:bug', FDialog.Parts.Command.TextHint);
  Assert.StartsWith('50 von 57 Issues: ', FDialog.Parts.Head.Caption);
  Assert.AreEqual('Auf 50 Issues anwenden …', FDialog.Parts.Apply.Caption);
end;

procedure TAtlasBulkCommandDialogTests.ApplyNeedsValidCheck;
begin
  TypeCommand('Zustand Offn');
  Assert.AreEqual('check ATL-1,ATL-2,ATL-3: Zustand Offn|12', FSession.LastCall);
  Assert.AreEqual('Der Befehl wird geprüft …', FDialog.Parts.Status.Caption);
  Assert.IsFalse(FDialog.Parts.Apply.Enabled, 'noch nicht geprüft');
  FSession.AnswerCheck(BadCheck('Zustand Offn', '„Offn“ gibt es nicht.'));
  Assert.AreEqual('„Offn“ gibt es nicht.', FDialog.Parts.Status.Caption);
  Assert.AreEqual<TAtlasSignalKind>(TAtlasSignalKind.Error, FDialog.Parts.Status.Kind);
  Assert.IsFalse(FDialog.Parts.Apply.Enabled);
  TypeValid('Zustand Offen');
  Assert.AreEqual('Sprint: „Sprint 12“, Zustand: „Offen“', FDialog.Parts.Status.Caption);
  Assert.AreEqual<TAtlasSignalKind>(TAtlasSignalKind.Info, FDialog.Parts.Status.Kind);
  Assert.IsTrue(FDialog.Parts.Apply.Enabled);
  FDialog.Parts.Command.Text := '';
  Assert.AreEqual('', FDialog.Parts.Status.Caption);
  Assert.IsFalse(FDialog.Parts.Apply.Enabled, 'leer');
end;

procedure TAtlasBulkCommandDialogTests.RefusedQuestionWritesNothing;
begin
  FAnswer := False;
  StartRun;
  Assert.StartsWith('„tag x“ auf 3 Issues anwenden?', FQuestion);
  Assert.Contains(FQuestion, 'ATL-1, ATL-2, ATL-3');
  Assert.Contains(FQuestion, 'nicht rückgängig');
  Assert.StartsWith('check ', FSession.LastCall);
  Assert.IsTrue(FDialog.Parts.Apply.Enabled, 'bleibt anwendbar');
  Assert.IsTrue(FDialog.CloseQuery);
end;

procedure TAtlasBulkCommandDialogTests.ShowsProgress;
begin
  StartRun;
  Assert.AreEqual('run ATL-1,ATL-2,ATL-3: tag x', FSession.LastCall);
  Assert.IsFalse(FDialog.Parts.Command.Enabled);
  Assert.IsFalse(FDialog.Parts.Apply.Enabled);
  Assert.AreEqual('Anhalten', FDialog.Parts.Close.Caption);
  Assert.IsTrue(FDialog.ActiveControl = FDialog.Parts.Close, 'Fokus nicht im gesperrten Feld');
  Assert.IsTrue(FDialog.Parts.Progress.Visible);
  Assert.IsFalse(FDialog.Parts.Summary.Visible);
  Assert.AreEqual('0 von 3', FDialog.Parts.Steps.Caption);
  FSession.Step(0, TAtlasBulkOutcome.Changed);
  FSession.Step(1, TAtlasBulkOutcome.Rejected);
  Assert.AreEqual('2 von 3', FDialog.Parts.Steps.Caption);
  Assert.AreEqual(3, Integer(FDialog.Parts.Progress.Max));
  Assert.AreEqual(2, Integer(FDialog.Parts.Progress.Position));
  Assert.AreEqual('geändert', ResultOf(0));
  Assert.AreEqual('abgelehnt: Grund ATL-2', ResultOf(1));
  Assert.AreEqual('', ResultOf(2));
end;

procedure TAtlasBulkCommandDialogTests.KeepsRejectedSelected;
begin
  StartRun;
  FinishRun(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Rejected, TAtlasBulkOutcome.Changed,
    TAtlasBulkOutcome.Rejected));
  Assert.AreEqual('1 geändert, 2 abgelehnt. Die abgelehnten bleiben ausgewählt.', FDialog.Parts.Summary.Caption);
  Assert.IsTrue(FDialog.Parts.Summary.Visible);
  Assert.IsFalse(FDialog.Parts.Progress.Visible);
  Assert.AreEqual('ATL-1;ATL-3;', SelectedKeys);
  Assert.AreEqual('Schließen', FDialog.Parts.Close.Caption);
  Assert.IsTrue(FDialog.Parts.Command.Enabled);
  Assert.AreEqual('Auf 2 Issues anwenden …', FDialog.Parts.Apply.Caption);
  Assert.IsFalse(FDialog.Parts.Apply.Enabled, 'für die übrigen noch nicht geprüft');
  FSession.AnswerCheck(ValidCheck('tag x'));
  FDialog.Parts.Apply.Click;
  Assert.AreEqual('run ATL-1,ATL-3: tag x', FSession.LastCall);
  Assert.AreEqual('', SelectedKeys);
end;

procedure TAtlasBulkCommandDialogTests.AllChangedLeavesNothing;
begin
  StartRun;
  FinishRun(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Changed,
    TAtlasBulkOutcome.Changed));
  Assert.AreEqual('3 geändert.', FDialog.Parts.Summary.Caption);
  Assert.IsFalse(FDialog.Parts.Apply.Visible);
  Assert.AreEqual('', SelectedKeys);
  Assert.AreEqual(0, Integer(Length(FDialog.Outcome.Stay)));
end;

procedure TAtlasBulkCommandDialogTests.ClosingHaltsFirst;
begin
  StartRun;
  Assert.IsFalse(FDialog.CloseQuery);
  Assert.AreEqual('halt', FSession.LastCall);
  Assert.AreEqual('Hält an …', FDialog.Parts.Close.Caption);
  Assert.IsFalse(FDialog.Parts.Close.Enabled);
  Assert.IsFalse(FDialog.CloseQuery, 'das Issue wird noch geschrieben');
  FinishRun(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed));
  Assert.IsTrue(FDialog.CloseQuery);
  Assert.IsTrue(FDialog.Parts.Close.Enabled);
  Assert.AreEqual('1 geändert, 2 nicht begonnen. Die übrigen bleiben ausgewählt.', FDialog.Parts.Summary.Caption);
  Assert.AreEqual(2, Integer(Length(FDialog.Outcome.Stay)));
  Assert.AreEqual(FDialog.Parts.Summary.Caption, FDialog.Outcome.Summary);
end;

procedure TAtlasBulkCommandDialogTests.EnterMeansCancel;
begin
  Assert.IsTrue(FDialog.Parts.Close.Default, 'Enter');
  Assert.IsTrue(FDialog.Parts.Close.Cancel, 'Esc');
  Assert.IsFalse(FDialog.Parts.Apply.Default);
end;

procedure TAtlasBulkCommandDialogTests.InfoTipShowsWholeRow;
var
  mTip: string;
begin
  StartRun;
  FSession.Step(0, TAtlasBulkOutcome.Rejected);
  mTip := '';
  FDialog.Parts.List.OnInfoTip(FDialog.Parts.List, FDialog.Parts.List.Items[0], mTip);
  Assert.AreEqual('ATL-1 Titel 1' + sLineBreak + 'abgelehnt: Grund ATL-1', mTip);
  FDialog.Parts.List.OnInfoTip(FDialog.Parts.List, FDialog.Parts.List.Items[1], mTip);
  Assert.AreEqual('ATL-2 Titel 2', mTip);
end;

procedure TAtlasBulkCommandDialogTests.RejectedIsColored;
var
  mList: TAtlasListView;
  mDraws: Boolean;
begin
  StartRun;
  FSession.Step(0, TAtlasBulkOutcome.Rejected);
  mList := FDialog.Parts.List;
  mDraws := False;
  mList.OnCustomDrawSubItem(mList, mList.Items[0], 2, [], mDraws);
  Assert.IsTrue(mDraws, 'die VCL schreibt den Text');
  Assert.AreEqual(Integer(TAtlasUiTheme.TextColor(TAtlasSignalKind.Error)), Integer(mList.Canvas.Font.Color));
  mList.Items[0].Selected := True;
  mList.OnCustomDrawSubItem(mList, mList.Items[0], 2, [], mDraws);
  Assert.AreNotEqual(Integer(TAtlasUiTheme.TextColor(TAtlasSignalKind.Error)), Integer(mList.Canvas.Font.Color));
end;

procedure TAtlasBulkCommandDialogTests.LateAnswersAreHarmless;
begin
  StartRun;
  FDialog.Free;
  FDialog := nil;
  Assert.AreEqual('halt', FSession.LastCall);
  FinishRun(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed));
  Assert.AreEqual('halt', FSession.LastCall);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBulkCommandDialogTests);

end.
