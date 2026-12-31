unit Atlas.IDE.Tracker.Issues.Internals.FieldState.Tests;

// Stand der Feldleiste zum gezeigten Issue (#2434): gesperrt, bis die Felder frisch gelesen sind, ein Schreiben je
// Issue, geschriebener Wert und Ablehnung am richtigen Feld. Ein laufendes Schreiben gehört seinem Issue, auch wenn
// inzwischen ein anderes gezeigt wird.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Internals.FieldState;

type
  /// <summary>Stand der Feldleiste ohne Fenster und Tracker.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueFieldStateTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Prüfling.</summary>
    FState: TAtlasIssueFieldState;
    /// <summary>Zeile des Felds AFieldId ohne ausgeblendete Felder und ohne Sperre von außen.</summary>
    function Row(const AFieldId: string): TAtlasIssueFieldRow;
    /// <summary>Lässt sich das Feld AFieldId gerade ändern?</summary>
    function Editable(const AFieldId: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Dasselbe Issue behält seine Felder, ein anderes beginnt leer.</summary>
    [Test]
    procedure OnlyAnotherIssueForgets;
    /// <summary>Mit Grund gelesen: alles gesperrt; ohne Grund frei; danach wieder gesperrt.</summary>
    [Test]
    procedure ReasonLocksEveryField;
    /// <summary>Die Sperre von außen nennt Tracker, Kennung und Feld.</summary>
    [Test]
    procedure OuterLockKnowsTheIssue;
    /// <summary>Laden abgebrochen: Frisch gelesene Felder bleiben änderbar, nur das nach einem Übergang gesperrte
    /// nennt den neuen Grund; nachzuholen ist das Lesen genau einmal.</summary>
    [Test]
    procedure CancelledLoadKeepsFreshFields;
    /// <summary>Abgebrochen, solange die Felder gesperrt sind: der neue Grund. Jedes Lesen und jede Sperre erledigen
    /// das Nachholen.</summary>
    [Test]
    procedure CancelledLoadOfLockedFields;
    /// <summary>Solange geschrieben wird, lässt sich kein Feld des Issues öffnen; das andere Issue ist frei.</summary>
    [Test]
    procedure WritingBelongsToItsIssue;
    /// <summary>Geschriebene Werte stehen sofort da, ohne das Blatt des Lesers zu ändern.</summary>
    [Test]
    procedure WrittenValueIsShownAtOnce;
    /// <summary>Nach einem Übergang ist nur dieses Feld gesperrt, bis die neuen Übergänge gelesen sind.</summary>
    [Test]
    procedure StateMachineWaitsForNewTransitions;
    /// <summary>Nach einem Wechsel des Projekts gehört das ganze Blatt zur alten Kennung.</summary>
    [Test]
    procedure MovedIssueIsLocked;
    /// <summary>Die Ablehnung steht am Feld, bis sie gelöscht wird oder ein anderes Issue kommt.</summary>
    [Test]
    procedure RejectionStaysAtTheField;
    /// <summary>Unklar, ob die Änderung angekommen ist: Die Meldung bleibt, bis ein frisches Lesen den neuen Wert
    /// zeigt; dann ist auch der Kommentar geschrieben.</summary>
    [Test]
    procedure DoubtEndsWithTheNextReading;
    /// <summary>Der Kommentar gehört zu einem Feld des gezeigten Issues, bis dessen Änderung geschrieben ist.</summary>
    [Test]
    procedure CommentIsKeptUntilItIsWritten;
    /// <summary>Geprüft wird nach der Art des Felds; ein unbekanntes Feld hat nichts zu beanstanden.</summary>
    [Test]
    procedure InputIsCheckedForItsField;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

/// <summary>Issue AKey im Tracker der Tests.</summary>
function Entry(const AKey: string): TAtlasIssueHistoryEntry;
begin
  Result := TAtlasIssueHistoryEntry.Create(TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud',
    'ATL', ''), AKey);
end;

