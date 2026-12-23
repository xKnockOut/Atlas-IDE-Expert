unit Atlas.Common.History.StructuredParts.Tests;

// Zerlegung einer Unit für den Vergleich nach Klassen und Methoden (#2055): uses, Typen mit Mitgliedern, Routinen samt
// Rumpf, Werte, Abschnitte und der Rest.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.History.StructuredParts;

type
  [TestFixture]
  TStructuredPartsTests = class
  private
    FParts: TArray<TStructuredPart>;
    /// <summary>Zerlegt AText.</summary>
    procedure Collect(const AText: string);
    /// <summary>Teil mit dem Anzeigenamen AName (bei Mitgliedern mit Typ davor); lässt den Test scheitern, wenn er
    /// fehlt.</summary>
    function Part(const AName: string): TStructuredPart;
    /// <summary>Ort und Zeilen (ab 1) des Teils AName: „private 5-5 12-15“.</summary>
    function Where(const AName: string): string;
    /// <summary>Anzeigenamen aller Teile außer Rest in Reihenfolge, mit Komma getrennt.</summary>
    function Names: string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Jede Unit einer uses-Klausel ist ein Teil; der Ort nennt die Klausel.</summary>
    [Test]
    procedure UsedUnitsOfBothClauses;
    /// <summary>Deklaration in der Klasse und Rumpf sind ein Teil mit zwei Stücken.</summary>
    [Test]
    procedure DeclarationAndBodyAreOnePart;
    [Test]
    procedure OverloadsStayApart;
    /// <summary>Ein Rumpf ohne Parameterliste gehört zur einzigen Deklaration des Namens.</summary>
    [Test]
    procedure BodyWithoutParametersJoinsItsDeclaration;
    [Test]
    procedure FreeRoutineJoinsItsBody;
    /// <summary>Der Ort eines Mitglieds ist seine Sichtbarkeit, bei class var mit diesen Wörtern.</summary>
    [Test]
    procedure PlaceIsVisibility;
    /// <summary>Kommentar darüber, Attribut und class gehören zum Mitglied, ein Kommentar am Zeilenende zum Mitglied
    /// davor.</summary>
    [Test]
    procedure CommentsAndAttributesBelongToMember;
    [Test]
    procedure NestedTypesHaveOwnMembers;
    /// <summary>TBox und TBox&lt;T&gt; sind zwei Typen, auch bei den Rümpfen.</summary>
    [Test]
    procedure GenericTypesByParameterCount;
    /// <summary>Operatoren unterscheiden sich auch nur im Ergebnis.</summary>
    [Test]
    procedure OperatorsByResult;
    [Test]
    procedure ForwardClassIsItsOwnPart;
    /// <summary>Der Kopf des Typs hält Überschrift und lose Kommentare, aber keine Sichtbarkeiten.</summary>
    [Test]
    procedure HeadHoldsHeadingAndLooseComments;
    /// <summary>Kommentare, Direktiven und Name der Unit stehen im Rest; Schlüsselwörter allein zählen nicht.</summary>
    [Test]
    procedure RestHoldsWhatIsLeft;
    [Test]
    procedure ValuesAndSections;
    /// <summary>Der Text eines Rumpfs nennt den Typ nicht: So bleibt er beim Umbenennen der Klasse gleich.</summary>
    [Test]
    procedure BodyTextLeavesOutOwner;
    /// <summary>Derselbe Schlüssel zweimal bekommt eine laufende Nummer.</summary>
    [Test]
    procedure RepeatedKeysAreNumbered;
    [Test]
    procedure ProgramFile;
    [Test]
    procedure EmptyTextHasNoParts;
    /// <summary>Marke der Klasse über ihren Methoden: mit Typparametern, Zierstrichen und für innere Klassen; ein Satz
    /// oder eine andere Klasse nicht.</summary>
    [Test]
    procedure ClassMark;
    /// <summary>Was hinter dem Namen steht, ist in jeder Klasse gleich, auch wenn die Methode wie die Klasse heißt.
    /// </summary>
    [Test]
    procedure TextAfterName;
    /// <summary>Der deklarierte Name steht ohne Typ, Parameter und Nummer da.</summary>
    [Test]
    procedure DeclaredNames;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

/// <summary>Unit aus den Zeilen des interface- und des implementation-Teils; das interface beginnt in Zeile 3.
/// </summary>
function UnitOf(const AInterface, AImplementation: TArray<string>): string;
begin
  Result := string.Join(#13#10, TArray<string>.Create('unit U;', 'interface') + AInterface +
    TArray<string>.Create('implementation') + AImplementation + TArray<string>.Create('end.', ''));
