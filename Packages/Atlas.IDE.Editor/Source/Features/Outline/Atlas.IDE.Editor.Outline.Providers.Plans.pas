/// <summary>Stellt die Rechnungen der Gliederung als IAtlasOutlinePlans bereit.</summary>
/// <remarks>
/// Die Klassen aus Internals setzen die einzelnen Verträge selbst um; hier entsteht von jeder eine Instanz.</remarks>
unit Atlas.IDE.Editor.Outline.Providers.Plans;

interface

uses
  Atlas.IDE.Editor.Outline.Contract.Bodies,
  Atlas.IDE.Editor.Outline.Contract.Calls,
  Atlas.IDE.Editor.Outline.Contract.Changes,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Contract.Members,
  Atlas.IDE.Editor.Outline.Contract.Structure,
  Atlas.IDE.Editor.Outline.Contract.Plans;

type
  /// <summary>Hält je Rechnung der Gliederung eine Instanz.</summary>
  TAtlasOutlinePlanProvider = class(TInterfacedObject, IAtlasOutlinePlans)
  private
    FBodies: IAtlasOutlineBodyPlan;
    FCalls: IAtlasOutlineCallPlan;
    FChanges: IAtlasOutlineChangePlan;
    FInheritance: IAtlasOutlineInheritedPlan;
    FMembers: IAtlasOutlineMemberPlan;
    FStructure: IAtlasStructurePlan;
  public
    /// <summary>Alle Rechnungen anlegen.</summary>
    constructor Create;
    /// <inheritdoc/>
    function Bodies: IAtlasOutlineBodyPlan;
    /// <inheritdoc/>
    function Calls: IAtlasOutlineCallPlan;
    /// <inheritdoc/>
    function Changes: IAtlasOutlineChangePlan;
    /// <inheritdoc/>
    function Inheritance: IAtlasOutlineInheritedPlan;
    /// <inheritdoc/>
    function Members: IAtlasOutlineMemberPlan;
    /// <inheritdoc/>
    function Structure: IAtlasStructurePlan;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Internals.BodyPlan,
  Atlas.IDE.Editor.Outline.Internals.CallPlan,
  Atlas.IDE.Editor.Outline.Internals.ChangePlan,
  Atlas.IDE.Editor.Outline.Internals.InheritedPlan,
  Atlas.IDE.Editor.Outline.Internals.MemberPlan,
  Atlas.IDE.Editor.Outline.Internals.StructurePlan;

{ TAtlasOutlinePlanProvider }

constructor TAtlasOutlinePlanProvider.Create;
begin
  inherited Create;
  FBodies := TAtlasOutlineBodyPlan.Create;
  FCalls := TAtlasOutlineCallPlan.Create;
  FChanges := TAtlasOutlineChangePlan.Create;
  FInheritance := TAtlasOutlineInheritedPlan.Create;
  FMembers := TAtlasOutlineMemberPlan.Create;
  FStructure := TAtlasStructurePlan.Create;
end;

function TAtlasOutlinePlanProvider.Bodies: IAtlasOutlineBodyPlan;
begin
  Result := FBodies;
end;

function TAtlasOutlinePlanProvider.Calls: IAtlasOutlineCallPlan;
begin
  Result := FCalls;
end;

function TAtlasOutlinePlanProvider.Changes: IAtlasOutlineChangePlan;
begin
  Result := FChanges;
end;

function TAtlasOutlinePlanProvider.Inheritance: IAtlasOutlineInheritedPlan;
begin
  Result := FInheritance;
end;

function TAtlasOutlinePlanProvider.Members: IAtlasOutlineMemberPlan;
begin
  Result := FMembers;
end;

function TAtlasOutlinePlanProvider.Structure: IAtlasStructurePlan;
begin
  Result := FStructure;
end;

end.
