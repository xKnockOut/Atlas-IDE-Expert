/// <summary>Rechnung zum Atlas-Vergleich (#2055): Serverantwort, Baum, Zählung, Zeilenvergleich und Stelle im Editor.
/// </summary>
unit Atlas.IDE.VersionControl.UnitCompare.Providers.Plan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.UnitCompare.Contract;

type
  /// <summary>TAtlasUnitComparePlan über IAtlasUnitComparePlan.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasUnitComparePlanTests = class
  private
    FPlan: IAtlasUnitComparePlan;
    /// <summary>Unit mit den Einträgen AEntries der Serverantwort.</summary>
    function UnitWith(const AEntries: string): TAtlasCompareUnit;
    /// <summary>Zeilen des Baums als „Tiefe Art Überschrift/Name“, durch „|“ getrennt.</summary>
    function Shape(const AUnits: TArray<TAtlasCompareUnit>; ATree, AOnlyChanges, AHideMoved: Boolean): string;
    /// <summary>Zeilenvergleich als Text: Zeichen und Inhalt, durch „|“ getrennt.</summary>
    function Diff(const AUnit: TAtlasCompareUnit; const AEntries: TArray<Integer>): string;
  public
    /// <summary>Neue Rechnung je Test.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Rechnung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Beide Stände gehen als Base64 an den Server, dazu der Wunsch nach dem Baum.</summary>
    [Test]
    procedure ArgumentsCarryBothTexts;
    /// <summary>Einträge mit Zustand, Richtung, Art, Namen, Orten und Zeilen.</summary>
    [Test]
    procedure ReadsEntries;
    /// <summary>Lässt sich ein Stand nicht zerlegen, gilt der Zeilenvergleich mit der Stelle des Fehlers.</summary>
    [Test]
    procedure BrokenSideMeansLines;
    /// <summary>Unlesbare Antwort und unbekannter Zustand: Zeilenvergleich statt falscher Einträge.</summary>
    [Test]
    procedure UnreadableAnswerMeansLines;
    /// <summary>uses-Klauseln und Klassen sind Überschriften, freie Routinen stehen daneben.</summary>
    [Test]
    procedure RowsGroupByClassAndUses;
    /// <summary>„Nur Änderungen“ und „Verschobene ausblenden“ wirken unabhängig; leere Klassen fallen weg.</summary>
    [Test]
    procedure RowsFollowFilter;
    /// <summary>Beim Branch steht über den Einträgen ihre Unit, auch ohne sichtbare Einträge.</summary>
    [Test]
    procedure RowsOfBranchNameUnits;
    /// <summary>Rechts stehen die Zeilen der geänderten Klasse selbst, sonst die ihrer sichtbaren Mitglieder.</summary>
    [Test]
    procedure RowsNameShownEntries;
    /// <summary>Zwei Typen gleichen Namens (Zweige von $IFDEF): Der zweite steht unter dem ersten, nichts geht
    /// verloren.</summary>
    [Test]
    procedure RowsKeepSecondTypeOfSameName;
    /// <summary>Zählung je Zustand, dazu neue, entfernte und noch nicht verglichene Units.</summary>
    [Test]
    procedure TotalsCountStatesAndUnits;
    /// <summary>Eine Methode zeigt nur ihre eigenen Zeilen, Deklaration und Rumpf durch eine Lücke getrennt.</summary>
    [Test]
    procedure LinesOfEntryOnly;
    /// <summary>Deklaration und Rumpf werden je für sich verglichen, auch wenn sonst nichts gleich ist.</summary>
    [Test]
    procedure LinesCompareBlocksInPairs;
    /// <summary>Ganze Unit: drei gleiche Zeilen um jede Änderung, dazwischen eine Lücke, Nummern beider Seiten.
    /// </summary>
    [Test]
    procedure LinesOfUnitWithContext;
    /// <summary>Große Unit mit einer Änderung oben und einer weit unten: zwei kurze Ausschnitte, nicht die ganze
    /// Datei.</summary>
    [Test]
    procedure LinesOfLargeUnitStayShort;
    /// <summary>Neue und entfernte Unit: alle Zeilen auf einer Seite.</summary>
    [Test]
    procedure LinesOfNewAndRemovedUnit;
    /// <summary>Der Editor geht am Rumpf der Methode auf, bei Feldern an der Deklaration.</summary>
    [Test]
    procedure PlaceIsBodyOfRoutine;
    /// <summary>Entferntes hat keine Stelle; eine Unit geht an ihrer ersten Änderung auf.</summary>
    [Test]
    procedure PlaceOfRemovedAndUnit;
    /// <summary>Auch nach einer gelöschten ersten Zeile stehen drei gleiche Zeilen dahinter.</summary>
    [Test]
    procedure LinesAfterRemovedFirstLine;
    /// <summary>Hat sich der Text im Editor geändert, zieht die Zeile mit; eine geänderte führt an den Anfang der
    /// Änderung.</summary>
    [Test]
    procedure PlaceFollowsEditedText;
    /// <summary>Ohne Texte bleiben Einträge, Zählung und Stellen; die Zeilen kommen mit den Texten wieder.</summary>
    [Test]
    procedure ReleasedUnitGetsTextsBack;
    /// <summary>Ein anderer neuer Stand passt nicht zu den Einträgen: Gezeigt wird die ganze Unit, auch nach erneutem
    /// Freigeben.</summary>
    [Test]
    procedure OtherTextIsOutdated;
    /// <summary>Lässt sich die Unit nicht noch einmal lesen, bleibt ihr Ergebnis.</summary>
    [Test]
    procedure UnreadableTextIsLost;
    /// <summary>Zwei Fassungen aus dem Verlauf: der Name mit Pascal-Endung, sonst der neue ohne den Zusatz der
    /// Sicherung, sonst der alte.</summary>
    [Test]
    procedure FileNameOfTexts;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Atlas.IDE.VersionControl.UnitCompare.Providers.Plan;

