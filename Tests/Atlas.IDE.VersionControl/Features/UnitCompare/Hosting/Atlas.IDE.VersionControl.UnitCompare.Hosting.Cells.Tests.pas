/// <summary>Texte im Fenster „Atlas-Vergleich“ (#2055): Baum, Überschriften, Statuszeile, Hinweise und Leertexte.
/// </summary>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Cells.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Cells;

type
  /// <summary>TAtlasUnitCompareCells auf Deutsch.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasUnitCompareCellsTests = class
  private
    FLanguage: TAtlasLanguage;
    FView: TAtlasUnitCompareView;
    /// <summary>Zeile der Art AKind zum Eintrag AEntry mit der Überschrift AHeading.</summary>
    function Row(AKind: TAtlasCompareRowKind; AEntry: Integer; const AHeading: string): TAtlasCompareRow;
    /// <summary>Text des Eintrags AEntry als einzige Zeile.</summary>
    function EntryText(const AEntry: TAtlasCompareEntry): string;
    /// <summary>Text der Unit AUnit im Baum.</summary>
    function UnitText(const AUnit: TAtlasCompareUnit): string;
  public
    /// <summary>Deutsch; Unit Foo.pas gegen HEAD, verglichen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurückstellen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Auswahl „Stand“ je System; ein Commit und der Verlauf der IDE kommen als dritter dazu.</summary>
    [Test]
    procedure BasesNameStands;
    /// <summary>Überschrift nennt Unit bzw. Branch und beide Stände.</summary>
    [Test]
    procedure TitleNamesBothSides;
    /// <summary>Zustand hinter dem Namen, bei „geändert“ mit Ort und Richtung.</summary>
    [Test]
    procedure EntryTextSaysState;
    /// <summary>uses-Klausel, Klasse und „Übriges“.</summary>
    [Test]
    procedure HeadingsAndRest;
    /// <summary>Unit im Branch: Zahlen, neue und entfernte Unit, früherer Name, noch nicht verglichen.</summary>
    [Test]
    procedure UnitTextSaysWhatHappened;
    /// <summary>Gleiches und Verschobenes tritt zurück, eine gleiche Klasse als Überschrift nicht.</summary>
    [Test]
    procedure TonesFollowState;
    /// <summary>Vier Zahlen immer, der Rest nur, wenn es ihn gibt.</summary>
    [Test]
    procedure StatusCounts;
    /// <summary>Nur nach Zeilen verglichen: Zeilen statt Einträge, dazu der Grund.</summary>
    [Test]
    procedure ByLinesSaysWhy;
    /// <summary>Leertexte: unverändert, nur Leerraum, nur verschoben, noch in Arbeit.</summary>
    [Test]
    procedure EmptyTextOfUnit;
    /// <summary>Leertexte je Phase und Fehler.</summary>
    [Test]
    procedure EmptyTextOfPhaseAndOutcome;
    /// <summary>Überschrift des Zeilenvergleichs mit den Zeilen beider Seiten.</summary>
    [Test]
    procedure LinesTitleNamesLines;
    /// <summary>Überschrift und Hinweis sagen, dass der Text der Unit gelesen wird, ein anderer ist oder fehlt.
    /// </summary>
    [Test]
    procedure TextsOfUnitAreNamed;
    /// <summary>Schlüssel unterscheidet Überladungen und Units, nicht die Lage.</summary>
    [Test]
    procedure RowKeyIsStable;
    /// <summary>Eine andere neue Seite derselben Datei ist ein anderer Vergleich.</summary>
    [Test]
    procedure StampNamesBothSides;
    /// <summary>Eine unlesbare Unit sagt das auch dann, wenn sie neu oder entfernt ist, und nennt den Grund.</summary>
    [Test]
    procedure UnreadableUnitSaysSo;
    /// <summary>Eine Unit, die nur nach Zeilen verglichen ist, zählt mit geänderten Zeilen als Änderung.</summary>
    [Test]
    procedure UnitByLinesIsChange;
    /// <summary>Ein weggefallenes Wort, das in keinem Eintrag steht, ist kein Leerraum.</summary>
    [Test]
    procedure EmptyTextNamesMoreThanSpace;
    /// <summary>Fragt das System nach Anmeldung oder antwortet es nicht, nennt der Leertext es beim Namen.</summary>
    [Test]
    procedure EmptyTextNamesTheSystem;
    /// <summary>Nur der letzte Commit und der Abzweigpunkt gelten der Unit im Editor.</summary>
    [Test]
    procedure OnlyOwnStandsFollowTheEditor;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

