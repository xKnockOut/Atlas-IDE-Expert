unit Atlas.IDE.Tests.Testing.Internals.TestProfile.Tests;

// Steckbrief eines Tests (#2627): Anfrage, Antwort lesen und Marke „breit“ des Plugin-Kerns.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestProfileTests = class
  public
    [Test]
    procedure ParamsCarryFileTextPositionAndDepth;
    [Test]
    procedure AnswerListsUnitsAndMethods;
    [Test]
    procedure AnswerMapsUriToPath;
    [Test]
    procedure AnswerWithoutMethodIsNotFound;
    [Test]
    procedure LimitsMarkTheAnswerIncomplete;
    [Test]
    procedure NoLimitsIsComplete;
    [Test]
    procedure GarbageEntriesAreSkipped;
    [Test]
    procedure NonObjectAnswerIsRejected;
    [Test]
    procedure EmptyAnswerGivesNoUnits;
    [Test]
    procedure WideStartsAtTheThreshold;
    [Test]
    procedure OneUnitIsNeverWideAtDefault;
    [Test]
    procedure ShownCapsLongUnits;
    [Test]
    procedure MethodCountSumsAllUnits;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Tests.Testing.Internals.TestProfile;

const
  cAnswer =
    '{"format":1,"found":true,"test":"Demo.Tests.TFixture.RefreshKeeps","depth":3,"methods":3,' +
    '"units":[{"unit":"Demo.Core.Index","uri":"file:///src/Demo.Core.Index.pas","methods":[' +
    '{"name":"TIndex.Build","line":41,"character":10,"level":1},' +
    '{"name":"TIndex.Add","line":60,"character":12,"level":2}]},' +
    '{"unit":"Demo.Core.Rules","uri":"file:///src/Demo.Core.Rules.pas","methods":[' +
    '{"name":"Check","line":7,"character":10,"level":3}]}],"limits":[]}';

function Identity(AUri: string): string;
begin
  Result := AUri;
end;

function MakeUnits(ACount: Integer): TAtlasTestProfileAnswer;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasTestProfileAnswer);
  SetLength(Result.Units, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result.Units[mIndex].UnitName := 'Demo.Unit' + IntToStr(mIndex);
  end;
end;

{ TAtlasTestProfileTests }

procedure TAtlasTestProfileTests.ParamsCarryFileTextPositionAndDepth;
var
  mParams: TJSONObject;
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasTestProfile.Params('file:///a.pas', 'unit A;', 12, 4, 3));
  try
    mParams := mValue as TJSONObject;
    Assert.AreEqual('file:///a.pas', mParams.GetValue<string>('textDocument.uri'));
    Assert.AreEqual('unit A;', mParams.GetValue<string>('text'));
    Assert.AreEqual(12, mParams.GetValue<Integer>('position.line'));
    Assert.AreEqual(4, mParams.GetValue<Integer>('position.character'));
    Assert.AreEqual(3, mParams.GetValue<Integer>('depth'));
  finally
    mValue.Free;
  end;
end;

procedure TAtlasTestProfileTests.AnswerListsUnitsAndMethods;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsTrue(TAtlasTestProfile.FromJson(cAnswer, nil, mAnswer));
  Assert.IsTrue(mAnswer.Found);
  Assert.AreEqual('Demo.Tests.TFixture.RefreshKeeps', mAnswer.TestName);
  Assert.AreEqual(3, mAnswer.Depth);
  Assert.AreEqual(2, Integer(Length(mAnswer.Units)));
  Assert.AreEqual('Demo.Core.Index', mAnswer.Units[0].UnitName);
  Assert.AreEqual(2, Integer(Length(mAnswer.Units[0].Methods)));
  Assert.AreEqual('TIndex.Add', mAnswer.Units[0].Methods[1].Name);
  Assert.AreEqual(60, mAnswer.Units[0].Methods[1].Line);
  Assert.AreEqual(12, mAnswer.Units[0].Methods[1].Character);
  Assert.AreEqual(2, mAnswer.Units[0].Methods[1].Level);
  Assert.AreEqual('Check', mAnswer.Units[1].Methods[0].Name);
  Assert.AreEqual(3, mAnswer.Units[1].Methods[0].Level);
end;

procedure TAtlasTestProfileTests.AnswerMapsUriToPath;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsTrue(TAtlasTestProfile.FromJson(cAnswer,
    function(AUri: string): string
    begin
      Result := StringReplace(AUri, 'file://', 'C:', []);
    end, mAnswer));
  Assert.AreEqual('C:/src/Demo.Core.Index.pas', mAnswer.Units[0].FileName);
  Assert.IsTrue(TAtlasTestProfile.FromJson(cAnswer, nil, mAnswer));
  Assert.AreEqual('file:///src/Demo.Core.Index.pas', mAnswer.Units[0].FileName, 'ohne Umsetzung bleibt die URI');