const
  cUses = '{"state":"added","kind":"uses","name":"System.StrUtils","place":"implementation","new":[9,9]}';
  cClass = '{"state":"same","kind":"type","owner":"TFoo","place":"interface","old":[2,2],"new":[2,2]}';
  cMoved = '{"state":"moved","move":"down","kind":"field","owner":"TFoo","name":"FA","old":[3,3],"new":[5,5]}';
  cChanged = '{"state":"changed","kind":"routine","owner":"TFoo","name":"Go(string)","place":"public",' +
    '"oldPlace":"private","old":[4,4,12,14],"new":[3,3,12,15]}';
  cFree = '{"state":"renamed","kind":"routine","name":"LineOf","oldName":"LineAt","places":4,' +
    '"old":[20,22],"new":[21,23]}';
  cRemoved = '{"state":"removed","kind":"routine","name":"Old","old":[30,31]}';

{ TAtlasUnitComparePlanTests }

procedure TAtlasUnitComparePlanTests.Setup;
begin
  FPlan := TAtlasUnitComparePlan.Create;
end;

procedure TAtlasUnitComparePlanTests.TearDown;
begin
  FPlan := nil;
end;

function TAtlasUnitComparePlanTests.UnitWith(const AEntries: string): TAtlasCompareUnit;
begin
  Result := Default(TAtlasCompareUnit);
  Result.FileName := 'Foo.pas';
  Result := FPlan.Read(Result, '{"tree":{"parsed":true,"entries":[' + AEntries + ']}}');
end;

function TAtlasUnitComparePlanTests.Shape(const AUnits: TArray<TAtlasCompareUnit>; ATree, AOnlyChanges,
  AHideMoved: Boolean): string;
var
  mFilter: TAtlasCompareFilter;
  mRow: TAtlasCompareRow;
  mName: string;