/// <summary>Priorität „Hoch“, Punkte 12 und Status „In Arbeit“ mit einem Übergang.</summary>
function Sheet: TAtlasIssueFieldSheet;
begin
  Result := Default(TAtlasIssueFieldSheet);
  Result.Key := 'ATL-1';
  SetLength(Result.Fields, 3);
  Result.Fields[0].Id := 'prio';
  Result.Fields[0].Name := 'Priorität';
  Result.Fields[0].Kind := TAtlasIssueFieldType.Choice;
  Result.Fields[0].Values := [TAtlasIssueFieldValue.Create('67-1', 'Hoch')];
  Result.Fields[1].Id := 'points';
  Result.Fields[1].Name := 'Punkte';
  Result.Fields[1].Kind := TAtlasIssueFieldType.Whole;
  Result.Fields[1].Raw := '12';
  Result.Fields[1].Shown := '12 P';
  Result.Fields[2].Id := 'state';
  Result.Fields[2].Name := 'Status';
  Result.Fields[2].Kind := TAtlasIssueFieldType.StateMachine;
  Result.Fields[2].Values := [TAtlasIssueFieldValue.Create('69-1', 'In Arbeit')];
  Result.Fields[2].Events := [TAtlasTrackerTransition.Create('fertig', 'Fertigstellen')];
end;

/// <summary>Änderung am Feld ASheet.Fields[AIndex] ohne neue Werte.</summary>
function Change(const ASheet: TAtlasIssueFieldSheet; AIndex: Integer): TAtlasIssueFieldChange;
begin
  Result := Default(TAtlasIssueFieldChange);
  Result.Field := ASheet.Fields[AIndex];
end;

{ TAtlasIssueFieldStateTests }

procedure TAtlasIssueFieldStateTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FState := TAtlasIssueFieldState.Create;
end;

procedure TAtlasIssueFieldStateTests.TearDown;
begin
  FState.Free;
  FState := nil;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasIssueFieldStateTests.Row(const AFieldId: string): TAtlasIssueFieldRow;
var
  mRow: TAtlasIssueFieldRow;
begin
  Result := Default(TAtlasIssueFieldRow);
  for mRow in FState.Rows(nil, nil) do
  begin
    if mRow.Id = AFieldId then
    begin
      Result := mRow;
    end;
  end;
  Assert.AreEqual(AFieldId, Result.Id);
end;

function TAtlasIssueFieldStateTests.Editable(const AFieldId: string): Boolean;
var
  mField: TAtlasIssueField;
begin
  Result := FState.Editable(AFieldId, nil, mField);
end;

procedure TAtlasIssueFieldStateTests.OnlyAnotherIssueForgets;
begin
  Assert.IsFalse(FState.HasEntry);
  Assert.IsFalse(FState.Shows(Entry('')), 'ohne Issue wird keins gezeigt');
  Assert.IsTrue(FState.Select(Entry('ATL-1')));
  FState.Show(Sheet, '');
  Assert.IsFalse(FState.Select(Entry('atl-1')), 'dasselbe');
  Assert.IsTrue(FState.HasSheet);
  Assert.IsTrue(FState.Shows(Entry('ATL-1')));
  Assert.IsTrue(FState.Select(Entry('ATL-2')));
  Assert.IsFalse(FState.HasSheet);
  Assert.IsFalse(FState.Shows(Entry('ATL-1')));
  Assert.AreEqual(0, Integer(Length(FState.Rows(nil, nil))));
  Assert.IsFalse(Editable('prio'));
end;

procedure TAtlasIssueFieldStateTests.ReasonLocksEveryField;
begin
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, 'Wird geladen …');
  Assert.IsTrue(Row('prio').Locked);
  Assert.AreEqual('Wird geladen …', Row('prio').Hint);
  Assert.IsFalse(Editable('prio'));
  FState.Show(Sheet, '');
  Assert.IsFalse(Row('prio').Locked);
  Assert.IsTrue(Editable('prio'));
  Assert.IsFalse(Editable('gibt es nicht'));
  Assert.AreEqual('', FState.Blocked('prio', nil));
  Assert.AreEqual('Das Issue hat dieses Feld nicht mehr.', FState.Blocked('gibt es nicht', nil));
  FState.Lock('Ohne Netz');
  Assert.AreEqual('Ohne Netz', FState.Reason);
  Assert.AreEqual('Ohne Netz', Row('points').Hint);
  Assert.AreEqual('Hoch', Row('prio').Text, 'die Werte bleiben stehen');
end;

procedure TAtlasIssueFieldStateTests.OuterLockKnowsTheIssue;
var
  mLock: TAtlasIssueFieldsLock;
  mField: TAtlasIssueField;