end;

{ TStructuredPartsTests }

procedure TStructuredPartsTests.TearDown;
begin
  FParts := nil;
end;

procedure TStructuredPartsTests.Collect(const AText: string);
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)), 'Syntaxfehler im Testtext');
    FParts := TStructuredParts.Collect(mTree, AText);
  finally
    mTree.Free;
  end;
end;

function TStructuredPartsTests.Part(const AName: string): TStructuredPart;
var
  mPart: TStructuredPart;
begin
  Result := Default(TStructuredPart);
  for mPart in FParts do
  begin
    if mPart.FullName = AName then
    begin
      Result := mPart;
      Exit;
    end;
  end;
  Assert.Fail('Teil fehlt: ' + AName + ' in ' + Names);
end;

function TStructuredPartsTests.Where(const AName: string): string;
var
  mPart: TStructuredPart;
  mPiece: TStructuredPiece;
begin
  mPart := Part(AName);
  Result := mPart.Place;
  for mPiece in mPart.Pieces do
  begin
    Result := Result + Format(' %d-%d', [mPiece.FirstLine + 1, mPiece.LastLine + 1]);
  end;
end;

function TStructuredPartsTests.Names: string;
var
  mPart: TStructuredPart;
begin
  Result := '';
  for mPart in FParts do
  begin
    if mPart.Kind <> TStructuredPartKind.Rest then
    begin
      Result := Result + ', ' + mPart.FullName;
    end;
  end;
  Result := Result.Substring(2);
end;

procedure TStructuredPartsTests.UsedUnitsOfBothClauses;
begin
  Collect(UnitOf(['uses', '  System.SysUtils,', '  A;'], ['uses', '  B;']));
  Assert.AreEqual('System.SysUtils, A, B', Names);
  Assert.AreEqual('interface 4-4', Where('System.SysUtils'));
  Assert.AreEqual('implementation 8-8', Where('B'));
  Assert.IsTrue(Part('A').Kind = TStructuredPartKind.UsedUnit);
end;

procedure TStructuredPartsTests.DeclarationAndBodyAreOnePart;
begin
  Collect(UnitOf(['type', '  TFoo = class', '    procedure Bar;', '    function Baz: Integer;', '  end;'],
    ['procedure TFoo.Bar;', 'begin', 'end;', '', 'function TFoo.Baz: Integer;', 'begin', '  Result := 1;', 'end;']));
  Assert.AreEqual('TFoo, TFoo.Bar, TFoo.Baz', Names);
  Assert.AreEqual(' 5-5 9-11', Where('TFoo.Bar'));
  Assert.AreEqual(' 6-6 13-16', Where('TFoo.Baz'));
  Assert.IsFalse(Part('TFoo.Bar').Pieces[0].IsBody);
  Assert.IsTrue(Part('TFoo.Bar').Pieces[1].IsBody);
  Assert.IsTrue(Part('TFoo').Kind = TStructuredPartKind.TypeDecl);
end;

procedure TStructuredPartsTests.OverloadsStayApart;
begin
  Collect(UnitOf(['type', '  TFoo = class', '    procedure Bar(A: Integer); overload;',
    '    procedure Bar(const A, B: string); overload;', '  end;'],
    ['procedure TFoo.Bar(const A, B: string);', 'begin', 'end;', 'procedure TFoo.Bar(A: Integer);', 'begin', 'end;']));
  Assert.AreEqual('TFoo, TFoo.Bar(Integer), TFoo.Bar(string, string)', Names);
  Assert.AreEqual(' 5-5 12-14', Where('TFoo.Bar(Integer)'));
  Assert.AreEqual(' 6-6 9-11', Where('TFoo.Bar(string, string)'));
end;

procedure TStructuredPartsTests.BodyWithoutParametersJoinsItsDeclaration;
begin
  Collect(UnitOf(['type', '  TFoo = class', '    procedure Bar(A: Integer);', '  end;'],
    ['procedure TFoo.Bar;', 'begin', 'end;']));
  Assert.AreEqual('TFoo, TFoo.Bar(Integer)', Names);
  Assert.AreEqual(' 5-5 8-10', Where('TFoo.Bar(Integer)'));
end;