/// <summary>Methode TFoo.Go(string) im Zustand AState mit Deklaration und Rumpf in beiden Ständen.</summary>
function Method(AState: TAtlasCompareState): TAtlasCompareEntry;
begin
  Result := Default(TAtlasCompareEntry);
  Result.State := AState;
  Result.Kind := TAtlasCompareKind.Routine;
  Result.Owner := 'TFoo';
  Result.Name := 'Go(string)';
  SetLength(Result.OldSpans, 2);
  Result.OldSpans[0].First := 4;
  Result.OldSpans[1].First := 118;
  SetLength(Result.NewSpans, 2);
  Result.NewSpans[0].First := 5;
  Result.NewSpans[1].First := 131;
end;

{ TAtlasUnitCompareCellsTests }

procedure TAtlasUnitCompareCellsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FView := Default(TAtlasUnitCompareView);
  FView.Phase := TAtlasComparePhase.Shown;
  FView.Query.FileName := 'Foo.pas';
  FView.Reading.Kind := TAtlasVcsKind.Git;
  SetLength(FView.Reading.Units, 1);
  FView.Reading.Units[0].FileName := 'Foo.pas';
  FView.Reading.Units[0].Progress := TAtlasCompareProgress.Ready;
end;

procedure TAtlasUnitCompareCellsTests.TearDown;
begin
  FView := Default(TAtlasUnitCompareView);
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasUnitCompareCellsTests.Row(AKind: TAtlasCompareRowKind; AEntry: Integer;
  const AHeading: string): TAtlasCompareRow;
begin
  Result := Default(TAtlasCompareRow);
  Result.Kind := AKind;
  Result.Entry := AEntry;
  Result.Heading := AHeading;
  if AEntry >= 0 then
  begin
    Result.Shown := TArray<Integer>.Create(AEntry);
  end;
end;

function TAtlasUnitCompareCellsTests.EntryText(const AEntry: TAtlasCompareEntry): string;
begin
  FView.Reading.Units[0].Entries := TArray<TAtlasCompareEntry>.Create(AEntry);
  Result := TAtlasUnitCompareCells.RowText(FView, Row(TAtlasCompareRowKind.EntryRow, 0, ''));
end;

function TAtlasUnitCompareCellsTests.UnitText(const AUnit: TAtlasCompareUnit): string;
begin
  FView.Reading.Units[0] := AUnit;
  Result := TAtlasUnitCompareCells.RowText(FView, Row(TAtlasCompareRowKind.UnitRow, -1, ''));
end;

procedure TAtlasUnitCompareCellsTests.BasesNameStands;
begin
  Assert.AreEqual('Letzter Commit (HEAD)|Abzweigpunkt des Branchs',
    string.Join('|', TAtlasUnitCompareCells.Bases(FView)));
  FView.Query.MainBranch := 'main';
  Assert.AreEqual('Abzweigpunkt von main', TAtlasUnitCompareCells.Bases(FView)[1]);
  FView.Query.Source := TAtlasCompareSource.Commit;
  FView.Query.NewLabel := '7be210d';
  Assert.AreEqual('Commit 7be210d', TAtlasUnitCompareCells.Bases(FView)[2]);
  Assert.AreEqual(2, TAtlasUnitCompareCells.BaseIndex(FView));
  FView.Query.Source := TAtlasCompareSource.Texts;
  FView.Query.OldLabel := 'Foo.~3~';
  Assert.AreEqual('Verlauf: Foo.~3~', TAtlasUnitCompareCells.Bases(FView)[2]);
  FView.Query.Source := TAtlasCompareSource.LastCommit;
  FView.Reading.Kind := TAtlasVcsKind.Svn;
  Assert.AreEqual('Letzter Stand (BASE)|Abzweigpunkt des Branchs',
    string.Join('|', TAtlasUnitCompareCells.Bases(FView)));
end;

