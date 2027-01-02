unit Editing.Internals.Inlining.Tests;

// Tests für Einbetten (#103, Teil A): Variable einbetten (Klammern, var-Abschnitt,
// Inline-Variable, Ablehnungen nach Datenfluss und Seiteneffekten) und Methode
// einbetten (einfache Form, Hilfsvariablen, var-Parameter, Vorgabewerte,
// Mitglieder mit Empfänger, Exit als Wächter, Ablehnungen). Ein "|" im Text
// steht für die Einfügemarke.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TInlineTests = class
  public
    [Test]
    procedure InlineVariableAddsParentheses;
    [Test]
    procedure InlineVariableRemovesVarSection;
    [Test]
    procedure InlineVariableFromInlineDeclaration;
    [Test]
    procedure InlineVariableFromDeclaration;
    [Test]
    procedure InlineVariableRejectsChangedValues;
    [Test]
    procedure InlineVariableChecksSideEffects;
    [Test]
    procedure InlineVariableRejectsOtherLocals;
    [Test]
    procedure InlineSimpleFunction;
    [Test]
    procedure InlineFunctionWithDefaultParameter;
    [Test]
    procedure InlineProcedureWithHelperVariable;
    [Test]
    procedure InlineProcedureIntoVarSection;
    [Test]
    procedure InlineVarParameters;
    [Test]
    procedure InlineIntoBranchAddsBlock;
    [Test]
    procedure InlineMethodWithReceiverAndGuard;
    [Test]
    procedure InlineProcedureGuardNegates;
    [Test]
    procedure InlineMethodRejects;
    [Test]
    procedure InlineMethodChecksMeaningAtCall;
    [Test]
    procedure VariableTextsFollowLanguage;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Documents.TextChanges,
  Editing.Internals.Inlining,
  Atlas.Tests.SourceText,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Routine mit const-Parameter: Die Datenflussanalyse weiß, dass Log ihr Argument nicht ändert.</summary>
  cLogDecl = 'procedure Log(const A: Integer);'#10'begin'#10'end;'#10;

/// <summary>Text ohne "|" und die Stelle der Marke.</summary>
function Unmark(const AMarked: string; out APosition: TTextPosition): string;
var
  mStart: Integer;
begin
  mStart := Pos('|', AMarked);
  Result := StringReplace(AMarked, '|', '', []);
  APosition := TTestSource.PositionAt(Result, mStart);
end;

function Unit_(const ABody: array of string): string;
begin
  Result := TTestSource.Lines(['unit U;', '', 'interface', '', 'implementation', '']) + TTestSource.Lines(ABody) + TTestSource.Lines(['', 'end.']);
end;

/// <summary>Namensauflösung für Tests: FCount ist privates Feld von TCounter, Limit hat in AShadowTree eine
/// andere Bedeutung; alles andere ist ein globaler Name, Next, Log, Writeln, Inc und Run sind Routinen.</summary>
function FakeLookup(AShadowTree: TSyntaxTree): TInlineLookup;
begin
  Result :=
    function(ATree: TSyntaxTree; const AFileName: string; const ANames: TArray<string>;
      AOffset: Integer): TInlineMeaning
    var
      Name: string;
    begin
      Result := Default(TInlineMeaning);
      Name := ANames[High(ANames)];
      Result.Found := True;
      Result.Key := LowerCase(string.Join('.', ANames));
      if SameText(Name, 'FCount') or SameText(Name, 'FSecret') then
      begin
        Result.IsMember := True;
        Result.Container := 'TCounter';
        Result.Visibility := TInlineVisibility.Private;
        if SameText(Name, 'FSecret') then
        begin
          Result.Visibility := TInlineVisibility.StrictPrivate;
        end;
      end;
      if MatchText(Name, ['Next', 'Log', 'Writeln', 'Inc', 'Run']) then
      begin
        Result.IsRoutine := True;
      end;
      if MatchText(Name, ['Integer', 'string']) then
      begin
        Result.IsType := True;
      end;
      if SameText(Name, 'Limit') and (ATree = AShadowTree) then
      begin
        Result.Key := 'local.limit';
      end;
    end;
