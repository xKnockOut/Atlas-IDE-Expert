unit Atlas.IDE.Editor.Outline.Hosting.ChangePlan.Tests;

// Geänderte Mitglieder in der Gliederung (#2576): Zuordnung der geänderten Zeilen zu Deklaration und Rumpf,
// Löschungen, Typen, Überladungen, Rümpfe im implementation-Teil, eigene Änderung für den Filter, Zeile „Zeilen
// gelöscht“ und wann ein neuer Vergleichsstand übernommen wird.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Outline.Hosting.ChangePlan,
  Atlas.IDE.Editor.Outline.TestSupport;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineChangePlanTests = class
  public
    [Test]
    procedure NothingChangedMarksNothing;
    [Test]
    procedure ChangedDeclaration;
    [Test]
    procedure ChangedBody;
    [Test]
    procedure ChangedDeclarationAndBody;
    [Test]
    procedure NewMethodWithDeclarationAndBody;
    [Test]
    procedure NewMethodLeavesNeighboursAlone;
    [Test]
    procedure DeletedMethodLeavesNeighboursAlone;
    [Test]
    procedure NewMethodBehindChangedLine;
    [Test]
    procedure ReplacedLinesStayTogether;
    [Test]
    procedure BlocksMoveDownOnlyOverEqualLines;
    [Test]
    procedure NewBodyOfKnownDeclarationIsModified;
    [Test]
    procedure DeletedLineInBody;
    [Test]
    procedure DeletedLineInDeclaration;
    [Test]
    procedure DeletedLinesBetweenMembersGoToType;
    [Test]
    procedure DeletedLinesAtEdgesOfMembersGoToType;
    [Test]
    procedure DeletedLinesInNestedTypeGoToInnermost;
    [Test]
    procedure DeletedLinesBesideChangedLineGoToType;
    [Test]
    procedure DeletedLinesBesideChangedHeaderOfType;
    [Test]
    procedure DeletedLinesInChangedMemberGiveNoHint;
    [Test]
    procedure DeletedLinesBetweenBodiesGiveNoHint;
    [Test]
    procedure OverloadsAreKeptApart;
    [Test]
    procedure RoutinesOfImplementation;
    [Test]
    procedure CommentAboveMemberBelongsToType;
    [Test]
    procedure CommentAboveBodyBelongsToNobody;
    [Test]
    procedure NewTypeNeedsNewBodies;
    [Test]
    procedure MembersOnOneLineShareTheChange;
    [Test]
    procedure LocalRoutineAndItsMethod;
    [Test]
    procedure OwnChangeOfTypeForFilter;
    [Test]
    procedure ChangesBeyondNodesAreIgnored;
    [Test]
    procedure RowsGetMarksAndDeletedLine;
    [Test]
    procedure DeletedLineStandsBeforeInherited;
    [Test]
    procedure RowsWithoutHintsForHiddenTypes;
    [Test]
    procedure SameRowsOnlyWithoutStructuralChange;
  end;

  /// <summary>Folgen des Vergleichsstands im Takt der Gliederung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineChangeFollowerTests = class
  private
    FFake: TFakeOutlineChanges;
    FSource: IAtlasLineChangesLookup;
    FFollower: TAtlasOutlineChangeFollower;
    /// <summary>Ein Takt für AFileName mit dem Text AText.</summary>
    function Follow(const AFileName, AText: string): Boolean;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TakesNewComparisonOnce;
    [Test]
    procedure MovesBlocksDown;
    [Test]
    procedure MovesBlocksAgainForNewText;
    [Test]
    procedure MovesBlocksAgainForOtherOldLines;
    [Test]
    procedure EmptyListOnlyAtSecondTick;
    [Test]
    procedure MissingComparisonOnlyAtSecondTick;
    [Test]
    procedure WaitsForTextOfComparison;
    [Test]
    procedure OtherFileForgetsAtOnce;
    [Test]
    procedure WithoutSourceForgetsAtOnce;
    [Test]
    procedure LookupWithoutMarks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Hosting.ExtraRows,
  Atlas.IDE.Editor.Outline.Hosting.InheritedPlan,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit U;'#10 +                          // 0
    'interface'#10 +                        // 1
    'type'#10 +                             // 2
    '  TKasse = class'#10 +                 // 3
    '  private'#10 +                        // 4
    '    FSumme: Integer;'#10 +             // 5
    '    FStand: Integer;'#10 +             // 6
    '    type'#10 +                         // 7
    '      TPosten = record'#10 +           // 8
    '        Name: string;'#10 +            // 9
    '        Preis: Integer;'#10 +          // 10
    '        Menge: Integer;'#10 +          // 11
    '      end;'#10 +                       // 12
    '  public'#10 +                         // 13
    '    procedure Buchen(A: Integer;'#10 + // 14
    '      B: Integer;'#10 +                // 15
    '      C: Integer); overload;'#10 +     // 16
    '    procedure Buchen; overload;'#10 +  // 17
    '    procedure Leeren;'#10 +            // 18
    '  end;'#10 +                           // 19
    '  TArt = (aBar, aKarte);'#10 +         // 20
    'procedure Starten;'#10 +               // 21
    'implementation'#10 +                   // 22
    'procedure TKasse.Buchen(A: Integer; B: Integer; C: Integer);'#10 + // 23
    'begin'#10 +                            // 24
    '  FSumme := A;'#10 +                   // 25
    '  FStand := B;'#10 +                   // 26
    'end;'#10 +                             // 27
    #10 +                                   // 28
    'procedure TKasse.Buchen;'#10 +         // 29
    '  procedure Runden;'#10 +              // 30
    '  begin'#10 +                          // 31
    '  end;'#10 +                           // 32
    'begin'#10 +                            // 33
    '  Runden;'#10 +                        // 34
    'end;'#10 +                             // 35
    #10 +                                   // 36
    'procedure TKasse.Leeren;'#10 +         // 37
    'begin'#10 +                            // 38
    'end;'#10 +                             // 39
    #10 +                                   // 40
    'procedure Starten;'#10 +               // 41
    'begin'#10 +                            // 42
    'end;'#10 +                             // 43
    #10 +                                   // 44
    'procedure Helfen;'#10 +                // 45
    'begin'#10 +                            // 46
    'end;'#10 +                             // 47
    'end.';                                 // 48