begin
  Result := '';
  mFilter.OnlyChanges := AOnlyChanges;
  mFilter.HideMoved := AHideMoved;
  for mRow in FPlan.Rows(AUnits, ATree, mFilter) do
  begin
    mName := mRow.Heading;
    if mRow.Kind = TAtlasCompareRowKind.EntryRow then
    begin
      mName := AUnits[mRow.UnitIndex].Entries[mRow.Entry].Name;
    end;
    if mRow.Kind = TAtlasCompareRowKind.UnitRow then
    begin
      mName := AUnits[mRow.UnitIndex].FileName;
    end;
    Result := Result + Format('|%d %s %s', [mRow.Level,
      GetEnumName(TypeInfo(TAtlasCompareRowKind), Ord(mRow.Kind)).Replace('Row', ''), mName]);
  end;
  Result := Result.Substring(1);
end;

function TAtlasUnitComparePlanTests.Diff(const AUnit: TAtlasCompareUnit; const AEntries: TArray<Integer>): string;
const
  cMarks: array[TAtlasCompareLineKind] of string = (' ', '-', '+', '~');
var
  mLine: TAtlasCompareLine;
begin
  Result := '';
  for mLine in FPlan.Lines(AUnit, AEntries) do
  begin
    Result := Result + '|' + cMarks[mLine.Kind] + mLine.Text;
  end;
  Result := Result.Substring(1);
end;

procedure TAtlasUnitComparePlanTests.ArgumentsCarryBothTexts;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := Default(TAtlasCompareUnit);
  mUnit.OldText := 'ab';
  mUnit.NewText := 'ä';
  Assert.AreEqual('[{"old":"YWI=","new":"w6Q=","tree":true}]', FPlan.Arguments(mUnit));
end;

procedure TAtlasUnitComparePlanTests.ReadsEntries;
var
  mUnit: TAtlasCompareUnit;
  mEntry: TAtlasCompareEntry;
begin
  mUnit := UnitWith(cChanged + ',' + cMoved + ',' + cFree);
  Assert.AreEqual(Ord(TAtlasCompareProgress.Ready), Ord(mUnit.Progress));
  Assert.AreEqual(3, Integer(Length(mUnit.Entries)));
  mEntry := mUnit.Entries[0];
  Assert.AreEqual(Ord(TAtlasCompareState.Changed), Ord(mEntry.State));
  Assert.AreEqual(Ord(TAtlasCompareKind.Routine), Ord(mEntry.Kind));
  Assert.AreEqual('TFoo.Go(string) private>public', mEntry.Owner + '.' + mEntry.Name + ' ' + mEntry.OldPlace + '>' +
    mEntry.Place);
  Assert.AreEqual(0, mEntry.Places);
  Assert.AreEqual(4, mUnit.Entries[2].Places);
  Assert.AreEqual(2, Integer(Length(mEntry.NewSpans)));
  Assert.AreEqual(12, mEntry.NewSpans[1].First);
  Assert.AreEqual(15, mEntry.NewSpans[1].Last);
  Assert.AreEqual(Ord(TAtlasCompareMove.Down), Ord(mUnit.Entries[1].Move));
  Assert.AreEqual('LineAt', mUnit.Entries[2].OldName);
end;

procedure TAtlasUnitComparePlanTests.BrokenSideMeansLines;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := Default(TAtlasCompareUnit);
  mUnit.OldText := 'a'#10'b'#10'c';
  mUnit.NewText := 'a'#10'x'#10'y'#10'c';
  mUnit := FPlan.Read(mUnit, '{"tree":{"parsed":false,"side":"old","line":42}}');
  Assert.AreEqual(Ord(TAtlasCompareProgress.ByLines), Ord(mUnit.Progress));
  Assert.AreEqual(Ord(TAtlasCompareReason.OldBroken), Ord(mUnit.Reason));
  Assert.AreEqual(42, mUnit.BrokenLine);
  Assert.AreEqual(2, mUnit.LinesAdded);
  Assert.AreEqual(1, mUnit.LinesRemoved);
  mUnit := FPlan.Read(mUnit, '{"tree":{"parsed":false,"side":"new","line":3}}');
  Assert.AreEqual(Ord(TAtlasCompareReason.NewBroken), Ord(mUnit.Reason));
