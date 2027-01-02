/// <summary>Tests zum Stand des Dialogs „Befehl auf mehrere Issues“ (#3804), ohne Fenster.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Plan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.Plan;

type
  /// <summary>Texte, Sperren, Obergrenze, Rückfrage und was nach dem Lauf ausgewählt bleibt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBulkDialogPlanTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Geprüfter Stand; jeder Test legt ihn an.</summary>
    FPlan: TAtlasBulkDialogPlan;
    /// <summary>Stand zu ACount ausgewählten Issues mit dem geprüften Befehl „tag x“.</summary>
    procedure Prepare(ACount: Integer);
    /// <summary>Lauf mit den Ergebnissen AOutcomes; fehlende sind nicht begonnen.</summary>
    procedure Finished(const AOutcomes: TArray<TAtlasBulkOutcome>);
  public
    /// <summary>Texte auf Deutsch.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stand freigeben, Sprache zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Anwenden geht erst, wenn genau dieser Text geprüft ist und gilt.</summary>
    [Test]
    procedure AppliesOnlyCheckedText;
    /// <summary>Zeile unter dem Feld: Wirkung, Fehler, Prüfung läuft, leer.</summary>
    [Test]
    procedure StatusFollowsText;
    /// <summary>Kopfzeile und Knopf mit einem und mit mehreren Issues, mit und ohne Abfrage.</summary>
    [Test]
    procedure HeadAndButtonCount;
    /// <summary>Über 50: Hinweis, 50 im Lauf, danach der Rest.</summary>
    [Test]
    procedure LimitSplitsRuns;
    /// <summary>Rückfrage mit höchstens fünf Kennungen und der Zahl der weiteren.</summary>
    [Test]
    procedure QuestionNamesKeys;
    /// <summary>Während des Laufs: Fortschritt, gesperrte Knöpfe, Anhalten.</summary>
    [Test]
    procedure RunningShowsProgress;
    /// <summary>Gemischtes Ergebnis: Zahlen, Zeilen und nur das Abgelehnte im nächsten Lauf.</summary>
    [Test]
    procedure MixedResultKeepsRejected;
    /// <summary>Unklare und nicht begonnene bleiben ausgewählt; die Rückfrage nennt die unklaren.</summary>
    [Test]
    procedure UnclearAndOpenRemain;
    /// <summary>Was schon so war, zählt für sich und ist wie ein geändertes erledigt.</summary>
    [Test]
    procedure UnchangedCountsApart;
    /// <summary>Alles geändert: kein weiterer Lauf, nichts bleibt ausgewählt.</summary>
    [Test]
    procedure AllChangedEndsIt;
    /// <summary>Ein Schritt meldet die Zeile des Issues, auch im zweiten Lauf.</summary>
    [Test]
    procedure StepFindsRow;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog,
  Atlas.IDE.Tracker.Issues.Hosting.BulkDialog.TestSupport;

const
  /// <summary>Befehl der Tests.</summary>
  cCommand = 'tag x';

{ TAtlasBulkDialogPlanTests }

procedure TAtlasBulkDialogPlanTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBulkDialogPlanTests.TearDown;
begin
  FreeAndNil(FPlan);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBulkDialogPlanTests.Prepare(ACount: Integer);
begin
  FreeAndNil(FPlan);
  FPlan := TAtlasBulkDialogPlan.Create(BulkRequest(ACount));
  FPlan.TakeCheck(ValidCheck(cCommand));
end;

procedure TAtlasBulkDialogPlanTests.Finished(const AOutcomes: TArray<TAtlasBulkOutcome>);
var
  mKeys: TArray<string>;
  mItems: TArray<TAtlasBulkItem>;
  mIndex: Integer;
begin
  mKeys := FPlan.Start;
  mItems := nil;
  SetLength(mItems, Length(mKeys));
  for mIndex := 0 to High(mKeys) do
  begin
    mItems[mIndex] := TAtlasBulkItem.Create(mKeys[mIndex]);
    if mIndex <= High(AOutcomes) then
    begin
      mItems[mIndex] := BulkItem(mKeys[mIndex], AOutcomes[mIndex]);
    end;
  end;
  FPlan.Finish(mItems);
end;

procedure TAtlasBulkDialogPlanTests.AppliesOnlyCheckedText;
begin
  FPlan := TAtlasBulkDialogPlan.Create(BulkRequest(3));
  Assert.IsFalse(FPlan.CanApply(''), 'leer');
  Assert.IsFalse(FPlan.CanApply(cCommand), 'ungeprüft');
  FPlan.TakeCheck(ValidCheck(cCommand));
  Assert.IsTrue(FPlan.CanApply(cCommand), 'geprüft');
  Assert.IsFalse(FPlan.CanApply('tag xy'), 'weitergetippt');
  FPlan.TakeCheck(BadCheck(cCommand, 'Falsch.'));
  Assert.IsFalse(FPlan.CanApply(cCommand), 'abgelehnt');
end;

