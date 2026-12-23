unit Atlas.Common.History.StructuredTree.Tests;

// Vergleich zweier Stände einer Unit nach Klassen und Methoden (#2055): Zustand, Lage, Ort und Zeilen je Eintrag.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.StructuredTree;

type
  [TestFixture]
  TStructuredTreeTests = class
  private
    FTree: TStructuredTreeResult;
    /// <summary>Vergleicht zwei Units mit der Klasse TFoo (Mitglieder ADecls) und den Zeilen im implementation-Teil.
    /// </summary>
    procedure CompareClass(const AOldDecls, AOldBodies, ANewDecls, ANewBodies: TArray<string>);
    /// <summary>Alle Einträge außer gleichen: „changed TFoo.Bar; added B“; hinter dem Namen in Klammern alter Name und
    /// alter Ort, dahinter die Richtung.</summary>
    function Changes: string;
    /// <summary>Zeilen (ab 1) des Eintrags AName: „alt 5-5 9-11 neu 5-5 12-14“.</summary>
    function LinesOf(const AName: string): string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Nur umsortierte Methoden sind verschoben, nicht geändert.</summary>
    [Test]
    procedure ReorderedBodiesAreMoved;
    [Test]
    procedure ChangedBodyIsTheOnlyChange;
    /// <summary>Verschoben und geändert zugleich gilt als geändert; die Lage steht dabei.</summary>
    [Test]
    procedure MovedAndChangedIsChanged;
    [Test]
    procedure AddedAndRemovedMembers;
    /// <summary>Andere Parameter bei gleichem Namen: geändert, mit altem Namen.</summary>
    [Test]
    procedure ChangedSignature;
    [Test]
    procedure OverloadsAreComparedOneByOne;
    /// <summary>Fast gleicher Rumpf unter neuem Namen: umbenannt.</summary>
    [Test]
    procedure RenamedMethod;
    /// <summary>Beim Umbenennen der Klasse bleiben ihre Methoden gleich.</summary>
    [Test]
    procedure RenamedClassKeepsItsMethods;
    /// <summary>Eine neue oder entfernte Klasse ist ein Eintrag samt ihren Rümpfen.</summary>
    [Test]
    procedure NewAndRemovedClassesAreOneEntry;
    /// <summary>Gleicher Text, andere Sichtbarkeit: geändert, mit altem Ort.</summary>
    /// <summary>Eine Vorwärtsdeklaration ist ein eigener Eintrag und verdeckt weder die Klasse noch ihre
    /// Mitglieder.</summary>
    [Test]
    procedure ForwardDeclarationIsItsOwnEntry;
    /// <summary>Eine neue Klasse zeigt auch ihre Vorwärtsdeklaration und die Fassung im anderen Zweig.</summary>
    [Test]
    procedure NewClassShowsAllItsLines;
    [Test]
    procedure VisibilityIsAChange;
    [Test]
    procedure UsesClauses;
    /// <summary>Kopfkommentar und Direktiven stehen im Rest; ein neues const allein ändert ihn nicht.</summary>
    [Test]
    procedure RestShowsLooseLines;
    /// <summary>Eine umgestellte Klasse ist verschoben, ihre Mitglieder nicht.</summary>
    [Test]
    procedure MovedClass;
    [Test]
    procedure EmptyOldText;
    /// <summary>Lässt sich ein Stand nicht zerlegen, nennt das Ergebnis Stand und Zeile.</summary>
    [Test]
    procedure BrokenTextNamesSideAndLine;
    /// <summary>Fehler nur in einem inaktiven Zweig: verglichen wird, was der Compiler liest.</summary>
    [Test]
    procedure BrokenInactiveBranchIsNoObstacle;
    /// <summary>Lässt sich nur ein Stand nicht aus allen Zweigen lesen, gelten für beide die aktiven.</summary>
    [Test]
    procedure BothSidesReadTheSameBranches;
    /// <summary>Wird eine freie Routine zur Methode, steht ihr alter Name ohne Punkt da.</summary>
    [Test]
    procedure OldNameOfFreeRoutineHasNoDot;
    /// <summary>Die Marke { TFoo } gehört keiner Methode: Wer eine andere nach vorn zieht, ändert keine.</summary>
    [Test]
    procedure ClassMarkStaysInPlace;
    /// <summary>Eine neue Klasse samt Marke ist der einzige Eintrag.</summary>
    [Test]
    procedure MarkOfNewClassIsNoRest;
    /// <summary>Wird die äußere Klasse umbenannt, bleiben innere Klassen und ihre Methoden gleich.</summary>
    [Test]
    procedure RenamedOuterKeepsNestedTypes;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.History.PartMatching,
  Atlas.Common.History.StructuredDiff;

