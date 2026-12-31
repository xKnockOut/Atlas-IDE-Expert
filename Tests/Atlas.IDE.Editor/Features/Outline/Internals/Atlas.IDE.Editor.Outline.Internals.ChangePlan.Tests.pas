unit Atlas.IDE.Editor.Outline.Internals.ChangePlan.Tests;

// Geänderte Mitglieder in der Gliederung (#2576): Zuordnung der geänderten Zeilen zu Deklaration und Rumpf,
// Löschungen, Typen, Überladungen, Rümpfe im implementation-Teil und eigene Änderung für den Filter.

interface

uses
  DUnitX.TestFramework;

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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Outline.Contract.Changes,
  Atlas.IDE.Editor.Outline.Internals.ChangePlan,
  Atlas.IDE.Editor.Outline.TestSupport,
  Atlas.Plugin.Outline.TestSupport;

/// <summary>Der geprüfte Plan über seinen Vertrag.</summary>
function Plan: IAtlasOutlineChangePlan;
begin
  Result := TAtlasOutlineChangePlan.Create;
end;

{ TAtlasOutlineChangePlanTests }

procedure TAtlasOutlineChangePlanTests.NothingChangedMarksNothing;
var
  mSet: TAtlasOutlineChangeSet;
begin
  Assert.AreEqual('', TOutlineBefore.Source.Marks);
  Assert.AreEqual('', TOutlineBefore.Source.Own);
  Assert.AreEqual('', TOutlineBefore.Source.Deleted);
  // Ohne Knoten (Hinweis statt Gliederung) bleibt alles leer.
  mSet := Plan.Build(nil, TOutlineBefore.Source.Added('  private'#10).Changes);
  Assert.AreEqual(0, Integer(Length(mSet.Marks)));
  Assert.AreEqual(0, Integer(Length(mSet.Own)));
  Assert.AreEqual(0, Integer(Length(mSet.Deleted)));
end;

procedure TAtlasOutlineChangePlanTests.ChangedDeclaration;
begin
  Assert.AreEqual('TKasse:geändert,FStand:geändert', TOutlineBefore.Source.Was('FStand: Integer;',
    'FStand: Word;').Marks);
  // Mehrzeilige Deklaration: eine Zeile genügt, auch eine hinzugefügte.
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', TOutlineBefore.Source.Added('      B: Integer;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.ChangedBody;
begin
  Assert.AreEqual('TKasse:geändert,Leeren:geändert', TOutlineBefore.Source.Was('procedure TKasse.Leeren;'#10'begin'#10,
    'procedure TKasse.Leeren;'#10'begin // alt'#10).Marks);
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', TOutlineBefore.Source.Added('  FStand := B;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.ChangedDeclarationAndBody;
begin
  Assert.AreEqual('TKasse:geändert,Leeren:geändert', TOutlineBefore.Source.Was('    procedure Leeren;',
    '    procedure LEEREN;')
    .Was('procedure TKasse.Leeren;', 'procedure TKasse.LEEREN;').Marks);
end;

procedure TAtlasOutlineChangePlanTests.NewMethodWithDeclarationAndBody;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Source.Added('    procedure Leeren;'#10)
    .Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10);
  Assert.AreEqual('TKasse:geändert,Leeren:neu', mBefore.Marks);
  Assert.AreEqual('Leeren', mBefore.Own);
  // Felder und Routinen ohne Rumpf bzw. ohne Deklaration.
  Assert.AreEqual('TKasse:geändert,FStand:neu', TOutlineBefore.Source.Added('    FStand: Integer;'#10).Marks);
  Assert.AreEqual('Helfen:neu', TOutlineBefore.Source.Added('procedure Helfen;'#10'begin'#10'end;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.NewMethodLeavesNeighboursAlone;
var
  mBefore: TOutlineBefore;
begin
  // Der Vergleich legt den Block des neuen Rumpfs auf „end;“ der Methode davor bis „begin“ der neuen: gleich viele
  // Zeilen, aber über die Grenze.
  mBefore := TOutlineBefore.Source.Added('    procedure Leeren;'#10)
  .Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10);
  Assert.AreEqual(35, TAtlasLineChanges.Compute(TTextLines.SplitLines(mBefore.Old),
    TTextLines.SplitLines(mBefore.New))[1].Line, 'Voraussetzung: Block beginnt beim end; darüber');
  Assert.AreEqual(37, mBefore.Changes[1].Line);
  Assert.AreEqual('TKasse:geändert,Leeren:neu', mBefore.Marks);
end;

procedure TAtlasOutlineChangePlanTests.DeletedMethodLeavesNeighboursAlone;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Source.DeletedBefore('    procedure Leeren;'#10, '    procedure Zu;'#10)
    .DeletedBefore('procedure TKasse.Leeren;'#10, 'procedure TKasse.Zu;'#10'begin'#10'end;'#10#10);
  Assert.AreEqual(35, TAtlasLineChanges.Compute(TTextLines.SplitLines(mBefore.Old),
    TTextLines.SplitLines(mBefore.New))[1].Line, 'Voraussetzung: Löschung vor dem end; darüber');
  Assert.AreEqual('TKasse:geändert', mBefore.Marks);
  Assert.AreEqual('TKasse:1', mBefore.Deleted);
end;

procedure TAtlasOutlineChangePlanTests.NewMethodBehindChangedLine;
var
  mBefore: TOutlineBefore;
begin
  // Die letzte Anweisung von Buchen und die neue Methode dahinter: ein Block „geändert“ bis zum neuen „begin“.
  mBefore := TOutlineBefore.Source.Added('    procedure Leeren;'#10)
  .Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10)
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
    TOutlineBefore.Source.Was('    FSumme: Integer;'#10'    FStand: Integer;'#10, '    FAlt: Word;'#10).Marks);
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
  mChanges := Plan.Aligned(mChanges, ['aa', 'ab', 'aa', 'ab', 'ac', 'aa', 'aa']);
  Assert.AreEqual(2, mChanges[0].Line);
  Assert.AreEqual(5, mChanges[1].Line);
  Assert.AreEqual('ab,ac', string.Join(',', mChanges[1].OldLines));
  Assert.AreEqual(5, mChanges[2].Line);
  // Bis zum Ende des Puffers.
  SetLength(mChanges, 1);
  mChanges[0].Line := 0;
  mChanges[0].Count := 1;
  mChanges := Plan.Aligned(mChanges, ['aa', 'aa', 'aa']);
  Assert.AreEqual(2, mChanges[0].Line);
end;

procedure TAtlasOutlineChangePlanTests.NewBodyOfKnownDeclarationIsModified;
begin
  Assert.AreEqual('TKasse:geändert,Leeren:geändert',
    TOutlineBefore.Source.Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10).Marks);
  Assert.AreEqual('TKasse:geändert,Leeren:geändert', TOutlineBefore.Source.Added('    procedure Leeren;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLineInBody;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Source.DeletedBefore('  FStand := B;'#10, '  Pruefen;'#10);
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', mBefore.Marks);
  Assert.AreEqual('', mBefore.Deleted, 'gehört zum Mitglied, kein Hinweis am Typ');
  Assert.AreEqual('Buchen', mBefore.Own);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLineInDeclaration;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Source.DeletedBefore('      B: Integer;'#10, '      X: Integer;'#10);
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', mBefore.Marks);
  Assert.AreEqual('', mBefore.Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesBetweenMembersGoToType;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Source.DeletedBefore('    procedure Leeren;'#10,
    '    procedure Oeffnen;'#10'    procedure Zu;'#10);
  Assert.AreEqual('TKasse:geändert', mBefore.Marks);
  Assert.AreEqual('TKasse:2', mBefore.Deleted);
  Assert.AreEqual('TKasse', mBefore.Own, 'der Typ selbst ist Treffer, damit der Hinweis im Filter steht');
  // Mehrere Stellen zählen zusammen.
  Assert.AreEqual('TKasse:3', mBefore.DeletedBefore('    FStand: Integer;'#10, '    FAlt: Integer;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesAtEdgesOfMembersGoToType;
begin
  // Vor der ersten Zeile einer mehrzeiligen Deklaration: noch nicht im Mitglied.
  Assert.AreEqual('TKasse:1', TOutlineBefore.Source.DeletedBefore('    procedure Buchen(A: Integer;'#10,
    '    procedure Zu;'#10).Deleted);
  // Hinter dem letzten Mitglied: vor dem end des Typs.
  Assert.AreEqual('TKasse:1', TOutlineBefore.Source.DeletedBefore('  end;'#10'  TArt', '    procedure Zu;'#10).Deleted);
  // Gleich hinter dem Kopf des Typs, aber nicht davor.
  Assert.AreEqual('TKasse:1', TOutlineBefore.Source.DeletedBefore('  private'#10, '    Oben: Integer;'#10).Deleted);
  Assert.AreEqual('', TOutlineBefore.Source.DeletedBefore('  TKasse = class'#10, '  TAlt = class end;'#10).Deleted);
  Assert.AreEqual('', TOutlineBefore.Source.DeletedBefore('  TKasse = class'#10, '  TAlt = class end;'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesInNestedTypeGoToInnermost;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Source.DeletedBefore('        Menge: Integer;'#10, '        Rabatt: Integer;'#10);
  Assert.AreEqual('TPosten:1', mBefore.Deleted);
  Assert.AreEqual('TKasse:geändert,TPosten:geändert', mBefore.Marks);
  Assert.AreEqual('TPosten', mBefore.Own);
  // Vor dem verschachtelten Typ: der umgebende.
  Assert.AreEqual('TKasse:1', TOutlineBefore.Source.DeletedBefore('      TPosten = record'#10,
    '      TAlt = Integer;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesBesideChangedLineGoToType;
var
  mBefore: TOutlineBefore;
begin
  // Eine Deklaration geändert, die darunter bzw. darüber gelöscht: ein Block mit mehr früheren als neuen Zeilen.
  mBefore := TOutlineBefore.Source.Was('    procedure Leeren;'#10,
    '    procedure Leeren(A: Word);'#10'    procedure Zu;'#10);
  Assert.AreEqual(1, Integer(Length(mBefore.Changes)), 'Voraussetzung: ein Block');
  Assert.AreEqual('TKasse:geändert,Leeren:geändert', mBefore.Marks);
  Assert.AreEqual('TKasse:1', mBefore.Deleted);
  Assert.AreEqual('TKasse,Leeren', mBefore.Own, 'der Typ ist Treffer, damit der Hinweis im Filter steht');
  Assert.AreEqual('TKasse:2', TOutlineBefore.Source.Was('    procedure Leeren;'#10,
    '    procedure Auf;'#10'    procedure Zu;'#10'    procedure Leeren(A: Word);'#10).Deleted);
  // Im verschachtelten Typ zählt der innerste.
  Assert.AreEqual('TPosten:1', TOutlineBefore.Source.Was('        Preis: Integer;'#10,
    '        Preis: Word;'#10'        Rabatt: Word;'#10).Deleted);
  // Das Ende einer mehrzeiligen Deklaration und die nächste: nicht nur ein Mitglied.
  Assert.AreEqual('TKasse:1',
    TOutlineBefore.Source.Was('      C: Integer); overload;'#10'    procedure Buchen; overload;'#10,
    '      C: Word); overload;'#10'    procedure Zu;'#10'    procedure Buchen(X: Word); overload;'#10).Deleted);
  // Gleich viele Zeilen ersetzt: nichts gelöscht.
  Assert.AreEqual('', TOutlineBefore.Source.Was('    FSumme: Integer;'#10'    FStand: Integer;'#10,
    '    FAlt: Word;'#10'    FAelter: Word;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesBesideChangedHeaderOfType;
begin
  Assert.AreEqual('TKasse:1', TOutlineBefore.Source.Was('  TKasse = class'#10,
    '  TKasse = class(TObject)'#10'    FAlt: Word;'#10)
    .Deleted);
  Assert.AreEqual('TPosten:1', TOutlineBefore.Source.Was('      TPosten = record'#10,
    '      TPosten = packed record'#10'        Nr: Integer;'#10).Deleted);
  // Ein Typ in einer Zeile hat keine Zeilen, die darin fehlen könnten.
  Assert.AreEqual('', TOutlineBefore.Source.Was('  TArt = (aBar, aKarte);'#10,
    '  TArt = (aBar);'#10'  TAlt = Integer;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesInChangedMemberGiveNoHint;
var
  mBefore: TOutlineBefore;
begin
  // Parameter zusammengefasst: Die Zeilen fehlen der Deklaration, und die trägt ihre Marke.
  mBefore := TOutlineBefore.Source.Was('      B: Integer;'#10, '      B: Word;'#10'      X: Word;'#10);
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', mBefore.Marks);
  Assert.AreEqual('', mBefore.Deleted);
  Assert.AreEqual('Buchen', mBefore.Own);
  // Auch ab ihrer ersten und bis zu ihrer letzten Zeile.
  Assert.AreEqual('', TOutlineBefore.Source.Was('    procedure Buchen(A: Integer;'#10,
    '    procedure Buchen('#10'      A: Word;'#10).Deleted);
  Assert.AreEqual('', TOutlineBefore.Source.Was('      C: Integer); overload;'#10,
    '      C: Word;'#10'      D: Word); overload;'#10).Deleted);
  // Im Rumpf und zwischen Rümpfen.
  Assert.AreEqual('', TOutlineBefore.Source.Was('  FStand := B;'#10, '  FStand := C;'#10'  Pruefen;'#10).Deleted);
  Assert.AreEqual('', TOutlineBefore.Source.Was('procedure Helfen;'#10,
    'procedure Weg;'#10'procedure Hilfe;'#10).Deleted);
end;

procedure TAtlasOutlineChangePlanTests.DeletedLinesBetweenBodiesGiveNoHint;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Source.DeletedBefore('procedure TKasse.Leeren;'#10,
    'procedure TKasse.Zu;'#10'begin'#10'end;'#10#10);
  Assert.AreEqual('', mBefore.Marks);
  Assert.AreEqual('', mBefore.Own);
  Assert.AreEqual('', mBefore.Deleted);
end;

procedure TAtlasOutlineChangePlanTests.OverloadsAreKeptApart;
var
  mBefore: TOutlineBefore;
  mNodes: TAtlasOutlineNodes;
  mSet: TAtlasOutlineChangeSet;
begin
  mBefore := TOutlineBefore.Source.Was('  Runden;'#10'end;', '  // Runden;'#10'end;');
  mNodes := mBefore.Nodes;
  mSet := mBefore.Build;
  Assert.AreEqual(Ord(TAtlasOutlineNodeChange.None), Ord(mSet.Marks[TOutlineTest.NodeAt(mNodes, 'Buchen', 14)]),
    'erste Überladung');
  Assert.AreEqual(Ord(TAtlasOutlineNodeChange.Modified), Ord(mSet.Marks[TOutlineTest.NodeAt(mNodes, 'Buchen', 17)]),
    'zweite Überladung');
  mBefore := TOutlineBefore.Source.Was('  FSumme := A;', '  FSumme := B;');
  mSet := mBefore.Build;
  Assert.AreEqual(Ord(TAtlasOutlineNodeChange.Modified), Ord(mSet.Marks[TOutlineTest.NodeAt(mNodes, 'Buchen', 14)]));
  Assert.AreEqual(Ord(TAtlasOutlineNodeChange.None), Ord(mSet.Marks[TOutlineTest.NodeAt(mNodes, 'Buchen', 17)]));
end;

procedure TAtlasOutlineChangePlanTests.RoutinesOfImplementation;
begin
  // Rumpf einer Routine aus dem interface, Routine nur im implementation-Teil.
  Assert.AreEqual('Starten:geändert', TOutlineBefore.Source.Was('procedure Starten;'#10'begin'#10,
    'procedure Starten;'#10'begin // alt'#10).Marks);
  Assert.AreEqual('Helfen:geändert', TOutlineBefore.Source.Was('procedure Helfen;'#10'begin'#10,
    'procedure Helfen;'#10'begin // alt'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.CommentAboveMemberBelongsToType;
const
  cDoc = '    /// <summary>Alles auf null.</summary>'#10;
var
  mBefore: TOutlineBefore;
begin
  // Der Server meldet den Bereich ab dem Wort procedure: Der Kommentar darüber gehört zum Typ.
  mBefore := TOutlineBefore.Of_(cKasseCode.Replace('    procedure Leeren;'#10, cDoc + '    procedure Leeren;'#10));
  Assert.AreEqual('TKasse:geändert', mBefore.Added(cDoc).Marks, 'nur der Kommentar ist neu');
  Assert.AreEqual('TKasse', mBefore.Added(cDoc).Own);
  Assert.AreEqual('TKasse:1', TOutlineBefore.Source.DeletedBefore('    procedure Leeren;'#10, cDoc).Deleted);
  // Neue Methode samt Kommentar: neu, der Typ ist nur ihretwegen und wegen des Kommentars geändert.
  mBefore := mBefore.Added(cDoc + '    procedure Leeren;'#10).Added('procedure TKasse.Leeren;'#10'begin'#10'end;'#10);
  Assert.AreEqual('TKasse:geändert,Leeren:neu', mBefore.Marks);
end;

procedure TAtlasOutlineChangePlanTests.CommentAboveBodyBelongsToNobody;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Of_(cKasseCode.Replace('procedure TKasse.Leeren;'#10, '// Kasse leeren'#10 +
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
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Of_(cOther);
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
  Assert.AreEqual('TPunkt:geändert,X:geändert,Y:geändert', TOutlineBefore.Of_(cLines).Was('X, Y: Integer;',
    'X, Y: Word;').Marks);
  // Der Typ steht samt seinen Werten in einer Zeile.
  Assert.AreEqual('TArt:geändert,aBar:geändert,aKarte:geändert', TOutlineBefore.Source.Was('aKarte', 'aScheck').Marks);
  Assert.AreEqual('TArt,aBar,aKarte', TOutlineBefore.Source.Was('aKarte', 'aScheck').Own);
  Assert.AreEqual('TArt:neu,aBar:neu,aKarte:neu', TOutlineBefore.Source.Added('  TArt = (aBar, aKarte);'#10).Marks);
end;

procedure TAtlasOutlineChangePlanTests.LocalRoutineAndItsMethod;
var
  mBefore: TOutlineBefore;
begin
  mBefore := TOutlineBefore.Source.Was('  begin'#10'  end;'#10'begin'#10'  Runden',
    '  begin // alt'#10'  end;'#10'begin'#10'  Runden');
  Assert.AreEqual('TKasse:geändert,Buchen:geändert,Runden:geändert', mBefore.Marks);
  Assert.AreEqual('Buchen,Runden', mBefore.Own);
  // Der Rest des Rumpfs berührt die lokale Routine nicht.
  Assert.AreEqual('TKasse:geändert,Buchen:geändert', TOutlineBefore.Source.Was('begin'#10'  Runden;',
    'begin // alt'#10'  Runden;')
    .Marks);
end;

procedure TAtlasOutlineChangePlanTests.OwnChangeOfTypeForFilter;
begin
  // Kopf und Zeilen ohne Mitglied gehören dem Typ, Zeilen seiner Mitglieder nicht.
  Assert.AreEqual('TKasse', TOutlineBefore.Source.Was('  TKasse = class', '  TKasse = class(TObject)').Own);
  Assert.AreEqual('TKasse', TOutlineBefore.Source.Was('  private', '  strict private').Own);
  Assert.AreEqual('FStand', TOutlineBefore.Source.Was('FStand: Integer;', 'FStand: Word;').Own);
  Assert.AreEqual('Preis', TOutlineBefore.Source.Was('Preis: Integer;', 'Preis: Word;').Own, 'im verschachtelten Typ');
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
  mSet := Plan.Build(TOutlineBefore.Source.Nodes, mChanges);
  Assert.AreEqual(Integer(Length(TOutlineBefore.Source.Nodes)), Integer(Length(mSet.Marks)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineChangePlanTests);

end.
