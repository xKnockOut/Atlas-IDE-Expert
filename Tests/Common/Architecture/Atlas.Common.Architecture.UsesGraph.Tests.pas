unit Atlas.Common.Architecture.UsesGraph.Tests;

// Tests des Uses-Graphen (#268): Zyklen mit Rundweg, Wege, Hüllen, neu zu
// übersetzende Units, Initialisierungsreihenfolge, Namensräume, Ausschlüsse
// und inkrementelle Änderungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TUsesGraphTests = class
  public
    [Test]
    procedure FindsCycleOverThreeUnitsWithPath;
    [Test]
    procedure InterfaceCycleIsCompilerError;
    [Test]
    procedure AllCyclesListsErrorsFirstWithoutRepeating;
    [Test]
    procedure SelfUseIsCycle;
    [Test]
    procedure ShortestPathPrefersEarlierEntry;
    [Test]
    procedure NoPathGivesEmptyResult;
    [Test]
    procedure TransitiveDependenciesAndDependents;
    [Test]
    procedure RecompileSetFollowsInterfaceUses;
    [Test]
    procedure VisibleInterfacesInvertRecompileSet;
    [Test]
    procedure InitializationOrderIsDepthFirst;
    [Test]
    procedure ResolvesNamesWithoutNamespace;
    [Test]
    procedure LibraryUnitsOnlyOnRequest;
    [Test]
    procedure ExcludeMatchesNameOrPath;
    [Test]
    procedure UpdateReplacesOnlyChangedUnit;
    [Test]
    procedure NewUnitResolvesWaitingEdges;
    [Test]
    procedure RemoveLeavesEdgesOpen;
    [Test]
    procedure SynchronizeAddsChangesAndRemoves;
    [Test]
    procedure ResultsAreDeterministic;
    [Test]
    [Category('Benchmark')]
    procedure TwoThousandUnitsAreFast;
    /// <summary>Aufbau aus allen Units auf einmal ergibt dieselben Kanten wie Unit für Unit über Update.</summary>
    [Test]
    procedure LoadMatchesIncrementalUpdates;
    /// <summary>Viele Units warten auf gemeinsam verwendete Units, die erst am Ende der Liste kommen (wie die
    /// Projektgruppe von Atlas, Watchdog 15.11.2026): Aufbau bleibt unter 2 s.</summary>
    [Test]
    [Category('Benchmark')]
    procedure LateCommonUnitsAreFast;
    [Test]
    procedure RemoveKeepsEdgeToOtherFileOfSameUnit;
    [Test]
    procedure NewUnitTakesOverTheNameFromTheOldTarget;
    [Test]
    procedure NewFileOfSameUnitTakesOverTheEdge;
    [Test]
    procedure AllCyclesShowsTheWayBetweenTwoInterfaceCycles;
  end;

function UsesUnit(const AName: string; const AInterface, AImplementation: TArray<string>): TUnitIndex;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.Contract;

function CountOf(const AItems: TArray<Integer>; AValue: Integer): Integer;
var
  mItem: Integer;
begin
  Result := 0;
  for mItem in AItems do
  begin
    if mItem = AValue then
    begin
      Inc(Result);
    end;
  end;
end;

function UsesUnit(const AName: string; const AInterface, AImplementation: TArray<string>): TUnitIndex;
begin
  Result := Default(TUnitIndex);
  Result.UnitName := AName;
  Result.FileName := 'C:\Projekt\' + StringReplace(AName, '.', '\', [rfReplaceAll]) + '.pas';
  Result.Hash := AName + '|' + string.Join(',', AInterface) + '|' + string.Join(',', AImplementation);
  Result.InterfaceUses := AInterface;
  Result.ImplementationUses := AImplementation;
end;

function Names(AGraph: TUsesGraph; const ANodes: TArray<Integer>): string;
var
  mNode: Integer;
begin
  Result := '';
  for mNode in ANodes do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + AGraph.Node(mNode).UnitName;
  end;
end;

function NewGraph(const AUnits: TArray<TUnitIndex>): TUsesGraph;
begin
  Result := TUsesGraph.Create(AUnits, TUsesGraphOptions.Default);
end;

{ TUsesGraphTests }

procedure TUsesGraphTests.FindsCycleOverThreeUnitsWithPath;
var
  mGraph: TUsesGraph;
  mCycles: TArray<TUsesCycle>;
  mText: string;