procedure TAtlasBulkDialogPlanTests.StatusFollowsText;
begin
  Prepare(3);
  Assert.AreEqual('Sprint: „Sprint 12“, Zustand: „Offen“', FPlan.StatusText(cCommand));
  Assert.IsFalse(FPlan.IsProblem(cCommand));
  Assert.AreEqual('Der Befehl wird geprüft …', FPlan.StatusText('tag xy'));
  Assert.IsFalse(FPlan.IsProblem('tag xy'));
  Assert.AreEqual('', FPlan.StatusText(''));
  FPlan.TakeCheck(BadCheck('tag xy', '„xy“ kennt YouTrack nicht.'));
  Assert.AreEqual('„xy“ kennt YouTrack nicht.', FPlan.StatusText('tag xy'));
  Assert.IsTrue(FPlan.IsProblem('tag xy'));
end;

procedure TAtlasBulkDialogPlanTests.HeadAndButtonCount;
var
  mRequest: TAtlasBulkRequest;
begin
  Prepare(3);
  Assert.AreEqual('3 Issues aus „Mir zugewiesen“. Der Befehl gilt für alle, auch ohne Markierung.', FPlan.HeadText);
  Assert.AreEqual('Auf 3 Issues anwenden …', FPlan.ApplyCaption);
  Assert.AreEqual('Abbrechen', FPlan.CloseCaption);
  Prepare(1);
  Assert.AreEqual('1 Issue aus „Mir zugewiesen“', FPlan.HeadText);
  Assert.AreEqual('Auf 1 Issue anwenden …', FPlan.ApplyCaption);
  FreeAndNil(FPlan);
  mRequest := BulkRequest(2);
  mRequest.Source := '';
  FPlan := TAtlasBulkDialogPlan.Create(mRequest);
  Assert.AreEqual('2 Issues. Der Befehl gilt für alle, auch ohne Markierung.', FPlan.HeadText);
  Finished(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed));
  Assert.AreEqual('2 Issues', FPlan.HeadText, 'nur noch das übrige');
end;

procedure TAtlasBulkDialogPlanTests.LimitSplitsRuns;
var
  mOutcomes: TArray<TAtlasBulkOutcome>;
  mIndex: Integer;
begin
  Prepare(73);
  Assert.AreEqual('50 von 73 Issues: mehr ändert Atlas in einem Lauf nicht. Für den Rest den Befehl danach ' +
    'erneut ausführen.', FPlan.HeadText);
  Assert.AreEqual('Auf 50 Issues anwenden …', FPlan.ApplyCaption);
  Assert.AreEqual(50, Integer(Length(FPlan.Keys)));
  mOutcomes := nil;
  SetLength(mOutcomes, 50);
  for mIndex := 0 to High(mOutcomes) do
  begin
    mOutcomes[mIndex] := TAtlasBulkOutcome.Changed;
  end;
  Finished(mOutcomes);
  Assert.AreEqual('73 Issues aus „Mir zugewiesen“', FPlan.HeadText);
  Assert.AreEqual('Auf 23 Issues anwenden …', FPlan.ApplyCaption);
  Assert.AreEqual('ATL-51', FPlan.Keys[0]);
  Assert.AreEqual('50 geändert, 23 nicht begonnen. Die übrigen bleiben ausgewählt.', FPlan.SummaryText);
end;

procedure TAtlasBulkDialogPlanTests.QuestionNamesKeys;
const
  cNoUndo = sLineBreak + sLineBreak + 'Atlas kann das nicht rückgängig machen.';
begin
  Prepare(3);
  Assert.AreEqual('„tag x“ auf 3 Issues anwenden?' + sLineBreak + sLineBreak + 'ATL-1, ATL-2, ATL-3' + cNoUndo,
    FPlan.Question(cCommand));
  Prepare(1);
  Assert.AreEqual('„tag x“ auf 1 Issue anwenden?' + sLineBreak + sLineBreak + 'ATL-1' + cNoUndo,
    FPlan.Question(cCommand));
  Prepare(6);
  Assert.IsTrue(FPlan.Question(cCommand).Contains('ATL-1, ATL-2, ATL-3, ATL-4, ATL-5 und 1 weiteres' + cNoUndo));
  Prepare(73);
  Assert.IsTrue(FPlan.Question(cCommand).Contains('auf 50 Issues anwenden?'));
  Assert.IsTrue(FPlan.Question(cCommand).Contains('ATL-5 und 45 weitere'));
end;

