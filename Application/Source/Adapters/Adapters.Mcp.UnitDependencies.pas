/// <summary>Adapter zwischen Mcp und dem Host: get_unit_dependencies liest den Uses-Graphen der Gruppe.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: get_unit_dependencies (#64) fragt uses, Nutzer und Zyklen einer Unit über
/// IMcpUnitDependencies ab, der Host liest sie aus dem gemeinsamen Uses-Graphen (#268). Erzeugt nur in Shell.* und in
/// Tests.</remarks>
unit Adapters.Mcp.UnitDependencies;

interface

uses
  Atlas.Common.Architecture.UsesService,
  Mcp.Contract.UnitDependencies;

type
  /// <summary>IMcpUnitDependencies über TUsesGraphService.</summary>
  TMcpUnitDependenciesAdapter = class(TInterfacedObject, IMcpUnitDependencies)
  private
    FUsesGraph: TUsesGraphService;
  public
    /// <summary>Liest AUsesGraph (gehört dem Aufrufer).</summary>
    constructor Create(AUsesGraph: TUsesGraphService);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(AUsesGraph: TUsesGraphService): IMcpUnitDependencies; static;
    /// <inheritdoc/>
    function TryRead(const AQuery: TMcpUnitDependencyQuery; out ADependencies: TMcpUnitDependencies): Boolean;
  end;

implementation

uses
  Atlas.Common.Architecture.UsesGraph;

/// <summary>Knoten der Unit AUnit (Name oder absoluter Pfad); -1, wenn sie nicht im Graphen steht.</summary>
function NodeOf(AGraph: TUsesGraph; const AUnit: string): Integer;
begin
  Result := AGraph.IndexOf(AUnit);
  if Result < 0 then
  begin
    Result := AGraph.IndexOfFile(AUnit);
  end;
  if (Result >= 0) and not AGraph.Node(Result).Active then
  begin
    Result := -1;
  end;
end;

/// <summary>Namen der Knoten ANodes.</summary>
function NamesOf(AGraph: TUsesGraph; const ANodes: TArray<Integer>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANodes));
  for mIndex := 0 to High(ANodes) do
  begin
    Result[mIndex] := AGraph.Node(ANodes[mIndex]).UnitName;
  end;
end;

/// <summary>uses-Eintrag AEdge aus Sicht der Unit auf der anderen Seite, AOther.</summary>
function EntryOf(AGraph: TUsesGraph; const AEdge: TUsesEdge; AOther: Integer): TMcpUsesEntry;
begin
  Result.UnitName := AGraph.Node(AOther).UnitName;
  Result.InInterface := AEdge.Section = TUsesSection.Interface_;
end;

/// <summary>uses-Einträge von ANode.</summary>
function UsesOf(AGraph: TUsesGraph; const ANode: TUsesNode): TArray<TMcpUsesEntry>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANode.Outgoing));
  for mIndex := 0 to High(ANode.Outgoing) do
  begin
    Result[mIndex] := EntryOf(AGraph, ANode.Outgoing[mIndex], ANode.Outgoing[mIndex].Target);
  end;
end;

/// <summary>Einträge anderer Units auf ANode.</summary>
function UsersOf(AGraph: TUsesGraph; const ANode: TUsesNode): TArray<TMcpUsesEntry>;
var
  mIndex: Integer;
  mRef: TUsesEdgeRef;
begin
  Result := nil;
  SetLength(Result, Length(ANode.Incoming));
  for mIndex := 0 to High(ANode.Incoming) do
  begin
    mRef := ANode.Incoming[mIndex];
    Result[mIndex] := EntryOf(AGraph, AGraph.Node(mRef.Source).Outgoing[mRef.Item], mRef.Source);
  end;
end;

/// <summary>Kürzester Weg über AEdge zurück zu ihrer Quelle, zuerst nur über interface-uses; False ohne.</summary>
function CycleOver(AGraph: TUsesGraph; const AEdge: TUsesEdge; out ACycle: TMcpUsesCycle): Boolean;
var
  mBack: TUsesEdges;
  mEdge: TUsesEdge;