begin
  // A → B (interface), B → C (implementation), C → A (interface), dazu D außerhalb.
  mGraph := NewGraph([UsesUnit('A', ['B'], nil), UsesUnit('B', nil, ['C']), UsesUnit('C', ['A'], nil),
    UsesUnit('D', ['A'], nil)]);
  try
    mCycles := mGraph.AllCycles;
    Assert.AreEqual(1, Integer(Length(mCycles)));
    mText := mGraph.Describe(mCycles[0].Edges);
    Assert.AreEqual('A → B → C → A', mText);
    Assert.AreEqual('A,B,C', Names(mGraph, mCycles[0].Component));
    Assert.IsFalse(mCycles[0].InterfaceOnly, 'B → C steht im implementation');
    Assert.AreEqual(Ord(TUsesSection.Implementation_), Ord(mCycles[0].Edges[1].Section));
    Assert.AreEqual(0, Integer(Length(mGraph.Cycles(cInterfaceUsesOnly))), 'kein Compilerfehler');
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.InterfaceCycleIsCompilerError;
var
  mGraph: TUsesGraph;
  mCycles: TArray<TUsesCycle>;
begin
  mGraph := NewGraph([UsesUnit('X', ['Y'], nil), UsesUnit('Y', ['X'], nil)]);
  try
    mCycles := mGraph.Cycles(cInterfaceUsesOnly);
    Assert.AreEqual(1, Integer(Length(mCycles)));
    Assert.IsTrue(mCycles[0].InterfaceOnly);
    Assert.AreEqual('X,Y', Names(mGraph, mCycles[0].Units));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.AllCyclesListsErrorsFirstWithoutRepeating;
var
  mGraph: TUsesGraph;
  mCycles: TArray<TUsesCycle>;
begin
  // X ↔ Y nur interface (Fehler); P → Q → P über implementation; X, Y tauchen kein zweites Mal auf.
  mGraph := NewGraph([UsesUnit('X', ['Y'], nil), UsesUnit('Y', ['X'], nil), UsesUnit('P', ['Q'], nil),
    UsesUnit('Q', nil, ['P'])]);
  try
    mCycles := mGraph.AllCycles;
    Assert.AreEqual(2, Integer(Length(mCycles)));
    Assert.IsTrue(mCycles[0].InterfaceOnly);
    Assert.AreEqual('X,Y', Names(mGraph, mCycles[0].Component));
    Assert.IsFalse(mCycles[1].InterfaceOnly);
    Assert.AreEqual('P,Q', Names(mGraph, mCycles[1].Component));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.SelfUseIsCycle;
var
  mGraph: TUsesGraph;
  mCycles: TArray<TUsesCycle>;
begin
  mGraph := NewGraph([UsesUnit('S', nil, ['S'])]);
  try
    mCycles := mGraph.AllCycles;
    Assert.AreEqual(1, Integer(Length(mCycles)));
    Assert.AreEqual('S → S', mGraph.Describe(mCycles[0].Edges));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.ShortestPathPrefersEarlierEntry;
var
  mGraph: TUsesGraph;
  mPath: TUsesEdges;
begin
  // A → B → D und A → C → D gleich lang: B steht im uses zuerst. A → E → F → D ist länger.
  mGraph := NewGraph([UsesUnit('A', ['E', 'B'], ['C']), UsesUnit('B', ['D'], nil), UsesUnit('C', ['D'], nil),
    UsesUnit('D', nil, nil), UsesUnit('E', ['F'], nil), UsesUnit('F', ['D'], nil)]);
  try
    mPath := mGraph.Path(mGraph.IndexOf('A'), mGraph.IndexOf('D'), cAllUsesSections);
    Assert.AreEqual('A → B → D', mGraph.Describe(mPath));
    mPath := mGraph.Path(mGraph.IndexOf('A'), mGraph.IndexOf('C'), cInterfaceUsesOnly);
    Assert.AreEqual(0, Integer(Length(mPath)), 'A → C nur über implementation');
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.NoPathGivesEmptyResult;
var
  mGraph: TUsesGraph;