end;

procedure TAtlasUnitComparePlanTests.UnreadableAnswerMeansLines;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := FPlan.Read(Default(TAtlasCompareUnit), '');
  Assert.AreEqual(Ord(TAtlasCompareProgress.ByLines), Ord(mUnit.Progress));
  Assert.AreEqual(Ord(TAtlasCompareReason.NoAnswer), Ord(mUnit.Reason));
  mUnit := UnitWith('{"state":"new?","kind":"routine","name":"A"}');
  Assert.AreEqual(Ord(TAtlasCompareReason.NoAnswer), Ord(mUnit.Reason));
  mUnit := UnitWith('{"state":"added","kind":"routine","name":"A","new":[4]}');
  Assert.AreEqual(Ord(TAtlasCompareReason.NoAnswer), Ord(mUnit.Reason));
end;

procedure TAtlasUnitComparePlanTests.RowsGroupByClassAndUses;
begin
  Assert.AreEqual('0 Uses implementation|1 Entry System.StrUtils|0 Owner TFoo|1 Entry FA|1 Entry Go(string)|' +
    '0 Entry LineOf|0 Entry Old',
    Shape([UnitWith(string.Join(',', [cUses, cClass, cMoved, cFree, cChanged, cRemoved]))], False, False, False));
end;

procedure TAtlasUnitComparePlanTests.RowsFollowFilter;
var
  mUnits: TArray<TAtlasCompareUnit>;
begin
  mUnits := TArray<TAtlasCompareUnit>.Create(UnitWith(string.Join(',', [cClass, cMoved, cFree])));
  Assert.AreEqual('0 Owner TFoo|1 Entry FA|0 Entry LineOf', Shape(mUnits, False, True, False));
  Assert.AreEqual('0 Entry LineOf', Shape(mUnits, False, True, True));
  Assert.AreEqual('0 Owner TFoo|0 Entry LineOf', Shape(mUnits, False, False, True));
end;

procedure TAtlasUnitComparePlanTests.RowsOfBranchNameUnits;
var
  mNew: TAtlasCompareUnit;
begin
  mNew := Default(TAtlasCompareUnit);
  mNew.FileName := 'New.pas';
  mNew.Kind := TAtlasCompareUnitKind.NewUnit;
  Assert.AreEqual('0 Unit Foo.pas|1 Owner TFoo|2 Entry Go(string)|0 Unit New.pas',
    Shape([UnitWith(cClass + ',' + cChanged), mNew], True, True, True));
end;

procedure TAtlasUnitComparePlanTests.RowsNameShownEntries;
var
  mFilter: TAtlasCompareFilter;
  mRows: TArray<TAtlasCompareRow>;
begin
  mFilter := Default(TAtlasCompareFilter);
  mRows := FPlan.Rows([UnitWith(cClass + ',' + cMoved + ',' + cChanged)], False, mFilter);
  Assert.AreEqual(0, mRows[0].Entry);
  Assert.AreEqual(2, Integer(Length(mRows[0].Shown)));
  Assert.AreEqual(2, mRows[0].Shown[1]);
  Assert.AreEqual(2, mRows[2].Shown[0]);
  mRows := FPlan.Rows([UnitWith(cClass.Replace('same', 'changed') + ',' + cMoved)], False, mFilter);
  Assert.AreEqual(1, Integer(Length(mRows[0].Shown)));
  Assert.AreEqual(0, mRows[0].Shown[0]);
  mRows := FPlan.Rows([UnitWith(cUses)], False, mFilter);
  Assert.AreEqual(-1, mRows[0].Entry);
end;

procedure TAtlasUnitComparePlanTests.RowsKeepSecondTypeOfSameName;
var
  mFilter: TAtlasCompareFilter;
  mRows: TArray<TAtlasCompareRow>;
