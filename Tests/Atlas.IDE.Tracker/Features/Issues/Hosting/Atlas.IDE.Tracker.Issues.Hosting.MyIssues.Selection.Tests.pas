/// <summary>Prüft die Auswahl in „Meine Issues“ (#3804): Umschalten, Bereich, alle Treffer, Aktualisieren, Ergebnis.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Selection.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Selection;

type
  /// <summary>Tests von TAtlasIssuesSelection und TAtlasPickHits; Zeilen 0 bis 2 und 4 gehören zu einem Tracker,
  /// Zeile 3 zu einem anderen, Zeile 5 zu keinem.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesSelectionTests = class
  private
    /// <summary>Auswahl im Test; FRef hält sie.</summary>
    FPick: TAtlasIssuesSelection;
    /// <summary>Hält FPick.</summary>
    FRef: IInterface;
    /// <summary>So oft kam OnChange.</summary>
    FChanges: Integer;
    /// <summary>Zählt OnChange.</summary>
    procedure Changed;
    /// <summary>Kennungen der Auswahl, mit Komma getrennt.</summary>
    function Keys: string;
    /// <summary>Zeilen der Kachel.</summary>
    class function Rows: TArray<TAtlasPickRow>; static;
    /// <summary>Ansicht mit ACount Zeilen; die gewählte Abfrage hat AHits Treffer (AExact: gezählt).</summary>
    class function ViewOf(ACount, AHits: Integer; AExact: Boolean): TAtlasIssuesView; static;
  public
    /// <summary>Beginnt eine Auswahl über Rows.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Auswahl frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Klick wählt aus, der nächste hebt auf; jede Änderung wird gemeldet.</summary>
    [Test]
    procedure ToggleSwitches;
    /// <summary>Das erste Issue legt den Tracker fest; ist die Auswahl leer, sind wieder alle frei.</summary>
    [Test]
    procedure OnlyOneTracker;
    /// <summary>Ein Bereich reicht vom letzten Klick bis hierher und lässt fremde Zeilen aus.</summary>
    [Test]
    procedure RangeSkipsForeignRows;
    /// <summary>Ohne vorherigen Klick wählt Umschalt+Klick nur diese Zeile.</summary>
    [Test]
    procedure RangeWithoutAnchor;
    /// <summary>Neue Zeilen derselben Abfrage lassen die Auswahl stehen, auch wenn Issues nach unten
    /// rutschen.</summary>
    [Test]
    procedure RefreshKeepsTheSelection;
    /// <summary>Eine andere Abfrage beginnt mit leerer Auswahl; das Auswählen bleibt an.</summary>
    [Test]
    procedure OtherQueryClears;
    /// <summary>Hat das Projekt der Auswahl inzwischen einen anderen Tracker, ist sie leer; ein anderes Projekt
    /// stört sie nicht.</summary>
    [Test]
    procedure OtherTrackerOfTheProjectClears;
    /// <summary>Alle Treffer ersetzen die Auswahl, auch nicht gezeigte.</summary>
    [Test]
    procedure AllHitsAreTaken;
    /// <summary>Eine Antwort nach dem Wechsel der Abfrage zählt nicht.</summary>
    [Test]
    procedure LateHitsAreDropped;
    /// <summary>Ein Klick während des Ladens gilt: Die Antwort macht ihn nicht rückgängig (#4343).</summary>
    [Test]
    procedure ClickWhileLoadingDropsTheHits;
    /// <summary>Ist die Liste beim Eintreffen der Treffer leer, gehören sie zum Tracker von vorher.</summary>
    [Test]
    procedure HitsSurviveAnEmptyList;
    /// <summary>Ging es nicht, bleibt die Auswahl, und der Grund steht da.</summary>
    [Test]
    procedure FailedHitsNameTheReason;
    /// <summary>Sind alle Zeilen gezeigt, braucht „Alle Treffer“ keine Anfrage.</summary>
    [Test]
    procedure ShownRowsAreAllHits;
    /// <summary>Nach dem Lauf bleiben nur die nicht geänderten ausgewählt; der nächste Klick nimmt das Ergebnis weg.
    /// </summary>
    [Test]
    procedure ResultKeepsTheRest;
    /// <summary>Wurde die Abfrage während des Dialogs gewechselt, kommt nichts zurück in die Auswahl.</summary>
    [Test]
    procedure ResultAfterAnotherQuery;
    /// <summary>Solange der Dialog offen ist oder Treffer kommen, geht kein Befehl.</summary>
    [Test]
    procedure BusyBlocksTheCommand;
    /// <summary>Beenden vergisst alles.</summary>
    [Test]
    procedure FinishForgets;
    /// <summary>Wann „Alle Treffer“ steht, welche Zahl es nennt und ob der Tracker gefragt wird.</summary>
    [Test]
    procedure HitsOfTheView;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkDialog;

