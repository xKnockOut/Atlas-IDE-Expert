unit Rules.Internals.Builtin.Database.SqlTracking.Tests;

// Tests von TSqlTracking (#3399): Was weiß der Code der Routine an einer Zugriffsstelle über das SQL einer
// Datenmenge? Eine Probe-Regel meldet an jedem FieldByName('X') das Wissen (Untouched, Known, Unknown), ob die Unit
// das SQL irgendwo ändert, und das berechnete SQL (Zeilenwechsel als "/").

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSqlTrackingTests = class
  public
    [Test]
    procedure NothingChangesTheSql;
    [Test]
    procedure AssignedTextIsKnown;
    [Test]
    procedure TextFromLiteralsAndConstants;
    [Test]
    procedure TextFromVariablesIsUnknown;
    [Test]
    procedure AddAppendsToKnownText;
    [Test]
    procedure AddToUnknownTextStaysUnknown;
    [Test]
    procedure ClearStartsOver;
    [Test]
    procedure OpenWithTextSetsTheSql;
    [Test]
    procedure HandingOutTheDataSetIsUnknown;
    [Test]
    procedure LaterChangesDoNotCount;
    [Test]
    procedure BranchesMakeTheSqlUnknown;
    [Test]
    procedure SetAndReadInTheSameBranchIsKnown;
    [Test]
    procedure TryBodyIsSureButFinallyAndExceptAreNot;
    [Test]
    procedure LoopCarriedChangeIsUnknown;
    [Test]
    procedure AnonymousMethodHasItsOwnScope;
    [Test]
    procedure OtherDataSetsAreIndependent;
    [Test]
    procedure SelfPrefixIsTheSameDataSet;
    [Test]
    procedure ChangesInOtherRoutinesAreFoundByChangedAnywhere;
    [Test]
    procedure KeyOfCallIsEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Documents.Contract,
  Rules.Contract,
  Rules.Internals.TypedScope,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Database.SqlTracking,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

type
  TTrackingProbeRun = class(TTypedExpressionRun)
  private
    FTracking: TSqlTracking;
    function Describe(ANode: TSyntaxNode): string;
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

  TTrackingProbeRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

const
  cKnowledgeNames: array[TSqlKnowledge] of string = ('Untouched', 'Known', 'Unknown');

{ TTrackingProbeRun }

constructor TTrackingProbeRun.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create(AContext, AReport);
  FTracking := TSqlTracking.Create(FScope, AContext.Tree);
end;

destructor TTrackingProbeRun.Destroy;
begin
  FTracking.Free;
  inherited Destroy;
end;

function TTrackingProbeRun.Describe(ANode: TSyntaxNode): string;
var
  mKey, mSql: string;
  mKnowledge: TSqlKnowledge;
