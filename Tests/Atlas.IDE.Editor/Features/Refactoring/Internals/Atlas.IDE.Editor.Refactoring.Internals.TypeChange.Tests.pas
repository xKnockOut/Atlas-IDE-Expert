unit Atlas.IDE.Editor.Refactoring.Internals.TypeChange.Tests;

// Eingabe von „Typ ändern …“ (#2153) ohne VCL: Lesen der Antwort von prepare
// (Kandidaten, wählbar oder folgend, Stellen zum Prüfen), Prüfung des neuen
// Typs und das Argument für den Server.

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  Atlas.IDE.Editor.Refactoring.Internals.TypeChange;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TTypeChangePlanTests = class
  private
    FPlan: TAtlasTypeChangePlan;
    procedure Load(const AJson: string);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsDeclarationAndCandidates;
    [Test]
    procedure ReadsIssuesWithRule;
    [Test]
    procedure ChoosableSkipsFollowingHeaders;
    [Test]
    procedure NewTypeMustDiffer;
    [Test]
    procedure RequestJsonCarriesChosenIds;
    [Test]
    procedure MissingChoicesCountAsChosen;
    [Test]
    procedure EmptyAnswerGivesEmptyPlan;
  end;

implementation

const
  cPrepared = '{"name":"FUmsatzCent","kind":"field","oldType":"Integer","candidates":[' +
    '{"id":0,"name":"FUmsatzCent","kind":"field","uri":"file:///C:/P/Kunden.pas","line":40,"character":4,' +
    '"text":"    FUmsatzCent: Integer;","checked":true,"enabled":true},' +
    '{"id":1,"name":"UmsatzCent","kind":"property","uri":"file:///C:/P/Kunden.pas","line":57,"character":13,' +
    '"text":"property UmsatzCent: Integer read FUmsatzCent;","checked":true,"enabled":true},' +
    '{"id":2,"name":"SummeCent","kind":"result","uri":"file:///C:/P/Auswertung.pas","line":87,"character":9,' +
    '"text":"function SummeCent: Integer;","checked":true,"enabled":true,' +
    '"via":{"uri":"file:///C:/P/Auswertung.pas","line":90,"character":2,"text":"Result := K.UmsatzCent;"}},' +
    '{"id":3,"name":"SummeCent","kind":"result","uri":"file:///C:/P/Auswertung.pas","line":120,"character":9,' +
    '"text":"function TAuswertung.SummeCent: Integer;","checked":true,"enabled":false,' +
    '"reason":"Kopf derselben Routine wie function SummeCent: Integer;"}],' +
    '"issues":[{"uri":"file:///C:/P/KundeFrm.pas","line":139,"character":2,' +
    '"text":"SpinEdit.Value := Kunde.UmsatzCent;","reason":"Value ist Integer","rule":"narrowing-assignment"},' +
    '{"uri":"file:///C:/P/Export.pas","line":76,"character":2,"text":"Liste.Sort(Vergleiche)",' +
    '"reason":"TListSortCompare liefert Integer"}],"warnings":[]}';

procedure TTypeChangePlanTests.Load(const AJson: string);
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    FPlan := TAtlasTypeChangePlan.FromJson(mValue);
  finally
    mValue.Free;
  end;
end;

procedure TTypeChangePlanTests.TearDown;
begin
  FPlan := Default(TAtlasTypeChangePlan);
end;

procedure TTypeChangePlanTests.ReadsDeclarationAndCandidates;
begin
  Load(cPrepared);
  Assert.AreEqual('FUmsatzCent', FPlan.Name);
  Assert.AreEqual('field', FPlan.Kind);
  Assert.AreEqual('Integer', FPlan.OldType);
  Assert.AreEqual(4, Integer(Length(FPlan.Candidates)));
  Assert.AreEqual(1, FPlan.Candidates[1].Id);
  Assert.AreEqual('property UmsatzCent: Integer read FUmsatzCent;', FPlan.Candidates[1].Text);
  Assert.AreEqual(57, FPlan.Candidates[1].Line);
  Assert.AreEqual('file:///C:/P/Kunden.pas', FPlan.Candidates[1].Uri);
  Assert.IsFalse(FPlan.Candidates[3].Enabled);
  Assert.AreEqual('Kopf derselben Routine wie function SummeCent: Integer;', FPlan.Candidates[3].Reason);
  // Führender Leerraum der Zeile fällt weg.
  Assert.AreEqual('FUmsatzCent: Integer;', FPlan.Candidates[0].Text);
end;

procedure TTypeChangePlanTests.ReadsIssuesWithRule;
begin
  Load(cPrepared);
  Assert.AreEqual(2, Integer(Length(FPlan.Issues)));
  Assert.AreEqual('narrowing-assignment', FPlan.Issues[0].Rule);
  Assert.AreEqual('Value ist Integer', FPlan.Issues[0].Reason);
  Assert.AreEqual(139, FPlan.Issues[0].Line);
  Assert.AreEqual('', FPlan.Issues[1].Rule);
end;

procedure TTypeChangePlanTests.ChoosableSkipsFollowingHeaders;
var
  mIndexes: TArray<Integer>;
begin
  Load(cPrepared);
  mIndexes := FPlan.Choosable;
  Assert.AreEqual(3, Integer(Length(mIndexes)));
  Assert.AreEqual(2, mIndexes[2]);
end;

procedure TTypeChangePlanTests.NewTypeMustDiffer;
begin
  Load(cPrepared);
  Assert.IsTrue(FPlan.IsNewType('Int64'));
  Assert.IsTrue(FPlan.IsNewType(' TList<Integer> '));
  Assert.IsFalse(FPlan.IsNewType('integer'));
  Assert.IsFalse(FPlan.IsNewType(' Integer '));
  Assert.IsFalse(FPlan.IsNewType('   '));
end;

procedure TTypeChangePlanTests.RequestJsonCarriesChosenIds;
var
  mRequest: TJSONObject;
begin
  Load(cPrepared);
  mRequest := FPlan.RequestJson(' Int64 ', TArray<Boolean>.Create(True, False, True));
  try
    Assert.AreEqual('{"newType":"Int64","members":[0,2]}', mRequest.ToJSON);
  finally
    mRequest.Free;
  end;
end;

procedure TTypeChangePlanTests.MissingChoicesCountAsChosen;
var
  mRequest: TJSONObject;
begin
  Load(cPrepared);
  mRequest := FPlan.RequestJson('Int64', nil);
  try
    Assert.AreEqual('{"newType":"Int64","members":[0,1,2]}', mRequest.ToJSON);
  finally
    mRequest.Free;
  end;
end;

procedure TTypeChangePlanTests.EmptyAnswerGivesEmptyPlan;
begin
  FPlan := TAtlasTypeChangePlan.FromJson(nil);
  Assert.AreEqual('', FPlan.OldType);
  Assert.AreEqual(0, Integer(Length(FPlan.Choosable)));
  Assert.IsFalse(FPlan.IsNewType(''));
  Load('[1,2]');
  Assert.AreEqual(0, Integer(Length(FPlan.Candidates)));
end;

initialization
  TDUnitX.RegisterTestFixture(TTypeChangePlanTests);

end.