begin
  mGraph := NewGraph([UsesUnit('A', ['B'], nil), UsesUnit('B', nil, nil)]);
  try
    Assert.AreEqual(0, Integer(Length(mGraph.Path(mGraph.IndexOf('B'), mGraph.IndexOf('A'), cAllUsesSections))));
    Assert.AreEqual(0, Integer(Length(mGraph.Path(mGraph.IndexOf('A'), mGraph.IndexOf('A'), cAllUsesSections))));
    Assert.AreEqual(0, Integer(Length(mGraph.Path(mGraph.IndexOf('A'), -1, cAllUsesSections))));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.TransitiveDependenciesAndDependents;
var
  mGraph: TUsesGraph;
begin
  mGraph := NewGraph([UsesUnit('App', ['Ui'], ['Data']), UsesUnit('Ui', ['Core'], nil), UsesUnit('Data', nil, ['Core']),
    UsesUnit('Core', nil, nil)]);
  try
    Assert.AreEqual('Core,Data,Ui', Names(mGraph, mGraph.Dependencies(mGraph.IndexOf('App'), cAllUsesSections)));
    Assert.AreEqual('Core,Ui', Names(mGraph, mGraph.Dependencies(mGraph.IndexOf('App'), cInterfaceUsesOnly)));
    Assert.AreEqual('App,Data,Ui', Names(mGraph, mGraph.Dependents(mGraph.IndexOf('Core'), cAllUsesSections)));
    Assert.AreEqual('Data,Ui', Names(mGraph, mGraph.DirectDependents(mGraph.IndexOf('Core'), cAllUsesSections)));
    Assert.AreEqual('Ui', Names(mGraph, mGraph.DirectDependencies(mGraph.IndexOf('App'), cInterfaceUsesOnly)));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.RecompileSetFollowsInterfaceUses;
var
  mGraph: TUsesGraph;
begin
  // Y verwendet X im interface, Z verwendet Y im implementation, W verwendet Z im interface:
  // Ändert sich X, werden Y (direkt) und Z (über Ys Schnittstelle) übersetzt, W nicht.
  mGraph := NewGraph([UsesUnit('X', nil, nil), UsesUnit('Y', ['X'], nil), UsesUnit('Z', nil, ['Y']),
    UsesUnit('W', ['Z'], nil), UsesUnit('V', nil, ['X'])]);
  try
    Assert.AreEqual('V,Y,Z', Names(mGraph, mGraph.RecompileSet(mGraph.IndexOf('X'))));
    Assert.AreEqual('W', Names(mGraph, mGraph.RecompileSet(mGraph.IndexOf('Z'))));
    Assert.AreEqual(3, mGraph.RecompileCount(mGraph.IndexOf('X')));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.VisibleInterfacesInvertRecompileSet;
var
  mGraph: TUsesGraph;
  mNode, mOther: Integer;
begin
  // Wie RecompileSetFollowsInterfaceUses: Z sieht Y direkt und über Ys interface-uses auch X; W sieht Z, aber nicht
  // Y, weil Z es nur im implementation verwendet (#3957).
  mGraph := NewGraph([UsesUnit('X', nil, nil), UsesUnit('Y', ['X'], nil), UsesUnit('Z', nil, ['Y']),
    UsesUnit('W', ['Z'], nil), UsesUnit('V', nil, ['X'])]);
  try
    Assert.AreEqual('X,Y', Names(mGraph, mGraph.VisibleInterfaces(mGraph.IndexOf('Z'))));
    Assert.AreEqual('Z', Names(mGraph, mGraph.VisibleInterfaces(mGraph.IndexOf('W'))));
    Assert.AreEqual('', Names(mGraph, mGraph.VisibleInterfaces(mGraph.IndexOf('X'))));
    // Umkehrung: A sieht das interface von B genau dann, wenn A zu RecompileSet(B) gehört.
    for mNode := 0 to mGraph.NodeCount - 1 do
    begin
      for mOther := 0 to mGraph.NodeCount - 1 do
      begin
        Assert.AreEqual(CountOf(mGraph.RecompileSet(mOther), mNode) > 0,
          CountOf(mGraph.VisibleInterfaces(mNode), mOther) > 0);
      end;
    end;
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.InitializationOrderIsDepthFirst;
var
  mGraph: TUsesGraph;
  mUnits: TArray<TUnitIndex>;
