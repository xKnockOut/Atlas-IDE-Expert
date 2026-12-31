unit Atlas.IDE.Editor.Outline.Hosting.CallPlan.Tests;

// Ordnung „Aufrufe“ der Gliederung (#2580): Einstiege oben, gerufene Methoden eingerückt in Aufrufreihenfolge,
// Mehrfachaufruf und Rekursion als Verweis, Methoden ohne Aufrufer, Daten-Block, Filter und Antwort des Servers.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineCallPlanTests = class
  public
    [Test]
    procedure EntriesThenCalleesInCallOrder;
    [Test]
    procedure SecondCallIsReference;
    [Test]
    procedure RecursionEndsWithReference;
    [Test]
    procedure UncalledPrivateIsEntry;
    [Test]
    procedure DataBlockAtEnd;
    [Test]
    procedure FilteredCalleesAreLeftOut;
    [Test]
    procedure ReadsServerAnswer;
    [Test]
    procedure NestedTypeKeepsOwnOrder;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Lsp.Adapters.Recursion,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Hosting.CallPlan,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit U;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TRun = class'#13#10 +
    '  private'#13#10 +
    '    FProcess: Integer;'#13#10 +
    '    FArguments: string;'#13#10 +
    '    function BuildArguments: string;'#13#10 +
    '    function QuoteArgument(const A: string): string;'#13#10 +
    '    procedure LaunchProcess;'#13#10 +
    '    procedure Unused;'#13#10 +
    '  public'#13#10 +
    '    procedure Start;'#13#10 +
    '    procedure Cancel;'#13#10 +
    '    procedure ReadReport;'#13#10 +
    '    property Process: Integer read FProcess;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'function TRun.BuildArguments: string;'#13#10'begin'#13#10'  Result := QuoteArgument(FArguments);'#13#10 +
    'end;'#13#10 +
    'function TRun.QuoteArgument(const A: string): string;'#13#10'begin'#13#10'  Result := A;'#13#10'end;'#13#10 +
    'procedure TRun.LaunchProcess;'#13#10'begin'#13#10'  FProcess := 1;'#13#10'end;'#13#10 +
    'procedure TRun.Unused;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TRun.Start;'#13#10'begin'#13#10'  BuildArguments;'#13#10'  LaunchProcess;'#13#10'end;'#13#10 +
    'procedure TRun.Cancel;'#13#10'begin'#13#10'  LaunchProcess;'#13#10'end;'#13#10 +
    'procedure TRun.ReadReport;'#13#10'begin'#13#10'end;'#13#10 +
    'end.';

/// <summary>Aufrufe wie vom Server für ACode.</summary>
function CallsOf(const ACode: string): TAtlasOutlineCalls;
var
  mTree: TSyntaxTree;
  mJson: TJSONObject;
begin
  mTree := TSyntaxTreeCache.Parse(ACode);
  try
    mJson := TLspRecursion.UnitCallsJson(mTree);
    try
      Result := TAtlasOutlineCallPlan.FromJson(mJson);
    finally
      mJson.Free;
    end;
  finally
    mTree.Free;
  end;
end;

/// <summary>Zeilen als Text: Einrückung je Tiefe, Verweise mit "^", Daten-Kopf als "[Daten]".</summary>
function RowsText(const ACode: string; const AFilter: TAtlasOutlineFilter): string;
var
  mNodes: TAtlasOutlineNodes;
  mRow: TAtlasOutlineRow;
begin
  mNodes := TOutlineTest.NodesOf(ACode);
  Result := '';
  for mRow in TAtlasOutlineCallPlan.Rows(mNodes, TAtlasOutline.Rows(mNodes, AFilter, TAtlasOutlineSort.Source),
    CallsOf(ACode)) do
  begin
    Result := Result + StringOfChar(' ', mRow.Depth);
    case mRow.Kind of
      TAtlasOutlineRowKind.Reference:
        Result := Result + '^' + mNodes[mRow.Node].Name;
      TAtlasOutlineRowKind.Data:
        Result := Result + '[Daten]';
    else
      Result := Result + mNodes[mRow.Node].Name;
    end;
    Result := Result + '|';
  end;
end;

function AllRows(const ACode: string): string;
begin
  Result := RowsText(ACode, TAtlasOutlineFilter.All);
end;

{ TAtlasOutlineCallPlanTests }