end;

function Options(AInline: Boolean): TInlineOptions;
begin
  Result := TInlineOptions.Default;
  Result.InlineVar := AInline;
  Result.Lookup := FakeLookup(nil);
end;

/// <summary>„Variable einbetten“ an der Marke; '-' ohne Angebot (Grund in AReason).</summary>
function Variable(const AMarked: string; out AReason: string): string; overload;
var
  mText: string;
  mPosition: TTextPosition;
  mTree: TSyntaxTree;
  mAction: TCodeAction;
begin
  mText := Unmark(AMarked, mPosition);
  TTestSource.AssertParses(mText);
  mTree := TPascalParser.Parse(mText);
  try
    if not TInlineRefactoring.InlineVariable(TInlineSource.Create('u.pas', mText, mTree), mPosition, Options(True),
      mAction, AReason) then
    begin
      Exit('-');
    end;
    Result := TTextChanges.Apply(mText, mAction.Edits);
    TTestSource.AssertParses(Result);
  finally
    mTree.Free;
  end;
end;

function Variable(const AMarked: string): string; overload;
var
  mReason: string;
begin
  Result := Variable(AMarked, mReason);
end;

/// <summary>„Methode einbetten“ an der Marke mit dem Rumpf aus derselben Datei; '-' ohne Angebot.</summary>
function Method(const AMarked: string; AInline: Boolean; out ATitle, AReason: string): string; overload;
var
  mText: string;
  mPosition: TTextPosition;
  mTree: TSyntaxTree;
  mAction: TCodeAction;
  mCall: TInlineCall;
  mRoutines: TArray<TSyntaxNode>;
  mSource: TInlineSource;
begin
  ATitle := '';
  AReason := '';
  mText := Unmark(AMarked, mPosition);
  TTestSource.AssertParses(mText);
  mTree := TPascalParser.Parse(mText);
  try
    mSource := TInlineSource.Create('u.pas', mText, mTree);
    if not TInlineRefactoring.CallAt(mTree, mText, mPosition, mCall) then
    begin
      Exit('-');
    end;
    mRoutines := TInlineRefactoring.FindRoutines(mTree, mCall.Name);
    if Length(mRoutines) <> 1 then
    begin
      Exit('-');
    end;
    if not TInlineRefactoring.InlineMethod(mSource, mPosition, TInlineCallee.Create(mSource, mRoutines[0]),
      Options(AInline), mAction, AReason) then
    begin
      Exit('-');
    end;
    ATitle := mAction.Title;
    Result := TTextChanges.Apply(mText, mAction.Edits);
    TTestSource.AssertParses(Result);
  finally
    mTree.Free;
  end;
end;

function Method(const AMarked: string; AInline: Boolean): string; overload;
var
  mTitle, mReason: string;
begin
  Result := Method(AMarked, AInline, mTitle, mReason);
end;

{ Variable einbetten }

{ TInlineTests }

procedure TInlineTests.InlineVariableAddsParentheses;
begin
  Assert.AreEqual(Unit_(['procedure P;', 'var', '  Y: Integer;', 'begin', '  Y := (1 + 2) * 3;',
    '  Writeln(1 + 2);', 'end;']),
    Variable(Unit_(['procedure P;', 'var', '  X, Y: Integer;', 'begin', '  X := 1 + 2;', '  Y := |X * 3;',
    '  Writeln(X);', 'end;'])));
end;

procedure TInlineTests.InlineVariableRemovesVarSection;
begin
  Assert.AreEqual(Unit_(['procedure P(A: Integer);', 'begin', '  Writeln(A * 2);', 'end;']),
    Variable(Unit_(['procedure P(A: Integer);', 'var', '  |X: Integer;', 'begin', '  X := A * 2;',
    '  Writeln(X);', 'end;'])));