begin
  mUnits := [UsesUnit('P', nil, ['A', 'B']), UsesUnit('A', ['C'], ['B']), UsesUnit('B', nil, nil),
    UsesUnit('C', nil, nil)];
  mUnits[0].FileName := 'C:\Projekt\P.dpr';
  mUnits[1].HasInitialization := True;
  mUnits[2].HasInitialization := True;
  mGraph := NewGraph(mUnits);
  try
    Assert.IsTrue(mGraph.Node(mGraph.IndexOf('P')).IsProgram);
    Assert.AreEqual('C,B,A,P', Names(mGraph, mGraph.InitializationOrder(mGraph.IndexOf('P'), False)));
    Assert.AreEqual('B,A', Names(mGraph, mGraph.InitializationOrder(mGraph.IndexOf('P'), True)));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.ResolvesNamesWithoutNamespace;
var
  mGraph: TUsesGraph;
  mOptions: TUsesGraphOptions;
begin
  mOptions := TUsesGraphOptions.Default;
  mOptions.Namespaces := ['System', 'Vcl'];
  mGraph := TUsesGraph.Create([UsesUnit('Main', ['SysUtils', 'Forms'], nil), UsesUnit('System.SysUtils', nil, nil),
    UsesUnit('Vcl.Forms', nil, nil)], mOptions);
  try
    Assert.AreEqual('System.SysUtils,Vcl.Forms',
      Names(mGraph, mGraph.DirectDependencies(mGraph.IndexOf('Main'), cAllUsesSections)));
    Assert.AreEqual(mGraph.IndexOf('Vcl.Forms'), mGraph.IndexOf('Forms'));
    Assert.AreEqual('SysUtils', mGraph.Node(mGraph.IndexOf('Main')).Outgoing[0].Name, 'Name wie im uses');
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.LibraryUnitsOnlyOnRequest;
var
  mGraph: TUsesGraph;
  mOptions: TUsesGraphOptions;
  mUnits: TArray<TUnitIndex>;
begin
  mUnits := [UsesUnit('Main', ['Lib'], nil), UsesUnit('Lib', nil, nil)];
  mUnits[1].Library_ := True;
  mGraph := NewGraph(mUnits);
  try
    Assert.AreEqual(1, mGraph.ActiveCount);
    Assert.AreEqual(0, mGraph.EdgeCount);
  finally
    mGraph.Free;
  end;
  mOptions := TUsesGraphOptions.Default;
  mOptions.IncludeLibrary := True;
  mGraph := TUsesGraph.Create(mUnits, mOptions);
  try
    Assert.AreEqual(2, mGraph.ActiveCount);
    Assert.AreEqual(1, mGraph.EdgeCount);
    Assert.IsTrue(mGraph.Node(mGraph.IndexOf('Lib')).Library_);
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.ExcludeMatchesNameOrPath;
var
  mGraph: TUsesGraph;
  mOptions: TUsesGraphOptions;
  mUnits: TArray<TUnitIndex>;
begin
  mUnits := [UsesUnit('Main', ['Kern'], nil), UsesUnit('Kern', nil, nil), UsesUnit('Kern.Tests', ['Kern'], nil),
    UsesUnit('Hilfe', nil, nil)];
  mUnits[3].FileName := 'C:\Projekt\Werkzeuge\Hilfe.pas';
  mOptions := TUsesGraphOptions.Default;
  mOptions.Root := 'C:\Projekt';
  mOptions.Exclude := ['*.Tests', 'Werkzeuge/**'];
  mGraph := TUsesGraph.Create(mUnits, mOptions);
  try
    Assert.AreEqual('Kern,Main', Names(mGraph, mGraph.SortedNodes));
    Assert.AreEqual('Main', Names(mGraph, mGraph.DirectDependents(mGraph.IndexOf('Kern'), cAllUsesSections)));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.UpdateReplacesOnlyChangedUnit;
var
  mGraph: TUsesGraph;
  mChanged: TUnitIndex;