const
  cStates: array[TStructuredState] of string = ('same', 'moved', 'changed', 'added', 'removed', 'renamed');
  cMoves: array[TPartMove] of string = ('', ' up', ' down');

/// <summary>Zeilen einer Methode mit genug Anweisungen, um sie unter neuem Namen zu erkennen.</summary>
function Body(const AHeader: string): TArray<string>;
begin
  Result := TArray<string>.Create(AHeader, 'begin', '  Open(FName);', '  if FCount > 0 then',
    '    Write(FCount, FName);', '  Total := Total + FCount;', '  Close;', 'end;');
end;

/// <summary>Kurzer Rumpf mit einer Anweisung.</summary>
function Short(const AHeader, AStatement: string): TArray<string>;
begin
  Result := TArray<string>.Create(AHeader, 'begin', '  ' + AStatement, 'end;');
end;

/// <summary>Unit mit den Zeilen AInterface (ab Zeile 3) und AImplementation.</summary>
function UnitOf(const AInterface, AImplementation: TArray<string>): string;
begin
  Result := string.Join(#13#10, TArray<string>.Create('unit U;', 'interface') + AInterface +
    TArray<string>.Create('implementation') + AImplementation + TArray<string>.Create('end.', ''));
end;

/// <summary>Klasse AName mit den Mitgliedern ADecls.</summary>
function ClassOf(const AName: string; const ADecls: TArray<string>): TArray<string>;
begin
  Result := TArray<string>.Create('type', '  ' + AName + ' = class') + ADecls + TArray<string>.Create('  end;');
end;

/// <summary>Anzeigename mit Typ davor; der Rest heißt „*“.</summary>
function FullName(const ANode: TStructuredNode): string;
begin
  Result := ANode.Owner;
  if (Result <> '') and (ANode.Name <> '') then
  begin
    Result := Result + '.';
  end;
  Result := Result + ANode.Name;
  if Result = '' then
  begin
    Result := '*';
  end;
end;

{ TStructuredTreeTests }

procedure TStructuredTreeTests.TearDown;
begin
  FTree := Default(TStructuredTreeResult);
end;

procedure TStructuredTreeTests.CompareClass(const AOldDecls, AOldBodies, ANewDecls, ANewBodies: TArray<string>);
begin
  FTree := TStructuredTree.Compare(UnitOf(ClassOf('TFoo', AOldDecls), AOldBodies),
    UnitOf(ClassOf('TFoo', ANewDecls), ANewBodies));
  Assert.IsTrue(FTree.Parsed, 'nicht zerlegt');
end;

function TStructuredTreeTests.Changes: string;
var
  mNode: TStructuredNode;
begin
  Result := '';
  for mNode in FTree.Nodes do
  begin
    if mNode.State <> TStructuredState.Same then
    begin
      Result := Result + '; ' + cStates[mNode.State] + ' ' + FullName(mNode);
      if mNode.OldName + mNode.OldPlace <> '' then
      begin
        Result := Result + ' (' + Trim(mNode.OldName + ' ' + mNode.OldPlace) + ')';
      end;
      Result := Result + cMoves[mNode.Move];
    end;
  end;
  Result := Result.Substring(2);
end;

function TStructuredTreeTests.LinesOf(const AName: string): string;
var
  mNode: TStructuredNode;
  mLines: TStructuredLines;
