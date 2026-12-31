unit Editing.Internals.PropertyCases.Tests;

// Fester Fall einer Eigenschaft als Regressionstest (#2629): neue Methode neben der Eigenschaft mit TProperty.Pin,
// Namen mit Nummer, Gründe (derselbe Fall, keine Eigenschaft, unbrauchbarer Fall) und der Befehl als JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPropertyCasesTests = class
  public
    [Test]
    procedure PinsTheCaseNextToTheProperty;
    [Test]
    procedure NumbersFurtherCases;
    [Test]
    procedure RefusesTheSameCaseTwice;
    [Test]
    procedure RefusesWhereNoPropertyIs;
    [Test]
    procedure RefusesUnusableCases;
    [Test]
    procedure CommandAnswersWithEdit;
    [Test]
    procedure CommandChecksItsArguments;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Editing.Internals.PropertyCases;

const
  cBreak = #13#10;
  cUri = 'file:///C:/P/Formatter.Tests.pas';
  cCase = '''unit A;''#10''end.''';
  cTestText =
    'unit Formatter.Tests;' + cBreak +                                    // 0
    'interface' + cBreak +                                                // 1
    'uses' + cBreak +                                                     // 2
    '  DUnitX.TestFramework, Atlas.Testing.Properties;' + cBreak +        // 3
    'type' + cBreak +                                                     // 4
    '  [TestFixture]' + cBreak +                                          // 5
    '  TTestFormatter = class' + cBreak +                                 // 6
    '  public' + cBreak +                                                 // 7
    '    [Test]' + cBreak +                                               // 8
    '    procedure FormatIsIdempotent;' + cBreak +                        // 9
    '    [TestCase(''a'', ''1'')]' + cBreak +                             // 10
    '    procedure WithParameter(AValue: Integer);' + cBreak +            // 11
    '  end;' + cBreak +                                                   // 12
    'implementation' + cBreak +                                           // 13
    'procedure TTestFormatter.FormatIsIdempotent;' + cBreak +             // 14
    'begin' + cBreak +                                                    // 15
    '  TProperty.Check<string>(Gen.UnitText, 200,' + cBreak +             // 16
    '    function(const ASource: string): Boolean' + cBreak +             // 17
    '    begin' + cBreak +                                                // 18
    '      Result := True;' + cBreak +                                    // 19
    '    end);' + cBreak +                                                // 20
    'end;' + cBreak +                                                     // 21
    'procedure TTestFormatter.WithParameter(AValue: Integer);' + cBreak + // 22
    'begin' + cBreak +                                                    // 23
    'end;' + cBreak +                                                     // 24
    'initialization' + cBreak +
    '  TDUnitX.RegisterTestFixture(TTestFormatter);' + cBreak +
    'end.';
  cPropertyLine = 17;

{ TPropertyCasesTests }

/// <summary>Leser ohne Dokumente; in einer eigenen Routine, damit der Rahmen der Methodenreferenz frei wird.</summary>
function NothingToRead(): TDocumentReadText;
begin
  Result :=
    function(const AUri: string; out AText: string): Boolean
    begin
      AText := '';
      Result := False;
    end;
end;

procedure TPropertyCasesTests.PinsTheCaseNextToTheProperty;
var
  mPlan: TPropertyCasePlan;
begin
  mPlan := TPropertyCases.Plan(cTestText, cPropertyLine, 'string', cCase);
  Assert.AreEqual('', mPlan.Reason);
  Assert.AreEqual('FormatIsIdempotentPinned', mPlan.Method);
  // Deklaration mit [Test] vor dem end der Klasse, Rumpf vor initialization.
  Assert.IsTrue(Pos('    [Test]' + cBreak + '    procedure FormatIsIdempotentPinned;' + cBreak + '  end;',
    mPlan.NewText) > 0, 'Deklaration');
  Assert.IsTrue(Pos('procedure TTestFormatter.FormatIsIdempotentPinned;' + cBreak + 'begin' + cBreak +
    '  TProperty.Pin<string>(' + cCase + ');' + cBreak + '  FormatIsIdempotent;' + cBreak + 'end;' + cBreak + cBreak +
    'initialization', mPlan.NewText) > 0, 'Rumpf');
