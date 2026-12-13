unit Editing.Inlining.Method.Parts.Tests;

// Die Teile von „Methode einbetten“ (#3096): Arbeitsstand (State), Prüfungen (Checks), Namen (Names),
// Argumente (Arguments) und Umformung (Rewrite) einzeln. Das Zusammenspiel prüft Editing.Inlining.Method.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Inlining.Method.Rewrite;

type
  /// <summary>Zugriff auf die geschützten Schritte der Umformung.</summary>
  TRewriteAccess = class(TMethodInlinerRewrite);

  [TestFixture]
  TMethodInlinerPartsTests = class
  strict private
    FText: string;
    FTree: TSyntaxTree;
    FInliner: TRewriteAccess;
    function Prepare(const ALines: array of string; const AName: string; ALine: Integer): string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ChecksAcceptSimpleCall;
    [Test]
    procedure NamesCollectCallerNames;
    [Test]
    procedure ArgumentsSubstituteParameter;
    [Test]
    procedure RewriteReplacesCall;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Documents.TextChanges,
  Editing.Inlining.Types,
  Editing.Inlining.Syntax,
  Editing.Inlining.Method.State,
  Editing.Inlining.Method.Checks,
  Editing.Inlining.Method.Names,
  Editing.Inlining.Method.Arguments;

type
  TNamesAccess = class(TMethodInlinerNames);
  TArgumentsAccess = class(TMethodInlinerArguments);

const
  cCallee: array[0..3] of string = ('function Twice(A: Integer): Integer;', 'begin', '  Result := A * 2;', 'end;');

/// <summary>Zeilen mit #10 dahinter, eingerahmt von einer leeren Unit.</summary>
function UnitOf(const ALines: array of string): string;
var
  mIndex: Integer;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10;
  for mIndex := 0 to High(ALines) do
  begin
    Result := Result + ALines[mIndex] + #10;
  end;
  Result := Result + 'end.'#10;
end;

/// <summary>Aufrufer P mit dem Aufruf ACall hinter der Methode Twice.</summary>
function CallerLines(const ACall: string): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(cCallee));
  for mIndex := 0 to High(cCallee) do
  begin
    Result[mIndex] := cCallee[mIndex];
  end;
  Result := Result + TArray<string>.Create('procedure P(Y: Integer);', 'begin', ACall, 'end;');
end;

{ TMethodInlinerPartsTests }

function TMethodInlinerPartsTests.Prepare(const ALines: array of string; const AName: string;
  ALine: Integer): string;
var
  mSource: TInlineSource;
  mChecks: TMethodInlinerChecks;
  mLine: string;
begin
  FText := UnitOf(ALines);
  FTree := TPascalParser.Parse(FText);
  mSource := TInlineSource.Create('u.pas', FText, FTree);
  FInliner := TRewriteAccess.Create(mSource, TInlineCallee.Create(mSource,
    TInlineSyntax.FindRoutines(FTree, AName)[0]), TInlineOptions.Default);
  mChecks := FInliner;
  mLine := FText.Split([#10])[ALine];
  Result := mChecks.StartIssue(TTextPosition.Create(ALine, Pos(AName, mLine)));
  if Result = '' then
  begin
    Result := mChecks.CalleeIssue;
  end;
  if Result = '' then
  begin
    Result := mChecks.CallerIssue;
  end;
  if Result = '' then
  begin
    Result := mChecks.ParametersIssue;
  end;
  if Result = '' then
  begin
    Result := mChecks.FlowIssue;
  end;
  if Result = '' then
  begin
    Result := mChecks.ExitIssue;
  end;
end;

procedure TMethodInlinerPartsTests.TearDown;
begin
  FreeAndNil(FInliner);
  FreeAndNil(FTree);
  FText := '';
end;

procedure TMethodInlinerPartsTests.ChecksAcceptSimpleCall;
begin
  Assert.AreEqual('', Prepare(CallerLines('  Y := Twice(Y) + 1;'), 'Twice', 9));
  Assert.AreEqual(1, Integer(Length(FInliner.Parameters)));
end;

procedure TMethodInlinerPartsTests.NamesCollectCallerNames;
var
  mState: TMethodInlinerState;
begin
  Assert.AreEqual('', Prepare(CallerLines('  Y := Twice(Y) + 1;'), 'Twice', 9));
  TNamesAccess(FInliner).CollectTaken;
  Assert.IsTrue(FInliner.Taken.ContainsKey('y'));
  mState := FInliner;
  Assert.AreEqual('Y2', mState.Unique('Y'));
end;

procedure TMethodInlinerPartsTests.ArgumentsSubstituteParameter;
begin
  Assert.AreEqual('', Prepare(CallerLines('  Y := Twice(Y) + 1;'), 'Twice', 9));
  TNamesAccess(FInliner).CollectTaken;
  Assert.AreEqual('', TArgumentsAccess(FInliner).ArgumentsIssue);
  Assert.IsTrue(FInliner.Replacements.Count > 0);
end;

procedure TMethodInlinerPartsTests.RewriteReplacesCall;
begin
  Assert.AreEqual('', Prepare(CallerLines('  Y := Twice(Y) + 1;'), 'Twice', 9));
  Assert.AreEqual('', FInliner.RewriteIssue);
  Assert.AreEqual(UnitOf(CallerLines('  Y := (Y * 2) + 1;')), TTextChanges.Apply(FText, FInliner.Edits));
end;

initialization
  TDUnitX.RegisterTestFixture(TMethodInlinerPartsTests);

end.