begin
  Result := 'fehlt';
  for mNode in FTree.Nodes do
  begin
    if FullName(mNode) = AName then
    begin
      Result := 'alt';
      for mLines in mNode.OldLines do
      begin
        Result := Result + Format(' %d-%d', [mLines.First + 1, mLines.Last + 1]);
      end;
      Result := Result + ' neu';
      for mLines in mNode.NewLines do
      begin
        Result := Result + Format(' %d-%d', [mLines.First + 1, mLines.Last + 1]);
      end;
      Exit;
    end;
  end;
end;

procedure TStructuredTreeTests.ReorderedBodiesAreMoved;
var
  mDecls, mA, mB, mC: TArray<string>;
begin
  mDecls := TArray<string>.Create('    procedure A;', '    procedure B;', '    procedure C;');
  mA := Short('procedure TFoo.A;', 'X;');
  mB := Short('procedure TFoo.B;', 'Y;');
  mC := Short('procedure TFoo.C;', 'Z;');
  CompareClass(mDecls, mA + mB + mC, mDecls, mC + mA + mB);
  Assert.AreEqual('moved TFoo.C up', Changes);
  CompareClass(mDecls, mA + mB + mC, [mDecls[1], mDecls[2], mDecls[0]], mB + mC + mA);
  Assert.AreEqual('moved TFoo.A down', Changes);
  CompareClass(mDecls, mA + mB + mC, mDecls, mA + mB + mC);
  Assert.AreEqual('', Changes);
end;

procedure TStructuredTreeTests.ChangedBodyIsTheOnlyChange;
var
  mDecls: TArray<string>;
begin
  mDecls := TArray<string>.Create('    procedure A;', '    procedure B;');
  CompareClass(mDecls, Short('procedure TFoo.A;', 'X;') + Short('procedure TFoo.B;', 'Y;'),
    mDecls, Short('procedure TFoo.A;', 'X; X2;') + Short('procedure TFoo.B;', 'Y;'));
  Assert.AreEqual('changed TFoo.A', Changes);
  Assert.AreEqual('alt 5-5 9-12 neu 5-5 9-12', LinesOf('TFoo.A'));
end;

procedure TStructuredTreeTests.MovedAndChangedIsChanged;
var
  mDecls: TArray<string>;
begin
  mDecls := TArray<string>.Create('    procedure A;', '    procedure B;', '    procedure C;');
  CompareClass(mDecls, Short('procedure TFoo.A;', 'X;') + Short('procedure TFoo.B;', 'Y;') +
    Short('procedure TFoo.C;', 'Z;'), mDecls, Short('procedure TFoo.C;', 'Z2;') + Short('procedure TFoo.A;', 'X;') +
    Short('procedure TFoo.B;', 'Y;'));
  Assert.AreEqual('changed TFoo.C up', Changes);
end;

procedure TStructuredTreeTests.AddedAndRemovedMembers;
begin
  CompareClass(['    FA: Integer;', '    procedure A;'], Short('procedure TFoo.A;', 'X;'), ['    FB: Integer;',
    '    procedure A;', '    function B: Integer;'], Short('function TFoo.B: Integer;', 'Y;') +
    Short('procedure TFoo.A;', 'X;'));
  Assert.AreEqual('added TFoo.FB; added TFoo.B; removed TFoo.FA', Changes);
  Assert.AreEqual('alt neu 7-7 10-13', LinesOf('TFoo.B'));
  Assert.AreEqual('alt 5-5 neu', LinesOf('TFoo.FA'));
  Assert.AreEqual(2, FTree.Count(TStructuredState.Added));
end;

procedure TStructuredTreeTests.ChangedSignature;
begin
  CompareClass(['    procedure A(X: Integer);'], Short('procedure TFoo.A(X: Integer);', 'X;'),
    ['    procedure A(X: string);'], Short('procedure TFoo.A(X: string);', 'X;'));
  Assert.AreEqual('changed TFoo.A(string) (A(Integer))', Changes);
end;

procedure TStructuredTreeTests.OverloadsAreComparedOneByOne;
var
  mDecls: TArray<string>;