procedure TAtlasUnitCompareCellsTests.TitleNamesBothSides;
begin
  Assert.AreEqual('Foo.pas · HEAD ↔ Arbeitskopie', TAtlasUnitCompareCells.Title(FView));
  FView.Query.Source := TAtlasCompareSource.BranchPoint;
  FView.Reading.Branch := 'feature/kasse';
  FView.Reading.OldRevision := 'a41f09c';
  Assert.AreEqual('feature/kasse · Abzweigpunkt a41f09c ↔ Arbeitskopie · 1 Unit', TAtlasUnitCompareCells.Title(FView));
  FView.Reading.Branch := '';
  Assert.AreEqual('Abzweigpunkt a41f09c ↔ Arbeitskopie · 1 Unit', TAtlasUnitCompareCells.Title(FView));
  FView.Query.Source := TAtlasCompareSource.Commit;
  FView.Query.NewLabel := '7be210d';
  Assert.AreEqual('Foo.pas · vor 7be210d ↔ 7be210d', TAtlasUnitCompareCells.Title(FView));
  FView.Query.Source := TAtlasCompareSource.Texts;
  FView.Query.OldLabel := 'Foo.~3~';
  FView.Query.NewLabel := 'Datei';
  Assert.AreEqual('Foo.pas · Foo.~3~ ↔ Datei', TAtlasUnitCompareCells.Title(FView));
  FView.Phase := TAtlasComparePhase.Loading;
  Assert.AreEqual('Foo.pas', TAtlasUnitCompareCells.Title(FView));
end;

procedure TAtlasUnitCompareCellsTests.EntryTextSaysState;
var
  mEntry: TAtlasCompareEntry;
begin
  Assert.AreEqual('Go(string) · gleich', EntryText(Method(TAtlasCompareState.Same)));
  Assert.AreEqual('Go(string) · neu', EntryText(Method(TAtlasCompareState.Added)));
  Assert.AreEqual('Go(string) · entfernt', EntryText(Method(TAtlasCompareState.Removed)));
  mEntry := Method(TAtlasCompareState.Moved);
  mEntry.Move := TAtlasCompareMove.Down;
  Assert.AreEqual('Go(string) · verschoben ↓', EntryText(mEntry));
  mEntry.State := TAtlasCompareState.Changed;
  Assert.AreEqual('Go(string) · geändert, verschoben ↓', EntryText(mEntry));
  mEntry.Move := TAtlasCompareMove.Stayed;
  mEntry.Place := 'public';
  mEntry.OldPlace := 'private';
  Assert.AreEqual('Go(string) · geändert, private → public', EntryText(mEntry));
  mEntry := Method(TAtlasCompareState.Renamed);
  mEntry.OldName := 'Run(string)';
  Assert.AreEqual('Run(string) → Go(string) · umbenannt?', EntryText(mEntry));
  mEntry.Places := 1;
  Assert.AreEqual('Run(string) → Go(string) · umbenannt? (1 Stelle)', EntryText(mEntry));
  mEntry.Places := 4;
  Assert.AreEqual('Run(string) → Go(string) · umbenannt? (4 Stellen)', EntryText(mEntry));
end;

procedure TAtlasUnitCompareCellsTests.HeadingsAndRest;
var
  mEntry: TAtlasCompareEntry;
begin
  Assert.AreEqual('uses (implementation)',
    TAtlasUnitCompareCells.RowText(FView, Row(TAtlasCompareRowKind.UsesRow, -1, 'implementation')));
  Assert.AreEqual('uses', TAtlasUnitCompareCells.RowText(FView, Row(TAtlasCompareRowKind.UsesRow, -1, '')));
  Assert.AreEqual('TFoo', TAtlasUnitCompareCells.RowText(FView, Row(TAtlasCompareRowKind.OwnerRow, -1, 'TFoo')));
  mEntry := Default(TAtlasCompareEntry);
  mEntry.Kind := TAtlasCompareKind.TypeDecl;
  mEntry.Owner := 'TFoo';
  FView.Reading.Units[0].Entries := TArray<TAtlasCompareEntry>.Create(mEntry);
  Assert.AreEqual('TFoo', TAtlasUnitCompareCells.RowText(FView, Row(TAtlasCompareRowKind.OwnerRow, 0, 'TFoo')));
  FView.Reading.Units[0].Entries[0].State := TAtlasCompareState.Added;
  Assert.AreEqual('TFoo · neu', TAtlasUnitCompareCells.RowText(FView, Row(TAtlasCompareRowKind.OwnerRow, 0, 'TFoo')));
  mEntry := Default(TAtlasCompareEntry);
  mEntry.Kind := TAtlasCompareKind.Rest;
  mEntry.State := TAtlasCompareState.Changed;
  Assert.AreEqual('Übriges · geändert', EntryText(mEntry));