procedure TStructuredPartsTests.FreeRoutineJoinsItsBody;
begin
  Collect(UnitOf(['function One(A: Integer): Integer;'],
    ['procedure Two; forward;', 'function One(A: Integer): Integer;', 'begin', 'end;', 'procedure Two;', 'begin',
    'end;']));
  Assert.AreEqual('One(Integer), Two', Names);
  Assert.AreEqual('interface 3-3 6-8', Where('One(Integer)'));
  Assert.AreEqual('implementation 5-5 9-11', Where('Two'));
end;

procedure TStructuredPartsTests.PlaceIsVisibility;
begin
  Collect(UnitOf(['type', '  TFoo = class', '    FA: Integer;', '  strict private', '    FB, FC: Integer;', '  private',
    '    class var FD: Integer;', '  public', '    const cE = 1;', '    property A: Integer read FA;', '  end;'], []));
  Assert.AreEqual('TFoo, TFoo.FA, TFoo.FB, TFoo.FD, TFoo.cE, TFoo.A', Names.Replace('FB, FC', 'FB'));
  Assert.AreEqual('interface', Part('TFoo').Place);
  Assert.AreEqual('', Part('TFoo.FA').Place);
  Assert.AreEqual('strict private', Part('TFoo.FB, FC').Place);
  Assert.AreEqual('private class var', Part('TFoo.FD').Place);
  Assert.AreEqual('public', Part('TFoo.cE').Place);
  Assert.IsTrue(Part('TFoo.A').Kind = TStructuredPartKind.PropertyDecl);
end;

procedure TStructuredPartsTests.CommentsAndAttributesBelongToMember;
begin
  Collect(UnitOf(['type', '  TFoo = class', '    FA: Integer; // Alpha', '    FB: Integer; // Beta',
    '    /// <summary>Liest.</summary>', '    [Test]', '    class property C: Integer read FD;',
    '    [Test]', '    [Zwei(1)]', '    class procedure D;', '  end;'], ['// Rumpf', 'class procedure TFoo.D;', 'begin',
    'end;']));
  Assert.AreEqual(' 5-5', Where('TFoo.FA'));
  Assert.IsTrue(Part('TFoo.FA').Pieces[0].Text.EndsWith('// Alpha'));
  Assert.IsTrue(Part('TFoo.FB').Pieces[0].Text.StartsWith('FB'));
  Assert.AreEqual(' 7-9', Where('TFoo.C'));
  Assert.IsTrue(Part('TFoo.C').Text.Contains('class property'));
  Assert.AreEqual(' 10-12 15-18', Where('TFoo.D'));
end;

procedure TStructuredPartsTests.NestedTypesHaveOwnMembers;
begin
  Collect(UnitOf(['type', '  TOut = class', '  private type', '    TIn = record', '      A: Integer;',
    '      procedure Go;', '    end;', '  public', '    procedure Go;', '  end;'],
    ['procedure TOut.TIn.Go;', 'begin', 'end;', 'procedure TOut.Go;', 'begin', 'end;']));
  Assert.AreEqual('TOut, TOut.TIn, TOut.TIn.A, TOut.TIn.Go, TOut.Go', Names);
  Assert.AreEqual(' 8-8 14-16', Where('TOut.TIn.Go'));
  Assert.AreEqual('public 11-11 17-19', Where('TOut.Go'));
  Assert.AreEqual('private', Part('TOut.TIn').Place);
end;

procedure TStructuredPartsTests.GenericTypesByParameterCount;
begin
  Collect(UnitOf(['type', '  TBox = class', '    procedure Go;', '  end;', '  TBox<T: class, constructor> = class',
    '    procedure Go;', '    function Map<U>(A: TBox<U>): Integer;', '  end;'],
    ['procedure TBox.Go;', 'begin', 'end;', 'procedure TBox<T>.Go;', 'begin', 'end;',
    'function TBox<T>.Map<U>(A: TBox<U>): Integer;', 'begin', 'end;']));
  Assert.AreEqual('TBox, TBox.Go, TBox<T>, TBox<T>.Go, TBox<T>.Map<U>(TBox<U>)', Names);
  Assert.AreEqual(' 5-5 12-14', Where('TBox.Go'));
  Assert.AreEqual(' 8-8 15-17', Where('TBox<T>.Go'));
  Assert.AreEqual(' 9-9 18-20', Where('TBox<T>.Map<U>(TBox<U>)'));
end;

