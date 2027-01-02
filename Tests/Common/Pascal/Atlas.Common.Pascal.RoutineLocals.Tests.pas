unit Atlas.Common.Pascal.RoutineLocals.Tests;

// Tests für die lokalen Namen einer Routine (#50, #103): Sammeln samt
// gruppierter Parameter, Gültigkeitsbereich von Inline-Variablen, Zugriff
// eines Bezeichners, Entfernen aus dem var-Abschnitt und Einfügen einer
// lokalen Deklaration.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRoutineLocalsTests = class
  public
    [Test]
    procedure CollectsAllKinds;
    [Test]
    procedure IndexOfHonorsScope;
    [Test]
    procedure AccessOfDistinguishesWrites;
    [Test]
    procedure RemovesVariables;
    [Test]
    procedure RemovesVariableSharingLine;
    /// <summary>Deklaration in den var-Abschnitt der Routine um die Zeile; ohne Abschnitt neu vor begin.</summary>
    [Test]
    procedure DeclaresAroundLine;
    /// <summary>Ein Attribut vor dem Parameter verdeckt seinen Typ nicht (#4631).</summary>
    [Test]
    procedure TypeOfParameterWithAttribute;
    /// <summary>Ein Teil der Variable als var-Argument oder hinter @ ändert sie (#4623).</summary>
    [Test]
    procedure PartPassedByReferenceIsWritten;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.RoutineLocals;

const
  cSource =
    'unit U;'#10 +                                     // 0
    'interface'#10 +                                   // 1
    'implementation'#10 +                              // 2
    'procedure P(A, B: Integer; var C: string);'#10 +  // 3
    'const'#10 +                                       // 4
    '  K = 1;'#10 +                                    // 5
    'var'#10 +                                         // 6
    '  X, Y: Integer;'#10 +                            // 7
    '  Z: Integer;'#10 +                               // 8
    'begin'#10 +                                       // 9
    '  X := A;'#10 +                                   // 10
    '  begin'#10 +                                     // 11
    '    var T := B;'#10 +                             // 12
    '    Y := T;'#10 +                                 // 13
    '  end;'#10 +                                      // 14
    '  for var I := 1 to K do'#10 +                    // 15
    '    Inc(Z, I);'#10 +                              // 16
    '  C := C + IntToStr(X);'#10 +                     // 17
    'end;'#10 +                                        // 18
    'end.'#10;

function Kinds(const ALocals: TArray<TRoutineLocal>): string;
var
  mLocal: TRoutineLocal;
begin
  Result := '';
  for mLocal in ALocals do
  begin
    Result := Result + mLocal.Name + ':' + IntToStr(Ord(mLocal.Kind)) + ' ';
  end;
end;

{ TRoutineLocalsTests }

procedure TRoutineLocalsTests.CollectsAllKinds;
var
  mTree: TSyntaxTree;
  mLocals: TArray<TRoutineLocal>;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mLocals := TRoutineLocals.Collect(cSource, mTree, TRoutineBody.RoutineAt(mTree, Pos('X := A', cSource)));
    // Parameter (0), Konstante (4), Variablen (1), Inline-Variable (2), Laufvariable (3).
    Assert.AreEqual('A:0 B:0 C:0 K:4 X:1 Y:1 Z:1 T:2 I:3 ', Kinds(mLocals));
    Assert.AreEqual('Integer', mLocals[1].TypeText);
    Assert.AreEqual('string', mLocals[2].TypeText);
  finally
    mTree.Free;
  end;
end;

procedure TRoutineLocalsTests.IndexOfHonorsScope;
var
  mTree: TSyntaxTree;
  mLocals: TArray<TRoutineLocal>;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mLocals := TRoutineLocals.Collect(cSource, mTree, TRoutineBody.RoutineAt(mTree, Pos('X := A', cSource)));
    Assert.AreEqual(7, TRoutineLocals.IndexOf(mLocals, 't', Pos('Y := T', cSource)));
    // Hinter dem Block ist T nicht mehr sichtbar, I nur in der Schleife.
    Assert.AreEqual(-1, TRoutineLocals.IndexOf(mLocals, 'T', Pos('for var', cSource)));
    Assert.AreEqual(8, TRoutineLocals.IndexOf(mLocals, 'I', Pos('Inc(Z', cSource)));
    Assert.AreEqual(-1, TRoutineLocals.IndexOf(mLocals, 'I', Pos('C := C', cSource)));
    Assert.AreEqual(-1, TRoutineLocals.IndexOf(mLocals, 'IntToStr', Pos('C := C', cSource)));
  finally
    mTree.Free;
  end;
