unit Atlas.IDE.Analysis.UnitRelations.Providers.Rules;

// IAtlasUnitRelationsRules (#3093) über TAtlasUnitRelationsModel, TAtlasUnitRelationsCommands,
// TAtlasInterfaceCostModel und TAtlasUnitRelationsPlan, dazu IAtlasUnitRelationsCache über
// TAtlasUnitRelationsCache: So fragt das Fenster „Unit-Beziehungen“ die Logik, ohne sie selbst einzubinden.
// Erzeugt von der Shell.

interface

uses
  Atlas.IDE.Analysis.UnitRelations.Contract;

type
  TAtlasUnitRelationsRules = class(TInterfacedObject, IAtlasUnitRelationsRules)
  public
    function Parse(const AJson: string; out ARelations: TAtlasUnitRelations): Boolean;
    function Arguments(const AUri: string; AAllLevels: Boolean): string;
    function MoveArguments(const AUri, AUnit: string; AToInterface: Boolean): string;
    function RemoveArguments(const AUri, AUnit: string): string;
    function CostArguments(const AUri: string): string;
    function ParseCost(const AJson: string; out ACost: TAtlasInterfaceCost): Boolean;
    function InInterfacePart(AIsUnit, APastInterface, APastImplementation: Boolean): Boolean;
    function CostVisible(AEnabled, AInInterface: Boolean; const ACost: TAtlasInterfaceCost): Boolean;
    function CostUnitList(const ACost: TAtlasInterfaceCost; out AMore: Integer): string;
    function IsPascalFile(const AFileName: string): Boolean;
    function HasInterfaceCost(const AFileName: string): Boolean;
    function PinHolds(const APinned, AEditor, APinnedEditor: string): Boolean;
    function Step(const ATarget, ACurrent: string; AShownMessage, APending: Boolean;
      ASinceMs: UInt64): TAtlasUnitRelationsStep;
    function AskedAfterChange(ANowMs: UInt64): UInt64;
    function CostAskedWhilePending(ANowMs: UInt64): UInt64;
    function CostDue(AInInterface, APending: Boolean; ASinceMs: UInt64; AInFront: Boolean): Boolean;
    function DependentTarget(const ARelation: TAtlasUnitRelation; out AFileName: string; out ALine,
      ACharacter: Integer): Boolean;
    function NewCache: IAtlasUnitRelationsCache;
  end;

implementation

uses
  Atlas.IDE.Analysis.UnitRelations.Model,
  Atlas.IDE.Analysis.UnitRelations.InterfaceCost,
  Atlas.IDE.Analysis.UnitRelations.Plan;

type
  TCache = class(TInterfacedObject, IAtlasUnitRelationsCache)
  private
    FCache: TAtlasUnitRelationsCache;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(const AFileName: string; AAllLevels: Boolean; const AJson: string);
    function TryGet(const AFileName: string; AAllLevels: Boolean; out AJson: string): Boolean;
    procedure Clear;
    function Count: Integer;
  end;

{ TCache }

constructor TCache.Create;
begin
  inherited Create;
  FCache := TAtlasUnitRelationsCache.Create;
end;

destructor TCache.Destroy;
begin
  FCache.Free;
  inherited Destroy;
end;

procedure TCache.Put(const AFileName: string; AAllLevels: Boolean; const AJson: string);
begin
  FCache.Put(AFileName, AAllLevels, AJson);
end;

function TCache.TryGet(const AFileName: string; AAllLevels: Boolean; out AJson: string): Boolean;
begin
  Result := FCache.TryGet(AFileName, AAllLevels, AJson);
end;

procedure TCache.Clear;
begin
  FCache.Clear;
end;

function TCache.Count: Integer;
begin
  Result := FCache.Count;
end;

{ TAtlasUnitRelationsRules }

function TAtlasUnitRelationsRules.Parse(const AJson: string; out ARelations: TAtlasUnitRelations): Boolean;
begin
  Result := TAtlasUnitRelationsModel.Parse(AJson, ARelations);
end;

