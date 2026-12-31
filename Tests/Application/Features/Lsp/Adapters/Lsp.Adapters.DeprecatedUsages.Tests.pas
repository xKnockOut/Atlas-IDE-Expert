unit Lsp.Adapters.DeprecatedUsages.Tests;

// Befehl atlas.server.deprecatedUsages (#568): Verwendungen veralteter Symbole je Symbol gruppiert, Ersatz nur bei
// eindeutigem Ersatz, Compilermeldungen W1000/W1001 als zweite Quelle, Fehler ohne Argumente.

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Findings.Contract,
  Lsp.Contract.Baseline;

type
  [TestFixture]
  TLspDeprecatedUsagesTests = class
  private
    FFiles: TArray<string>;
    FChecks: TArray<TLspBaselineCheck>;
    procedure Add(const AFileName, AText: string; const AFindings: TArray<TRuleFinding>);
    function Run(const AArguments: string): TJSONObject;
    function CheckFile(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ThreeUsagesWithReplacementAreOneReplaceableGroup;
    [Test]
    procedure SymbolWithoutReplacementIsNotReplaceable;
    [Test]
    procedure DifferentReplacementsAreNotReplaceable;
    [Test]
    procedure OtherRulesAndWarningKindsAreIgnored;
    [Test]
    procedure TwoKindsAtOneRangeCountOnce;
    [Test]
    procedure BuildMessageWithoutIndexUsageIsListedOnly;
    [Test]
    procedure BuildMessageAtIndexUsageIsNotCountedTwice;
    [Test]
    procedure GroupsAreSortedByCountThenName;
    [Test]
    procedure UnreadableFilesAreCounted;
    [Test]
    procedure EditsOfOneFileFormOneEntry;
    [Test]
    procedure NoArgumentsIsInvalidParams;
    [Test]
    procedure NoFilesIsInvalidParams;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Adapters.DeprecatedUsages;

const
  cFileA = 'C:\P\A.pas';
  cFileB = 'C:\P\B.pas';
  cRule = 'deprecated-symbol';
  cCode = 'W1000';

function Finding(const ARule, ACode: string; ALine, AFrom, ATo: Integer; const AReplacement: string): TRuleFinding;
var
  mRange: TTextRange;
begin
  mRange := TTextRange.Create(ALine, AFrom, ALine, ATo);
  Result := Default(TRuleFinding);
  Result.RuleId := ARule;
  Result.Range := mRange;
  Result.Message := 'Symbol is deprecated (like ' + ACode + ').';
  if AReplacement <> '' then
  begin
    Result.Fixes := [TRuleFix.Create('Replace with ' + AReplacement, [TTextEdit.Create(mRange, AReplacement)])];
  end;
end;

procedure TLspDeprecatedUsagesTests.Add(const AFileName, AText: string; const AFindings: TArray<TRuleFinding>);
var
  mCheck: TLspBaselineCheck;
begin
  mCheck := Default(TLspBaselineCheck);
  mCheck.RelativePath := ExtractFileName(AFileName);
  mCheck.Text := AText;
  mCheck.Findings := AFindings;
  FFiles := FFiles + [AFileName];
  FChecks := FChecks + [mCheck];
end;

function TLspDeprecatedUsagesTests.CheckFile(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;
var
  mIndex: Integer;
begin
  ACheck := Default(TLspBaselineCheck);
  Result := False;
  for mIndex := 0 to High(FFiles) do
  begin
    if SameText(FFiles[mIndex], AFileName) then
    begin
      ACheck := FChecks[mIndex];
      Result := True;
    end;
  end;
end;

function TLspDeprecatedUsagesTests.Run(const AArguments: string): TJSONObject;
var
  mCommand: TLspDeprecatedUsages;
  mArguments: TJSONArray;
begin
  mCommand := TLspDeprecatedUsages.Create(CheckFile);
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := mCommand.Execute(mArguments) as TJSONObject;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.TearDown;
begin
  FFiles := nil;
  FChecks := nil;
end;

procedure TLspDeprecatedUsagesTests.ThreeUsagesWithReplacementAreOneReplaceableGroup;
var
  mAnswer: TJSONObject;
  mGroup: TJSONObject;
  mChanges: TJSONObject;
begin
  Add(cFileA, 'OldCall;'#13#10'OldCall;'#13#10'x := OldCall;',
    [Finding(cRule, cCode, 0, 0, 7, 'NewCall'), Finding(cRule, cCode, 1, 0, 7, 'NewCall'),
     Finding(cRule, cCode, 2, 5, 12, 'NewCall')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas"]}]');
  try
    Assert.AreEqual(1, Integer((mAnswer.GetValue('groups') as TJSONArray).Count));
    mGroup := (mAnswer.GetValue('groups') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('OldCall', mGroup.GetValue<string>('symbol'));
    Assert.AreEqual('NewCall', mGroup.GetValue<string>('replacement'));
    Assert.AreEqual(3, mGroup.GetValue<Integer>('count'));
    Assert.IsTrue(mGroup.GetValue<Boolean>('replaceable'));
    mChanges := (mGroup.GetValue('edit') as TJSONObject).GetValue('changes') as TJSONObject;
    Assert.AreEqual(1, Integer(mChanges.Count));
    Assert.AreEqual(3, Integer((mChanges.Pairs[0].JsonValue as TJSONArray).Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.SymbolWithoutReplacementIsNotReplaceable;
var
  mAnswer: TJSONObject;
  mGroup: TJSONObject;
begin
  Add(cFileA, 'OldCall;', [Finding(cRule, cCode, 0, 0, 7, '')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas"]}]');
  try
    mGroup := (mAnswer.GetValue('groups') as TJSONArray).Items[0] as TJSONObject;
    Assert.IsFalse(mGroup.GetValue<Boolean>('replaceable'));
    Assert.IsNull(mGroup.GetValue('edit'));
    Assert.AreEqual('', mGroup.GetValue<string>('replacement'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.DifferentReplacementsAreNotReplaceable;
var
  mAnswer: TJSONObject;
  mGroup: TJSONObject;
begin
  Add(cFileA, 'OldCall; OldCall;',
    [Finding(cRule, cCode, 0, 0, 7, 'NewA'), Finding(cRule, cCode, 0, 9, 16, 'NewB')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas"]}]');
  try
    mGroup := (mAnswer.GetValue('groups') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual(2, mGroup.GetValue<Integer>('count'));
    Assert.IsFalse(mGroup.GetValue<Boolean>('replaceable'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.OtherRulesAndWarningKindsAreIgnored;
var
  mAnswer: TJSONObject;
begin
  Add(cFileA, 'OldCall; OldCall; OldCall;',
    [Finding('unused-uses', cCode, 0, 0, 7, ''), Finding(cRule, 'W1002', 0, 9, 16, ''),
     Finding(cRule, 'W1003', 0, 18, 25, '')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas"]}]');
  try
    Assert.AreEqual(0, Integer((mAnswer.GetValue('groups') as TJSONArray).Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.TwoKindsAtOneRangeCountOnce;
var
  mAnswer: TJSONObject;
begin
  Add(cFileA, 'OldCall;', [Finding(cRule, cCode, 0, 0, 7, ''), Finding(cRule, 'W1001', 0, 0, 7, '')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas"]}]');
  try
    Assert.AreEqual(1, Integer((mAnswer.GetValue('groups') as TJSONArray).Count));
    Assert.AreEqual(1, ((mAnswer.GetValue('groups') as TJSONArray).Items[0] as TJSONObject).GetValue<Integer>('count'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.BuildMessageWithoutIndexUsageIsListedOnly;
var
  mAnswer: TJSONObject;
  mGroup: TJSONObject;
begin
  Add(cFileA, 'line one'#13#10'OldCall;', nil);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas"], "messages": [{"code": "W1000", "file": "C:\\P\\A.pas", ' +
    '"line": 2, "column": 1, "message": "Symbol ''OldCall'' ist veraltet"}]}]');
  try
    mGroup := (mAnswer.GetValue('groups') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('OldCall', mGroup.GetValue<string>('symbol'));
    Assert.AreEqual(1, mGroup.GetValue<Integer>('count'));
    Assert.IsFalse(mGroup.GetValue<Boolean>('replaceable'));
    Assert.AreEqual('build',
      (((mGroup.GetValue('usages') as TJSONArray).Items[0]) as TJSONObject).GetValue<string>('source'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.BuildMessageAtIndexUsageIsNotCountedTwice;
var
  mAnswer: TJSONObject;
  mGroup: TJSONObject;
begin
  Add(cFileA, 'OldCall;', [Finding(cRule, cCode, 0, 0, 7, 'NewCall')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas"], "messages": [{"code": "W1000", "file": "c:\\p\\a.pas", ' +
    '"line": 1, "column": 1, "message": "Symbol ''OldCall'' ist veraltet"}]}]');
  try
    mGroup := (mAnswer.GetValue('groups') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual(1, mGroup.GetValue<Integer>('count'));
    Assert.IsTrue(mGroup.GetValue<Boolean>('replaceable'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.GroupsAreSortedByCountThenName;
var
  mAnswer: TJSONObject;
  mGroups: TJSONArray;
begin
  Add(cFileA, 'Bb; Aa; Cc; Cc;',
    [Finding(cRule, cCode, 0, 0, 2, ''), Finding(cRule, cCode, 0, 4, 6, ''), Finding(cRule, cCode, 0, 8, 10, ''),
     Finding(cRule, cCode, 0, 12, 14, '')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas"]}]');
  try
    mGroups := mAnswer.GetValue('groups') as TJSONArray;
    Assert.AreEqual('Cc', (mGroups.Items[0] as TJSONObject).GetValue<string>('symbol'));
    Assert.AreEqual('Aa', (mGroups.Items[1] as TJSONObject).GetValue<string>('symbol'));
    Assert.AreEqual('Bb', (mGroups.Items[2] as TJSONObject).GetValue<string>('symbol'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.UnreadableFilesAreCounted;
var
  mAnswer: TJSONObject;
begin
  Add(cFileA, 'OldCall;', [Finding(cRule, cCode, 0, 0, 7, '')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas", "C:\\P\\Missing.pas"]}]');
  try
    Assert.AreEqual(1, mAnswer.GetValue<Integer>('skipped'));
    Assert.AreEqual(1, mAnswer.GetValue<Integer>('files'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.EditsOfOneFileFormOneEntry;
var
  mAnswer: TJSONObject;
  mChanges: TJSONObject;
begin
  Add(cFileA, 'OldCall;', [Finding(cRule, cCode, 0, 0, 7, 'NewCall')]);
  Add(cFileB, 'OldCall;', [Finding(cRule, cCode, 0, 0, 7, 'NewCall')]);
  mAnswer := Run('[{"files": ["C:\\P\\A.pas", "C:\\P\\B.pas"]}]');
  try
    mChanges := ((((mAnswer.GetValue('groups') as TJSONArray).Items[0]) as TJSONObject).GetValue('edit') as
      TJSONObject).GetValue('changes') as TJSONObject;
    Assert.AreEqual(2, Integer(mChanges.Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.NoArgumentsIsInvalidParams;
var
  mCommand: TLspDeprecatedUsages;
  mRaised: Boolean;
begin
  mCommand := TLspDeprecatedUsages.Create(CheckFile);
  try
    mRaised := False;
    try
      mCommand.Execute(nil).Free;
    except
      on E: EJsonRpcError do
      begin
        mRaised := True;
      end;
    end;
    Assert.IsTrue(mRaised);
  finally
    mCommand.Free;
  end;
end;

procedure TLspDeprecatedUsagesTests.NoFilesIsInvalidParams;
var
  mRaised: Boolean;
  mAnswer: TJSONObject;
begin
  mRaised := False;
  mAnswer := nil;
  try
    mAnswer := Run('[{"files": []}]');
  except
    on E: EJsonRpcError do
    begin
      mRaised := True;
    end;
  end;
  mAnswer.Free;
  Assert.IsTrue(mRaised);
end;

end.