end;

procedure TInlineTests.InlineVariableFromInlineDeclaration;
begin
  Assert.AreEqual(Unit_(['procedure P;', 'begin', '  Writeln(''a'');', '  Writeln(''a'');', 'end;']),
    Variable(Unit_(['procedure P;', 'begin', '  var |S := ''a'';', '  Writeln(S);', '  Writeln(S);', 'end;'])));
  // Deklaration ohne Startwert und eine Zuweisung.
  Assert.AreEqual(Unit_(['procedure P(A: Integer);', 'begin', '  Writeln(A);', 'end;']),
    Variable(Unit_(['procedure P(A: Integer);', 'begin', '  var S: Integer;', '  S := A;', '  Writeln(|S);',
    'end;'])));
end;

procedure TInlineTests.InlineVariableFromDeclaration;
begin
  // Feld ohne Aufruf dazwischen.
  Assert.AreEqual(Unit_(['procedure TFoo.P;', 'var', '  Y: Integer;', 'begin', '  Y := FCount + 1;', 'end;']),
    Variable(Unit_(['procedure TFoo.P;', 'var', '  Y, |X: Integer;', 'begin', '  X := FCount;',
    '  Y := X + 1;', 'end;'])));
end;

procedure TInlineTests.InlineVariableRejectsChangedValues;
var
  mReason: string;
begin
  // Zwei Zuweisungen.
  Assert.AreEqual('-', Variable(Unit_(['procedure P;', 'var', '  X: Integer;', 'begin', '  X := 1;',
    '  X := 2;', '  Writeln(|X);', 'end;']), mReason));
  Assert.Contains(mReason, 'mehrfach');
  // Lokaler Name des Ausdrucks ändert sich dazwischen.
  Assert.AreEqual('-', Variable(Unit_(['procedure P(A: Integer);', 'var', '  X: Integer;', 'begin',
    '  X := A;', '  A := 5;', '  Writeln(|X);', 'end;']), mReason));
  Assert.Contains(mReason, 'A ändert sich');
  // Feld und Aufruf dazwischen.
  Assert.AreEqual('-', Variable(Unit_(['procedure TFoo.P;', 'var', '  X: Integer;', 'begin', '  X := FCount;',
    '  Inc(FCount);', '  Writeln(|X);', 'end;']), mReason));
  // Nicht auf jedem Weg zugewiesen.
  Assert.AreEqual('-', Variable(Unit_(['procedure P(A: Boolean);', 'var', '  X: Integer;', 'begin',
    '  if A then', '    X := 1;', '  Writeln(|X);', 'end;']), mReason));
  // Feld in einer Schleife ohne die Zuweisung.
  Assert.AreEqual('-', Variable(Unit_(['procedure TFoo.P;', 'var', '  X, I: Integer;', 'begin',
    '  X := FCount;', '  for I := 1 to 3 do', '    FTotal := FTotal + |X;', 'end;']), mReason));
end;

procedure TInlineTests.InlineVariableChecksSideEffects;
var
  mReason: string;
begin
  Assert.AreEqual(Unit_(['procedure P;', 'var', '  Y: Integer;', 'begin', '  Y := Next();', 'end;']),
    Variable(Unit_(['procedure P;', 'var', '  X, Y: Integer;', 'begin', '  X := Next();', '  Y := |X;',
    'end;'])));
  // Zweimal gelesen.
  Assert.AreEqual('-', Variable(Unit_(['procedure P;', 'var', '  X: Integer;', 'begin', '  X := Next();',
    '  Writeln(X + |X);', 'end;']), mReason));
  Assert.Contains(mReason, 'mehrfach gelesen');
  // Davor wird etwas gelesen: die Reihenfolge änderte sich.
  Assert.AreEqual('-', Variable(Unit_(['procedure P(A: Integer);', 'var', '  X, Y: Integer;', 'begin',
    '  X := Next();', '  Y := A + |X;', 'end;']), mReason));
  Assert.Contains(mReason, 'Reihenfolge');
  // Routine ohne Klammern laut Namensauflösung.
  Assert.AreEqual('-', Variable(Unit_(['procedure P;', 'var', '  X: Integer;', 'begin', '  X := Next;',
    '  Writeln(|X, X);', 'end;']), mReason));