type
  /// <summary>Puffer aus cCode und dem früheren Stand, der sich durch Einfügen, Ersetzen und Löschen ergibt.
  /// </summary>
  TBefore = record
    Old: string;
    New: string;
    /// <summary>Beide Stände gleich ACode.</summary>
    class function Of_(const ACode: string): TBefore; static;
    /// <summary>AText kam im Puffer dazu: im früheren Stand fehlt es.</summary>
    function Added(const AText: string): TBefore;
    /// <summary>AText hieß im früheren Stand AOldText.</summary>
    function Was(const AText, AOldText: string): TBefore;
    /// <summary>Vor AText standen früher die Zeilen ALines.</summary>
    function DeletedBefore(const AText, ALines: string): TBefore;
    /// <summary>Knoten des Puffers.</summary>
    function Nodes: TAtlasOutlineNodes;
    /// <summary>Änderungen von Old nach New.</summary>
    function Changes: TAtlasLineChangeList;
    /// <summary>Zuordnung der Änderungen zu den Knoten.</summary>
    function Build: TAtlasOutlineChangeSet;
    /// <summary>Gezeigte Knoten mit Marke in Reihenfolge: „Name:neu“ bzw. „Name:geändert“, mit Komma.</summary>
    function Marks: string;
    /// <summary>Knoten mit eigener Änderung (Filter „Nur geänderte“), mit Komma.</summary>
    function Own: string;
    /// <summary>Hinweise auf Löschungen: „Typ:Zeilen“, mit Komma.</summary>
    function Deleted: string;
  end;

class function TBefore.Of_(const ACode: string): TBefore;
begin
  Result.Old := ACode;
  Result.New := ACode;
end;

function TBefore.Added(const AText: string): TBefore;
begin
  Result := Was(AText, '');
end;

function TBefore.Was(const AText, AOldText: string): TBefore;
begin
  Assert.IsTrue(Pos(AText, Old) > 0, 'nicht im Quelltext: ' + AText);
  Result := Self;
  Result.Old := Old.Replace(AText, AOldText, []);
end;

function TBefore.DeletedBefore(const AText, ALines: string): TBefore;
begin
  Result := Was(AText, ALines + AText);
end;

function TBefore.Nodes: TAtlasOutlineNodes;
begin
  Result := TOutlineTest.NodesOf(New);
end;

function TBefore.Changes: TAtlasLineChangeList;
begin
  Result := TAtlasOutlineChangePlan.Aligned(TAtlasLineChanges.Compute(TTextLines.SplitLines(Old),
    TTextLines.SplitLines(New)), TTextLines.SplitLines(New));
end;

function TBefore.Build: TAtlasOutlineChangeSet;
begin
  Result := TAtlasOutlineChangePlan.Build(Nodes, Changes);
end;

/// <summary>AText mit Komma an AList anhängen.</summary>
function Joined(const AList, AText: string): string;
begin
  Result := AText;
  if AList <> '' then
  begin
    Result := AList + ',' + AText;
  end;
end;

function TBefore.Marks: string;
const
  cNames: array[TAtlasOutlineChange] of string = ('', 'neu', 'geändert');
var
  mNodes: TAtlasOutlineNodes;
  mSet: TAtlasOutlineChangeSet;
  mIndex: Integer;
begin
  Result := '';
  mNodes := Nodes;
  mSet := Build;
  Assert.AreEqual(Integer(Length(mNodes)), Integer(Length(mSet.Marks)), 'je Knoten eine Marke');
  for mIndex := 0 to High(mNodes) do
  begin
    if mSet.Marks[mIndex] <> TAtlasOutlineChange.None then
    begin
      Result := Joined(Result, mNodes[mIndex].Name + ':' + cNames[mSet.Marks[mIndex]]);
    end;
  end;
end;

function TBefore.Own: string;
var
  mNodes: TAtlasOutlineNodes;
  mSet: TAtlasOutlineChangeSet;
  mIndex: Integer;
begin
  Result := '';
  mNodes := Nodes;
  mSet := Build;
  Assert.AreEqual(Integer(Length(mNodes)), Integer(Length(mSet.Own)), 'je Knoten ein Eintrag');
  for mIndex := 0 to High(mNodes) do
  begin
    if mSet.Own[mIndex] then
    begin
      Result := Joined(Result, mNodes[mIndex].Name);
    end;
  end;
end;

function TBefore.Deleted: string;
var
  mNodes: TAtlasOutlineNodes;
  mSet: TAtlasOutlineChangeSet;
  mIndex: Integer;
begin
  Result := '';
  mNodes := Nodes;
  mSet := Build;
  Assert.AreEqual(Integer(Length(mNodes)), Integer(Length(mSet.Deleted)), 'je Knoten eine Zahl');
  for mIndex := 0 to High(mNodes) do
  begin
    if mSet.Deleted[mIndex] > 0 then
    begin
      Result := Joined(Result, mNodes[mIndex].Name + ':' + IntToStr(mSet.Deleted[mIndex]));
    end;
  end;
end;

/// <summary>Puffer cCode, zunächst ohne Änderung.</summary>
function Source: TBefore;
begin
  Result := TBefore.Of_(cCode);
end;

/// <summary>Texte der Zeilen ARows, mit „|“ getrennt; Marken davor: + neu, ~ geändert.</summary>
function RowsText(const ANodes: TAtlasOutlineNodes; const ARows: TArray<TAtlasOutlineRow>;
  const AExtras: TAtlasOutlineExtraRows): string;
const
  cMarks: array[TAtlasOutlineChange] of string = ('', '+', '~');
var
  mRow: TAtlasOutlineRow;
  mText: string;
