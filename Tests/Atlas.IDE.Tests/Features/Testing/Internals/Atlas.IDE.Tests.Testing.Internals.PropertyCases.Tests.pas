unit Atlas.IDE.Tests.Testing.Internals.PropertyCases.Tests;

// Verkleinerte Fälle von Eigenschaftsprüfungen (#2629): Meldung lesen (Marke, Felder, Typ mit Klammern, Fälle mit
// Leerzeichen und Anführung), schon festgehaltene Fälle, Anfrage und Antwort der Übernahme.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasPropertyCasesTests = class
  public
    [Test]
    procedure ReadsTheLineOfTheMessage;
    [Test]
    procedure KeepsTypeAndCaseAsWritten;
    [Test]
    procedure TakesTheLastMarkerLine;
    [Test]
    procedure IgnoresMessagesWithoutAUsableLine;
    [Test]
    procedure PinnedCasesAreNotNew;
    [Test]
    procedure FindsTheFirstNewFailure;
    [Test]
    procedure BuildsTheRequest;
    [Test]
    procedure ParsesTheAnswer;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.PropertyCases;

const
  cLine = '##atlas-property seed=81723 runs=37 shrinks=112 pinned=0 type=string case=''unit A; (*{*) end.''';
  cMessage = 'Eigenschaft verletzt nach 37 Läufen'#10'  x'#10 + cLine;

function Failure(const AMessage: string): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.Outcome := TTestOutcome.Failed;
  Result.Message := AMessage;
end;

procedure TAtlasPropertyCasesTests.ReadsTheLineOfTheMessage;
var
  mCase: TAtlasPropertyCase;
begin
  Assert.IsTrue(TAtlasPropertyCases.Find(cMessage, mCase));
  Assert.AreEqual('81723', IntToStr(mCase.Seed));
  Assert.AreEqual(37, mCase.Runs);
  Assert.AreEqual(112, mCase.Shrinks);
  Assert.IsFalse(mCase.Pinned);
  Assert.AreEqual('string', mCase.TypeName);
  Assert.AreEqual('''unit A; (*{*) end.''', mCase.CaseText);
end;

procedure TAtlasPropertyCasesTests.KeepsTypeAndCaseAsWritten;
var
  mCase: TAtlasPropertyCase;