end;

procedure TRoutineLocalsTests.AccessOfDistinguishesWrites;
var
  mTree: TSyntaxTree;
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mLookup: TFlowSignatureLookup;
  mText: string;
begin
  mTree := TPascalParser.Parse(cSource);
  mNodes := TList<TSyntaxNode>.Create;
  try
    mLookup := TFlowSignatures.FromTree(mTree.Root);
    TRoutineLocals.CollectKind(mTree.Root, TSyntaxKind.Identifier, mNodes);
    mText := '';
    for mNode in mNodes do
    begin
      if (mNode.StartPos.Line in [10, 16, 17]) and not SameText(mNode.Name, 'Inc') and
        not SameText(mNode.Name, 'IntToStr') then
      begin
        mText := mText + mNode.Name + ':' + IntToStr(Ord(TRoutineLocals.AccessOf(mNode, mLookup))) + ' ';
      end;
    end;
    // Lesen 0, Schreiben 1, beides 2 (Inc ändert sein erstes Argument).
    Assert.AreEqual('X:1 A:0 Z:2 I:0 C:1 C:0 X:0 ', mText);
    Assert.IsTrue(TRoutineLocals.HasKind(mTree.Root, TSyntaxKind.InlineVar));
    Assert.IsFalse(TRoutineLocals.HasKind(mTree.Root, TSyntaxKind.WithStatement));
  finally
    mNodes.Free;
    mTree.Free;
  end;
end;

procedure TRoutineLocalsTests.RemovesVariables;
var
  mTree: TSyntaxTree;
  mLocals: TArray<TRoutineLocal>;
  mEdits: TArray<TTextEdit>;