begin
  Result := '';
  for mRow in ARows do
  begin
    mText := ANodes[mRow.Node].Name;
    if mRow.Kind = TAtlasOutlineRowKind.Extra then
    begin
      mText := AExtras[mRow.Extra].Text;
    end;
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + StringOfChar(' ', mRow.Depth) + cMarks[mRow.Change] + mText;
  end;
end;

{ TAtlasOutlineChangePlanTests }

procedure TAtlasOutlineChangePlanTests.NothingChangedMarksNothing;
var
  mSet: TAtlasOutlineChangeSet;
begin
  Assert.AreEqual('', Source.Marks);
  Assert.AreEqual('', Source.Own);
  Assert.AreEqual('', Source.Deleted);
  // Ohne Knoten (Hinweis statt Gliederung) bleibt alles leer.
  mSet := TAtlasOutlineChangePlan.Build(nil, Source.Added('  private'#10).Changes);
  Assert.AreEqual(0, Integer(Length(mSet.Marks)));
  Assert.AreEqual(0, Integer(Length(mSet.Own)));
  Assert.AreEqual(0, Integer(Length(mSet.Deleted)));
end;

procedure TAtlasOutlineChangePlanTests.ChangedDeclaration;
begin
  Assert.AreEqual('TKasse:geändert,FStand:geändert', Source.Was('FStand: Integer;', 'FStand: Word;').Marks);
  // Mehrzeilige Deklaration: eine Zeile genügt, auch eine hinzugefügte.
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', Source.Added('      B: Integer;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.ChangedBody;
begin
  Assert.AreEqual('TKasse:geändert,Leeren:geändert', Source.Was('procedure TKasse.Leeren;'#10'begin'#10,
    'procedure TKasse.Leeren;'#10'begin // alt'#10).Marks);
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', Source.Added('  FStand := B;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.ChangedDeclarationAndBody;
begin
  Assert.AreEqual('TKasse:geändert,Leeren:geändert', Source.Was('    procedure Leeren;', '    procedure LEEREN;')
    .Was('procedure TKasse.Leeren;', 'procedure TKasse.LEEREN;').Marks);
end;

procedure TAtlasOutlineChangePlanTests.NewMethodWithDeclarationAndBody;
var
  mBefore: TBefore;
begin
  mBefore := Source.Added('    procedure Leeren;'#10).Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10);
  Assert.AreEqual('TKasse:geändert,Leeren:neu', mBefore.Marks);
  Assert.AreEqual('Leeren', mBefore.Own);
  // Felder und Routinen ohne Rumpf bzw. ohne Deklaration.
  Assert.AreEqual('TKasse:geändert,FStand:neu', Source.Added('    FStand: Integer;'#10).Marks);
  Assert.AreEqual('Helfen:neu', Source.Added('procedure Helfen;'#10'begin'#10'end;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.NewMethodLeavesNeighboursAlone;
var
  mBefore: TBefore;
begin
  // Der Vergleich legt den Block des neuen Rumpfs auf „end;“ der Methode davor bis „begin“ der neuen: gleich viele
  // Zeilen, aber über die Grenze.
  mBefore := Source.Added('    procedure Leeren;'#10).Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10);
  Assert.AreEqual(35, TAtlasLineChanges.Compute(TTextLines.SplitLines(mBefore.Old),
    TTextLines.SplitLines(mBefore.New))[1].Line, 'Voraussetzung: Block beginnt beim end; darüber');
  Assert.AreEqual(37, mBefore.Changes[1].Line);
  Assert.AreEqual('TKasse:geändert,Leeren:neu', mBefore.Marks);
end;

procedure TAtlasOutlineChangePlanTests.DeletedMethodLeavesNeighboursAlone;
var
  mBefore: TBefore;
begin
  mBefore := Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Zu;'#10)
    .DeletedBefore('procedure TKasse.Leeren;'#10, 'procedure TKasse.Zu;'#10'begin'#10'end;'#10#10);
  Assert.AreEqual(35, TAtlasLineChanges.Compute(TTextLines.SplitLines(mBefore.Old),
    TTextLines.SplitLines(mBefore.New))[1].Line, 'Voraussetzung: Löschung vor dem end; darüber');
  Assert.AreEqual('TKasse:geändert', mBefore.Marks);
  Assert.AreEqual('TKasse:1', mBefore.Deleted);
end;

procedure TAtlasOutlineChangePlanTests.NewMethodBehindChangedLine;
var
  mBefore: TBefore;
begin
  // Die letzte Anweisung von Buchen und die neue Methode dahinter: ein Block „geändert“ bis zum neuen „begin“.
  mBefore := Source.Added('    procedure Leeren;'#10).Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10)
    .Was('  Runden;'#10, '  Ruf;'#10);
  Assert.AreEqual(5, TAtlasLineChanges.Compute(TTextLines.SplitLines(mBefore.Old),
    TTextLines.SplitLines(mBefore.New))[1].Count, 'Voraussetzung: ein Block');
  Assert.AreEqual('TKasse:geändert,Buchen:geändert,Leeren:neu', mBefore.Marks);
  Assert.AreEqual(3, Integer(Length(mBefore.Changes)));
  Assert.AreEqual(Ord(TAtlasLineChangeKind.Modified), Ord(mBefore.Changes[1].Kind));
  Assert.AreEqual(1, mBefore.Changes[1].Count);
  Assert.AreEqual(37, mBefore.Changes[2].Line);
end;

procedure TAtlasOutlineChangePlanTests.ReplacedLinesStayTogether;
begin
  // Eine Zeile durch zwei ersetzt: Welche neu ist, sagt der Vergleich nicht.
  Assert.AreEqual('TKasse:geändert,FSumme:geändert,FStand:geändert',
    Source.Was('    FSumme: Integer;'#10'    FStand: Integer;'#10, '    FAlt: Word;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.BlocksMoveDownOnlyOverEqualLines;
var
  mChanges: TAtlasLineChangeList;
begin
  SetLength(mChanges, 3);
  mChanges[0].Kind := TAtlasLineChangeKind.Added;
  mChanges[0].Line := 0;
  mChanges[0].Count := 2;
  mChanges[1].Kind := TAtlasLineChangeKind.Deleted;
  mChanges[1].Line := 3;
  mChanges[1].OldLines := ['ab', 'ac'];
  mChanges[2].Kind := TAtlasLineChangeKind.Modified;
  mChanges[2].Line := 5;
  mChanges[2].Count := 1;
  mChanges[2].OldLines := ['aa'];
  // Die Löschung rückt bis vor den geänderten Block, der stehen bleibt, der erste Block danach bis vor „ac“.
  mChanges := TAtlasOutlineChangePlan.Aligned(mChanges, ['aa', 'ab', 'aa', 'ab', 'ac', 'aa', 'aa']);
  Assert.AreEqual(2, mChanges[0].Line);
  Assert.AreEqual(5, mChanges[1].Line);
  Assert.AreEqual('ab,ac', string.Join(',', mChanges[1].OldLines));
  Assert.AreEqual(5, mChanges[2].Line);
  // Bis zum Ende des Puffers.
  SetLength(mChanges, 1);
  mChanges[0].Line := 0;
  mChanges[0].Count := 1;
  mChanges := TAtlasOutlineChangePlan.Aligned(mChanges, ['aa', 'aa', 'aa']);
  Assert.AreEqual(2, mChanges[0].Line);
end;

procedure TAtlasOutlineChangePlanTests.NewBodyOfKnownDeclarationIsModified;
begin
  Assert.AreEqual('TKasse:geändert,Leeren:geändert',
    Source.Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10).Marks);
  Assert.AreEqual('TKasse:geändert,Leeren:geändert', Source.Added('    procedure Leeren;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLineInBody;
var
  mBefore: TBefore;
begin
  mBefore := Source.DeletedBefore('  FStand := B;'#10, '  Pruefen;'#10);
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', mBefore.Marks);
  Assert.AreEqual('', mBefore.Deleted, 'gehört zum Mitglied, kein Hinweis am Typ');
  Assert.AreEqual('Buchen', mBefore.Own);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLineInDeclaration;
var
  mBefore: TBefore;
begin
  mBefore := Source.DeletedBefore('      B: Integer;'#10, '      X: Integer;'#10);
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', mBefore.Marks);
  Assert.AreEqual('', mBefore.Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesBetweenMembersGoToType;
var
  mBefore: TBefore;
begin
  mBefore := Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Oeffnen;'#10'    procedure Zu;'#10);
  Assert.AreEqual('TKasse:geändert', mBefore.Marks);
  Assert.AreEqual('TKasse:2', mBefore.Deleted);
  Assert.AreEqual('TKasse', mBefore.Own, 'der Typ selbst ist Treffer, damit der Hinweis im Filter steht');
  // Mehrere Stellen zählen zusammen.
  Assert.AreEqual('TKasse:3', mBefore.DeletedBefore('    FStand: Integer;'#10, '    FAlt: Integer;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesAtEdgesOfMembersGoToType;
begin
  // Vor der ersten Zeile einer mehrzeiligen Deklaration: noch nicht im Mitglied.
  Assert.AreEqual('TKasse:1', Source.DeletedBefore('    procedure Buchen(A: Integer;'#10,
    '    procedure Zu;'#10).Deleted);
  // Hinter dem letzten Mitglied: vor dem end des Typs.
  Assert.AreEqual('TKasse:1', Source.DeletedBefore('  end;'#10'  TArt', '    procedure Zu;'#10).Deleted);
  // Gleich hinter dem Kopf des Typs, aber nicht davor.
  Assert.AreEqual('TKasse:1', Source.DeletedBefore('  private'#10, '    Oben: Integer;'#10).Deleted);
  Assert.AreEqual('', Source.DeletedBefore('  TKasse = class'#10, '  TAlt = class end;'#10).Deleted);
  Assert.AreEqual('', Source.DeletedBefore('  TKasse = class'#10, '  TAlt = class end;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesInNestedTypeGoToInnermost;
var
  mBefore: TBefore;
begin
  mBefore := Source.DeletedBefore('        Menge: Integer;'#10, '        Rabatt: Integer;'#10);
  Assert.AreEqual('TPosten:1', mBefore.Deleted);
  Assert.AreEqual('TKasse:geändert,TPosten:geändert', mBefore.Marks);
  Assert.AreEqual('TPosten', mBefore.Own);
  // Vor dem verschachtelten Typ: der umgebende.
  Assert.AreEqual('TKasse:1', Source.DeletedBefore('      TPosten = record'#10, '      TAlt = Integer;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesBesideChangedLineGoToType;
var
  mBefore: TBefore;
begin
  // Eine Deklaration geändert, die darunter bzw. darüber gelöscht: ein Block mit mehr früheren als neuen Zeilen.
  mBefore := Source.Was('    procedure Leeren;'#10, '    procedure Leeren(A: Word);'#10'    procedure Zu;'#10);
  Assert.AreEqual(1, Integer(Length(mBefore.Changes)), 'Voraussetzung: ein Block');
  Assert.AreEqual('TKasse:geändert,Leeren:geändert', mBefore.Marks);
  Assert.AreEqual('TKasse:1', mBefore.Deleted);
  Assert.AreEqual('TKasse,Leeren', mBefore.Own, 'der Typ ist Treffer, damit der Hinweis im Filter steht');
  Assert.AreEqual('TKasse:2', Source.Was('    procedure Leeren;'#10,
    '    procedure Auf;'#10'    procedure Zu;'#10'    procedure Leeren(A: Word);'#10).Deleted);
  // Im verschachtelten Typ zählt der innerste.
  Assert.AreEqual('TPosten:1', Source.Was('        Preis: Integer;'#10,
    '        Preis: Word;'#10'        Rabatt: Word;'#10).Deleted);
  // Das Ende einer mehrzeiligen Deklaration und die nächste: nicht nur ein Mitglied.
  Assert.AreEqual('TKasse:1', Source.Was('      C: Integer); overload;'#10'    procedure Buchen; overload;'#10,
    '      C: Word); overload;'#10'    procedure Zu;'#10'    procedure Buchen(X: Word); overload;'#10).Deleted);
  // Gleich viele Zeilen ersetzt: nichts gelöscht.
  Assert.AreEqual('', Source.Was('    FSumme: Integer;'#10'    FStand: Integer;'#10,
    '    FAlt: Word;'#10'    FAelter: Word;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesBesideChangedHeaderOfType;
begin
  Assert.AreEqual('TKasse:1', Source.Was('  TKasse = class'#10, '  TKasse = class(TObject)'#10'    FAlt: Word;'#10)
    .Deleted);
  Assert.AreEqual('TPosten:1', Source.Was('      TPosten = record'#10,
    '      TPosten = packed record'#10'        Nr: Integer;'#10).Deleted);
  // Ein Typ in einer Zeile hat keine Zeilen, die darin fehlen könnten.
  Assert.AreEqual('', Source.Was('  TArt = (aBar, aKarte);'#10, '  TArt = (aBar);'#10'  TAlt = Integer;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesInChangedMemberGiveNoHint;
var
  mBefore: TBefore;
begin
  // Parameter zusammengefasst: Die Zeilen fehlen der Deklaration, und die trägt ihre Marke.
  mBefore := Source.Was('      B: Integer;'#10, '      B: Word;'#10'      X: Word;'#10);
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', mBefore.Marks);
  Assert.AreEqual('', mBefore.Deleted);
  Assert.AreEqual('Buchen', mBefore.Own);
  // Auch ab ihrer ersten und bis zu ihrer letzten Zeile.
  Assert.AreEqual('', Source.Was('    procedure Buchen(A: Integer;'#10,
    '    procedure Buchen('#10'      A: Word;'#10).Deleted);
  Assert.AreEqual('', Source.Was('      C: Integer); overload;'#10,
    '      C: Word;'#10'      D: Word); overload;'#10).Deleted);
  // Im Rumpf und zwischen Rümpfen.
  Assert.AreEqual('', Source.Was('  FStand := B;'#10, '  FStand := C;'#10'  Pruefen;'#10).Deleted);
  Assert.AreEqual('', Source.Was('procedure Helfen;'#10, 'procedure Weg;'#10'procedure Hilfe;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesBetweenBodiesGiveNoHint;
var
  mBefore: TBefore;
begin
  mBefore := Source.DeletedBefore('procedure TKasse.Leeren;'#10, 'procedure TKasse.Zu;'#10'begin'#10'end;'#10#10);
  Assert.AreEqual('', mBefore.Marks);
  Assert.AreEqual('', mBefore.Own);
  Assert.AreEqual('', mBefore.Deleted);
end;

procedure TAtlasOutlineChangePlanTests.OverloadsAreKeptApart;
var
  mBefore: TBefore;
  mNodes: TAtlasOutlineNodes;
  mSet: TAtlasOutlineChangeSet;
begin
  mBefore := Source.Was('  Runden;'#10'end;', '  // Runden;'#10'end;');
  mNodes := mBefore.Nodes;
  mSet := mBefore.Build;
  Assert.AreEqual(Ord(TAtlasOutlineChange.None), Ord(mSet.Marks[TOutlineTest.NodeAt(mNodes, 'Buchen', 14)]),
    'erste Überladung');
  Assert.AreEqual(Ord(TAtlasOutlineChange.Modified), Ord(mSet.Marks[TOutlineTest.NodeAt(mNodes, 'Buchen', 17)]),
    'zweite Überladung');
  mBefore := Source.Was('  FSumme := A;', '  FSumme := B;');
  mSet := mBefore.Build;
  Assert.AreEqual(Ord(TAtlasOutlineChange.Modified), Ord(mSet.Marks[TOutlineTest.NodeAt(mNodes, 'Buchen', 14)]));
  Assert.AreEqual(Ord(TAtlasOutlineChange.None), Ord(mSet.Marks[TOutlineTest.NodeAt(mNodes, 'Buchen', 17)]));
end;

procedure TAtlasOutlineChangePlanTests.RoutinesOfImplementation;
begin
  // Rumpf einer Routine aus dem interface, Routine nur im implementation-Teil.
  Assert.AreEqual('Starten:geändert', Source.Was('procedure Starten;'#10'begin'#10,
    'procedure Starten;'#10'begin // alt'#10).Marks);
  Assert.AreEqual('Helfen:geändert', Source.Was('procedure Helfen;'#10'begin'#10,
    'procedure Helfen;'#10'begin // alt'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.CommentAboveMemberBelongsToType;
const
  cDoc = '    /// <summary>Alles auf null.</summary>'#10;
var
  mBefore: TBefore;
begin
  // Der Server meldet den Bereich ab dem Wort procedure: Der Kommentar darüber gehört zum Typ.
  mBefore := TBefore.Of_(cCode.Replace('    procedure Leeren;'#10, cDoc + '    procedure Leeren;'#10));
  Assert.AreEqual('TKasse:geändert', mBefore.Added(cDoc).Marks, 'nur der Kommentar ist neu');
  Assert.AreEqual('TKasse', mBefore.Added(cDoc).Own);
  Assert.AreEqual('TKasse:1', Source.DeletedBefore('    procedure Leeren;'#10, cDoc).Deleted);
  // Neue Methode samt Kommentar: neu, der Typ ist nur ihretwegen und wegen des Kommentars geändert.
  mBefore := mBefore.Added(cDoc + '    procedure Leeren;'#10).Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10);
  Assert.AreEqual('TKasse:geändert,Leeren:neu', mBefore.Marks);
end;

procedure TAtlasOutlineChangePlanTests.CommentAboveBodyBelongsToNobody;
var
  mBefore: TBefore;
begin
  mBefore := TBefore.Of_(cCode.Replace('procedure TKasse.Leeren;'#10, '// Kasse leeren'#10 +
    'procedure TKasse.Leeren;'#10));
  Assert.AreEqual('', mBefore.Added('// Kasse leeren'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.NewTypeNeedsNewBodies;
const
  cOther =
    'unit V;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKunde = class'#10 +
    '    procedure Laden;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKunde.Laden;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cType = '  TKunde = class'#10'    procedure Laden;'#10'  end;'#10;
  cBody = 'procedure TKunde.Laden;'#10'begin'#10'end;'#10;
var
  mBefore: TBefore;
begin
  mBefore := TBefore.Of_(cOther);
  Assert.AreEqual('TKunde:neu,Laden:neu', mBefore.Added(cType).Added(cBody).Marks);
  Assert.AreEqual('TKunde,Laden', mBefore.Added(cType).Added(cBody).Own);
  // Der Rumpf stand schon da: weder Methode noch Typ sind ganz neu.
  Assert.AreEqual('TKunde:geändert,Laden:geändert', mBefore.Added(cType).Marks);
end;

procedure TAtlasOutlineChangePlanTests.MembersOnOneLineShareTheChange;
const
  cLines =
    'unit W;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TPunkt = record'#10 +
    '    X, Y: Integer;'#10 +
    '    Z: Integer;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';
begin
  Assert.AreEqual('TPunkt:geändert,X:geändert,Y:geändert', TBefore.Of_(cLines).Was('X, Y: Integer;',
    'X, Y: Word;').Marks);
  // Der Typ steht samt seinen Werten in einer Zeile.
  Assert.AreEqual('TArt:geändert,aBar:geändert,aKarte:geändert', Source.Was('aKarte', 'aScheck').Marks);
  Assert.AreEqual('TArt,aBar,aKarte', Source.Was('aKarte', 'aScheck').Own);
  Assert.AreEqual('TArt:neu,aBar:neu,aKarte:neu', Source.Added('  TArt = (aBar, aKarte);'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.LocalRoutineAndItsMethod;
var
  mBefore: TBefore;
begin
  mBefore := Source.Was('  begin'#10'  end;'#10'begin'#10'  Runden',
    '  begin // alt'#10'  end;'#10'begin'#10'  Runden');
  Assert.AreEqual('TKasse:geändert,Buchen:geändert,Runden:geändert', mBefore.Marks);
  Assert.AreEqual('Buchen,Runden', mBefore.Own);
  // Der Rest des Rumpfs berührt die lokale Routine nicht.
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', Source.Was('begin'#10'  Runden;', 'begin // alt'#10'  Runden;')
    .Marks);
end;

procedure TAtlasOutlineChangePlanTests.OwnChangeOfTypeForFilter;
begin
  // Kopf und Zeilen ohne Mitglied gehören dem Typ, Zeilen seiner Mitglieder nicht.
  Assert.AreEqual('TKasse', Source.Was('  TKasse = class', '  TKasse = class(TObject)').Own);
  Assert.AreEqual('TKasse', Source.Was('  private', '  strict private').Own);
  Assert.AreEqual('FStand', Source.Was('FStand: Integer;', 'FStand: Word;').Own);
  Assert.AreEqual('Preis', Source.Was('Preis: Integer;', 'Preis: Word;').Own, 'im verschachtelten Typ');
end;

procedure TAtlasOutlineChangePlanTests.ChangesBeyondNodesAreIgnored;
var
  mChanges: TAtlasLineChangeList;
  mSet: TAtlasOutlineChangeSet;
begin
  // Der Vergleich ist weiter als die Gliederung: Zeilen hinter dem letzten Knoten.
  SetLength(mChanges, 2);
  mChanges[0].Kind := TAtlasLineChangeKind.Added;
  mChanges[0].Line := 500;
  mChanges[0].Count := 3;
  mChanges[1].Kind := TAtlasLineChangeKind.Deleted;
  mChanges[1].Line := 900;
  mChanges[1].OldLines := ['alt'];
  mSet := TAtlasOutlineChangePlan.Build(Source.Nodes, mChanges);
  Assert.AreEqual(Integer(Length(Source.Nodes)), Integer(Length(mSet.Marks)));
end;

procedure TAtlasOutlineChangePlanTests.RowsGetMarksAndDeletedLine;
var
  mBefore: TBefore;
  mNodes: TAtlasOutlineNodes;
  mFilter: TAtlasOutlineFilter;
  mSet: TAtlasOutlineChangeSet;
  mRows: TArray<TAtlasOutlineRow>;
  mExtras: TAtlasOutlineExtraRows;
begin
  mBefore := Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Oeffnen;'#10'    procedure Zu;'#10)
    .Added('    FStand: Integer;'#10).Was('  Runden;'#10'end;', '  // Runden;'#10'end;');
  mNodes := mBefore.Nodes;
  mSet := mBefore.Build;
  mFilter := TAtlasOutlineFilter.All;
  mFilter.Only := mSet.Own;
  mExtras := nil;
  mRows := TAtlasOutlineChangePlan.Rows(TAtlasOutline.Rows(mNodes, mFilter, TAtlasOutlineSort.Source), mSet, mExtras);
  Assert.AreEqual('interface| ~TKasse|  +FStand|  ~Buchen|  ' +
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDeletedLines, [2]),
    RowsText(mNodes, mRows, mExtras));
  Assert.AreEqual(1, Integer(Length(mExtras)));
  Assert.AreEqual(Ord(TAtlasOutlineExtraStyle.Deleted), Ord(mExtras[0].Style));
  Assert.AreEqual('', mExtras[0].FileName, 'kein Sprungziel');
  Assert.AreEqual(TOutlineTest.Find(mNodes, 'TKasse'), mRows[High(mRows)].Node);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLineStandsBeforeInherited;
var
  mBefore: TBefore;
  mNodes: TAtlasOutlineNodes;
  mInherited: TAtlasOutlineInheritedSet;
  mRows: TArray<TAtlasOutlineRow>;
  mExtras: TAtlasOutlineExtraRows;
  mFilter: TAtlasOutlineFilter;
  mText: string;
begin
  mBefore := Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Oeffnen;'#10);
  mNodes := mBefore.Nodes;
  mFilter := TAtlasOutlineFilter.All;
  mFilter.Categories := [TAtlasOutlineCategory.TypeDecl, TAtlasOutlineCategory.Field];
  SetLength(mInherited, 1);
  mInherited[0].TypeName := 'TKasse';
  SetLength(mInherited[0].Ancestors, 1);
  mInherited[0].Ancestors[0].Name := 'TBasis';
  mRows := TAtlasOutlineInheritedPlan.Rows(mNodes, TAtlasOutline.Rows(mNodes, mFilter, TAtlasOutlineSort.Source),
    mInherited, mExtras);
  mRows := TAtlasOutlineChangePlan.Rows(mRows, mBefore.Build, mExtras);
  mText := RowsText(mNodes, mRows, mExtras);
  // Nach den eigenen Mitgliedern samt verschachtelten Typen, vor „geerbt von TBasis“; deren Beschreibung bleibt.
  Assert.AreEqual('interface| ~TKasse|  FSumme|  FStand|  TPosten|   Name|   Preis|   Menge|  ' +
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDeletedLines, [1]) + '|  ' +
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineInheritedFrom, ['TBasis']) + '| TArt', mText);
end;

procedure TAtlasOutlineChangePlanTests.RowsWithoutHintsForHiddenTypes;
var
  mBefore: TBefore;
  mNodes: TAtlasOutlineNodes;
  mRows: TArray<TAtlasOutlineRow>;
  mExtras: TAtlasOutlineExtraRows;
  mFilter: TAtlasOutlineFilter;
begin
  // Ein ausgefilterter Typ nimmt seinen Hinweis mit.
  mBefore := Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Oeffnen;'#10);
  mNodes := mBefore.Nodes;
  mFilter := TAtlasOutlineFilter.All;
  mFilter.Categories := [TAtlasOutlineCategory.EnumMember];
  mExtras := nil;
  mRows := TAtlasOutlineChangePlan.Rows(TAtlasOutline.Rows(mNodes, mFilter, TAtlasOutlineSort.Source), mBefore.Build,
    mExtras);
  Assert.AreEqual('interface| TArt|  aBar|  aKarte', RowsText(mNodes, mRows, mExtras));
  Assert.AreEqual(0, Integer(Length(mExtras)));
  // Ohne Vergleichsstand bleiben die Zeilen, wie sie sind.
  mRows := TAtlasOutlineChangePlan.Rows(mRows, Default(TAtlasOutlineChangeSet), mExtras);
  Assert.AreEqual(4, Integer(Length(mRows)));
end;

procedure TAtlasOutlineChangePlanTests.SameRowsOnlyWithoutStructuralChange;
var
  mField, mMethod, mHint: TAtlasOutlineChangeSet;
begin
  mField := Source.Was('FStand: Integer;', 'FStand: Word;').Build;
  mMethod := Source.Was('procedure Leeren;', 'procedure LEEREN;').Build;
  mHint := Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Oeffnen;'#10).Build;
  // Ohne Filter ändern sich nur die Punkte, mit Filter die Treffer; ein Hinweis ist immer eine Zeile mehr.
  Assert.IsTrue(TAtlasOutlineChangePlan.SameRows(mField, mMethod, False));
  Assert.IsFalse(TAtlasOutlineChangePlan.SameRows(mField, mMethod, True));
  Assert.IsFalse(TAtlasOutlineChangePlan.SameRows(mField, mHint, False));
  Assert.IsTrue(TAtlasOutlineChangePlan.SameRows(mHint, mHint, True));
end;

{ TAtlasOutlineChangeFollowerTests }

type
  /// <summary>Quelle ohne angemeldete Marken.</summary>
  TNoMarksLookup = class(TInterfacedObject, IAtlasLineChangesLookup)
  public
    function Current: IAtlasLineChanges;
  end;

function TNoMarksLookup.Current: IAtlasLineChanges;
begin
  Result := nil;
end;

procedure TAtlasOutlineChangeFollowerTests.SetUp;
begin
  FFake := TFakeOutlineChanges.Create;
  FSource := FFake;
  FFollower := Default(TAtlasOutlineChangeFollower);
end;

procedure TAtlasOutlineChangeFollowerTests.TearDown;
begin
  FFollower := Default(TAtlasOutlineChangeFollower);
  FSource := nil;
  FFake := nil;
end;

function TAtlasOutlineChangeFollowerTests.Follow(const AFileName, AText: string): Boolean;
begin
  Result := FFollower.Follow(FSource, AFileName, AText);
end;

procedure TAtlasOutlineChangeFollowerTests.TakesNewComparisonOnce;
begin
  Assert.IsFalse(Follow('A.pas', 'a'#10'b'), 'noch kein Vergleich');
  Assert.IsFalse(FFollower.Known);
  FFake.Compare('A.pas', 'a', 'a'#10'b');
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
  Assert.IsTrue(FFollower.Known);
  Assert.AreEqual(1, Integer(Length(FFollower.Changes)));
  Assert.AreEqual(1, FFollower.Changes[0].Line);
  // Gleicher Stand, auch neu berechnet: nichts zu tun.
  Assert.IsFalse(Follow('A.pas', 'a'#10'b'));
  FFake.Compare('A.pas', 'a', 'a'#10'b');
  Assert.IsFalse(Follow('A.pas', 'a'#10'b'));
  // Andere Zeile, andere Art, andere Zahl gelöschter Zeilen: jeweils neu.
  FFake.Compare('A.pas', 'b', 'a'#10'b');
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
  FFake.Compare('A.pas', 'x'#10'b', 'a'#10'b');
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
  FFake.Compare('A.pas', 'x'#10'y'#10'b', 'a'#10'b');
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
end;

const
  /// <summary>Zwei neue Stellen: Den zweiten Block (q; und e;) meldet der Vergleich schon ab dem e; darüber.</summary>
  cTwoBlocksOld = 'd1;'#10'p;'#10'e;'#10'x';
  cTwoBlocksNew = 'd1;'#10'd2;'#10'p;'#10'e;'#10'q;'#10'e;'#10'x';

procedure TAtlasOutlineChangeFollowerTests.MovesBlocksDown;
begin
  Assert.AreEqual(3, TAtlasLineChanges.Compute(TTextLines.SplitLines(cTwoBlocksOld),
    TTextLines.SplitLines(cTwoBlocksNew))[1].Line, 'Voraussetzung: Block beginnt beim e; darüber');
  FFake.Compare('A.pas', cTwoBlocksOld, cTwoBlocksNew);
  Assert.IsTrue(Follow('A.pas', cTwoBlocksNew));
  Assert.AreEqual(2, Integer(Length(FFollower.Changes)));
  Assert.AreEqual(4, FFollower.Changes[1].Line, 'beginnt bei q;');
  Assert.AreEqual(2, FFollower.Changes[1].Count);
end;

procedure TAtlasOutlineChangeFollowerTests.MovesBlocksAgainForNewText;
begin
  // Das letzte e; steht schon im Vergleich, die Gliederung hat dort noch eine leere Zeile.
  FFake.Compare('A.pas', cTwoBlocksOld, cTwoBlocksNew);
  Assert.IsTrue(Follow('A.pas', 'd1;'#10'd2;'#10'p;'#10'e;'#10'q;'#10#10'x'));
  Assert.AreEqual(3, FFollower.Changes[1].Line, 'im alten Text nicht zu verschieben');
  // Der neue Text kommt, der Vergleich bleibt derselbe.
  Assert.IsTrue(Follow('A.pas', cTwoBlocksNew));
  Assert.AreEqual(4, FFollower.Changes[1].Line);
  Assert.IsFalse(Follow('A.pas', cTwoBlocksNew));
end;

procedure TAtlasOutlineChangeFollowerTests.MovesBlocksAgainForOtherOldLines;
const
  cNew = 'd1;'#10'd2;'#10'p;'#10'e;'#10'x';
begin
  // Andere Vergleichsbasis: Gelöscht ist an derselben Stelle gleich viel, aber etwas anderes.
  FFake.Compare('A.pas', 'd1;'#10'p;'#10'e;'#10'q;'#10'e;'#10'x', cNew);
  Assert.IsTrue(Follow('A.pas', cNew));
  Assert.AreEqual(4, FFollower.Changes[1].Line, 'hinter e;');
  FFake.Compare('A.pas', 'd1;'#10'p;'#10'r;'#10'q;'#10'e;'#10'x', cNew);
  Assert.IsTrue(Follow('A.pas', cNew));
  Assert.AreEqual(3, FFollower.Changes[1].Line, 'vor e;');
end;

procedure TAtlasOutlineChangeFollowerTests.EmptyListOnlyAtSecondTick;
begin
  // Zuerst ohne Unterschied: Der Vergleich gilt ab dem zweiten Takt.
  FFake.Compare('A.pas', 'a', 'a');
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Known);
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsTrue(Follow('A.pas', 'a'));
  // Kurz leer, weil der Stand der Vergleichsbasis neu geladen wird: Die Marken bleiben stehen.
  FFake.Compare('A.pas', 'a', 'a');
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.AreEqual(1, Integer(Length(FFollower.Changes)));
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsFalse(Follow('A.pas', 'a'));
  // Zurückgenommen: nach dem zweiten Takt in Folge leer.
  FFake.Compare('A.pas', 'a', 'a');
  Assert.IsFalse(Follow('A.pas', 'a'), 'zählt von vorn');
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Known);
  Assert.AreEqual(0, Integer(Length(FFollower.Changes)));
end;

procedure TAtlasOutlineChangeFollowerTests.MissingComparisonOnlyAtSecondTick;
begin
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsTrue(Follow('A.pas', 'a'));
  FFake.Forget;
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Known);
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
  Assert.AreEqual(0, Integer(Length(FFollower.Changes)));
  Assert.IsFalse(Follow('A.pas', 'a'));
end;

procedure TAtlasOutlineChangeFollowerTests.WaitsForTextOfComparison;
begin
  // Der Vergleich kennt schon die neue Zeile, die Gliederung wartet noch auf die Tipppause.
  FFake.Compare('A.pas', 'a', 'a'#10'b');
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
  Assert.IsTrue(Follow('A.pas', 'a'#10'b'));
end;

procedure TAtlasOutlineChangeFollowerTests.OtherFileForgetsAtOnce;
begin
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsTrue(Follow('A.pas', 'a'));
  // Gleiche Datei in anderer Schreibweise.
  Assert.IsFalse(FFollower.Follow(FSource, 'a.PAS', 'a'));
  // Andere Datei: nie die Marken der alten zeigen.
  Assert.IsTrue(Follow('B.pas', 'c'));
  Assert.IsFalse(FFollower.Known);
  Assert.AreEqual(0, Integer(Length(FFollower.Changes)));
  // Ist ihr Vergleich schon fertig, gilt er sofort.
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Known);
end;

procedure TAtlasOutlineChangeFollowerTests.WithoutSourceForgetsAtOnce;
begin
  FFake.Compare('A.pas', 'b', 'a');
  Assert.IsTrue(Follow('A.pas', 'a'));
  Assert.IsTrue(FFollower.Follow(nil, 'A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
  Assert.IsFalse(FFollower.Follow(nil, 'A.pas', 'a'));
  Assert.IsTrue(Follow('A.pas', 'a'), 'wieder eingeschaltet');
end;

procedure TAtlasOutlineChangeFollowerTests.LookupWithoutMarks;
begin
  FSource := TNoMarksLookup.Create;
  Assert.IsFalse(Follow('A.pas', 'a'));
  Assert.IsFalse(FFollower.Known);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineChangePlanTests);
  TDUnitX.RegisterTestFixture(TAtlasOutlineChangeFollowerTests);

end.