begin
  mGraph := NewGraph([UsesUnit('A', ['B'], nil), UsesUnit('B', nil, nil), UsesUnit('C', nil, nil)]);
  try
    mChanged := UsesUnit('A', nil, ['C']);
    Assert.IsTrue(mGraph.Update(mChanged));
    Assert.AreEqual('C', Names(mGraph, mGraph.DirectDependencies(mGraph.IndexOf('A'), cAllUsesSections)));
    Assert.AreEqual('', Names(mGraph, mGraph.DirectDependents(mGraph.IndexOf('B'), cAllUsesSections)));
    Assert.AreEqual('A', Names(mGraph, mGraph.DirectDependents(mGraph.IndexOf('C'), cAllUsesSections)));
    Assert.AreEqual(3, mGraph.NodeCount, 'gleiche Knotennummern');
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.NewUnitResolvesWaitingEdges;
var
  mGraph: TUsesGraph;
begin
  mGraph := NewGraph([UsesUnit('A', ['B'], nil)]);
  try
    Assert.AreEqual(0, mGraph.EdgeCount, 'B fehlt noch');
    mGraph.Update(UsesUnit('B', nil, nil));
    Assert.AreEqual(1, mGraph.EdgeCount);
    Assert.AreEqual('A', Names(mGraph, mGraph.DirectDependents(mGraph.IndexOf('B'), cAllUsesSections)));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.RemoveLeavesEdgesOpen;
var
  mGraph: TUsesGraph;
begin
  mGraph := NewGraph([UsesUnit('A', ['B'], nil), UsesUnit('B', nil, nil)]);
  try
    mGraph.Remove(mGraph.Node(mGraph.IndexOf('B')).FileName);
    Assert.AreEqual(-1, mGraph.IndexOf('B'));
    Assert.AreEqual(1, mGraph.ActiveCount);
    Assert.AreEqual(0, mGraph.EdgeCount);
    // Kommt B zurück, gilt die Kante wieder.
    mGraph.Update(UsesUnit('B', nil, nil));
    Assert.AreEqual(1, mGraph.EdgeCount);
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.SynchronizeAddsChangesAndRemoves;
var
  mGraph: TUsesGraph;
begin
  mGraph := NewGraph([UsesUnit('A', ['B'], nil), UsesUnit('B', nil, nil), UsesUnit('C', nil, nil)]);
  try
    Assert.AreEqual(0, mGraph.Synchronize([UsesUnit('A', ['B'], nil), UsesUnit('B', nil, nil),
      UsesUnit('C', nil, nil)]), 'unverändert');
    // A geändert, C entfernt, D neu.
    Assert.AreEqual(3, mGraph.Synchronize([UsesUnit('A', ['B', 'D'], nil), UsesUnit('B', nil, nil),
      UsesUnit('D', nil, nil)]));
    Assert.AreEqual('A,B,D', Names(mGraph, mGraph.SortedNodes));
    Assert.AreEqual('B,D', Names(mGraph, mGraph.DirectDependencies(mGraph.IndexOf('A'), cAllUsesSections)));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.ResultsAreDeterministic;
var
  mFirst, mSecond: TUsesGraph;
  mUnits, mReversed: TArray<TUnitIndex>;
  mIndex: Integer;
begin
  mUnits := [UsesUnit('M', ['N'], nil), UsesUnit('N', nil, ['O']), UsesUnit('O', ['M'], nil),
    UsesUnit('K', nil, ['L']), UsesUnit('L', ['K'], nil)];
  SetLength(mReversed, Length(mUnits));
  for mIndex := 0 to High(mUnits) do
  begin
    mReversed[High(mUnits) - mIndex] := mUnits[mIndex];
  end;
  mFirst := NewGraph(mUnits);
  mSecond := NewGraph(mReversed);
  try
    Assert.AreEqual(Integer(Length(mFirst.AllCycles)), Integer(Length(mSecond.AllCycles)));
    for mIndex := 0 to High(mFirst.AllCycles) do
    begin
      Assert.AreEqual(mFirst.Describe(mFirst.AllCycles[mIndex].Edges),
        mSecond.Describe(mSecond.AllCycles[mIndex].Edges));
    end;
  finally
    mSecond.Free;
    mFirst.Free;
  end;
end;

procedure TUsesGraphTests.TwoThousandUnitsAreFast;
var
  mUnits: TArray<TUnitIndex>;
  mIndex: Integer;
  mGraph: TUsesGraph;
  mWatch: TStopwatch;