begin
  mDecls := TArray<string>.Create('    procedure A(X: Integer); overload;', '    procedure A(X: string); overload;');
  CompareClass(mDecls, Short('procedure TFoo.A(X: Integer);', 'X;') + Short('procedure TFoo.A(X: string);', 'Y;'),
    mDecls, Short('procedure TFoo.A(X: Integer);', 'X;') + Short('procedure TFoo.A(X: string);', 'Z;'));
  Assert.AreEqual('changed TFoo.A(string)', Changes);
end;

procedure TStructuredTreeTests.RenamedMethod;
begin
  CompareClass(['    procedure Save;', '    procedure B;'], Body('procedure TFoo.Save;') +
    Short('procedure TFoo.B;', 'Y;'), ['    procedure Store;', '    procedure B;'], Body('procedure TFoo.Store;') +
    Short('procedure TFoo.B;', 'Y;'));
  Assert.AreEqual('renamed TFoo.Store (Save)', Changes);
end;

procedure TStructuredTreeTests.RenamedClassKeepsItsMethods;
var
  mDecls: TArray<string>;
begin
  mDecls := TArray<string>.Create('    FName: string;', '    FCount: Integer;', '    procedure Save(A: Integer);',
    '    procedure Load(const B: string);');
  FTree := TStructuredTree.Compare(
    UnitOf(ClassOf('TOld', mDecls), Body('procedure TOld.Save(A: Integer);')
      + Short('procedure TOld.Load(const B: string);', 'X;')),
    UnitOf(ClassOf('TNew', mDecls), Body('procedure TNew.Save(A: Integer);')
      + Short('procedure TNew.Load(const B: string);', 'Y;')));
  Assert.AreEqual('renamed TNew (TOld); changed TNew.Load(string)', Changes);
end;

procedure TStructuredTreeTests.NewAndRemovedClassesAreOneEntry;
begin
  FTree := TStructuredTree.Compare(
    UnitOf(ClassOf('TOne', ['  private', '    FA: Integer;', '    procedure A;']), Short('procedure TOne.A;', 'X;')),
    UnitOf(ClassOf('TTwo', ['    procedure B(C: TObject);', '  public', '    type TIn = record F: Integer; end;']),
      ['// x', ''] + Short('procedure TTwo.B(C: TObject);', 'Run(C, C, C);')));
  Assert.AreEqual('added TTwo; removed TOne', Changes);
  Assert.AreEqual('alt neu 4-8 10-15', LinesOf('TTwo'));
  Assert.AreEqual('alt 4-8 10-13 neu', LinesOf('TOne'));
end;

procedure TStructuredTreeTests.ForwardDeclarationIsItsOwnEntry;
const
  cForward = '  TFoo = class;';
var
  mOld, mNew: TArray<string>;
begin
  mOld := ClassOf('TFoo', ['    procedure A;']);
  mNew := ClassOf('TFoo', ['    procedure A;', '    FB: Integer;']);
  Insert(cForward, mNew, 1);
  FTree := TStructuredTree.Compare(UnitOf(mOld, []), UnitOf(mNew, []));
  Assert.AreEqual('added TFoo.forward; added TFoo.FB', Changes);
  Assert.AreEqual('alt neu 4-4', LinesOf('TFoo.forward'));
  // Zweite Fassung der Klasse in einem anderen Zweig: Die Mitglieder der ersten bleiben bei ihr.
  FTree := TStructuredTree.Compare(UnitOf(mOld, []), UnitOf(['type', '{$IFDEF X}', '  TFoo = class',
    '    procedure A;', '    FB: Integer;', '  end;', '{$ELSE}', '  TFoo = class', '    FC: Integer;', '  end;',
    '{$ENDIF}'], []));
  Assert.AreEqual('added TFoo.FB; added TFoo; added TFoo.FC; changed *', Changes);
  Insert(cForward, mOld, 1);
  FTree := TStructuredTree.Compare(UnitOf(mOld, []), UnitOf(ClassOf('TFoo', ['    procedure A;']), []));
  Assert.AreEqual('removed TFoo.forward', Changes);
end;

procedure TStructuredTreeTests.NewClassShowsAllItsLines;
var
  mNew: TArray<string>;
