unit Atlas.IDE.Editor.Outline.Hosting.CallRows.Tests;

// Zeilen der Ordnung „Aufrufe“ (#2580): Reihenfolge und Tiefe vom Plan, Treffer der Suche von der Quellzeile, Verweise
// und Kopfzeile „Daten“ mit eigener Art.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Calls;

type
  /// <summary>Plan mit fester Ordnung; merkt sich, was er bekommt.</summary>
  TFixedCallPlan = class(TInterfacedObject, IAtlasOutlineCallPlan)
  private
    FOrder: TArray<TAtlasOutlineCallEntry>;
    FSource: TArray<TAtlasOutlineCallSource>;
  public
    /// <summary>Stelle an die Ordnung anhängen.</summary>
    procedure Add(AKind: TAtlasOutlineCallKind; ASource, ANode, ADepth: Integer);
    function FromJson(const AText: string): TAtlasOutlineCalls;
    function Order(const ANodes: TAtlasOutlineNodes; const ASource: TArray<TAtlasOutlineCallSource>;
      const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineCallEntry>;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineCallRowsTests = class
  private
    FFixed: TFixedCallPlan;
    FPlan: IAtlasOutlineCallPlan;
    /// <summary>Zwei Zeilen: Knoten 4 (Tiefe 1, nur Rahmen) und Knoten 7 (Tiefe 2, Treffer).</summary>
    function Source: TArray<TAtlasOutlineRow>;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RowsFollowTheOrder;
    [Test]
    procedure ReferencesAndDataHaveTheirKind;
    [Test]
    procedure PlanGetsNodesAndDepths;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Hosting.CallRows;

{ TFixedCallPlan }

procedure TFixedCallPlan.Add(AKind: TAtlasOutlineCallKind; ASource, ANode, ADepth: Integer);
var
  mEntry: TAtlasOutlineCallEntry;
begin
  mEntry.Kind := AKind;
  mEntry.Source := ASource;
  mEntry.Node := ANode;
  mEntry.Depth := ADepth;
  FOrder := FOrder + [mEntry];
end;

function TFixedCallPlan.FromJson(const AText: string): TAtlasOutlineCalls;
begin
  Result := nil;
end;

function TFixedCallPlan.Order(const ANodes: TAtlasOutlineNodes; const ASource: TArray<TAtlasOutlineCallSource>;
  const ACalls: TAtlasOutlineCalls): TArray<TAtlasOutlineCallEntry>;
begin
  FSource := ASource;
  Result := FOrder;
end;

{ TAtlasOutlineCallRowsTests }

procedure TAtlasOutlineCallRowsTests.SetUp;
begin
  FFixed := TFixedCallPlan.Create;
  FPlan := FFixed;
end;

procedure TAtlasOutlineCallRowsTests.TearDown;
begin
  FPlan := nil;
  FFixed := nil;
end;

function TAtlasOutlineCallRowsTests.Source: TArray<TAtlasOutlineRow>;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := Default(TAtlasOutlineRow);
  Result[0].Node := 4;
  Result[0].Depth := 1;
  Result[1] := Default(TAtlasOutlineRow);
  Result[1].Node := 7;
  Result[1].Depth := 2;
  Result[1].Matched := True;
end;

procedure TAtlasOutlineCallRowsTests.RowsFollowTheOrder;
var
  mRows: TArray<TAtlasOutlineRow>;
begin
  FFixed.Add(TAtlasOutlineCallKind.Entry, 1, 7, 0);
  FFixed.Add(TAtlasOutlineCallKind.Entry, 0, 4, 3);
  mRows := TAtlasOutlineCallRows.Build(FPlan, nil, Source, nil);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(7, mRows[0].Node);
  Assert.AreEqual(0, mRows[0].Depth);
  Assert.IsTrue(mRows[0].Matched);
  Assert.AreEqual(4, mRows[1].Node);
  Assert.AreEqual(3, mRows[1].Depth);
  Assert.IsFalse(mRows[1].Matched, 'nur Rahmen');
end;

procedure TAtlasOutlineCallRowsTests.ReferencesAndDataHaveTheirKind;
var
  mRows: TArray<TAtlasOutlineRow>;
begin
  FFixed.Add(TAtlasOutlineCallKind.Reference, 1, 7, 2);
  FFixed.Add(TAtlasOutlineCallKind.Data, -1, 4, 1);
  mRows := TAtlasOutlineCallRows.Build(FPlan, nil, Source, nil);
  Assert.AreEqual(Ord(TAtlasOutlineRowKind.Reference), Ord(mRows[0].Kind));
  Assert.AreEqual(7, mRows[0].Node);
  Assert.AreEqual(Ord(TAtlasOutlineRowKind.Data), Ord(mRows[1].Kind));
  Assert.AreEqual(4, mRows[1].Node);
  Assert.AreEqual(1, mRows[1].Depth);
  Assert.IsFalse(mRows[1].Matched, 'Kopfzeile ist kein Treffer');
end;

procedure TAtlasOutlineCallRowsTests.PlanGetsNodesAndDepths;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasOutlineCallRows.Build(FPlan, nil, Source, nil))));
  Assert.AreEqual(2, Integer(Length(FFixed.FSource)));
  Assert.AreEqual(4, FFixed.FSource[0].Node);
  Assert.AreEqual(2, FFixed.FSource[1].Depth);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineCallRowsTests);

end.
