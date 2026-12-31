unit Atlas.IDE.Tests.Testing.Internals.CauseView.Tests;

// Tests der Ansicht „Nach Ursache“ (#2402) ohne IDE: Kopfzeile je Ursache, Tests darunter, Filter, Knotenkennungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Internals.Causes,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Internals.Explorer;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestCauseViewTests = class
  private
    FNodes: TArray<TAtlasTestNode>;
    FUnits: TArray<TAtlasTestUnitInput>;
    FCauses: TArray<TAtlasTestCause>;
    function Visible(AAll: Boolean): TArray<Boolean>;
    function Rows(const AVisible: TArray<Boolean>): TArray<TAtlasTestRow>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HeaderThenTestsOfEachCause;
    [Test]
    procedure HeaderNamesCountTitleAndPlace;
    [Test]
    procedure SingleTestSaysTest;
    [Test]
    procedure TestRowNamesFixtureAndMethod;
    [Test]
    procedure HiddenTestsFallOutAndCountLess;
    [Test]
    procedure CauseWithoutVisibleTestHasNoHeader;
    [Test]
    procedure HeaderWithoutPlaceHasNoBrackets;
    [Test]
    procedure MembersAreTheTestNodesInOrder;
    [Test]
    procedure CauseNodeIdsAreNegativeAndReversible;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.CauseView;

function SourceLines: TArray<string>;
begin
  Result := TArray<string>.Create(
    'unit Find.Tests;',
    'interface',
    'uses DUnitX.TestFramework;',
    'type',
    '  [TestFixture]',
    '  TFindTests = class',
    '  public',
    '    [Test]',
    '    procedure A;',
    '    [Test]',
    '    procedure B;',
    '    [Test]',
    '    procedure C;',
    '  end;',
    'implementation',
    'procedure TFindTests.A;',
    'begin',
    'end;',
    'procedure TFindTests.B;',
    'begin',
    'end;',
    'procedure TFindTests.C;',
    'begin',
    'end;',
    'end.');
end;

function CaseFailed(const AMethod, AMessage, AStack: string): TTestCaseResult;
begin
  Result := Default(TTestCaseResult);
  Result.UnitName := 'Find.Tests';
  Result.Fixture := 'TFindTests';
  Result.Method := AMethod;
  Result.FullName := 'Find.Tests.TFindTests.' + AMethod;
  Result.Outcome := TTestOutcome.Failed;
  Result.Message := AMessage;
  Result.StackTrace := AStack;
end;

function CauseTexts: TAtlasTestCauseTexts;
begin
  Result := Default(TAtlasTestCauseTexts);
  Result.One := '%d Test';
  Result.Many := '%d Tests';
  Result.Header := '%s · %s%s';
  Result.Place := ' (%s:%d)';
end;

function RowTexts: TAtlasTestRowTexts;
begin
  Result := Default(TAtlasTestRowTexts);
  Result.Ignored := '%s (ignoriert)';
  Result.DecimalSeparator := ',';
end;

procedure TAtlasTestCauseViewTests.Setup;
var
  mResults: TArray<TTestCaseResult>;
  mRefs: TArray<TAtlasTestUnitRef>;
  mStack: string;
begin
  SetLength(FUnits, 1);
  FUnits[0] := Default(TAtlasTestUnitInput);
  FUnits[0].FileName := 'C:\P\Find.Tests.pas';
  FUnits[0].Found := TDUnitXSource.Scan(SourceLines);
  SetLength(mRefs, 1);
  mRefs[0].UnitName := 'Atlas.Common.Index';
  mRefs[0].FileName := 'C:\Src\Atlas.Common.Index.pas';
  mStack := 'Atlas.Common.Index.TSymbolIndex.Lookup (Line 413, "Atlas.Common.Index.pas" + 3)';
  mResults := TArray<TTestCaseResult>.Create(
    CaseFailed('A', 'EAccessViolation: Access violation at address 004B2C35', mStack),
    CaseFailed('B', 'EAccessViolation: Access violation at address 004B2D00', mStack),
    CaseFailed('C', 'Item not found', ''));
  FNodes := TAtlasTestExplorer.Build(FUnits, mResults);
  FCauses := TAtlasTestCauses.Group(mResults, mRefs);
end;

procedure TAtlasTestCauseViewTests.TearDown;
begin
  FNodes := nil;
  FUnits := nil;
  FCauses := nil;
end;

function TAtlasTestCauseViewTests.Visible(AAll: Boolean): TArray<Boolean>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(FNodes));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := AAll;
  end;
end;

function TAtlasTestCauseViewTests.Rows(const AVisible: TArray<Boolean>): TArray<TAtlasTestRow>;
begin
  Result := TAtlasTestCauseView.Rows(FNodes, AVisible, FUnits, FCauses, RowTexts, CauseTexts);