end;

procedure TAtlasTestProfileTests.AnswerWithoutMethodIsNotFound;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsTrue(TAtlasTestProfile.FromJson('{"format":1,"found":false,"units":[],"limits":[]}', nil, mAnswer));
  Assert.IsFalse(mAnswer.Found);
  Assert.AreEqual(0, Integer(Length(mAnswer.Units)));
end;

procedure TAtlasTestProfileTests.LimitsMarkTheAnswerIncomplete;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsTrue(TAtlasTestProfile.FromJson('{"found":true,"units":[],"limits":["count"]}', nil, mAnswer));
  Assert.IsTrue(mAnswer.Incomplete);
end;

procedure TAtlasTestProfileTests.NoLimitsIsComplete;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsTrue(TAtlasTestProfile.FromJson(cAnswer, nil, mAnswer));
  Assert.IsFalse(mAnswer.Incomplete);
end;

procedure TAtlasTestProfileTests.GarbageEntriesAreSkipped;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsTrue(TAtlasTestProfile.FromJson('{"found":true,"units":[1,"x",{"unit":"A","uri":"u","methods":[7,' +
    '{"name":"M"}]}]}', nil, mAnswer));
  Assert.AreEqual(1, Integer(Length(mAnswer.Units)));
  Assert.AreEqual(1, Integer(Length(mAnswer.Units[0].Methods)));
  Assert.AreEqual('M', mAnswer.Units[0].Methods[0].Name);
  Assert.AreEqual(1, mAnswer.Units[0].Methods[0].Level, 'ohne level gilt die erste Ebene');
end;

procedure TAtlasTestProfileTests.NonObjectAnswerIsRejected;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsFalse(TAtlasTestProfile.FromJson('[1,2]', nil, mAnswer));
  Assert.IsFalse(TAtlasTestProfile.FromJson('', nil, mAnswer));
  Assert.IsFalse(TAtlasTestProfile.FromJson('kein json', nil, mAnswer));
  Assert.IsFalse(mAnswer.Found);
end;

procedure TAtlasTestProfileTests.EmptyAnswerGivesNoUnits;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsTrue(TAtlasTestProfile.FromJson('{}', Identity, mAnswer));
  Assert.IsFalse(mAnswer.Found);
  Assert.AreEqual(0, Integer(Length(mAnswer.Units)));
  Assert.AreEqual(0, mAnswer.MethodCount);
end;

procedure TAtlasTestProfileTests.WideStartsAtTheThreshold;
begin
  Assert.IsFalse(TAtlasTestProfile.IsWide(MakeUnits(7), 8), '7 Units sind noch schmal');
  Assert.IsTrue(TAtlasTestProfile.IsWide(MakeUnits(8), 8), 'ab der Schwelle breit');
  Assert.IsTrue(TAtlasTestProfile.IsWide(MakeUnits(9), 8));
  Assert.IsTrue(TAtlasTestProfile.IsWide(MakeUnits(2), 2), 'die Schwelle ist einstellbar');
end;

procedure TAtlasTestProfileTests.OneUnitIsNeverWideAtDefault;
begin
  Assert.IsFalse(TAtlasTestProfile.IsWide(MakeUnits(1), 8));
  Assert.IsFalse(TAtlasTestProfile.IsWide(MakeUnits(0), 1), 'ohne Units ist ein Test nie breit');
end;

procedure TAtlasTestProfileTests.ShownCapsLongUnits;
var
  mUnit: TAtlasTestProfileUnit;
begin
  mUnit := Default(TAtlasTestProfileUnit);
  SetLength(mUnit.Methods, 3);
  Assert.AreEqual(3, TAtlasTestProfile.Shown(mUnit));
  SetLength(mUnit.Methods, TAtlasTestProfile.cMethodsPerUnit + 40);
  Assert.AreEqual(Integer(TAtlasTestProfile.cMethodsPerUnit), TAtlasTestProfile.Shown(mUnit));
end;

procedure TAtlasTestProfileTests.MethodCountSumsAllUnits;
var
  mAnswer: TAtlasTestProfileAnswer;
begin
  Assert.IsTrue(TAtlasTestProfile.FromJson(cAnswer, nil, mAnswer));
  Assert.AreEqual(3, mAnswer.MethodCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestProfileTests);

end.