end;

procedure TInlineTests.InlineVariableRejectsOtherLocals;
var
  mReason: string;
begin
  Assert.AreEqual('-', Variable(Unit_(['procedure P(A: Integer);', 'begin', '  Writeln(|A);', 'end;']), mReason));
  Assert.AreEqual('-', Variable(Unit_(['procedure P;', 'var', '  I: Integer;', 'begin', '  for I := 1 to 2 do',
    '    Writeln(|I);', 'end;']), mReason));
  Assert.Contains(mReason, 'Laufvariable');
  Assert.AreEqual('-', Variable(Unit_(['procedure P;', 'var', '  X: Integer;', 'begin', '  X := 1;',
    '  Run(procedure begin Writeln(|X) end);', 'end;']), mReason));
  Assert.Contains(mReason, 'anonymen Methode');
  Assert.AreEqual('-', Variable(Unit_(['procedure P;', 'var', '  X: Integer;', 'begin', '  X := 1;',
    '  Inc(|X);', 'end;']), mReason));
  Assert.Contains(mReason, 'verändert');
end;

{ Methode einbetten }

procedure TInlineTests.InlineSimpleFunction;
var
  mTitle, mReason: string;
begin
  Assert.AreEqual(Unit_(['function Twice(A: Integer): Integer;', 'begin', '  Result := A * 2;', 'end;', '',
    'procedure P;', 'var', '  Y: Integer;', 'begin', '  Y := ((Y + 1) * 2) + 1;', 'end;']),
    Method(Unit_(['function Twice(A: Integer): Integer;', 'begin', '  Result := A * 2;', 'end;', '',
    'procedure P;', 'var', '  Y: Integer;', 'begin', '  Y := |Twice(Y + 1) + 1;', 'end;']), True, mTitle, mReason));
  Assert.AreEqual('Routine Twice einbetten', mTitle);
end;

procedure TInlineTests.InlineFunctionWithDefaultParameter;
begin
  Assert.AreEqual(Unit_(['function Scale(A: Integer; F: Integer = 10): Integer;', 'begin', '  Exit(A * F);',
    'end;', '', 'procedure P;', 'var', '  Y: Integer;', 'begin', '  Y := Y * 10;', 'end;']),
    Method(Unit_(['function Scale(A: Integer; F: Integer = 10): Integer;', 'begin', '  Exit(A * F);', 'end;', '',
    'procedure P;', 'var', '  Y: Integer;', 'begin', '  Y := Sca|le(Y);', 'end;']), True));
end;

procedure TInlineTests.InlineProcedureWithHelperVariable;
begin
  Assert.AreEqual(Unit_(['procedure Show(const S: string);', 'var', '  N: Integer;', 'begin',
    '  N := Length(S);', '  Writeln(S, N);', 'end;', '', 'procedure P;', 'var', '  N: Integer;', 'begin',
    '  N := 1;', '  var S: string := IntToStr(N);', '  var N2: Integer;', '  N2 := Length(S);',
    '  Writeln(S, N2);', 'end;']),
    Method(Unit_(['procedure Show(const S: string);', 'var', '  N: Integer;', 'begin', '  N := Length(S);',
    '  Writeln(S, N);', 'end;', '', 'procedure P;', 'var', '  N: Integer;', 'begin', '  N := 1;',
    '  |Show(IntToStr(N));', 'end;']), True));
end;