const
  /// <summary>Abfrage, in der die Auswahl beginnt.</summary>
  cContext = 'Abfrage A';

{ TAtlasIssuesSelectionTests }

procedure TAtlasIssuesSelectionTests.Setup;
begin
  FPick := TAtlasIssuesSelection.Create;
  FRef := FPick;
  FPick.Show(cContext, Rows);
  FPick.Start;
  FChanges := 0;
  FPick.OnChange := Changed;
end;

procedure TAtlasIssuesSelectionTests.TearDown;
begin
  FPick := nil;
  FRef := nil;
end;

procedure TAtlasIssuesSelectionTests.Changed;
begin
  Inc(FChanges);
end;

function TAtlasIssuesSelectionTests.Keys: string;
var
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  mKeys := nil;
  SetLength(mKeys, Length(FPick.Issues));
  for mIndex := 0 to High(mKeys) do
  begin
    mKeys[mIndex] := FPick.Issues[mIndex].Key;
  end;
  Result := string.Join(',', mKeys);
end;

class function TAtlasIssuesSelectionTests.Rows: TArray<TAtlasPickRow>;
begin
  Result := TArray<TAtlasPickRow>.Create(TAtlasPickRow.Create('yt', 'P1', 'ATL-1', 'eins'),
    TAtlasPickRow.Create('yt', 'P1', 'ATL-2', 'zwei'), TAtlasPickRow.Create('yt', 'P2', 'KAS-3', 'drei'),
    TAtlasPickRow.Create('gh', 'P3', '#4', 'vier'), TAtlasPickRow.Create('yt', 'P1', 'ATL-5', 'fünf'),
    TAtlasPickRow.Create('', 'P4', 'X-6', 'sechs'));
end;