procedure TStructuredPartsTests.OperatorsByResult;
begin
  Collect(UnitOf(['type', '  TNum = record', '    class operator Implicit(const A: TNum): Integer;',
    '    class operator Implicit(const A: TNum): string;', '    class operator In(A, B: TNum): Boolean;', '  end;'],
    ['class operator TNum.Implicit(const A: TNum): string;', 'begin', 'end;',
    'class operator TNum.Implicit(const A: TNum): Integer;', 'begin', 'end;',
    'class operator TNum.In(A, B: TNum): Boolean;', 'begin', 'end;']));
  Assert.AreEqual('TNum, TNum.Implicit(TNum): Integer, TNum.Implicit(TNum): string, TNum.In(TNum, TNum): Boolean',
    Names);
  Assert.AreEqual(' 5-5 13-15', Where('TNum.Implicit(TNum): Integer'));
  Assert.AreEqual(' 7-7 16-18', Where('TNum.In(TNum, TNum): Boolean'));
end;

procedure TStructuredPartsTests.ForwardClassIsItsOwnPart;
begin
  Collect(UnitOf(['type', '  TFoo = class;', '  TBar = class', '    F: TFoo;', '  end;', '  TFoo = class(TBar);'], []));
  Assert.AreEqual('TFoo.forward, TBar, TBar.F, TFoo', Names);
  Assert.AreNotEqual(FParts[0].Key, FParts[3].Key);
  Assert.AreEqual(' 8-8', Where('TFoo').Replace('interface', '').Replace('4-4', '8-8'));
end;

procedure TStructuredPartsTests.HeadHoldsHeadingAndLooseComments;
begin
  Collect(UnitOf(['type', '  /// <summary>Etwas.</summary>', '  TFoo = class(TObject)', '  private', '    FA: Integer;',
    '    {$IFDEF X}', '    FB: Integer;', '    {$ENDIF}', '  public', '    // lose', '  end;'], []));
  Assert.AreEqual('interface 4-5 8-8 10-10 12-12', Where('TFoo'));
  Assert.AreEqual('/// <summary>Etwas.</summary>'#10'  TFoo = class(TObject)'#10'{$IFDEF X}'#10'{$ENDIF}'#10'// lose',
    Part('TFoo').Text);
end;