procedure TInlineTests.InlineProcedureIntoVarSection;
begin
  Assert.AreEqual(Unit_(['procedure Show(const S: string);', 'const', '  Prefix = ''> '';', 'var',
    '  N: Integer;', 'begin', '  N := Length(S);', '  Writeln(Prefix, S, N);', 'end;', '', 'procedure P;',
    'const', '  Prefix = 1;', '  Prefix2 = ''> '';', 'var', '  N: Integer;', '  S: string;', '  N2: Integer;',
    'begin', '  N := Prefix;', '  S := IntToStr(N);', '  N2 := Length(S);', '  Writeln(Prefix2, S, N2);',
    'end;']),
    Method(Unit_(['procedure Show(const S: string);', 'const', '  Prefix = ''> '';', 'var', '  N: Integer;',
    'begin', '  N := Length(S);', '  Writeln(Prefix, S, N);', 'end;', '', 'procedure P;', 'const',
    '  Prefix = 1;', 'var', '  N: Integer;', 'begin', '  N := Prefix;', '  |Show(IntToStr(N));', 'end;']),
    False));
end;

procedure TInlineTests.InlineVarParameters;
begin
  Assert.AreEqual(Unit_(['procedure Swap(var A, B: Integer);', 'var', '  T: Integer;', 'begin', '  T := A;',
    '  A := B;', '  B := T;', 'end;', '', 'procedure P;', 'var', '  X, Y, T: Integer;', 'begin',
    '  var T2: Integer;', '  T2 := X;', '  X := Y;', '  Y := T2;', 'end;']),
    Method(Unit_(['procedure Swap(var A, B: Integer);', 'var', '  T: Integer;', 'begin', '  T := A;',
    '  A := B;', '  B := T;', 'end;', '', 'procedure P;', 'var', '  X, Y, T: Integer;', 'begin',
    '  |Swap(X, Y);', 'end;']), True));
  // Kein einfaches var-Argument.
  Assert.AreEqual('-', Method(Unit_(['procedure Swap(var A, B: Integer);', 'begin', '  A := B;', 'end;', '',
    'procedure P;', 'begin', '  |Swap(Items[Next()], B);', 'end;']), True));
end;

procedure TInlineTests.InlineIntoBranchAddsBlock;
begin
  // Log ist hier deklariert: Sein Parameter ist const, A wird also nicht geändert.
  Assert.AreEqual(Unit_([cLogDecl, 'procedure Log2(A: Integer);', 'begin', '  Log(A);', '  Log(A);', 'end;', '',
    'procedure P(X: Integer);', 'begin', '  if X > 0 then', '  begin', '    Log(X);', '    Log(X);', '  end;',
    'end;']),
    Method(Unit_([cLogDecl, 'procedure Log2(A: Integer);', 'begin', '  Log(A);', '  Log(A);', 'end;', '',
    'procedure P(X: Integer);', 'begin', '  if X > 0 then', '  |Log2(X);', 'end;']), True));
end;

procedure TInlineTests.InlineMethodWithReceiverAndGuard;
const
  cHead: array[0..18] of string = ('type', '  TCounter = class', '  private', '    FCount: Integer;', '  public',
    '    function Add(AValue: Integer): Integer;', '    procedure Run(C: TCounter);', '  end;', '',
    'function TCounter.Add(AValue: Integer): Integer;', 'begin', '  if AValue < 0 then', '    Exit(0);',
    '  FCount := FCount + AValue;', '  Result := FCount;', 'end;', '', 'procedure TCounter.Run(C: TCounter);', 'var');
var
  mTitle, mReason: string;