end;

procedure TAtlasUnitCompareCellsTests.UnitTextSaysWhatHappened;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := FView.Reading.Units[0];
  mUnit.Entries := TArray<TAtlasCompareEntry>.Create(Method(TAtlasCompareState.Moved),
    Method(TAtlasCompareState.Changed), Method(TAtlasCompareState.Same), Method(TAtlasCompareState.Moved));
  Assert.AreEqual('Foo.pas · 1 geändert, 2 verschoben', UnitText(mUnit));
  mUnit.OldFileName := 'Alt.pas';
  Assert.AreEqual('Foo.pas · 1 geändert, 2 verschoben, vorher Alt.pas', UnitText(mUnit));
  mUnit.OldFileName := '';
  mUnit.Entries := nil;
  Assert.AreEqual('Foo.pas · keine Änderung an Klassen und Methoden', UnitText(mUnit));
  mUnit.Progress := TAtlasCompareProgress.Waiting;
  Assert.AreEqual('Foo.pas · wird verglichen …', UnitText(mUnit));
  mUnit.Progress := TAtlasCompareProgress.ByLines;
  mUnit.LinesAdded := 14;
  mUnit.LinesRemoved := 9;
  Assert.AreEqual('Foo.pas · nur nach Zeilen: +14 −9', UnitText(mUnit));
  mUnit.Kind := TAtlasCompareUnitKind.NewUnit;
  Assert.AreEqual('Foo.pas · neue Unit', UnitText(mUnit));
  mUnit.Kind := TAtlasCompareUnitKind.RemovedUnit;
  Assert.AreEqual('Foo.pas · entfernte Unit', UnitText(mUnit));
end;

procedure TAtlasUnitCompareCellsTests.TonesFollowState;
begin
  FView.Reading.Units[0].Entries := TArray<TAtlasCompareEntry>.Create(Method(TAtlasCompareState.Same),
    Method(TAtlasCompareState.Renamed));
  Assert.IsTrue(TAtlasUnitCompareCells.RowTone(FView, Row(TAtlasCompareRowKind.EntryRow, 0, '')) =
    TAtlasCompareTone.Quiet, 'gleich');
  Assert.IsTrue(TAtlasUnitCompareCells.RowTone(FView, Row(TAtlasCompareRowKind.OwnerRow, 0, '')) =
    TAtlasCompareTone.Normal, 'gleiche Klasse');
  Assert.IsTrue(TAtlasUnitCompareCells.RowTone(FView, Row(TAtlasCompareRowKind.EntryRow, 1, '')) =
    TAtlasCompareTone.Changed, 'umbenannt');
  FView.Reading.Units[0].Kind := TAtlasCompareUnitKind.RemovedUnit;
  Assert.IsTrue(TAtlasUnitCompareCells.RowTone(FView, Row(TAtlasCompareRowKind.UnitRow, -1, '')) =
    TAtlasCompareTone.Gone, 'entfernte Unit');
end;

procedure TAtlasUnitCompareCellsTests.StatusCounts;
begin
  FView.Totals.States[TAtlasCompareState.Changed] := 1;
  FView.Totals.States[TAtlasCompareState.Moved] := 3;
  Assert.AreEqual('1 geändert · 3 verschoben · 0 neu · 0 entfernt', TAtlasUnitCompareCells.Status(FView));
  FView.Totals.States[TAtlasCompareState.Renamed] := 1;
  FView.Totals.NewUnits := 1;
  FView.Totals.RemovedUnits := 2;
  FView.Totals.Waiting := 4;
  Assert.AreEqual('1 geändert · 3 verschoben · 0 neu · 0 entfernt · 1 umbenannt? · 1 neue Unit · 2 entfernte Units · ' +
    '4 Units werden noch verglichen', TAtlasUnitCompareCells.Status(FView));
  FView.Phase := TAtlasComparePhase.Loading;
  Assert.AreEqual('', TAtlasUnitCompareCells.Status(FView));