end;

procedure TPropertyCasesTests.NumbersFurtherCases;
var
  mFirst, mSecond: TPropertyCasePlan;
begin
  mFirst := TPropertyCases.Plan(cTestText, cPropertyLine, 'string', cCase);
  mSecond := TPropertyCases.Plan(mFirst.NewText, cPropertyLine, 'string', '''x''');
  Assert.AreEqual('', mSecond.Reason);
  Assert.AreEqual('FormatIsIdempotentPinned2', mSecond.Method);
  Assert.IsTrue(Pos('TProperty.Pin<string>(''x'');', mSecond.NewText) > 0);
  Assert.IsTrue(Pos('TProperty.Pin<string>(' + cCase + ');', mSecond.NewText) > 0, 'der erste Fall bleibt');
end;

procedure TPropertyCasesTests.RefusesTheSameCaseTwice;
var
  mFirst, mAgain: TPropertyCasePlan;
begin
  mFirst := TPropertyCases.Plan(cTestText, cPropertyLine, 'string', cCase);
  mAgain := TPropertyCases.Plan(mFirst.NewText, cPropertyLine, 'string', cCase);
  Assert.AreNotEqual('', mAgain.Reason);
  Assert.AreEqual('', mAgain.NewText);
  Assert.AreEqual('', mAgain.Method);
end;

procedure TPropertyCasesTests.RefusesWhereNoPropertyIs;
begin
  // Zeile der uses, Methode mit Parameter, hinter dem Ende der Unit.
  Assert.AreNotEqual('', TPropertyCases.Plan(cTestText, 3, 'string', cCase).Reason);
  Assert.AreNotEqual('', TPropertyCases.Plan(cTestText, 23, 'string', cCase).Reason);
  Assert.AreNotEqual('', TPropertyCases.Plan(cTestText, 500, 'string', cCase).Reason);
end;

procedure TPropertyCasesTests.RefusesUnusableCases;
begin
  Assert.AreNotEqual('', TPropertyCases.Plan(cTestText, cPropertyLine, '', cCase).Reason, 'Typ fehlt');
  Assert.AreNotEqual('', TPropertyCases.Plan(cTestText, cPropertyLine, 'string', '  ').Reason, 'Fall fehlt');
  Assert.AreNotEqual('', TPropertyCases.Plan(cTestText, cPropertyLine, 'string', 'a' + #10 + 'b').Reason,
    'Zeilenumbruch');
  Assert.AreNotEqual('', TPropertyCases.Plan(cTestText, cPropertyLine, 'string',
    StringOfChar('x', TPropertyCases.cMaxCaseLength + 1)).Reason, 'zu lang');
end;

procedure TPropertyCasesTests.CommandAnswersWithEdit;
var
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(cUri);
    mArguments.Add(cPropertyLine);
    mArguments.Add('string');
    mArguments.Add(cCase);
    mAnswer := TPropertyCases.Execute(mArguments,
      function(const AUri: string; out AText: string): Boolean
      begin
        AText := cTestText;
        Result := AUri = cUri;
      end);
    try
      Assert.AreEqual(cUri, mAnswer.GetValue<string>('uri'));
      Assert.AreEqual('FormatIsIdempotentPinned', mAnswer.GetValue<string>('method'));
      Assert.AreEqual('', mAnswer.GetValue<string>('reason'));
      Assert.IsTrue(mAnswer.GetValue<TJSONValue>('edit') is TJSONObject, 'WorkspaceEdit');
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TPropertyCasesTests.CommandChecksItsArguments;
var
  mArguments: TJSONArray;
  mRead: TDocumentReadText;
begin
  mRead := NothingToRead();
  Assert.WillRaise(
    procedure
    begin
      TPropertyCases.Execute(nil, mRead).Free;
    end, EJsonRpcError);
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(cUri);
    mArguments.Add(0);
    mArguments.Add('string');
    mArguments.Add(cCase);
    Assert.WillRaise(
      procedure
      begin
        TPropertyCases.Execute(mArguments, mRead).Free;
      end, EJsonRpcError);
  finally
    mArguments.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPropertyCasesTests);

end.