begin
  mNew := ClassOf('TFoo', ['    procedure A;']);
  Insert('  TFoo = class;', mNew, 1);
  FTree := TStructuredTree.Compare('', UnitOf(mNew, Short('procedure TFoo.A;', 'X;')));
  Assert.AreEqual('added TFoo; added *', Changes);
  Assert.AreEqual('alt neu 5-7 4-4 9-12', LinesOf('TFoo'));
  FTree := TStructuredTree.Compare('', UnitOf(['type', '{$IFDEF X}', '  TFoo = class', '    FA: Integer;', '  end;',
    '{$ELSE}', '  TFoo = class', '    FB: Integer;', '  end;', '{$ENDIF}'], []));
  Assert.AreEqual('added TFoo; added *', Changes);
  Assert.AreEqual('alt neu 5-7 9-11', LinesOf('TFoo'));
end;

procedure TStructuredTreeTests.VisibilityIsAChange;
begin
  CompareClass(['  private', '    procedure A;', '    procedure B;', '    procedure C;'], [], ['  private',
    '    procedure B;', '    procedure C;', '  public', '    procedure A;'], []);
  Assert.AreEqual('changed TFoo.A (private) down', Changes);
end;

procedure TStructuredTreeTests.UsesClauses;
begin
  FTree := TStructuredTree.Compare(UnitOf(['uses', '  A, B, C, D;'], ['uses', '  X;']),
    UnitOf(['uses', '  C, A, B;'], ['uses', '  D,', '  X,', '  Y;']));
  Assert.AreEqual('moved C up; changed D (interface); added Y', Changes);
  Assert.AreEqual('alt 4-4 neu 7-7', LinesOf('D'));
end;

procedure TStructuredTreeTests.RestShowsLooseLines;
begin
  FTree := TStructuredTree.Compare(UnitOf(['{$SCOPEDENUMS ON}'], Short('procedure A;', 'X;')),
    UnitOf(['{$SCOPEDENUMS ON}', 'const', '  cA = 1;'], Short('procedure A;', 'X;')));
  Assert.AreEqual('added cA', Changes);
  FTree := TStructuredTree.Compare(UnitOf(['{$SCOPEDENUMS ON}'], Short('procedure A;', 'X;')),
    UnitOf(['{$SCOPEDENUMS OFF}'], ['{$REGION ''A''}'] + Short('procedure A;', 'X;')
      + TArray<string>.Create('{$ENDREGION}')));
  Assert.AreEqual('changed *', Changes);
  Assert.AreEqual('alt 1-1 3-3 neu 1-1 3-3 5-5 10-10', LinesOf('*'));
end;

procedure TStructuredTreeTests.MovedClass;
var
  mOne, mTwo, mThree: TArray<string>;
begin
  mOne := TArray<string>.Create('  TOne = class', '    FA: Integer;', '    FB: Integer;', '  end;');
  mTwo := TArray<string>.Create('  TTwo = class', '    FA: Integer;', '  end;');
  mThree := TArray<string>.Create('  TThree = (Eins, Zwei);');
  FTree := TStructuredTree.Compare(UnitOf(TArray<string>.Create('type') + mOne + mTwo + mThree, []),
    UnitOf(TArray<string>.Create('type') + mTwo + mThree + mOne, []));
  Assert.AreEqual('moved TOne down', Changes);
end;

procedure TStructuredTreeTests.EmptyOldText;
begin
  FTree := TStructuredTree.Compare('', UnitOf(['procedure A;'], Short('procedure A;', 'X;')));
  Assert.IsTrue(FTree.Parsed);
  Assert.AreEqual('added A; added *', Changes);
end;

procedure TStructuredTreeTests.BrokenTextNamesSideAndLine;
var
  mGood, mBad: string;
begin
  mGood := UnitOf(['procedure A;'], Short('procedure A;', 'X;'));
  mBad := UnitOf(['procedure A;'], Short('procedure A;', 'X := ;'));
  FTree := TStructuredTree.Compare(mBad, mGood);
  Assert.IsFalse(FTree.Parsed);
  Assert.IsTrue(FTree.OldFailed);
  Assert.AreEqual(6, FTree.FailedLine);
  Assert.AreEqual(0, Integer(Length(FTree.Nodes)));
  FTree := TStructuredTree.Compare(mGood, mBad);
  Assert.IsFalse(FTree.Parsed);
  Assert.IsFalse(FTree.OldFailed);