end;

procedure TAtlasTestCauseViewTests.HeaderThenTestsOfEachCause;
var
  mRows: TArray<TAtlasTestRow>;
begin
  mRows := Rows(Visible(True));
  Assert.AreEqual(5, Integer(Length(mRows)));
  Assert.IsTrue(mRows[0].Group);
  Assert.AreEqual(-1, mRows[0].Parent);
  Assert.IsFalse(mRows[1].Group);
  Assert.AreEqual(0, mRows[1].Parent);
  Assert.AreEqual(0, mRows[2].Parent);
  Assert.IsTrue(mRows[3].Group);
  Assert.AreEqual(3, mRows[4].Parent);
  Assert.IsTrue(mRows[0].State = TAtlasTestNodeState.Failed);
end;

procedure TAtlasTestCauseViewTests.HeaderNamesCountTitleAndPlace;
var
  mRows: TArray<TAtlasTestRow>;
begin
  mRows := Rows(Visible(True));
  Assert.AreEqual('2 Tests · EAccessViolation in TSymbolIndex.Lookup (Atlas.Common.Index.pas:413)', mRows[0].Text);
end;

procedure TAtlasTestCauseViewTests.SingleTestSaysTest;
var
  mRows: TArray<TAtlasTestRow>;
begin
  mRows := Rows(Visible(True));
  Assert.AreEqual('1 Test · Item not found', mRows[3].Text);
end;

procedure TAtlasTestCauseViewTests.TestRowNamesFixtureAndMethod;
var
  mRows: TArray<TAtlasTestRow>;
begin
  mRows := Rows(Visible(True));
  Assert.IsTrue(mRows[1].Text.StartsWith('TFindTests.A'), mRows[1].Text);
  Assert.AreEqual('A', FNodes[mRows[1].Node].Caption);
end;

procedure TAtlasTestCauseViewTests.HiddenTestsFallOutAndCountLess;
var
  mRows: TArray<TAtlasTestRow>;
  mVisible: TArray<Boolean>;
  mIndex: Integer;
begin
  mVisible := Visible(True);
  for mIndex := 0 to High(FNodes) do
  begin
    if FNodes[mIndex].Caption = 'B' then
    begin
      mVisible[mIndex] := False;
    end;
  end;
  mRows := Rows(mVisible);
  Assert.AreEqual(4, Integer(Length(mRows)));
  Assert.IsTrue(mRows[0].Text.StartsWith('1 Test · '), mRows[0].Text);
end;

procedure TAtlasTestCauseViewTests.CauseWithoutVisibleTestHasNoHeader;
var
  mRows: TArray<TAtlasTestRow>;
  mVisible: TArray<Boolean>;
  mIndex: Integer;
begin
  mVisible := Visible(True);
  for mIndex := 0 to High(FNodes) do
  begin
    if FNodes[mIndex].Caption = 'C' then
    begin
      mVisible[mIndex] := False;
    end;
  end;
  mRows := Rows(mVisible);
  Assert.AreEqual(3, Integer(Length(mRows)));
end;

procedure TAtlasTestCauseViewTests.HeaderWithoutPlaceHasNoBrackets;
var
  mRows: TArray<TAtlasTestRow>;
begin
  mRows := Rows(Visible(True));
  Assert.IsFalse(mRows[3].Text.Contains('('), mRows[3].Text);
end;

procedure TAtlasTestCauseViewTests.MembersAreTheTestNodesInOrder;
var
  mMembers: TArray<Integer>;
begin
  mMembers := TAtlasTestCauseView.Members(FNodes, FCauses[0]);
  Assert.AreEqual(2, Integer(Length(mMembers)));
  Assert.AreEqual('A', FNodes[mMembers[0]].Caption);
  Assert.AreEqual('B', FNodes[mMembers[1]].Caption);
end;

procedure TAtlasTestCauseViewTests.CauseNodeIdsAreNegativeAndReversible;
begin
  Assert.AreEqual(-2, TAtlasTestCauseNode.ForCause(0));
  Assert.AreEqual(-4, TAtlasTestCauseNode.ForCause(2));
  Assert.AreEqual(2, TAtlasTestCauseNode.IndexOf(-4));
  Assert.IsTrue(TAtlasTestCauseNode.IsCause(-2));
  Assert.IsFalse(TAtlasTestCauseNode.IsCause(-1));
  Assert.IsFalse(TAtlasTestCauseNode.IsCause(0));
  Assert.AreEqual(-1, TAtlasTestCauseNode.IndexOf(-1));
  Assert.AreEqual(-1, TAtlasTestCauseNode.IndexOf(7));
end;

end.
