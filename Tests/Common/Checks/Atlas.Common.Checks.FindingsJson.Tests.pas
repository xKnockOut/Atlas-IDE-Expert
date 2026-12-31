unit Atlas.Common.Checks.FindingsJson.Tests;

// Tests für die Befunde einer Datei als JSON im Befund-Cache (#3957): Hin und zurück bleibt jedes Feld erhalten
// (Bereich, Schweregrad, Konfidenz, Korrekturen mit weiteren Dateien, weitere Stellen, Weg), die Bereiche der
// Routinen ebenso; Differences nennt die Befunde, die nur auf einer Seite stehen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFindingsJsonTests = class
  public
    [Test]
    procedure FindingKeepsAllFields;
    [Test]
    procedure FixKeepsEditsJumpAndOtherFiles;
    [Test]
    procedure EmptyListGivesEmptyList;
    [Test]
    procedure ScopesKeepRoutinesAndSections;
    [Test]
    procedure SameFindingsHaveNoDifferences;
    [Test]
    procedure DifferencesNameRuleAndLine;
    [Test]
    procedure RoundTripIsSameInOrder;
    [Test]
    procedure OtherBaseTextIsNotSame;
    [Test]
    procedure OtherOrderIsNotSameInOrder;
    [Test]
    procedure BaseTextsGoIntoTable;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Checks.FindingsJson,
  Atlas.Common.Severity.Contract;

const
  cUnit = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'end;'#13#10 +
    'end.'#13#10;

function SampleFinding: TRuleFinding;
var
  mRelated: TRuleRelated;
  mStep: TRuleStep;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := 'unused-variable';
  Result.Range := TTextRange.Create(3, 2, 3, 9);
  Result.Message := 'Variable "X" wird nicht verwendet'; // german-ok: Beispieltext eines Befunds
  Result.Severity := TRuleSeverity.Warning;
  Result.Confidence := TRuleConfidence.Medium;
  Result.Details := 'Bereich: P';
  mRelated := Default(TRuleRelated);
  mRelated.FileName := 'B.pas';
  mRelated.Range := TTextRange.Create(1, 0, 1, 4);
  mRelated.Message := 'uses';
  Result.Related := [mRelated];
  mStep := Default(TRuleStep);
  mStep.FileName := 'U.pas';
  mStep.Range := TTextRange.Create(4, 0, 4, 5);
  mStep.Kind := TRuleStepKind.Freeing;
  mStep.Message := 'frei';
  Result.Path := [mStep];
end;

/// <summary>SampleFinding mit einer Korrektur, die eine weitere Datei ändert.</summary>
function FindingWithFix(const ABaseText: string): TRuleFinding;
var
  mFix: TRuleFix;
  mOther: TRuleFileEdits;
begin
  Result := SampleFinding;
  mFix := TRuleFix.Create('Entfernen', [TTextEdit.Create(TTextRange.Create(3, 0, 4, 0), '')], True);
  mOther := Default(TRuleFileEdits);
  mOther.FileName := 'C.dproj';
  mOther.Edits := [TTextEdit.Create(TTextRange.Create(7, 1, 7, 3), 'Neu')];
  mOther.BaseText := ABaseText;
  mFix.OtherFiles := [mOther];
  Result.Fixes := [mFix];
end;

function RoundTrip(const AFindings: TArray<TRuleFinding>): TArray<TRuleFinding>;
var
  mArray, mParsed: TJSONArray;
begin
  mArray := TFindingsJson.FindingsToJson(AFindings, nil);
  try
    mParsed := TJsonRead.ParseArray(mArray.ToJSON);
    try
      Result := TFindingsJson.FindingsOf(mParsed, nil);
    finally
      mParsed.Free;
    end;
  finally
    mArray.Free;
  end;
end;

{ TFindingsJsonTests }

procedure TFindingsJsonTests.FindingKeepsAllFields;
var
  mBack: TArray<TRuleFinding>;