begin
  mTree := TPascalParser.Parse(cSource);
  try
    mLocals := TRoutineLocals.Collect(cSource, mTree, TRoutineBody.RoutineAt(mTree, Pos('X := A', cSource)));
    // Ein Name aus einer Gruppe.
    mEdits := nil;
    TRoutineLocals.RemoveVariables(mTree, mLocals[4].Decl, ['X'], mEdits);
    Assert.AreEqual(StringReplace(cSource, '  X, Y: Integer;', '  Y: Integer;', []),
      TTextChanges.Apply(cSource, mEdits));
    // Die ganze Zeile.
    mEdits := nil;
    TRoutineLocals.RemoveVariables(mTree, mLocals[6].Decl, ['Z'], mEdits);
    Assert.AreEqual(StringReplace(cSource, '  Z: Integer;'#10, '', []), TTextChanges.Apply(cSource, mEdits));
    // Alle Einträge: auch "var".
    mEdits := nil;
    TRoutineLocals.RemoveVariables(mTree, mLocals[4].Decl, ['X', 'Y', 'Z'], mEdits);
    TRoutineLocals.RemoveVariables(mTree, mLocals[6].Decl, ['X', 'Y', 'Z'], mEdits);
    Assert.AreEqual(StringReplace(cSource, 'var'#10'  X, Y: Integer;'#10'  Z: Integer;'#10, '', []),
      TTextChanges.Apply(cSource, mEdits));
  finally
    mTree.Free;
  end;
end;

procedure TRoutineLocalsTests.RemovesVariableSharingLine;
const
  cShared = 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'var X: Integer;'#10 +
    '  Y: Integer; Z: Integer;'#10'begin'#10'  Y := 1;'#10'  Z := Y;'#10'end;'#10'end.';
var
  mTree: TSyntaxTree;
  mLocals: TArray<TRoutineLocal>;
  mEdits: TArray<TTextEdit>;
begin
  // Steht "var" oder ein weiterer Eintrag auf der Zeile, fällt nur der Eintrag weg (#644).
  mTree := TPascalParser.Parse(cShared);
  try
    mLocals := TRoutineLocals.Collect(cShared, mTree, TRoutineBody.RoutineAt(mTree, Pos('Y := 1', cShared)));
    mEdits := nil;
    TRoutineLocals.RemoveVariables(mTree, mLocals[0].Decl, ['X'], mEdits);
    Assert.AreEqual(StringReplace(cShared, 'var X: Integer;', 'var ', []), TTextChanges.Apply(cShared, mEdits));
    mEdits := nil;
    TRoutineLocals.RemoveVariables(mTree, mLocals[1].Decl, ['Y'], mEdits);
    Assert.AreEqual(StringReplace(cShared, 'Y: Integer; Z', 'Z', []), TTextChanges.Apply(cShared, mEdits));
  finally
    mTree.Free;
  end;
end;

procedure TRoutineLocalsTests.DeclaresAroundLine;
const
  cNoVar = 'unit U;'#10'implementation'#10'procedure Q;'#10'begin'#10'  Liste.fo'#10'end;'#10'end.';
var
  mEdit: TTextEdit;
begin
  // Zeile 10 (X := A) liegt im Rumpf von P: hinter "Z: Integer;" (Zeile 8).
  Assert.IsTrue(TRoutineLocals.DeclareAround(cSource, 10, TSyntaxKind.VarSection, 'var', 'N: Integer;', mEdit));
  Assert.AreEqual(8, mEdit.Range.StartPos.Line);
  Assert.AreEqual(#10'  N: Integer;', mEdit.NewText);
  // Ohne var-Abschnitt und mit angefangener Eingabe in der Zeile: neuer Abschnitt vor begin.
  Assert.IsTrue(TRoutineLocals.DeclareAround(cNoVar, 4, TSyntaxKind.VarSection, 'var', 'Item: TObject;', mEdit));
  Assert.AreEqual(3, mEdit.Range.StartPos.Line);
  Assert.AreEqual('var'#10'  Item: TObject;'#10, mEdit.NewText);
  // Außerhalb eines Rumpfs keine Deklaration.
  Assert.IsFalse(TRoutineLocals.DeclareAround(cNoVar, 1, TSyntaxKind.VarSection, 'var', 'Item: TObject;', mEdit));
end;

procedure TRoutineLocalsTests.TypeOfParameterWithAttribute;
const
  cText = 'unit U;'#10'interface'#10'implementation'#10'procedure P([Ref] const A: TKunde; B: Integer);'#10 +
    'begin'#10'  Lauf;'#10'end;'#10'end.'#10;
var
  mTree: TSyntaxTree;
  mLocals: TArray<TRoutineLocal>;
begin
  mTree := TPascalParser.Parse(cText);
  try
    mLocals := TRoutineLocals.Collect(cText, mTree, TRoutineBody.RoutineAt(mTree, Pos('Lauf', cText)));
    Assert.AreEqual(2, Integer(Length(mLocals)));
    Assert.AreEqual('TKunde', mLocals[0].TypeText);
    Assert.AreEqual('Integer', mLocals[1].TypeText);
  finally
    mTree.Free;
  end;
end;

procedure TRoutineLocalsTests.PartPassedByReferenceIsWritten;
const
  cText = 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure Aendern(var A: Integer);'#10'begin'#10'end;'#10 +
    'procedure Lesen(A: Integer);'#10'begin'#10'end;'#10 +
    'procedure P;'#10'var'#10'  R: TSatz;'#10'begin'#10 +
    '  Aendern(R.N);'#10'  Lesen(R.N);'#10'  Fremd(R.N);'#10'  Inc(R.L[1].M);'#10'  Z := @R.N;'#10'  R.Lauf(1);'#10 +
    'end;'#10'end.'#10;
var
  mTree: TSyntaxTree;
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
  mLookup: TFlowSignatureLookup;
  mText, mWithout: string;
begin
  mTree := TPascalParser.Parse(cText);
  mNodes := TList<TSyntaxNode>.Create;
  try
    mLookup := TFlowSignatures.FromTree(mTree.Root);
    TRoutineLocals.CollectKind(mTree.Root, TSyntaxKind.Identifier, mNodes);
    mText := '';
    mWithout := '';
    for mNode in mNodes do
    begin
      if mNode.Name = 'R' then
      begin
        mText := mText + IntToStr(Ord(TRoutineLocals.AccessOf(mNode, mLookup))) + ' ';
        mWithout := mWithout + IntToStr(Ord(TRoutineLocals.AccessOf(mNode, nil))) + ' ';
      end;
    end;
    // Unbekannte Routinen gelten bei einem Teil als Lesen; sonst sperrte jeder Aufruf mit einem Feld den Umbau.
    Assert.AreEqual('2 0 0 2 2 0 ', mText);
    Assert.AreEqual('0 0 0 0 2 0 ', mWithout);
  finally
    mNodes.Free;
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TRoutineLocalsTests);

end.