begin
  mLock :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string; const AField: TAtlasIssueField): string
    begin
      Result := '';
      if AField.Id = 'prio' then
      begin
        Result := ATarget.Project + ' ' + AKey;
      end;
    end;
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  Assert.AreEqual('ATL ATL-1', FState.Rows(nil, mLock)[0].Hint);
  Assert.IsFalse(FState.Editable('prio', mLock, mField));
  Assert.IsTrue(FState.Editable('points', mLock, mField));
  Assert.AreEqual('12', mField.Raw);
  FState.Lock('Ohne Netz');
  Assert.AreEqual('Ohne Netz', FState.Rows(nil, mLock)[0].Hint, 'der Grund des Issues geht vor');
end;

procedure TAtlasIssueFieldStateTests.CancelledLoadKeepsFreshFields;
var
  mChange: TAtlasIssueFieldChange;
begin
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  Assert.IsFalse(FState.TakeMissed);
  mChange := Change(Sheet, 2);
  mChange.Event := mChange.Field.Events[0];
  FState.Apply(mChange, False);
  FState.LoadCancelled('Nicht geladen');
  Assert.IsTrue(Editable('prio'));
  Assert.AreEqual('Nicht geladen', Row('state').Hint);
  Assert.IsTrue(FState.TakeMissed);
  Assert.IsFalse(FState.TakeMissed, 'nur einmal');
  FState.LoadCancelled('Nicht geladen');
  FState.Select(Entry('ATL-2'));
  Assert.IsFalse(FState.TakeMissed, 'gehörte zum anderen Issue');
end;

procedure TAtlasIssueFieldStateTests.CancelledLoadOfLockedFields;
begin
  FState.Select(Entry('ATL-1'));
  FState.LoadCancelled('Nicht geladen');
  Assert.AreEqual('Nicht geladen', FState.Reason, 'noch ohne Felder');
  FState.Show(Sheet, 'Wird geladen …');
  Assert.IsFalse(FState.TakeMissed);
  FState.LoadCancelled('Nicht geladen');
  Assert.AreEqual('Nicht geladen', Row('prio').Hint);
  Assert.IsFalse(Editable('prio'));
  FState.Lock('Ohne Netz');
  Assert.IsFalse(FState.TakeMissed);
end;

procedure TAtlasIssueFieldStateTests.WritingBelongsToItsIssue;
begin
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  FState.WriteStarted('prio');
  Assert.IsTrue(Row('prio').Busy);
  Assert.IsFalse(Row('points').Busy);
  Assert.IsFalse(Editable('prio'));
  Assert.IsFalse(Editable('points'), 'ein Schreiben je Issue');
  Assert.IsFalse(Row('prio').Locked);
  Assert.IsTrue(Row('points').Locked, 'die anderen sehen auch so aus');
  Assert.AreEqual('Am Issue wird gerade ein Feld gespeichert.', Row('points').Hint);
  Assert.AreEqual(Row('points').Hint, FState.Blocked('points', nil));
  Assert.AreEqual(Row('points').Hint, FState.Blocked('prio', nil), 'das Feld selbst auch nicht');
  FState.Select(Entry('ATL-2'));
  FState.Show(Sheet, '');
  Assert.IsFalse(Row('prio').Busy);
  Assert.IsTrue(Editable('prio'));
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  Assert.IsTrue(Row('prio').Busy, 'zurück beim Issue');
  FState.WriteFinished(Entry('ATL-1'));
  Assert.IsFalse(Row('prio').Busy);
  Assert.IsTrue(Editable('points'));
end;

procedure TAtlasIssueFieldStateTests.WrittenValueIsShownAtOnce;
var
  mSheet: TAtlasIssueFieldSheet;
  mChange: TAtlasIssueFieldChange;
begin
  mSheet := Sheet;
  FState.Select(Entry('ATL-1'));
  FState.Show(mSheet, '');
  mChange := Change(mSheet, 0);
  mChange.Values := [TAtlasIssueFieldValue.Create('67-2', 'Niedrig')];
  FState.Apply(mChange, False);
  Assert.AreEqual('Niedrig', Row('prio').Text);
  Assert.AreEqual('Hoch', mSheet.Fields[0].Values[0].Name, 'das Blatt des Lesers');
  mChange := Change(mSheet, 1);
  mChange.Raw := '13';
  FState.Apply(mChange, False);
  Assert.AreEqual('13', Row('points').Text);
  Assert.IsTrue(Editable('points'));
end;

procedure TAtlasIssueFieldStateTests.StateMachineWaitsForNewTransitions;
var
  mChange: TAtlasIssueFieldChange;