end;

procedure TAtlasUnitCompareCellsTests.ByLinesSaysWhy;
begin
  FView.Reading.Units[0].Progress := TAtlasCompareProgress.ByLines;
  FView.Reading.Units[0].Reason := TAtlasCompareReason.OldBroken;
  FView.Reading.Units[0].BrokenLine := 42;
  FView.Totals.LinesAdded := 14;
  FView.Totals.LinesRemoved := 9;
  Assert.IsTrue(FView.LinesOnly);
  Assert.AreEqual('14 Zeilen neu · 9 Zeilen entfernt', TAtlasUnitCompareCells.Status(FView));
  Assert.AreEqual('Der frühere Stand lässt sich nicht zerlegen (Zeile 42). Atlas zeigt den Vergleich nach Zeilen.',
    TAtlasUnitCompareCells.Note(FView.Reading.Units[0]));
  Assert.AreEqual('', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Units[0].Reason := TAtlasCompareReason.NoServer;
  Assert.AreEqual('Der Atlas-Server läuft nicht. Atlas zeigt den Vergleich nach Zeilen.',
    TAtlasUnitCompareCells.Note(FView.Reading.Units[0]));
  FView.Reading.Units[0].Reason := TAtlasCompareReason.NotPascal;
  Assert.AreEqual('Die Datei ist kein Pascal-Quelltext. Atlas zeigt den Vergleich nach Zeilen.',
    TAtlasUnitCompareCells.Note(FView.Reading.Units[0]));
  FView.Query.Source := TAtlasCompareSource.BranchPoint;
  Assert.IsFalse(FView.LinesOnly, 'im Branch steht die Unit im Baum');
  Assert.AreEqual('14 Zeilen neu · 9 Zeilen entfernt', TAtlasUnitCompareCells.Status(FView), 'kein Eintrag gezählt');
  FView.Totals.States[TAtlasCompareState.Changed] := 1;
  Assert.AreEqual('1 geändert · 0 verschoben · 0 neu · 0 entfernt · 14 Zeilen neu · 9 Zeilen entfernt',
    TAtlasUnitCompareCells.Status(FView));
  FView.Totals.LinesAdded := 1;
  FView.Totals.LinesRemoved := 1;
  Assert.AreEqual('1 geändert · 0 verschoben · 0 neu · 0 entfernt · 1 Zeile neu · 1 Zeile entfernt',
    TAtlasUnitCompareCells.Status(FView), 'Einzahl');
end;

procedure TAtlasUnitCompareCellsTests.EmptyTextOfUnit;
begin
  FView.Reading.Units[0].OldText := 'a'#10'b'#10;
  FView.Reading.Units[0].NewText := 'a'#13#10'b'#13#10;
  Assert.AreEqual('Die Unit ist unverändert.', TAtlasUnitCompareCells.EmptyText(FView), 'nur andere Zeilenenden');
  FView.Reading.Units[0].NewText := 'a '#13#10'b'#13#10;
  Assert.AreEqual('An der Unit hat sich nur Leerraum geändert.', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Units[0].Entries := TArray<TAtlasCompareEntry>.Create(Method(TAtlasCompareState.Moved));
  Assert.AreEqual('1 Eintrag ist nur verschoben. Ohne „Verschobene ausblenden“ steht er hier.',
    TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Units[0].Progress := TAtlasCompareProgress.Waiting;
  Assert.AreEqual('Beide Stände werden verglichen …', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Rows := TArray<TAtlasCompareRow>.Create(Row(TAtlasCompareRowKind.EntryRow, 0, ''));
  Assert.AreEqual('', TAtlasUnitCompareCells.EmptyText(FView));
end;

procedure TAtlasUnitCompareCellsTests.EmptyTextOfPhaseAndOutcome;
begin
  FView.Reading.Outcome := TAtlasVcsOutcome.ToolMissing;
  Assert.AreEqual('Git wurde nicht gefunden (Tools › Optionen › Atlas › Versionsverwaltung).',
    TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Outcome := TAtlasVcsOutcome.Failed;
  Assert.AreEqual('Die Stände ließen sich nicht lesen.', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Stand.Shallow := True;
  Assert.AreEqual('Der Stand davor fehlt, weil der Klon flach ist. „git fetch --unshallow“ holt ihn.',
    TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Stand.Shallow := False;
  FView.Query.Source := TAtlasCompareSource.BranchPoint;
  Assert.AreEqual('Zum aktuellen Branch gibt es keinen Abzweigpunkt.', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Outcome := TAtlasVcsOutcome.Ok;
  FView.Reading.Units := nil;
  Assert.AreEqual('Gegenüber dem Abzweigpunkt ist keine Unit geändert.', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Phase := TAtlasComparePhase.NoUnit;
  Assert.AreEqual('Im Editor ist keine Unit offen, die Atlas vergleichen kann.',
    TAtlasUnitCompareCells.EmptyText(FView));
end;

procedure TAtlasUnitCompareCellsTests.LinesTitleNamesLines;
var
  mRow: TAtlasCompareRow;
begin
  FView.Reading.Units[0].Entries := TArray<TAtlasCompareEntry>.Create(Method(TAtlasCompareState.Changed));
  mRow := Row(TAtlasCompareRowKind.EntryRow, 0, '');
  Assert.AreEqual('TFoo.Go(string) (Z. 118 ↔ 131)', TAtlasUnitCompareCells.LinesTitle(FView, mRow));
  FView.Reading.Units[0].Entries[0].NewSpans := nil;
  Assert.AreEqual('TFoo.Go(string) (Z. 118)', TAtlasUnitCompareCells.LinesTitle(FView, mRow));
  mRow := Row(TAtlasCompareRowKind.OwnerRow, -1, 'TFoo');
  Assert.AreEqual('TFoo', TAtlasUnitCompareCells.LinesTitle(FView, mRow));
  Assert.AreEqual('Foo.pas', TAtlasUnitCompareCells.LinesTitle(FView, Row(TAtlasCompareRowKind.UnitRow, -1, '')));
end;

procedure TAtlasUnitCompareCellsTests.TextsOfUnitAreNamed;
var
  mRow: TAtlasCompareRow;
begin
  FView.Reading.Units[0].Entries := TArray<TAtlasCompareEntry>.Create(Method(TAtlasCompareState.Changed));
  mRow := Row(TAtlasCompareRowKind.EntryRow, 0, '');
  FView.Reading.Units[0].Texts := TAtlasCompareTexts.Released;
  Assert.AreEqual('TFoo.Go(string) (Z. 118 ↔ 131) · wird gelesen …', TAtlasUnitCompareCells.LinesTitle(FView, mRow));
  Assert.AreEqual('', TAtlasUnitCompareCells.Note(FView.Reading.Units[0]));
  FView.Reading.Units[0].Texts := TAtlasCompareTexts.Outdated;
  Assert.AreEqual('Foo.pas', TAtlasUnitCompareCells.LinesTitle(FView, mRow), 'es steht die ganze Unit da');
  Assert.StartsWith('Die Unit ist seit dem Vergleich geändert.',
    TAtlasUnitCompareCells.Note(FView.Reading.Units[0]));
  FView.Reading.Units[0].Texts := TAtlasCompareTexts.Lost;
  Assert.StartsWith('Der Text der Unit ließ sich nicht noch einmal lesen.',
    TAtlasUnitCompareCells.Note(FView.Reading.Units[0]));
end;

procedure TAtlasUnitCompareCellsTests.StampNamesBothSides;
var
  mStamp: string;
begin
  FView.Query.Source := TAtlasCompareSource.Texts;
  FView.Query.OldLabel := '5';
  FView.Query.NewLabel := '7';
  mStamp := FView.Stamp;
  Assert.AreEqual(mStamp, FView.Stamp);
  FView.Query.NewLabel := '8';
  Assert.AreNotEqual(mStamp, FView.Stamp);
end;

procedure TAtlasUnitCompareCellsTests.RowKeyIsStable;
var
  mKey: string;
begin
  FView.Reading.Units[0].Entries := TArray<TAtlasCompareEntry>.Create(Method(TAtlasCompareState.Changed),
    Method(TAtlasCompareState.Same));
  mKey := TAtlasUnitCompareCells.RowKey(FView, Row(TAtlasCompareRowKind.EntryRow, 0, ''));
  Assert.AreEqual(mKey, TAtlasUnitCompareCells.RowKey(FView, Row(TAtlasCompareRowKind.EntryRow, 1, '')));
  FView.Reading.Units[0].Entries[1].Name := 'Go(Integer)';
  Assert.AreNotEqual(mKey, TAtlasUnitCompareCells.RowKey(FView, Row(TAtlasCompareRowKind.EntryRow, 1, '')));
  FView.Reading.Units[0].FileName := 'Bar.pas';
  Assert.AreNotEqual(mKey, TAtlasUnitCompareCells.RowKey(FView, Row(TAtlasCompareRowKind.EntryRow, 0, '')));
end;

procedure TAtlasUnitCompareCellsTests.UnreadableUnitSaysSo;
var
  mUnit: TAtlasCompareUnit;
  mKind: TAtlasCompareUnitKind;
begin
  mUnit := FView.Reading.Units[0];
  mUnit.Progress := TAtlasCompareProgress.Unreadable;
  for mKind := Low(TAtlasCompareUnitKind) to High(TAtlasCompareUnitKind) do
  begin
    mUnit.Kind := mKind;
    Assert.AreEqual('Foo.pas · nicht lesbar', UnitText(mUnit));
  end;
  mUnit.Outcome := TAtlasVcsOutcome.LoginNeeded;
  Assert.AreEqual('Foo.pas · nicht lesbar: Git braucht eine Anmeldung am Server.', UnitText(mUnit));
end;

procedure TAtlasUnitCompareCellsTests.UnitByLinesIsChange;
begin
  FView.Reading.Units[0].Progress := TAtlasCompareProgress.ByLines;
  Assert.IsTrue(TAtlasUnitCompareCells.RowTone(FView, Row(TAtlasCompareRowKind.UnitRow, -1, '')) =
    TAtlasCompareTone.Normal, 'keine Zeile anders');
  FView.Reading.Units[0].LinesRemoved := 1;
  Assert.IsTrue(TAtlasUnitCompareCells.RowTone(FView, Row(TAtlasCompareRowKind.UnitRow, -1, '')) =
    TAtlasCompareTone.Changed, 'eine Zeile weg');
end;

procedure TAtlasUnitCompareCellsTests.EmptyTextNamesMoreThanSpace;
begin
  FView.Reading.Units[0].OldText := '  public'#10'b';
  FView.Reading.Units[0].NewText := 'b';
  Assert.AreEqual('An Klassen und Methoden hat sich nichts geändert.', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Units[0].OldText := 'b'#9#13#10;
  Assert.AreEqual('An der Unit hat sich nur Leerraum geändert.', TAtlasUnitCompareCells.EmptyText(FView));
end;

procedure TAtlasUnitCompareCellsTests.EmptyTextNamesTheSystem;
begin
  FView.Reading.Outcome := TAtlasVcsOutcome.LoginNeeded;
  Assert.AreEqual('Git braucht eine Anmeldung am Server.', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Kind := TAtlasVcsKind.Svn;
  Assert.AreEqual('SVN braucht eine Anmeldung am Server.', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Reading.Outcome := TAtlasVcsOutcome.TimedOut;
  Assert.StartsWith('SVN ', TAtlasUnitCompareCells.EmptyText(FView));
  FView.Phase := TAtlasComparePhase.Loading;
  Assert.DoesNotContain(TAtlasUnitCompareCells.EmptyText(FView), 'SVN', 'der alte Fehler gilt nicht mehr');
  Assert.AreNotEqual('', TAtlasUnitCompareCells.EmptyText(FView));
end;

procedure TAtlasUnitCompareCellsTests.OnlyOwnStandsFollowTheEditor;
begin
  FView.Query.Source := TAtlasCompareSource.LastCommit;
  Assert.IsTrue(FView.InEditor);
  FView.Query.Source := TAtlasCompareSource.BranchPoint;
  Assert.IsTrue(FView.InEditor);
  FView.Query.Source := TAtlasCompareSource.Commit;
  Assert.IsFalse(FView.InEditor);
  FView.Query.Source := TAtlasCompareSource.Texts;
  Assert.IsFalse(FView.InEditor);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitCompareCellsTests);

end.