begin
  // Der Typ darf Klammern haben, der Fall Leerzeichen, „case=“ und Zeilenumbruch als Pascal-Ausdruck.
  Assert.IsTrue(TAtlasPropertyCases.Find('##atlas-property seed=1 runs=2 shrinks=3 pinned=1 type=TArray<Integer> ' +
    'case=[1, 2, 3]'#13#10, mCase));
  Assert.AreEqual('TArray<Integer>', mCase.TypeName);
  Assert.AreEqual('[1, 2, 3]', mCase.CaseText);
  Assert.IsTrue(mCase.Pinned);
  Assert.IsTrue(TAtlasPropertyCases.Find('##atlas-property seed=-5 runs=1 shrinks=0 pinned=0 type=string ' +
    'case=''a'#39#39' case=''x''#10''b''', mCase));
  Assert.AreEqual('-5', IntToStr(mCase.Seed));
  Assert.AreEqual('''a'''' case=''x''#10''b''', mCase.CaseText);
end;

procedure TAtlasPropertyCasesTests.TakesTheLastMarkerLine;
var
  mCase: TAtlasPropertyCase;
begin
  Assert.IsTrue(TAtlasPropertyCases.Find('##atlas-property seed=1 runs=1 shrinks=0 pinned=0 type=Integer case=1'#10 +
    '  ##atlas-property seed=2 runs=1 shrinks=0 pinned=0 type=Integer case=2', mCase));
  Assert.AreEqual('2', mCase.CaseText);
end;

procedure TAtlasPropertyCasesTests.IgnoresMessagesWithoutAUsableLine;
var
  mCase: TAtlasPropertyCase;
begin
  Assert.IsFalse(TAtlasPropertyCases.Find('', mCase));
  Assert.IsFalse(TAtlasPropertyCases.Find('Fehler: x', mCase));
  Assert.IsFalse(TAtlasPropertyCases.Find('##atlas-property seed=1', mCase), 'ohne Typ und Fall');
  Assert.IsFalse(TAtlasPropertyCases.Find('##atlas-property seed=x runs=1 shrinks=0 pinned=0 type=T case=1', mCase),
    'Zahl kaputt');
  Assert.IsFalse(TAtlasPropertyCases.Find('##atlas-property seed=1 runs=1 shrinks=0 type=T case=1', mCase),
    'Feld fehlt');
  Assert.IsFalse(TAtlasPropertyCases.Find('##atlas-property seed=1 runs=1 shrinks=0 pinned=0 type=T case=', mCase),
    'Fall leer');
  Assert.IsFalse(TAtlasPropertyCases.Find('##atlas-propertyseed=1 type=T case=1', mCase), 'Marke ohne Leerzeichen');
end;

procedure TAtlasPropertyCasesTests.PinnedCasesAreNotNew;
var
  mCase: TAtlasPropertyCase;
begin
  Assert.IsFalse(TAtlasPropertyCases.FindIn(
    TArray<TTestCaseResult>.Create(Failure('##atlas-property seed=1 runs=1 shrinks=0 pinned=1 type=T case=1')), mCase));
  Assert.AreEqual('', mCase.CaseText);
end;

procedure TAtlasPropertyCasesTests.FindsTheFirstNewFailure;
var
  mPassed: TTestCaseResult;
  mCase: TAtlasPropertyCase;
begin
  mPassed := Failure(cMessage);
  mPassed.Outcome := TTestOutcome.Passed;
  Assert.IsTrue(TAtlasPropertyCases.FindIn(TArray<TTestCaseResult>.Create(mPassed, Failure('anderer Fehler'),
    Failure(cMessage)), mCase));
  Assert.AreEqual('string', mCase.TypeName);
  Assert.IsFalse(TAtlasPropertyCases.FindIn(TArray<TTestCaseResult>.Create(mPassed, Failure('anderer Fehler')), mCase));
  Assert.IsFalse(TAtlasPropertyCases.FindIn(nil, mCase));
end;

procedure TAtlasPropertyCasesTests.BuildsTheRequest;
var
  mCase: TAtlasPropertyCase;
  mArguments: TJSONValue;
begin
  Assert.IsTrue(TAtlasPropertyCases.Find(cMessage, mCase));
  mArguments := TJSONObject.ParseJSONValue(TAtlasPropertyCases.ApplyJson('file:///C:/P/F.Tests.pas', 41, mCase));
  try
    Assert.IsTrue(mArguments is TJSONArray);
    Assert.AreEqual(4, TJSONArray(mArguments).Count);
    Assert.AreEqual('file:///C:/P/F.Tests.pas', TJSONArray(mArguments).Items[0].Value);
    Assert.AreEqual(41, TJSONNumber(TJSONArray(mArguments).Items[1]).AsInt);
    Assert.AreEqual('string', TJSONArray(mArguments).Items[2].Value);
    Assert.AreEqual('''unit A; (*{*) end.''', TJSONArray(mArguments).Items[3].Value);
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasPropertyCasesTests.ParsesTheAnswer;
var
  mApplied: TAtlasPropertyApplied;
begin
  Assert.IsTrue(TAtlasPropertyCases.ParseApplied('{"uri":"file:///C:/P/F.pas","method":"FormatPinned",' +
    '"edit":{"changes":{}},"reason":""}', mApplied));
  Assert.AreEqual('file:///C:/P/F.pas', mApplied.Uri);
  Assert.AreEqual('FormatPinned', mApplied.Method);
  Assert.AreEqual('{"changes":{}}', mApplied.EditJson);
  Assert.IsTrue(TAtlasPropertyCases.ParseApplied('{"uri":"u","method":"","edit":null,"reason":"zu lang"}', mApplied));
  Assert.AreEqual('', mApplied.EditJson);
  Assert.AreEqual('zu lang', mApplied.Reason);
  Assert.IsFalse(TAtlasPropertyCases.ParseApplied('kein JSON', mApplied));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPropertyCasesTests);

end.