begin
  mKey := FTracking.KeyOf(ANode[0][0]);
  mKnowledge := FTracking.SqlAt(ANode, mKey, mSql);
  Result := mKey + ':' + cKnowledgeNames[mKnowledge] + ':' + BoolToStr(FTracking.ChangedAnywhere(mKey), True) + ':' +
    mSql.Replace(#10, '/');
end;

procedure TTrackingProbeRun.Run;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNodes.OfKinds(FContext.Tree.Root, [TSyntaxKind.Call]) do
  begin
    if SameText(mNode[0].Name, 'FieldByName') and (mNode[0].ChildCount = 1) then
    begin
      FReport.Add(TTextRange.Create(mNode.StartPos, mNode.EndPos), Describe(mNode), TRuleConfidence.High);
    end;
  end;
end;

{ TTrackingProbeRule }

function TTrackingProbeRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('sql-tracking-probe', TRuleSeverity.Hint, 'Probe');
end;

procedure TTrackingProbeRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mRun: TTrackingProbeRun;
begin
  mRun := TTrackingProbeRun.Create(AContext, AReport);
  try
    mRun.Run;
  finally
    mRun.Free;
  end;
end;

/// <summary>Unit mit der Methode Run (lokal mText, mFlag), den Feldern qryKunde und qryAlle und der Methode Weiter;
/// ABody sind die Anweisungen von Run, AOther die von Weiter.</summary>
function Source(const ABody: string; const AOther: string = ''): string;
begin
  Result := 'unit Probe;'#10'interface'#10'type'#10'  TFDQuery = class(TObject)'#10'  end;'#10 +
    '  TKunde = class(TObject)'#10'  private'#10'    qryKunde: TFDQuery;'#10'    qryAlle: TFDQuery;'#10 +
    '  public'#10'    procedure Run;'#10'    procedure Weiter;'#10'  end;'#10'const'#10 +
    '  cBasis = ''SELECT Name FROM Kunde'';'#10'implementation'#10'procedure TKunde.Run;'#10'var'#10 +
    '  mText: string;'#10'  mFlag: Boolean;'#10'  mProc: TProc;'#10'begin'#10 + ABody + 'end;'#10 +
    'procedure TKunde.Weiter;'#10'begin'#10 + AOther + 'end;'#10'end.';
end;

/// <summary>Die Beschreibungen aller FieldByName-Zugriffe der Probe, durch " | " getrennt.</summary>
function Probe(const ABody: string; const AOther: string = ''): string;
var
  mFound: TArray<TRuleFinding>;
  mFinding: TRuleFinding;
begin
  mFound := TRuleAssert.Findings(TTrackingProbeRule.Create, Source(ABody, AOther));
  Result := '';
  for mFinding in mFound do
  begin
    if Result <> '' then
    begin
      Result := Result + ' | ';
    end;
    Result := Result + mFinding.Message;
  end;
end;

const
  cAccess = '  mText := qryKunde.FieldByName(''X'').AsString;'#10;
  cSetName = '  qryKunde.SQL.Text := ''SELECT Name FROM Kunde'';'#10;

{ TSqlTrackingTests }

procedure TSqlTrackingTests.NothingChangesTheSql;
begin
  Assert.AreEqual('qrykunde:Untouched:False:', Probe(cAccess));
end;

procedure TSqlTrackingTests.AssignedTextIsKnown;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde', Probe(cSetName + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:',
    Probe('  qryKunde.SQL.Strings.Text := ''SELECT Name FROM Kunde'';'#10 + cAccess));
end;

procedure TSqlTrackingTests.TextFromLiteralsAndConstants;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde WHERE Id = 1',
    Probe('  qryKunde.SQL.Text := cBasis + '' WHERE Id = 1'';'#10 + cAccess));
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe('  qryKunde.SQL.Text := cBasis;'#10 + cAccess));
end;

procedure TSqlTrackingTests.TextFromVariablesIsUnknown;
begin
  Assert.AreEqual('qrykunde:Unknown:True:', Probe('  qryKunde.SQL.Text := mText;'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:', Probe('  qryKunde.SQL.Text := cBasis + mText;'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:', Probe('  qryKunde.SQL.Text := Format(cBasis, [mText]);'#10 + cAccess));
end;

procedure TSqlTrackingTests.AddAppendsToKnownText;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde/WHERE Id = 1',
    Probe(cSetName + '  qryKunde.SQL.Add(''WHERE Id = 1'');'#10 + cAccess));
end;

procedure TSqlTrackingTests.AddToUnknownTextStaysUnknown;
begin
  Assert.AreEqual('qrykunde:Unknown:True:', Probe('  qryKunde.SQL.Add(''WHERE Id = 1'');'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:',
    Probe('  qryKunde.SQL.Text := mText;'#10'  qryKunde.SQL.Add(''WHERE Id = 1'');'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:', Probe(cSetName + '  qryKunde.SQL.Add(mText);'#10 + cAccess));
end;

procedure TSqlTrackingTests.ClearStartsOver;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Id FROM Kunde',
    Probe(cSetName + '  qryKunde.SQL.Clear;'#10'  qryKunde.SQL.Add(''SELECT Id FROM Kunde'');'#10 + cAccess));
  Assert.AreEqual('qrykunde:Known:True:', Probe(cSetName + '  qryKunde.SQL.Clear;'#10 + cAccess));
end;

procedure TSqlTrackingTests.OpenWithTextSetsTheSql;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Id FROM Kunde',
    Probe('  qryKunde.Open(''SELECT Id FROM Kunde'');'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:', Probe('  qryKunde.Open(mText);'#10 + cAccess));
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde', Probe(cSetName + '  qryKunde.Open;'#10 + cAccess));
end;

procedure TSqlTrackingTests.HandingOutTheDataSetIsUnknown;
begin
  Assert.AreEqual('qrykunde:Unknown:True:', Probe(cSetName + '  Weiter(qryKunde);'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:', Probe(cSetName + '  Weiter(qryKunde.SQL);'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:', Probe(cSetName + '  qryKunde := nil;'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:', Probe(cSetName + '  qryKunde.SQL.Assign(nil);'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:', Probe(cSetName + '  with qryKunde do'#10'    SQL.Add(''x'');'#10 + cAccess));
end;

procedure TSqlTrackingTests.LaterChangesDoNotCount;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe(cSetName + cAccess + '  qryKunde.SQL.Text := ''SELECT Id FROM Kunde'';'#10));
end;

procedure TSqlTrackingTests.BranchesMakeTheSqlUnknown;
begin
  Assert.AreEqual('qrykunde:Unknown:True:', Probe('  if mFlag then'#10'    qryKunde.SQL.Text := ''SELECT Id'';'#10 + cAccess));
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe(cSetName + '  if mFlag then'#10'    mText := '''';'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:',
    Probe('  case Length(mText) of'#10'    1: qryKunde.SQL.Text := ''SELECT Id'';'#10'  end;'#10 + cAccess));
  Assert.AreEqual('qrykunde:Unknown:True:',
    Probe('  repeat'#10'    qryKunde.SQL.Text := ''SELECT Id'';'#10'  until mFlag;'#10 + cAccess));
end;

procedure TSqlTrackingTests.SetAndReadInTheSameBranchIsKnown;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe('  if mFlag then'#10'  begin'#10'  ' + cSetName + '  ' + cAccess + '  end;'#10));
  Assert.AreEqual('qrykunde:Unknown:True: | qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe('  if mFlag then'#10'  begin'#10'  ' + cSetName + '  ' + cAccess + '  end;'#10 + cAccess).Replace(
    'qrykunde:Known:True:SELECT Name FROM Kunde | qrykunde:Unknown:True:', 'qrykunde:Unknown:True: | qrykunde:Known:True:SELECT Name FROM Kunde'));
end;

procedure TSqlTrackingTests.TryBodyIsSureButFinallyAndExceptAreNot;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe('  try'#10'  ' + cSetName + '  ' + cAccess + '  finally'#10'    mText := '''';'#10'  end;'#10));
  Assert.AreEqual('qrykunde:Unknown:True:',
    Probe('  try'#10'  ' + cSetName + '  except'#10'    mText := qryKunde.FieldByName(''X'').AsString;'#10'  end;'#10));
  Assert.AreEqual('qrykunde:Unknown:True:',
    Probe('  try'#10'  ' + cSetName + '  finally'#10'    mText := qryKunde.FieldByName(''X'').AsString;'#10'  end;'#10));
  Assert.AreEqual('qrykunde:Unknown:True:',
    Probe('  try'#10'  ' + cSetName + '  finally'#10'    mText := '''';'#10'  end;'#10 + cAccess));
end;

procedure TSqlTrackingTests.LoopCarriedChangeIsUnknown;
begin
  Assert.AreEqual('qrykunde:Unknown:True:',
    Probe(cSetName + '  while mFlag do'#10'  begin'#10'  ' + cAccess + '    qryKunde.SQL.Text := ''SELECT Id'';'#10'  end;'#10));
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe(cSetName + '  while mFlag do'#10'  begin'#10'  ' + cAccess + '    mText := '''';'#10'  end;'#10));
end;

procedure TSqlTrackingTests.AnonymousMethodHasItsOwnScope;
begin
  Assert.AreEqual('qrykunde:Untouched:True:',
    Probe(cSetName + '  mProc := procedure'#10'    begin'#10'      mText := qryKunde.FieldByName(''X'').AsString;'#10 +
    '    end;'#10));
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe('  mProc := procedure'#10'    begin'#10'  ' + cSetName + '    ' + cAccess + '    end;'#10));
end;

procedure TSqlTrackingTests.OtherDataSetsAreIndependent;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe(cSetName + '  qryAlle.SQL.Text := mText;'#10 + cAccess));
  Assert.AreEqual('qryalle:Untouched:False:',
    Probe(cSetName + '  mText := qryAlle.FieldByName(''X'').AsString;'#10));
end;

procedure TSqlTrackingTests.SelfPrefixIsTheSameDataSet;
begin
  Assert.AreEqual('qrykunde:Known:True:SELECT Name FROM Kunde',
    Probe('  Self.qryKunde.SQL.Text := ''SELECT Name FROM Kunde'';'#10'  mText := Self.qryKunde.FieldByName(''X'').AsString;'#10));
end;

procedure TSqlTrackingTests.ChangesInOtherRoutinesAreFoundByChangedAnywhere;
begin
  Assert.AreEqual('qrykunde:Untouched:True:', Probe(cAccess, '  qryKunde.SQL.Text := mText;'#10));
  Assert.AreEqual('qrykunde:Untouched:True:', Probe(cAccess, '  Run2(qryKunde);'#10));
  Assert.AreEqual('qrykunde:Untouched:False:', Probe(cAccess, '  qryAlle.SQL.Text := mText;'#10));
end;

procedure TSqlTrackingTests.KeyOfCallIsEmpty;
begin
  Assert.AreEqual(':Untouched:False:', Probe('  mText := Holen(1).FieldByName(''X'').AsString;'#10));
end;

end.