function TAtlasUnitRelationsRules.Arguments(const AUri: string; AAllLevels: Boolean): string;
begin
  Result := TAtlasUnitRelationsCommands.Arguments(AUri, AAllLevels);
end;

function TAtlasUnitRelationsRules.MoveArguments(const AUri, AUnit: string; AToInterface: Boolean): string;
begin
  Result := TAtlasUnitRelationsCommands.MoveArguments(AUri, AUnit, AToInterface);
end;

function TAtlasUnitRelationsRules.RemoveArguments(const AUri, AUnit: string): string;
begin
  Result := TAtlasUnitRelationsCommands.RemoveArguments(AUri, AUnit);
end;

function TAtlasUnitRelationsRules.CostArguments(const AUri: string): string;
begin
  Result := TAtlasInterfaceCostModel.Arguments(AUri);
end;

function TAtlasUnitRelationsRules.ParseCost(const AJson: string; out ACost: TAtlasInterfaceCost): Boolean;
begin
  Result := TAtlasInterfaceCostModel.Parse(AJson, ACost);
end;

function TAtlasUnitRelationsRules.InInterfacePart(AIsUnit, APastInterface, APastImplementation: Boolean): Boolean;
begin
  Result := TAtlasInterfaceCostModel.InInterfacePart(AIsUnit, APastInterface, APastImplementation);
end;

function TAtlasUnitRelationsRules.CostVisible(AEnabled, AInInterface: Boolean;
  const ACost: TAtlasInterfaceCost): Boolean;
begin
  Result := TAtlasInterfaceCostModel.Visible(AEnabled, AInInterface, ACost);
end;

function TAtlasUnitRelationsRules.CostUnitList(const ACost: TAtlasInterfaceCost; out AMore: Integer): string;
begin
  Result := TAtlasInterfaceCostModel.UnitList(ACost, AMore);
end;

function TAtlasUnitRelationsRules.IsPascalFile(const AFileName: string): Boolean;
begin
  Result := TAtlasUnitRelationsPlan.IsPascalFile(AFileName);
end;

function TAtlasUnitRelationsRules.HasInterfaceCost(const AFileName: string): Boolean;
begin
  Result := TAtlasUnitRelationsPlan.HasInterfaceCost(AFileName);
end;

function TAtlasUnitRelationsRules.PinHolds(const APinned, AEditor, APinnedEditor: string): Boolean;
begin
  Result := TAtlasUnitRelationsPlan.PinHolds(APinned, AEditor, APinnedEditor);
end;

function TAtlasUnitRelationsRules.Step(const ATarget, ACurrent: string; AShownMessage, APending: Boolean;
  ASinceMs: UInt64): TAtlasUnitRelationsStep;
begin
  Result := TAtlasUnitRelationsPlan.Step(ATarget, ACurrent, AShownMessage, APending, ASinceMs);
end;

function TAtlasUnitRelationsRules.AskedAfterChange(ANowMs: UInt64): UInt64;
begin
  Result := TAtlasUnitRelationsPlan.AskedAfterChange(ANowMs);
end;

function TAtlasUnitRelationsRules.CostAskedWhilePending(ANowMs: UInt64): UInt64;
begin
  Result := TAtlasUnitRelationsPlan.CostAskedWhilePending(ANowMs);
end;

function TAtlasUnitRelationsRules.CostDue(AInInterface, APending: Boolean; ASinceMs: UInt64;
  AInFront: Boolean): Boolean;
begin
  Result := TAtlasUnitRelationsPlan.CostDue(AInInterface, APending, ASinceMs, AInFront);
end;

function TAtlasUnitRelationsRules.DependentTarget(const ARelation: TAtlasUnitRelation; out AFileName: string;
  out ALine, ACharacter: Integer): Boolean;
begin
  Result := TAtlasUnitRelationsPlan.DependentTarget(ARelation, AFileName, ALine, ACharacter);
end;

function TAtlasUnitRelationsRules.NewCache: IAtlasUnitRelationsCache;
begin
  Result := TCache.Create;
end;

end.