begin
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  mChange := Change(Sheet, 2);
  mChange.Event := mChange.Field.Events[0];
  FState.Apply(mChange, False);
  Assert.AreEqual('In Arbeit', Row('state').Text, 'den neuen Zustand nennt der Tracker');
  Assert.AreEqual('Wird geladen …', Row('state').Hint);
  Assert.IsFalse(Editable('state'));
  Assert.IsTrue(Editable('prio'));
  FState.Show(Sheet, '');
  Assert.IsTrue(Editable('state'));
end;

procedure TAtlasIssueFieldStateTests.MovedIssueIsLocked;
var
  mChange: TAtlasIssueFieldChange;
begin
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  mChange := Change(Sheet, 0);
  mChange.Values := [TAtlasIssueFieldValue.Create('67-2', 'Niedrig')];
  FState.Apply(mChange, True);
  Assert.AreEqual('Niedrig', Row('prio').Text);
  Assert.AreEqual('Wird geladen …', Row('points').Hint);
  Assert.IsFalse(Editable('points'));
end;

procedure TAtlasIssueFieldStateTests.RejectionStaysAtTheField;
begin
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  Assert.IsFalse(FState.ClearProblem);
  FState.Reject('prio', 'Kein Recht');
  Assert.AreEqual('Kein Recht', Row('prio').Problem);
  Assert.AreEqual('', Row('points').Problem);
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  Assert.AreEqual('Kein Recht', Row('prio').Problem, 'Aktualisieren behält sie');
  Assert.IsTrue(FState.ClearProblem);
  Assert.AreEqual('', Row('prio').Problem);
  FState.Reject('prio', 'Kein Recht');
  FState.WriteStarted('points');
  FState.WriteFinished(Entry('ATL-1'));
  Assert.AreEqual('', Row('prio').Problem, 'das nächste Schreiben löscht sie');
  FState.Reject('prio', 'Kein Recht');
  FState.Select(Entry('ATL-2'));
  FState.Show(Sheet, '');
  Assert.AreEqual('', Row('prio').Problem, 'ein anderes Issue auch');
end;

procedure TAtlasIssueFieldStateTests.DoubtEndsWithTheNextReading;
var
  mSheet: TAtlasIssueFieldSheet;
  mChange: TAtlasIssueFieldChange;
begin
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  mChange := Change(Sheet, 1);
  mChange.Raw := '13';
  FState.KeepComment('points', 'Eilt');
  FState.Doubt(mChange, 'Zeitlimit');
  Assert.AreEqual('Zeitlimit', Row('points').Problem);
  FState.Show(Sheet, '');
  Assert.AreEqual('Zeitlimit', Row('points').Problem, 'nicht übernommen');
  mSheet := Sheet;
  mSheet.Fields[1].Raw := '13';
  FState.Show(mSheet, 'Wird geladen …');
  Assert.AreEqual('Zeitlimit', Row('points').Problem, 'nicht frisch');
  Assert.AreEqual('Eilt', FState.KeptComment('points'));
  FState.Show(mSheet, '');
  Assert.AreEqual('', Row('points').Problem);
  Assert.AreEqual('', FState.KeptComment('points'));
  FState.Reject('points', 'Kein Recht');
  FState.Show(mSheet, '');
  Assert.AreEqual('Kein Recht', Row('points').Problem, 'eine klare Ablehnung bleibt');
end;

procedure TAtlasIssueFieldStateTests.CommentIsKeptUntilItIsWritten;
begin
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  FState.KeepComment('prio', 'Eilt');
  Assert.AreEqual('Eilt', FState.KeptComment('prio'));
  Assert.AreEqual('', FState.KeptComment('points'));
  FState.Apply(Change(Sheet, 1), False);
  Assert.AreEqual('Eilt', FState.KeptComment('prio'), 'ein anderes Feld');
  FState.Apply(Change(Sheet, 0), False);
  Assert.AreEqual('', FState.KeptComment('prio'));
  FState.KeepComment('prio', 'Eilt');
  FState.Select(Entry('ATL-2'));
  Assert.AreEqual('', FState.KeptComment('prio'), 'ein anderes Issue');
end;

procedure TAtlasIssueFieldStateTests.InputIsCheckedForItsField;
begin
  Assert.AreEqual('', FState.Check('points', 'viel'), 'ohne Felder');
  FState.Select(Entry('ATL-1'));
  FState.Show(Sheet, '');
  Assert.AreEqual('', FState.Check('points', '13'));
  Assert.AreNotEqual('', FState.Check('points', 'viel'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueFieldStateTests);

end.