begin
  // Ring über 2000 Units mit Querverweisen: Aufbau, Zyklen und Neuübersetzung zusammen deutlich unter 2 s.
  SetLength(mUnits, 2000);
  for mIndex := 0 to High(mUnits) do
  begin
    mUnits[mIndex] := UsesUnit(Format('U%.4d', [mIndex]), [Format('U%.4d', [(mIndex + 1) mod 2000])],
      [Format('U%.4d', [(mIndex * 7) mod 2000]), Format('U%.4d', [(mIndex * 13 + 5) mod 2000])]);
  end;
  mWatch := TStopwatch.StartNew;
  mGraph := NewGraph(mUnits);
  try
    Assert.AreEqual(1, Integer(Length(mGraph.AllCycles)));
    Assert.AreEqual(1999, Integer(Length(mGraph.RecompileSet(0))));
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 2000, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  finally
    mGraph.Free;
  end;
end;

/// <summary>Kanten des Graphen als Text, Unit für Unit nach Name: "A&gt;B,C&lt;D;…".</summary>
function EdgeText(AGraph: TUsesGraph): string;
var
  mNode: Integer;
begin
  Result := '';
  for mNode in AGraph.SortedNodes do
  begin
    Result := Result + AGraph.Node(mNode).UnitName + '>' +
      Names(AGraph, AGraph.DirectDependencies(mNode, cAllUsesSections)) + '<' +
      Names(AGraph, AGraph.DirectDependents(mNode, cAllUsesSections)) + ';';
  end;
end;

procedure TUsesGraphTests.LoadMatchesIncrementalUpdates;
var
  mUnits: TArray<TUnitIndex>;
  mLoaded, mStepwise: TUsesGraph;
  mUnit: TUnitIndex;
  mOptions: TUsesGraphOptions;
begin
  // Mit Namensraum (SysUtils → System.SysUtils), Zyklus, fehlender Unit und Ziel, das erst später kommt.
  mUnits := TArray<TUnitIndex>.Create(UsesUnit('App.Main', ['SysUtils', 'App.Data'], ['App.Fehlt']),
    UsesUnit('App.Data', ['System.SysUtils'], ['App.Main']), UsesUnit('App.Tools', nil, ['App.Data', 'SysUtils']),
    UsesUnit('System.SysUtils', nil, nil));
  mOptions := TUsesGraphOptions.Default;
  mOptions.Namespaces := ['System'];
  mLoaded := TUsesGraph.Create(mUnits, mOptions);
  try
    mStepwise := TUsesGraph.Create(mOptions);
    try
      for mUnit in mUnits do
      begin
        mStepwise.Update(mUnit);
      end;
      Assert.AreEqual(EdgeText(mStepwise), EdgeText(mLoaded));
      Assert.AreEqual(mStepwise.EdgeCount, mLoaded.EdgeCount);
      // Die offene Kante wartet weiter: Kommt App.Fehlt, verbindet sie sich.
      mLoaded.Update(UsesUnit('App.Fehlt', nil, nil));
      Assert.AreEqual('App.Main', Names(mLoaded, mLoaded.DirectDependents(mLoaded.IndexOf('App.Fehlt'),
        cAllUsesSections)));
    finally
      mStepwise.Free;
    end;
  finally
    mLoaded.Free;
  end;
end;

procedure TUsesGraphTests.LateCommonUnitsAreFast;
var
  mUnits: TArray<TUnitIndex>;
  mIndex, mCommon: Integer;
  mUses: TArray<string>;
  mGraph: TUsesGraph;
  mWatch: TStopwatch;
begin
  // 3000 Units verwenden je 40 gemeinsame Units und 20 Namen ohne Treffer (RTL ohne Bibliothek); die
  // gemeinsamen Units stehen am Ende der Liste.
  SetLength(mUnits, 3040);
  for mIndex := 0 to 2999 do
  begin
    mUses := nil;
    SetLength(mUses, 60);
    for mCommon := 0 to 39 do
    begin
      mUses[mCommon] := Format('Common%.2d', [mCommon]);
    end;
    for mCommon := 0 to 19 do
    begin
      mUses[40 + mCommon] := Format('Rtl%.2d', [mCommon]);
    end;
    mUnits[mIndex] := UsesUnit(Format('U%.4d', [mIndex]), mUses, nil);
  end;
  for mCommon := 0 to 39 do
  begin
    mUnits[3000 + mCommon] := UsesUnit(Format('Common%.2d', [mCommon]), nil, nil);
  end;
  mWatch := TStopwatch.StartNew;
  mGraph := NewGraph(mUnits);
  try
    Assert.AreEqual(3000 * 40, mGraph.EdgeCount);
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 2000, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.RemoveKeepsEdgeToOtherFileOfSameUnit;
var
  mGraph: TUsesGraph;
  mSecond: TUnitIndex;