begin
  Assert.AreEqual(TTestSource.Lines(['unit U;', '', 'interface', '', 'implementation', '']) + TTestSource.Lines(cHead) +
    TTestSource.Lines(['  Y: Integer;', 'begin', '  var AddResult: Integer;', '  if 5 < 0 then', '    AddResult := 0', '  else',
    '  begin', '    C.FCount := C.FCount + 5;', '    AddResult := C.FCount;', '  end;', '  Y := AddResult;', 'end;',
    '', 'end.']),
    Method(TTestSource.Lines(['unit U;', '', 'interface', '', 'implementation', '']) + TTestSource.Lines(cHead) +
    TTestSource.Lines(['  Y: Integer;', 'begin', '  Y := C.|Add(5);', 'end;', '', 'end.']), True, mTitle, mReason));
  Assert.AreEqual('Methode Add einbetten', mTitle);
  // Außerhalb der Klasse ist das private Feld nicht zugänglich.
  Assert.AreEqual('-', Method(TTestSource.Lines(['unit U;', '', 'interface', '', 'implementation', '']) +
    TTestSource.Lines(Slice(cHead, 17)) + TTestSource.Lines(['procedure P(C: TCounter);', 'var', '  Y: Integer;', 'begin',
    '  Y := C.|Add(5);', 'end;', '', 'end.']), True, mTitle, mReason));
  Assert.Contains(mReason, 'nicht sichtbar');
end;

procedure TInlineTests.InlineProcedureGuardNegates;
begin
  Assert.AreEqual(Unit_([cLogDecl, 'procedure Check(A: Integer);', 'begin', '  if A > 5 then', '    Exit;',
    '  Log(A);', 'end;', '', 'procedure P(X: Integer);', 'begin', '  if not (X > 5) then', '  begin', '    Log(X);',
    '  end;', 'end;']),
    Method(Unit_([cLogDecl, 'procedure Check(A: Integer);', 'begin', '  if A > 5 then', '    Exit;', '  Log(A);',
    'end;', '', 'procedure P(X: Integer);', 'begin', '  |Check(X);', 'end;']), True));
end;

procedure TInlineTests.InlineMethodRejects;
var
  mTitle, mReason: string;
begin
  // Rekursion.
  Assert.AreEqual('-', Method(Unit_(['procedure R(A: Integer);', 'begin', '  if A > 0 then', '    R(A - 1);',
    'end;', '', 'procedure P;', 'begin', '  |R(3);', 'end;']), True, mTitle, mReason));
  Assert.Contains(mReason, 'rekursiv');
  // Zwei Exit.
  Assert.AreEqual('-', Method(Unit_(['function F(A: Integer): Integer;', 'begin', '  if A > 0 then', '    Exit(1);',
    '  Exit(2);', 'end;', '', 'procedure P;', 'begin', '  Writeln(|F(3));', 'end;']), True, mTitle, mReason));
  Assert.Contains(mReason, 'mehrere Exit');
  // Exit in einer Schleife.
  Assert.AreEqual('-', Method(Unit_(['procedure Q(A: Integer);', 'var', '  I: Integer;', 'begin',
    '  for I := 1 to A do', '    if I > 2 then', '      Exit;', 'end;', '', 'procedure P;', 'begin', '  |Q(3);',
    'end;']), True, mTitle, mReason));
  Assert.Contains(mReason, 'Exit');
  // Konstruktor.
  Assert.AreEqual('-', Method(Unit_(['constructor TFoo.Create;', 'begin', '  FCount := 1;', 'end;', '',
    'procedure P;', 'var', '  F: TFoo;', 'begin', '  F := TFoo.|Create;', 'end;']), True, mTitle, mReason));
  // Result gelesen, bevor es gesetzt ist.
  Assert.AreEqual('-', Method(Unit_(['function G: string;', 'begin', '  Result := Result + ''a'';', 'end;', '',
    'procedure P;', 'begin', '  Writeln(|G());', 'end;']), True, mTitle, mReason));
  Assert.Contains(mReason, 'Result');
  // Result in einer Schleife gesetzt.
  Assert.AreEqual('-', Method(Unit_(['function S(A: Integer): Integer;', 'var', '  I: Integer;', 'begin',
    '  Result := 0;', '  for I := 1 to A do', '    Result := Result + I;', 'end;', '', 'procedure P;', 'begin',
    '  Writeln(|S(3));', 'end;']), True, mTitle, mReason));
  Assert.Contains(mReason, 'Schleife');
  // Aufruf davor in derselben Anweisung.
  Assert.AreEqual('-', Method(Unit_(['function H(A: Integer): Integer;', 'begin', '  Log(A);', '  Result := A;',
    'end;', '', 'procedure P;', 'begin', '  Writeln(Next() + |H(1));', 'end;']), True, mTitle, mReason));
  Assert.Contains(mReason, 'Reihenfolge');
  // strict private außerhalb der Klasse.
  Assert.AreEqual('-', Method(Unit_(['function TCounter.Get: Integer;', 'begin', '  Result := FSecret;', 'end;',
    '', 'procedure P(C: TCounter);', 'begin', '  Writeln(C.|Get + 1);', 'end;']), True, mTitle, mReason));
  Assert.Contains(mReason, 'nicht sichtbar');