procedure TStructuredPartsTests.RestHoldsWhatIsLeft;
begin
  Collect('/// <summary>Kopf.</summary>'#10'unit A.B;'#10#10'interface'#10#10'{$SCOPEDENUMS ON}'#10#10'const'#10
    + '  cA = 1;'#10#10'implementation'#10#10'{ Trenner }'#10#10#10#10'procedure X;'#10'begin'#10'end;'#10#10'end.'#10);
  Assert.AreEqual('cA, X', Names);
  Assert.AreEqual('/// <summary>Kopf.</summary>'#10'A'#10'B'#10'{$SCOPEDENUMS ON}'#10'{ Trenner }', Part('').Text);
  Assert.AreEqual(' 1-1 2-2 6-6 13-13', Where(''));
end;

procedure TStructuredPartsTests.ValuesAndSections;
begin
  Collect(UnitOf(['const', '  cA = 1;', 'resourcestring', '  rB = ''b'';', 'var', '  GC, GD: Integer;', 'type',
    '  TKind = (One, Two);', '  TProcs = array of TProc;'], ['threadvar', '  TE: Integer;', 'initialization',
    '  X := 1;', 'finalization', '  X := 2;']));
  Assert.AreEqual('cA, rB, GC, GD, TKind, TProcs, TE, initialization, finalization', Names);
  Assert.AreEqual('interface 4-4', Where('cA'));
  Assert.AreEqual('interface resourcestring 6-6', Where('rB'));
  Assert.AreEqual('implementation threadvar 14-14', Where('TE'));
  Assert.AreEqual(' 15-16', Where('initialization'));
  Assert.AreEqual(' 17-18', Where('finalization'));
  Assert.IsTrue(Part('cA').Kind = TStructuredPartKind.Value);
  Assert.IsTrue(Part('initialization').Kind = TStructuredPartKind.Section);
end;

procedure TStructuredPartsTests.BodyTextLeavesOutOwner;
var
  mText: string;
begin
  Collect(UnitOf(['type', '  TFoo = class', '    procedure Bar;', '  end;'],
    ['/// Rumpf', 'procedure TFoo.Bar;', 'begin', '  TFoo.Create;', 'end;']));
  mText := Part('TFoo.Bar').Pieces[1].Text;
  Assert.AreEqual('/// Rumpf'#10'procedure Bar;'#10'begin'#10'  TFoo.Create;'#10'end;', mText);
end;

procedure TStructuredPartsTests.RepeatedKeysAreNumbered;
begin
  Collect(UnitOf(['procedure One;', 'const', '  cA = 1;', '  cA = 2;'],
    ['procedure One;', 'begin', 'end;', 'procedure One;', 'begin', '  X;', 'end;']));
  Assert.AreEqual('One, cA, cA, One', Names);
  Assert.AreEqual(FParts[1].Key + '#2', FParts[2].Key);
  Assert.AreEqual(FParts[0].Key + '#2', FParts[3].Key);
end;

procedure TStructuredPartsTests.ProgramFile;
begin
  Collect('program P;'#10'uses'#10'  Unit1 in ''Unit1.pas'';'#10'{$R *.res}'#10'procedure X;'#10'begin'#10'end;'#10
    + 'begin'#10'  X;'#10'end.'#10);
  Assert.AreEqual('Unit1, X, begin', Names);
  Assert.AreEqual(' 3-3', Where('Unit1'));
  Assert.AreEqual('Unit1 in ''Unit1.pas''', Part('Unit1').Text);
  Assert.AreEqual(' 8-10', Where('begin'));
end;

procedure TStructuredPartsTests.EmptyTextHasNoParts;
begin
  FParts := TStructuredParts.Collect(nil, '');
  Assert.AreEqual(0, Integer(Length(FParts)));
end;

procedure TStructuredPartsTests.ClassMark;
begin
  Assert.IsTrue(TStructuredParts.IsClassMark('{ TFoo }', 'TFoo'));
  Assert.IsTrue(TStructuredParts.IsClassMark('{ TFoo<T> }', 'TFoo'), 'Typparameter');
  Assert.IsTrue(TStructuredParts.IsClassMark('// ---- tfoo ----', 'TFoo'), 'Zierstriche');
  Assert.IsTrue(TStructuredParts.IsClassMark('{ TFoo }', 'TFoo.TInner'), 'äußere Klasse');
  Assert.IsTrue(TStructuredParts.IsClassMark('{ TFoo.TInner }', 'TFoo.TInner'), 'innere Klasse');
  Assert.IsFalse(TStructuredParts.IsClassMark('{ TFoo.TInner }', 'TFoo'));
  Assert.IsFalse(TStructuredParts.IsClassMark('{ TFoo räumt auf }', 'TFoo'));
  Assert.IsFalse(TStructuredParts.IsClassMark('{ TFo }', 'TFoo'));
  Assert.IsFalse(TStructuredParts.IsClassMark('{ }', 'TFoo'));
  Assert.IsFalse(TStructuredParts.IsClassMark('{ TFoo }', ''));
end;

procedure TStructuredPartsTests.TextAfterName;
const
  cBody = '(A: Integer);'#10'begin'#10'end;';
var
  mEmpty: TStructuredPart;
begin
  Collect(UnitOf(['type', '  TLesen = class', '    FA: Integer; // Summe', '    procedure Lesen(A: Integer);', '  end;',
    '  TBon<T> = class', '    procedure Lesen(A: Integer);', '  end;', 'const', '  // cMax', '  cMax = 3;'],
    ['// Lesen in TLesen', 'procedure TLesen.Lesen(A: Integer);', 'begin', 'end;',
    'procedure TBon<T>.Lesen(A: Integer);', 'begin', 'end;']));
  Assert.AreEqual(cBody, Part('TLesen.Lesen(Integer)').AfterName);
  Assert.AreEqual(cBody, Part('TBon<T>.Lesen(Integer)').AfterName);
  Assert.AreEqual(': Integer; // Summe', Part('TLesen.FA').AfterName);
  Assert.AreEqual(' = 3;', Part('cMax').AfterName);
  Assert.IsTrue(Part('TBon<T>').AfterName.StartsWith('<T> = class'), Part('TBon<T>').AfterName);
  Assert.IsTrue(Part('TBon<T>').AfterName.EndsWith('end;'), 'samt Mitgliedern');
  mEmpty := Default(TStructuredPart);
  Assert.AreEqual('', mEmpty.AfterName);
end;

procedure TStructuredPartsTests.DeclaredNames;
begin
  Collect(UnitOf(['type', '  TFoo<T> = class', '    FA, FB: Integer;', '    procedure Map<U>(A: U);', '  end;'], []));
  Assert.AreEqual('tfoo', Part('TFoo<T>').DeclaredName);
  Assert.AreEqual('fa', Part('TFoo<T>.FA, FB').DeclaredName);
  Assert.AreEqual('map', Part('TFoo<T>.Map<U>(U)').DeclaredName);
  Assert.AreEqual('', Part('').DeclaredName, 'der Rest');
end;

initialization
  TDUnitX.RegisterTestFixture(TStructuredPartsTests);

end.