begin
  mFilter := Default(TAtlasCompareFilter);
  mFilter.OnlyChanges := True;
  mRows := FPlan.Rows([UnitWith(cClass.Replace('same', 'changed') + ',' + cClass)], False, mFilter);
  Assert.AreEqual(1, Integer(Length(mRows)));
  Assert.AreEqual(0, mRows[0].Entry);
  mRows := FPlan.Rows([UnitWith(cClass + ',' + cClass.Replace('same', 'changed'))], False, mFilter);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(1, mRows[1].Entry);
end;

procedure TAtlasUnitComparePlanTests.TotalsCountStatesAndUnits;
var
  mNew, mRemoved, mLines: TAtlasCompareUnit;
  mTotals: TAtlasCompareTotals;
begin
  mNew := Default(TAtlasCompareUnit);
  mNew.Kind := TAtlasCompareUnitKind.NewUnit;
  mNew.LinesAdded := 40;
  mRemoved := Default(TAtlasCompareUnit);
  mRemoved.Kind := TAtlasCompareUnitKind.RemovedUnit;
  mLines := Default(TAtlasCompareUnit);
  mLines.NewText := 'a'#10'b';
  mLines := FPlan.ByLines(mLines, TAtlasCompareReason.NoServer);
  mTotals := FPlan.Totals([UnitWith(string.Join(',', [cUses, cClass, cMoved, cFree, cChanged])),
    UnitWith(cChanged), mNew, mRemoved, mLines]);
  Assert.AreEqual(2, mTotals.States[TAtlasCompareState.Changed]);
  Assert.AreEqual(1, mTotals.States[TAtlasCompareState.Added]);
  Assert.AreEqual(1, mTotals.States[TAtlasCompareState.Moved]);
  Assert.AreEqual(1, mTotals.States[TAtlasCompareState.Renamed]);
  Assert.AreEqual(1, mTotals.NewUnits);
  Assert.AreEqual(1, mTotals.RemovedUnits);
  Assert.AreEqual(2, mTotals.Waiting);
  Assert.AreEqual(2, mTotals.LinesAdded);
end;

procedure TAtlasUnitComparePlanTests.LinesOfEntryOnly;
var
  mUnit: TAtlasCompareUnit;
  mLines: TArray<TAtlasCompareLine>;
begin
  mUnit := UnitWith('{"state":"changed","kind":"routine","name":"A","old":[2,2,5,7],"new":[1,1,5,7]}');
  mUnit.OldText := '1'#10'decl'#10'3'#10'4'#10'head'#10'old'#10'end'#10'8';
  mUnit.NewText := 'decl'#10'2'#10'3'#10'4'#10'head'#10'new'#10'end'#10'9';
  Assert.AreEqual(' decl|~| head|-old|+new| end', Diff(mUnit, [0]));
  mLines := FPlan.Lines(mUnit, [0]);
  Assert.AreEqual('2/1 6/0 0/6', Format('%d/%d %d/%d %d/%d', [mLines[0].OldNumber, mLines[0].NewNumber,
    mLines[3].OldNumber, mLines[3].NewNumber, mLines[4].OldNumber, mLines[4].NewNumber]));
end;

procedure TAtlasUnitComparePlanTests.LinesCompareBlocksInPairs;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := UnitWith('{"state":"changed","kind":"routine","name":"A","old":[1,1,3,3],"new":[1,1,3,3]},' +
    '{"state":"added","kind":"routine","name":"B","new":[1,1,3,3]}');
  mUnit.OldText := 'a'#10'-'#10'b';
  mUnit.NewText := 'c'#10'-'#10'd';
  Assert.AreEqual('-a|+c|~|-b|+d', Diff(mUnit, [0]));
  Assert.AreEqual('+c|~|+d', Diff(mUnit, [1]));
  Assert.AreEqual('-a|+c|~|-b|+d|~|+c|~|+d', Diff(mUnit, [0, 1]));
end;