class function TAtlasIssuesSelectionTests.ViewOf(ACount, AHits: Integer; AExact: Boolean): TAtlasIssuesView;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasIssuesView);
  SetLength(Result.Items, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result.Items[mIndex] := Issue('ATL-' + IntToStr(mIndex), mIndex, 'Titel');
  end;
  Result.QueryCounts := TArray<Integer>.Create(-1, AHits);
  Result.QueryIndex := 1;
  Result.QueryCountsExact := AExact;
end;

procedure TAtlasIssuesSelectionTests.ToggleSwitches;
begin
  Assert.IsTrue(FPick.Active);
  FPick.Toggle(1);
  FPick.Toggle(0);
  Assert.AreEqual('ATL-2,ATL-1', Keys);
  Assert.AreEqual('zwei', FPick.Issues[0].Title);
  Assert.AreEqual('P1', FPick.Project);
  Assert.IsTrue(FPick.IsChosen(1));
  Assert.IsFalse(FPick.IsChosen(2));
  FPick.Toggle(1);
  Assert.AreEqual('ATL-1', Keys);
  Assert.AreEqual(3, FChanges);
  FPick.Toggle(9);
  FPick.Toggle(-1);
  Assert.AreEqual('ATL-1', Keys, 'außerhalb der Liste');
  Assert.IsFalse(FPick.IsChosen(-1));
end;

procedure TAtlasIssuesSelectionTests.OnlyOneTracker;
begin
  Assert.IsTrue(FPick.CanChoose(3));
  Assert.IsFalse(FPick.CanChoose(5), 'kein Befehl möglich');
  Assert.IsFalse(FPick.CanChoose(9));
  FPick.Toggle(0);
  Assert.IsFalse(FPick.CanChoose(3));
  Assert.IsTrue(FPick.CanChoose(2), 'anderes Projekt desselben Trackers');
  FPick.Toggle(3);
  FPick.Toggle(5);
  Assert.AreEqual('ATL-1', Keys);
  FPick.Toggle(0);
  Assert.IsTrue(FPick.CanChoose(3), 'leere Auswahl');
  FPick.Toggle(3);
  Assert.AreEqual('#4', Keys);
  Assert.AreEqual('P3', FPick.Project);
end;

procedure TAtlasIssuesSelectionTests.RangeSkipsForeignRows;
begin
  FPick.Toggle(4);
  FPick.ChooseTo(1);
  Assert.AreEqual('ATL-5,ATL-2,KAS-3', Keys);
  FPick.ChooseTo(5);
  Assert.AreEqual('ATL-5,ATL-2,KAS-3', Keys, 'der Bereich geht immer vom Klick aus, Vorhandenes bleibt');
  FPick.Toggle(1);
  FPick.ChooseTo(0);
  Assert.AreEqual('ATL-5,KAS-3,ATL-1,ATL-2', Keys, 'vom letzten Klick aus');
end;

procedure TAtlasIssuesSelectionTests.RangeWithoutAnchor;
begin
  FPick.ChooseTo(2);
  Assert.AreEqual('KAS-3', Keys);
  FPick.ChooseTo(0);
  Assert.AreEqual('KAS-3,ATL-1,ATL-2', Keys, 'der erste zählt als Klick');
end;

procedure TAtlasIssuesSelectionTests.RefreshKeepsTheSelection;
begin
  FPick.Toggle(0);
  FPick.Toggle(1);
  FPick.Show(cContext, TArray<TAtlasPickRow>.Create(TAtlasPickRow.Create('yt', 'P1', 'ATL-9', 'neu'),
    TAtlasPickRow.Create('gh', 'P3', 'atl-1', 'gleiche Kennung, anderer Tracker'),
    TAtlasPickRow.Create('yt', 'P1', 'ATL-1', 'eins')));
  Assert.AreEqual('ATL-1,ATL-2', Keys);
  Assert.IsFalse(FPick.IsChosen(0));
  Assert.IsFalse(FPick.IsChosen(1));
  Assert.IsTrue(FPick.IsChosen(2));
  Assert.IsTrue(FPick.Active);
end;

procedure TAtlasIssuesSelectionTests.OtherQueryClears;
begin
  FPick.Toggle(0);
  FPick.Show('Abfrage B', Rows);
  Assert.AreEqual('', Keys);
  Assert.IsTrue(FPick.Active);
  Assert.IsTrue(FPick.CanChoose(3));
  FPick.ChooseTo(1);
  Assert.AreEqual('ATL-2', Keys, 'auch der Anfang des Bereichs ist vergessen');
end;

procedure TAtlasIssuesSelectionTests.OtherTrackerOfTheProjectClears;
var
  mTicket: Integer;
begin
  FPick.Toggle(0);
  FPick.Show(cContext, TArray<TAtlasPickRow>.Create(TAtlasPickRow.Create('gh', 'P3', '#4', 'vier')));
  Assert.AreEqual('ATL-1', Keys, 'nur das andere Projekt ist zu sehen');
  mTicket := FPick.AskAll;
  FPick.Show(cContext, TArray<TAtlasPickRow>.Create(TAtlasPickRow.Create('gh', 'P1', '#1', 'neuer Tracker')));
  Assert.AreEqual('', Keys);
  Assert.IsTrue(FPick.CanChoose(0), 'der neue Tracker ist frei');
  Assert.IsTrue(FPick.Active);
  FPick.TakeAll(mTicket, TArray<TAtlasBulkIssue>.Create(TAtlasBulkIssue.Create('ATL-1', 'eins')), '');
  Assert.AreEqual('', Keys, 'Treffer des alten Trackers');
end;

procedure TAtlasIssuesSelectionTests.AllHitsAreTaken;
var
  mTicket: Integer;
begin
  FPick.Toggle(2);
  mTicket := FPick.AskAll;
  Assert.IsTrue(FPick.Loading);
  Assert.IsFalse(FPick.HasAll);
  FPick.TakeAll(mTicket, TArray<TAtlasBulkIssue>.Create(TAtlasBulkIssue.Create('ATL-1', 'eins'),
    TAtlasBulkIssue.Create('ATL-70', 'weit unten')), '');
  Assert.AreEqual('ATL-1,ATL-70', Keys);
  Assert.IsFalse(FPick.Loading);
  Assert.IsTrue(FPick.HasAll);
  Assert.AreEqual('P1', FPick.Project);
  Assert.IsFalse(FPick.CanChoose(3), 'der Tracker liegt fest');
  FPick.Toggle(0);
  Assert.IsFalse(FPick.HasAll);
  Assert.AreEqual('ATL-70', Keys);
end;

procedure TAtlasIssuesSelectionTests.LateHitsAreDropped;
var
  mTicket: Integer;
begin
  mTicket := FPick.AskAll;
  FPick.Show('Abfrage B', Rows);
  Assert.IsFalse(FPick.Loading);
  FPick.TakeAll(mTicket, TArray<TAtlasBulkIssue>.Create(TAtlasBulkIssue.Create('ATL-1', 'eins')), '');
  Assert.AreEqual('', Keys);
  mTicket := FPick.AskAll;
  FPick.Finish;
  FPick.TakeAll(mTicket, TArray<TAtlasBulkIssue>.Create(TAtlasBulkIssue.Create('ATL-1', 'eins')), '');
  Assert.AreEqual('', Keys);
  Assert.IsFalse(FPick.HasAll);
end;

procedure TAtlasIssuesSelectionTests.ClickWhileLoadingDropsTheHits;
var
  mTicket: Integer;
  mHits: TArray<TAtlasBulkIssue>;
begin
  mHits := TArray<TAtlasBulkIssue>.Create(TAtlasBulkIssue.Create('ATL-1', 'eins'),
    TAtlasBulkIssue.Create('ATL-2', 'zwei'));
  FPick.Toggle(0);
  FPick.Toggle(1);
  mTicket := FPick.AskAll;
  FPick.Toggle(3);
  Assert.IsTrue(FPick.Loading, 'eine gesperrte Zeile ändert nichts');
  FPick.Toggle(1);
  Assert.IsFalse(FPick.Loading);
  FPick.TakeAll(mTicket, mHits, '');
  Assert.AreEqual('ATL-1', Keys, 'abgewählt bleibt abgewählt');
  mTicket := FPick.AskAll;
  FPick.ChooseTo(4);
  FPick.TakeAll(mTicket, mHits, '');
  Assert.AreEqual('ATL-1,ATL-2,KAS-3,ATL-5', Keys, 'Umschalt+Klick');
  Assert.IsFalse(FPick.HasAll);
end;

procedure TAtlasIssuesSelectionTests.HitsSurviveAnEmptyList;
var
  mTicket: Integer;
begin
  mTicket := FPick.AskAll;
  FPick.Show(cContext, nil);
  FPick.TakeAll(mTicket, TArray<TAtlasBulkIssue>.Create(TAtlasBulkIssue.Create('ATL-1', 'eins')), '');
  Assert.AreEqual('ATL-1', Keys);
  Assert.AreEqual('P1', FPick.Project);
  FPick.Show(cContext, Rows);
  Assert.IsTrue(FPick.IsChosen(0));
  Assert.IsFalse(FPick.CanChoose(3), 'der Tracker liegt fest');
end;

procedure TAtlasIssuesSelectionTests.FailedHitsNameTheReason;
begin
  FPick.Toggle(0);
  FPick.TakeAll(FPick.AskAll, nil, 'keine Antwort');
  Assert.AreEqual('ATL-1', Keys);
  Assert.AreEqual('keine Antwort', FPick.Note);
  Assert.IsFalse(FPick.HasAll);
  Assert.IsFalse(FPick.Loading);
  FPick.AskAll;
  Assert.AreEqual('', FPick.Note);
end;

procedure TAtlasIssuesSelectionTests.ShownRowsAreAllHits;
begin
  FPick.ChooseShown;
  Assert.AreEqual('ATL-1,ATL-2,KAS-3,ATL-5', Keys);
  Assert.IsTrue(FPick.HasAll);
  FPick.Show('Abfrage B', nil);
  FPick.ChooseShown;
  Assert.AreEqual('', Keys);
  Assert.IsFalse(FPick.HasAll, 'nichts gezeigt');
end;

procedure TAtlasIssuesSelectionTests.ResultKeepsTheRest;
var
  mResult: TAtlasBulkResult;
begin
  FPick.ChooseShown;
  FPick.BeginCommand;
  mResult := Default(TAtlasBulkResult);
  mResult.Stay := TArray<string>.Create('ATL-2');
  mResult.Summary := '3 geändert, 1 abgelehnt.';
  FPick.TakeResult(mResult);
  Assert.AreEqual('ATL-2', Keys);
  Assert.AreEqual('3 geändert, 1 abgelehnt.', FPick.Note);
  Assert.IsFalse(FPick.HasAll);
  Assert.IsTrue(FPick.Active);
  FPick.Show(cContext, Rows);
  Assert.AreEqual('3 geändert, 1 abgelehnt.', FPick.Note, 'die Kachel fragt nach dem Lauf neu');
  FPick.Toggle(0);
  Assert.AreEqual('', FPick.Note);
  mResult.Stay := nil;
  FPick.BeginCommand;
  FPick.TakeResult(mResult);
  Assert.AreEqual('', Keys);
  Assert.IsTrue(FPick.CanChoose(3), 'leere Auswahl gibt den Tracker frei');
end;

procedure TAtlasIssuesSelectionTests.ResultAfterAnotherQuery;
var
  mResult: TAtlasBulkResult;
begin
  FPick.Toggle(0);
  FPick.BeginCommand;
  FPick.Show('Abfrage B', Rows);
  mResult := Default(TAtlasBulkResult);
  mResult.Stay := TArray<string>.Create('ATL-1');
  mResult.Summary := '1 abgelehnt.';
  FPick.TakeResult(mResult);
  Assert.AreEqual('', Keys);
  Assert.AreEqual('', FPick.Note, 'gehört zur vorigen Auswahl');
  Assert.IsFalse(FPick.Busy);
end;

procedure TAtlasIssuesSelectionTests.BusyBlocksTheCommand;
begin
  Assert.IsFalse(FPick.CanCommand, 'nichts ausgewählt');
  FPick.Toggle(0);
  Assert.IsTrue(FPick.CanCommand);
  FPick.BeginCommand;
  Assert.IsFalse(FPick.CanCommand);
  FPick.TakeResult(TAtlasBulkResult.Untouched(FPick.Issues));
  Assert.IsTrue(FPick.CanCommand);
  FPick.AskAll;
  Assert.IsFalse(FPick.CanCommand);
end;

procedure TAtlasIssuesSelectionTests.FinishForgets;
begin
  FPick.TakeAll(FPick.AskAll, nil, 'keine Antwort');
  FPick.Toggle(0);
  FPick.Finish;
  Assert.IsFalse(FPick.Active);
  Assert.AreEqual('', Keys);
  Assert.AreEqual('', FPick.Note);
  FPick.Start;
  Assert.IsTrue(FPick.CanChoose(3));
end;

procedure TAtlasIssuesSelectionTests.HitsOfTheView;
var
  mView: TAtlasIssuesView;
begin
  mView := ViewOf(10, 37, True);
  Assert.IsTrue(TAtlasPickHits.ForView(mView).Offered);
  Assert.AreEqual(37, TAtlasPickHits.ForView(mView).Count);
  Assert.IsTrue(TAtlasPickHits.ForView(mView).Asks);
  mView := ViewOf(3, 3, True);
  Assert.AreEqual(3, TAtlasPickHits.ForView(mView).Count);
  Assert.IsFalse(TAtlasPickHits.ForView(mView).Asks, 'alle gezeigt');
  mView := ViewOf(10, 10, False);
  Assert.AreEqual(-1, TAtlasPickHits.ForView(mView).Count, 'volle Liste, nicht gezählt');
  Assert.IsTrue(TAtlasPickHits.ForView(mView).Asks);
  mView := ViewOf(4, -1, True);
  Assert.AreEqual(4, TAtlasPickHits.ForView(mView).Count);
  Assert.IsFalse(TAtlasPickHits.ForView(mView).Asks);
  mView := ViewOf(10, -1, True);
  Assert.AreEqual(-1, TAtlasPickHits.ForView(mView).Count, 'volle Liste, Zahl dieser Abfrage unbekannt');
  Assert.IsTrue(TAtlasPickHits.ForView(mView).Asks);
  mView := ViewOf(10, 37, True);
  mView.Filter := 'Sprint 12';
  Assert.AreEqual(10, TAtlasPickHits.ForView(mView).Count, 'der Filter zeigt alles');
  Assert.IsFalse(TAtlasPickHits.ForView(mView).Asks);
  mView := ViewOf(10, 37, True);
  mView.Extra := 'tag: x';
  Assert.AreEqual(-1, TAtlasPickHits.ForView(mView).Count, 'gezählt ist die Abfrage ohne den Zusatzfilter');
  Assert.IsTrue(TAtlasPickHits.ForView(mView).Asks);
  mView := ViewOf(3, 37, True);
  mView.Extra := 'tag: x';
  Assert.AreEqual(3, TAtlasPickHits.ForView(mView).Count, 'alle Treffer mit Zusatzfilter sind gezeigt');
  Assert.IsFalse(TAtlasPickHits.ForView(mView).Asks);
  mView := ViewOf(0, 0, True);
  Assert.IsFalse(TAtlasPickHits.ForView(mView).Offered);
  mView := ViewOf(10, 37, True);
  mView.Together.Active := True;
  Assert.IsFalse(TAtlasPickHits.ForView(mView).Offered, 'mehrere Tracker');
  mView.Together.Active := False;
  SetLength(mView.Groups, 1);
  Assert.IsFalse(TAtlasPickHits.ForView(mView).Offered, 'mehrere Tracker');
end;

end.