end;

procedure TStructuredTreeTests.BrokenInactiveBranchIsNoObstacle;
begin
  FTree := TStructuredTree.Compare(
    UnitOf(['procedure A;'], ['{$IFDEF NIE}', 'hier steht kein Pascal', '{$ENDIF}'] + Short('procedure A;', 'X;')),
    UnitOf(['procedure A;'], ['{$IFDEF NIE}', 'hier steht wieder keins', '{$ENDIF}'] + Short('procedure A;', 'Y;')));
  Assert.IsTrue(FTree.Parsed);
  Assert.AreEqual('changed A; changed *', Changes);
end;

procedure TStructuredTreeTests.BothSidesReadTheSameBranches;
var
  mOther: TArray<string>;
begin
  mOther := ['{$IFDEF NIE}'] + Short('procedure Other;', 'Y;') + ['{$ENDIF}'];
  FTree := TStructuredTree.Compare(UnitOf([], mOther + Short('procedure A;', 'X;')),
    UnitOf([], mOther
      + Short('procedure A;', '{$IFDEF NIE} if B then begin {$ELSE} if C then begin {$ENDIF} X; end;')));
  Assert.IsTrue(FTree.Parsed);
  Assert.DoesNotContain(Changes, 'Other');
end;

procedure TStructuredTreeTests.OldNameOfFreeRoutineHasNoDot;
begin
  FTree := TStructuredTree.Compare(UnitOf(ClassOf('TFoo', ['    FA: Integer;']), Body('procedure Save;')),
    UnitOf(ClassOf('TFoo', ['    FA: Integer;', '    procedure Save;']), Body('procedure TFoo.Save;')));
  Assert.AreEqual('renamed TFoo.Save (Save implementation)', Changes);
end;

procedure TStructuredTreeTests.ClassMarkStaysInPlace;
var
  mDecls, mMark, mA, mB, mC: TArray<string>;
begin
  mDecls := TArray<string>.Create('    procedure A;', '    procedure B;', '    procedure C;');
  mMark := TArray<string>.Create('{ TFoo }', '');
  mA := Short('procedure TFoo.A;', 'X;');
  mB := Short('procedure TFoo.B;', 'Y;');
  mC := Short('procedure TFoo.C;', 'Z;');
  CompareClass(mDecls, mMark + mA + mB + mC, mDecls, mMark + mC + mA + mB);
  Assert.AreEqual('moved TFoo.C up', Changes);
end;

procedure TStructuredTreeTests.MarkOfNewClassIsNoRest;
var
  mOld: TArray<string>;
begin
  mOld := ClassOf('TA', TArray<string>.Create('    procedure Run;'));
  FTree := TStructuredTree.Compare(UnitOf(mOld, TArray<string>.Create('{ TA }', '') + Short('procedure TA.Run;', 'X;')),
    UnitOf(mOld + ClassOf('TB', TArray<string>.Create('    procedure Go;')), TArray<string>.Create('{ TA }', '') +
    Short('procedure TA.Run;', 'X;') + TArray<string>.Create('', '{ TB }', '') + Short('procedure TB.Go;', 'Y;')));
  Assert.AreEqual('added TB', Changes);
end;

procedure TStructuredTreeTests.RenamedOuterKeepsNestedTypes;

  function NestedIn(const AName: string): string;
  begin
    Result := UnitOf(ClassOf(AName, TArray<string>.Create('    FName: string;', '    FCount: Integer;',
      '    FLimit: Integer;', '    type', '    TInner = class', '      FA: Integer;', '      procedure Run;', '    end;',
      '    procedure Go;')),
      Body('procedure ' + AName + '.TInner.Run;') + Short('procedure ' + AName + '.Go;', 'Y;'));
  end;

begin
  FTree := TStructuredTree.Compare(NestedIn('TAlt'), NestedIn('TNeu'));
  Assert.AreEqual('renamed TNeu (TAlt)', Changes);
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredTreeTests);

end.