end;

procedure TInlineTests.InlineMethodChecksMeaningAtCall;
var
  mCallerText, mCalleeText, mReason: string;
  mPosition: TTextPosition;
  mCaller, mCallee: TSyntaxTree;
  mOptions: TInlineOptions;
  mAction: TCodeAction;
begin
  mCalleeText := Unit_(['function Clamp(A: Integer): Integer;', 'begin', '  Result := Min(A, Limit);', 'end;']);
  mCallerText := Unmark(Unit_(['procedure P(Y: Integer);', 'begin', '  Y := |Clamp(Y);', 'end;']), mPosition);
  mCallee := TPascalParser.Parse(mCalleeText);
  mCaller := TPascalParser.Parse(mCallerText);
  try
    mOptions := TInlineOptions.Default;
    // Gleiche Bedeutung: aus der anderen Datei eingesetzt.
    mOptions.Lookup := FakeLookup(nil);
    Assert.IsTrue(TInlineRefactoring.InlineMethod(TInlineSource.Create('p.pas', mCallerText, mCaller), mPosition,
      TInlineCallee.Create(TInlineSource.Create('c.pas', mCalleeText, mCallee),
      TInlineRefactoring.FindRoutines(mCallee, 'Clamp')[0]), mOptions, mAction, mReason), mReason);
    Assert.AreEqual(Unit_(['procedure P(Y: Integer);', 'begin', '  Y := Min(Y, Limit);', 'end;']),
      TTextChanges.Apply(mCallerText, mAction.Edits));
    // Limit bedeutet am Aufruf etwas anderes.
    mOptions.Lookup := FakeLookup(mCaller);
    Assert.IsFalse(TInlineRefactoring.InlineMethod(TInlineSource.Create('p.pas', mCallerText, mCaller), mPosition,
      TInlineCallee.Create(TInlineSource.Create('c.pas', mCalleeText, mCallee),
      TInlineRefactoring.FindRoutines(mCallee, 'Clamp')[0]), mOptions, mAction, mReason));
    Assert.Contains(mReason, 'Limit');
  finally
    mCaller.Free;
    mCallee.Free;
  end;
end;

procedure TInlineTests.VariableTextsFollowLanguage;
var
  mText, mReason: string;
  mPosition: TTextPosition;
  mTree: TSyntaxTree;
  mAction: TCodeAction;
begin
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := Unmark(Unit_(['procedure P;', 'begin', '  var |S := ''a'';', '  Writeln(S);', 'end;']), mPosition);
    mTree := TPascalParser.Parse(mText);
    try
      Assert.IsTrue(TInlineRefactoring.InlineVariable(TInlineSource.Create('u.pas', mText, mTree), mPosition,
        Options(True), mAction, mReason), mReason);
    finally
      mTree.Free;
    end;
    Assert.AreEqual('-', Variable(Unit_(['procedure P;', 'begin', '  const |C = 1;', '  Writeln(C);', 'end;']),
      mReason));
  finally
    TAtlasLocale.Use(TTextLanguage.German);
  end;
  Assert.AreEqual('Inline variable S', mAction.Title);
  Assert.AreEqual('constant', mReason);
end;

initialization
  TDUnitX.RegisterTestFixture(TInlineTests);

end.