procedure TAtlasBulkDialogPlanTests.RunningShowsProgress;
begin
  Prepare(12);
  Assert.AreEqual(12, Integer(Length(FPlan.Start)));
  Assert.IsTrue(FPlan.Running);
  Assert.IsFalse(FPlan.CanApply(cCommand), 'läuft schon');
  Assert.AreEqual('Anhalten', FPlan.CloseCaption);
  Assert.AreEqual('0 von 12', FPlan.ProgressText);
  FPlan.TakeStep(0, BulkItem('ATL-1', TAtlasBulkOutcome.Changed));
  FPlan.TakeStep(1, BulkItem('ATL-2', TAtlasBulkOutcome.Rejected));
  Assert.AreEqual('2 von 12', FPlan.ProgressText);
  Assert.AreEqual('Auf 12 Issues anwenden …', FPlan.ApplyCaption, 'zählt nicht mit');
  Assert.AreEqual('', FPlan.SummaryText);
  FPlan.Halt;
  Assert.AreEqual('Hält an …', FPlan.CloseCaption);
  Assert.IsTrue(FPlan.Halting);
end;

procedure TAtlasBulkDialogPlanTests.MixedResultKeepsRejected;
var
  mKeys: TArray<string>;
begin
  Prepare(3);
  Finished(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Changed,
    TAtlasBulkOutcome.Rejected));
  Assert.IsFalse(FPlan.Running);
  Assert.AreEqual('2 geändert, 1 abgelehnt. Das abgelehnte bleibt ausgewählt.', FPlan.SummaryText);
  Assert.AreEqual('Auf 1 Issue anwenden …', FPlan.ApplyCaption);
  Assert.AreEqual('Schließen', FPlan.CloseCaption);
  Assert.AreEqual('geändert', FPlan.ResultText(0, ''));
  Assert.AreEqual('abgelehnt: kein Schreibrecht', FPlan.ResultText(2, 'kein Schreibrecht'));
  Assert.AreEqual('abgelehnt', FPlan.ResultText(2, ''));
  mKeys := FPlan.Remaining;
  Assert.AreEqual(1, Integer(Length(mKeys)));
  Assert.AreEqual('ATL-3', mKeys[0]);
  Assert.IsTrue(FPlan.CanApply(cCommand), 'derselbe Befehl noch einmal');
end;

procedure TAtlasBulkDialogPlanTests.UnclearAndOpenRemain;
begin
  Prepare(4);
  Finished(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Unclear));
  Assert.AreEqual('1 geändert, 1 unklar, 2 nicht begonnen. Die übrigen bleiben ausgewählt.', FPlan.SummaryText);
  Assert.AreEqual('unklar: keine Antwort', FPlan.ResultText(1, 'keine Antwort'));
  Assert.AreEqual('', FPlan.ResultText(2, ''));
  Assert.AreEqual(3, Integer(Length(FPlan.Remaining)));
  Assert.IsTrue(FPlan.Question(cCommand).Contains('ATL-2, ATL-3, ATL-4' + sLineBreak +
    'Bei einem davon ist unklar, ob ein Befehl schon gewirkt hat.'));
  Finished(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Rejected, TAtlasBulkOutcome.Changed,
    TAtlasBulkOutcome.Rejected));
  Assert.AreEqual('2 geändert, 2 abgelehnt. Die abgelehnten bleiben ausgewählt.', FPlan.SummaryText);
end;

procedure TAtlasBulkDialogPlanTests.UnchangedCountsApart;
begin
  Prepare(3);
  Finished(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Unchanged,
    TAtlasBulkOutcome.Rejected));
  Assert.AreEqual('1 geändert, 1 unverändert, 1 abgelehnt. Das abgelehnte bleibt ausgewählt.', FPlan.SummaryText);
  Assert.AreEqual('war schon so', FPlan.ResultText(1, ''));
  Assert.AreEqual(1, Integer(Length(FPlan.Remaining)));
  Assert.AreEqual(1, Integer(Length(FPlan.Keys)));
  Finished(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Unchanged));
  Assert.IsFalse(FPlan.HasPending);
  Assert.AreEqual('1 geändert, 2 unverändert.', FPlan.SummaryText);
end;

procedure TAtlasBulkDialogPlanTests.AllChangedEndsIt;
begin
  Prepare(1);
  Assert.IsTrue(FPlan.HasPending);
  Finished(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed));
  Assert.AreEqual('1 geändert.', FPlan.SummaryText);
  Assert.IsFalse(FPlan.HasPending);
  Assert.IsFalse(FPlan.CanApply(cCommand));
  Assert.AreEqual(0, Integer(Length(FPlan.Remaining)));
end;

procedure TAtlasBulkDialogPlanTests.StepFindsRow;
begin
  Prepare(4);
  Finished(TArray<TAtlasBulkOutcome>.Create(TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Rejected,
    TAtlasBulkOutcome.Changed, TAtlasBulkOutcome.Rejected));
  FPlan.Start;
  Assert.AreEqual(1, FPlan.TakeStep(0, BulkItem('ATL-2', TAtlasBulkOutcome.Changed)));
  Assert.AreEqual(3, FPlan.TakeStep(1, BulkItem('ATL-4', TAtlasBulkOutcome.Rejected)));
  Assert.AreEqual(-1, FPlan.TakeStep(2, BulkItem('ATL-9', TAtlasBulkOutcome.Changed)), 'nicht im Lauf');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBulkDialogPlanTests);

end.