begin
  mBack := RoundTrip([SampleFinding]);
  Assert.AreEqual(1, Integer(Length(mBack)));
  Assert.AreEqual('unused-variable', mBack[0].RuleId);
  Assert.AreEqual(3, mBack[0].Range.StartPos.Line);
  Assert.AreEqual(9, mBack[0].Range.EndPos.Character);
  Assert.AreEqual(SampleFinding.Message, mBack[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mBack[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mBack[0].Confidence));
  Assert.AreEqual('Bereich: P', mBack[0].Details);
  Assert.AreEqual('B.pas', mBack[0].Related[0].FileName);
  Assert.AreEqual('uses', mBack[0].Related[0].Message);
  Assert.AreEqual(Ord(TRuleStepKind.Freeing), Ord(mBack[0].Path[0].Kind));
  Assert.AreEqual(4, mBack[0].Path[0].Range.StartPos.Line);
end;

procedure TFindingsJsonTests.FixKeepsEditsJumpAndOtherFiles;
var
  mFinding: TRuleFinding;
  mFix: TRuleFix;
  mOther: TRuleFileEdits;
  mBack: TArray<TRuleFinding>;
begin
  mFinding := SampleFinding;
  mFix := TRuleFix.Create('Entfernen', [TTextEdit.Create(TTextRange.Create(3, 0, 4, 0), '')], True);
  mFix.FileName := 'U.dfm';
  mFix.FileBaseText := 'object F: TF';
  mOther := Default(TRuleFileEdits);
  mOther.FileName := 'C.pas';
  mOther.Edits := [TTextEdit.Create(TTextRange.Create(7, 1, 7, 3), 'Neu')];
  mOther.BaseText := 'unit C;';
  mFix.OtherFiles := [mOther];
  mFinding.Fixes := [mFix, TRuleFix.Jump('Springen', TTextPosition.Create(5, 2)),
    TRuleFix.UnitRelations('Graph')];
  mFinding.Fixes[1].OpensSignature := True;
  mFinding.Fixes[1].Alternative := True;
  mBack := RoundTrip([mFinding]);
  Assert.AreEqual(3, Integer(Length(mBack[0].Fixes)));
  Assert.IsTrue(mBack[0].Fixes[0].Safe);
  Assert.AreEqual('U.dfm', mBack[0].Fixes[0].FileName);
  Assert.AreEqual('object F: TF', mBack[0].Fixes[0].FileBaseText);
  Assert.AreEqual(4, mBack[0].Fixes[0].Edits[0].Range.EndPos.Line);
  Assert.AreEqual('Neu', mBack[0].Fixes[0].OtherFiles[0].Edits[0].NewText);
  Assert.AreEqual('unit C;', mBack[0].Fixes[0].OtherFiles[0].BaseText);
  Assert.IsTrue(mBack[0].Fixes[1].HasJump);
  Assert.IsTrue(mBack[0].Fixes[1].OpensSignature);
  Assert.IsTrue(mBack[0].Fixes[1].Alternative);
  Assert.AreEqual(2, mBack[0].Fixes[1].JumpTo.Character);
  Assert.IsTrue(mBack[0].Fixes[2].ShowsUnitRelations);
end;

procedure TFindingsJsonTests.EmptyListGivesEmptyList;
begin
  Assert.AreEqual(0, Integer(Length(RoundTrip(nil))));
end;

procedure TFindingsJsonTests.ScopesKeepRoutinesAndSections;
var
  mScopes, mBack: TFindingScopes;
  mObject: TJSONObject;
  mLine: Integer;
begin
  mScopes := TFindingScopeReader.FromText(cUnit);
  mObject := TFindingsJson.ScopesToJson(mScopes);
  try
    mBack := TFindingsJson.ScopesOf(mObject);
  finally
    mObject.Free;
  end;
  Assert.AreEqual(mScopes.RoutineCount, mBack.RoutineCount);
  for mLine := 0 to 7 do
  begin
    Assert.AreEqual(mScopes.At(mLine), mBack.At(mLine), 'Zeile ' + IntToStr(mLine));
  end;
  Assert.AreEqual('P', mBack.At(4));
end;

procedure TFindingsJsonTests.SameFindingsHaveNoDifferences;
begin
  Assert.AreEqual(0, Integer(Length(TFindingsJson.Differences([SampleFinding], RoundTrip([SampleFinding])))));
end;

procedure TFindingsJsonTests.DifferencesNameRuleAndLine;
var
  mOther: TRuleFinding;
  mDifferences: TArray<string>;
begin
  mOther := SampleFinding;
  mOther.RuleId := 'empty-block';
  mOther.Range := TTextRange.Create(5, 0, 5, 3);
  mDifferences := TFindingsJson.Differences([SampleFinding], [mOther]);
  Assert.AreEqual(2, Integer(Length(mDifferences)));
  Assert.AreEqual('-unused-variable:4', mDifferences[0]);
  Assert.AreEqual('+empty-block:6', mDifferences[1]);
end;

procedure TFindingsJsonTests.RoundTripIsSameInOrder;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := [FindingWithFix('<Project/>'), SampleFinding];
  Assert.IsTrue(TFindingsJson.SameInOrder(mFindings, RoundTrip(mFindings)));
  Assert.IsTrue(TFindingsJson.SameInOrder(nil, nil));
end;

procedure TFindingsJsonTests.OtherBaseTextIsNotSame;
begin
  Assert.IsFalse(TFindingsJson.SameInOrder([FindingWithFix('<Project/>')], [FindingWithFix('<Project />')]));
  Assert.IsFalse(TFindingsJson.SameInOrder([SampleFinding], [SampleFinding, SampleFinding]));
end;

procedure TFindingsJsonTests.OtherOrderIsNotSameInOrder;
var
  mOther: TRuleFinding;
begin
  mOther := SampleFinding;
  mOther.Range := TTextRange.Create(5, 0, 5, 3);
  Assert.IsFalse(TFindingsJson.SameInOrder([SampleFinding, mOther], [mOther, SampleFinding]));
  // Differences zählt die Reihenfolge nicht.
  Assert.AreEqual(0, Integer(Length(TFindingsJson.Differences([SampleFinding, mOther], [mOther, SampleFinding]))));
end;

procedure TFindingsJsonTests.BaseTextsGoIntoTable;
var
  mTexts: TFindingsTexts;
  mArray, mParsed: TJSONArray;
  mBack: TArray<TRuleFinding>;
  mJson: string;
begin
  // Ganze Dateitexte (Basis einer Korrektur) stehen einmal in der Tabelle, die Befunde verweisen darauf (#3957).
  mTexts := TFindingsTexts.Create;
  try
    mArray := TFindingsJson.FindingsToJson([FindingWithFix('<Project>Basis</Project>'),
      FindingWithFix('<Project>Basis</Project>')], mTexts);
    try
      mJson := mArray.ToJSON;
    finally
      mArray.Free;
    end;
    Assert.AreEqual(0, Pos('Basis', mJson), 'Text nicht im Befund');
    Assert.AreEqual(2, Integer(Length(mTexts.Items)), 'leerer Text und Basis je einmal');
    mParsed := TJsonRead.ParseArray(mJson);
    try
      mBack := TFindingsJson.FindingsOf(mParsed, mTexts.Items);
    finally
      mParsed.Free;
    end;
  finally
    mTexts.Free;
  end;
  Assert.AreEqual('<Project>Basis</Project>', mBack[1].Fixes[0].OtherFiles[0].BaseText);
  Assert.IsTrue(TFindingsJson.SameInOrder([FindingWithFix('<Project>Basis</Project>'),
    FindingWithFix('<Project>Basis</Project>')], mBack));
end;

end.