procedure TAtlasUnitComparePlanTests.LinesOfUnitWithContext;
var
  mUnit: TAtlasCompareUnit;
  mLines: TArray<TAtlasCompareLine>;
begin
  mUnit := Default(TAtlasCompareUnit);
  mUnit.OldText := string.Join(#13#10, TArray<string>.Create('1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11',
    '12', '13'));
  mUnit.NewText := string.Join(#13#10, TArray<string>.Create('1', '2', '3', '4', 'x', '6', '7', '8', '9', '10', '11',
    '12', 'y', '13'));
  Assert.AreEqual(' 2| 3| 4|-5|+x| 6| 7| 8|~| 10| 11| 12|+y| 13', Diff(mUnit, nil));
  mLines := FPlan.Lines(mUnit, nil);
  Assert.AreEqual(13, mLines[High(mLines)].OldNumber);
  Assert.AreEqual(14, mLines[High(mLines)].NewNumber);
  mUnit.NewText := mUnit.OldText;
  Assert.AreEqual('', Diff(mUnit, nil));
end;

procedure TAtlasUnitComparePlanTests.LinesOfLargeUnitStayShort;
const
  cCount = 2500;
  cFirst = 20;
  cLast = 2400;
var
  mLines: TArray<string>;
  mIndex: Integer;
  mUnit: TAtlasCompareUnit;