procedure TAtlasOutlineCallPlanTests.EntriesThenCalleesInCallOrder;
begin
  Assert.Contains(AllRows(cCode), '|  Start|   BuildArguments|    QuoteArgument|   LaunchProcess|', False);
end;

procedure TAtlasOutlineCallPlanTests.SecondCallIsReference;
begin
  Assert.Contains(AllRows(cCode), '|  Cancel|   ^LaunchProcess|  ReadReport|', False);
end;

procedure TAtlasOutlineCallPlanTests.RecursionEndsWithReference;
const
  cLoop =
    'unit U;'#13#10'interface'#13#10'type'#13#10'  TLoop = class'#13#10'  private'#13#10 +
    '    procedure B;'#13#10'  public'#13#10'    procedure A;'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TLoop.B;'#13#10'begin'#13#10'  A;'#13#10'end;'#13#10 +
    'procedure TLoop.A;'#13#10'begin'#13#10'  B;'#13#10'  A;'#13#10'end;'#13#10'end.';
begin
  Assert.Contains(AllRows(cLoop), '| TLoop|  A|   B|    ^A|   ^A|', False);
end;

procedure TAtlasOutlineCallPlanTests.UncalledPrivateIsEntry;
var
  mText: string;
begin
  mText := AllRows(cCode);
  // Unused ruft niemand: Einstieg in Quelltextreihenfolge vor Start; QuoteArgument steht nur unter BuildArguments.
  Assert.IsTrue(Pos('|  Unused|', mText) > 0, mText);
  Assert.IsTrue(Pos('|  Unused|', mText) < Pos('|  Start|', mText), mText);
  Assert.IsFalse(Pos('|  QuoteArgument|', mText) > 0, mText);
end;

procedure TAtlasOutlineCallPlanTests.DataBlockAtEnd;
begin
  Assert.IsTrue(AllRows(cCode).EndsWith('|  [Daten]|   FProcess|   FArguments|   Process|'), AllRows(cCode));
end;

procedure TAtlasOutlineCallPlanTests.FilteredCalleesAreLeftOut;
var
  mFilter: TAtlasOutlineFilter;
  mText: string;
begin
  mFilter := TAtlasOutlineFilter.All;
  mFilter.Text := 'Start';
  mText := RowsText(cCode, mFilter);
  Assert.IsTrue(Pos('Start', mText) > 0, mText);
  Assert.IsFalse(Pos('LaunchProcess', mText) > 0, mText);
  Assert.IsFalse(Pos('[Daten]', mText) > 0, mText);
end;

procedure TAtlasOutlineCallPlanTests.ReadsServerAnswer;
var
  mValue: TJSONValue;
  mCalls: TAtlasOutlineCalls;
begin
  mValue := TJSONObject.ParseJSONValue('{"methods":[{"owner":"TFoo","name":"Run","line":3,"character":15,' +
    '"calls":["A","B"]},{"owner":"TFoo","name":"A"},7]}');
  try
    mCalls := TAtlasOutlineCallPlan.FromJson(mValue);
  finally
    mValue.Free;
  end;
  Assert.AreEqual(2, Integer(Length(mCalls)));
  Assert.AreEqual('TFoo', mCalls[0].Owner);
  Assert.AreEqual('B', mCalls[0].Callees[1]);
  Assert.AreEqual(0, Integer(Length(mCalls[1].Callees)));
  Assert.AreEqual(0, Integer(Length(TAtlasOutlineCallPlan.FromJson(nil))));
end;

procedure TAtlasOutlineCallPlanTests.NestedTypeKeepsOwnOrder;
const
  cNested =
    'unit U;'#13#10'interface'#13#10'type'#13#10'  TOuter = class'#13#10'  public type'#13#10 +
    '    TInner = class'#13#10'    private'#13#10'      procedure Helper;'#13#10'    public'#13#10 +
    '      procedure Go;'#13#10'    end;'#13#10'  public'#13#10'    procedure Run;'#13#10'  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TOuter.TInner.Helper;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TOuter.TInner.Go;'#13#10'begin'#13#10'  Helper;'#13#10'end;'#13#10 +
    'procedure TOuter.Run;'#13#10'begin'#13#10'end;'#13#10'end.';
begin
  Assert.Contains(AllRows(cNested), '|  Run|  TInner|   Go|    Helper|', False);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineCallPlanTests);

end.
