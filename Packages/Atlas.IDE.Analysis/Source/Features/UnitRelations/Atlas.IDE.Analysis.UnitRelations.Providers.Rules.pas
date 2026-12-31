/// <summary>IAtlasUnitRelationsRules und IAtlasUnitRelationsCache über die Kernklassen, erzeugt von der
/// Shell.</summary>
/// <remarks>
/// IAtlasUnitRelationsRules (#3093) über TAtlasUnitRelationsModel, TAtlasUnitRelationsCommands,
/// TAtlasInterfaceCostModel und TAtlasUnitRelationsPlan, dazu IAtlasUnitRelationsCache über
/// TAtlasUnitRelationsCache: So fragt das Fenster „Unit-Beziehungen“ die Logik, ohne sie selbst einzubinden.
/// Erzeugt von der Shell.</remarks>
unit Atlas.IDE.Analysis.UnitRelations.Providers.Rules;

interface

uses
  Atlas.IDE.Analysis.UnitRelations.Contract;

type
  TAtlasUnitRelationsRules = class(TInterfacedObject, IAtlasUnitRelationsRules)
  public
    /// <summary>Liest die Antwort von atlas.unitRelations; False bei leerer oder unlesbarer Antwort.</summary>
    function Parse(const AJson: string; out ARelations: TAtlasUnitRelations): Boolean;
    /// <summary>Argumente für atlas.unitRelations (direkt oder alle Ebenen).</summary>
    function Arguments(const AUri: string; AAllLevels: Boolean): string;
    /// <summary>Argumente für atlas.server.moveUses: AUnit ins interface- bzw. implementation-uses
    /// verschieben.</summary>
    function MoveArguments(const AUri, AUnit: string; AToInterface: Boolean): string;
    /// <summary>Argumente für atlas.server.removeUses: AUnit aus uses entfernen.</summary>
    function RemoveArguments(const AUri, AUnit: string): string;
    /// <summary>Argumente für atlas.interfaceCost.</summary>
    function CostArguments(const AUri: string): string;
    /// <summary>Liest die Antwort von atlas.interfaceCost; False bei leerer oder unlesbarer Antwort.</summary>
    function ParseCost(const AJson: string; out ACost: TAtlasInterfaceCost): Boolean;
    /// <summary>True, wenn die Stelle im interface-Teil einer Unit liegt (aus den Antworten auf die
    /// Teilfragen).</summary>
    function InInterfacePart(AIsUnit, APastInterface, APastImplementation: Boolean): Boolean;
    /// <summary>True, wenn das Feld mit den Kosten in der Statusleiste zu sehen sein soll.</summary>
    function CostVisible(AEnabled, AInInterface: Boolean; const ACost: TAtlasInterfaceCost): Boolean;
    /// <summary>Namen der neu zu übersetzenden Units mit Komma; AMore zählt die übrigen.</summary>
    function CostUnitList(const ACost: TAtlasInterfaceCost; out AMore: Integer): string;
    /// <summary>True, wenn das Fenster für AFileName Beziehungen zeigt (.pas, .dpr, .dpk).</summary>
    function IsPascalFile(const AFileName: string): Boolean;
    /// <summary>True, wenn AFileName einen interface-Teil hat (nur .pas).</summary>
    function HasInterfaceCost(const AFileName: string): Boolean;
    /// <summary>True, solange die gewählte Unit APinned gilt (der Editor zeigt noch APinnedEditor).</summary>
    function PinHolds(const APinned, AEditor, APinnedEditor: string): Boolean;
    /// <summary>Nächster Schritt des Takts aus Ziel, gezeigter Datei, Meldung, offener Anfrage und Wartezeit.</summary>
    function Step(const ATarget, ACurrent: string; AShownMessage, APending: Boolean;
      ASinceMs: UInt64): TAtlasUnitRelationsStep;
    /// <summary>Zeitpunkt der letzten Frage nach einer Änderung, so dass der nächste Takt bald fragt.</summary>
    function AskedAfterChange(ANowMs: UInt64): UInt64;
    /// <summary>Zeitpunkt der letzten Kostenfrage nach „rechnet noch“, so dass CostDue später wieder fragt.</summary>
    function CostAskedWhilePending(ANowMs: UInt64): UInt64;
    /// <summary>True, wenn die Kosten jetzt nachgefragt werden sollen.</summary>
    function CostDue(AInInterface, APending: Boolean; ASinceMs: UInt64; AInFront: Boolean): Boolean;
    /// <summary>Sprungziel eines Verwenders: Fundstelle des uses-Eintrags, sonst Anfang der Unit; False ohne
    /// Datei.</summary>
    function DependentTarget(const ARelation: TAtlasUnitRelation; out AFileName: string; out ALine,
      ACharacter: Integer): Boolean;
    /// <summary>Neuer, leerer Speicher für Antworten.</summary>
    function NewCache: IAtlasUnitRelationsCache;
  end;

implementation

uses
  Atlas.IDE.Analysis.UnitRelations.Internals.Model,
  Atlas.IDE.Analysis.UnitRelations.Internals.InterfaceCost,
  Atlas.IDE.Analysis.UnitRelations.Internals.Plan;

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
