unit Atlas.IDE.Editor.Outline.Internals.CallPlan.Tests;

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
    procedure UnreadableAnswerHasNoCalls;
    /// <summary>Die Kopfzeile „Daten“ gehört zum Typ und steht für keinen Eintrag.</summary>
    [Test]
    procedure DataHeadingNamesItsType;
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
  Atlas.IDE.Editor.Outline.Contract.Calls,
  Atlas.IDE.Editor.Outline.Internals.CallPlan,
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

/// <summary>Der geprüfte Plan über seinen Vertrag.</summary>
function Plan: IAtlasOutlineCallPlan;
begin
  Result := TAtlasOutlineCallPlan.Create;
end;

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
      Result := Plan.FromJson(mJson.ToJSON);
    finally
      mJson.Free;
    end;
  finally
    mTree.Free;
  end;
end;

/// <summary>Einträge der Gliederung nach AFilter in Quelltextreihenfolge.</summary>
function SourceOf(const ANodes: TAtlasOutlineNodes; const AFilter: TAtlasOutlineFilter):
  TArray<TAtlasOutlineCallSource>;
var
  mRow: TAtlasOutlineRow;
  mItem: TAtlasOutlineCallSource;
begin
  Result := nil;
  for mRow in TAtlasOutline.Rows(ANodes, AFilter, TAtlasOutlineSort.Source) do
  begin
    mItem.Node := mRow.Node;
    mItem.Depth := mRow.Depth;
    Result := Result + [mItem];
  end;
end;

/// <summary>Ordnung als Text: Einrückung je Tiefe, Verweise mit "^", Daten-Kopf als "[Daten]".</summary>
function RowsText(const ACode: string; const AFilter: TAtlasOutlineFilter): string;
var
  mNodes: TAtlasOutlineNodes;
  mSource: TArray<TAtlasOutlineCallSource>;
  mEntry: TAtlasOutlineCallEntry;
begin
  mNodes := TOutlineTest.NodesOf(ACode);
  mSource := SourceOf(mNodes, AFilter);
  Result := '';
  for mEntry in Plan.Order(mNodes, mSource, CallsOf(ACode)) do
  begin
    Result := Result + StringOfChar(' ', mEntry.Depth);
    case mEntry.Kind of
      TAtlasOutlineCallKind.Reference:
        Result := Result + '^' + mNodes[mSource[mEntry.Source].Node].Name;
      TAtlasOutlineCallKind.Data:
        Result := Result + '[Daten]';
    else
      Result := Result + mNodes[mSource[mEntry.Source].Node].Name;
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
  mCalls: TAtlasOutlineCalls;
begin
  mCalls := Plan.FromJson('{"methods":[{"owner":"TFoo","name":"Run","line":3,"character":15,' +
    '"calls":["A","B"]},{"owner":"TFoo","name":"A"},7]}');
  Assert.AreEqual(2, Integer(Length(mCalls)));
  Assert.AreEqual('TFoo', mCalls[0].Owner);
  Assert.AreEqual('B', mCalls[0].Callees[1]);
  Assert.AreEqual(0, Integer(Length(mCalls[1].Callees)));
end;

procedure TAtlasOutlineCallPlanTests.UnreadableAnswerHasNoCalls;
begin
  Assert.AreEqual(0, Integer(Length(Plan.FromJson(''))), 'leer');
  Assert.AreEqual(0, Integer(Length(Plan.FromJson('{'))), 'kein JSON');
  Assert.AreEqual(0, Integer(Length(Plan.FromJson('[1]'))), 'kein Objekt');
  Assert.AreEqual(0, Integer(Length(Plan.FromJson('{"other":[]}'))), 'ohne Methoden');
end;

procedure TAtlasOutlineCallPlanTests.DataHeadingNamesItsType;
var
  mNodes: TAtlasOutlineNodes;
  mEntry: TAtlasOutlineCallEntry;
  mFound: Integer;
begin
  mNodes := TOutlineTest.NodesOf(cCode);
  mFound := 0;
  for mEntry in Plan.Order(mNodes, SourceOf(mNodes, TAtlasOutlineFilter.All), CallsOf(cCode)) do
  begin
    if mEntry.Kind = TAtlasOutlineCallKind.Data then
    begin
      Inc(mFound);
      Assert.AreEqual(-1, mEntry.Source);
      Assert.AreEqual('TRun', mNodes[mEntry.Node].Name);
    end;
  end;
  Assert.AreEqual(1, mFound);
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