begin
  mLines := nil;
  SetLength(mLines, cCount);
  for mIndex := 0 to cCount - 1 do
  begin
    mLines[mIndex] := 'z' + IntToStr(mIndex + 1);
  end;
  mUnit := Default(TAtlasCompareUnit);
  mUnit.OldText := string.Join(#10, mLines);
  mLines[cFirst] := 'oben';
  mLines[cLast] := 'unten';
  mUnit.NewText := string.Join(#10, mLines);
  Assert.AreEqual(' z18| z19| z20|-z21|+oben| z22| z23| z24|~|' +
    ' z2398| z2399| z2400|-z2401|+unten| z2402| z2403| z2404', Diff(mUnit, nil));
  mUnit := FPlan.ByLines(mUnit, TAtlasCompareReason.NoServer);
  Assert.AreEqual(2, mUnit.LinesAdded);
  Assert.AreEqual(2, mUnit.LinesRemoved);
end;

procedure TAtlasUnitComparePlanTests.LinesOfNewAndRemovedUnit;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := Default(TAtlasCompareUnit);
  mUnit.NewText := 'a'#10'b';
  Assert.AreEqual('+a|+b', Diff(mUnit, nil));
  mUnit.OldText := 'c';
  mUnit.NewText := '';
  Assert.AreEqual('-c', Diff(mUnit, nil));
end;

procedure TAtlasUnitComparePlanTests.PlaceIsBodyOfRoutine;
var
  mUnit: TAtlasCompareUnit;
  mRows: TArray<TAtlasCompareRow>;
begin
  mUnit := UnitWith(string.Join(',', [cClass, cMoved, cChanged]));
  mRows := FPlan.Rows([mUnit], False, Default(TAtlasCompareFilter));
  Assert.AreEqual(1, FPlan.PlaceOf(mUnit, mRows[0]), 'Klasse');
  Assert.AreEqual(4, FPlan.PlaceOf(mUnit, mRows[1]), 'Feld');
  Assert.AreEqual(11, FPlan.PlaceOf(mUnit, mRows[2]), 'Rumpf');
end;

procedure TAtlasUnitComparePlanTests.PlaceOfRemovedAndUnit;
var
  mUnit: TAtlasCompareUnit;
  mRows: TArray<TAtlasCompareRow>;
begin
  mUnit := UnitWith(cRemoved);
  mUnit.OldText := 'a'#10'b'#10'c';
  mUnit.NewText := 'a'#10'b'#10'x';
  mRows := FPlan.Rows([mUnit], True, Default(TAtlasCompareFilter));
  Assert.AreEqual(2, FPlan.PlaceOf(mUnit, mRows[0]), 'Unit');
  Assert.AreEqual(-1, FPlan.PlaceOf(mUnit, mRows[1]), 'entfernte Routine');
  mUnit.Kind := TAtlasCompareUnitKind.RemovedUnit;
  Assert.AreEqual(-1, FPlan.PlaceOf(mUnit, mRows[0]), 'entfernte Unit');
end;

procedure TAtlasUnitComparePlanTests.LinesAfterRemovedFirstLine;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := Default(TAtlasCompareUnit);
  mUnit.OldText := string.Join(#10, 'kopf a b c d e f g h i alt z'.Split([' ']));
  mUnit.NewText := string.Join(#10, 'a b c d e f g h i neu z'.Split([' ']));
  Assert.AreEqual('-kopf| a| b| c|~| g| h| i|-alt|+neu| z', Diff(mUnit, nil));
end;

procedure TAtlasUnitComparePlanTests.PlaceFollowsEditedText;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := Default(TAtlasCompareUnit);
  mUnit.NewText := 'a'#13#10'b'#13#10'c'#13#10'd';
  Assert.AreEqual(2, FPlan.PlaceIn(mUnit, '', 2), 'nicht im Editor');
  Assert.AreEqual(2, FPlan.PlaceIn(mUnit, 'a'#10'b'#10'c'#10'd', 2), 'nur andere Zeilenenden');
  Assert.AreEqual(5, FPlan.PlaceIn(mUnit, 'x'#13#10'y'#13#10'z'#13#10'a'#13#10'b'#13#10'c'#13#10'd', 2),
    'drei Zeilen davor');
  Assert.AreEqual(1, FPlan.PlaceIn(mUnit, 'a'#13#10'B'#13#10'C'#13#10'd', 2), 'selbst geändert');
  Assert.AreEqual(0, FPlan.PlaceIn(mUnit, 'x'#13#10'b'#13#10'c'#13#10'd', 0), 'erste Zeile geändert');
  Assert.AreEqual(-1, FPlan.PlaceIn(mUnit, 'x', -1), 'keine Stelle');
end;

/// <summary>Verglichene Unit mit einer geänderten Methode in Zeile 3.</summary>
function ComparedUnit(const APlan: IAtlasUnitComparePlan): TAtlasCompareUnit;
begin
  Result := Default(TAtlasCompareUnit);
  Result.FileName := 'Foo.pas';
  Result.OldText := 'a'#10'b'#10'c'#10'd'#10;
  Result.NewText := 'a'#10'b'#10'C'#10'd'#10;
  Result := APlan.Read(Result, '{"tree":{"parsed":true,"entries":[{"state":"changed","kind":"routine","name":"Go",' +
    '"old":[3,3],"new":[3,3]}]}}');
end;

procedure TAtlasUnitComparePlanTests.ReleasedUnitGetsTextsBack;
var
  mUnit, mReleased, mBack: TAtlasCompareUnit;
  mRows: TArray<TAtlasCompareRow>;
begin
  mUnit := ComparedUnit(FPlan);
  mRows := FPlan.Rows([mUnit], True, Default(TAtlasCompareFilter));
  mReleased := FPlan.Release(mUnit);
  Assert.AreEqual('', mReleased.OldText + mReleased.NewText);
  Assert.AreEqual<TAtlasCompareTexts>(TAtlasCompareTexts.Released, mReleased.Texts);
  Assert.AreEqual(1, FPlan.Totals([mReleased]).States[TAtlasCompareState.Changed]);
  Assert.AreEqual('', Diff(mReleased, nil));
  Assert.AreEqual(2, FPlan.PlaceOf(mReleased, mRows[0]), 'erste Änderung der Unit');
  Assert.AreEqual(2, FPlan.PlaceOf(mReleased, mRows[1]), 'Methode');
  Assert.AreEqual(4, FPlan.PlaceIn(mReleased, 'x'#10'y'#10 + mUnit.NewText, 2), 'im Editor verschoben');
  Assert.AreEqual(2, FPlan.PlaceIn(mReleased, '', 2), 'nicht im Editor');
  mUnit.NewText := mUnit.NewText.Replace(#10, #13#10) + #13#10;
  mBack := FPlan.WithTexts(mReleased, mUnit);
  Assert.AreEqual<TAtlasCompareTexts>(TAtlasCompareTexts.Present, mBack.Texts, 'nur andere Zeilenenden');
  Assert.AreEqual('-c|+C', Diff(mBack, [0]));
end;

procedure TAtlasUnitComparePlanTests.OtherTextIsOutdated;
var
  mUnit, mRead: TAtlasCompareUnit;
  mRows: TArray<TAtlasCompareRow>;
begin
  mUnit := FPlan.Release(ComparedUnit(FPlan));
  mRows := FPlan.Rows([mUnit], True, Default(TAtlasCompareFilter));
  mRead := ComparedUnit(FPlan);
  mRead.NewText := 'neu'#10 + mRead.NewText;
  mUnit := FPlan.WithTexts(mUnit, mRead);
  Assert.AreEqual<TAtlasCompareTexts>(TAtlasCompareTexts.Outdated, mUnit.Texts);
  Assert.AreEqual('+neu| a| b|-c|+C| d', Diff(mUnit, [0]).TrimRight(['|', ' ']));
  Assert.AreEqual(3, FPlan.PlaceIn(mUnit, 'neu'#10'a'#10'b'#10'C'#10'd', 3), 'Zeilen des gelesenen Standes');
  Assert.AreEqual(0, FPlan.PlaceOf(mUnit, mRows[0]), 'erste Änderung des gelesenen Standes');
  Assert.AreEqual(3, FPlan.PlaceOf(mUnit, mRows[1]), 'die Methode ist gewandert');
  mUnit := FPlan.WithTexts(FPlan.Release(mUnit), mRead);
  Assert.AreEqual<TAtlasCompareTexts>(TAtlasCompareTexts.Outdated, mUnit.Texts, 'gemessen am verglichenen Stand');
end;

procedure TAtlasUnitComparePlanTests.UnreadableTextIsLost;
var
  mUnit, mRead: TAtlasCompareUnit;
begin
  mUnit := FPlan.Release(ComparedUnit(FPlan));
  mRead := mUnit;
  mRead.Progress := TAtlasCompareProgress.Unreadable;
  mUnit := FPlan.WithTexts(mUnit, mRead);
  Assert.AreEqual<TAtlasCompareTexts>(TAtlasCompareTexts.Lost, mUnit.Texts);
  Assert.AreEqual<TAtlasCompareProgress>(TAtlasCompareProgress.Ready, mUnit.Progress);
  Assert.AreEqual('', Diff(mUnit, nil));
  Assert.AreEqual<TAtlasCompareTexts>(TAtlasCompareTexts.Released, FPlan.Release(mUnit).Texts, 'neuer Versuch');
end;

procedure TAtlasUnitComparePlanTests.FileNameOfTexts;
begin
  Assert.AreEqual('C:\k\U3.pas', FPlan.FileNameOf('C:\k\U3.pas', 'C:\k\__history\U3.pas.~2~'));
  Assert.AreEqual('C:\k\U3.pas', FPlan.FileNameOf('C:\k\__history\U3.pas.~2~', 'C:\k\U3.pas'));
  Assert.AreEqual('C:\k\U3.pas', FPlan.FileNameOf('', 'C:\k\U3.pas'));
  Assert.AreEqual('C:\h\U3.pas', FPlan.FileNameOf('C:\h\U3.pas.~4~', 'C:\h\U3.pas.~2~'));
  Assert.AreEqual('C:\k\U3.dfm', FPlan.FileNameOf('C:\k\U3.dfm', 'C:\h\U3.dfm.~2~'));
  Assert.AreEqual('U3.dfm', FPlan.FileNameOf('', 'U3.dfm.~2~'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitComparePlanTests);

end.