begin
  mSecond := UsesUnit('B', nil, nil);
  mSecond.FileName := 'C:\Kopie\B.pas';
  mGraph := NewGraph([UsesUnit('A', ['B'], nil), UsesUnit('B', nil, nil), mSecond]);
  try
    Assert.AreEqual(1, mGraph.EdgeCount);
    mGraph.Remove(mSecond.FileName);
    Assert.AreEqual(1, mGraph.EdgeCount, 'die andere Datei gibt es noch');
    Assert.AreEqual('A', Names(mGraph, mGraph.DirectDependents(mGraph.IndexOf('B'), cAllUsesSections)));
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.NewUnitTakesOverTheNameFromTheOldTarget;
var
  mUnits: TArray<TUnitIndex>;
  mFresh, mGraph: TUsesGraph;
  mOptions: TUsesGraphOptions;
  mUnit: TUnitIndex;
begin
  // Forms meint zuerst FMX.Forms, dann Vcl.Forms (früherer Namensraum), zuletzt die Unit Forms selbst.
  mOptions := TUsesGraphOptions.Default;
  mOptions.Namespaces := ['Vcl', 'FMX'];
  mUnits := TArray<TUnitIndex>.Create(UsesUnit('Main', ['Forms'], ['FMX.Forms']), UsesUnit('FMX.Forms', nil, nil));
  mGraph := TUsesGraph.Create(mUnits, mOptions);
  try
    for mUnit in TArray<TUnitIndex>.Create(UsesUnit('Vcl.Forms', nil, nil), UsesUnit('Forms', nil, nil)) do
    begin
      mGraph.Update(mUnit);
      mUnits := mUnits + [mUnit];
      mFresh := TUsesGraph.Create(mUnits, mOptions);
      try
        Assert.AreEqual(EdgeText(mFresh), EdgeText(mGraph), mUnit.UnitName);
      finally
        mFresh.Free;
      end;
    end;
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.NewFileOfSameUnitTakesOverTheEdge;
var
  mGraph: TUsesGraph;
  mCopy: TUnitIndex;
begin
  mGraph := NewGraph([UsesUnit('Main', ['Tools'], nil), UsesUnit('Tools', nil, nil)]);
  try
    mCopy := UsesUnit('Tools', nil, nil);
    mCopy.FileName := 'C:\Projekt\Kopie\Tools.pas';
    mGraph.Update(mCopy);
    Assert.AreEqual(mGraph.IndexOfFile(mCopy.FileName), mGraph.Node(mGraph.IndexOf('Main')).Outgoing[0].Target);
    Assert.AreEqual(1, mGraph.EdgeCount);
  finally
    mGraph.Free;
  end;
end;

procedure TUsesGraphTests.AllCyclesShowsTheWayBetweenTwoInterfaceCycles;
var
  mGraph: TUsesGraph;
  mCycles: TArray<TUsesCycle>;
begin
  // A ↔ B und C ↔ D nur interface; A → C und D → B im implementation verbinden beide zu einem weiteren Zyklus.
  mGraph := NewGraph([UsesUnit('A', ['B'], ['C']), UsesUnit('B', ['A'], nil), UsesUnit('C', ['D'], nil),
    UsesUnit('D', ['C'], ['B'])]);
  try
    mCycles := mGraph.AllCycles;
    Assert.AreEqual(3, Integer(Length(mCycles)));
    Assert.AreEqual('A → B → A', mGraph.Describe(mCycles[0].Edges));
    Assert.AreEqual('C → D → C', mGraph.Describe(mCycles[1].Edges));
    Assert.IsFalse(mCycles[2].InterfaceOnly, 'nicht noch einmal der interface-Zyklus');
    Assert.AreEqual('A → C → D → B → A', mGraph.Describe(mCycles[2].Edges));
    Assert.AreEqual('A,C,D,B', Names(mGraph, mCycles[2].Units));
    Assert.AreEqual('A,B,C,D', Names(mGraph, mCycles[2].Component));
  finally
    mGraph.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TUsesGraphTests);

end.