begin
  ACycle := Default(TMcpUsesCycle);
  mBack := nil;
  if AEdge.Section = TUsesSection.Interface_ then
  begin
    mBack := AGraph.Path(AEdge.Target, AEdge.Source, cInterfaceUsesOnly);
    ACycle.InterfaceOnly := mBack <> nil;
  end;
  if mBack = nil then
  begin
    mBack := AGraph.Path(AEdge.Target, AEdge.Source, cAllUsesSections);
  end;
  Result := mBack <> nil;
  if Result then
  begin
    ACycle.Path := NamesOf(AGraph, TArray<Integer>.Create(AEdge.Source, AEdge.Target));
    for mEdge in mBack do
    begin
      ACycle.Path := ACycle.Path + [AGraph.Node(mEdge.Target).UnitName];
    end;
  end;
end;

/// <summary>Die Kante AIndex führt als erste in AEdges zu ihrem Ziel.</summary>
function IsFirstToTarget(const AEdges: TUsesEdges; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AIndex - 1 do
  begin
    if AEdges[mIndex].Target = AEdges[AIndex].Target then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Zyklen durch ANode, je verwendeter Unit höchstens einer.</summary>
function CyclesOf(AGraph: TUsesGraph; const ANode: TUsesNode): TArray<TMcpUsesCycle>;
var
  mIndex: Integer;
  mCycle: TMcpUsesCycle;
begin
  Result := nil;
  for mIndex := 0 to High(ANode.Outgoing) do
  begin
    if IsFirstToTarget(ANode.Outgoing, mIndex) and CycleOver(AGraph, ANode.Outgoing[mIndex], mCycle) then
    begin
      Result := Result + [mCycle];
    end;
  end;
end;

/// <summary>Abhängigkeiten des Knotens ANode nach AQuery.</summary>
function DependenciesOf(AGraph: TUsesGraph; ANode: Integer; const AQuery: TMcpUnitDependencyQuery):
  TMcpUnitDependencies;
var
  mNode: TUsesNode;
begin
  Result := Default(TMcpUnitDependencies);
  mNode := AGraph.Node(ANode);
  Result.UnitName := mNode.UnitName;
  Result.FileName := mNode.FileName;
  if AQuery.WantsUses then
  begin
    Result.Uses_ := UsesOf(AGraph, mNode);
    if AQuery.Transitive then
    begin
      Result.AllUses := NamesOf(AGraph, AGraph.Dependencies(ANode, cAllUsesSections));
    end;
  end;
  if AQuery.WantsUsedBy then
  begin
    Result.UsedBy := UsersOf(AGraph, mNode);
    if AQuery.Transitive then
    begin
      Result.AllUsedBy := NamesOf(AGraph, AGraph.Dependents(ANode, cAllUsesSections));
    end;
  end;
  Result.Cycles := CyclesOf(AGraph, mNode);
end;

{ TMcpUnitDependenciesAdapter }

constructor TMcpUnitDependenciesAdapter.Create(AUsesGraph: TUsesGraphService);
begin
  inherited Create;
  FUsesGraph := AUsesGraph;
end;

class function TMcpUnitDependenciesAdapter.New(AUsesGraph: TUsesGraphService): IMcpUnitDependencies;
begin
  Result := TMcpUnitDependenciesAdapter.Create(AUsesGraph);
end;

function TMcpUnitDependenciesAdapter.TryRead(const AQuery: TMcpUnitDependencyQuery;
  out ADependencies: TMcpUnitDependencies): Boolean;
var
  mQuery: TMcpUnitDependencyQuery;
  mFound: TMcpUnitDependencies;
  mKnown: Boolean;
begin
  mQuery := AQuery;
  mFound := Default(TMcpUnitDependencies);
  mKnown := False;
  FUsesGraph.Read(
    procedure(const AGraph: TUsesGraph)
    var
      mNode: Integer;
    begin
      mNode := NodeOf(AGraph, mQuery.UnitName);
      mKnown := mNode >= 0;
      if mKnown then
      begin
        mFound := DependenciesOf(AGraph, mNode, mQuery);
      end;
    end);
  ADependencies := mFound;
  Result := mKnown;
end;

end.
